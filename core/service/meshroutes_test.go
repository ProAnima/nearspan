package service

import (
	"context"
	"encoding/json"
	"fmt"
	"sync/atomic"
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/engine"
)

const (
	awgKey  = "yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk="
	awgPeer = "xTIBA5rboUvnH4htodjb6e697QjLERt1NAB4mZqp8Dg="
)

func awgRoute(tag, key, server string, mtu int32) string {
	return fmt.Sprintf(`{"type":"amneziawg","tag":%q,"server":%q,"server_port":51820,"address":["10.66.0.7/32"],"private_key":%q,"peer_public_key":%q,"mtu":%d}`,
		tag, server, key, awgPeer, mtu)
}

func TestAWGRouteChangedOnlyForTheSameKeys(t *testing.T) {
	config := func(routes ...string) []byte {
		out := `{"outbounds":[{"type":"direct","tag":"direct"}`
		for _, r := range routes {
			out += "," + r
		}
		return []byte(out + "]}")
	}
	a := awgRoute("a", awgKey, "192.0.2.1", 1280)
	for name, c := range map[string]struct {
		next []byte
		want bool
	}{
		"the same":                       {config(a), false},
		"another name":                   {config(awgRoute("b", awgKey, "192.0.2.1", 1280)), false},
		"another server":                 {config(awgRoute("a", awgKey, "192.0.2.2", 1280)), true},
		"another setting":                {config(awgRoute("a", awgKey, "192.0.2.1", 1420)), true},
		"a second server with that key":  {config(a, awgRoute("b", awgKey, "192.0.2.2", 1280)), true},
		"another key":                    {config(awgRoute("a", awgPeer, "192.0.2.2", 1280)), false},
		"gone":                           {config(), false},
		"a config that cannot be parsed": {[]byte("{"), false},
	} {
		if got := awgRouteChanged(config(a), c.next); got != c.want {
			t.Errorf("%s: changed = %v", name, got)
		}
	}
	two := func(first, second string) []byte {
		return config(awgRoute("a", awgKey, first, 1280), awgRoute("b", awgKey, second, 1280))
	}
	if awgRouteChanged(two("192.0.2.1", "192.0.2.2"), two("192.0.2.2", "192.0.2.1")) {
		t.Error("two routes with one key in another order are the same routes")
	}
}

// Next to the VPN the private network goes on through new settings and new
// configs, with the connections to this computer in it. It restarts only for
// an AmneziaWG route that it would keep up as it was, with the VPN's keys.
func TestPrivateNetworkDoesNotKeepAnAmneziaWGRouteThatChanged(t *testing.T) {
	t.Parallel()
	r := newLiveRig(t, nil)
	var mtu atomic.Int32
	mtu.Store(1280)
	r.svc.opts.BuildMesh = func(configgen.Input) ([]byte, error) {
		return []byte(`{"log":{"level":"error"},"outbounds":[{"type":"direct","tag":"direct"},` +
			awgRoute("awg", awgKey, "127.0.0.1", mtu.Load()) + `],"route":{"final":"direct"}}`), nil
	}
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	go r.svc.RunSupervisor(ctx)
	waitStatus(t, r.svc, "VPN up", func(st Status) bool { return st.Connected && !st.MeshOnly })
	waitMeshEngine(t, r.svc)

	settings := func() error {
		next := r.svc.Settings()
		next.AutoConnect = !next.AutoConnect
		return r.svc.UpdateSettings(ctx, next)
	}
	relay := func() error {
		r.svc.mu.Lock()
		data, err := json.Marshal(r.svc.server)
		r.svc.mu.Unlock()
		if err != nil {
			return err
		}
		return r.svc.ImportServerConfig(data, "")
	}
	for name, apply := range map[string]func() error{"settings": settings, "the relay's config": relay} {
		before := r.svc.meshEngine()
		if err := apply(); err != nil {
			t.Fatal(name, err)
		}
		if r.svc.meshEngine() != before {
			t.Fatalf("%s: the private network was restarted for nothing", name)
		}
		mtu.Add(1)
		if err := apply(); err != nil {
			t.Fatal(name, err)
		}
		waitStatus(t, r.svc, "the private network with the new route", func(Status) bool {
			now := r.svc.meshEngine()
			return now != (*engine.Engine)(nil) && now != before
		})
		if st := r.svc.Status(); !st.Connected {
			t.Fatalf("%s: the VPN went down: %+v", name, st)
		}
	}
}
