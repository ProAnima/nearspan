package service

import (
	"context"
	"log"
	"time"

	"github.com/ProAnima/nearspan/core/engine"
)

// How the DNS of a running VPN is watched (watchDNS).
var (
	dnsFirstCheck = 5 * time.Second  // after the start
	dnsCheckEvery = time.Minute      // while names resolve
	dnsRetryAfter = 15 * time.Second // after a failed check
	dnsTimeout    = 10 * time.Second // one check
)

// dnsFailuresShown is how many checks in a row must fail before the status
// says so: one lost answer is not a broken DNS.
const dnsFailuresShown = 2

// watchDNS checks, while eng runs, that names resolve on the device the way
// apps have them resolved (engine.CheckDNS), and keeps the outcome for
// Status.DNSError. The route checks cannot see this: a route answered all of
// them while DNS over HTTPS failed on a certificate Windows had not fetched,
// so the app said the VPN worked while no site through it opened.
func (s *Service) watchDNS(ctx context.Context, eng *engine.Engine) {
	wait, failures := dnsFirstCheck, 0
	for {
		timer := time.NewTimer(wait)
		select {
		case <-ctx.Done():
			timer.Stop()
			return
		case <-timer.C:
		}
		var err error
		s.guard("dns check", func() {
			checkCtx, cancel := context.WithTimeout(ctx, dnsTimeout)
			defer cancel()
			err = eng.CheckDNS(checkCtx)
		})
		if ctx.Err() != nil {
			return
		}
		if err == nil {
			failures, wait = 0, dnsCheckEvery
		} else {
			failures, wait = failures+1, dnsRetryAfter
		}
		s.noteDNS(eng, failures, err)
	}
}

// noteDNS keeps the outcome of a check of eng, if eng still runs.
func (s *Service) noteDNS(eng *engine.Engine, failures int, err error) {
	msg := ""
	if err != nil && failures >= dnsFailuresShown {
		msg = err.Error()
	}
	s.mu.Lock()
	defer s.mu.Unlock()
	if s.engine != eng {
		return
	}
	s.dnsChecked = s.opts.Now().Round(0)
	if err == nil {
		s.dnsWorked = true
	}
	switch {
	case msg != "" && s.dnsError == "":
		log.Printf("dns: names do not resolve through the VPN: %s", msg)
	case msg == "" && s.dnsError != "":
		log.Printf("dns: names resolve again")
	}
	s.dnsError = msg
}
