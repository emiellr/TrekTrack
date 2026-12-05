package main

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"strings"
	"syscall"
	"testing"
	"time"

	trektrack "github.com/emiellr/TrekTrack"
)

func TestSingleBinaryEndToEnd(t *testing.T) {
	binName := "trektrack"
	if runtime.GOOS == "windows" {
		binName += ".exe"
	}
	binPath := filepath.Join(t.TempDir(), binName)

	buildCmd := exec.Command(
		"go", "build",
		"-ldflags", "-X main.version=test-1.0.0",
		"-o", binPath,
		".",
	)
	if out, err := buildCmd.CombinedOutput(); err != nil {
		t.Fatalf("go build failed: %v\n%s", err, string(out))
	}

	// Verify --version reports the injected TrekTrack version.
	verOut, err := exec.Command(binPath, "--version").CombinedOutput()
	if err != nil {
		t.Fatalf("--version failed: %v\n%s", err, string(verOut))
	}
	if !strings.Contains(string(verOut), "test-1.0.0") {
		t.Fatalf("expected --version output to contain test-1.0.0, got: %s", string(verOut))
	}

	// Run from an isolated working directory so the binary cannot fall back to
	// repo files on disk and must rely solely on its embedded assets.
	runDir := t.TempDir()
	dataDir := filepath.Join(runDir, "pb_data")

	superuserEmail := "admin@trektrack.test"
	superuserPass := "SuperuserPass123!"
	upsertCmd := exec.Command(
		binPath,
		"superuser", "upsert", superuserEmail, superuserPass,
		"--dir", dataDir,
	)
	upsertCmd.Dir = runDir
	if out, err := upsertCmd.CombinedOutput(); err != nil {
		t.Fatalf("superuser upsert failed: %v\n%s", err, string(out))
	}

	port := mustFreePort(t)
	addr := fmt.Sprintf("127.0.0.1:%d", port)
	baseURL := "http://" + addr

	var logs bytes.Buffer
	srvCmd := exec.Command(
		binPath,
		"serve",
		"--http", addr,
		"--dir", dataDir,
	)
	srvCmd.Dir = runDir
	srvCmd.Stdout = &logs
	srvCmd.Stderr = &logs
	if err := srvCmd.Start(); err != nil {
		t.Fatalf("failed to start trektrack serve: %v", err)
	}
	t.Cleanup(func() {
		if srvCmd.ProcessState == nil {
			_ = srvCmd.Process.Signal(syscall.SIGTERM)
			done := make(chan error, 1)
			go func() { done <- srvCmd.Wait() }()
			select {
			case <-done:
			case <-time.After(5 * time.Second):
				_ = srvCmd.Process.Kill()
				<-done
			}
		}
	})

	waitForHealthy(t, baseURL, &logs)

	// Authenticate as superuser and verify embedded migrations & custom hooks work.
	token := mustSuperuserToken(t, baseURL, superuserEmail, superuserPass)

	memberA := mustCreateMember(t, baseURL, token, "alice@trektrack.test", "Alice")
	memberB := mustCreateMember(t, baseURL, token, "bob@trektrack.test", "Bob")
	memberToken := mustAuthMember(t, baseURL, "alice@trektrack.test", "MemberPass123!")

	// Exercise embedded pb_hooks (POST /api/trektrack/receipts -> require(__hooks + '/lib/receipt_split.js')).
	receiptResp := mustJSONRequest(t, http.MethodPost, baseURL+"/api/trektrack/receipts", memberToken, map[string]any{
		"date":        "2026-12-05",
		"payer":       memberA,
		"total_cents": 1000,
		"fruit_cents": 200,
		"participants": []map[string]any{
			{"member": memberA, "personal_extra_cents": 0},
			{"member": memberB, "personal_extra_cents": 0},
		},
	})
	if receiptResp.status != http.StatusCreated {
		t.Fatalf("POST /api/trektrack/receipts returned %d: %s\nlogs:\n%s", receiptResp.status, receiptResp.raw, logs.String())
	}

	// Verify member_balances SQL view (created by embedded migrations) reflects derived lunch (€8.00 split -> +€4.00 / -€4.00).
	balResp := mustJSONRequest(t, http.MethodGet, baseURL+"/api/collections/member_balances/records", memberToken, nil)
	if balResp.status != http.StatusOK {
		t.Fatalf("GET member_balances returned %d: %s", balResp.status, balResp.raw)
	}
	items, _ := balResp.body["items"].([]any)
	balances := map[string]int{}
	for _, rawItem := range items {
		item := rawItem.(map[string]any)
		val, ok := item["balance_cents"].(float64)
		if !ok {
			t.Fatalf("missing numeric balance_cents in member_balances item: %v", item)
		}
		balances[item["id"].(string)] = int(val)
	}
	if balances[memberA] != 400 || balances[memberB] != -400 {
		t.Fatalf("unexpected balances from embedded migrations+hooks: got %v, want %s=+400 %s=-400", balances, memberA, memberB)
	}

	// If webdist/index.html was staged before building, verify the embedded Flutter Web UI is served at /.
	_, hasWeb, err := trektrack.WebFS()
	if err != nil {
		t.Fatalf("WebFS() error = %v", err)
	}
	if hasWeb {
		resp, err := http.Get(baseURL + "/")
		if err != nil {
			t.Fatalf("GET / failed: %v", err)
		}
		defer resp.Body.Close()
		htmlBytes, _ := io.ReadAll(resp.Body)
		if resp.StatusCode != http.StatusOK || !strings.Contains(string(htmlBytes), "<title>TrekTrack</title>") {
			t.Fatalf("expected embedded TrekTrack index.html at /, got status=%d body=%q", resp.StatusCode, string(htmlBytes))
		}
	}

	// Verify graceful shutdown on SIGTERM.
	if err := srvCmd.Process.Signal(syscall.SIGTERM); err != nil {
		t.Fatalf("failed to signal SIGTERM: %v", err)
	}
	if err := srvCmd.Wait(); err != nil {
		t.Fatalf("expected clean exit on SIGTERM, got: %v\nlogs:\n%s", err, logs.String())
	}
}

func mustFreePort(t *testing.T) int {
	t.Helper()
	ln, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatalf("listen free port: %v", err)
	}
	defer ln.Close()
	return ln.Addr().(*net.TCPAddr).Port
}

func waitForHealthy(t *testing.T, baseURL string, logs *bytes.Buffer) {
	t.Helper()
	deadline := time.Now().Add(15 * time.Second)
	for time.Now().Before(deadline) {
		resp, err := http.Get(baseURL + "/api/health")
		if err == nil {
			resp.Body.Close()
			if resp.StatusCode == http.StatusOK {
				return
			}
		}
		time.Sleep(50 * time.Millisecond)
	}
	t.Fatalf("server at %s did not become healthy in time\nlogs:\n%s", baseURL, logs.String())
}

type jsonResp struct {
	status int
	body   map[string]any
	raw    string
}

func mustJSONRequest(t *testing.T, method, url, token string, payload any) jsonResp {
	t.Helper()
	var reqBody io.Reader
	if payload != nil {
		b, err := json.Marshal(payload)
		if err != nil {
			t.Fatalf("marshal payload: %v", err)
		}
		reqBody = bytes.NewReader(b)
	}
	req, err := http.NewRequest(method, url, reqBody)
	if err != nil {
		t.Fatalf("new request: %v", err)
	}
	if payload != nil {
		req.Header.Set("Content-Type", "application/json")
	}
	if token != "" {
		req.Header.Set("Authorization", token)
	}
	resp, err := http.DefaultClient.Do(req)
	if err != nil {
		t.Fatalf("%s %s failed: %v", method, url, err)
	}
	defer resp.Body.Close()
	rawBytes, _ := io.ReadAll(resp.Body)
	var parsed map[string]any
	_ = json.Unmarshal(rawBytes, &parsed)
	return jsonResp{status: resp.StatusCode, body: parsed, raw: string(rawBytes)}
}

func mustSuperuserToken(t *testing.T, baseURL, email, password string) string {
	t.Helper()
	res := mustJSONRequest(t, http.MethodPost, baseURL+"/api/collections/_superusers/auth-with-password", "", map[string]any{
		"identity": email,
		"password": password,
	})
	if res.status != http.StatusOK {
		t.Fatalf("superuser auth failed (%d): %s", res.status, res.raw)
	}
	return res.body["token"].(string)
}

func mustCreateMember(t *testing.T, baseURL, superuserToken, email, name string) string {
	t.Helper()
	res := mustJSONRequest(t, http.MethodPost, baseURL+"/api/collections/users/records", superuserToken, map[string]any{
		"email":           email,
		"emailVisibility": true,
		"password":        "MemberPass123!",
		"passwordConfirm": "MemberPass123!",
		"name":            name,
		"role":            "member",
		"archived":        false,
		"verified":        true,
	})
	if res.status != http.StatusOK {
		t.Fatalf("create member %s failed (%d): %s", email, res.status, res.raw)
	}
	return res.body["id"].(string)
}

func mustAuthMember(t *testing.T, baseURL, email, password string) string {
	t.Helper()
	res := mustJSONRequest(t, http.MethodPost, baseURL+"/api/collections/users/auth-with-password", "", map[string]any{
		"identity": email,
		"password": password,
	})
	if res.status != http.StatusOK {
		t.Fatalf("member auth %s failed (%d): %s", email, res.status, res.raw)
	}
	return res.body["token"].(string)
}

func TestResolveWebFSWithPublicDirOverride(t *testing.T) {
	dir := t.TempDir()
	if err := os.WriteFile(filepath.Join(dir, "index.html"), []byte("override"), 0o600); err != nil {
		t.Fatalf("write override index.html: %v", err)
	}
	fsys, err := resolveWebFS(dir)
	if err != nil {
		t.Fatalf("resolveWebFS error = %v", err)
	}
	if fsys == nil {
		t.Fatal("expected non-nil fs.FS for publicDir override")
	}
}
