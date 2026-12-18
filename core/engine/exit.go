package engine

import (
	"bufio"
	"context"
	cryptotls "crypto/tls"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/netip"
	"strings"
	"time"

	M "github.com/sagernet/sing/common/metadata"
	N "github.com/sagernet/sing/common/network"

	"github.com/ProAnima/nearspan/core/internal/roots"
)

// Exit is what a site sees of traffic that leaves through a route: the
// address it comes from and the country that address is registered in.
type Exit struct {
	IP        string `json:"ip"`
	Country   string `json:"country"`
	LatencyMs int64  `json:"latency_ms"`
}

// exitURLs answer with the caller's address and country as "key=value"
// lines (Cloudflare's trace). Any of them will do.
var exitURLs = []string{"https://www.cloudflare.com/cdn-cgi/trace", "https://one.one.one.one/cdn-cgi/trace"}

// Exit asks, through one route, where its traffic comes out. It is how the
// user learns that a bought proxy works at all and which country a service
// will take them for.
func (e *Engine) Exit(ctx context.Context, routeID string) (Exit, error) {
	ob, ok := e.box.Outbound().Outbound(routeID)
	if !ok {
		return Exit{}, fmt.Errorf("engine: unknown route %q", routeID)
	}
	client := &http.Client{Transport: &http.Transport{
		DisableKeepAlives: true,
		TLSClientConfig:   &cryptotls.Config{RootCAs: roots.Pool()},
		DialContext: func(ctx context.Context, _, addr string) (net.Conn, error) {
			return ob.DialContext(ctx, N.NetworkTCP, M.ParseSocksaddr(addr))
		},
	}}
	var lastErr error
	for _, target := range exitURLs {
		exit, err := fetchExit(ctx, client, target)
		if err == nil {
			return exit, nil
		}
		lastErr = err
		if ctx.Err() != nil {
			break
		}
	}
	return Exit{}, lastErr
}

func fetchExit(ctx context.Context, client *http.Client, target string) (Exit, error) {
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, target, nil)
	if err != nil {
		return Exit{}, err
	}
	started := time.Now()
	resp, err := client.Do(req)
	if err != nil {
		return Exit{}, err
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return Exit{}, fmt.Errorf("engine: exit check answered %s", resp.Status)
	}
	exit := Exit{LatencyMs: time.Since(started).Milliseconds()}
	lines := bufio.NewScanner(io.LimitReader(resp.Body, 16<<10))
	for lines.Scan() {
		key, value, _ := strings.Cut(strings.TrimSpace(lines.Text()), "=")
		switch key {
		case "ip":
			if addr, err := netip.ParseAddr(value); err == nil {
				exit.IP = addr.String()
			}
		case "loc":
			if len(value) == 2 {
				exit.Country = strings.ToUpper(value)
			}
		}
	}
	if exit.IP == "" {
		return Exit{}, errors.New("engine: exit check gave no address")
	}
	return exit, nil
}
