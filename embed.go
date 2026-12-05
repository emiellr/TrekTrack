package trektrack

import (
	"embed"
	"fmt"
	"io/fs"
	"os"
	"path"
	"path/filepath"
	"strings"
)

//go:embed backend/pb_hooks
var embeddedHooks embed.FS

//go:embed backend/pb_migrations
var embeddedMigrations embed.FS

//go:embed all:webdist
var embeddedWeb embed.FS

// HooksFS returns the embedded PocketBase JS hooks rooted at backend/pb_hooks.
func HooksFS() (fs.FS, error) {
	return fs.Sub(embeddedHooks, "backend/pb_hooks")
}

// MigrationsFS returns the embedded PocketBase JS migrations rooted at backend/pb_migrations.
func MigrationsFS() (fs.FS, error) {
	return fs.Sub(embeddedMigrations, "backend/pb_migrations")
}

// WebFS returns the embedded Flutter Web build rooted at webdist with dotfiles
// (such as .gitkeep and .last_build_id) hidden, along with whether index.html
// is present in the embedded bundle.
func WebFS() (fs.FS, bool, error) {
	sub, err := fs.Sub(embeddedWeb, "webdist")
	if err != nil {
		return nil, false, err
	}
	filtered := noDotfilesFS{fsys: sub}
	_, statErr := fs.Stat(filtered, "index.html")
	return filtered, statErr == nil, nil
}

// ExtractFS materializes an fs.FS into destDir on the OS filesystem.
func ExtractFS(src fs.FS, destDir string) error {
	cleanDest := filepath.Clean(destDir)
	return fs.WalkDir(src, ".", func(relPath string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if relPath == "." {
			return os.MkdirAll(cleanDest, 0o700)
		}

		target := filepath.Join(cleanDest, filepath.FromSlash(relPath))
		if target != cleanDest && !strings.HasPrefix(target, cleanDest+string(os.PathSeparator)) {
			return fmt.Errorf("refusing to extract path outside destination: %q", relPath)
		}

		if d.IsDir() {
			return os.MkdirAll(target, 0o700)
		}

		data, err := fs.ReadFile(src, relPath)
		if err != nil {
			return err
		}
		if err := os.MkdirAll(filepath.Dir(target), 0o700); err != nil {
			return err
		}
		return os.WriteFile(target, data, 0o600)
	})
}

type noDotfilesFS struct {
	fsys fs.FS
}

func (f noDotfilesFS) Open(name string) (fs.File, error) {
	if hasDotSegment(name) {
		return nil, &fs.PathError{Op: "open", Path: name, Err: fs.ErrNotExist}
	}
	return f.fsys.Open(name)
}

func (f noDotfilesFS) Stat(name string) (fs.FileInfo, error) {
	if hasDotSegment(name) {
		return nil, &fs.PathError{Op: "stat", Path: name, Err: fs.ErrNotExist}
	}
	return fs.Stat(f.fsys, name)
}

func (f noDotfilesFS) ReadDir(name string) ([]fs.DirEntry, error) {
	if hasDotSegment(name) {
		return nil, &fs.PathError{Op: "readdir", Path: name, Err: fs.ErrNotExist}
	}
	entries, err := fs.ReadDir(f.fsys, name)
	if err != nil {
		return nil, err
	}
	visible := make([]fs.DirEntry, 0, len(entries))
	for _, entry := range entries {
		if strings.HasPrefix(entry.Name(), ".") {
			continue
		}
		visible = append(visible, entry)
	}
	return visible, nil
}

func hasDotSegment(name string) bool {
	cleaned := path.Clean(name)
	if cleaned == "." {
		return false
	}
	for _, seg := range strings.Split(cleaned, "/") {
		if strings.HasPrefix(seg, ".") {
			return true
		}
	}
	return false
}
