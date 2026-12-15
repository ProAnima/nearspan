package service

import (
	"context"
	"errors"
	"testing"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
)

// A plain proxy added next to the relay's routes is kept for chosen
// services: outside the ladder, reached through the VPN, and what names it
// follows it through every change of its use, down to its removal.
func TestBoughtProxyIsKeptForChosenServices(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	ctx := context.Background()

	report, err := r.svc.AddRoutesReport(ctx, "gate.example.net:7000:user:secret\n"+userTrojan)
	if err != nil || report.Added != 2 || report.Services != 1 {
		t.Fatalf("a proxy and a VPN link: %+v %v", report, err)
	}
	st := r.svc.Status()
	if len(st.Routes) != 5 || len(st.ServiceRoutes) != 1 {
		t.Fatalf("the proxy is outside the ladder: %d routes, %+v", len(st.Routes), st.ServiceRoutes)
	}
	proxy := st.ServiceRoutes[0]
	if proxy.Protocol != "http" || !proxy.Services || !proxy.ThroughVPN || proxy.Local {
		t.Fatalf("an HTTP proxy, reached through the VPN: %+v", proxy)
	}
	if err := r.svc.Pin(ctx, proxy.ID); err == nil {
		t.Fatal("a route kept for services cannot be pinned")
	}
	if _, err := r.svc.RouteExit(ctx, proxy.ID); !errors.Is(err, ErrVPNOff) {
		t.Fatalf("the exit is asked through the running VPN: %v", err)
	}

	set, err := r.svc.CreateRuleSet(ctx, contract.OwnRuleSet{Name: "Services", Action: contract.ActionProxy,
		Domains: []string{"example.com"}})
	if err != nil {
		t.Fatal(err)
	}
	next := r.svc.Settings()
	next.RuleSetRoutes = map[string]string{set.ID: proxy.ID}
	next.Rules = append(next.Rules,
		contract.LocalRule{Kind: contract.KindDomain, Value: "ai.example.com", Action: contract.ActionProxy, Route: proxy.ID})
	if err := r.svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	own := func() RuleSetInfo {
		for _, s := range r.svc.Status().RuleSets {
			if s.ID == set.ID {
				return s
			}
		}
		t.Fatal("the own set is part of every status")
		return RuleSetInfo{}
	}
	if s := own(); !s.Enabled || s.Route != proxy.ID || s.Source != RuleSetOwn {
		t.Fatalf("the own set, through the proxy: %+v", s)
	}

	if err := r.svc.SetRouteUse(ctx, proxy.ID, true, true); err != nil {
		t.Fatal(err)
	}
	if got := r.svc.Status().ServiceRoutes[0]; got.ThroughVPN {
		t.Fatalf("reached directly now: %+v", got)
	}
	if err := r.svc.SetRouteUse(ctx, proxy.ID, false, true); err != nil {
		t.Fatal(err)
	}
	st = r.svc.Status()
	if len(st.Routes) != 6 || len(st.ServiceRoutes) != 0 || r.svc.Settings().ExtraRoutes[0].Direct {
		t.Fatalf("an ordinary route again, with nothing left of its service settings: %d, %+v", len(st.Routes), st.ServiceRoutes)
	}
	if s := own(); s.Route != proxy.ID {
		t.Fatalf("what names the route still does: %+v", s)
	}
	if err := r.svc.SetRouteUse(ctx, "u-0000000000", true, false); err == nil {
		t.Fatal("an unknown route is an error")
	}

	if err := r.svc.RemoveRoute(ctx, proxy.ID); err != nil {
		t.Fatal(err)
	}
	if s := own(); s.Route != "" || !s.Enabled {
		t.Fatalf("a removed route is forgotten by the set: %+v", s)
	}
	for _, rule := range r.svc.Settings().Rules {
		if rule.Route != "" {
			t.Fatalf("and by the rules: %+v", rule)
		}
	}
}

// With nothing else to connect through, a proxy is an ordinary route, and
// stays one: the only route cannot be kept for chosen services.
func TestTheOnlyRouteIsNotKeptForServices(t *testing.T) {
	t.Parallel()
	svc, err := New(Options{
		StateDir: t.TempDir(), Platform: configgen.Windows, Policy: fastPolicy(),
		Build: liveBuild(map[string]*switchableProxy{}, nil), BuildMesh: stubMeshBuild,
		ProbeTargets: []string{"https://probe.invalid/"}, RetryBackoff: []time.Duration{100 * time.Millisecond},
	})
	if err != nil {
		t.Fatal(err)
	}
	t.Cleanup(func() { _ = svc.Shutdown() })
	ctx := context.Background()
	report, err := svc.AddRoutesReport(ctx, "socks5://127.0.0.1:1080#Local")
	if err != nil || report.Added != 1 || report.Services != 0 {
		t.Fatalf("the first route is an ordinary one: %+v %v", report, err)
	}
	st := svc.Status()
	if len(st.Routes) != 1 || len(st.ServiceRoutes) != 0 || !st.CanConnect {
		t.Fatalf("status: %+v", st)
	}
	if err := svc.SetRouteUse(ctx, st.Routes[0].ID, true, false); !errors.Is(err, ErrLastRoute) {
		t.Fatalf("the only route stays in the ladder: %v", err)
	}
	// A second proxy, added with a route already there, is kept for services.
	report, err = svc.AddRoutesReport(ctx, "http://user:pass@gate.example.net:7000")
	if err != nil || report.Services != 1 {
		t.Fatalf("the second proxy: %+v %v", report, err)
	}
	if got := svc.Status().ServiceRoutes; len(got) != 1 || !got[0].ThroughVPN {
		t.Fatalf("service routes: %+v", got)
	}
}
