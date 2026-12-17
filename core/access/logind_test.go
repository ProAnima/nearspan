package access

import (
	"os"
	"path/filepath"
	"testing"
)

func writeLogind(t *testing.T, dir, name, body string) {
	t.Helper()
	if err := os.WriteFile(filepath.Join(dir, name), []byte(body), 0o600); err != nil {
		t.Fatal(err)
	}
}

func TestLogindUsersAreThoseWithASession(t *testing.T) {
	dir := t.TempDir()
	writeLogind(t, dir, "1000", "# This is private data. Do not parse.\nNAME=anna\nSTATE=active\nRUNTIME=/run/user/1000\n")
	writeLogind(t, dir, "1001", "NAME=boris\nSTATE=online\n")
	writeLogind(t, dir, "1002", "NAME=lingers\nSTATE=lingering\n")
	writeLogind(t, dir, "1003", "NAME=leaving\nSTATE=closing\n")
	writeLogind(t, dir, "0", "NAME=root\nSTATE=active\n")
	// Not a user id: never a file name of the access folder.
	writeLogind(t, dir, "1004x", "NAME=x\nSTATE=active\n")
	writeLogind(t, dir, "1004.tmp", "NAME=x\nSTATE=active\n")
	writeLogind(t, dir, "01005", "NAME=x\nSTATE=active\n")
	if err := os.Mkdir(filepath.Join(dir, "1006"), 0o700); err != nil {
		t.Fatal(err)
	}
	admins := map[string]bool{"0": true, "1001": true}
	got, err := LogindUsers(dir, func(uid string) bool { return admins[uid] })
	if err != nil {
		t.Fatal(err)
	}
	want := map[string]Caller{
		"0":    {SID: "0", Name: "root", Admin: true},
		"1000": {SID: "1000", Name: "anna"},
		"1001": {SID: "1001", Name: "boris", Admin: true},
	}
	if len(got) != len(want) {
		t.Fatalf("got %+v", got)
	}
	for _, c := range got {
		if want[c.SID] != c {
			t.Errorf("got %+v, want %+v", c, want[c.SID])
		}
	}
}

// At the login screen the display manager's user has a session of its own,
// a "greeter" one: not a person, no access file.
func TestTheLoginScreensUserIsNobody(t *testing.T) {
	root := t.TempDir()
	users, sessions := filepath.Join(root, "users"), filepath.Join(root, "sessions")
	for _, d := range []string{users, sessions} {
		if err := os.Mkdir(d, 0o700); err != nil {
			t.Fatal(err)
		}
	}
	writeLogind(t, users, "120", "NAME=gdm\nSTATE=active\nSESSIONS=c1\n")
	writeLogind(t, sessions, "c1", "UID=120\nCLASS=greeter\nACTIVE=1\n")
	writeLogind(t, users, "1000", "NAME=anna\nSTATE=active\nSESSIONS=c1 3\n")
	writeLogind(t, sessions, "3", "UID=1000\nCLASS=user\nACTIVE=1\n")
	// A session id that is not a plain name is not read.
	writeLogind(t, users, "1001", "NAME=boris\nSTATE=online\nSESSIONS=../users/1000\n")
	got, err := LogindUsers(users, func(string) bool { return false })
	if err != nil {
		t.Fatal(err)
	}
	if len(got) != 1 || got[0].Name != "anna" {
		t.Fatalf("got %+v", got)
	}
}

func TestNoLogindMeansNobody(t *testing.T) {
	got, err := LogindUsers(filepath.Join(t.TempDir(), "missing"), func(string) bool { return false })
	if err != nil || len(got) != 0 {
		t.Fatalf("got %+v, %v", got, err)
	}
}

func TestAUserWithoutANameIsCalledByTheirID(t *testing.T) {
	dir := t.TempDir()
	writeLogind(t, dir, "1000", "STATE=active\n")
	got, _ := LogindUsers(dir, func(string) bool { return false })
	if len(got) != 1 || got[0].Name != "1000" {
		t.Fatalf("got %+v", got)
	}
}

func TestAdminGroups(t *testing.T) {
	for _, g := range []string{"sudo", "wheel", "admin"} {
		if !IsAdminGroup(g) {
			t.Errorf("%s should count", g)
		}
	}
	for _, g := range []string{"users", "adm", "staff", "Sudo", ""} {
		if IsAdminGroup(g) {
			t.Errorf("%s should not count", g)
		}
	}
}

// The files of Linux users are named by their ids, Windows users' by
// their SIDs; anything else never becomes a file.
func TestUserKeys(t *testing.T) {
	for _, k := range []string{"0", "1000", "4294967295", "S-1-5-21-1-2-3-1001"} {
		if !validUser(k) {
			t.Errorf("%q should be a user", k)
		}
	}
	for _, k := range []string{"", "01000", "-1", "1000.json", "../1000", "12345678901", "S-1-", "anna"} {
		if validUser(k) {
			t.Errorf("%q should not be a user", k)
		}
	}
}

func TestADirOfLinuxUsers(t *testing.T) {
	path := filepath.Join(t.TempDir(), "access")
	users := []Caller{{SID: "1000", Name: "anna"}, {SID: "1001", Name: "boris", Admin: true}}
	d, err := openDir(path, 47321, func() ([]Caller, error) { return users, nil }, plainOps)
	if err != nil {
		t.Fatal(err)
	}
	defer d.Close()
	for _, u := range users {
		f, err := Read(filepath.Join(path, u.SID+".json"))
		if err != nil {
			t.Fatal(err)
		}
		c, ok := d.Caller(f.Token)
		if !ok || c != u || f.Port != 47321 {
			t.Fatalf("%s: %+v %v %+v", u.SID, c, ok, f)
		}
	}
}
