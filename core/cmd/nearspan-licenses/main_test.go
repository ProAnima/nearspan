package main

import (
	"bytes"
	"encoding/json"
	"os"
	"path/filepath"
	"testing"
)

// The app shows the licences of what the core is built from. The committed
// file must be the one this build would write: a dependency added or bumped
// without it would ship with terms nobody listed.
func TestCommittedNoticesMatchTheBuild(t *testing.T) {
	if testing.Short() {
		t.Skip("lists every dependency of two targets")
	}
	core := filepath.Join("..", "..")
	want, err := generate(core)
	if err != nil {
		t.Fatal(err)
	}
	path := filepath.Join(core, "..", "app", "assets", "licenses", "core.json")
	have, err := os.ReadFile(path)
	if err != nil {
		t.Fatal(err)
	}
	if !bytes.Equal(normalize(have), want) {
		t.Fatalf("%s is out of date: run `go run ./cmd/nearspan-licenses -out ../app/assets/licenses/core.json` in core/", path)
	}
}

// A file named like a licence but holding code is not one.
func TestOnlyLicenceFilesAreTaken(t *testing.T) {
	for name, want := range map[string]bool{
		"LICENSE": true, "LICENCE.md": true, "COPYING": true, "LICENSE-APACHE": true, "NOTICE.txt": true,
		"PATENTS": true, "UNLICENSE": true, "license_test.go": false, "licenses.go": false, "README.md": false,
	} {
		if got := licenceFile.MatchString(name) && !sourceFile.MatchString(name); got != want {
			t.Errorf("%s: taken=%v, want %v", name, got, want)
		}
	}
}

// The server package's text names every component and holds every text it
// refers to, once.
func TestPlainTextHoldsEveryLicence(t *testing.T) {
	data, err := json.Marshal(Notices{
		Product: Entry{Name: "Nearspan", Files: []File{{Name: "LICENSE", Text: 0}}},
		Modules: []Entry{
			{Name: "example.com/a", Version: "v1.0.0", Files: []File{{Name: "LICENSE", Text: 1}}},
			{Name: "example.com/b", Version: "v2.0.0", Vendored: true, Files: []File{{Name: "LICENSE", Text: 1}, {Name: "NOTICE", Text: 2}}},
		},
		Texts: []string{"the GPL\n", "the MIT text\n", "a notice\n"},
	})
	if err != nil {
		t.Fatal(err)
	}
	out, err := plainText(data)
	if err != nil {
		t.Fatal(err)
	}
	for text, times := range map[string]int{
		"example.com/a v1.0.0 [1]\n": 1, "example.com/b v2.0.0 (with changes": 1, "[1] [2]\n": 1,
		"the MIT text": 1, "a notice": 1, "the GPL": 0,
	} {
		if n := bytes.Count(out, []byte(text)); n != times {
			t.Errorf("%q is there %d times, want %d:\n%s", text, n, times, out)
		}
	}
}
