package panel

import (
	"context"
	"crypto/tls"
	"errors"
	"net"
	"net/http"
	"net/url"
	"os"
	"strings"
	"sync"
	"time"

	"github.com/ProAnima/nearspan/core/internal/fallbackdns"
	"github.com/ProAnima/nearspan/core/internal/roots"
)

// Ingress addresses are entry points that forward TCP to the panel's server
// (where the panel routes by TLS server name). Some networks block the
// server's own address outright (seen on Russian home and mobile ISPs); the
// client then connects through an ingress and still speaks TLS to the real
// host name, so the certificate is verified as usual and the ingress cannot
// read or change anything. The list comes from the panel's config (or the
// enrollment link before it); NEARSPAN_INGRESS (comma-separated host:port)
// overrides it for development.

// directTimeout is how long a direct connection may take before the
// ingress is tried; blockedFor is how long a failed direct path is skipped.
// directHandshake bounds the TLS handshake over the direct path: some ISPs
// let TCP to the server through and then stall or crawl its TLS (seen in
// Russia: five seconds, or never), which no dial timeout catches.
const (
	directTimeout = 4 * time.Second
	ingressTimout = 8 * time.Second
	ingressTLS    = 12 * time.Second
	blockedFor    = 10 * time.Minute
)

var directHandshake = 6 * time.Second

// ingressDialer dials directly first and falls back to the ingress list for
// hosts it covers, remembering when the direct path was blocked.
type ingressDialer struct {
	ingress []string
	covers  func(host, port string) bool
	// dialer resolves names through the system's DNS and, when it fails or
	// keeps quiet, public servers (as with another VPN's strict routing).
	dialer *fallbackdns.Dialer
	// tlsConfig is the client TLS config for a host (tests add their CA).
	tlsConfig func(host string) *tls.Config
	// paths remembers blocked direct paths; New shares one across clients.
	paths *blockedPaths
}

// blockedPaths are direct paths ("host:port") that failed, until when.
type blockedPaths struct {
	mu    sync.Mutex
	until map[string]time.Time
}

func newBlockedPaths() *blockedPaths { return &blockedPaths{until: map[string]time.Time{}} }

// sharedPaths keeps what was learned about blocked paths across clients
// (the service builds a client for every call).
var sharedPaths = newBlockedPaths()

func newIngressDialer(ingress []string, covers func(host, port string) bool) *ingressDialer {
	return &ingressDialer{ingress: ingress, covers: covers, dialer: &fallbackdns.Dialer{}, paths: newBlockedPaths()}
}

// envIngress is NEARSPAN_INGRESS, a development override of the ingress
// list; nil when it is not set.
func envIngress() []string {
	v := strings.TrimSpace(os.Getenv("NEARSPAN_INGRESS"))
	if v == "" {
		return nil
	}
	var out []string
	for _, a := range strings.Split(v, ",") {
		if a = strings.TrimSpace(a); a != "" {
			out = append(out, a)
		}
	}
	return out
}

// coverBases: only the hosts of the panel's own base URLs, on their ports,
// go through the ingress; nothing else this client might dial does.
func coverBases(bases []string) func(host, port string) bool {
	covered := map[string]bool{}
	for _, b := range bases {
		u, err := url.Parse(b)
		if err != nil || u.Hostname() == "" {
			continue
		}
		port := u.Port()
		if port == "" {
			port = "443"
			if strings.EqualFold(u.Scheme, "http") {
				port = "80"
			}
		}
		covered[net.JoinHostPort(strings.ToLower(u.Hostname()), port)] = true
	}
	return func(host, port string) bool { return covered[net.JoinHostPort(strings.ToLower(host), port)] }
}

func (d *ingressDialer) DialContext(ctx context.Context, network, addr string) (net.Conn, error) {
	host, port, err := net.SplitHostPort(addr)
	if err != nil || len(d.ingress) == 0 || !d.covers(host, port) {
		return d.dialer.DialContext(ctx, network, addr)
	}
	if !d.isBlocked(addr) {
		dctx, cancel := context.WithTimeout(ctx, directTimeout)
		conn, err := d.dialer.DialContext(dctx, network, addr)
		cancel()
		if err == nil {
			return conn, nil
		}
		if ctx.Err() != nil {
			return nil, ctx.Err()
		}
		d.markBlocked(addr)
	}
	var errs []error
	for _, ingress := range d.ingress {
		ictx, cancel := context.WithTimeout(ctx, ingressTimout)
		conn, err := d.dialer.DialContext(ictx, network, ingress)
		cancel()
		if err == nil {
			return conn, nil
		}
		errs = append(errs, err)
	}
	// The ingress may be down while the direct path came back.
	d.clearBlocked(addr)
	return nil, errors.Join(errs...)
}

// DialTLSContext connects and completes the TLS handshake. For the panel's
// hosts a direct path whose handshake stalls counts as blocked, exactly
// like one that cannot connect, and the ingress is used instead; the
// handshake through the ingress still names and verifies the panel's host
// (server name and certificate), never the forwarder's.
func (d *ingressDialer) DialTLSContext(ctx context.Context, network, addr string) (net.Conn, error) {
	host, port, err := net.SplitHostPort(addr)
	if err != nil {
		return nil, err
	}
	if len(d.ingress) == 0 || !d.covers(host, port) {
		raw, err := d.dialer.DialContext(ctx, network, addr)
		if err != nil {
			return nil, err
		}
		return d.handshake(ctx, raw, host, 0)
	}
	if !d.isBlocked(addr) {
		dctx, cancel := context.WithTimeout(ctx, directTimeout)
		raw, err := d.dialer.DialContext(dctx, network, addr)
		cancel()
		if err == nil {
			conn, err := d.handshake(ctx, raw, host, directHandshake)
			if err == nil {
				return conn, nil
			}
		}
		if ctx.Err() != nil {
			return nil, ctx.Err()
		}
		d.markBlocked(addr)
	}
	var errs []error
	for _, ingress := range d.ingress {
		ictx, cancel := context.WithTimeout(ctx, ingressTimout)
		raw, err := d.dialer.DialContext(ictx, network, ingress)
		cancel()
		if err == nil {
			conn, err := d.handshake(ctx, raw, host, ingressTLS)
			if err == nil {
				return conn, nil
			}
			errs = append(errs, err)
			continue
		}
		errs = append(errs, err)
	}
	d.clearBlocked(addr)
	return nil, errors.Join(errs...)
}

// handshake runs the TLS handshake on raw within limit (0: the caller's
// context only) and closes raw when it fails.
func (d *ingressDialer) handshake(ctx context.Context, raw net.Conn, host string, limit time.Duration) (net.Conn, error) {
	cfg := &tls.Config{ServerName: host, NextProtos: []string{"http/1.1"}, RootCAs: roots.Pool()}
	if d.tlsConfig != nil {
		cfg = d.tlsConfig(host)
	}
	if limit > 0 {
		var cancel context.CancelFunc
		ctx, cancel = context.WithTimeout(ctx, limit)
		defer cancel()
	}
	conn := tls.Client(raw, cfg)
	if err := conn.HandshakeContext(ctx); err != nil {
		raw.Close()
		return nil, err
	}
	return conn, nil
}

func (d *ingressDialer) isBlocked(addr string) bool {
	d.paths.mu.Lock()
	defer d.paths.mu.Unlock()
	until, ok := d.paths.until[addr]
	return ok && time.Now().Before(until)
}

func (d *ingressDialer) markBlocked(addr string) {
	d.paths.mu.Lock()
	defer d.paths.mu.Unlock()
	d.paths.until[addr] = time.Now().Add(blockedFor)
}

func (d *ingressDialer) clearBlocked(addr string) {
	d.paths.mu.Lock()
	defer d.paths.mu.Unlock()
	delete(d.paths.until, addr)
}

func newHTTPClient(d *ingressDialer) *http.Client {
	return &http.Client{
		Timeout: 30 * time.Second,
		Transport: &http.Transport{
			Proxy:       http.ProxyFromEnvironment,
			DialContext: d.DialContext,
			// TLS is done by the dialer, so a stalled handshake can fall
			// back to the ingress (HTTP/1.1: the panel needs nothing more).
			DialTLSContext:      d.DialTLSContext,
			TLSHandshakeTimeout: 10 * time.Second,
			IdleConnTimeout:     90 * time.Second,
		},
	}
}
