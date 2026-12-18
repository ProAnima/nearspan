package engine

import (
	"context"
	"errors"
	"net/netip"
	"net/url"

	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/sing/service"
)

// CheckDNS resolves the host names of the probe targets the way a program
// on the device has its names resolved: through the config's DNS rules and
// servers, past the cache. A route check fetches the targets through the
// route and the server resolves them there, so it says nothing about the
// device's own DNS: a route can answer every check while no name an app asks
// for resolves (DNS over HTTPS whose certificate cannot be verified, say).
// Any name that resolves is enough; targets given as addresses are not
// asked, and with no name to ask there is nothing to find wrong.
func (e *Engine) CheckDNS(ctx context.Context) error {
	router := service.FromContext[adapter.DNSRouter](e.ctx)
	if router == nil {
		return errors.New("engine: no DNS router")
	}
	var errs []error
	for _, host := range checkHosts(e.targets) {
		addrs, err := router.Lookup(ctx, host, adapter.DNSQueryOptions{DisableCache: true})
		if err == nil && len(addrs) > 0 {
			return nil
		}
		if err == nil {
			err = errors.New("no addresses for " + host)
		}
		errs = append(errs, err)
		if ctx.Err() != nil {
			break
		}
	}
	return errors.Join(errs...)
}

// checkHosts are the distinct host names of the targets, in their order.
func checkHosts(targets []string) []string {
	var hosts []string
	seen := map[string]bool{}
	for _, t := range targets {
		u, err := url.Parse(t)
		if err != nil {
			continue
		}
		host := u.Hostname()
		if _, err := netip.ParseAddr(host); err == nil || host == "" || seen[host] {
			continue
		}
		seen[host] = true
		hosts = append(hosts, host)
	}
	return hosts
}
