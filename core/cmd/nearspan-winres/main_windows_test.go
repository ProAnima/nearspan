package main

import (
	"os"
	"os/exec"
	"path/filepath"
	"testing"
	"unsafe"

	"golang.org/x/sys/windows"
)

// The whole way: the object is linked into a program by the Go linker, and
// Windows itself reads back what the resource says.
func TestWindowsReadsTheResourceOfALinkedProgram(t *testing.T) {
	if testing.Short() {
		t.Skip("builds a program")
	}
	info := Info{Version: "1.22.333", Year: 2026}
	object, err := Object(info)
	if err != nil {
		t.Fatal(err)
	}
	dir := t.TempDir()
	files := map[string]string{
		"go.mod":  "module probe\n\ngo 1.21\n",
		"main.go": "package main\n\nfunc main() {}\n",
	}
	for name, text := range files {
		if err := os.WriteFile(filepath.Join(dir, name), []byte(text), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	if err := os.WriteFile(filepath.Join(dir, "rsrc_windows_amd64.syso"), object, 0o644); err != nil {
		t.Fatal(err)
	}
	exe := filepath.Join(dir, "probe.exe")
	build := exec.Command("go", "build", "-o", exe, ".")
	build.Dir = dir
	// As packaging/windows/build.ps1 builds the core: the linker of Go alone.
	build.Env = append(os.Environ(), "CGO_ENABLED=0", "GOOS=windows", "GOARCH=amd64", "GOFLAGS=", "GOWORK=off")
	if out, err := build.CombinedOutput(); err != nil {
		t.Fatalf("go build: %v\n%s", err, out)
	}

	size, err := windows.GetFileVersionInfoSize(exe, nil)
	if err != nil {
		t.Fatalf("no version resource: %v", err)
	}
	data := make([]byte, size)
	if err := windows.GetFileVersionInfo(exe, 0, size, unsafe.Pointer(&data[0])); err != nil {
		t.Fatal(err)
	}

	var fixed *windows.VS_FIXEDFILEINFO
	var length uint32
	if err := windows.VerQueryValue(unsafe.Pointer(&data[0]), `\`, unsafe.Pointer(&fixed), &length); err != nil {
		t.Fatal(err)
	}
	if fixed.FileVersionMS != 1<<16|22 || fixed.FileVersionLS != 333<<16 {
		t.Errorf("file version = %#x %#x", fixed.FileVersionMS, fixed.FileVersionLS)
	}
	if fixed.ProductVersionMS != 1<<16|22 || fixed.ProductVersionLS != 333<<16 {
		t.Errorf("product version = %#x %#x", fixed.ProductVersionMS, fixed.ProductVersionLS)
	}

	want := map[string]string{}
	for _, kv := range info.Strings() {
		want[kv[0]] = kv[1]
	}
	if want["LegalCopyright"] != "© 2026 ProAnima Studio" || want["CompanyName"] != "ProAnima Studio" ||
		want["ProductName"] != "Nearspan" || want["FileVersion"] != "1.22.333" {
		t.Errorf("strings = %v", want)
	}
	for key, value := range want {
		var text *uint16
		if err := windows.VerQueryValue(unsafe.Pointer(&data[0]), `\StringFileInfo\040904b0\`+key, unsafe.Pointer(&text), &length); err != nil {
			t.Errorf("%s: %v", key, err)
			continue
		}
		if got := windows.UTF16PtrToString(text); got != value {
			t.Errorf("%s = %q, want %q", key, got, value)
		}
	}
}
