// Package routereport tells the relay that issued the device's config how
// its routes work for this device: the outcome of every failover probe,
// summed up in fixed windows and sent to the panel. The contract is
// nearspan-relay/docs/route-reports.md; this package is its client side.
//
//   - Aggregator sums probes, the route in use, the time spent reconnecting,
//     switches and network changes in UTC-aligned windows of the length the
//     panel asked for, and hands over each closed window that saw the VPN
//     connected.
//   - Classify turns a probe's error into one of the failure classes.
//   - Queue keeps closed windows on disk until they are sent (at most 672,
//     none older than seven days).
//   - Sender posts them in batches and says what the panel's answer means.
//
// Nothing here knows an address, a name or an error text: a route is its id
// as the panel issued it, every route the device added itself is the one
// bucket "custom", and a failure is its class. Time is always passed in, so
// every case is testable without a clock.
package routereport

import (
	"time"
)

// Schema is the report's schema string.
const Schema = "nearspan.route-report/v1"

// CustomRoute is the id under which every route the device added itself is
// counted.
const CustomRoute = "custom"

// Limits of the contract.
const (
	// MaxWindows is how many closed windows the queue keeps (seven days of
	// 15-minute windows).
	MaxWindows = 672
	// MaxAge: a window whose start is older is dropped (the panel refuses it).
	MaxAge = 7 * 24 * time.Hour
	// BatchWindows is how many windows one request carries at most.
	BatchWindows = 50
	// MaxBody is the largest body the client sends (the panel takes up to
	// 256 KiB).
	MaxBody = 128 << 10
	// MaxRoutes is how many routes one window lists at most.
	MaxRoutes = 64
	// MaxCount bounds every counter of a window (probes, switches, ...).
	MaxCount = 10000
	// MaxLatencyMs bounds a latency.
	MaxLatencyMs = 120000
)

// Failure classes.
const (
	ErrTimeout = "timeout"
	ErrRefused = "refused"
	ErrReset   = "reset"
	ErrTLS     = "tls"
	ErrDNS     = "dns"
	ErrOther   = "other"
)

// Report is the body of POST /client/v1/route-reports.
type Report struct {
	Schema  string   `json:"schema"`
	Client  Client   `json:"client"`
	Windows []Window `json:"windows"`
}

// Client names the app that reports.
type Client struct {
	Version  string `json:"version"`
	Platform string `json:"platform"`
}

// Window is one closed window as the panel takes it (and as the queue keeps
// it).
type Window struct {
	// From and To are UTC times with "Z", to the second.
	From           string        `json:"from"`
	To             string        `json:"to"`
	ConfigRevision string        `json:"config_revision"`
	ConnectedS     int           `json:"connected_s"`
	ReconnectingS  int           `json:"reconnecting_s"`
	Switches       int           `json:"switches"`
	NetworkChanges int           `json:"network_changes"`
	Routes         []RouteWindow `json:"routes"`
}

// RouteWindow is one route's part of a window.
type RouteWindow struct {
	ID     string `json:"id"`
	Probes int    `json:"probes"`
	OK     int    `json:"ok"`
	Fail   int    `json:"fail"`
	// Latency is absent when no probe answered.
	Latency *Latency       `json:"latency_ms,omitempty"`
	ActiveS int            `json:"active_s"`
	Errors  map[string]int `json:"errors"`
}

// Latency of the answered probes, in milliseconds.
type Latency struct {
	P50 int `json:"p50"`
	Max int `json:"max"`
}

// timeFormat is how From and To are written.
const timeFormat = "2006-01-02T15:04:05Z"

func formatTime(t time.Time) string { return t.UTC().Format(timeFormat) }

func parseTime(s string) (time.Time, error) { return time.Parse(timeFormat, s) }

// normalized is w as it is sent: no null where the panel expects a list or
// an object.
func (w Window) normalized() Window {
	routes := make([]RouteWindow, len(w.Routes))
	for i, r := range w.Routes {
		if r.Errors == nil {
			r.Errors = map[string]int{}
		}
		routes[i] = r
	}
	w.Routes = routes
	return w
}
