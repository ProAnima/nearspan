//go:build linux && !android

package access

import (
	"os"
	"path/filepath"
	"strconv"
	"syscall"
	"testing"
)

func TestAUsersFileIsTheirsAlone(t *testing.T) {
	dir := filepath.Join(t.TempDir(), "access")
	if err := prepareDir(dir); err != nil {
		t.Fatal(err)
	}
	info, err := os.Stat(dir)
	if err != nil {
		t.Fatal(err)
	}
	if info.Mode().Perm() != 0o711 {
		t.Fatalf("folder mode %v", info.Mode().Perm())
	}
	me := strconv.Itoa(os.Getuid())
	path := filepath.Join(dir, me+".json")
	data := File{Port: 47321, Token: "0123456789abcdef0123456789abcdef"}.encode()
	if err := writeUserFile(path, me, data); err != nil {
		t.Fatal(err)
	}
	info, err = os.Stat(path)
	if err != nil {
		t.Fatal(err)
	}
	st := info.Sys().(*syscall.Stat_t)
	if info.Mode().Perm() != 0o400 || int(st.Uid) != os.Getuid() {
		t.Fatalf("file mode %v owner %d", info.Mode().Perm(), st.Uid)
	}
	f, err := Read(path)
	if err != nil || f.Port != 47321 {
		t.Fatalf("%+v %v", f, err)
	}
	// Written again (a new core): replaced, never appended to.
	if err := writeUserFile(path, me, data); err != nil {
		t.Fatal(err)
	}
}

func TestALinkInPlaceOfTheNewFileIsNotFollowed(t *testing.T) {
	dir := filepath.Join(t.TempDir(), "access")
	if err := prepareDir(dir); err != nil {
		t.Fatal(err)
	}
	victim := filepath.Join(t.TempDir(), "victim")
	if err := os.WriteFile(victim, []byte("keep"), 0o600); err != nil {
		t.Fatal(err)
	}
	me := strconv.Itoa(os.Getuid())
	path := filepath.Join(dir, me+".json")
	// writeUserFile removes a stale .new first; a link made between that
	// and the open is refused by O_EXCL|O_NOFOLLOW. Here the link is the
	// stale entry: it is removed as a link, the victim stays.
	if err := os.Symlink(victim, path+".new"); err != nil {
		t.Fatal(err)
	}
	if err := writeUserFile(path, me, File{Port: 1, Token: "0123456789abcdef0123456789abcdef"}.encode()); err != nil {
		t.Fatal(err)
	}
	if b, _ := os.ReadFile(victim); string(b) != "keep" {
		t.Fatalf("victim now %q", b)
	}
}

func TestAFolderOthersMayWriteIsRefused(t *testing.T) {
	parent := t.TempDir()
	dir := filepath.Join(parent, "access")
	if err := os.Mkdir(dir, 0o777); err != nil {
		t.Fatal(err)
	}
	if err := os.Chmod(dir, 0o777); err != nil {
		t.Fatal(err)
	}
	if err := prepareDir(dir); err == nil {
		t.Fatal("want an error for a world-writable folder")
	}
	link := filepath.Join(parent, "link")
	if err := os.Symlink(t.TempDir(), link); err != nil {
		t.Fatal(err)
	}
	if err := prepareDir(link); err == nil {
		t.Fatal("want an error for a link")
	}
}

func TestNotAUserIDIsNotWritten(t *testing.T) {
	dir := filepath.Join(t.TempDir(), "access")
	if err := prepareDir(dir); err != nil {
		t.Fatal(err)
	}
	err := writeUserFile(filepath.Join(dir, "x.json"), "../x", File{Port: 1, Token: "0123456789abcdef0123456789abcdef"}.encode())
	if err == nil {
		t.Fatal("want an error")
	}
}
