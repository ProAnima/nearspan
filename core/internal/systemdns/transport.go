// Package systemdns is a DNS server for sing-box that asks the machine's own
// DNS first and another server of the config when that fails or keeps quiet
// (package fallbackdns, which finds the relay the same way).
//
// The private network of a server runs on it. The DNS server a relay names
// is out of reach behind an egress firewall, and it does not know a name
// that lives inside the server's network or in its /etc/hosts: such a server
// joined the relay and never came into the private network. Everywhere else
// the machine's own DNS is not to be relied on: another VPN or the kill
// switch may hold it.
//
// The config uses {"type": "system-first", "tag": ..., "upstream": <tag of
// the server to ask next>}.
package systemdns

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

	"github.com/ProAnima/nearspan/core/internal/fallbackdns"
)

// Type is the server's type in the config.
const Type = "system-first"

// ttl is how long an answer is kept, in seconds: the system's resolver does
// not say how long it may be.
const ttl = 60

// Options name the server that is asked when the machine's own does not help.
type Options struct {
	Upstream string `json:"upstream"`
}

// Register adds the server type to sing-box's registry.
func Register(registry *dns.TransportRegistry) {
	dns.RegisterTransport[Options](registry, Type, New)
}

var _ adapter.DNSTransport = (*Transport)(nil)

// Transport answers the questions about addresses; any other goes to the
// upstream as it is.
type Transport struct {
	dns.TransportAdapter
	ctx      context.Context
	upstream string
	dialer   fallbackdns.Dialer
}

// New builds the server; the upstream is looked up at the first question.
func New(ctx context.Context, _ log.ContextLogger, tag string, options Options) (adapter.DNSTransport, error) {
	if options.Upstream == "" || options.Upstream == tag {
		return nil, errors.New("system-first: upstream is required")
	}
	t := &Transport{
		TransportAdapter: dns.NewTransportAdapter(Type, tag, []string{options.Upstream}),
		ctx:              ctx,
		upstream:         options.Upstream,
	}
	t.dialer.FallbackLookup = t.askUpstream
	return t, nil
}

func (t *Transport) Start(adapter.StartStage, *adapter.Scope) error { return nil }

func (t *Transport) Close() error { return nil }

func (t *Transport) Reset() {}

func (t *Transport) Exchange(ctx context.Context, message *mDNS.Msg) (*mDNS.Msg, error) {
	if len(message.Question) != 1 {
		return nil, errors.New("system-first: one question is expected")
	}
	question := message.Question[0]
	if question.Qclass != mDNS.ClassINET || (question.Qtype != mDNS.TypeA && question.Qtype != mDNS.TypeAAAA) {
		upstream, err := t.server()
		if err != nil {
			return nil, err
		}
		return upstream.Exchange(ctx, message)
	}
	// Both families are asked for whatever the question is: a name without
	// an IPv6 address is known to the machine's DNS all the same, and the
	// upstream, which may be out of reach, is not waited for.
	addrs, err := t.dialer.Lookup(ctx, "ip", dns.FqdnToDomain(question.Name))
	if err != nil {
		return nil, err
	}
	return dns.FixedResponse(message.Id, question, addrs, ttl), nil
}

func (t *Transport) ExchangeAsync(ctx context.Context, message *mDNS.Msg, callback func(*mDNS.Msg, error)) {
	go func() { callback(t.Exchange(ctx, message)) }()
}

func (t *Transport) server() (adapter.DNSTransport, error) {
	manager := service.FromContext[adapter.DNSTransportManager](t.ctx)
	if manager == nil {
		return nil, errors.New("system-first: no DNS servers")
	}
	upstream, found := manager.Transport(t.upstream)
	if !found {
		return nil, fmt.Errorf("system-first: upstream %q not found", t.upstream)
	}
	return upstream, nil
}

// askUpstream is the fallback's lookup: both families at once.
func (t *Transport) askUpstream(ctx context.Context, _, host string) ([]netip.Addr, error) {
	upstream, err := t.server()
	if err != nil {
		return nil, err
	}
	type answer struct {
		addrs []netip.Addr
		err   error
	}
	kinds := []uint16{mDNS.TypeA, mDNS.TypeAAAA}
	answers := make(chan answer, len(kinds))
	for _, kind := range kinds {
		go func() {
			message := new(mDNS.Msg)
			message.SetQuestion(mDNS.Fqdn(host), kind)
			response, err := upstream.Exchange(ctx, message)
			if err == nil && response.Rcode != mDNS.RcodeSuccess {
				err = fmt.Errorf("lookup %s: %s", host, mDNS.RcodeToString[response.Rcode])
			}
			if err != nil {
				answers <- answer{err: err}
				return
			}
			answers <- answer{addrs: dns.MessageToAddresses(response)}
		}()
	}
	var addrs []netip.Addr
	for range kinds {
		a := <-answers
		addrs = append(addrs, a.addrs...)
		if err == nil {
			err = a.err
		}
	}
	if len(addrs) > 0 {
		return addrs, nil
	}
	return nil, err
}
