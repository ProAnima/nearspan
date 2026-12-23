//go:build linux && !android

package servercli

import (
	"os"
	"path/filepath"
	"testing"
)

func TestTheSessionIsFoundAboveSudo(t *testing.T) {
	const connection = "100.64.0.9 50000 100.64.0.7 22"
	proc := t.TempDir()
	put := func(pid, environ, stat string) {
		dir := filepath.Join(proc, pid)
		if err := os.MkdirAll(dir, 0o700); err != nil {
			t.Fatal(err)
		}
		for name, text := range map[string]string{"environ": environ, "stat": stat} {
			if text != "" {
				if err := os.WriteFile(filepath.Join(dir, name), []byte(text), 0o600); err != nil {
					t.Fatal(err)
				}
			}
		}
	}
	put("30", "HOME=/root\x00", "30 (sudo) S 20 30 20 0")
	put("20", "HOME=/home/a\x00SSH_CONNECTION="+connection+"\x00", "20 (a ) (b) S 10 20 20 0")
	put("10", "", "10 (sshd) S 1 10 10 0")
	put("50", "", "50 (bash) S 40 50 50 0")
	put("40", "TERM=linux\x00", "40 (login) S 1 40 40 0")
	for pid, want := range map[int]string{30: connection, 20: connection, 10: "", 50: "", 1: "", 99: ""} {
		if got := sessionAbove(proc, pid); got != want {
			t.Errorf("above %d: %q, want %q", pid, got, want)
		}
	}
	t.Setenv(sshConnection, connection)
	if got := SSHSession(); got != connection {
		t.Errorf("its own: %q", got)
	}
}
