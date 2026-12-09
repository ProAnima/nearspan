//go:build windows

package rdp

import (
	"context"
	"errors"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

type fakeReg struct {
	strings map[string]string
	dwords  map[string]uint32
	writes  []string
}

func (f *fakeReg) ReadString(key, name string) (string, error) {
	if v, ok := f.strings[name]; ok {
		return v, nil
	}
	return "", errors.New("missing")
}

func (f *fakeReg) ReadDWORD(key, name string) (uint32, error) {
	if v, ok := f.dwords[name]; ok {
		return v, nil
	}
	return 0, errors.New("missing")
}

func (f *fakeReg) WriteDWORD(key, name string, value uint32) error {
	f.dwords[name] = value
	f.writes = append(f.writes, name)
	return nil
}

type fakeSystem struct {
	calls        []string
	running      bool
	rule         bool
	builtinJSON  string
	builtinClose bool
	ping         bool
	// members holds accounts in Remote Desktop Users; envs records runEnv calls.
	members map[string]bool
	admins  map[string]bool
	envs    [][]string
	// noPassword holds local accounts without a password.
	noPassword map[string]bool
}

// runEnv emulates groupScript: the account arrives only in the environment.
func (s *fakeSystem) runEnv(_ context.Context, env []string, name string, args ...string) ([]byte, error) {
	s.envs = append(s.envs, env)
	vars := map[string]string{}
	for _, kv := range env {
		k, v, _ := strings.Cut(kv, "=")
		vars[k] = v
	}
	user := vars["NEARSPAN_RDP_USER"]
	if strings.Contains(strings.Join(args, " "), user) {
		return nil, errors.New("account name leaked into the script text")
	}
	short := user[strings.LastIndex(user, "\\")+1:]
	if vars["NEARSPAN_RDP_ADD"] == "1" && !s.admins[short] {
		s.members[short] = true
	}
	out := "denied"
	if s.admins[short] || s.members[short] {
		out = "allowed"
	}
	if s.noPassword[short] {
		out += "\npassword:none"
	}
	return []byte(out), nil
}

func (s *fakeSystem) run(_ context.Context, name string, args ...string) ([]byte, error) {
	line := name + " " + strings.Join(args, " ")
	s.calls = append(s.calls, line)
	switch {
	case strings.HasPrefix(line, "sc.exe query"):
		if s.running {
			return []byte("STATE : 4 RUNNING"), nil
		}
		return []byte("STATE : 1 STOPPED"), nil
	case strings.HasPrefix(line, "sc.exe start"):
		s.running = true
		return []byte("START_PENDING"), nil
	case strings.Contains(line, "show rule") && strings.Contains(line, PingRuleName):
		if s.ping {
			return []byte("Protocol: ICMPv4"), nil
		}
		return []byte("No rules match the specified criteria."), errors.New("exit 1")
	case strings.Contains(line, "add rule") && strings.Contains(line, PingRuleName):
		s.ping = true
		return []byte("Ok."), nil
	case strings.Contains(line, "delete rule") && strings.Contains(line, PingRuleName):
		s.ping = false
		return []byte("Deleted 2 rule(s)."), nil
	case strings.Contains(line, "show rule"):
		if s.rule {
			return []byte("LocalPort: 3389"), nil
		}
		return []byte("No rules match the specified criteria."), errors.New("exit 1")
	case strings.Contains(line, "add rule"):
		s.rule = true
		return []byte("Ok."), nil
	case strings.Contains(line, "delete rule"):
		s.rule = false
		return []byte("Deleted 2 rule(s)."), nil
	case strings.Contains(line, "set rule"):
		s.builtinClose = true
		return []byte("Updated 3 rule(s)."), nil
	case strings.HasPrefix(name, "powershell"):
		return []byte(s.builtinJSON), nil
	}
	return nil, errors.New("unexpected command: " + line)
}

func newTestManager(t *testing.T, edition string, deny uint32) (*WindowsManager, *fakeReg, *fakeSystem) {
	reg := &fakeReg{strings: map[string]string{"EditionID": edition}, dwords: map[string]uint32{"fDenyTSConnections": deny, "UserAuthentication": 0}}
	sys := &fakeSystem{builtinJSON: `[["Any"],["Any"]]`, members: map[string]bool{}, admins: map[string]bool{}}
	m := &WindowsManager{run: sys.run, runEnv: sys.runEnv, reg: reg, markFile: filepath.Join(t.TempDir(), "mark"),
		dial:     func() bool { return sys.running && reg.dwords["fDenyTSConnections"] == 0 },
		elevated: func() bool { return true }}
	return m, reg, sys
}

func TestHomeEditionCannotHostRDP(t *testing.T) {
	m, _, _ := newTestManager(t, "Core", 1)
	st, err := m.Status(context.Background(), "")
	if err != nil || st.Supported {
		t.Fatalf("Windows Home must be unsupported: %+v %v", st, err)
	}
	if err := m.Allow(context.Background(), ""); !errors.Is(err, ErrUnsupported) {
		t.Fatalf("Allow on Home must fail with ErrUnsupported, got %v", err)
	}
}

func TestAllowEnablesEverythingWithMeshOnlyRules(t *testing.T) {
	m, reg, sys := newTestManager(t, "Professional", 1)
	if err := m.Allow(context.Background(), ""); err != nil {
		t.Fatal(err)
	}
	if reg.dwords["fDenyTSConnections"] != 0 || reg.dwords["UserAuthentication"] != 1 {
		t.Fatalf("registry not set: %+v", reg.dwords)
	}
	adds, pings := 0, 0
	for _, c := range sys.calls {
		if strings.Contains(c, "add rule") && strings.Contains(c, PingRuleName) {
			pings++
			if !strings.Contains(c, "remoteip="+MeshRemote) || !strings.Contains(c, "protocol=icmp") {
				t.Fatalf("ping rule must admit mesh addresses only: %s", c)
			}
			continue
		}
		if strings.Contains(c, "add rule") {
			adds++
			if !strings.Contains(c, "remoteip="+MeshRemote) || !strings.Contains(c, "localport=3389") {
				t.Fatalf("rule must admit mesh addresses only: %s", c)
			}
		}
		if strings.Contains(c, "set rule") {
			t.Fatal("Allow must never touch the built-in rules")
		}
	}
	if adds != 2 || pings != 2 {
		t.Fatalf("expected TCP and UDP rules plus ICMPv4/v6, got %d and %d", adds, pings)
	}
	st, _ := m.Status(context.Background(), "")
	if !st.Allowed || !st.BuiltinOpen || !st.PingRule || !st.Listening {
		t.Fatalf("expected allowed with built-in rules still reported open: %+v", st)
	}
}

func TestDisallowOnlyUndoesWhatNearspanDid(t *testing.T) {
	// RDP was already enabled by the user: Disallow removes our rule only.
	m, reg, _ := newTestManager(t, "Professional", 0)
	if err := m.Allow(context.Background(), ""); err != nil {
		t.Fatal(err)
	}
	if err := m.Disallow(context.Background()); err != nil {
		t.Fatal(err)
	}
	if reg.dwords["fDenyTSConnections"] != 0 {
		t.Fatal("must not disable RDP the user had enabled before")
	}

	// RDP was off: Nearspan enabled it, so Disallow turns it off again.
	m2, reg2, sys2 := newTestManager(t, "Professional", 1)
	_ = m2.Allow(context.Background(), "")
	if _, err := os.Stat(m2.markFile); err != nil {
		t.Fatal("marker must record that Nearspan enabled RDP")
	}
	if err := m2.Disallow(context.Background()); err != nil {
		t.Fatal(err)
	}
	if reg2.dwords["fDenyTSConnections"] != 1 || sys2.rule {
		t.Fatalf("expected RDP off and rule removed: %+v rule=%v", reg2.dwords, sys2.rule)
	}
}

func TestCloseBuiltinUsesLocaleIndependentGroup(t *testing.T) {
	m, _, sys := newTestManager(t, "Professional", 0)
	if err := m.CloseBuiltin(context.Background()); err != nil {
		t.Fatal(err)
	}
	if !sys.builtinClose || !strings.Contains(sys.calls[len(sys.calls)-1], "group="+BuiltinGroup) {
		t.Fatalf("unexpected calls %v", sys.calls)
	}
}

func TestParseRemoteAddresses(t *testing.T) {
	cases := map[string]bool{
		``:                                 false,
		`null`:                             false,
		`"Any"`:                            true,
		`["LocalSubnet"]`:                  false,
		`[["LocalSubnet"],["Any"]]`:        true,
		`[["100.64.0.0/255.192.0.0"]]`:     false,
		`["100.64.0.0/255.192.0.0","Any"]`: true,
	}
	for in, want := range cases {
		if got := parseRemoteAddresses([]byte(in)); got != want {
			t.Errorf("%q: got %v want %v", in, got, want)
		}
	}
}

// TestLiveStatusReadOnly reads the real state of this PC without changing it.
// Run with NEARSPAN_LIVE=1.
func TestLiveStatusReadOnly(t *testing.T) {
	if os.Getenv("NEARSPAN_LIVE") != "1" {
		t.Skip("set NEARSPAN_LIVE=1 to read this PC's RDP state")
	}
	st, err := NewWindows(t.TempDir()).Status(context.Background(), os.Getenv("USERNAME"))
	if err != nil {
		t.Fatal(err)
	}
	t.Logf("live RDP status: %+v", st)
}

func TestAllowLetsTheAccountSignInRemotely(t *testing.T) {
	m, _, sys := newTestManager(t, "Professional", 1)
	st, _ := m.Status(context.Background(), `PC\Анна`)
	if st.UserAllowed || st.User != `PC\Анна` {
		t.Fatalf("a plain user must not be allowed before setup: %+v", st)
	}
	if err := m.Allow(context.Background(), `PC\Анна`); err != nil {
		t.Fatal(err)
	}
	if !sys.members["Анна"] {
		t.Fatal("account must join Remote Desktop Users")
	}
	st, _ = m.Status(context.Background(), `PC\Анна`)
	if !st.UserAllowed {
		t.Fatalf("expected user allowed: %+v", st)
	}
}

func TestAllowSkipsGroupForAdministrators(t *testing.T) {
	m, _, sys := newTestManager(t, "Professional", 0)
	sys.admins["owner"] = true
	if err := m.Allow(context.Background(), "owner"); err != nil {
		t.Fatal(err)
	}
	if sys.members["owner"] {
		t.Fatal("administrators can already sign in; must not be added to the group")
	}
	if st, _ := m.Status(context.Background(), "owner"); !st.UserAllowed {
		t.Fatal("administrator must be reported allowed")
	}
}

func TestAllowRejectsSuspiciousAccountNames(t *testing.T) {
	m, _, sys := newTestManager(t, "Professional", 0)
	for _, bad := range []string{"a;whoami", "x' ; Remove-Item", "$(calc)", "a`b", "a|b", "a\nb"} {
		if err := m.Allow(context.Background(), bad); err == nil {
			t.Fatalf("%q must be rejected", bad)
		}
	}
	if len(sys.envs) != 0 {
		t.Fatal("no PowerShell call may run for a rejected name")
	}
}

func TestDisallowRemovesPingRule(t *testing.T) {
	m, _, sys := newTestManager(t, "Professional", 0)
	_ = m.Allow(context.Background(), "")
	if err := m.Disallow(context.Background()); err != nil {
		t.Fatal(err)
	}
	if sys.ping || sys.rule {
		t.Fatal("both mesh rules must be removed")
	}
}

func TestChangesNeedAdministrator(t *testing.T) {
	m, reg, sys := newTestManager(t, "Professional", 1)
	m.elevated = func() bool { return false }
	for name, err := range map[string]error{
		"allow":         m.Allow(context.Background(), ""),
		"disallow":      m.Disallow(context.Background()),
		"close-builtin": m.CloseBuiltin(context.Background()),
	} {
		if !errors.Is(err, ErrNeedsAdmin) {
			t.Fatalf("%s without rights: got %v", name, err)
		}
	}
	if len(reg.writes) != 0 || sys.rule || sys.ping {
		t.Fatal("nothing may change without administrator rights")
	}
	if st, err := m.Status(context.Background(), ""); err != nil || !st.Supported {
		t.Fatalf("status must still work without rights: %+v %v", st, err)
	}
}

// An account without a password cannot sign in over Remote Desktop: the
// status says so, so the app can tell the user before they try.
func TestStatusReportsAnAccountWithoutAPassword(t *testing.T) {
	m, _, sys := newTestManager(t, "Professional", 0)
	sys.admins = map[string]bool{"ivan": true, "olga": true}
	sys.noPassword = map[string]bool{"ivan": true}
	st, err := m.Status(context.Background(), `PC\ivan`)
	if err != nil || !st.UserAllowed || !st.UserNoPassword {
		t.Fatalf("ivan has no password: %+v %v", st, err)
	}
	st, _ = m.Status(context.Background(), `PC\olga`)
	if !st.UserAllowed || st.UserNoPassword {
		t.Fatalf("olga has one: %+v", st)
	}
}
