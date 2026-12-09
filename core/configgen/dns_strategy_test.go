package configgen

import (
	"context"
	"encoding/json"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/internal/awg"
	mDNS "github.com/miekg/dns"
	box "github.com/sagernet/sing-box"
	"github.com/sagernet/sing-box/adapter"
	"github.com/sagernet/sing-box/include"
	"github.com/sagernet/sing-box/option"
	sjson "github.com/sagernet/sing/common/json"
	"github.com/sagernet/sing/service"
)

// Apps asking for IPv6 addresses get none: the DNS section the client
// builds answers AAAA with an empty reply, without asking upstream, so a
// route whose server has no IPv6 is never handed IPv6 connections.
func TestAppsGetIPv4AddressesOnly(t *testing.T) {
	data, err := Build(input(t, Windows))
	if err != nil {
		t.Fatal(err)
	}
	var full map[string]any
	_ = json.Unmarshal(data, &full)
	// The DNS section exactly as built, in a box that needs no TUN; the
	// upstream servers point nowhere, so only a local answer can succeed.
	d := full["dns"].(map[string]any)
	d["servers"] = []any{
		map[string]any{"type": "udp", "tag": TagDNSRemote, "server": "127.0.0.1", "server_port": 9},
		map[string]any{"type": "udp", "tag": TagDNSDirect, "server": "127.0.0.1", "server_port": 9},
	}
	delete(d, "rules")
	cfg := map[string]any{"log": map[string]any{"level": "error"}, "dns": d,
		"outbounds": []any{map[string]any{"type": "direct", "tag": TagDirect}}}
	raw, _ := json.Marshal(cfg)
	outs := include.OutboundRegistry()
	awg.Register(outs)
	ctx := box.Context(context.Background(), include.InboundRegistry(), outs, include.EndpointRegistry(),
		include.DNSTransportRegistry(), include.ServiceRegistry(), include.CertificateProviderRegistry())
	opts, err := sjson.UnmarshalExtendedContext[option.Options](ctx, raw)
	if err != nil {
		t.Fatal(err)
	}
	inst, err := box.New(box.Options{Context: ctx, Options: opts})
	if err != nil {
		t.Fatal(err)
	}
	if err := inst.Start(); err != nil {
		t.Fatal(err)
	}
	defer inst.Close()
	router := service.FromContext[adapter.DNSRouter](ctx)
	q := new(mDNS.Msg)
	q.SetQuestion("example.com.", mDNS.TypeAAAA)
	qctx, cancel := context.WithTimeout(context.Background(), 3*time.Second)
	defer cancel()
	resp, err := router.Exchange(qctx, q, adapter.DNSQueryOptions{})
	if err != nil {
		t.Fatalf("an AAAA question is answered locally, empty: %v", err)
	}
	if len(resp.Answer) != 0 || resp.Rcode != mDNS.RcodeSuccess {
		t.Fatalf("no IPv6 addresses: %v", resp)
	}
}
