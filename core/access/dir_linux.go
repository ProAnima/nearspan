//go:build linux && !android

package access

import (
	"errors"
	"fmt"
	"os"
	"os/user"
	"path/filepath"
	"strconv"
	"syscall"
)

// The Linux service (systemd, running as root) keeps the access files in a
// folder of its runtime directory, /run/nearspan/access: only root may
// change it and it lists nothing to anyone else (0711), so a user may open
// their own file by its name and nothing more. Each file belongs to its
// user, mode 0400. /run is a tmpfs: the files go with a restart of the
// computer, as their tokens do.
const (
	runtimeDir       = "/run/nearspan"
	serverRuntimeDir = "/run/nearspan-server"
)

// ServiceDir is the Linux service's folder of access files.
func ServiceDir() string { return filepath.Join(runtimeDir, "access") }

// ServerDir is the folder of access files of a server install
// (nearspan-server.service).
func ServerDir() string { return filepath.Join(serverRuntimeDir, "access") }

// RootOnly lists the one user of a server install: root, signed in or not.
// Its commands run from cron, cloud-init or `pct exec`, where logind knows
// no session, and nobody else has any business with a server's network.
func RootOnly() ([]Caller, error) {
	return []Caller{{SID: "0", Name: "root", Admin: true}}, nil
}

// OwnServiceFile is the access file the Linux service gives the user this
// process runs as.
func OwnServiceFile() string {
	return filepath.Join(ServiceDir(), strconv.Itoa(os.Getuid())+".json")
}

// prepareDir makes the folder (and /run/nearspan) if needed and checks that
// both are real folders of this process's user (root) that nobody else may
// change; then sets 0711 on the access folder. A folder someone else made
// or a link in their place is refused, not followed.
func prepareDir(path string) error {
	for _, dir := range []string{filepath.Dir(path), path} {
		if err := os.Mkdir(dir, 0o711); err != nil && !errors.Is(err, os.ErrExist) {
			return err
		}
		if err := checkOwnDir(dir); err != nil {
			return err
		}
	}
	return os.Chmod(path, 0o711)
}

// checkOwnDir: dir is a folder, not a link, owned by this process's user
// and writable by nobody else.
func checkOwnDir(dir string) error {
	info, err := os.Lstat(dir)
	if err != nil {
		return err
	}
	st, ok := info.Sys().(*syscall.Stat_t)
	if !ok || !info.IsDir() {
		return fmt.Errorf("access: %s is not a folder", dir)
	}
	if int(st.Uid) != os.Geteuid() {
		return fmt.Errorf("access: %s belongs to user %d, not to the service", dir, st.Uid)
	}
	if info.Mode().Perm()&0o022 != 0 {
		return fmt.Errorf("access: others may write to %s", dir)
	}
	return nil
}

// writeUserFile writes the file of user uid: a new file next to it (never
// one that exists, never through a link), given to the user with mode 0400,
// then put in place in one step.
func writeUserFile(path, uid string, data []byte) error {
	if !uidPattern.MatchString(uid) {
		return fmt.Errorf("access: %q is not a user id", uid)
	}
	id, err := strconv.Atoi(uid)
	if err != nil {
		return err
	}
	f, err := Parse(data)
	if err != nil {
		return err
	}
	tmp := path + ".new"
	_ = os.Remove(tmp)
	out, err := os.OpenFile(tmp, os.O_WRONLY|os.O_CREATE|os.O_EXCL|syscall.O_NOFOLLOW, 0o400)
	if err != nil {
		return err
	}
	_, werr := out.Write(f.encode())
	if werr == nil {
		werr = out.Chown(id, -1)
	}
	if werr == nil {
		werr = out.Chmod(0o400)
	}
	if cerr := out.Close(); werr == nil {
		werr = cerr
	}
	if werr != nil {
		_ = os.Remove(tmp)
		return werr
	}
	return os.Rename(tmp, path)
}

// SessionUsers lists the users signed in to the computer, as systemd-logind
// knows them.
func SessionUsers() ([]Caller, error) { return LogindUsers("/run/systemd/users", isAdmin) }

// isAdmin: root, or a member of a group whose members may become root
// (IsAdminGroup). The groups come from the system's user database.
func isAdmin(uid string) bool {
	if uid == "0" {
		return true
	}
	u, err := user.LookupId(uid)
	if err != nil {
		return false
	}
	gids, err := u.GroupIds()
	if err != nil {
		return false
	}
	for _, gid := range gids {
		if g, err := user.LookupGroupId(gid); err == nil && IsAdminGroup(g.Name) {
			return true
		}
	}
	return false
}
