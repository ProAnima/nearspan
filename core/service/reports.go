package service

import (
	"context"
	"log"
	"sync"
	"sync/atomic"
	"time"

	"github.com/ProAnima/nearspan/core/failover"
	"github.com/ProAnima/nearspan/core/routereport"
	"github.com/ProAnima/nearspan/core/version"
)

// Route reports (nearspan-relay/docs/route-reports.md): while the device runs
// a relay's config that offers them, is enrolled with that relay and the
// "server_reports" setting is on, the outcome of every failover probe is
// summed up in windows (package routereport) and sent to the panel that
// issued the config, with the device token. Nothing is collected for a
// device without a relay (its own routes only, its own Headscale or
// Tailscale, no network): there is no one to send it to. The device's own
// routes are counted only as the anonymous bucket "custom".
//
// The failover controller's hooks only touch the aggregator's memory; a
// ticker (RunReports) observes the VPN's state every second, queues the
// windows that closed and sends them from a goroutine of its own.

// reportTick is how often RunReports observes the VPN; reportSendTimeout
// bounds one send.
var (
	reportTick        = time.Second
	reportSendTimeout = 30 * time.Second
)

type reports struct {
	// agg is nil while nothing is collected; the controller's hooks read it
	// without a lock.
	agg atomic.Pointer[routereport.Aggregator]

	// tickMu makes a tick and turning the reports off exclusive, so a tick
	// under way cannot write the queue again after it was deleted.
	tickMu sync.Mutex

	mu sync.Mutex
	// aggDevice is the device agg collects for.
	aggDevice string
	// queue is loaded on first use; cleared: its file is known to be gone.
	queue   *routereport.Queue
	cleared bool
	// stopRev: the panel answered 404 while this config revision ran (stop
	// until a config offers reports again); stopTok: it answered 401 or 403
	// for this device token (stop until the device is enrolled again).
	stopRev string
	stopTok string
	// batchLimit is the most windows a request may carry (0: the contract's
	// 50); a 413 halves it for the next attempt, for as long as the service
	// runs.
	batchLimit int
	// sending: a send is under way; cancel ends it.
	sending bool
	cancel  context.CancelFunc
}

// onProbe is the failover controller's OnProbe hook. It runs under the
// controller's lock: memory only.
func (s *Service) onProbe(routeID string, at time.Time, latency time.Duration, err error) {
	if agg := s.reports.agg.Load(); agg != nil {
		agg.Probe(routeID, at, latency, err)
	}
}

// onControllerEvent is the failover controller's OnEvent hook: the event
// goes to the timeline, and switches and network changes are counted.
func (s *Service) onControllerEvent(e failover.Event) {
	s.addEvent(e)
	agg := s.reports.agg.Load()
	if agg == nil {
		return
	}
	switch e.Kind {
	case failover.EventSwitched:
		agg.Switched(e.At)
	case failover.EventNetworkReset:
		agg.NetworkChanged(e.At)
	}
}

// RunReports collects and sends route reports until ctx ends.
func (s *Service) RunReports(ctx context.Context) {
	ticker := time.NewTicker(reportTick)
	defer ticker.Stop()
	for {
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
		}
		s.guard("route reports", s.tickReports)
	}
}

// tickReports starts or stops the collection as the config and the setting
// say, tells the aggregator what the VPN does now, and queues and sends the
// windows that closed.
func (s *Service) tickReports() {
	r := &s.reports
	r.tickMu.Lock()
	defer r.tickMu.Unlock()

	now := s.opts.Now()
	s.mu.Lock()
	relay := s.relayLocked()
	on := s.local.ServerReportsOn()
	ctrl, connected := s.ctrl, s.engine != nil
	s.mu.Unlock()
	s.enroll.mu.Lock()
	var device deviceState
	enrolled := s.enroll.device != nil
	if enrolled {
		device = *s.enroll.device
	}
	s.enroll.mu.Unlock()

	if !on || relay == nil || !enrolled {
		// Off, or no relay to report to: nothing is kept either.
		s.stopReports(true)
		return
	}
	interval, offered := relay.RouteReportsInterval()
	r.mu.Lock()
	stopped := r.stopRev == relay.Revision || r.stopTok == device.Token
	r.mu.Unlock()
	if !offered || stopped {
		// What is queued stays (it ages out): a later config may ask again.
		s.stopReports(false)
		return
	}

	queue := s.reportQueue(device.ID)
	cfg := routereport.Config{Interval: interval, Revision: relay.Revision, RelayRoutes: relay.RouteIDs()}
	r.mu.Lock()
	agg := r.agg.Load()
	if agg == nil || r.aggDevice != device.ID {
		agg = routereport.NewAggregator(cfg)
		// A window already queued is never collected again. The newest one
		// may lie ahead (the clock was set back since): the aggregator then
		// falls back on the newest one that does not.
		agg.NotBefore(queue.LastEndBy(now.Add(interval)))
		agg.NotBefore(queue.LastEnd())
		r.aggDevice = device.ID
		r.agg.Store(agg)
	} else {
		agg.Configure(cfg)
	}
	r.mu.Unlock()

	st := routereport.State{Connected: connected && ctrl != nil}
	if st.Connected {
		snap := ctrl.Snapshot()
		switch snap.Mode {
		case failover.ModeReconnecting:
			st.Reconnecting = true
		case failover.ModePrimary, failover.ModeReserve, failover.ModePinned:
			st.Route = snap.Active
		}
	}
	agg.Observe(now, st)
	closed := agg.TakeClosed()
	if len(closed) == 0 {
		return
	}
	if err := queue.Add(closed...); err != nil {
		log.Printf("route reports: queue: %v", err)
	}
	s.sendReports(device, relay.Revision, queue)
}

// reportQueue is the queue of the device, loaded from disk on first use.
func (s *Service) reportQueue(deviceID string) *routereport.Queue {
	r := &s.reports
	r.mu.Lock()
	defer r.mu.Unlock()
	if r.queue == nil || r.queue.Device() != deviceID {
		// A queue of another device (enrolled again) is dropped by OpenQueue.
		r.queue = routereport.OpenQueue(s.path(routereport.FileName), deviceID, s.opts.Now)
	}
	r.cleared = false
	return r.queue
}

// stopReports stops collecting; with clear it also ends a send under way
// and deletes the queue. Caller holds reports.tickMu.
func (s *Service) stopReports(clear bool) {
	r := &s.reports
	r.agg.Store(nil)
	r.mu.Lock()
	defer r.mu.Unlock()
	r.aggDevice = ""
	if !clear {
		return
	}
	if r.cancel != nil {
		r.cancel()
	}
	if r.cleared {
		return
	}
	var err error
	if r.queue != nil {
		err = r.queue.Clear()
	} else {
		err = routereport.RemoveFile(s.path(routereport.FileName))
	}
	if err != nil {
		log.Printf("route reports: delete queue: %v", err)
		return
	}
	r.queue, r.cleared = nil, true
}

// disableReports stops the reports at once and deletes what was queued (the
// setting was turned off, or the relay was left).
func (s *Service) disableReports() {
	s.reports.tickMu.Lock()
	defer s.reports.tickMu.Unlock()
	s.stopReports(true)
}

// sendReports sends one batch from the queue in the background, unless a
// send is already under way. The panel's answer may stop the reports: 404
// until a config offers them again, 401 or 403 until the device is
// enrolled again.
func (s *Service) sendReports(device deviceState, revision string, queue *routereport.Queue) {
	r := &s.reports
	r.mu.Lock()
	if r.sending {
		r.mu.Unlock()
		return
	}
	ctx, cancel := context.WithTimeout(context.Background(), reportSendTimeout)
	r.sending, r.cancel = true, cancel
	limit := r.batchLimit
	r.mu.Unlock()
	go func() {
		defer func() {
			cancel()
			r.mu.Lock()
			r.sending, r.cancel = false, nil
			r.mu.Unlock()
		}()
		s.guard("route reports", func() {
			client, err := s.panelClient(device.PanelBase, device.endpoints())
			if err != nil {
				return
			}
			sender := routereport.Sender{
				Queue:  queue,
				Client: routereport.Client{Version: version.Version, Platform: string(s.opts.Platform)},
				Post: func(ctx context.Context, body []byte) error {
					return client.SendRouteReports(ctx, device.Token, body)
				},
				Limit: limit,
			}
			outcome, _ := sender.SendOnce(ctx)
			r.mu.Lock()
			defer r.mu.Unlock()
			r.batchLimit = sender.Limit
			switch outcome {
			case routereport.StopOffer:
				r.stopRev = revision
			case routereport.StopAuth:
				r.stopTok = device.Token
			}
			if outcome != routereport.Sent && outcome != routereport.Idle {
				// The outcome only: never the panel's text or an address.
				log.Printf("route reports: %s", outcome)
			}
		})
	}()
}
