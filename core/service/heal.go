package service

import (
	"bytes"
	"context"
	"fmt"
	"log"
	"net"
	"net/url"
	"os"
	"runtime"
	"slices"
	"strconv"
	"strings"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/engine"
	"github.com/ProAnima/nearspan/core/failover"
)

// A VPN that says it runs while nothing goes through it used to stay so until
// the person turned it off and on, or restarted the computer. The healer does
// that for them. It acts only on what is certain: the VPN has carried nothing
// for healAfter and one of its servers answers past it, so neither the
// network nor the servers are the reason.
//
// It takes each step once in an outage, the mildest first: the VPN's engine
// starts anew; then the core itself, if whoever started it starts it again
// (Options.Restart). With the kill switch on the second step is left out: the
// blocker lives in the core, and the internet would be open until the next
// core puts it back. So it is while an engine is stuck (stuck.go): its
// process would not leave, and keep the next one from starting. What is left
// then is to say so (Status.NotRecovering).
var (
	healTick  = 10 * time.Second
	healAfter = 2 * time.Minute // until the first step
	healAgain = 3 * time.Minute // from one step to the next
	// healAsk is how often the servers are asked while none answers, and
	// healDial how long they are given.
	healAsk  = time.Minute
	healDial = 5 * time.Second
	// checksHang: the DNS check runs at least every dnsCheckEvery and ends
	// by dnsTimeout; one that is this late does not come back.
	checksHang = 4 * time.Minute
)

// healRestartGap is the least time between two restarts of the core by the
// healer, over its runs (healFile): a fault a restart does not cure must not
// become a restart every few minutes.
const healRestartGap = 6 * time.Hour

const (
	healFile = "healed-at"
	// stallLog holds what the core was doing when the healer stepped in,
	// for whoever looks for the reason; the one before is kept as .1.
	stallLog = "stall.log"
	// stallStacks bounds the goroutines' stacks in it.
	stallStacks = 4 << 20
)

// health is what the healer sees of the VPN.
type health int

const (
	healthOff     health = iota // off, or paused: nothing to heal
	healthUnknown               // starting, or no network: too early to tell
	healthGood
	healthSick
	healthHangs // sick, and its own checks do not come back either
)

// healer is the state of RunHealer.
type healer struct {
	last  time.Time // the previous look
	since time.Time // sick since (zero: not)
	iface string    // on this network
	step  int       // steps taken in this outage
	at    time.Time // the last step
	asked time.Time // the servers were last asked
}

// RunHealer watches the VPN and steps in when it does not recover by itself.
// It has a loop of its own, so that a supervisor that hangs does not take it
// along. It returns when ctx ends; on phones, where the system starts and
// stops the VPN's adapter, at once.
func (s *Service) RunHealer(ctx context.Context) {
	if !configgen.IsDesktop(s.opts.Platform) || s.serverMode.Load() {
		return
	}
	ticker := time.NewTicker(healTick)
	defer ticker.Stop()
	h := &healer{}
	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
			s.guard("healer", func() { s.heal(ctx, h) })
		}
	}
}

// heal takes one look and, when it is time, one step.
func (s *Service) heal(ctx context.Context, h *healer) {
	now := s.opts.Now().Round(0)
	slept := !h.last.IsZero() && now.Sub(h.last) > healTick+resumeGap
	h.last = now
	state, reason, iface, eng := s.health(now)
	if slept || state == healthOff || state == healthGood || (iface != "" && h.iface != "" && iface != h.iface) {
		// Well, off, awake again or on another network: what comes is
		// another outage.
		if state == healthGood && h.step > 0 {
			log.Printf("healer: the VPN works again")
		}
		*h = healer{last: now}
		s.notRecovering.Store(false)
	}
	if state != healthSick && state != healthHangs {
		return
	}
	if h.since.IsZero() {
		h.since, h.iface = now, iface
	}
	switch h.step {
	case 0:
		if now.Sub(h.since) < healAfter {
			return
		}
	case 1:
		if now.Sub(h.at) < healAgain {
			return
		}
	default:
		return
	}
	if state != healthHangs {
		if now.Sub(h.asked) < healAsk {
			return
		}
		h.asked = now
		if !s.serverAnswers(ctx, eng) {
			return // the network's or the servers' fault: nothing to restart for
		}
	}
	h.step++
	s.noteStall(now, reason)
	switch {
	case h.step == 1:
		log.Printf("healer: %s: the VPN starts anew", reason)
		s.restartVPN()
	case s.mayRestartCore(now):
		log.Printf("healer: %s after the VPN started anew: the core restarts", reason)
		s.opts.Restart()
	default:
		log.Printf("healer: %s after the VPN started anew: nothing more to try", reason)
		s.notRecovering.Store(true)
	}
	h.at = s.opts.Now().Round(0)
	h.last = h.at
}

// health reads the state of the VPN, why it is sick, the network it is on
// and its engine.
func (s *Service) health(now time.Time) (health, string, string, *engine.Engine) {
	s.mu.Lock()
	eng, ctrl, iface := s.engine, s.ctrl, s.netIface
	off := !s.want.Load() || s.paused != "" || s.serverMode.Load()
	dnsError, dnsWorked, checked, ticked := s.dnsError, s.dnsWorked, s.dnsChecked, s.lastTick
	s.mu.Unlock()
	switch {
	case off:
		return healthOff, "", iface, nil
	case eng == nil || ctrl == nil || iface == "":
		return healthUnknown, "", iface, nil
	case now.Sub(checked) > checksHang:
		return healthHangs, "the checks of the VPN do not come back", iface, eng
	case !ticked.IsZero() && now.Sub(ticked) > checksHang:
		return healthHangs, "the supervisor does not come back", iface, eng
	}
	switch snap := ctrl.Snapshot(); {
	case snap.Mode == failover.ModeReconnecting:
		return healthSick, "no route answers, a server does", iface, eng
	case dnsError != "":
		return healthSick, "names do not resolve through the VPN, a server answers", iface, eng
	case snap.Mode == failover.ModeStarting || !dnsWorked:
		return healthUnknown, "", iface, eng
	}
	return healthGood, "", iface, eng
}

// serverAnswers reports whether a server of the VPN takes a TCP connection
// past the VPN. A route over UDP cannot be asked this way.
func (s *Service) serverAnswers(ctx context.Context, eng *engine.Engine) bool {
	if s.askServer != nil {
		return s.askServer()
	}
	s.mu.Lock()
	server, local := s.effLocked(), s.local.Clone()
	s.mu.Unlock()
	if server == nil {
		return false
	}
	var addrs []string
	for _, id := range local.LadderIDs(server) {
		if e, err := routeServer(server, local, id); err == nil && !e.udp {
			addrs = append(addrs, net.JoinHostPort(e.host, strconv.Itoa(e.port)))
		}
	}
	if u, err := url.Parse(server.Mesh.ControlURL); err == nil && u.Hostname() != "" {
		port := u.Port()
		if port == "" {
			port = "443"
		}
		addrs = append(addrs, net.JoinHostPort(u.Hostname(), port))
	}
	slices.Sort(addrs)
	addrs = slices.Compact(addrs)
	ctx, cancel := context.WithTimeout(ctx, healDial)
	defer cancel()
	answers := make(chan bool, len(addrs))
	for _, addr := range addrs {
		go func() {
			conn, err := eng.DialDirect(ctx, addr)
			if err == nil {
				_ = conn.Close()
			}
			answers <- err == nil
		}()
	}
	for range addrs {
		select {
		case ok := <-answers:
			if ok {
				return true
			}
		case <-ctx.Done():
			return false
		}
	}
	return false
}

// restartVPN stops the VPN's engine and starts another, the kill switch
// staying as it is. An operation under way is left alone.
func (s *Service) restartVPN() {
	if !s.opMu.TryLock() {
		return
	}
	defer s.opMu.Unlock()
	if !s.want.Load() || s.stopping.Load() > 0 || s.closing.Load() {
		return
	}
	s.stopVPNOp()
	if err := s.connectOp(true); err != nil {
		s.mu.Lock()
		s.scheduleRetryLocked()
		s.mu.Unlock()
	}
}

// mayRestartCore: somebody starts the core again, the restart opens nothing
// the user wants closed, and the last one is long enough ago. The time is
// written down before: without it the next core would not know.
func (s *Service) mayRestartCore(now time.Time) bool {
	s.mu.Lock()
	killSwitch := s.local.KillSwitch && s.opts.KillSwitch != nil
	s.mu.Unlock()
	if s.opts.Restart == nil || killSwitch || s.stuck.any() {
		return false
	}
	if data, err := os.ReadFile(s.path(healFile)); err == nil {
		last, err := time.Parse(time.RFC3339, strings.TrimSpace(string(data)))
		if ago := now.Sub(last); err == nil && ago >= 0 && ago < healRestartGap {
			return false
		}
	}
	if err := writeFile(s.path(healFile), []byte(now.Format(time.RFC3339)+"\n")); err != nil {
		log.Printf("healer: %s: %v", healFile, err)
		return false
	}
	return true
}

// noteStall writes stallLog. It names routes and adapters as the other logs
// do, and like them stays on the computer.
func (s *Service) noteStall(now time.Time, reason string) {
	var b bytes.Buffer
	fmt.Fprintf(&b, "%s %s\n", now.Format(time.RFC3339), reason)
	s.mu.Lock()
	ctrl := s.ctrl
	fmt.Fprintf(&b, "network %q, dns error %q, last error %q, traffic taken by %q\n", s.netIface, s.dnsError, s.lastError, s.routeTaken)
	fmt.Fprintf(&b, "kill switch on %v (%s) %s, private network: running %v %s, adapters held %v\n",
		s.ksOn, s.ksIface, s.ksError, s.meshEng != nil, s.meshError, s.stuck.any())
	s.mu.Unlock()
	if ctrl != nil {
		snap := ctrl.Snapshot()
		fmt.Fprintf(&b, "mode %s, active %s, attempt %d\n", snap.Mode, snap.Active, snap.Attempt)
		for _, r := range snap.Routes {
			fmt.Fprintf(&b, "  route %+v\n", r)
		}
	}
	if ifaces, err := net.Interfaces(); err == nil {
		for _, i := range ifaces {
			fmt.Fprintf(&b, "  adapter %d %q %s\n", i.Index, i.Name, i.Flags)
		}
	}
	stacks := make([]byte, stallStacks)
	b.WriteByte('\n')
	b.Write(stacks[:runtime.Stack(stacks, true)])
	path := s.path(stallLog)
	_ = os.Rename(path, path+".1")
	if err := os.WriteFile(path, b.Bytes(), 0o600); err != nil {
		log.Printf("healer: %s: %v", stallLog, err)
	}
}
