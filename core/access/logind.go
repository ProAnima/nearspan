package access

import (
	"bufio"
	"errors"
	"os"
	"path/filepath"
	"strings"
)

// LogindUsers lists the users signed in to a Linux computer from the folder
// where systemd-logind keeps one file per user who has a session
// (/run/systemd/users/<uid>, lines KEY=VALUE). A user counts while their
// STATE is "active" (a session in front) or "online" (signed in, another
// session in front, or switched away from); "lingering" (only their
// services run) and "closing" (signing out) do not. admin tells whether a
// user may do everything (see Caller.Admin).
//
// The file names are the user ids; one that is not a plain number is
// skipped, so nothing from the folder becomes a path of its own.
func LogindUsers(dir string, admin func(uid string) bool) ([]Caller, error) {
	entries, err := os.ReadDir(dir)
	if errors.Is(err, os.ErrNotExist) {
		// No logind (a container, a system without systemd): nobody is
		// signed in as far as the service can tell.
		return nil, nil
	}
	if err != nil {
		return nil, err
	}
	var out []Caller
	for _, e := range entries {
		uid := e.Name()
		if !e.Type().IsRegular() || !uidPattern.MatchString(uid) {
			continue
		}
		fields, err := readLogindFile(filepath.Join(dir, uid))
		if err != nil {
			continue // signed out while this ran
		}
		switch fields["STATE"] {
		case "active", "online":
		default:
			continue
		}
		name := fields["NAME"]
		if name == "" {
			name = uid
		}
		out = append(out, Caller{SID: uid, Name: name, Admin: admin(uid)})
	}
	return out, nil
}

// readLogindFile reads the KEY=VALUE lines of a logind state file (at most
// 64 KiB: they hold a few lines).
func readLogindFile(path string) (map[string]string, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	fields := map[string]string{}
	sc := bufio.NewScanner(f)
	sc.Buffer(make([]byte, 4096), 64<<10)
	for sc.Scan() {
		k, v, ok := strings.Cut(sc.Text(), "=")
		if ok && !strings.HasPrefix(k, "#") {
			fields[k] = v
		}
	}
	return fields, sc.Err()
}

// adminGroups are the groups whose members may become root on the common
// Linux distributions: sudo (Debian, Ubuntu), wheel (Fedora, Arch,
// openSUSE), admin (old Ubuntu).
var adminGroups = map[string]bool{"sudo": true, "wheel": true, "admin": true}

// IsAdminGroup reports a group whose members count as administrators.
func IsAdminGroup(name string) bool { return adminGroups[name] }
