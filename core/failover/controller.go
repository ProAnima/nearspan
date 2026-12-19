// Package failover keeps the VPN on the best working route of a priority
// ladder (requirement T2 in docs/architecture.md):
//
//   - the active route is probed every CheckInterval, and every Recheck once
//     a probe has failed; after FailThreshold consecutive failures the
//     controller switches to the highest-priority route that answers, as
//     soon as that route is known (it does not wait for slower, lower ones);
//   - when nothing answers it retries all routes forever with backoff and asks
//     for a config refresh every RefreshEvery attempts;
//   - every RecoverInterval the routes that are not in use are probed too,
//     so what the UI shows about them is never older than that, and while on
//     a reserve the controller returns to a higher-priority route once it
//     has passed RecoverSuccesses probes over at least RecoverMin;
//   - a route that fails again within FlapWindow of a return is held off for
//     a doubling period, capped at HoldMax and reset after StableReset.
//
// The controller owns no timers or goroutines of its own: a runner asks
// Next() when to call Act(). That keeps every scenario testable in virtual
// time.
package failover

import (
	"context"
	"errors"
	"fmt"
	"slices"
	"sync"
	"time"
)

// Prober checks whether traffic flows through one route.
type Prober interface {
	Probe(ctx context.Context, routeID string) (time.Duration, error)
}

// Switcher makes a route the one new connections use.
type Switcher interface {
	Switch(routeID string) error
}

// Policy holds the thresholds; DefaultPolicy matches the architecture doc.
type Policy struct {
	CheckInterval time.Duration
	// Recheck is how soon the active route is probed again after a failed
	// probe, so a dead route is confirmed in seconds instead of after
	// FailThreshold full intervals; zero uses CheckInterval.
	Recheck       time.Duration
	FailThreshold int
	// ProbeTimeout bounds a check of the route in use, and is how long a
	// choice of route waits for an answer: a route that answers later is
	// too slow to be switched to while another answers in time.
	ProbeTimeout time.Duration
	// StandbyTimeout bounds a check of a route that is not in use. A route
	// that answers after ProbeTimeout but within it is up, only slow: it is
	// shown as ready with its latency, used when no route answers in time,
	// and never returned to while it stays that slow. Zero (or less than
	// ProbeTimeout) is ProbeTimeout.
	StandbyTimeout   time.Duration
	RecoverInterval  time.Duration
	RecoverSuccesses int
	RecoverMin       time.Duration
	FlapWindow       time.Duration
	HoldMax          time.Duration
	StableReset      time.Duration
	Backoff          []time.Duration
	RefreshEvery     int
}

func DefaultPolicy() Policy {
	return Policy{
		CheckInterval:    15 * time.Second,
		Recheck:          5 * time.Second,
		FailThreshold:    3,
		ProbeTimeout:     5 * time.Second,
		StandbyTimeout:   10 * time.Second,
		RecoverInterval:  60 * time.Second,
		RecoverSuccesses: 3,
		RecoverMin:       2 * time.Minute,
		FlapWindow:       5 * time.Minute,
		HoldMax:          30 * time.Minute,
		StableReset:      time.Hour,
		Backoff:          []time.Duration{5 * time.Second, 10 * time.Second, 20 * time.Second, 40 * time.Second, 60 * time.Second},
		RefreshEvery:     3,
	}
}

func (p Policy) validate() error {
	if p.CheckInterval <= 0 || p.Recheck < 0 || p.ProbeTimeout <= 0 || p.StandbyTimeout < 0 || p.RecoverInterval <= 0 || p.FailThreshold < 1 ||
		p.RecoverSuccesses < 1 || p.RecoverMin < 0 || p.FlapWindow < 0 || p.HoldMax <= 0 ||
		p.StableReset <= 0 || len(p.Backoff) == 0 || p.RefreshEvery < 1 {
		return errors.New("failover: invalid policy")
	}
	for _, b := range p.Backoff {
		if b <= 0 {
			return errors.New("failover: backoff steps must be positive")
		}
	}
	return nil
}

// standbyTimeout is StandbyTimeout, never shorter than ProbeTimeout.
func (p Policy) standbyTimeout() time.Duration {
	return max(p.StandbyTimeout, p.ProbeTimeout)
}

// Mode is what the UI shows as the connection state.
type Mode string

const (
	ModeStarting     Mode = "starting"
	ModePrimary      Mode = "primary"
	ModeReserve      Mode = "reserve"
	ModeReconnecting Mode = "reconnecting"
	ModePinned       Mode = "pinned"
)

// Health of one route as last observed.
type Health string

const (
	HealthUnknown Health = "unknown"
	HealthUp      Health = "up"
	HealthDown    Health = "down"
)

// EventKind classifies timeline entries for the traffic log.
type EventKind string

const (
	EventSwitched     EventKind = "switched"
	EventAllDown      EventKind = "all_down"
	EventRefresh      EventKind = "config_refresh"
	EventNetworkReset EventKind = "network_changed"
)

// Event is one route-level change, shown in the traffic log timeline.
type Event struct {
	At     time.Time `json:"at"`
	Kind   EventKind `json:"kind"`
	From   string    `json:"from,omitempty"`
	To     string    `json:"to,omitempty"`
	Reason string    `json:"reason"`
}

type routeState struct {
	id           string
	health       Health
	latency      time.Duration
	lastCheck    time.Time
	fails        int
	successes    int
	firstSuccess time.Time
	returnedAt   time.Time
	holdFor      time.Duration
	holdUntil    time.Time
}

// RouteStatus is the per-route part of a Snapshot.
type RouteStatus struct {
	ID        string        `json:"id"`
	Health    Health        `json:"health"`
	Latency   time.Duration `json:"latency"`
	LastCheck time.Time     `json:"last_check"`
	Active    bool          `json:"active"`
}

// Snapshot is a consistent view for the UI.
type Snapshot struct {
	Mode          Mode          `json:"mode"`
	Active        string        `json:"active"`
	ReserveSince  time.Time     `json:"reserve_since,omitempty"`
	Attempt       int           `json:"attempt,omitempty"`
	NextAttemptAt time.Time     `json:"next_attempt_at,omitempty"`
	Routes        []RouteStatus `json:"routes"`
}

// Controller implements the T2 failover policy. It is safe for concurrent
// use; Act must not be called concurrently with itself.
type Controller struct {
	// switchMu orders the switches: a pin and an automatic choice whose
	// probes were under way when the pin came never interleave, so the
	// automatic one can see the pin and stand down. Taken before mu.
	switchMu  sync.Mutex
	mu        sync.Mutex
	policy    Policy
	prober    Prober
	switcher  Switcher
	onEvent   func(Event)
	onRefresh func()
	onProbe   func(routeID string, at time.Time, latency time.Duration, err error)

	routes       []*routeState
	active       int
	mode         Mode
	pinned       int
	reselect     bool
	urgentCheck  bool
	reserveSince time.Time

	nextCheck     time.Time
	nextRecover   time.Time
	nextReconnect time.Time
	attempt       int

	// rank is the ladder the automatic choice runs on: indexes into routes,
	// the highest priority first (SetLadder). It may leave routes out (a
	// group that waits for its own routes); those are still probed, so the
	// UI knows about them, and may be pinned, but never chosen by
	// themselves. routes itself never changes order, so the index a probe
	// under way holds always names the same route.
	rank []int

	// selected is what the controller last handed to the switcher: a route
	// id, or something else its owner asked for while every route is down
	// (HoldWhileDown: the service's direct); "" before the first switch,
	// when the selector is on the config's own default.
	selected string

	pending []Event // delivered by flush, outside the lock
}

// Options carries the optional callbacks.
type Options struct {
	OnEvent   func(Event)
	OnRefresh func()
	// OnProbe is told the outcome of every probe the controller counts (the
	// route, the time of the check, the latency of an answered probe, the
	// error of a failed one); a probe cut short because the controller is
	// being stopped is not counted. It runs with the controller's lock held:
	// it must be quick, must not block and must not call back into the
	// controller.
	OnProbe func(routeID string, at time.Time, latency time.Duration, err error)
}

// New creates a controller for routes in priority order.
func New(routeIDs []string, policy Policy, prober Prober, switcher Switcher, opts Options) (*Controller, error) {
	if len(routeIDs) == 0 {
		return nil, errors.New("failover: at least one route is required")
	}
	if err := policy.validate(); err != nil {
		return nil, err
	}
	if prober == nil || switcher == nil {
		return nil, errors.New("failover: prober and switcher are required")
	}
	seen := map[string]bool{}
	c := &Controller{
		policy: policy, prober: prober, switcher: switcher,
		onEvent: opts.OnEvent, onRefresh: opts.OnRefresh, onProbe: opts.OnProbe,
		active: -1, pinned: -1, mode: ModeStarting, reselect: true,
	}
	for _, id := range routeIDs {
		if id == "" || seen[id] {
			return nil, fmt.Errorf("failover: invalid or duplicate route %q", id)
		}
		seen[id] = true
		c.rank = append(c.rank, len(c.routes))
		c.routes = append(c.routes, &routeState{id: id, health: HealthUnknown})
	}
	return c, nil
}

// Next is when Act should run next; a zero time means "now".
func (c *Controller) Next() time.Time {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.reselect || c.urgentCheck {
		return time.Time{}
	}
	switch c.mode {
	case ModeReconnecting:
		return c.nextReconnect
	case ModePrimary, ModeReserve, ModePinned:
		if len(c.routes) > 1 && !c.nextRecover.IsZero() {
			return earliest(c.nextCheck, c.nextRecover)
		}
		return c.nextCheck
	default:
		return c.nextCheck
	}
}

// SetLadder gives the automatic choice a new ladder: the routes it may use,
// highest priority first, from those the controller was made with (a group
// of routes chosen puts its own first, or keeps to them alone; see
// contract.RouteGroup). Nothing is restarted and nothing measured is lost.
// The next Act chooses again from the top of the new ladder, so a group
// that was just chosen is used at once if it answers; a pinned route stays.
func (c *Controller) SetLadder(routeIDs []string) error {
	c.mu.Lock()
	defer c.mu.Unlock()
	rank, err := c.rankOf(routeIDs)
	if err != nil {
		return err
	}
	c.rank = rank
	c.reselect = true
	return nil
}

// rankOf turns route ids into indexes of routes. Caller holds mu (routes
// never change, but index reads them).
func (c *Controller) rankOf(routeIDs []string) ([]int, error) {
	if len(routeIDs) == 0 {
		return nil, errors.New("failover: at least one route is required")
	}
	seen := map[int]bool{}
	rank := make([]int, 0, len(routeIDs))
	for _, id := range routeIDs {
		i := c.index(id)
		if i < 0 || seen[i] {
			return nil, fmt.Errorf("failover: unknown or duplicate route %q", id)
		}
		seen[i] = true
		rank = append(rank, i)
	}
	return rank, nil
}

// ranked is the ladder of the automatic choice in priority order, without
// skip (-1: none). Caller holds mu.
func (c *Controller) ranked(skip int) []int {
	out := make([]int, 0, len(c.rank))
	for _, i := range c.rank {
		if i != skip {
			out = append(out, i)
		}
	}
	return out
}

// Act performs everything that is due at now.
func (c *Controller) Act(ctx context.Context, now time.Time) {
	defer c.flush()
	c.mu.Lock()
	reselect := c.reselect
	c.reselect = false
	if reselect {
		// A report of failing connections was about the route and the
		// network before this reselect: it says nothing about what comes out
		// of it.
		c.urgentCheck = false
	}
	c.mu.Unlock()

	if reselect {
		c.mu.Lock()
		pinned := c.pinned
		c.mu.Unlock()
		if pinned >= 0 {
			// A start or a network change keeps the user's choice.
			c.keepPin(now, pinned)
			return
		}
		c.selectBest(ctx, now, -1, "start")
		return
	}

	c.mu.Lock()
	mode := c.mode
	urgent := c.urgentCheck
	c.urgentCheck = false
	c.mu.Unlock()

	switch mode {
	case ModeReconnecting:
		if !now.Before(c.nextReconnectAt()) {
			c.reconnectAttempt(ctx, now)
		}
	case ModePrimary, ModeReserve, ModePinned:
		if urgent || !now.Before(c.nextCheckAt()) {
			c.checkActive(ctx, now, urgent)
		}
		c.mu.Lock()
		connected := c.mode == ModePrimary || c.mode == ModeReserve || c.mode == ModePinned
		due := connected && len(c.routes) > 1 && !c.nextRecover.IsZero() && !now.Before(c.nextRecover)
		c.mu.Unlock()
		if due {
			c.checkOthers(ctx, now)
		}
	}
}

// ReportFailures is a passive signal (a burst of failed dials through the
// active route): it makes the next Act check the active route immediately,
// and a check that fails then counts as two (see checkActive). The report is
// about the route that is active now: a switch or a network change before
// that check drops it.
func (c *Controller) ReportFailures() {
	c.mu.Lock()
	defer c.mu.Unlock()
	if c.mode == ModePrimary || c.mode == ModeReserve || c.mode == ModePinned {
		c.urgentCheck = true
	}
}

// NetworkChanged drops all observations (they belonged to the old network)
// and reselects starting from the primary route.
func (c *Controller) NetworkChanged(now time.Time) {
	defer c.flush()
	c.mu.Lock()
	defer c.mu.Unlock()
	for _, r := range c.routes {
		*r = routeState{id: r.id, health: HealthUnknown, holdFor: r.holdFor, holdUntil: r.holdUntil}
	}
	c.reselect = true
	c.urgentCheck = false
	c.emit(Event{At: now, Kind: EventNetworkReset, Reason: "network changed"})
}

// CheckAt moves the next check of the active route - or, with every route
// down, the next attempt to reconnect - to at: after a wake from sleep the
// schedule is from before it. Unlike NetworkChanged nothing known is
// dropped and nothing is reselected: what was measured, how long a route has
// been stable and how long a flapping one is held off all stand, a check
// that fails counts as one failure like any other, and no event is logged.
// A phone wakes many times an hour; each wake costs one probe.
func (c *Controller) CheckAt(at time.Time) {
	c.mu.Lock()
	defer c.mu.Unlock()
	switch c.mode {
	case ModeReconnecting:
		c.nextReconnect = at
	case ModePrimary, ModeReserve, ModePinned:
		c.nextCheck = at
		if !c.nextRecover.IsZero() && c.nextRecover.Before(at) {
			// The idle routes' check was overdue too: not before the
			// network has had its moment either.
			c.nextRecover = at
		}
	}
}

// Pin fixes the route manually; Unpin returns to automatic selection.
func (c *Controller) Pin(now time.Time, routeID string) error {
	defer c.flush()
	c.mu.Lock()
	idx := c.index(routeID)
	c.mu.Unlock()
	if idx < 0 {
		return fmt.Errorf("failover: unknown route %q", routeID)
	}
	c.switchMu.Lock()
	defer c.switchMu.Unlock()
	if err := c.switcher.Switch(routeID); err != nil {
		return err
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	from := c.activeID()
	c.selected = routeID
	c.pinned, c.active, c.mode = idx, idx, ModePinned
	c.urgentCheck = false
	c.routes[idx].fails = 0
	c.nextCheck = now.Add(c.policy.CheckInterval)
	c.nextRecover = now.Add(c.policy.RecoverInterval)
	c.emit(Event{At: now, Kind: EventSwitched, From: from, To: routeID, Reason: "pinned by user"})
	return nil
}

// keepPin re-applies a pinned route after a reselect request.
func (c *Controller) keepPin(now time.Time, idx int) {
	c.switchMu.Lock()
	defer c.switchMu.Unlock()
	c.mu.Lock()
	still := c.pinned == idx
	c.mu.Unlock()
	if !still {
		// Unpinned or pinned elsewhere meanwhile: that choice stands.
		return
	}
	if err := c.switcher.Switch(c.routes[idx].id); err != nil {
		return
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	c.selected = c.routes[idx].id
	c.active, c.mode = idx, ModePinned
	c.nextCheck = now.Add(c.policy.CheckInterval)
	c.nextRecover = now.Add(c.policy.RecoverInterval)
}

func (c *Controller) Unpin() {
	c.mu.Lock()
	defer c.mu.Unlock()
	c.pinned = -1
	c.reselect = true
}

// HoldWhileDown points the selector at to while no route answers: an
// outbound of the owner's (the service's direct) or, with to "", the
// ladder's first route, which holds the traffic instead. It decides under
// the same lock as every switch of the controller's, so a pin or a route
// that answered meanwhile is never overwritten: then it does nothing and
// says false. A route that answers later takes the selector back as usual.
func (c *Controller) HoldWhileDown(to string) (bool, error) {
	c.switchMu.Lock()
	defer c.switchMu.Unlock()
	c.mu.Lock()
	down := c.mode == ModeReconnecting && c.pinned < 0
	if to == "" {
		to = c.routes[c.rank[0]].id
	}
	c.mu.Unlock()
	if !down {
		return false, nil
	}
	if err := c.switcher.Switch(to); err != nil {
		return false, err
	}
	c.mu.Lock()
	c.selected = to
	c.mu.Unlock()
	return true, nil
}

// ActiveID is the route new connections use now ("" when none works).
func (c *Controller) ActiveID() string {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.activeID()
}

// Snapshot returns the current state for the UI.
func (c *Controller) Snapshot() Snapshot {
	c.mu.Lock()
	defer c.mu.Unlock()
	s := Snapshot{Mode: c.mode, Active: c.activeID()}
	if c.mode == ModeReserve {
		s.ReserveSince = c.reserveSince
	}
	if c.mode == ModeReconnecting {
		s.Attempt, s.NextAttemptAt = c.attempt, c.nextReconnect
	}
	for i, r := range c.routes {
		s.Routes = append(s.Routes, RouteStatus{ID: r.id, Health: r.health, Latency: r.latency, LastCheck: r.lastCheck, Active: i == c.active})
	}
	return s
}

// --- internals -------------------------------------------------------------

type probeResult struct {
	latency time.Duration
	err     error
}

func (c *Controller) probe(ctx context.Context, idx int, timeout time.Duration) probeResult {
	pctx, cancel := context.WithTimeout(ctx, timeout)
	defer cancel()
	lat, err := c.prober.Probe(pctx, c.routes[idx].id)
	return probeResult{lat, err}
}

type probeOutcome struct {
	idx int
	r   probeResult
}

// probeAll starts a probe of every given route, in parallel, each bounded
// by timeout; the outcomes arrive on the channel as they end.
func (c *Controller) probeAll(ctx context.Context, idxs []int, timeout time.Duration) <-chan probeOutcome {
	results := make(chan probeOutcome, len(idxs))
	for _, i := range idxs {
		go func(i int) { results <- probeOutcome{i, c.probe(ctx, i, timeout)} }(i)
	}
	return results
}

// probeMany probes the given routes in parallel and waits for all of them.
func (c *Controller) probeMany(ctx context.Context, idxs []int, timeout time.Duration) map[int]probeResult {
	results := make(map[int]probeResult, len(idxs))
	outcomes := c.probeAll(ctx, idxs, timeout)
	for range idxs {
		o := <-outcomes
		results[o.idx] = o.r
	}
	return results
}

// slow reports whether an answer came too late to switch to its route.
func (c *Controller) slow(r probeResult) bool {
	return r.err == nil && r.latency > c.policy.ProbeTimeout
}

// pickBest probes idxs (in priority order) and activates the
// highest-priority route that answers. It switches as soon as that route is
// known - every route above it has failed - instead of waiting for the
// routes below it, which may take the whole probe timeout to give up; their
// outcomes are still recorded before it returns.
//
// The choice waits ProbeTimeout for answers; the probes go on to
// StandbyTimeout, so that a route which only answers slowly is seen as up,
// not as down. A slow route is chosen only when no route answered in time:
// a slow connection is better than none. false: nothing answered, or ctx
// ended (a controller that is being stopped decides nothing).
func (c *Controller) pickBest(ctx context.Context, now time.Time, idxs []int, reason string) bool {
	outcomes := c.probeAll(ctx, idxs, c.policy.standbyTimeout())
	decide := time.NewTimer(c.policy.ProbeTimeout)
	defer decide.Stop()
	ended := make(map[int]probeResult, len(idxs))
	refused := map[int]bool{} // answered, but the switch itself failed
	late, activated := false, false
	try := func(j int) bool {
		if c.activate(now, j, reason) {
			activated = true
			// Tell the listener now, not after the slow probes end.
			c.flush()
			return true
		}
		refused[j] = true
		return false
	}
	choose := func() {
		var slow []int
		for _, j := range idxs {
			res, done := ended[j]
			switch {
			case refused[j]:
			case !done:
				if !late {
					return // a higher-priority route may still answer in time
				}
			case res.err != nil:
			case c.slow(res):
				slow = append(slow, j)
			default:
				if try(j) {
					return
				}
			}
		}
		// Nothing answers in time, and nothing still can: the fastest of the
		// rest by priority, since every route that answers late is slow.
		for _, j := range slow {
			if try(j) {
				return
			}
		}
	}
	for pending := len(idxs); pending > 0; {
		select {
		case o := <-outcomes:
			pending--
			if ctx.Err() != nil {
				continue
			}
			ended[o.idx] = o.r
			c.mu.Lock()
			c.record(o.idx, now, o.r)
			c.mu.Unlock()
		case <-decide.C:
			late = true
		}
		if !activated && ctx.Err() == nil {
			choose()
		}
	}
	return activated
}

// record applies one probe outcome to a route's counters and tells OnProbe.
// Caller holds mu.
func (c *Controller) record(idx int, now time.Time, r probeResult) {
	rs := c.routes[idx]
	if c.onProbe != nil {
		c.onProbe(rs.id, now, r.latency, r.err)
	}
	rs.lastCheck = now
	if r.err == nil {
		rs.health, rs.latency, rs.fails = HealthUp, r.latency, 0
		if c.slow(r) {
			// It answers, too slowly to carry the traffic while another
			// route can: up, and not a step towards returning to it.
			rs.successes, rs.firstSuccess = 0, time.Time{}
			return
		}
		if rs.successes == 0 {
			rs.firstSuccess = now
		}
		rs.successes++
		return
	}
	rs.successes, rs.firstSuccess = 0, time.Time{}
	rs.fails++
	if rs.fails >= c.policy.FailThreshold || idx != c.active {
		rs.health = HealthDown
	}
}

// selectBest probes every route except skip and activates the
// highest-priority one that answered.
func (c *Controller) selectBest(ctx context.Context, now time.Time, skip int, reason string) {
	c.mu.Lock()
	idxs := c.ranked(skip)
	c.mu.Unlock()
	if c.pickBest(ctx, now, idxs, reason) || ctx.Err() != nil {
		return
	}
	c.enterReconnecting(now)
}

// activate switches to idx; false if the switch itself failed. A route the
// user pinned while the probes behind this choice were under way stands:
// nothing is switched, and true tells the caller that the choice is made.
func (c *Controller) activate(now time.Time, idx int, reason string) bool {
	c.switchMu.Lock()
	defer c.switchMu.Unlock()
	c.mu.Lock()
	pinned := c.pinned >= 0
	c.mu.Unlock()
	if pinned {
		return true
	}
	if err := c.switcher.Switch(c.routes[idx].id); err != nil {
		c.mu.Lock()
		c.routes[idx].health = HealthDown
		c.mu.Unlock()
		return false
	}
	c.mu.Lock()
	defer c.mu.Unlock()
	from := c.activeID()
	wasReserve := c.mode == ModeReserve
	c.selected = c.routes[idx].id
	c.active = idx
	c.urgentCheck = false
	c.routes[idx].fails = 0
	c.attempt = 0
	if len(c.rank) > 0 && idx == c.rank[0] {
		c.mode = ModePrimary
	} else {
		c.mode = ModeReserve
		if !wasReserve {
			c.reserveSince = now
		}
	}
	c.nextRecover = now.Add(c.policy.RecoverInterval)
	c.nextCheck = now.Add(c.policy.CheckInterval)
	if from != c.routes[idx].id {
		c.emit(Event{At: now, Kind: EventSwitched, From: from, To: c.routes[idx].id, Reason: reason})
	}
	return true
}

// enterReconnecting is the state with no route of the ladder answering.
// The selector stays where it is, on a route that does not answer, unless
// that route is not on the ladder (a group that waits for its own routes was
// chosen while the VPN was on another one, or a pin outside it ended): then
// it goes to the ladder's first route, so that no traffic leaves through a
// route the ladder does not allow. Where traffic goes in the meantime is
// the owner's choice (HoldWhileDown).
func (c *Controller) enterReconnecting(now time.Time) {
	c.switchMu.Lock()
	defer c.switchMu.Unlock()
	c.mu.Lock()
	if c.pinned >= 0 {
		// Pinned while nothing answered: the pinned route stays in use, as
		// a pinned route always does.
		c.mu.Unlock()
		return
	}
	if c.mode != ModeReconnecting {
		c.emit(Event{At: now, Kind: EventAllDown, From: c.activeID(), Reason: "no route answers"})
	}
	c.mode = ModeReconnecting
	c.active = -1
	c.urgentCheck = false
	c.nextReconnect = now.Add(c.policy.Backoff[0])
	c.attempt = 1
	hold := c.holdTarget()
	c.mu.Unlock()
	if hold != "" && c.switcher.Switch(hold) == nil {
		c.mu.Lock()
		c.selected = hold
		c.mu.Unlock()
	}
}

// holdTarget is where the selector must go while nothing on the ladder
// answers: the ladder's first route when the selector may be on a route
// off the ladder, "" when it may stay. Something that is not a route (the
// owner's direct, see HoldWhileDown) stays: the owner put it there and takes
// it back. Caller holds mu.
func (c *Controller) holdTarget() string {
	if len(c.rank) == len(c.routes) {
		// Every route is on the ladder.
		return ""
	}
	i := c.index(c.selected)
	if c.selected != "" && i < 0 {
		return ""
	}
	if slices.Contains(c.rank, i) {
		return ""
	}
	return c.routes[c.rank[0]].id
}

func (c *Controller) reconnectAttempt(ctx context.Context, now time.Time) {
	c.mu.Lock()
	idxs := c.ranked(-1)
	c.mu.Unlock()
	if c.pickBest(ctx, now, idxs, "connection restored") || ctx.Err() != nil {
		return
	}
	c.mu.Lock()
	c.attempt++
	step := c.attempt - 1
	if step >= len(c.policy.Backoff) {
		step = len(c.policy.Backoff) - 1
	}
	c.nextReconnect = now.Add(c.policy.Backoff[step])
	refresh := c.onRefresh != nil && (c.attempt-1)%c.policy.RefreshEvery == 0
	if refresh {
		c.emit(Event{At: now, Kind: EventRefresh, Reason: fmt.Sprintf("attempt %d: refreshing config", c.attempt-1)})
	}
	c.mu.Unlock()
	if refresh {
		c.onRefresh()
	}
}

func (c *Controller) checkActive(ctx context.Context, now time.Time, confirmsReport bool) {
	c.mu.Lock()
	idx := c.active
	c.mu.Unlock()
	if idx < 0 {
		return
	}
	r := c.probe(ctx, idx, c.policy.ProbeTimeout)
	if ctx.Err() != nil {
		// Stopped mid-probe: a cancelled probe says nothing about the route.
		return
	}

	c.mu.Lock()
	c.record(idx, now, r)
	rs := c.routes[idx]
	if confirmsReport && r.err != nil && rs.fails < c.policy.FailThreshold-1 {
		// Real connections were already failing and this probe agrees: the
		// two together count as two failures. Never as all of them: a
		// healthy route also sees connections that get no answer (a dead
		// site, an address nothing listens on), and one probe lost by chance
		// right after such a burst must not move everything to a reserve
		// for minutes. The next probe, Recheck later, decides.
		rs.fails = c.policy.FailThreshold - 1
	}
	failed := r.err != nil && rs.fails >= c.policy.FailThreshold
	c.nextCheck = now.Add(c.policy.CheckInterval)
	if r.err != nil && !failed && c.policy.Recheck > 0 && c.policy.Recheck < c.policy.CheckInterval {
		// Confirm (or clear) a failure quickly instead of a full interval
		// later. Only until it is confirmed: a route that stays in use
		// although it is down (a pinned one) is then checked at the plain
		// interval, not probed back to back for ever.
		c.nextCheck = now.Add(c.policy.Recheck)
	}
	pinned := c.mode == ModePinned
	if failed && !rs.returnedAt.IsZero() && now.Sub(rs.returnedAt) <= c.policy.FlapWindow {
		// Returned too early: hold this route off for twice as long.
		rs.holdFor = minDur(maxDur(rs.holdFor*2, c.policy.RecoverMin*2), c.policy.HoldMax)
		rs.holdUntil = now.Add(rs.holdFor)
	}
	if r.err == nil && !rs.returnedAt.IsZero() && now.Sub(rs.returnedAt) >= c.policy.StableReset {
		rs.holdFor, rs.returnedAt = 0, time.Time{}
	}
	c.mu.Unlock()

	if failed && !pinned {
		c.selectBest(ctx, now, idx, fmt.Sprintf("%s stopped answering", rs.id))
	}
}

// checkOthers probes every route that is not in use: their state in the
// UI stays current (a reserve that missed one probe at start is not shown
// as down for hours), and on a reserve a higher-priority route that has
// been stable for long enough is returned to.
func (c *Controller) checkOthers(ctx context.Context, now time.Time) {
	c.mu.Lock()
	active := c.active
	mode := c.mode
	c.nextRecover = now.Add(c.policy.RecoverInterval)
	c.mu.Unlock()
	if active < 0 {
		return
	}
	var idxs []int
	for i := range c.routes {
		if i != active {
			idxs = append(idxs, i)
		}
	}
	results := c.probeMany(ctx, idxs, c.policy.standbyTimeout())
	if ctx.Err() != nil {
		return
	}

	c.mu.Lock()
	// The checks took real time; a switch made meanwhile (a pin) stands.
	if c.active != active || c.mode != mode {
		c.mu.Unlock()
		return
	}
	for i, r := range results {
		c.record(i, now, r)
	}
	candidate := -1
	if mode == ModeReserve {
		// The routes above the one in use, in the ladder's order (all of
		// it when the route in use is not in the ladder).
		above := c.rank
		for p, i := range c.rank {
			if i == active {
				above = c.rank[:p]
				break
			}
		}
		for _, i := range above {
			rs := c.routes[i]
			if rs.successes >= c.policy.RecoverSuccesses &&
				now.Sub(rs.firstSuccess) >= c.policy.RecoverMin &&
				!now.Before(rs.holdUntil) {
				candidate = i
				break
			}
		}
	}
	c.mu.Unlock()
	if candidate < 0 {
		return
	}
	if c.activate(now, candidate, fmt.Sprintf("%s is stable again", c.routes[candidate].id)) {
		c.mu.Lock()
		if c.pinned < 0 && c.active == candidate {
			// Returned to it (activate also says yes when a pin that came
			// meanwhile stands, and then nothing returned to this route).
			c.routes[candidate].returnedAt = now
		}
		c.mu.Unlock()
	}
}

func (c *Controller) nextCheckAt() time.Time {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.nextCheck
}

func (c *Controller) nextReconnectAt() time.Time {
	c.mu.Lock()
	defer c.mu.Unlock()
	return c.nextReconnect
}

func (c *Controller) index(id string) int {
	for i, r := range c.routes {
		if r.id == id {
			return i
		}
	}
	return -1
}

func (c *Controller) activeID() string {
	if c.active < 0 {
		return ""
	}
	return c.routes[c.active].id
}

// emit queues an event; the caller holds mu.
func (c *Controller) emit(e Event) {
	if c.onEvent != nil {
		c.pending = append(c.pending, e)
	}
}

// flush delivers queued events without holding mu, so a callback may call
// back into the controller (for example Snapshot).
func (c *Controller) flush() {
	c.mu.Lock()
	events := c.pending
	c.pending = nil
	c.mu.Unlock()
	for _, e := range events {
		c.onEvent(e)
	}
}

func earliest(a, b time.Time) time.Time {
	if a.Before(b) {
		return a
	}
	return b
}

func minDur(a, b time.Duration) time.Duration {
	if a < b {
		return a
	}
	return b
}

func maxDur(a, b time.Duration) time.Duration {
	if a > b {
		return a
	}
	return b
}
