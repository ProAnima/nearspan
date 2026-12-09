package contract

import (
	"reflect"
	"testing"
)

func TestApplyOrder(t *testing.T) {
	ids := []string{"a", "b", "c", "d"}
	cases := []struct {
		order, want []string
	}{
		{nil, []string{"a", "b", "c", "d"}},
		{[]string{"c", "a"}, []string{"c", "a", "b", "d"}},
		{[]string{"gone", "d", "d", "b"}, []string{"d", "b", "a", "c"}},
	}
	for _, c := range cases {
		if got := ApplyOrder(ids, c.order); !reflect.DeepEqual(got, c.want) {
			t.Errorf("ApplyOrder(%v) = %v, want %v", c.order, got, c.want)
		}
	}
}

func TestEffectiveWithoutRelay(t *testing.T) {
	local := DefaultLocalSettings()
	eff := Effective(nil, local, "laptop")
	if !eff.Local || eff.Device.Name != "laptop" || eff.Mesh.ControlURL != "" || len(eff.Routes) != 0 {
		t.Fatalf("a device without a relay runs its own config: %+v", eff)
	}
	if err := eff.Validate(); err != nil {
		t.Fatalf("the local config is valid without routes or a network: %v", err)
	}
	if local.NetworkKind(false) != NetworkNone {
		t.Fatal("no relay, no network chosen: none")
	}

	local.Network = &Network{Kind: NetworkTailscale}
	if eff := Effective(nil, local, "laptop"); eff.Mesh.ControlURL != TailscaleControlURL {
		t.Fatalf("Tailscale: its own control server: %+v", eff.Mesh)
	}
	local.Network = &Network{Kind: NetworkHeadscale, ControlURL: "https://hs.example.com", BaseDomain: "home.internal"}
	eff = Effective(nil, local, "laptop")
	if eff.Mesh.ControlURL != "https://hs.example.com" || eff.Mesh.BaseDomain != "home.internal" {
		t.Fatalf("own Headscale: %+v", eff.Mesh)
	}
	if err := local.Validate(eff); err != nil {
		t.Fatal(err)
	}
}

func TestEffectiveWithRelayKeepsItsNetworkByDefault(t *testing.T) {
	server := &ServerConfig{Schema: SchemaV1, Revision: "r", Mesh: Mesh{ControlURL: "https://hs.example.net"},
		Routes: []Route{{ID: "vless-main"}}}
	local := DefaultLocalSettings()
	if eff := Effective(server, local, "x"); eff.Mesh.ControlURL != "https://hs.example.net" || eff.Local {
		t.Fatalf("the relay's network: %+v", eff)
	}
	local.Network = &Network{Kind: NetworkNone}
	if eff := Effective(server, local, "x"); eff.Mesh.ControlURL != "" || len(eff.Routes) != 1 {
		t.Fatalf("no network, the relay's routes stay: %+v", eff)
	}
	local.Network = &Network{Kind: NetworkRelay}
	if local.NetworkKind(false) != NetworkNone {
		t.Fatal("the relay's network without a relay is none")
	}
}

func TestLocalSettingsRejectBadNetworkAndFolders(t *testing.T) {
	eff := Effective(nil, DefaultLocalSettings(), "x")
	bad := []LocalSettings{
		{Network: &Network{Kind: NetworkHeadscale, ControlURL: "http://plain.example.com"}},
		{Network: &Network{Kind: "zerotier"}},
		{FolderSource: "cloud"},
		{Folders: []Folder{{Name: " "}}},
	}
	for i, l := range bad {
		if err := l.Validate(eff); err == nil {
			t.Errorf("case %d must be rejected: %+v", i, l)
		}
	}
}
