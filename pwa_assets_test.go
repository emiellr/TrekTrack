package trektrack

import (
	"encoding/json"
	"fmt"
	"image"
	"image/color"
	_ "image/png"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestWebIndexHTMLThemeColors(t *testing.T) {
	data, err := os.ReadFile(filepath.Join("app", "web", "index.html"))
	if err != nil {
		t.Fatalf("read index.html: %v", err)
	}
	html := string(data)

	if strings.Contains(strings.ToLower(html), "#00695c") {
		t.Fatalf("index.html still contains old teal #00695C theme color")
	}

	lightMeta := `<meta name="theme-color" content="#FFFFFF" media="(prefers-color-scheme: light)">`
	darkMeta := `<meta name="theme-color" content="#080B13" media="(prefers-color-scheme: dark)">`

	if !strings.Contains(html, lightMeta) {
		t.Errorf("index.html missing light theme-color meta tag: %s", lightMeta)
	}
	if !strings.Contains(html, darkMeta) {
		t.Errorf("index.html missing dark theme-color meta tag: %s", darkMeta)
	}
}

func TestWebManifestThemeAndIconsContract(t *testing.T) {
	data, err := os.ReadFile(filepath.Join("app", "web", "manifest.json"))
	if err != nil {
		t.Fatalf("read manifest.json: %v", err)
	}

	var manifest struct {
		ThemeColor      string `json:"theme_color"`
		BackgroundColor string `json:"background_color"`
		Icons           []struct {
			Src     string `json:"src"`
			Sizes   string `json:"sizes"`
			Type    string `json:"type"`
			Purpose string `json:"purpose"`
		} `json:"icons"`
	}
	if err := json.Unmarshal(data, &manifest); err != nil {
		t.Fatalf("unmarshal manifest.json: %v", err)
	}

	if manifest.ThemeColor != "#FAB50A" {
		t.Errorf("manifest theme_color = %q, want %q", manifest.ThemeColor, "#FAB50A")
	}
	if manifest.BackgroundColor != "#FFFFFF" {
		t.Errorf("manifest background_color = %q, want %q", manifest.BackgroundColor, "#FFFFFF")
	}
	if len(manifest.Icons) != 4 {
		t.Fatalf("manifest icons count = %d, want 4", len(manifest.Icons))
	}

	amber := color.NRGBA{R: 0xFA, G: 0xB5, B: 0x0A, A: 0xFF}
	ink := color.NRGBA{R: 0x08, G: 0x0B, B: 0x13, A: 0xFF}

	for _, icon := range manifest.Icons {
		iconPath := filepath.Join("app", "web", filepath.FromSlash(icon.Src))
		img := decodePNG(t, iconPath)
		b := img.Bounds()
		gotSize := fmt.Sprintf("%dx%d", b.Dx(), b.Dy())
		if gotSize != icon.Sizes {
			t.Errorf("%s dimensions = %s, want %s", icon.Src, gotSize, icon.Sizes)
		}
		if !imageHasColorNear(img, amber, 12) {
			t.Errorf("%s missing golden-amber (#FAB50A) brand tone", icon.Src)
		}
		if !imageHasColorNear(img, ink, 12) {
			t.Errorf("%s missing midnight-ink (#080B13) brand tone", icon.Src)
		}

		if icon.Purpose == "maskable" {
			corners := [][2]int{
				{b.Min.X, b.Min.Y},
				{b.Max.X - 1, b.Min.Y},
				{b.Min.X, b.Max.Y - 1},
				{b.Max.X - 1, b.Max.Y - 1},
			}
			for _, c := range corners {
				px := color.NRGBAModel.Convert(img.At(c[0], c[1])).(color.NRGBA)
				if px.A != 0xFF {
					t.Errorf("maskable icon %s corner (%d,%d) alpha = %d, want 255 (full-bleed)", icon.Src, c[0], c[1], px.A)
				}
			}
			// Verify the outer 10% ring stays on background (mark stays within inner 80% safe zone).
			bg := color.NRGBAModel.Convert(img.At(b.Min.X, b.Min.Y)).(color.NRGBA)
			margin := b.Dx() / 10
			for y := b.Min.Y; y < b.Max.Y; y++ {
				for x := b.Min.X; x < b.Max.X; x++ {
					if x >= b.Min.X+margin && x < b.Max.X-margin && y >= b.Min.Y+margin && y < b.Max.Y-margin {
						continue
					}
					px := color.NRGBAModel.Convert(img.At(x, y)).(color.NRGBA)
					if !colorsNear(px, bg, 12) {
						t.Fatalf("maskable icon %s has non-background pixel at (%d,%d) outside inner 80%% safe zone", icon.Src, x, y)
					}
				}
			}
		}
	}
}

func TestWebFaviconAsset(t *testing.T) {
	img := decodePNG(t, filepath.Join("app", "web", "favicon.png"))
	b := img.Bounds()
	if (b.Dx() != 32 || b.Dy() != 32) && (b.Dx() != 48 || b.Dy() != 48) {
		t.Errorf("favicon.png dimensions = %dx%d, want 32x32 or 48x48", b.Dx(), b.Dy())
	}

	amber := color.NRGBA{R: 0xFA, G: 0xB5, B: 0x0A, A: 0xFF}
	ink := color.NRGBA{R: 0x08, G: 0x0B, B: 0x13, A: 0xFF}
	if !imageHasColorNear(img, amber, 12) {
		t.Errorf("favicon.png missing golden-amber (#FAB50A) brand tone")
	}
	if !imageHasColorNear(img, ink, 12) {
		t.Errorf("favicon.png missing midnight-ink (#080B13) brand tone")
	}
}

func decodePNG(t *testing.T, path string) image.Image {
	t.Helper()
	f, err := os.Open(path)
	if err != nil {
		t.Fatalf("open %s: %v", path, err)
	}
	defer f.Close()
	img, format, err := image.Decode(f)
	if err != nil {
		t.Fatalf("decode %s: %v", path, err)
	}
	if format != "png" {
		t.Fatalf("%s format = %q, want png", path, format)
	}
	return img
}

func imageHasColorNear(img image.Image, target color.NRGBA, tol int) bool {
	b := img.Bounds()
	for y := b.Min.Y; y < b.Max.Y; y++ {
		for x := b.Min.X; x < b.Max.X; x++ {
			px := color.NRGBAModel.Convert(img.At(x, y)).(color.NRGBA)
			if px.A == 0xFF && colorsNear(px, target, tol) {
				return true
			}
		}
	}
	return false
}

func colorsNear(a, b color.NRGBA, tol int) bool {
	return absDiff(int(a.R), int(b.R)) <= tol &&
		absDiff(int(a.G), int(b.G)) <= tol &&
		absDiff(int(a.B), int(b.B)) <= tol &&
		absDiff(int(a.A), int(b.A)) <= tol
}

func absDiff(a, b int) int {
	if a < b {
		return b - a
	}
	return a - b
}
