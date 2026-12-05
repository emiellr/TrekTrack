package main

import (
	"fmt"
	"io/fs"
	"log"
	"net/http"
	"os"
	"path/filepath"
	"sync"

	trektrack "github.com/emiellr/TrekTrack"
	"github.com/pocketbase/pocketbase"
	"github.com/pocketbase/pocketbase/apis"
	"github.com/pocketbase/pocketbase/core"
	"github.com/pocketbase/pocketbase/plugins/jsvm"
	"github.com/pocketbase/pocketbase/plugins/migratecmd"
	"github.com/pocketbase/pocketbase/tools/hook"
)

// version is injected at build time via -ldflags "-X main.version=...".
var version = "dev"

func main() {
	app := pocketbase.New()
	app.RootCmd.Use = "trektrack"
	app.RootCmd.Short = "TrekTrack single-binary server (PocketBase + Flutter Web UI)"
	app.RootCmd.Version = version

	var hooksDir string
	app.RootCmd.PersistentFlags().StringVar(
		&hooksDir,
		"hooksDir",
		"",
		"override the embedded JS hooks directory",
	)

	var hooksWatch bool
	app.RootCmd.PersistentFlags().BoolVar(
		&hooksWatch,
		"hooksWatch",
		false,
		"auto restart the app on hooksDir file change (only applies when --hooksDir is set)",
	)

	var hooksPool int
	app.RootCmd.PersistentFlags().IntVar(
		&hooksPool,
		"hooksPool",
		15,
		"the total prewarm goja.Runtime instances for the JS app hooks execution",
	)

	var migrationsDir string
	app.RootCmd.PersistentFlags().StringVar(
		&migrationsDir,
		"migrationsDir",
		"",
		"override the embedded JS migrations directory",
	)

	var automigrate bool
	app.RootCmd.PersistentFlags().BoolVar(
		&automigrate,
		"automigrate",
		false,
		"enable/disable generating migration files on Admin UI schema edits",
	)

	var publicDir string
	app.RootCmd.PersistentFlags().StringVar(
		&publicDir,
		"publicDir",
		"",
		"override the embedded Flutter Web frontend directory",
	)

	var indexFallback bool
	app.RootCmd.PersistentFlags().BoolVar(
		&indexFallback,
		"indexFallback",
		true,
		"fallback missing static paths to index.html",
	)

	app.RootCmd.ParseFlags(os.Args[1:])

	resolvedHooksDir, resolvedMigrationsDir, cleanup, err := prepareJSAssets(hooksDir, migrationsDir)
	if err != nil {
		log.Fatalf("failed to prepare embedded PocketBase assets: %v", err)
	}
	defer cleanup()

	app.OnTerminate().BindFunc(func(e *core.TerminateEvent) error {
		cleanup()
		return e.Next()
	})

	jsvm.MustRegister(app, jsvm.Config{
		MigrationsDir: resolvedMigrationsDir,
		HooksDir:      resolvedHooksDir,
		HooksWatch:    hooksWatch && hooksDir != "",
		HooksPoolSize: hooksPool,
	})

	migratecmd.MustRegister(app, app.RootCmd, migratecmd.Config{
		TemplateLang: migratecmd.TemplateLangJS,
		Automigrate:  automigrate && migrationsDir != "",
		Dir:          resolvedMigrationsDir,
	})

	webFS, err := resolveWebFS(publicDir)
	if err != nil {
		log.Fatalf("failed to load frontend assets: %v", err)
	}

	if webFS != nil {
		app.OnServe().Bind(&hook.Handler[*core.ServeEvent]{
			Func: func(e *core.ServeEvent) error {
				if !e.Router.HasRoute(http.MethodGet, "/{path...}") {
					e.Router.GET("/{path...}", apis.Static(webFS, indexFallback))
				}
				return e.Next()
			},
			Priority: 999,
		})
	}

	if err := app.Start(); err != nil {
		cleanup()
		log.Fatal(err)
	}
}

func prepareJSAssets(hooksOverride, migrationsOverride string) (hooksDir, migrationsDir string, cleanup func(), err error) {
	cleanup = func() {}

	if hooksOverride != "" && migrationsOverride != "" {
		return hooksOverride, migrationsOverride, cleanup, nil
	}

	tmpDir, err := os.MkdirTemp("", "trektrack-pb-assets-*")
	if err != nil {
		return "", "", cleanup, fmt.Errorf("create temp dir: %w", err)
	}

	var once sync.Once
	cleanup = func() {
		once.Do(func() {
			_ = os.RemoveAll(tmpDir)
		})
	}

	hooksDir = hooksOverride
	if hooksDir == "" {
		hooksFS, err := trektrack.HooksFS()
		if err != nil {
			cleanup()
			return "", "", func() {}, fmt.Errorf("load embedded hooks: %w", err)
		}
		hooksDir = filepath.Join(tmpDir, "pb_hooks")
		if err := trektrack.ExtractFS(hooksFS, hooksDir); err != nil {
			cleanup()
			return "", "", func() {}, fmt.Errorf("extract embedded hooks: %w", err)
		}
	}

	migrationsDir = migrationsOverride
	if migrationsDir == "" {
		migrationsFS, err := trektrack.MigrationsFS()
		if err != nil {
			cleanup()
			return "", "", func() {}, fmt.Errorf("load embedded migrations: %w", err)
		}
		migrationsDir = filepath.Join(tmpDir, "pb_migrations")
		if err := trektrack.ExtractFS(migrationsFS, migrationsDir); err != nil {
			cleanup()
			return "", "", func() {}, fmt.Errorf("extract embedded migrations: %w", err)
		}
	}

	return hooksDir, migrationsDir, cleanup, nil
}

func resolveWebFS(publicDirOverride string) (fs.FS, error) {
	if publicDirOverride != "" {
		return os.DirFS(publicDirOverride), nil
	}

	embedded, hasIndex, err := trektrack.WebFS()
	if err != nil {
		return nil, err
	}
	if hasIndex {
		return embedded, nil
	}

	// Local development fallback (e.g. `go run ./cmd/trektrack serve` after `flutter build web`).
	const localBuildDir = "app/build/web"
	if _, err := os.Stat(filepath.Join(localBuildDir, "index.html")); err == nil {
		return os.DirFS(localBuildDir), nil
	}

	return nil, nil
}
