package wifi

import "testing"

func TestNmcliNamesTheNetworkInUse(t *testing.T) {
	out := "no:436166C3A9:WPA2\n" +
		"yes:486F6D65:WPA1 WPA2\n" +
		"no::\n"
	got := parseNmcli(out)
	if got.SSID != "Home" || got.Security != SecuritySecured {
		t.Fatalf("got %+v", got)
	}
}

func TestNmcliOpenAndOddNetworks(t *testing.T) {
	cases := []struct {
		out  string
		want Network
	}{
		{"yes:436166C3A9:\n", Network{SSID: "Café", Security: SecurityOpen}},
		{"yes:4F6C64:WEP\n", Network{SSID: "Old", Security: SecurityOpen}},
		{"yes:4F7765:OWE\n", Network{SSID: "Owe", Security: SecurityOpen}},
		{"yes:576F726B:802.1X\n", Network{SSID: "Work", Security: SecuritySecured}},
		{"yes:4E6577:WPA3\r\n", Network{SSID: "New", Security: SecuritySecured}},
		{"yes:4D79737465:SOMETHING\n", Network{SSID: "Myste", Security: SecurityUnknown}},
		// Not text: kept as its bytes.
		{"yes:FF00:WPA2\n", Network{SSID: "hex:ff00", Security: SecuritySecured}},
		// Nothing in use, or an answer that is not nmcli's.
		{"no:486F6D65:WPA2\n", Network{}},
		{"", Network{}},
		{"yes:zz:WPA2\n", Network{}},
		{"yes\n", Network{}},
	}
	for _, c := range cases {
		if got := parseNmcli(c.out); got != c.want {
			t.Errorf("parseNmcli(%q) = %+v, want %+v", c.out, got, c.want)
		}
	}
}
