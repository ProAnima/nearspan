package configgen

import (
	"slices"
	"testing"

	"github.com/ProAnima/nearspan/core/contract"
)

func stringsOf(v any) []string {
	var out []string
	for _, s := range v.([]any) {
		out = append(out, s.(string))
	}
	return out
}

// Android: apps that must not see a VPN are left out of the VPN interface
// itself, not merely routed directly inside it (Android reports "VPN" to
// every app in the interface, and some apps refuse to work). Nothing is left
// out by default: only the user's direct app rules and sets.
func TestAndroidLeavesAppsOutOfTheVPN(t *testing.T) {
	in := input(t, Android)
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := tunOf(t, data)["exclude_package"]; ok {
		t.Fatal("no app is left out of the VPN by default")
	}

	in.Local.Rules = []contract.LocalRule{
		{Kind: contract.KindApp, Value: "com.example.bank", Action: contract.ActionDirect},
		{Kind: contract.KindApp, Value: "com.example.browser", Action: contract.ActionProxy},
	}
	data, err = Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	ex := stringsOf(tunOf(t, data)["exclude_package"])
	// The trailing "keep" entry keeps nothing in that would be left out.
	if !slices.Equal(ex, []string{"com.example.bank"}) {
		t.Fatalf("exclude_package: %v", ex)
	}

	// The private network alone is a VPN interface on Android too.
	mesh, err := BuildMesh(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, mesh)
	if got := stringsOf(tunOf(t, mesh)["exclude_package"]); !slices.Equal(got, ex) {
		t.Fatalf("the mesh-only tunnel leaves the same apps out: %v", got)
	}

	// Windows has no such thing: an app there is matched by its process.
	win, err := Build(input(t, Windows))
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := tunOf(t, win)["exclude_package"]; ok {
		t.Fatal("exclude_package is Android only")
	}
}

// A set's apps follow the set's action, in the order rules apply: single
// rules first, then sets in their order. The list goes to the app in that
// order, and the first entry naming a package decides there.
func TestSetAppsAreLeftOutInOrder(t *testing.T) {
	in := input(t, Android)
	in.Local.Rules = []contract.LocalRule{
		{Kind: contract.KindApp, Value: "com.example.mail", Action: contract.ActionProxy},
	}
	in.Local.OwnRuleSets = []contract.OwnRuleSet{
		{ID: "own.keep-0a0a0a", Name: "Keep", Action: contract.ActionProxy, Apps: []string{"com.example.shop"}},
		{ID: "own.direct-0b0b0b", Name: "Direct", Action: contract.ActionDirect,
			Apps: []string{"com.example.*", "com.example.mail", "org.example.bank", "Steam.exe"}},
		{ID: "own.off-0c0c0c", Name: "Off", Action: contract.ActionDirect, Apps: []string{"net.example.off"}},
		{ID: "own.block-0d0d0d", Name: "Block", Action: contract.ActionBlock, Apps: []string{"net.example.ads"}},
	}
	in.Local.RuleSets["own.off-0c0c0c"] = false
	in.Server = contract.Effective(in.Server, in.Local, "phone")
	if err := in.Local.Validate(in.Server); err != nil {
		t.Fatal(err)
	}
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	want := []string{"!com.example.mail", "!com.example.shop", "com.example.*", "org.example.bank"}
	if got := stringsOf(tunOf(t, data)["exclude_package"]); !slices.Equal(got, want) {
		t.Fatalf("exclude_package: %v, want %v", got, want)
	}

	// Route rules: the same apps, a rule for the names and one for the
	// prefixes; the Windows program is not an Android app.
	rules := routeRules(t, decode(t, data))
	find := func(key, value string) map[string]any {
		for _, r := range rules {
			if slices.Contains(listOf(r[key]), value) {
				return r
			}
		}
		return nil
	}
	if r := find("package_name", "com.example.shop"); r == nil || r["outbound"] != TagProxy {
		t.Fatalf("a proxy set's app: %v", r)
	}
	if r := find("package_name", "org.example.bank"); r == nil || r["outbound"] != TagDirect {
		t.Fatalf("a direct set's app: %v", r)
	}
	if r := find("package_name_regex", `^com\.example\.`); r == nil || r["outbound"] != TagDirect {
		t.Fatalf("a direct set's prefix: %v", r)
	}
	if r := find("package_name", "net.example.ads"); r == nil || r["action"] != "reject" {
		t.Fatalf("a block set's app: %v", r)
	}
	if find("package_name", "net.example.off") != nil || find("package_name", "Steam.exe") != nil {
		t.Fatal("a set switched off, and a Windows program, have no rule on Android")
	}

	// Windows: the programs only, matched by process name.
	in.Platform = Windows
	data, err = Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	rules = routeRules(t, decode(t, data))
	if r := find("process_name", "Steam.exe"); r == nil || r["outbound"] != TagDirect {
		t.Fatalf("a direct set's program on Windows: %v", r)
	}
	if find("package_name", "org.example.bank") != nil || find("package_name_regex", `^com\.example\.`) != nil {
		t.Fatal("Android packages have no rule on Windows")
	}
}

// A rule saved by an older version may hold a Windows-style name the
// Android list format would misread: the settings stay valid (an upgrade
// must never refuse stored settings), and the name is simply not listed.
func TestOddAppNamesAreSkippedNotRefused(t *testing.T) {
	in := input(t, Android)
	in.Local.Rules = []contract.LocalRule{
		{Kind: contract.KindApp, Value: "My App, Inc!.exe", Action: contract.ActionDirect},
		{Kind: contract.KindApp, Value: "com.example.bank", Action: contract.ActionDirect},
	}
	if err := in.Local.Validate(in.Server); err != nil {
		t.Fatalf("stored settings must stay valid: %v", err)
	}
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	if got := stringsOf(tunOf(t, data)["exclude_package"]); !slices.Equal(got, []string{"com.example.bank"}) {
		t.Fatalf("only real package names are listed: %v", got)
	}
}

// A relay's sets leave apps out of the VPN the same way, in the relay's
// order: a "through the VPN" set of browsers ahead of a direct "com.example.*"
// keeps those browsers in.
func TestAndroidRelaySetApps(t *testing.T) {
	in := input(t, Android)
	in.Server.RuleSets = []contract.RuleSet{
		{ID: "browsers", Label: "Browsers", Action: contract.ActionProxy, DefaultEnabled: true,
			Apps: []string{"com.example.browser"}},
		{ID: "local-apps", Label: "Local apps", Action: contract.ActionDirect, DefaultEnabled: true,
			Apps: []string{"com.example.*", "Example.exe"}},
		{ID: "off", Label: "Off", Action: contract.ActionDirect, Apps: []string{"com.example.off"}},
	}
	data, err := Build(in)
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	ex := stringsOf(tunOf(t, data)["exclude_package"])
	if !slices.Equal(ex, []string{"!com.example.browser", "com.example.*"}) {
		t.Fatalf("exclude_package: %v", ex)
	}
	// The user switches the relay's direct set off: nothing is left out.
	in.Local.RuleSets["local-apps"] = false
	data, err = Build(in)
	if err != nil {
		t.Fatal(err)
	}
	if _, ok := tunOf(t, data)["exclude_package"]; ok {
		t.Fatal("a switched-off set leaves nothing out")
	}
}
