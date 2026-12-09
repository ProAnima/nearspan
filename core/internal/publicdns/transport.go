// Package publicdns is a DNS server for sing-box that answers through
// another one and refuses an answer that leads to this computer or the local
// network.
//
// An own route whose transport opens with an HTTP request (ws, http,
// httpupgrade, grpc, a Shadowsocks plugin) must not be aimed at a router or
// a printer nearby: the request's path, host and headers are the route's.
// The address is checked when the route is added (links.Vet), but a name is
// only a name then - it may resolve to 192.168.1.1, today or after it was
// added. So such routes resolve their server through this, every time they
// connect, and one whose name leads home does not connect.
//
// The config uses {"type": "public-only", "tag": ..., "upstream": <tag of
// the server to ask>} and names it in the route's "domain_resolver".
package publicdns

import (
	"context"
	"errors"
	"fmt"
	"net/netip"

	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/sing-box/dns"
	"github.com/sagernet/sing-box/log"
	"github.com/sagernet/sing/service"

	mDNS "github.com/miekg/dns"

	"github.com/ProAnima/nearspan/core/links"
)

// Type is the server's type in the config.
const Type = "public-only"

// Options name the server the questions go to.
type Options struct {
	Upstream string `json:"upstream"`
}

// Register adds the server type to sing-box's registry.
func Register(registry *dns.TransportRegistry) {
	dns.RegisterTransport[Options](registry, Type, New)
}

// ErrLocal is the refusal of a name that resolves to a local address.
var ErrLocal = errors.New("the name resolves to this computer or the local network")

var _ adapter.DNSTransport = (*Transport)(nil)

// Transport asks its upstream and filters the answer.
type Transport struct {
	dns.TransportAdapter
	ctx      context.Context
	upstream string
}

// New builds the server; the upstream is looked up at the first question.
func New(ctx context.Context, _ log.ContextLogger, tag string, options Options) (adapter.DNSTransport, error) {
	if options.Upstream == "" || options.Upstream == tag {
		return nil, errors.New("public-only: upstream is required")
	}
	return &Transport{
		TransportAdapter: dns.NewTransportAdapter(Type, tag, []string{options.Upstream}),
		ctx:              ctx,
		upstream:         options.Upstream,
	}, nil
}

func (t *Transport) Start(adapter.StartStage, *adapter.Scope) error { return nil }

func (t *Transport) Close() error { return nil }

func (t *Transport) Reset() {}

func (t *Transport) Exchange(ctx context.Context, message *mDNS.Msg) (*mDNS.Msg, error) {
	manager := service.FromContext[adapter.DNSTransportManager](t.ctx)
	if manager == nil {
		return nil, errors.New("public-only: no DNS servers")
	}
	upstream, found := manager.Transport(t.upstream)
	if !found {
		return nil, fmt.Errorf("public-only: upstream %q not found", t.upstream)
	}
	response, err := upstream.Exchange(ctx, message)
	if err != nil {
		return nil, err
	}
	if err := Check(response); err != nil {
		return nil, err
	}
	return response, nil
}

func (t *Transport) ExchangeAsync(ctx context.Context, message *mDNS.Msg, callback func(*mDNS.Msg, error)) {
	callback(t.Exchange(ctx, message))
}

// Check refuses a response with a local address anywhere in it: one such
// record is enough, since the dialer may pick any.
func Check(response *mDNS.Msg) error {
	if response == nil {
		return nil
	}
	for _, section := range [][]mDNS.RR{response.Answer, response.Extra} {
		for _, record := range section {
			var addr netip.Addr
			switch rr := record.(type) {
			case *mDNS.A:
				addr, _ = netip.AddrFromSlice(rr.A)
			case *mDNS.AAAA:
				addr, _ = netip.AddrFromSlice(rr.AAAA)
			default:
				continue
			}
			if addr.IsValid() && links.LocalAddress(addr) {
				return ErrLocal
			}
		}
	}
	return nil
}
