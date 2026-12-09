package main

import (
	"bytes"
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
