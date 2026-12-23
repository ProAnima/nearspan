// Package fallbackdns dials a host name through the system's DNS and, when
// it fails or keeps quiet, through public servers.
//
// On Windows the system's DNS is asked two ways at once (systemResolvers).
// Windows' own DNS client is what every other program uses: it follows
// another VPN on the computer, such as Throne, whose TUN with strict routing
// lets no DNS query out of the other adapters. Go's own resolver asks the
// servers of the adapters straight from the core's process: it is the one
// that works while the kill switch is on, which lets only the core's DNS
// out. Whichever answers first is used.
//
// A home router that answers SERVFAIL now and then ("server misbehaving")
// or a DNS server that does not answer at all still leaves the core without
// the relay, the hub or a subscription. The public servers are therefore
// asked as well when the system's fail, when they have been quiet for a
// moment (HedgeAfter), and right away for a while after they were found
// quiet.
package fallbackdns

import (
	"context"
	"crypto/tls"
	"errors"
	"fmt"
	"net"
	"net/http"
	"net/netip"
	"sync/atomic"
	"time"

	"github.com/ProAnima/nearspan/core/internal/roots"
)

// Servers are asked, in turn, when the system's servers fail. Yandex comes
// first: it answers from Russia, where foreign resolvers are sometimes cut.
var Servers = []string{"77.88.8.8:53", "1.1.1.1:53", "8.8.8.8:53"}

// hedgeAfter is how long the system's servers are asked alone before the
// public ones are asked as well.
const hedgeAfter = time.Second

// quietFor is how long, after the system's servers did not answer in time,
// the public ones are asked together with them from the start.
const quietFor = 2 * time.Minute

// systemQuiet is until when (Unix nanoseconds) the computer's own servers
// count as quiet; it is shared by every Dialer that asks them.
var systemQuiet atomic.Int64

// Dialer resolves the name itself and dials the addresses it got.
type Dialer struct {
	// System is asked first; nil means the system's DNS (systemResolvers).
	System *net.Resolver
	// Fallback is asked when System fails or keeps quiet; nil means Servers.
	Fallback *net.Resolver
	// FallbackLookup replaces Fallback by anything that finds addresses;
	// network is "ip", "ip4" or "ip6".
	FallbackLookup func(ctx context.Context, network, host string) ([]netip.Addr, error)
	// Timeout bounds each address tried; zero means ten seconds.
	Timeout time.Duration
	// HedgeAfter is how long System is asked alone; zero means a second.
	HedgeAfter time.Duration

	// systems replaces the system's DNS in tests (several, as on Windows).
	systems []*net.Resolver
	// quiet is systemQuiet for a Dialer with its own System.
	quiet atomic.Int64
}

// Transport is http.DefaultTransport dialing through a Dialer and trusting
// Mozilla's roots as well as the system's (package roots).
func Transport() *http.Transport {
	t := http.DefaultTransport.(*http.Transport).Clone()
	t.DialContext = (&Dialer{}).DialContext
	t.TLSClientConfig = &tls.Config{RootCAs: roots.Pool()}
	return t
}

// Client is an http.Client with Transport and the given timeout.
func Client(timeout time.Duration) *http.Client {
	return &http.Client{Timeout: timeout, Transport: Transport()}
}

var next atomic.Uint32

// public asks Servers in turn: every query Go's resolver sends goes to the
// next one, so a server that fails is followed by another.
var public = &net.Resolver{
	PreferGo: true,
	Dial: func(ctx context.Context, network, _ string) (net.Conn, error) {
		server := Servers[int(next.Add(1)-1)%len(Servers)]
		var d net.Dialer
		return d.DialContext(ctx, network, server)
	},
}

// DialContext has the signature of net.Dialer's.
func (d *Dialer) DialContext(ctx context.Context, network, addr string) (net.Conn, error) {
	host, port, err := net.SplitHostPort(addr)
	if err != nil {
		return nil, err
	}
	timeout := d.Timeout
	if timeout == 0 {
		timeout = 10 * time.Second
	}
	dialer := net.Dialer{Timeout: timeout}
	if _, err := netip.ParseAddr(host); err == nil {
		return dialer.DialContext(ctx, network, addr)
	}
	addrs, err := d.Lookup(ctx, ipNetwork(network), host)
	if err != nil {
		return nil, err
	}
	var first error
	for _, ip := range addrs {
		conn, err := dialer.DialContext(ctx, network, net.JoinHostPort(ip.String(), port))
		if err == nil {
			return conn, nil
		}
		if first == nil {
			first = err
		}
		if ctx.Err() != nil {
			break
		}
	}
	return nil, first
}

// Lookup returns the addresses of host, IPv4 first (IPv6 is the one more
// often broken at home). network is "ip", "ip4" or "ip6".
//
// The system's DNS is asked first. The public servers are asked as well
// when it fails, when it has not answered within HedgeAfter, or at once
// while it counts as quiet; the first answer with addresses wins. A name
// the system's DNS knows is thus never sent to the public servers while it
// works.
func (d *Dialer) Lookup(ctx context.Context, network, host string) ([]netip.Addr, error) {
	systems := systemResolvers()
	if d.System != nil {
		systems = []*net.Resolver{d.System}
	}
	if d.systems != nil {
		systems = d.systems
	}
	fallback := d.FallbackLookup
	switch {
	case fallback != nil:
	case d.Fallback != nil:
		fallback = d.Fallback.LookupNetIP
	default:
		fallback = public.LookupNetIP
	}
	quiet := d.quietUntil()
	hedge := d.HedgeAfter
	if hedge <= 0 {
		hedge = hedgeAfter
	}
	if time.Now().UnixNano() < quiet.Load() {
		hedge = 0
	}

	type answer struct {
		addrs  []netip.Addr
		err    error
		public bool
	}
	lookupCtx, cancel := context.WithCancel(ctx)
	defer cancel()
	answers := make(chan answer, 2)
	ask := func(lookup func(context.Context, string, string) ([]netip.Addr, error), public bool) {
		go func() {
			addrs, err := lookup(lookupCtx, network, host)
			if err == nil && len(addrs) == 0 {
				err = &net.DNSError{Err: "no addresses", Name: host, IsNotFound: true}
			}
			answers <- answer{addrs, err, public}
		}()
	}
	for _, r := range systems {
		ask(r.LookupNetIP, false)
	}
	timer := time.NewTimer(hedge)
	defer timer.Stop()
	hedged := timer.C
	var systemErr, publicErr error
	asked, systemsLeft, publicAsked := len(systems), len(systems), false
	askPublic := func() {
		if !publicAsked {
			publicAsked, hedged = true, nil
			asked++
			ask(fallback, true)
		}
	}
	for asked > 0 {
		select {
		case <-hedged:
			askPublic()
		case a := <-answers:
			asked--
			if a.err == nil {
				if a.public {
					if systemErr == nil {
						// The system's servers had their head start and
						// said nothing.
						quiet.Store(time.Now().Add(quietFor).UnixNano())
					}
				} else {
					quiet.Store(0)
				}
				return order(a.addrs), nil
			}
			if a.public {
				publicErr = a.err
				continue
			}
			if systemErr == nil {
				systemErr = a.err
			}
			if systemsLeft--; systemsLeft == 0 && ctx.Err() == nil {
				askPublic()
			}
		case <-ctx.Done():
			if systemErr == nil {
				systemErr = &net.DNSError{Err: ctx.Err().Error(), Name: host, IsTimeout: true}
			}
			return nil, systemErr
		}
	}
	if publicErr != nil {
		return nil, fmt.Errorf("%w (public DNS: %v)", systemErr, publicErr)
	}
	return nil, systemErr
}

// quietUntil is where this Dialer keeps until when its system servers count
// as quiet: shared for the computer's own servers, its own otherwise.
func (d *Dialer) quietUntil() *atomic.Int64 {
	if d.System == nil && d.systems == nil {
		return &systemQuiet
	}
	return &d.quiet
}

func order(addrs []netip.Addr) []netip.Addr {
	ordered := make([]netip.Addr, 0, len(addrs))
	for _, v4 := range []bool{true, false} {
		for _, a := range addrs {
			a = a.Unmap()
			if a.Is4() == v4 {
				ordered = append(ordered, a)
			}
		}
	}
	return ordered
}

func ipNetwork(network string) string {
	switch network {
	case "tcp4", "udp4":
		return "ip4"
	case "tcp6", "udp6":
		return "ip6"
	}
	return "ip"
}

// Unreachable tells whether err means the far end could not be reached at
// all (a name that did not resolve, a connection refused or timed out), as
// opposed to an answer that was wrong.
func Unreachable(err error) bool {
	if err == nil {
		return false
	}
	var dnsErr *net.DNSError
	var opErr *net.OpError
	var netErr net.Error
	switch {
	case errors.As(err, &dnsErr), errors.As(err, &opErr):
		return true
	case errors.As(err, &netErr) && netErr.Timeout():
		return true
	case errors.Is(err, context.DeadlineExceeded):
		return true
	}
	return false
}
