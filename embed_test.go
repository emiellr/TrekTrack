package trektrack

import (
	"errors"
	"io/fs"
	"os"
	"path/filepath"
	"testing"
	"testing/fstest"
)

func TestHooksAndMigrationsFSExtract(t *testing.T) {
	hooksFS, err := HooksFS()
	if err != nil {
		t.Fatalf("HooksFS() error = %v", err)
	}
	migrationsFS, err := MigrationsFS()
	if err != nil {
		t.Fatalf("MigrationsFS() error = %v", err)
	}

	dest := t.TempDir()
	hooksDir := filepath.Join(dest, "pb_hooks")
	migrationsDir := filepath.Join(dest, "pb_migrations")

	if err := ExtractFS(hooksFS, hooksDir); err != nil {
		t.Fatalf("ExtractFS(hooks) error = %v", err)
	}
	if err := ExtractFS(migrationsFS, migrationsDir); err != nil {
		t.Fatalf("ExtractFS(migrations) error = %v", err)
	}

	requiredFiles := []string{
		filepath.Join(hooksDir, "receipts.pb.js"),
		filepath.Join(hooksDir, "lib", "receipt_split.js"),
		filepath.Join(hooksDir, "lib", "month_key.js"),
		filepath.Join(migrationsDir, "1733000001_configure_users.js"),
		filepath.Join(migrationsDir, "1733000012_replace_lunch_cents_with_total_cents.js"),
	}
	for _, p := range requiredFiles {
		info, err := os.Stat(p)
		if err != nil {
			t.Fatalf("expected extracted file %s: %v", p, err)
		}
		if info.Size() == 0 {
			t.Fatalf("expected non-empty extracted file %s", p)
		}
	}
}

func TestNoDotfilesFS(t *testing.T) {
	mem := fstest.MapFS{
		"index.html":            &fstest.MapFile{Data: []byte("<html>TrekTrack</html>")},
		"assets/app.js":         &fstest.MapFile{Data: []byte("console.log('ok')")},
		".gitkeep":              &fstest.MapFile{Data: []byte("")},
		".last_build_id":        &fstest.MapFile{Data: []byte("abc123")},
		"assets/.hidden":        &fstest.MapFile{Data: []byte("secret")},
		".secret/nested/ok.txt": &fstest.MapFile{Data: []byte("nope")},
	}
	filtered := noDotfilesFS{fsys: mem}

	for _, visible := range []string{"index.html", "assets/app.js"} {
		if _, err := fs.Stat(filtered, visible); err != nil {
			t.Fatalf("expected %s to be visible, got error: %v", visible, err)
		}
		if _, err := fs.ReadFile(filtered, visible); err != nil {
			t.Fatalf("expected %s to be readable, got error: %v", visible, err)
		}
	}

	for _, hidden := range []string{".gitkeep", ".last_build_id", "assets/.hidden", ".secret/nested/ok.txt"} {
		if _, err := fs.Stat(filtered, hidden); !errors.Is(err, fs.ErrNotExist) {
			t.Fatalf("expected Stat(%s) to return ErrNotExist, got %v", hidden, err)
		}
		if _, err := filtered.Open(hidden); !errors.Is(err, fs.ErrNotExist) {
			t.Fatalf("expected Open(%s) to return ErrNotExist, got %v", hidden, err)
		}
	}

	rootEntries, err := fs.ReadDir(filtered, ".")
	if err != nil {
		t.Fatalf("ReadDir(.) error = %v", err)
	}
	if len(rootEntries) != 2 {
		t.Fatalf("expected 2 visible root entries (assets, index.html), got %d", len(rootEntries))
	}
}

func TestWebFSHidesGitkeep(t *testing.T) {
	webFS, _, err := WebFS()
	if err != nil {
		t.Fatalf("WebFS() error = %v", err)
	}
	if _, err := fs.Stat(webFS, ".gitkeep"); !errors.Is(err, fs.ErrNotExist) {
		t.Fatalf("expected .gitkeep to be hidden in WebFS, got %v", err)
	}
}
