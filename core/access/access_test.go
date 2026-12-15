package access

import (
	"os"
	"path/filepath"
	"slices"
	"sync"
	"testing"
	"time"
)

func TestParse(t *testing.T) {
	for _, tc := range []struct {
		in   string
		want File
		ok   bool
	}{
		{`{"port": 50123, "token": "abc"}`, File{Port: 50123, Token: "abc"}, true},
		{"{\"port\": 50123, \"token\": \"abc\"}\n", File{Port: 50123, Token: "abc"}, true},
		// A core up to 0.5: the bare token, on the old port.
		{"0123abcd\r\n", File{Port: DefaultPort, Token: "0123abcd"}, true},
		{`{"token": "abc"}`, File{Port: DefaultPort, Token: "abc"}, true},
		{``, File{}, false},
		{`{"port": 70000, "token": "abc"}`, File{}, false},
		{`{"port": 1, "token": ""}`, File{}, false},
		{`{"port": 1, "token": "a b"}`, File{}, false},
		{"two words", File{}, false},
		{`{"port": "x"}`, File{}, false},
	} {
		got, err := Parse([]byte(tc.in))
		if (err == nil) != tc.ok || got != tc.want {
			t.Errorf("Parse(%q) = %+v, %v", tc.in, got, err)
		}
	}
}

func TestWriteOwnerOnlyAndRead(t *testing.T) {
	path := filepath.Join(t.TempDir(), FileName)
	if err := WriteOwnerOnly(path, File{Port: 1234, Token: "t1"}); err != nil {
		t.Fatal(err)
	}
	if err := WriteOwnerOnly(path, File{Port: 4321, Token: "t2"}); err != nil {
		t.Fatal(err)
	}
	got, err := Read(path)
	if err != nil || got != (File{Port: 4321, Token: "t2"}) {
		t.Fatalf("Read = %+v, %v", got, err)
	}
	entries, _ := os.ReadDir(filepath.Dir(path))
	if len(entries) != 1 {
		t.Fatalf("a temporary file stayed: %v", entries)
	}
}

func TestSingle(t *testing.T) {
	if c, ok := Single("tok").Caller("tok"); !ok || !c.Admin {
		t.Fatal("the one token")
	}
	for _, wrong := range []string{"", "to", "tok2"} {
		if _, ok := Single("tok").Caller(wrong); ok {
			t.Errorf("%q accepted", wrong)
		}
	}
	if _, ok := (Nobody{}).Caller("tok"); ok {
		t.Error("Nobody accepted a token")
	}
}

const (
	anna = "S-1-5-21-1000-2000-3000-1001"
	boss = "S-1-5-21-1000-2000-3000-500"
)

// sessions is a fake list of the signed-in users (the seam of
// WTSEnumerateSessions and WTSQueryUserToken).
type sessions struct {
	mu   sync.Mutex
	list []Caller
}

func (s *sessions) set(list ...Caller) {
	s.mu.Lock()
	defer s.mu.Unlock()
	s.list = list
}

func (s *sessions) users() ([]Caller, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	return slices.Clone(s.list), nil
}

func readUser(t *testing.T, dir, sid string) (File, bool) {
	t.Helper()
	f, err := Read(filepath.Join(dir, sid+".json"))
	return f, err == nil
}

func TestDirGivesEveryUserATokenOfTheirOwn(t *testing.T) {
	path := filepath.Join(t.TempDir(), "access")
	if err := os.MkdirAll(path, 0o700); err != nil {
		t.Fatal(err)
	}
	// Left by a core before this one: dead tokens, a stray file.
	for _, name := range []string{anna + ".json", "S-1-5-21-9-9-9-1234.json", "junk.tmp"} {
		if err := os.WriteFile(filepath.Join(path, name), []byte(`{"port": 1, "token": "old"}`), 0o600); err != nil {
			t.Fatal(err)
		}
	}
	s := &sessions{}
	s.set(Caller{SID: anna, Name: `PC\anna`}, Caller{SID: boss, Name: `PC\boss`, Admin: true},
		Caller{SID: "../../evil", Name: "not a SID"})
	d, err := openDir(path, 50123, s.users, plainOps)
	if err != nil {
		t.Fatal(err)
	}
	entries, _ := os.ReadDir(path)
	var names []string
	for _, e := range entries {
		names = append(names, e.Name())
	}
	if !slices.Equal(names, []string{boss + ".json", anna + ".json"}) && !slices.Equal(names, []string{anna + ".json", boss + ".json"}) {
		t.Fatalf("the folder holds %v", names)
	}
	fa, _ := readUser(t, path, anna)
	fb, _ := readUser(t, path, boss)
	if fa.Port != 50123 || fb.Port != 50123 || fa.Token == fb.Token || fa.Token == "old" || len(fa.Token) != 64 {
		t.Fatalf("files: %+v %+v", fa, fb)
	}
	if c, ok := d.Caller(fa.Token); !ok || c.SID != anna || c.Admin {
		t.Fatalf("anna's token: %+v %v", c, ok)
	}
	if c, ok := d.Caller(fb.Token); !ok || c.SID != boss || !c.Admin || c.Name != `PC\boss` {
		t.Fatalf("boss's token: %+v %v", c, ok)
	}
	for _, wrong := range []string{"", "old", fa.Token[:63]} {
		if _, ok := d.Caller(wrong); ok {
			t.Errorf("%q accepted", wrong)
		}
	}

	// A second session of anna's as an administrator (she was added to
	// Administrators and signed in again): the same token, now an admin.
	s.set(Caller{SID: anna, Name: `PC\anna`}, Caller{SID: anna, Name: `PC\anna`, Admin: true},
		Caller{SID: boss, Name: `PC\boss`, Admin: true})
	if err := d.Sync(); err != nil {
		t.Fatal(err)
	}
	if again, _ := readUser(t, path, anna); again != fa {
		t.Fatalf("anna's file changed while she stayed signed in: %+v", again)
	}
	if c, _ := d.Caller(fa.Token); !c.Admin {
		t.Fatal("anna is an administrator in one of her sessions")
	}

	// Boss signs out: his file and token go; anna's stay.
	s.set(Caller{SID: anna, Name: `PC\anna`})
	if err := d.Sync(); err != nil {
		t.Fatal(err)
	}
	if _, ok := readUser(t, path, boss); ok {
		t.Fatal("the file of a user who signed out stayed")
	}
	if _, ok := d.Caller(fb.Token); ok {
		t.Fatal("the token of a user who signed out still works")
	}
	if _, ok := d.Caller(fa.Token); !ok {
		t.Fatal("anna lost her token")
	}
	// A file removed under her (by an administrator) comes back at the next
	// check, with the same token.
	_ = os.Remove(filepath.Join(path, anna+".json"))
	if err := d.Sync(); err != nil {
		t.Fatal(err)
	}
	if again, ok := readUser(t, path, anna); !ok || again != fa {
		t.Fatalf("anna's file: %+v %v", again, ok)
	}
	// Signing in again after signing out: a new token.
	s.set()
	_ = d.Sync()
	s.set(Caller{SID: anna, Name: `PC\anna`})
	_ = d.Sync()
	if again, _ := readUser(t, path, anna); again.Token == fa.Token {
		t.Fatal("a new sign-in kept the old token")
	}

	d.Close()
	if entries, _ := os.ReadDir(path); len(entries) != 0 {
		t.Fatalf("files stayed after the stop: %v", entries)
	}
	if _, ok := d.Caller(fa.Token); ok {
		t.Fatal("a token works after the stop")
	}
}

// Session events bring the files in line at once; a sign-out is looked at
// again a moment later, as the session may still be listed while it ends.
func TestDirWatchFollowsSessions(t *testing.T) {
	path := filepath.Join(t.TempDir(), "access")
	s := &sessions{}
	d, err := openDir(path, 1234, s.users, plainOps)
	if err != nil {
		t.Fatal(err)
	}
	events := make(chan SessionEvent)
	done := make(chan struct{})
	stopped := make(chan struct{})
	go func() {
		defer close(stopped)
		d.Watch(done, events, time.Hour, 50*time.Millisecond)
	}()
	waitFor := func(desc string, cond func() bool) {
		t.Helper()
		for deadline := time.Now().Add(5 * time.Second); time.Now().Before(deadline); time.Sleep(10 * time.Millisecond) {
			if cond() {
				return
			}
		}
		t.Fatalf("timed out: %s", desc)
	}

	s.set(Caller{SID: anna, Name: `PC\anna`})
	events <- SessionStarted
	waitFor("anna's file at her sign-in", func() bool { _, ok := readUser(t, path, anna); return ok })

	// The sign-out event comes while her session is still listed; the
	// recheck after it finds it gone.
	events <- SessionEnded
	s.set()
	waitFor("anna's file gone after her sign-out", func() bool { _, ok := readUser(t, path, anna); return !ok })

	close(done)
	<-stopped
}

// Windows refuses to remove a file an app is reading: the token dies at
// once, and the file goes at a later check.
func TestDirRemovesAFileThatWasOpen(t *testing.T) {
	path := filepath.Join(t.TempDir(), "access")
	s := &sessions{}
	s.set(Caller{SID: anna, Name: `PC\anna`})
	d, err := openDir(path, 1234, s.users, plainOps)
	if err != nil {
		t.Fatal(err)
	}
	f, _ := readUser(t, path, anna)
	open, err := os.Open(filepath.Join(path, anna+".json"))
	if err != nil {
		t.Fatal(err)
	}
	s.set()
	_ = d.Sync() // may fail to remove the file on Windows
	if _, ok := d.Caller(f.Token); ok {
		t.Fatal("the token of a user who signed out still works")
	}
	open.Close()
	if err := d.Sync(); err != nil {
		t.Fatal(err)
	}
	if _, ok := readUser(t, path, anna); ok {
		t.Fatal("the file stayed")
	}
}
