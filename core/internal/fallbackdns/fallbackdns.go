// Package fallbackdns dials a host name through the system's DNS servers
// and, when they fail, through public ones.
//
// The Windows service resolves with Go's own resolver (the kill switch lets
// only the core's DNS out), which asks the servers of the network adapters
// and nothing else. A home router that answers SERVFAIL now and then ("server
// misbehaving") or a DNS server that does not answer then leaves the core
// without the hub or a subscription, while every other program on the
// computer still works through Windows' own client. A second try through
// public resolvers covers that.
package fallbackdns

import (
	"context"
	"errors"
	"fmt"
	"net"
	"net/http"
	"net/netip"
	"sync/atomic"
	"time"
)

// Servers are asked, in turn, when the system's servers fail. Yandex comes
// first: it answers from Russia, where foreign resolvers are sometimes cut.
var Servers = []string{"77.88.8.8:53", "1.1.1.1:53", "8.8.8.8:53"}

// Dialer resolves the name itself and dials the addresses it got.
type Dialer struct {
	// System is asked first; nil means net.DefaultResolver.
	System *net.Resolver
	// Fallback is asked when System fails; nil means Servers.
	Fallback *net.Resolver
	// Timeout bounds each address tried; zero means ten seconds.
	Timeout time.Duration
}

// Transport is http.DefaultTransport dialing through a Dialer.
func Transport() *http.Transport {
	t := http.DefaultTransport.(*http.Transport).Clone()
	t.DialContext = (&Dialer{}).DialContext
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
func (d *Dialer) Lookup(ctx context.Context, network, host string) ([]netip.Addr, error) {
	system := d.System
	if system == nil {
		system = net.DefaultResolver
	}
	addrs, err := system.LookupNetIP(ctx, network, host)
	if err != nil && ctx.Err() == nil {
		fallback := d.Fallback
		if fallback == nil {
			fallback = public
		}
		var fallbackErr error
		if addrs, fallbackErr = fallback.LookupNetIP(ctx, network, host); fallbackErr != nil {
			return nil, fmt.Errorf("%w (public DNS: %v)", err, fallbackErr)
		}
		err = nil
	}
	if err != nil {
		return nil, err
	}
	if len(addrs) == 0 {
		return nil, &net.DNSError{Err: "no addresses", Name: host, IsNotFound: true}
	}
	return order(addrs), nil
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
