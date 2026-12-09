package service

import (
	"sync"
	"time"
)

// The passive failure signal (requirement T2: "a wave of connection errors
// triggers an unscheduled check"). Real connections tell sooner than the
// periodic probe that the active route has died: they start failing at once,
// the probe comes up to CheckInterval later.
//
// Connections that get no answer are normal on a healthy route too: a site
// that is down, a tracker resolved to 0.0.0.0, an address nothing listens
// on, an app retrying one dead host. And the good ones say nothing by
// closing: they are long-lived and stay open. So a burst counts only when
//
//   - it is failBurst connections that ended without a byte coming back,
//     within failWindow,
//   - to at least failDests different destinations (one dead site is not
//     the route), and
//   - nothing came back through the route on any connection, the ones still
//     open included, since the first of them (a download or a call going on
//     next to them shows the route works).
//
// Even then it only makes the controller check the route now; the route is
// left when probes fail as well.
const (
	failBurst  = 4
	failDests  = 3
	failWindow = 20 * time.Second
	// A connection that lived longer than this and got nothing was idle,
	// not refused: it does not count.
	failQuick = 30 * time.Second
	// At most one report per reportGap, however much keeps failing.
	reportGap = 10 * time.Second
)

type failure struct {
	at   time.Time
	dest string
}

// failureWatch counts quick failures of real connections.
type failureWatch struct {
	mu    sync.Mutex
	fails []failure
	// baseline is what had come back through the route when the first of
	// fails was noted.
	baseline   int64
	lastReport time.Time
}

// note records how one connection through the active route ended and
// reports whether the route should be checked now. received says how many
// bytes have come back through the route so far, over all its connections;
// it is asked only at the start of a burst and when one is complete.
func (w *failureWatch) note(now time.Time, dest string, answered bool, lived time.Duration, received func() int64) bool {
	w.mu.Lock()
	defer w.mu.Unlock()
	if answered {
		// Something got through: the route works.
		w.fails = w.fails[:0]
		return false
	}
	if lived > failQuick {
		return false
	}
	keep := w.fails[:0]
	for _, f := range w.fails {
		if now.Sub(f.at) <= failWindow {
			keep = append(keep, f)
		}
	}
	w.fails = keep
	if len(w.fails) == 0 {
		w.baseline = received()
	}
	w.fails = append(w.fails, failure{now, dest})
	if len(w.fails) < failBurst || w.destinations() < failDests {
		return false
	}
	if !w.lastReport.IsZero() && now.Sub(w.lastReport) < reportGap {
		return false
	}
	if received() > w.baseline {
		// Other connections were answered meanwhile: these failures are
		// their destinations' own. Start counting afresh.
		w.fails = w.fails[:0]
		return false
	}
	w.fails = w.fails[:0]
	w.lastReport = now
	return true
}

// destinations counts the different destinations among fails. Caller holds mu.
func (w *failureWatch) destinations() int {
	seen := make(map[string]struct{}, len(w.fails))
	for _, f := range w.fails {
		seen[f.dest] = struct{}{}
	}
	return len(seen)
}

// reset forgets everything (a new engine starts clean).
func (w *failureWatch) reset() {
	w.mu.Lock()
	defer w.mu.Unlock()
	w.fails, w.baseline, w.lastReport = nil, 0, time.Time{}
}
