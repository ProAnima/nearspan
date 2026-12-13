//go:build windows

package main

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"golang.org/x/sys/windows"
)

func sddlOf(t *testing.T, path string) string {
	t.Helper()
	sd, err := windows.GetNamedSecurityInfo(path, windows.SE_FILE_OBJECT, windows.DACL_SECURITY_INFORMATION)
	if err != nil {
		t.Fatal(err)
	}
	return sd.String()
}

func setSDDL(t *testing.T, path, sddl string, protected bool) {
	t.Helper()
	sd, err := windows.SecurityDescriptorFromString(sddl)
	if err != nil {
		t.Fatal(err)
	}
	dacl, _, err := sd.DACL()
	if err != nil {
		t.Fatal(err)
	}
	info := windows.SECURITY_INFORMATION(windows.DACL_SECURITY_INFORMATION | windows.UNPROTECTED_DACL_SECURITY_INFORMATION)
	if protected {
		info = windows.DACL_SECURITY_INFORMATION | windows.PROTECTED_DACL_SECURITY_INFORMATION
	}
	if err := windows.SetNamedSecurityInfo(path, windows.SE_FILE_OBJECT, info, nil, nil, dacl, nil); err != nil {
		t.Fatal(err)
	}
}

// A file a user planted with their own entry loses it, and the folder holds
// exactly SYSTEM and Administrators, inherited by what is inside.
func TestProtectStateDirLeavesOnlySystemAndAdministrators(t *testing.T) {
	state := filepath.Join(t.TempDir(), "state")
	if err := os.MkdirAll(filepath.Join(state, "mesh"), 0o700); err != nil {
		t.Fatal(err)
	}
	planted := filepath.Join(state, "mesh", "key")
	if err := os.WriteFile(planted, []byte("x"), 0o600); err != nil {
		t.Fatal(err)
	}
	// Everyone may read it: an entry of the file's own.
	setSDDL(t, planted, "D:(A;;FR;;;WD)", false)
	t.Cleanup(func() {
		// The test runs without administrator rights: as the owner, give the
		// folder back to everyone so that the temporary folder can go.
		setSDDL(t, state, "D:PAI(A;OICI;FA;;;WD)", true)
	})

	if err := protectStateDir(state); err != nil {
		t.Fatal(err)
	}
	if got := sddlOf(t, state); got != "D:PAI(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)" {
		t.Fatalf("the folder: %s", got)
	}
	got := sddlOf(t, planted)
	if strings.Contains(got, ";WD)") || !strings.Contains(got, ";SY)") || !strings.Contains(got, ";BA)") {
		t.Fatalf("the planted file keeps an entry of its own or misses the folder's: %s", got)
	}
}
