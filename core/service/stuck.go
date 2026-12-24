package service

import (
	"errors"
	"fmt"
	"log"
	"runtime/debug"
	"sync"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/engine"
)

// Starting and stopping an engine ends in the system's network driver, and
// a call into a driver may never return: on 24 December 2026 Windows hung
// while it removed the private network's adapter. The start that waited for
// the driver held the engine operations for good, so neither Off, nor a
// reconnect, nor a stop of the service got its turn. Nothing can take such a
// call back. What the core can do is stop waiting for it, leave alone the
// adapter it holds, and say so (Status.AdapterStuck).

// engineLimits is how long the engine operations are waited for.
type engineLimits struct {
	// start is for a start. A busy computer is slow, not stuck: every start
	// given up on doubles the time the next one gets, up to startMax, until
	// one succeeds.
	start, startMax time.Duration
	// off is how long a start may go on once the user pressed Off.
	off time.Duration
	// exit is how long one may go on once the core stops: a start cut short
	// leaves its routes and rules behind on Linux.
	exit time.Duration
	// close is for a stop, closeExit for each stop when the core itself
	// stops.
	close, closeExit time.Duration
	// shutdown is for the whole of Shutdown but the kill switch, and release
	// for taking that off: together less than the Windows service's
	// stopLimit and what the installer waits (30 s).
	shutdown, release time.Duration
}

var defaultLimits = engineLimits{
	start: time.Minute, startMax: 4 * time.Minute,
	off: 15 * time.Second, exit: 4 * time.Second,
	close: 15 * time.Second, closeExit: 5 * time.Second,
	shutdown: 14 * time.Second, release: 5 * time.Second,
}

// startFor is how long a start may take after slow ones were given up on.
func (l engineLimits) startFor(slow int32) time.Duration {
	limit := l.start
	for ; slow > 0 && limit < l.startMax; slow-- {
		limit *= 2
	}
	return min(limit, l.startMax)
}

var (
	// errAdapterHeld: an engine given up on still has the adapter.
	errAdapterHeld = errors.New("engine: the system still holds the network adapter of an earlier connection; a restart of the computer frees it")
	// errStartStuck: a start was given up on.
	errStartStuck = errors.New("engine: the start does not finish")
	// errClosing: nothing starts any more.
	errClosing = errors.New("service: the core is stopping")
)

// heldAdapters names the adapters of the engines given up on: a start or a
// stop of theirs has not returned.
type heldAdapters struct {
	mu    sync.Mutex
	names map[string]int
}

func (h *heldAdapters) add(name string) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.names == nil {
		h.names = map[string]int{}
	}
	h.names[name]++
}

func (h *heldAdapters) remove(name string) {
	h.mu.Lock()
	defer h.mu.Unlock()
	if h.names[name]--; h.names[name] <= 0 {
		delete(h.names, name)
	}
}

func (h *heldAdapters) has(name string) bool {
	h.mu.Lock()
	defer h.mu.Unlock()
	return h.names[name] > 0
}

func (h *heldAdapters) any() bool {
	h.mu.Lock()
	defer h.mu.Unlock()
	return len(h.names) > 0
}

// vpnAdapter names what a VPN engine on slot holds. Only Windows has two
// adapters to choose from; elsewhere one stuck engine is in the way of every
// other, on phones of the private network's too, which it carries.
func (s *Service) vpnAdapter(slot int) string {
	if s.opts.Platform == configgen.Windows {
		return configgen.TunName(slot)
	}
	return "vpn"
}

// meshAdapter names what the private network's own engine holds.
func (s *Service) meshAdapter() string {
	if configgen.MeshInVPN(s.opts.Platform) {
		return s.vpnAdapter(0)
	}
	return configgen.MeshAdapter
}

// startBounded runs start, which holds adapter, and waits for it no longer
// than it may take. An engine that comes up after that is stopped at once.
// giveUp (may be nil) ends the wait early.
func (s *Service) startBounded(adapter string, start func() (*engine.Engine, error), giveUp func(waited time.Duration) bool) (*engine.Engine, error) {
	if s.closing.Load() {
		return nil, errClosing
	}
	if s.stuck.has(adapter) {
		return nil, errAdapterHeld
	}
	type result struct {
		eng *engine.Engine
		err error
	}
	done := make(chan result, 1)
	go func() {
		var r result
		defer func() {
			// The callers' guard does not reach into this goroutine.
			if p := recover(); p != nil {
				log.Printf("engine start: recovered from panic: %v\n%s", p, debug.Stack())
				r = result{err: fmt.Errorf("engine: internal error: %v", p)}
			}
			done <- r
		}()
		r.eng, r.err = start()
	}()
	began := time.Now()
	timer := time.NewTimer(s.limits.startFor(s.slowStarts.Load()))
	defer timer.Stop()
	look := time.NewTicker(100 * time.Millisecond)
	defer look.Stop()
	for waiting := true; waiting; {
		select {
		case r := <-done:
			if r.err == nil {
				s.slowStarts.Store(0)
			}
			return r.eng, r.err
		case <-timer.C:
			s.slowStarts.Add(1)
			waiting = false
		case <-look.C:
			waited := time.Since(began)
			waiting = !(s.closing.Load() && waited > s.limits.exit) && (giveUp == nil || !giveUp(waited))
		}
	}
	s.stuck.add(adapter)
	log.Printf("engine: the start on %s did not finish in %s: no longer waited for", adapter, time.Since(began).Round(time.Second))
	go func() {
		r := <-done
		if r.eng != nil {
			_ = s.stopEngine(r.eng)
		}
		s.stuck.remove(adapter)
		log.Printf("engine: the start on %s ended after %s (%v): the adapter is free", adapter, time.Since(began).Round(time.Second), r.err)
		s.pokeSupervisor()
	}()
	return nil, errStartStuck
}

// offWaits ends a VPN start the user no longer wants, once it has taken
// longer than a start normally does: Off is waiting for its turn.
func (s *Service) offWaits(waited time.Duration) bool {
	return s.stopping.Load() > 0 && waited > s.limits.off
}

// closeEngine stops an engine on adapter, giving up waiting so a stuck stop
// cannot block everything after it. It reports whether the engine stopped.
func (s *Service) closeEngine(eng *engine.Engine, adapter string) bool {
	limit := s.limits.close
	if s.closing.Load() {
		limit = s.limits.closeExit
	}
	began := time.Now()
	done := make(chan struct{})
	go func() {
		defer close(done)
		s.guard("engine stop", func() { _ = s.stopEngine(eng) })
	}()
	timer := time.NewTimer(limit)
	defer timer.Stop()
	select {
	case <-done:
		return true
	case <-timer.C:
	}
	// Nothing else may use the adapter until the stop returns, if it does.
	s.stuck.add(adapter)
	s.setLastError(fmt.Sprintf("engine: stopping took longer than %s", limit))
	log.Printf("engine: the stop on %s did not finish in %s: no longer waited for", adapter, limit)
	go func() {
		<-done
		s.stuck.remove(adapter)
		log.Printf("engine: the stop on %s ended after %s: the adapter is free", adapter, time.Since(began).Round(time.Second))
		s.pokeSupervisor()
	}()
	return false
}

// waitLoop waits until the loops of an engine have returned after they were
// told to. One that does not is no reason to keep the engine running.
func (s *Service) waitLoop(done <-chan struct{}) {
	timer := time.NewTimer(s.limits.closeExit)
	defer timer.Stop()
	select {
	case <-done:
	case <-timer.C:
		log.Printf("engine: its loops did not end in %s: no longer waited for", s.limits.closeExit)
	}
}

// stuckError: a start failed because the system does not give an adapter.
func stuckError(err error) bool {
	return errors.Is(err, errAdapterHeld) || errors.Is(err, errStartStuck)
}

// lockOps takes opMu within limit.
func (s *Service) lockOps(limit time.Duration) bool {
	for deadline := time.Now().Add(limit); ; time.Sleep(20 * time.Millisecond) {
		if s.opMu.TryLock() {
			return true
		}
		if time.Now().After(deadline) {
			return false
		}
	}
}

// Shutdown stops everything when the core exits; unlike Stop it keeps the
// user's intent (in memory and in wantFile), so the next start reconnects.
//
// The kill switch comes off here, whatever became of the engines. On Windows
// its filters leave with the process, and a process with a thread stuck in a
// driver does not leave: nobody can end it, and the computer stayed without
// internet until it was restarted, next to a new core that could do nothing
// about it.
func (s *Service) Shutdown() error {
	s.closing.Store(true) // a start under way is not waited for
	s.mu.Lock()
	s.stopBlipLocked()
	s.mu.Unlock()
	stopped := make(chan struct{})
	go func() {
		defer close(stopped)
		if !s.lockOps(s.limits.shutdown) {
			return
		}
		defer s.opMu.Unlock()
		s.guard("shutdown", s.stopVPNOp)
		s.guard("shutdown", s.stopMeshOp)
	}()
	var err error
	select {
	case <-stopped:
	case <-time.After(s.limits.shutdown):
		err = errors.New("service: the engines did not stop in time")
	}
	return errors.Join(err, s.releaseKillSwitch())
}

// releaseKillSwitch takes the blocker off for good: nothing puts it back
// while this core lives.
func (s *Service) releaseKillSwitch() error {
	if s.opts.KillSwitch == nil {
		return nil
	}
	s.ksReleased.Store(true)
	done := make(chan struct{})
	go func() {
		defer close(done)
		s.applyKillSwitch()
	}()
	select {
	case <-done:
	case <-time.After(s.limits.release):
		return errors.New("service: the kill switch did not come off in time")
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.ksError != "" {
		return errors.New(s.ksError)
	}
	return nil
}
