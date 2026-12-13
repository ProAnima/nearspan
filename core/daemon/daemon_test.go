package daemon

import (
	"context"
	"net"
	"os"
	"path/filepath"
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
)

// A second core on a taken port gives up before it writes a token: on Apple
// the packet tunnel tries again and again while the app's core still holds
// the port, and the app must keep reading the token that works.
func TestRunOnTakenPortLeavesTheToken(t *testing.T) {
	taken, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		t.Fatal(err)
	}
	defer taken.Close()
	dir := t.TempDir()
	tokenPath := filepath.Join(dir, "api.token")
	if err := os.WriteFile(tokenPath, []byte("working"), 0o600); err != nil {
		t.Fatal(err)
	}

	err = Run(context.Background(), Options{StateDir: dir, Listen: taken.Addr().String(), Platform: configgen.Android})
	if err == nil {
		t.Fatal("Run on a taken port returned no error")
	}
	got, err := os.ReadFile(tokenPath)
	if err != nil || string(got) != "working" {
		t.Fatalf("token = %q, %v; want it untouched", got, err)
	}
}
