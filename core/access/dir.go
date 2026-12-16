package access

import (
	"crypto/subtle"
	"errors"
	"fmt"
	"log"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"
	"sync"
	"time"
)

// Dir keeps the access files of the system service: one per user signed
// in to the computer, readable by that user only, each with a token of its
// own. On Windows the file is <SID>.json (SYSTEM and Administrators read it
// too); on Linux <uid>.json (root reads it too). The folder lists nothing
// to users: they may only open their own file by its name.
//
// The users come from the interactive sessions (Users); Sync brings the
// files in line with them, Watch does so on every session event.
type Dir struct {
	path  string
	port  int
	users func() ([]Caller, error)
	ops   fileOps

	mu    sync.Mutex
	known map[string]entry // by SID
	// stale are files of users who signed out that could not be removed
	// yet (an app was reading one): tried again at every check. Their
	// tokens are dead already.
	stale map[string]bool
}

type entry struct {
	caller Caller
	token  string
}

// sidPattern is the shape of a SID as Windows writes it, uidPattern of a
// Linux user id; nothing else becomes a file name (sec-inj-path).
var (
	sidPattern = regexp.MustCompile(`^S-1-[0-9]+(-[0-9]+){1,15}$`)
	uidPattern = regexp.MustCompile(`^(0|[1-9][0-9]{0,9})$`)
)

// validUser reports a user key (Caller.SID) that may name a file.
func validUser(key string) bool { return sidPattern.MatchString(key) || uidPattern.MatchString(key) }

// OpenDir makes the folder only SYSTEM and Administrators may change (see
// prepareDir), removes every file a core before this one left there, and
// writes a file for every user signed in now. users lists the users of the
// interactive sessions (SessionUsers on Windows; tests give their own).
func OpenDir(path string, port int, users func() ([]Caller, error)) (*Dir, error) {
	return openDir(path, port, users, secureOps)
}

// fileOps make the folder and write a user's file: with the access lists
// of the Windows service (secureOps), or as plain files of their owner
// (plainOps: the tests of the logic, which run without administrator
// rights).
type fileOps struct {
	prepare func(path string) error
	write   func(path, sid string, data []byte) error
}

var (
	secureOps = fileOps{prepare: prepareDir, write: writeUserFile}
	plainOps  = fileOps{
		prepare: func(path string) error { return os.MkdirAll(path, 0o700) },
		write: func(path, _ string, data []byte) error {
			f, err := Parse(data)
			if err != nil {
				return err
			}
			return WriteOwnerOnly(path, f)
		},
	}
)

func openDir(path string, port int, users func() ([]Caller, error), ops fileOps) (*Dir, error) {
	if port < 1 || port > 65535 {
		return nil, fmt.Errorf("access: port %d is out of range", port)
	}
	if err := ops.prepare(path); err != nil {
		return nil, err
	}
	d := &Dir{path: path, port: port, users: users, ops: ops, known: map[string]entry{}, stale: map[string]bool{}}
	if err := d.clear(); err != nil {
		return nil, err
	}
	if err := d.Sync(); err != nil {
		// The files come at the next session event or check.
		log.Printf("access: %v", err)
	}
	return d, nil
}

// clear removes everything in the folder: files of an earlier core, whose
// tokens are dead. Entries are removed one by one, never followed: a link
// is removed as a link (the folder lets nobody but SYSTEM and
// Administrators create one, see prepareDir).
func (d *Dir) clear() error {
	entries, err := os.ReadDir(d.path)
	if err != nil {
		return err
	}
	var errs []error
	for _, e := range entries {
		if err := os.Remove(filepath.Join(d.path, e.Name())); err != nil && !errors.Is(err, os.ErrNotExist) {
			errs = append(errs, err)
		}
	}
	return errors.Join(errs...)
}

func (d *Dir) file(sid string) string {
	return filepath.Join(d.path, sid+".json")
}

// Sync writes a file for every signed-in user who has none and removes the
// files of users with no session left. A user keeps their token while
// they have a session; signing in again after signing out gives a new one.
func (d *Dir) Sync() error {
	list, err := d.users()
	if err != nil {
		return fmt.Errorf("access: the signed-in users: %w", err)
	}
	now := map[string]Caller{}
	for _, c := range list {
		if !validUser(c.SID) {
			continue
		}
		// Two sessions of one user: an administrator if either says so.
		if prev, ok := now[c.SID]; ok {
			c.Admin = c.Admin || prev.Admin
			if c.Name == "" {
				c.Name = prev.Name
			}
		}
		now[c.SID] = c
	}

	d.mu.Lock()
	defer d.mu.Unlock()
	var errs []error
	for sid, e := range d.known {
		if _, ok := now[sid]; ok {
			continue
		}
		delete(d.known, sid)
		d.stale[sid] = true
		log.Printf("access: %s signed out: their token no longer works, their file goes", e.caller.Name)
	}
	for sid := range d.stale {
		if _, back := now[sid]; back {
			delete(d.stale, sid) // signed in again: a new file is written below
			continue
		}
		if err := removeFile(d.file(sid)); err != nil {
			errs = append(errs, err)
			continue
		}
		delete(d.stale, sid)
	}
	sids := make([]string, 0, len(now))
	for sid := range now {
		sids = append(sids, sid)
	}
	slices.Sort(sids)
	for _, sid := range sids {
		c := now[sid]
		e, ok := d.known[sid]
		if ok {
			e.caller = c // the name or the membership may have changed
			d.known[sid] = e
			if _, err := os.Stat(d.file(sid)); err == nil {
				continue
			}
		} else {
			token, err := NewToken()
			if err != nil {
				return err
			}
			e = entry{caller: c, token: token}
		}
		if err := d.ops.write(d.file(sid), sid, File{Port: d.port, Token: e.token}.encode()); err != nil {
			errs = append(errs, fmt.Errorf("access file of %s: %w", c.Name, err))
			continue
		}
		if !ok {
			log.Printf("access: wrote the access file of %s (administrator: %v)", c.Name, c.Admin)
		}
		d.known[sid] = e
	}
	return errors.Join(errs...)
}

// removeFile removes path. Windows refuses while a reader has the file
// open: a few tries.
func removeFile(path string) error {
	var err error
	for attempt := 0; attempt < 10; attempt++ {
		if err = os.Remove(path); err == nil || errors.Is(err, os.ErrNotExist) {
			return nil
		}
		time.Sleep(20 * time.Millisecond)
	}
	return err
}

// Caller finds the user a token was given to.
func (d *Dir) Caller(token string) (Caller, bool) {
	if token == "" {
		return Caller{}, false
	}
	d.mu.Lock()
	defer d.mu.Unlock()
	// Compared with every token in constant time: the answer does not tell
	// how much of a guess was right.
	var found Caller
	ok := false
	for _, e := range d.known {
		if subtle.ConstantTimeCompare([]byte(token), []byte(e.token)) == 1 {
			found, ok = e.caller, true
		}
	}
	return found, ok
}

// Close removes every user's file: the tokens die with the core.
func (d *Dir) Close() {
	d.mu.Lock()
	defer d.mu.Unlock()
	for sid := range d.known {
		_ = removeFile(d.file(sid))
	}
	for sid := range d.stale {
		_ = removeFile(d.file(sid))
	}
	d.known = map[string]entry{}
	d.stale = map[string]bool{}
}

// SessionEvent is what Windows tells the service of a session (Linux
// tells nothing: the files follow logind's list at every check).
type SessionEvent int

const (
	// SessionStarted: a sign-in, an unlock, a connect to a session.
	SessionStarted SessionEvent = iota
	// SessionEnded: a sign-out; the session may still be listed for a
	// moment.
	SessionEnded
)

// Watch keeps the files in line until events is closed or done ends: at
// every event, again a few seconds after a sign-out (a session that ends
// is still listed while it does), and every interval in case an event was
// missed.
func (d *Dir) Watch(done <-chan struct{}, events <-chan SessionEvent, interval time.Duration, afterEnd ...time.Duration) {
	if len(afterEnd) == 0 {
		afterEnd = []time.Duration{3 * time.Second, 15 * time.Second}
	}
	tick := time.NewTicker(interval)
	defer tick.Stop()
	// A recheck that fires after Watch returned finds nobody to tell and
	// is dropped.
	recheck := make(chan struct{}, 1)
	check := func() {
		if err := d.Sync(); err != nil {
			log.Print(err)
		}
	}
	for {
		select {
		case <-done:
			return
		case ev, ok := <-events:
			if !ok {
				return
			}
			check()
			if ev == SessionEnded {
				for _, after := range afterEnd {
					time.AfterFunc(after, func() {
						select {
						case recheck <- struct{}{}:
						default:
						}
					})
				}
			}
		case <-recheck:
			check()
		case <-tick.C:
			check()
		}
	}
}

// Names lists the users who have a file now (for tests and the log).
func (d *Dir) Names() []string {
	d.mu.Lock()
	defer d.mu.Unlock()
	var out []string
	for _, e := range d.known {
		out = append(out, e.caller.Name)
	}
	slices.SortFunc(out, strings.Compare)
	return out
}
