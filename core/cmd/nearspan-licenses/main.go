// Command nearspan-licenses writes the licence texts of everything the core
// is built from into one JSON file. The app carries it as an asset and shows
// it under About → Third-party licences, next to the licences of its own
// Dart packages (those Flutter collects by itself).
//
//	go run ./cmd/nearspan-licenses -out ../app/assets/licenses/core.json
//	go run ./cmd/nearspan-licenses -out ../app/assets/licenses/core.json -check
//	go run ./cmd/nearspan-licenses -text THIRD-PARTY-LICENSES.txt
//
// -text writes the same as one plain text file: the server package has no
// app to show it in.
//
// The packaging scripts run it before every build; -check (also a test,
// main_test.go) fails when the committed file no longer matches go.mod.
//
// A module without a licence file stops the build: nothing ships whose terms
// were not looked at (sec-dep-licence of ProAnima Brand).
package main

import (
	"bytes"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
	"unicode/utf8"
)

// buildTags are the tags of the release builds (packaging/*/build.ps1).
const buildTags = "with_tailscale,with_utls,with_quic,with_gvisor"

// targets are what ships: the Windows and Linux service, and the library
// gomobile builds for Android, iOS and macOS (every Apple slice is GOOS=ios,
// the macOS one with the tag macos: packaging/apple/build-core.sh). Their
// module sets differ (platform-only dependencies), the file lists them all.
var targets = []struct {
	goos, goarch, pkg, tags string
	cgo                     bool
}{
	{"windows", "amd64", "./cmd/nearspan-core", "", false},
	{"linux", "amd64", "./cmd/nearspan-core", "", false},
	{"android", "arm64", "./mobile", "", true},
	{"ios", "arm64", "./mobile", "", true},
	{"ios", "arm64", "./mobile", "macos", true},
}

// extraModules are linked by the build tools rather than imported: gomobile
// puts its runtime into the Android library.
var extraModules = []string{"golang.org/x/mobile"}

// licenceFile matches the files that state a module's terms.
var licenceFile = regexp.MustCompile(`(?i)^(licen[sc]e|copying|notice|patents|unlicense)([.\-_].*)?$`)

// sourceFile matches code that only has such a name (license_test.go).
var sourceFile = regexp.MustCompile(`(?i)\.(go|py|js|ts|sh|c|h|rs|java|kt)$`)

// Notices is the file the app reads (app/lib/ui/about.dart).
type Notices struct {
	// Product is this program's own licence: file name and index into Texts.
	Product Entry `json:"product"`
	// Modules are the Go modules of the core, the Go distribution first.
	Modules []Entry `json:"modules"`
	// Texts are the licence texts, each stored once: many modules share one.
	Texts []string `json:"texts"`
}

// Entry is one component and the files that state its terms.
type Entry struct {
	Name    string `json:"name"`
	Version string `json:"version,omitempty"`
	// Vendored: a copy kept in this repository (core/third_party), with our
	// patches (third_party/PATCHES.md).
	Vendored bool   `json:"vendored,omitempty"`
	Files    []File `json:"files"`
}

// File is one licence file: its name and the index of its text in Texts.
type File struct {
	Name string `json:"name"`
	Text int    `json:"text"`
}

type module struct {
	Path, Version, Dir string
	Main               bool
	Replace            *struct{ Path, Version, Dir string }
}

func main() {
	out := flag.String("out", "", "file to write (app/assets/licenses/core.json)")
	check := flag.Bool("check", false, "do not write: fail when the file differs from what would be written")
	text := flag.String("text", "", "file to write as plain text (the server package)")
	flag.Parse()
	if (*out == "") == (*text == "") {
		fmt.Fprintln(os.Stderr, "nearspan-licenses: either -out or -text is required")
		os.Exit(2)
	}
	data, err := generate(".")
	if err == nil && *text != "" {
		*out = *text
		data, err = plainText(data)
	}
	if err != nil {
		fmt.Fprintln(os.Stderr, "nearspan-licenses:", err)
		os.Exit(1)
	}
	if *check {
		have, err := os.ReadFile(*out)
		if err != nil || !bytes.Equal(normalize(have), data) {
			fmt.Fprintf(os.Stderr, "nearspan-licenses: %s is out of date; run without -check\n", *out)
			os.Exit(1)
		}
		return
	}
	if err := os.MkdirAll(filepath.Dir(*out), 0o755); err != nil {
		fmt.Fprintln(os.Stderr, "nearspan-licenses:", err)
		os.Exit(1)
	}
	if err := os.WriteFile(*out, data, 0o644); err != nil {
		fmt.Fprintln(os.Stderr, "nearspan-licenses:", err)
		os.Exit(1)
	}
}

// generate builds the file for the core module in coreDir (the folder with
// go.mod; the repository's LICENSE is one level up).
func generate(coreDir string) ([]byte, error) {
	n := Notices{}
	index := map[string]int{}
	intern := func(text []byte) int {
		text = normalize(text)
		sum := sha256.Sum256(text)
		key := hex.EncodeToString(sum[:])
		if i, ok := index[key]; ok {
			return i
		}
		index[key] = len(n.Texts)
		n.Texts = append(n.Texts, string(text))
		return index[key]
	}
	read := func(dir string) ([]File, error) {
		entries, err := os.ReadDir(dir)
		if err != nil {
			return nil, err
		}
		var files []File
		for _, e := range entries {
			if e.IsDir() || !licenceFile.MatchString(e.Name()) || sourceFile.MatchString(e.Name()) {
				continue
			}
			text, err := os.ReadFile(filepath.Join(dir, e.Name()))
			if err != nil {
				return nil, err
			}
			files = append(files, File{Name: e.Name(), Text: intern(text)})
		}
		sort.Slice(files, func(i, j int) bool { return files[i].Name < files[j].Name })
		return files, nil
	}

	own, err := os.ReadFile(filepath.Join(coreDir, "..", "LICENSE"))
	if err != nil {
		return nil, fmt.Errorf("the repository's LICENSE: %w", err)
	}
	n.Product = Entry{Name: "Nearspan", Files: []File{{Name: "LICENSE", Text: intern(own)}}}

	goroot, err := goOutput(coreDir, nil, "env", "GOROOT")
	if err != nil {
		return nil, err
	}
	files, err := read(strings.TrimSpace(goroot))
	if err != nil || len(files) == 0 {
		return nil, fmt.Errorf("the Go distribution has no licence file: %v", err)
	}
	// No version: the text is the same in every Go release, and the file
	// must not depend on the toolchain of whoever builds.
	n.Modules = append(n.Modules, Entry{Name: "Go (standard library and runtime)", Files: files})

	modules, err := linkedModules(coreDir)
	if err != nil {
		return nil, err
	}
	var missing []string
	for _, m := range modules {
		e := Entry{Name: m.Path, Version: m.Version}
		dir := m.Dir
		if m.Replace != nil {
			dir = m.Replace.Dir
			if m.Replace.Version == "" {
				e.Vendored = true // a folder of this repository
			} else {
				e.Version = m.Replace.Version
			}
		}
		if dir == "" {
			missing = append(missing, m.Path+" (not downloaded: go mod download)")
			continue
		}
		e.Files, err = read(dir)
		if err != nil {
			return nil, err
		}
		if len(e.Files) == 0 {
			missing = append(missing, m.Path)
			continue
		}
		n.Modules = append(n.Modules, e)
	}
	if len(missing) > 0 {
		return nil, errors.New("no licence file in: " + strings.Join(missing, ", "))
	}

	var buf bytes.Buffer
	enc := json.NewEncoder(&buf)
	enc.SetEscapeHTML(false)
	enc.SetIndent("", " ")
	if err := enc.Encode(n); err != nil {
		return nil, err
	}
	return buf.Bytes(), nil
}

// plainText is the generated file for a person to read: every component with
// the numbers of its licence texts, then the texts.
func plainText(data []byte) ([]byte, error) {
	var n Notices
	if err := json.Unmarshal(data, &n); err != nil {
		return nil, err
	}
	var out bytes.Buffer
	out.WriteString("What Nearspan's core is built from, and the licences of each part.\n" +
		"The numbers name the licence texts below. Nearspan itself: GPL-3.0-or-later.\n\n")
	for _, m := range n.Modules {
		out.WriteString(strings.TrimSpace(m.Name + " " + m.Version))
		if m.Vendored {
			out.WriteString(" (with changes: core/third_party/PATCHES.md in the source)")
		}
		for _, f := range m.Files {
			fmt.Fprintf(&out, " [%d]", f.Text)
		}
		out.WriteString("\n")
	}
	own := map[int]bool{}
	for _, f := range n.Product.Files {
		own[f.Text] = true
	}
	for i, text := range n.Texts {
		used := !own[i]
		for _, m := range n.Modules {
			for _, f := range m.Files {
				used = used || f.Text == i
			}
		}
		if used {
			fmt.Fprintf(&out, "\n%s\n[%d]\n\n%s", strings.Repeat("=", 72), i, text)
		}
	}
	return out.Bytes(), nil
}

// linkedModules lists the modules the shipped builds are made of, by path.
func linkedModules(coreDir string) ([]module, error) {
	byPath := map[string]module{}
	add := func(m module) {
		if m.Path != "" && !m.Main {
			byPath[m.Path] = m
		}
	}
	for _, t := range targets {
		env := []string{"GOOS=" + t.goos, "GOARCH=" + t.goarch, "CGO_ENABLED=0"}
		if t.cgo {
			env[2] = "CGO_ENABLED=1"
		}
		tags := buildTags
		if t.tags != "" {
			tags += "," + t.tags
		}
		// One object per package, each with the module it belongs to (none
		// for the standard library).
		out, err := goOutput(coreDir, env, "list", "-e", "-deps", "-tags", tags, "-json=Module", t.pkg)
		if err != nil {
			return nil, err
		}
		dec := json.NewDecoder(strings.NewReader(out))
		for dec.More() {
			var p struct{ Module *module }
			if err := dec.Decode(&p); err != nil {
				return nil, err
			}
			if p.Module != nil {
				add(*p.Module)
			}
		}
	}
	for _, path := range extraModules {
		out, err := goOutput(coreDir, nil, "list", "-m", "-json", path)
		if err != nil {
			return nil, err
		}
		var m module
		if err := json.Unmarshal([]byte(out), &m); err != nil {
			return nil, err
		}
		add(m)
	}
	modules := make([]module, 0, len(byPath))
	for _, m := range byPath {
		modules = append(modules, m)
	}
	sort.Slice(modules, func(i, j int) bool { return modules[i].Path < modules[j].Path })
	return modules, nil
}

func goOutput(dir string, env []string, args ...string) (string, error) {
	cmd := exec.Command("go", args...)
	cmd.Dir = dir
	cmd.Env = append(os.Environ(), env...)
	var stderr bytes.Buffer
	cmd.Stderr = &stderr
	out, err := cmd.Output()
	if err != nil {
		return "", fmt.Errorf("go %s: %w: %s", strings.Join(args, " "), err, strings.TrimSpace(stderr.String()))
	}
	return string(out), nil
}

// normalize makes a text independent of the checkout: LF line ends, valid
// UTF-8, no trailing blank lines.
func normalize(text []byte) []byte {
	text = bytes.ReplaceAll(text, []byte("\r\n"), []byte("\n"))
	text = bytes.ReplaceAll(text, []byte("\r"), []byte("\n"))
	if !utf8.Valid(text) {
		text = bytes.ToValidUTF8(text, []byte("?"))
	}
	return append(bytes.TrimRight(text, "\n \t"), '\n')
}
