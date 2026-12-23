//go:build linux && !android

package access

import "testing"

// A server's access file is root's alone and lies apart from the desktop
// install's (sec-auth-object).
func TestAServersAccessIsRootsAlone(t *testing.T) {
	if ServerDir() != "/run/nearspan-server/access" {
		t.Fatalf("folder %s", ServerDir())
	}
	users, err := RootOnly()
	if err != nil || len(users) != 1 || users[0].SID != "0" || !users[0].Admin {
		t.Fatalf("users %+v %v", users, err)
	}
}
