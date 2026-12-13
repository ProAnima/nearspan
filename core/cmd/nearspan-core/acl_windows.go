//go:build windows

package main

import (
	"fmt"
	"io/fs"
	"path/filepath"

	"golang.org/x/sys/windows"
)

// stateDACL is the state folder's whole access list: SYSTEM and
// Administrators, full control, for the folder and everything in it; nothing
// inherited from %ProgramData% (where users may read and create files).
const stateDACL = "D:PAI(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)"

// protectStateDir leaves the state folder (device token, mesh keys, the
// settings with route credentials) to SYSTEM and Administrators only. The
// caller has made Administrators the owner of the folder and of everything
// in it, so the entries below can be written whatever a user put there.
//
// The order keeps every step at most as open as the step before: first
// everything inside drops its own entries and inherits from the folder as
// the folder is now (after an earlier install: already only SYSTEM and
// Administrators), then the folder gets exactly stateDACL in one call, which
// the files inherit. A failure in between leaves the old protection in place;
// nothing is reset to what %ProgramData% allows. A folder a user made before
// the first install is open until the last step, as it was before it.
func protectStateDir(state string) error {
	inherit, err := windows.SecurityDescriptorFromString("D:AI")
	if err != nil {
		return err
	}
	onlyInherited, _, err := inherit.DACL()
	if err != nil {
		return err
	}
	err = filepath.WalkDir(state, func(path string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if path == state {
			return nil
		}
		// An empty access list of its own, not protected: the item keeps
		// only what it inherits.
		if err := windows.SetNamedSecurityInfo(path, windows.SE_FILE_OBJECT,
			windows.DACL_SECURITY_INFORMATION|windows.UNPROTECTED_DACL_SECURITY_INFORMATION,
			nil, nil, onlyInherited, nil); err != nil {
			return fmt.Errorf("reset the rights of %s: %w", path, err)
		}
		return nil
	})
	if err != nil {
		return err
	}
	sd, err := windows.SecurityDescriptorFromString(stateDACL)
	if err != nil {
		return err
	}
	dacl, _, err := sd.DACL()
	if err != nil {
		return err
	}
	if err := windows.SetNamedSecurityInfo(state, windows.SE_FILE_OBJECT,
		windows.DACL_SECURITY_INFORMATION|windows.PROTECTED_DACL_SECURITY_INFORMATION,
		nil, nil, dacl, nil); err != nil {
		return fmt.Errorf("protect state directory %s: %w", state, err)
	}
	return nil
}
