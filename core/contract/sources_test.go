package contract

import (
	"reflect"
	"strings"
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
		{DeviceGroups: []string{"Office", "Office"}},
		{DeviceGroups: []string{" "}},
		{DeviceMarks: map[string]DeviceMark{"pc": {Groups: []string{"Office"}}}},
		{DeviceMarks: map[string]DeviceMark{"": {Favorite: true}}},
		{DeviceMarks: map[string]DeviceMark{"pc": {Note: strings.Repeat("n", MaxDeviceNote+1)}}},
		{DeviceMarks: map[string]DeviceMark{"pc": {Label: strings.Repeat("l", MaxDeviceLabel+1)}}},
	}
	for i, l := range bad {
		if err := l.Validate(eff); err == nil {
			t.Errorf("case %d must be rejected: %+v", i, l)
		}
	}
}

// The app's field takes 64 characters of any alphabet: 64 Cyrillic or
// Chinese ones are more than 64 bytes.
func TestFolderNamesInAnyAlphabet(t *testing.T) {
	eff := Effective(nil, DefaultLocalSettings(), "x")
	for _, name := range []string{strings.Repeat("Б", 64), strings.Repeat("网", 64), strings.Repeat("😀", 64), strings.Repeat("स्था", 64)} {
		l := DefaultLocalSettings()
		l.Folders = []Folder{{Name: name}}
		l.DeviceGroups = []string{string([]rune(name)[:len([]rune(name))/2])}
		l.DeviceMarks = map[string]DeviceMark{"pc": {Label: name}}
		if err := l.Validate(eff); err != nil {
			t.Errorf("64 characters refused: %v", err)
		}
	}
	l := DefaultLocalSettings()
	l.Folders = []Folder{{Name: strings.Repeat("n", MaxFolderName+1)}}
	if err := l.Validate(eff); err == nil {
		t.Error("a name without an end was taken")
	}
}

func TestDeviceMarksAreKeptAndCloned(t *testing.T) {
	eff := Effective(nil, DefaultLocalSettings(), "x")
	l := DefaultLocalSettings()
	l.DeviceGroups = []string{"Office", "Servers"}
	l.DeviceMarks = map[string]DeviceMark{
		"office-pc": {Label: "Accounting", Note: "Anna's desk", Favorite: true, Groups: []string{"Office"}},
		"nas":       {Groups: []string{"Office", "Servers"}},
	}
	if err := l.Validate(eff); err != nil {
		t.Fatalf("valid marks rejected: %v", err)
	}
	c := l.Clone()
	c.DeviceMarks["nas"].Groups[0] = "changed"
	c.DeviceMarks["new"] = DeviceMark{Favorite: true}
	c.DeviceGroups[0] = "changed"
	if l.DeviceMarks["nas"].Groups[0] != "Office" || len(l.DeviceMarks) != 2 || l.DeviceGroups[0] != "Office" {
		t.Fatalf("the clone shares the marks: %+v %v", l.DeviceMarks, l.DeviceGroups)
	}
}
