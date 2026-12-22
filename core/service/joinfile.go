package service

import (
	"context"
	"crypto/rand"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"log"
	"net/http"
	"os"
	"strings"
	"time"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/joinkey"
	"github.com/ProAnima/nearspan/core/panel"
)

// A server that nobody sits at joins by itself: cloud-init (or whatever sets
// the machine up) leaves the link from the relay's panel in Options.JoinFile,
// and the service joins with it, waits for a network that is not there yet
// and deletes the file once it has joined (docs/server.md). The file is a
// secret like the key in it (sec-secret-store): it is never quoted, and it
// goes as soon as the relay has said that the key will not work either.
//
// The relay counts wrong keys by address, and all the machines behind one
// NAT share one: a key it refused is not tried again, by this run or by the
// next (JoinRefusedSuffix), and the machine waits for a new file.

// How the service asks again.
const (
	joinCheck = 5 * time.Second
	// joinHour spaces the attempts when only an administrator can change
	// the answer: a limit of the relay, its licence, a disabled user.
	joinHour = time.Hour
	// joinOut is how long a network this server is in wants a new key before
	// the file is that key: its server may only be in trouble for a moment.
	joinOut = 30 * time.Second
	// joinLimit is how long one attempt may take.
	joinLimit = 90 * time.Second
	// joinSettles is how long a file has to be left alone to count as written.
	joinSettles = 3 * time.Second
	joinNever   = 24 * 365 * time.Hour
)

// joinRetries space the attempts while the relay cannot be reached.
var joinRetries = []time.Duration{15 * time.Second, 30 * time.Second, time.Minute, 2 * time.Minute, 5 * time.Minute, 10 * time.Minute}

// JoinRefusedSuffix names the file that says why the last key was refused,
// without the key.
const JoinRefusedSuffix = ".refused"

// The states of a JoinStatus.
const (
	JoinWaiting = "waiting" // tried, or about to be; it is tried again
	JoinHeld    = "held"    // not tried: something on this machine is in the way
	JoinRefused = "refused" // the key is gone; a new file is needed
)

// JoinStatus is where joining with the file stands.
type JoinStatus struct {
	File  string    `json:"file"`
	State string    `json:"state"`
	Error string    `json:"error,omitempty"`
	Next  time.Time `json:"next,omitzero"`
}

// joinFile is the state of RunJoinFile; its fields are its goroutine's
// alone, but for status, which enroll.mu guards.
type joinFile struct {
	status *JoinStatus
	// text is the file tried last, fails how often in a row the relay was
	// not reached with it, next when it is tried again.
	text  string
	fails int
	next  time.Time
	// refused is a file that was refused and could not be deleted
	// (refusedKey), read once from the state folder.
	refused *refusedKey
	// out is since when the network this server is in wants a new key
	// (meshWantsKey).
	out time.Time
}

func (s *Service) setJoinStatus(state, text string, next time.Time) {
	var st *JoinStatus
	if state != "" {
		st = &JoinStatus{File: s.opts.JoinFile, State: state, Error: text, Next: next}
	}
	s.enroll.mu.Lock()
	defer s.enroll.mu.Unlock()
	if st != nil && (s.join.status == nil || s.join.status.State != state || s.join.status.Error != text) {
		log.Printf("service: joining with %s: %s %s", s.opts.JoinFile, state, text)
	}
	s.join.status = st
}

// RunJoinFile joins the private network with the key in Options.JoinFile,
// now or whenever the file comes. It returns when ctx ends, at once where
// there is no such file to look for: only a server has one.
func (s *Service) RunJoinFile(ctx context.Context) {
	if s.opts.JoinFile == "" || !s.serverMode.Load() {
		return
	}
	if why, err := os.ReadFile(s.opts.JoinFile + JoinRefusedSuffix); err == nil {
		s.setJoinStatus(JoinRefused, strings.TrimSpace(string(why)), time.Time{})
	}
	tick := time.NewTicker(joinCheck)
	defer tick.Stop()
	for {
		s.guard("join", func() { s.joinWithFile(ctx) })
		select {
		case <-ctx.Done():
			return
		case <-tick.C:
		}
	}
}

// joinWithFile is one look at the file.
func (s *Service) joinWithFile(ctx context.Context) {
	text, err := readJoinFile(s.opts.JoinFile)
	if errors.Is(err, os.ErrNotExist) {
		s.join.text, s.join.fails, s.join.next = "", 0, time.Time{}
		s.enroll.mu.Lock()
		if s.join.status != nil && s.join.status.State != JoinRefused {
			s.join.status = nil
		}
		s.enroll.mu.Unlock()
		return
	}
	if err != nil {
		s.setJoinStatus(JoinHeld, err.Error(), time.Time{})
		return
	}
	now := s.opts.Now()
	if text != s.join.text {
		// Another key: whatever the one before met is over.
		s.join.text, s.join.fails, s.join.next = text, 0, time.Time{}
		if text != "" && s.refusedBefore(text) {
			s.join.next = now.Add(joinNever)
			s.setJoinStatus(JoinRefused, s.join.refused.Why, time.Time{})
			return
		}
		if !written(s.opts.JoinFile) {
			// Somebody may be in the middle of writing it: half a key would be
			// refused and deleted under their hands. The next look decides.
			return
		}
	}
	if text == "" {
		s.setJoinStatus(JoinWaiting, "the file is empty: it holds the link from the relay's panel", time.Time{})
		return
	}
	if now.Before(s.join.next) {
		return
	}
	key, err := joinkey.Parse(text)
	if err == nil && key.Server == "" {
		err = errors.New("the relay's address is missing: the file holds the whole link from the relay's panel, or KEY@relay.example.com")
	}
	if err != nil {
		s.refuseJoinFile(err)
		return
	}
	s.enroll.joining.Lock()
	defer s.enroll.joining.Unlock()
	in := s.memberOf()
	if wants, _ := s.meshWantsKey(); in == "" || !wants {
		s.join.out = time.Time{}
	} else if in == key.Server {
		if s.join.out.IsZero() {
			s.join.out = now
		}
		if now.Sub(s.join.out) < joinOut {
			return
		}
		in = ""
	}
	switch {
	case in == key.Server && !s.meshRunning():
		// It has joined, but whether the network takes it in is not known
		// yet: the key is neither used nor thrown away.
		s.setJoinStatus(JoinWaiting, "", time.Time{})
		return
	case in == key.Server:
		log.Printf("service: this server is in the private network of %s already; the key in %s was not used", in, s.opts.JoinFile)
		s.dropJoinFile()
		return
	case in != "":
		s.setJoinStatus(JoinHeld, "this machine is in the private network of "+in+" already: nearspan-core leave takes it out", time.Time{})
		return
	}
	if s.opts.Preflight != nil {
		for _, p := range s.opts.Preflight() {
			if p.Blocks {
				s.join.next = now.Add(time.Minute)
				s.setJoinStatus(JoinHeld, p.Text, s.join.next)
				return
			}
		}
	}
	s.setJoinStatus(JoinWaiting, "", time.Time{})
	jctx, cancel := context.WithTimeout(ctx, joinLimit)
	defer cancel()
	err = s.enrollNow(jctx, EnrollRequest{Server: key.Server, Code: key.Code, Via: key.Via})
	if err == nil {
		log.Printf("service: this server joined %s with %s", key.Server, s.opts.JoinFile)
		return
	}
	if ctx.Err() != nil {
		return
	}
	wait, again := joinAgain(err, s.join.fails)
	if !again {
		s.refuseJoinFile(err)
		return
	}
	s.join.fails++
	s.join.next = s.opts.Now().Add(wait)
	s.setJoinStatus(JoinWaiting, err.Error(), s.join.next)
}

// joinAgain is when a key that did not work the fails-th time is worth
// another try, if ever.
func joinAgain(err error, fails int) (wait time.Duration, again bool) {
	for _, final := range []error{panel.ErrInvalidCode, panel.ErrServerKeySpent, panel.ErrServerModeRequired, ErrInvalidVia} {
		if errors.Is(err, final) {
			return 0, false
		}
	}
	var answer *panel.StatusError
	switch {
	case errors.Is(err, panel.ErrRateLimited), errors.Is(err, panel.ErrUnavailable), errors.Is(err, context.DeadlineExceeded):
		return max(joinRetries[min(fails, len(joinRetries)-1)], min(panel.RetryAfter(err), joinHour)), true
	case errors.Is(err, ErrLeft):
		// The machine was taken out, and the key file with it, if whoever did
		// it wanted that; if it is still there, it counts.
		return joinRetries[0], true
	case errors.As(err, &answer) && answer.Status == http.StatusBadRequest:
		return 0, false
	}
	// A limit of the relay, its licence, a disabled user; or this machine
	// could not keep what the relay gave it, and every attempt uses the key
	// up some more.
	return joinHour, true
}

// meshRunning: this machine is in the private network now, by the word of
// the network's server: the engine calls itself running without one too.
func (s *Service) meshRunning() bool {
	st := s.mesh.Load()
	return st != nil && st.BackendState == "Running" && st.Self != nil && st.Self.Online
}

// memberOf is the private network this server is in, "" when a key is what
// it needs: it never joined, the relay removed it, or it is a copy.
func (s *Service) memberOf() string {
	if s.machineCopied.Load() {
		return ""
	}
	s.enroll.mu.Lock()
	device, revoked := s.enroll.device, s.enroll.revoked
	s.enroll.mu.Unlock()
	s.mu.Lock()
	network := s.local.Network
	s.mu.Unlock()
	switch {
	case network != nil && network.Kind == contract.NetworkTailscale:
		return "Tailscale"
	case network != nil && network.ControlURL != "":
		return network.ControlURL
	case device != nil && !revoked:
		return device.PanelBase
	}
	return ""
}

// dropJoinFile deletes the file with the key and what was said about it: this
// server has joined.
func (s *Service) dropJoinFile() {
	if s.opts.JoinFile == "" {
		return
	}
	s.join.refused = nil
	for _, name := range []string{s.opts.JoinFile, s.opts.JoinFile + JoinRefusedSuffix, s.path(refusedFile)} {
		if err := os.Remove(name); err != nil && !errors.Is(err, os.ErrNotExist) {
			log.Printf("service: %v; delete it, it may hold a key", err)
		}
	}
	s.setJoinStatus("", "", time.Time{})
}

// refuseJoinFile deletes a key that will not work and keeps the reason.
func (s *Service) refuseJoinFile(why error) {
	s.setJoinStatus(JoinRefused, why.Error(), time.Time{})
	if err := writeFile(s.opts.JoinFile+JoinRefusedSuffix, []byte(why.Error()+"\n")); err != nil {
		log.Printf("service: %v", err)
	}
	if err := os.Remove(s.opts.JoinFile); err != nil {
		// It stays (a read-only disk): neither this run nor the next asks with
		// it again.
		log.Printf("service: %v; delete it, it may hold a key", err)
		s.join.next = s.opts.Now().Add(joinNever)
		s.keepRefused(s.join.text, why)
	}
}

// refusedFile remembers in the state folder a key file that was refused and
// could not be deleted.
const refusedFile = "join-refused.json"

// refusedKey tells that file from another by a salted hash.
type refusedKey struct {
	Salt string `json:"salt"`
	Hash string `json:"hash"`
	Why  string `json:"why"`
}

func (s *Service) keepRefused(text string, why error) {
	var salt [16]byte
	if _, err := rand.Read(salt[:]); err != nil {
		return
	}
	k := refusedKey{Salt: hex.EncodeToString(salt[:]), Why: why.Error()}
	k.Hash = machineHash(k.Salt, "join", text)
	s.join.refused = &k
	data, err := json.Marshal(k)
	if err == nil {
		err = writeFile(s.path(refusedFile), data)
	}
	if err != nil {
		log.Printf("service: %s: %v", refusedFile, err)
	}
}

// refusedBefore: this very file was refused, by this run or an earlier one.
func (s *Service) refusedBefore(text string) bool {
	if s.join.refused == nil {
		s.join.refused = &refusedKey{}
		if data, err := os.ReadFile(s.path(refusedFile)); err == nil {
			_ = json.Unmarshal(data, s.join.refused)
		}
	}
	return s.join.refused.Hash != "" && s.join.refused.Hash == machineHash(s.join.refused.Salt, "join", text)
}

// written: nobody has touched the file for a moment. A time in the future
// (a clock that is not set yet) says nothing; then the next look decides.
func written(path string) bool {
	info, err := os.Lstat(path)
	return err == nil && time.Since(info.ModTime()) > joinSettles
}

// readJoinFile reads the file, which is somebody else's text: a plain file,
// not a link to another, and no longer than a key can be.
func readJoinFile(path string) (string, error) {
	info, err := os.Lstat(path)
	if err != nil {
		return "", err
	}
	if !info.Mode().IsRegular() {
		return "", fmt.Errorf("%s is not a plain file", path)
	}
	f, err := os.Open(path)
	if err != nil {
		return "", err
	}
	defer f.Close()
	data, err := io.ReadAll(io.LimitReader(f, joinkey.MaxText+2))
	return strings.TrimSpace(string(data)), err
}
