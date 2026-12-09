package routereport

import (
	"slices"
	"sync"
	"time"
)

// State is what the VPN is doing from one observation to the next.
type State struct {
	// Connected: the VPN engine runs, whether or not a route answers. The
	// time spent reconnecting counts as connected: the windows of an outage
	// are the ones the operator needs to see.
	Connected bool
	// Reconnecting: every route is down (the failover controller's
	// reconnecting mode).
	Reconnecting bool
	// Route is the route new connections use, as the failover controller
	// names it ("" while there is none).
	Route string
}

// Config is what the aggregator needs from the device's config.
type Config struct {
	// Interval is the window length the panel asked for.
	Interval time.Duration
	// Revision is the config revision the client runs.
	Revision string
	// RelayRoutes are the ids of the routes the panel issued; any other
	// route is the device's own and counts as CustomRoute.
	RelayRoutes []string
	// MaxGap is the longest time between two observations that is still
	// counted (zero: DefaultMaxGap). The caller observes every second or
	// so; a longer gap is the computer or phone having slept, and that time
	// counts for nothing.
	MaxGap time.Duration
}

// DefaultMaxGap is Config.MaxGap when none is given.
const DefaultMaxGap = 30 * time.Second

// Aggregator sums one device's probes and states into windows. It is safe
// for concurrent use, and its methods only touch memory: Probe may be called
// from the failover controller's OnProbe hook.
type Aggregator struct {
	mu        sync.Mutex
	interval  time.Duration
	revision  string
	relay     map[string]bool
	maxGap    time.Duration
	last      time.Time
	state     State
	open      *window
	notBefore time.Time
	// ends are the ends of the latest windows closed or queued (NotBefore),
	// newest last, at most maxEnds: when notBefore turns out to lie far in
	// the future (the clock was set back), the latest of them that does not
	// takes its place.
	ends   []time.Time
	closed []Window
}

// maxEnds bounds Aggregator.ends.
const maxEnds = 16

type window struct {
	from, to       time.Time
	revision       string
	connected      time.Duration
	reconnecting   time.Duration
	switches       int
	networkChanges int
	routes         map[string]*routeAcc
}

type routeAcc struct {
	probes, ok, fail int
	latencies        []int // ms of the answered probes
	active           time.Duration
	errors           map[string]int
}

// NewAggregator returns an aggregator with nothing observed yet.
func NewAggregator(cfg Config) *Aggregator {
	a := &Aggregator{}
	a.configure(cfg)
	return a
}

// Configure applies a changed config. A new interval applies from the next
// window on; the revision is that of the window under way too.
func (a *Aggregator) Configure(cfg Config) {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.configure(cfg)
}

func (a *Aggregator) configure(cfg Config) {
	a.interval = cfg.Interval
	if a.interval < time.Second {
		a.interval = 900 * time.Second
	}
	a.interval = a.interval.Truncate(time.Second)
	a.revision = cfg.Revision
	a.relay = make(map[string]bool, len(cfg.RelayRoutes))
	for _, id := range cfg.RelayRoutes {
		a.relay[id] = true
	}
	a.maxGap = cfg.MaxGap
	if a.maxGap <= 0 {
		a.maxGap = DefaultMaxGap
	}
	if a.open != nil {
		a.open.revision = a.revision
	}
}

// NotBefore keeps every window from starting before t: no window may overlap
// one already closed (the queue's last one, after a restart), or the panel
// would take it for a duplicate.
func (a *Aggregator) NotBefore(t time.Time) {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.noteEnd(t)
}

// noteEnd records that a window ends at t: none may start before it.
func (a *Aggregator) noteEnd(t time.Time) {
	if t.IsZero() {
		return
	}
	a.ends = append(a.ends, t)
	if len(a.ends) > maxEnds {
		a.ends = a.ends[len(a.ends)-maxEnds:]
	}
	if t.After(a.notBefore) {
		a.notBefore = t
	}
}

// forgetFuture drops the window ends more than one interval after t - only
// a clock that was set back leaves such ones - and makes the latest end
// left the new notBefore.
func (a *Aggregator) forgetFuture(t time.Time) {
	kept := a.ends[:0]
	a.notBefore = time.Time{}
	for _, end := range a.ends {
		if end.Sub(t) > a.interval {
			continue
		}
		kept = append(kept, end)
		if end.After(a.notBefore) {
			a.notBefore = end
		}
	}
	a.ends = kept
}

// Observe records the state from now on; the time since the previous
// observation is counted in the state observed then. Windows that ended by
// now are closed.
func (a *Aggregator) Observe(now time.Time, st State) {
	a.mu.Lock()
	defer a.mu.Unlock()
	a.advance(now)
	a.state = st
}

// Probe counts one probe of a route: answered (err nil) with its latency,
// or failed with its error's class. A probe reported after the window it
// was made in has closed counts in the window under way.
func (a *Aggregator) Probe(routeID string, at time.Time, latency time.Duration, err error) {
	a.mu.Lock()
	defer a.mu.Unlock()
	w := a.windowFor(at)
	if w == nil {
		return
	}
	r := w.route(a.reportID(routeID))
	if r == nil || r.probes >= MaxCount {
		return
	}
	r.probes++
	if err == nil {
		r.ok++
		r.latencies = append(r.latencies, latencyMs(latency))
		return
	}
	r.fail++
	r.errors[Classify(err)]++
}

// Switched counts a switch of the route in use.
func (a *Aggregator) Switched(at time.Time) {
	a.mu.Lock()
	defer a.mu.Unlock()
	if w := a.windowFor(at); w != nil && w.switches < MaxCount {
		w.switches++
	}
}

// NetworkChanged counts a change of the network.
func (a *Aggregator) NetworkChanged(at time.Time) {
	a.mu.Lock()
	defer a.mu.Unlock()
	if w := a.windowFor(at); w != nil && w.networkChanges < MaxCount {
		w.networkChanges++
	}
}

// TakeClosed returns the windows closed since the last call (oldest first),
// each with connected_s > 0.
func (a *Aggregator) TakeClosed() []Window {
	a.mu.Lock()
	defer a.mu.Unlock()
	out := a.closed
	a.closed = nil
	return out
}

// windowFor is the window something that happened at at belongs to: the one
// under way when it is reported (a late report does not reopen a closed
// window). nil while no window may start (NotBefore).
func (a *Aggregator) windowFor(at time.Time) *window {
	t := at
	if !a.last.IsZero() && t.Before(a.last) {
		t = a.last
	}
	a.advance(t)
	return a.windowAt(t)
}

// advance counts the time from the last observation to now in the current
// state and closes the windows that ended by now.
func (a *Aggregator) advance(now time.Time) {
	switch {
	case a.last.IsZero() || now.Before(a.last):
		// The first observation, or the clock was set back: nothing to count.
	case now.Sub(a.last) <= a.maxGap:
		a.count(a.last, now)
	}
	a.last = now
	if a.open != nil && !now.Before(a.open.to) {
		a.closeOpen()
	}
}

// count adds [from, to) to the windows it falls in.
func (a *Aggregator) count(from, to time.Time) {
	for s := from; s.Before(to); {
		w := a.windowAt(s)
		if w == nil {
			// Before NotBefore: skip to it, or to the end of this window's
			// slot when what is left of the slot is too short for a window.
			next := a.notBefore
			if !next.After(s) {
				next = align(s, a.interval).Add(a.interval)
			}
			s = earlier(to, next)
			continue
		}
		end := earlier(to, w.to)
		if a.state.Connected {
			d := end.Sub(s)
			w.connected += d
			switch {
			case a.state.Reconnecting:
				w.reconnecting += d
			case a.state.Route != "":
				if r := w.route(a.reportID(a.state.Route)); r != nil {
					r.active += d
				}
			}
		}
		s = end
	}
}

// windowAt is the window under way at t, opened if needed; the window under
// way is closed first when t is past its end. nil while no window may start.
//
// The window starts on the grid of the interval, or at notBefore when that
// falls inside the grid's slot (the interval grew, or a shorter window from
// before a restart is queued): a shorter window that ends on the grid,
// rather than nothing collected until the next boundary. A slot left shorter
// than MinWindow is skipped. A notBefore more than one interval ahead of t
// can only be the clock having been set back after it jumped forward: the
// window ends that far ahead are forgotten (the latest one before them
// counts again), or nothing would be collected until the clock caught up.
func (a *Aggregator) windowAt(t time.Time) *window {
	if a.open != nil && t.Before(a.open.from) {
		// The clock was set back past the window under way: it is closed as
		// it is (its time is what was counted), and collecting goes on.
		a.closeOpen()
	}
	if a.open != nil && !t.Before(a.open.to) {
		a.closeOpen()
	}
	if a.open != nil {
		return a.open
	}
	if a.notBefore.Sub(t) > a.interval {
		a.forgetFuture(t)
	}
	if t.Before(a.notBefore) {
		return nil
	}
	from := align(t, a.interval)
	to := from.Add(a.interval)
	if from.Before(a.notBefore) {
		from = a.notBefore
		if to.Sub(from) < MinWindow {
			return nil
		}
	}
	a.open = &window{from: from, to: to, revision: a.revision, routes: map[string]*routeAcc{}}
	return a.open
}

// MinWindow is the shortest window the panel takes.
const MinWindow = time.Minute

func (a *Aggregator) closeOpen() {
	w := a.open
	a.open = nil
	a.noteEnd(w.to)
	if out := w.export(); out.ConnectedS > 0 {
		a.closed = append(a.closed, out)
	}
}

func (a *Aggregator) reportID(routeID string) string {
	if a.relay[routeID] {
		return routeID
	}
	return CustomRoute
}

// route is the window's counters of id; nil when the window lists as many
// routes as it may.
func (w *window) route(id string) *routeAcc {
	if r := w.routes[id]; r != nil {
		return r
	}
	if len(w.routes) >= MaxRoutes {
		return nil
	}
	r := &routeAcc{errors: map[string]int{}}
	w.routes[id] = r
	return r
}

// export is the window as it is queued and sent.
func (w *window) export() Window {
	length := w.to.Sub(w.from)
	out := Window{
		From: formatTime(w.from), To: formatTime(w.to), ConfigRevision: w.revision,
		ConnectedS: seconds(w.connected, length), ReconnectingS: seconds(w.reconnecting, length),
		Switches: w.switches, NetworkChanges: w.networkChanges,
		Routes: []RouteWindow{},
	}
	ids := make([]string, 0, len(w.routes))
	for id := range w.routes {
		ids = append(ids, id)
	}
	slices.Sort(ids)
	for _, id := range ids {
		r := w.routes[id]
		rw := RouteWindow{
			ID: id, Probes: r.probes, OK: r.ok, Fail: r.fail, ActiveS: seconds(r.active, length),
			Errors: map[string]int{},
		}
		for class, n := range r.errors {
			if n > 0 {
				rw.Errors[class] = n
			}
		}
		if n := len(r.latencies); n > 0 {
			sorted := slices.Clone(r.latencies)
			slices.Sort(sorted)
			// The lower median: a value that was measured, never above max.
			rw.Latency = &Latency{P50: sorted[(n-1)/2], Max: sorted[n-1]}
		}
		out.Routes = append(out.Routes, rw)
	}
	return out
}

// align is the start of the interval-long window that holds t, counted in
// whole intervals from the Unix epoch (UTC): with 900 s, :00, :15, :30, :45.
func align(t time.Time, interval time.Duration) time.Time {
	n := int64(interval / time.Second)
	sec := t.Unix()
	rem := sec % n
	if rem < 0 {
		rem += n
	}
	return time.Unix(sec-rem, 0).UTC()
}

// seconds rounds d to whole seconds within [0, limit].
func seconds(d, limit time.Duration) int {
	s := int(d.Round(time.Second) / time.Second)
	return max(0, min(s, int(limit/time.Second)))
}

func latencyMs(d time.Duration) int {
	return max(0, min(int(d/time.Millisecond), MaxLatencyMs))
}

func earlier(a, b time.Time) time.Time {
	if a.Before(b) {
		return a
	}
	return b
}
