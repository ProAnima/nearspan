package configgen

import (
	"os"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
)

// TestPanelIssuedConfig guards the cross-repository contract: the fixture is
// produced by nearspan-relay's real client_api.build_client_config (see the
// relay docs), and the client must parse it and turn it into a sing-box
// config that sing-box itself accepts, on both platforms.
func TestPanelIssuedConfig(t *testing.T) {
	data, err := os.ReadFile("../contract/testdata/panel-config.json")
	if err != nil {
		t.Fatal(err)
	}
	server, err := contract.Parse(data)
	if err != nil {
		t.Fatalf("client rejects the panel's config: %v", err)
	}
	want := []string{"vless-main", "vless-ingress", "hy2-main", "trojan-main"}
	got := server.RouteIDs()
	if len(got) != len(want) {
		t.Fatalf("ladder = %v, want %v", got, want)
	}
	for i := range want {
		if got[i] != want[i] {
			t.Fatalf("ladder = %v, want %v", got, want)
		}
	}
	for _, p := range []Platform{Windows, Android} {
		local := contract.DefaultLocalSettings()
		out, err := Build(Input{Server: server, Local: local, Platform: p, StateDir: t.TempDir(), MeshAuthKey: "hskey-auth-fixture"})
		if err != nil {
			t.Fatalf("%s: %v", p, err)
		}
		singBoxAccepts(t, out)
	}
}
