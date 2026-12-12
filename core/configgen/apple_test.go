package configgen

import "testing"

// iOS and macOS get one packet tunnel, like Android: the mesh rides in it
// and the stack is gvisor; the memory guard is on for iOS only.
func TestAppleConfigIsAcceptedBySingBox(t *testing.T) {
	for _, p := range []Platform{IOS, MacOS} {
		t.Run(string(p), func(t *testing.T) { appleConfig(t, p) })
	}
}

func appleConfig(t *testing.T, p Platform) {
	data, err := Build(input(t, p))
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	cfg := decode(t, data)
	endpoints, ok := cfg["endpoints"].([]any)
	if !ok || len(endpoints) != 1 {
		t.Fatal("on Apple the mesh rides inside the one packet tunnel")
	}
	if _, ok := endpoints[0].(map[string]any)["system_interface"]; ok {
		t.Fatal("Apple has no separate mesh interface")
	}
	tun := cfg["inbounds"].([]any)[0].(map[string]any)
	if tun["stack"] != "gvisor" {
		t.Fatalf("stack = %v, want gvisor", tun["stack"])
	}
	if tun["exclude_package"] != nil || tun["interface_name"] != nil {
		t.Fatal("Android packages and Windows adapter names have no meaning on Apple")
	}
	for _, r := range routeRules(t, cfg) {
		if r["package_name"] != nil || r["package_name_regex"] != nil || r["process_name"] != nil {
			t.Fatalf("an app rule on Apple matches nothing and must not be there: %v", r)
		}
	}
	if hasOOMKiller(cfg) != (p == IOS) {
		t.Fatal("the oom-killer belongs to the iOS packet tunnel only")
	}
}

func TestAppleMeshOnlyIsOneTunnel(t *testing.T) {
	data, err := BuildMesh(input(t, IOS))
	if err != nil {
		t.Fatal(err)
	}
	singBoxAccepts(t, data)
	cfg := decode(t, data)
	inbounds, _ := cfg["inbounds"].([]any)
	if len(inbounds) != 1 {
		t.Fatal("the private network alone needs the packet tunnel for the mesh ranges")
	}
	if !hasOOMKiller(cfg) {
		t.Fatal("the packet tunnel must carry the oom-killer")
	}
}

func TestOOMKillerOnlyOnIOS(t *testing.T) {
	for _, p := range []Platform{Windows, Android, MacOS} {
		data, err := Build(input(t, p))
		if err != nil {
			t.Fatal(err)
		}
		if hasOOMKiller(decode(t, data)) {
			t.Fatalf("%s: no oom-killer outside the iOS packet tunnel", p)
		}
	}
}

func hasOOMKiller(cfg map[string]any) bool {
	services, _ := cfg["services"].([]any)
	for _, s := range services {
		if s.(map[string]any)["type"] == "oom-killer" {
			return true
		}
	}
	return false
}
