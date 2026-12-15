//go:build windows

package access

import (
	"errors"
	"fmt"
	"log"
	"os"
	"path/filepath"
	"strconv"
	"time"
	"unsafe"

	"golang.org/x/sys/windows"
)

// dirSDDL is the access folder's whole access list: SYSTEM and
// Administrators, full control, inherited by what is inside; Authenticated
// Users may pass through it (traverse) and nothing else: no listing, no
// creating, no reading of a file. Nothing comes from %ProgramData%, where
// users may create files.
const dirSDDL = "D:P(A;OICI;FA;;;SY)(A;OICI;FA;;;BA)(A;;0x100020;;;AU)"

// fileSDDL is a user's access file's whole access list: SYSTEM and
// Administrators, full control; the user (%s, their SID), read.
const fileSDDL = "D:P(A;;FA;;;SY)(A;;FA;;;BA)(A;;FR;;;%s)"

func securityAttributes(sddl string) (*windows.SecurityAttributes, error) {
	sd, err := windows.SecurityDescriptorFromString(sddl)
	if err != nil {
		return nil, err
	}
	return &windows.SecurityAttributes{
		Length:             uint32(unsafe.Sizeof(windows.SecurityAttributes{})),
		SecurityDescriptor: sd,
	}, nil
}

// prepareDir makes path the access folder with exactly dirSDDL. A folder
// that is created gets it at its creation, so there is no moment in which a
// user could put a file or a link into it. A folder that is there already
// is kept only if SYSTEM or Administrators own it and it is no link (an
// earlier start made it); then it gets dirSDDL again. Anything else (a
// user made it, or a link to elsewhere) is moved aside, never entered, and
// the folder is made anew (sec-inj-path).
func prepareDir(path string) error {
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	sa, err := securityAttributes(dirSDDL)
	if err != nil {
		return err
	}
	name, err := windows.UTF16PtrFromString(path)
	if err != nil {
		return err
	}
	for attempt := 0; attempt < 3; attempt++ {
		err := windows.CreateDirectory(name, sa)
		if err == nil {
			return nil
		}
		if !errors.Is(err, windows.ERROR_ALREADY_EXISTS) {
			return fmt.Errorf("access: create %s: %w", path, err)
		}
		trusted, err := trustedDir(path)
		if err != nil {
			return err
		}
		if trusted {
			return setDACL(path, dirSDDL)
		}
		aside := path + ".untrusted-" + strconv.FormatInt(time.Now().UnixNano(), 36)
		from, _ := windows.UTF16PtrFromString(path)
		to, _ := windows.UTF16PtrFromString(aside)
		if err := windows.MoveFileEx(from, to, 0); err != nil {
			return fmt.Errorf("access: move the untrusted %s aside: %w", path, err)
		}
		log.Printf("access: %s was not made by this service; moved to %s", path, aside)
	}
	return fmt.Errorf("access: %s keeps coming back", path)
}

// trustedDir: path is a folder of its own (not a link or a junction) owned
// by SYSTEM or Administrators. The link is looked at itself, not followed.
func trustedDir(path string) (bool, error) {
	name, err := windows.UTF16PtrFromString(path)
	if err != nil {
		return false, err
	}
	attrs, err := windows.GetFileAttributes(name)
	if err != nil {
		return false, err
	}
	if attrs&windows.FILE_ATTRIBUTE_DIRECTORY == 0 || attrs&windows.FILE_ATTRIBUTE_REPARSE_POINT != 0 {
		return false, nil
	}
	// Opened without following a reparse point: the owner of this very
	// folder.
	h, err := windows.CreateFile(name, windows.READ_CONTROL, windows.FILE_SHARE_READ|windows.FILE_SHARE_WRITE|windows.FILE_SHARE_DELETE,
		nil, windows.OPEN_EXISTING, windows.FILE_FLAG_BACKUP_SEMANTICS|windows.FILE_FLAG_OPEN_REPARSE_POINT, 0)
	if err != nil {
		return false, err
	}
	defer windows.CloseHandle(h)
	sd, err := windows.GetSecurityInfo(h, windows.SE_FILE_OBJECT, windows.OWNER_SECURITY_INFORMATION)
	if err != nil {
		return false, err
	}
	owner, _, err := sd.Owner()
	if err != nil || owner == nil {
		return false, err
	}
	return owner.IsWellKnown(windows.WinLocalSystemSid) || owner.IsWellKnown(windows.WinBuiltinAdministratorsSid), nil
}

func setDACL(path, sddl string) error {
	sd, err := windows.SecurityDescriptorFromString(sddl)
	if err != nil {
		return err
	}
	dacl, _, err := sd.DACL()
	if err != nil {
		return err
	}
	if err := windows.SetNamedSecurityInfo(path, windows.SE_FILE_OBJECT,
		windows.DACL_SECURITY_INFORMATION|windows.PROTECTED_DACL_SECURITY_INFORMATION, nil, nil, dacl, nil); err != nil {
		return fmt.Errorf("access: protect %s: %w", path, err)
	}
	return nil
}

// writeUserFile writes a user's access file: a new file that has the
// user's access list from its creation (fileSDDL), then put in place of the
// old one in one step, so the user never reads half a file and nobody else
// can read it at any moment.
func writeUserFile(path, sid string, data []byte) error {
	if !sidPattern.MatchString(sid) {
		return fmt.Errorf("access: %q is not a SID", sid)
	}
	sa, err := securityAttributes(fmt.Sprintf(fileSDDL, sid))
	if err != nil {
		return err
	}
	tmp := path + ".tmp"
	_ = os.Remove(tmp) // left by a core that stopped halfway
	tmpName, err := windows.UTF16PtrFromString(tmp)
	if err != nil {
		return err
	}
	h, err := windows.CreateFile(tmpName, windows.GENERIC_WRITE, 0, sa, windows.CREATE_NEW, windows.FILE_ATTRIBUTE_NORMAL, 0)
	if err != nil {
		return err
	}
	f := os.NewFile(uintptr(h), tmp)
	_, werr := f.Write(data)
	cerr := f.Close()
	if err := errors.Join(werr, cerr); err != nil {
		_ = os.Remove(tmp)
		return err
	}
	to, err := windows.UTF16PtrFromString(path)
	if err != nil {
		return err
	}
	// The user's app may be reading the old file just now: a few tries.
	for attempt := 0; ; attempt++ {
		err = windows.MoveFileEx(tmpName, to, windows.MOVEFILE_REPLACE_EXISTING|windows.MOVEFILE_WRITE_THROUGH)
		if err == nil || attempt == 9 {
			break
		}
		time.Sleep(50 * time.Millisecond)
	}
	if err != nil {
		_ = os.Remove(tmp)
		return err
	}
	return nil
}

// SessionUsers lists the users signed in to the computer: the user of
// every session Windows has a token for (the console, Remote Desktop, a
// user switched away from). Session 0 and the sign-in screen have none.
// The service runs as SYSTEM, which WTSQueryUserToken needs.
func SessionUsers() ([]Caller, error) {
	var info *windows.WTS_SESSION_INFO
	var n uint32
	if err := windows.WTSEnumerateSessions(0, 0, 1, &info, &n); err != nil {
		return nil, err
	}
	defer windows.WTSFreeMemory(uintptr(unsafe.Pointer(info)))
	var out []Caller
	for _, s := range unsafe.Slice(info, n) {
		var t windows.Token
		if err := windows.WTSQueryUserToken(s.SessionID, &t); err != nil {
			continue // no user in this session
		}
		c, err := UserOfToken(t)
		t.Close()
		if err != nil {
			log.Printf("access: the user of session %d: %v", s.SessionID, err)
			continue
		}
		out = append(out, c)
	}
	return out, nil
}

// UserOfToken is the user an access token belongs to: their SID, their
// name, and whether they are an administrator of this computer. With UAC
// an administrator's session has a filtered token in which Administrators
// is for denying only; its linked (elevated) token has it: they could
// elevate anyway, so they count as one.
func UserOfToken(t windows.Token) (Caller, error) {
	tu, err := t.GetTokenUser()
	if err != nil {
		return Caller{}, err
	}
	c := Caller{SID: tu.User.Sid.String()}
	c.Name = c.SID
	if account, domain, _, err := tu.User.Sid.LookupAccount(""); err == nil {
		c.Name = domain + `\` + account
	}
	c.Admin = inAdministrators(t)
	if !c.Admin {
		if linked, err := t.GetLinkedToken(); err == nil {
			c.Admin = inAdministrators(linked)
			linked.Close()
		}
	}
	return c, nil
}

// inAdministrators: the token has BUILTIN\Administrators enabled.
func inAdministrators(t windows.Token) bool {
	groups, err := t.GetTokenGroups()
	if err != nil {
		return false
	}
	for _, g := range groups.AllGroups() {
		if g.Sid.IsWellKnown(windows.WinBuiltinAdministratorsSid) && g.Attributes&windows.SE_GROUP_ENABLED != 0 {
			return true
		}
	}
	return false
}

// ServiceDir is the Windows service's folder of access files.
func ServiceDir() string {
	base := os.Getenv("ProgramData")
	if base == "" {
		base = `C:\ProgramData`
	}
	return filepath.Join(base, "Nearspan", "access")
}

// OwnServiceFile is the access file the Windows service gives the user
// this process runs as; "" when that user is not known.
func OwnServiceFile() string {
	tu, err := windows.GetCurrentProcessToken().GetTokenUser()
	if err != nil {
		return ""
	}
	sid := tu.User.Sid.String()
	if !sidPattern.MatchString(sid) {
		return ""
	}
	return filepath.Join(ServiceDir(), sid+".json")
}
