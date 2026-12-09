//go:build windows

package rdp

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"os"
	"os/exec"
	"path/filepath"
	"strings"
	"syscall"
	"time"

	"golang.org/x/sys/windows"
	"golang.org/x/sys/windows/registry"
)

const (
	tsKey      = `SYSTEM\CurrentControlSet\Control\Terminal Server`
	rdpTcpKey  = `SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp`
	versionKey = `SOFTWARE\Microsoft\Windows NT\CurrentVersion`
)

// Runner executes a system tool and returns its combined output.
type Runner func(ctx context.Context, name string, args ...string) ([]byte, error)

// Registry is the slice of the registry the manager touches.
type Registry interface {
	ReadString(key, name string) (string, error)
	ReadDWORD(key, name string) (uint32, error)
	WriteDWORD(key, name string, value uint32) error
}

// WindowsManager implements Manager with the registry, sc and netsh.
type WindowsManager struct {
	run Runner
	// runEnv runs a tool with extra environment variables.
	runEnv func(ctx context.Context, env []string, name string, args ...string) ([]byte, error)
	// dial checks the RDP listener; nil dials 127.0.0.1:3389 (tests replace it).
	dial func() bool
	// elevated reports administrator rights; nil asks the process token.
	elevated func() bool
	reg      Registry
	// markFile records that Nearspan turned RDP on, so Disallow only undoes
	// what it did and never disables an RDP setup the user had before.
	markFile string
}

// NewWindows returns a manager that keeps its marker in stateDir.
func NewWindows(stateDir string) *WindowsManager {
	return &WindowsManager{run: execRunner, runEnv: execRunnerEnv, reg: systemRegistry{}, markFile: filepath.Join(stateDir, "rdp-enabled-by-nearspan")}
}

func (m *WindowsManager) Status(ctx context.Context, user string) (Status, error) {
	var st Status
	edition, err := m.reg.ReadString(versionKey, "EditionID")
	if err != nil {
		return st, fmt.Errorf("rdp: read edition: %w", err)
	}
	st.Edition = edition
	st.Supported = SupportsHosting(edition)
	if deny, err := m.reg.ReadDWORD(tsKey, "fDenyTSConnections"); err == nil {
		st.RDPEnabled = deny == 0
	}
	if nla, err := m.reg.ReadDWORD(rdpTcpKey, "UserAuthentication"); err == nil {
		st.NLA = nla == 1
	}
	if out, err := m.run(ctx, "sc.exe", "query", "TermService"); err == nil {
		st.ServiceRunning = strings.Contains(string(out), "RUNNING")
	}
	if out, err := m.run(ctx, "netsh.exe", "advfirewall", "firewall", "show", "rule", "name="+RuleName); err == nil {
		st.MeshRule = strings.Contains(string(out), "3389")
	}
	if open, err := m.builtinOpen(ctx); err == nil {
		st.BuiltinOpen = open
	}
	if out, err := m.run(ctx, "netsh.exe", "advfirewall", "firewall", "show", "rule", "name="+PingRuleName); err == nil {
		st.PingRule = strings.Contains(strings.ToLower(string(out)), "icmp")
	}
	if user != "" && ValidUser(user) {
		st.User = user
		st.UserAllowed, st.UserNoPassword = m.userInfo(ctx, user)
	}
	st.Listening = m.listening()
	st.Allowed = st.Supported && st.RDPEnabled && st.ServiceRunning && st.MeshRule
	return st, nil
}

// groupScript checks or grants remote sign-in through well-known SIDs, so it
// works on every Windows language. The account name arrives in an
// environment variable, never inside the script text.
const groupScript = `$u = $env:NEARSPAN_RDP_USER
$short = ($u -split '\\')[-1]
function Has($sid) { @(Get-LocalGroupMember -SID $sid -ErrorAction SilentlyContinue | Where-Object { ($_.Name -split '\\')[-1] -ieq $short }).Count -gt 0 }
if ($env:NEARSPAN_RDP_ADD -eq '1' -and -not (Has 'S-1-5-32-544') -and -not (Has 'S-1-5-32-555')) {
  Add-LocalGroupMember -SID 'S-1-5-32-555' -Member $u -ErrorAction Stop
}
if ((Has 'S-1-5-32-544') -or (Has 'S-1-5-32-555')) { 'allowed' } else { 'denied' }
$lu = Get-LocalUser -Name $short -ErrorAction SilentlyContinue
if ($lu -and -not $lu.PasswordLastSet -and "$($lu.PrincipalSource)" -eq 'Local') { 'password:none' }`

func (m *WindowsManager) userGroup(ctx context.Context, user string, add bool) (bool, error) {
	flag := "0"
	if add {
		flag = "1"
	}
	out, err := m.runEnv(ctx, []string{"NEARSPAN_RDP_USER=" + user, "NEARSPAN_RDP_ADD=" + flag},
		"powershell.exe", "-NoProfile", "-NonInteractive", "-Command", groupScript)
	if err != nil {
		return false, fmt.Errorf("%v: %s", err, strings.TrimSpace(string(out)))
	}
	return strings.Contains(string(out), "allowed"), nil
}

// userInfo reports whether the account may sign in remotely and whether it
// lacks a password (a local account without one cannot sign in over RDP).
func (m *WindowsManager) userInfo(ctx context.Context, user string) (allowed, noPassword bool) {
	out, err := m.runEnv(ctx, []string{"NEARSPAN_RDP_USER=" + user, "NEARSPAN_RDP_ADD=0"},
		"powershell.exe", "-NoProfile", "-NonInteractive", "-Command", groupScript)
	if err != nil {
		return false, false
	}
	return strings.Contains(string(out), "allowed"), strings.Contains(string(out), "password:none")
}

// EnsurePeerRule lets devices of the private network reach the core's peer
// info on port (and nothing else can: the rule admits mesh addresses only).
func EnsurePeerRule(ctx context.Context, port int) error {
	if out, err := execRunner(ctx, "netsh.exe", "advfirewall", "firewall", "show", "rule", "name="+PeerRuleName); err == nil &&
		strings.Contains(string(out), fmt.Sprint(port)) {
		return nil
	}
	out, err := execRunner(ctx, "netsh.exe", "advfirewall", "firewall", "add", "rule",
		"name="+PeerRuleName, "dir=in", "action=allow", "protocol=TCP", "localport="+fmt.Sprint(port),
		"remoteip="+MeshRemote, "profile=any")
	if err != nil {
		return fmt.Errorf("rdp: add peer info rule: %w: %s", err, strings.TrimSpace(string(out)))
	}
	return nil
}

// listening reports whether the RDP listener accepts connections locally.
func (m *WindowsManager) listening() bool {
	if m.dial != nil {
		return m.dial()
	}
	conn, err := net.DialTimeout("tcp", "127.0.0.1:3389", 2*time.Second)
	if err != nil {
		return false
	}
	conn.Close()
	return true
}

// builtinOpen asks PowerShell for enabled inbound rules of the Remote
// Desktop group whose remote address is not restricted.
func (m *WindowsManager) builtinOpen(ctx context.Context) (bool, error) {
	script := fmt.Sprintf(`Get-NetFirewallRule -Group '%s' -Direction Inbound -ErrorAction SilentlyContinue | `+
		`Where-Object { $_.Enabled -eq 'True' -and $_.Action -eq 'Allow' } | `+
		`ForEach-Object { ($_ | Get-NetFirewallAddressFilter).RemoteAddress } | ConvertTo-Json -Compress`, BuiltinGroup)
	out, err := m.run(ctx, "powershell.exe", "-NoProfile", "-NonInteractive", "-Command", script)
	if err != nil {
		return false, err
	}
	return parseRemoteAddresses(out), nil
}

// parseRemoteAddresses reports whether any rule admits any address.
func parseRemoteAddresses(out []byte) bool {
	text := strings.TrimSpace(string(out))
	if text == "" || text == "null" {
		return false
	}
	var items []any
	if err := json.Unmarshal([]byte(text), &items); err != nil {
		var single any
		if json.Unmarshal([]byte(text), &single) != nil {
			return false
		}
		items = []any{single}
	}
	for _, item := range items {
		switch v := item.(type) {
		case string:
			if strings.EqualFold(v, "Any") {
				return true
			}
		case []any:
			for _, x := range v {
				if s, ok := x.(string); ok && strings.EqualFold(s, "Any") {
					return true
				}
			}
		}
	}
	return false
}

func (m *WindowsManager) Allow(ctx context.Context, user string) error {
	if user != "" && !ValidUser(user) {
		return fmt.Errorf("rdp: invalid account name %q", user)
	}
	st, err := m.Status(ctx, "")
	if err != nil {
		return err
	}
	if !st.Supported {
		return ErrUnsupported
	}
	if !m.isElevated() {
		return ErrNeedsAdmin
	}
	if !st.RDPEnabled {
		if err := m.reg.WriteDWORD(tsKey, "fDenyTSConnections", 0); err != nil {
			return fmt.Errorf("rdp: enable Remote Desktop: %w", err)
		}
		_ = os.WriteFile(m.markFile, []byte("1"), 0o600)
	}
	if !st.NLA {
		if err := m.reg.WriteDWORD(rdpTcpKey, "UserAuthentication", 1); err != nil {
			return fmt.Errorf("rdp: require NLA: %w", err)
		}
	}
	if !st.ServiceRunning {
		if out, err := m.run(ctx, "sc.exe", "start", "TermService"); err != nil && !strings.Contains(string(out), "1056") {
			return fmt.Errorf("rdp: start TermService: %w: %s", err, strings.TrimSpace(string(out)))
		}
	}
	if !st.MeshRule {
		for _, proto := range []string{"TCP", "UDP"} {
			out, err := m.run(ctx, "netsh.exe", "advfirewall", "firewall", "add", "rule",
				"name="+RuleName, "dir=in", "action=allow", "protocol="+proto, "localport=3389",
				"remoteip="+MeshRemote, "profile=any")
			if err != nil {
				return fmt.Errorf("rdp: add firewall rule: %w: %s", err, strings.TrimSpace(string(out)))
			}
		}
	}
	if !st.PingRule {
		for _, proto := range []string{"icmpv4:8,any", "icmpv6:128,any"} {
			out, err := m.run(ctx, "netsh.exe", "advfirewall", "firewall", "add", "rule",
				"name="+PingRuleName, "dir=in", "action=allow", "protocol="+proto, "remoteip="+MeshRemote, "profile=any")
			if err != nil {
				return fmt.Errorf("rdp: add ping rule: %w: %s", err, strings.TrimSpace(string(out)))
			}
		}
	}
	if user != "" {
		if _, err := m.userGroup(ctx, user, true); err != nil {
			return fmt.Errorf("rdp: allow %s to sign in remotely: %w", user, err)
		}
	}
	return nil
}

func (m *WindowsManager) isElevated() bool {
	if m.elevated != nil {
		return m.elevated()
	}
	return windows.GetCurrentProcessToken().IsElevated()
}

func (m *WindowsManager) Disallow(ctx context.Context) error {
	if !m.isElevated() {
		return ErrNeedsAdmin
	}
	out, err := m.run(ctx, "netsh.exe", "advfirewall", "firewall", "delete", "rule", "name="+RuleName)
	if err != nil && !strings.Contains(string(out), "No rules match") {
		return fmt.Errorf("rdp: remove firewall rule: %w: %s", err, strings.TrimSpace(string(out)))
	}
	_, _ = m.run(ctx, "netsh.exe", "advfirewall", "firewall", "delete", "rule", "name="+PingRuleName)
	if _, err := os.Stat(m.markFile); err == nil {
		if err := m.reg.WriteDWORD(tsKey, "fDenyTSConnections", 1); err != nil {
			return fmt.Errorf("rdp: disable Remote Desktop: %w", err)
		}
		_ = os.Remove(m.markFile)
	}
	return nil
}

// CloseBuiltin disables Windows' own Remote Desktop rules so that only the
// mesh-only rule admits RDP. Only called on an explicit user action.
func (m *WindowsManager) CloseBuiltin(ctx context.Context) error {
	if !m.isElevated() {
		return ErrNeedsAdmin
	}
	out, err := m.run(ctx, "netsh.exe", "advfirewall", "firewall", "set", "rule",
		"group="+BuiltinGroup, "new", "enable=no")
	if err != nil {
		return fmt.Errorf("rdp: close built-in rules: %w: %s", err, strings.TrimSpace(string(out)))
	}
	return nil
}

func execRunnerEnv(ctx context.Context, env []string, name string, args ...string) ([]byte, error) {
	cmd := exec.CommandContext(ctx, name, args...)
	cmd.Env = append(os.Environ(), env...)
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	return cmd.CombinedOutput()
}

func execRunner(ctx context.Context, name string, args ...string) ([]byte, error) {
	cmd := exec.CommandContext(ctx, name, args...)
	cmd.SysProcAttr = &syscall.SysProcAttr{HideWindow: true}
	return cmd.CombinedOutput()
}

type systemRegistry struct{}

func (systemRegistry) ReadString(key, name string) (string, error) {
	k, err := registry.OpenKey(registry.LOCAL_MACHINE, key, registry.QUERY_VALUE)
	if err != nil {
		return "", err
	}
	defer k.Close()
	v, _, err := k.GetStringValue(name)
	return v, err
}

func (systemRegistry) ReadDWORD(key, name string) (uint32, error) {
	k, err := registry.OpenKey(registry.LOCAL_MACHINE, key, registry.QUERY_VALUE)
	if err != nil {
		return 0, err
	}
	defer k.Close()
	v, _, err := k.GetIntegerValue(name)
	return uint32(v), err
}

func (systemRegistry) WriteDWORD(key, name string, value uint32) error {
	k, err := registry.OpenKey(registry.LOCAL_MACHINE, key, registry.SET_VALUE)
	if err != nil {
		if errors.Is(err, registry.ErrNotExist) {
			return fmt.Errorf("registry key %s not found", key)
		}
		return err
	}
	defer k.Close()
	return k.SetDWordValue(name, value)
}
