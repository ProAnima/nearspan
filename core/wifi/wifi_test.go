package wifi

import (
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
)

// Windows reads the network itself; elsewhere the platform reports it.
func TestForPlatform(t *testing.T) {
	if ForPlatform(configgen.Windows) == nil {
		t.Fatal("Windows reads the network itself")
	}
	if ForPlatform(configgen.Android) != nil {
		t.Fatal("Android reports the network itself")
	}
}

// A name that is text stays text; one that is not (another encoding, a
// control character, a name that looks like our own marker) is kept as its
// bytes, and the core accepts both.
func TestSSIDFromBytes(t *testing.T) {
	for in, want := range map[string]string{
		"Home":                   "Home",
		"Дом":                    "Дом",
		"\xc4\xe8\xec":           "hex:c4e8ec", // "Дом" in Windows-1251
		"a\x00b":                 "hex:610062",
		"hex:41":                 "hex:6865783a3431",
		"":                       "",
		string(make([]byte, 33)): "",
	} {
		got := SSIDFromBytes([]byte(in))
		if got != want {
			t.Errorf("%q: %q, want %q", in, got, want)
		}
		if want != "" && !contract.ValidSSID(got) {
			t.Errorf("%q: the core refuses %q", in, got)
		}
	}
	if got := SSIDFromHex("C4E8EC"); got != "hex:c4e8ec" {
		t.Errorf("Android's hex digits: %q", got)
	}
	if got := SSIDFromHex("486f6d65"); got != "Home" {
		t.Errorf("hex digits of a text name: %q", got)
	}
	if got := SSIDFromHex("not hex"); got != "" {
		t.Errorf("garbage: %q", got)
	}
	for _, bad := range []string{"hex:", "hex:abc", "hex:ZZ", "hex:" + string(make([]byte, 66))} {
		if contract.ValidSSID(bad) {
			t.Errorf("the core takes %q", bad)
		}
	}
}

func TestParseSecurity(t *testing.T) {
	for in, want := range map[string]Security{"open": SecurityOpen, "secured": SecuritySecured, "": SecurityUnknown, "wpa9": SecurityUnknown} {
		if got := ParseSecurity(in); got != want {
			t.Errorf("%q: %q", in, got)
		}
	}
}
