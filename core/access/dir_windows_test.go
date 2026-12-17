//go:build windows

package access

import (
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"testing"
	"unsafe"

	"golang.org/x/sys/windows"
)

// canonicalSDDL is sddl as Windows writes it back: a SID it has an alias for
// shows as the alias. The built-in Administrator of this computer (RID 500,
// the account of the GitHub Actions runner) is "LA", not its S-1-5-21-...-500.
func canonicalSDDL(t *testing.T, sddl string) string {
	t.Helper()
	sd, err := windows.SecurityDescriptorFromString(sddl)
	if err != nil {
		t.Fatal(err)
	}
	return sd.String()
}

// defaultOwner is the owner this process gives what it creates (the
// token's TokenOwner): Administrators for an elevated administrator under
// UAC, but the user themself for the built-in Administrator and for an
// administrator with UAC off.
func defaultOwner(t *testing.T) *windows.SID {
	t.Helper()
	token := windows.GetCurrentProcessToken()
	var n uint32
	_ = windows.GetTokenInformation(token, windows.TokenOwner, nil, 0, &n)
	if n < uint32(unsafe.Sizeof(uintptr(0))) {
		t.Fatalf("TokenOwner: %d bytes", n)
	}
	buf := make([]byte, n)
	if err := windows.GetTokenInformation(token, windows.TokenOwner, &buf[0], n, &n); err != nil {
		t.Fatal(err)
	}
	owner, err := (*struct{ Owner *windows.SID })(unsafe.Pointer(&buf[0])).Owner.Copy()
	if err != nil {
		t.Fatal(err)
	}
	return owner
}

func sddlOf(t *testing.T, path string) string {
	t.Helper()
	sd, err := windows.GetNamedSecurityInfo(path, windows.SE_FILE_OBJECT, windows.DACL_SECURITY_INFORMATION)
	if err != nil {
		t.Fatal(err)
	}
	return sd.String()
}

func ownSID(t *testing.T) string {
	t.Helper()
	tu, err := windows.GetCurrentProcessToken().GetTokenUser()
	if err != nil {
		t.Fatal(err)
	}
	return tu.User.Sid.String()
}

// The folder: SYSTEM and Administrators, full control, for it and what is
// in it; Authenticated Users may pass through only: no listing, no files of
// their own, no reading of another's. Nothing inherited from above.
const wantDirSDDL = "D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;;0x100020;;;AU)"

func TestPrepareDirAccessList(t *testing.T) {
	path := filepath.Join(t.TempDir(), "access")
	if err := prepareDir(path); err != nil {
		t.Fatal(err)
	}
	if got := sddlOf(t, path); got != wantDirSDDL {
		t.Fatalf("a new folder: %s", got)
	}
	if !windows.GetCurrentProcessToken().IsElevated() {
		// A user (this test, not elevated) may neither list the folder nor
		// put a file into it.
		if _, err := os.ReadDir(path); err == nil {
			t.Fatal("a user listed the folder")
		}
		if err := os.WriteFile(filepath.Join(path, "S-1-5-21-1-2-3-4.json"), []byte("{}"), 0o600); err == nil {
			t.Fatal("a user put a file into the folder")
		}
	}
	// The folder belongs to whoever made it: the service (SYSTEM) trusts it
	// only when that is SYSTEM or Administrators. A user's folder is not
	// trusted, nor is one of the built-in Administrator (RID 500, owner of
	// what it makes, as on the GitHub runner): never entered, moved aside
	// and made anew. An elevated administrator's under UAC belongs to
	// Administrators and is kept.
	owner := defaultOwner(t)
	wantTrusted := owner.IsWellKnown(windows.WinLocalSystemSid) || owner.IsWellKnown(windows.WinBuiltinAdministratorsSid)
	if trusted, err := trustedDir(path); err != nil || trusted != wantTrusted {
		t.Fatalf("a folder owned by %s: trusted = %v, %v", owner, trusted, err)
	}
	// Again, as at every start; either way it has the same list.
	if err := prepareDir(path); err != nil {
		t.Fatal(err)
	}
	if got := sddlOf(t, path); got != wantDirSDDL {
		t.Fatalf("the folder at the second start: %s", got)
	}
	aside, _ := filepath.Glob(path + ".untrusted-*")
	wantAside := 1
	if wantTrusted {
		wantAside = 0
	}
	if len(aside) != wantAside {
		t.Fatalf("a folder owned by %s: moved aside %v, want %d", owner, aside, wantAside)
	}
}

// A user who made the folder a junction to another folder before the
// service started: the junction is moved aside, never entered, and the
// folder it points to keeps its files.
func TestPrepareDirMovesAJunctionAside(t *testing.T) {
	root := t.TempDir()
	target := filepath.Join(root, "victim")
	if err := os.MkdirAll(target, 0o700); err != nil {
		t.Fatal(err)
	}
	keep := filepath.Join(target, "precious.txt")
	if err := os.WriteFile(keep, []byte("x"), 0o600); err != nil {
		t.Fatal(err)
	}
	path := filepath.Join(root, "access")
	if out, err := exec.Command("cmd", "/c", "mklink", "/J", path, target).CombinedOutput(); err != nil {
		t.Skipf("mklink /J: %v: %s", err, out)
	}
	if trusted, err := trustedDir(path); err != nil || trusted {
		t.Fatalf("a junction is trusted: %v %v", trusted, err)
	}
	if err := prepareDir(path); err != nil {
		t.Fatal(err)
	}
	if _, err := os.Stat(keep); err != nil {
		t.Fatalf("the junction's target lost its file: %v", err)
	}
	attrs, err := windows.GetFileAttributes(windows.StringToUTF16Ptr(path))
	if err != nil || attrs&windows.FILE_ATTRIBUTE_REPARSE_POINT != 0 {
		t.Fatalf("the folder is still a link: %x %v", attrs, err)
	}
	if got := sddlOf(t, path); got != wantDirSDDL {
		t.Fatalf("the new folder: %s", got)
	}
	matches, _ := filepath.Glob(path + ".untrusted-*")
	if len(matches) != 1 {
		t.Fatalf("the junction was not moved aside: %v", matches)
	}
}

// A user's file: SYSTEM and Administrators, full control; the user, read;
// nobody else, and nothing inherited from the folder. It is replaced, not
// rewritten in place, and keeps that list.
func TestWriteUserFileAccessList(t *testing.T) {
	sid := ownSID(t)
	path := filepath.Join(t.TempDir(), sid+".json")
	for _, token := range []string{"first", "second"} {
		if err := writeUserFile(path, sid, File{Port: 50123, Token: token}.encode()); err != nil {
			t.Fatal(err)
		}
		want := canonicalSDDL(t, "D:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;FR;;;"+sid+")")
		if got := sddlOf(t, path); got != want {
			t.Fatalf("the file: %s, want %s", got, want)
		}
		f, err := Read(path)
		if err != nil || f != (File{Port: 50123, Token: token}) {
			t.Fatalf("the user reads %+v, %v", f, err)
		}
	}
	if _, err := os.Stat(path + ".tmp"); !os.IsNotExist(err) {
		t.Fatalf("the temporary file stayed: %v", err)
	}
	if err := writeUserFile(path, `..\..\x`, []byte("{}")); err == nil {
		t.Fatal("a name that is no SID was written")
	}
}

func TestUserOfToken(t *testing.T) {
	c, err := UserOfToken(windows.GetCurrentProcessToken())
	if err != nil {
		t.Fatal(err)
	}
	if c.SID != ownSID(t) || !strings.Contains(c.Name, `\`) {
		t.Fatalf("the user: %+v", c)
	}
	t.Logf("this test runs as %s, administrator: %v", c.Name, c.Admin)
}

func TestOwnServiceFile(t *testing.T) {
	got := OwnServiceFile()
	if filepath.Base(got) != ownSID(t)+".json" || filepath.Dir(got) != ServiceDir() {
		t.Fatalf("OwnServiceFile = %q", got)
	}
}
