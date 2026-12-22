package joinkey

import (
	"strings"
	"testing"
)

const (
	secret = "7KQ4-PX2M"
	relay  = "https://relay.example.com"
)

func TestParse(t *testing.T) {
	good := map[string]Key{
		secret:                             {Code: secret},
		" 7kq4-px2m \n":                    {Code: secret},
		secret + "@relay.example.com:8443": {Code: secret, Server: "https://relay.example.com:8443"},
		"nearspan://enroll?server=relay.example.com&code=" + secret: {Code: secret, Server: relay},
		"nearspan://enroll/?server=relay.example.com&code=" + secret + "&via=203.0.113.7:443&via=ingress.example.com:8443": {
			Code: secret, Server: relay, Via: []string{"203.0.113.7:443", "ingress.example.com:8443"}},
		"https://relay.example.com/?code=" + secret: {Code: secret, Server: relay},
		"https://relay.example.com/#code=" + secret: {Code: secret, Server: relay},
	}
	for text, want := range good {
		got, err := Parse(text)
		if err != nil || got.Code != want.Code || got.Server != want.Server || strings.Join(got.Via, " ") != strings.Join(want.Via, " ") {
			t.Errorf("%q: %+v %v, want %+v", text, got, err, want)
		}
	}
	for _, text := range []string{
		"", " ", "two words", secret + "\n" + secret, strings.Repeat("A", 65), secret + "@not a host",
		"nearspan://other?server=relay.example.com&code=" + secret,
		"nearspan://enroll?code=" + secret,
		"nearspan://enroll?server=relay.example.com",
		"nearspan://enroll?server=relay.example.com&server=evil.example&code=" + secret,
		"nearspan://enroll?server=relay.example.com&code=" + secret + "&code=OTHER",
		"nearspan://enroll?server=relay.example.com&code=" + secret + "&via=nonsense",
		"nearspan://user@enroll?server=relay.example.com&code=" + secret,
		"http://relay.example.com/?code=" + secret,
		"https://relay.example.com/path?code=" + secret,
		"https://relay.example.com/?code=" + secret + "%zz",
		"nearspan://enroll?server=relay.example.com&code=" + strings.Repeat("A", MaxText),
		// The key in the wrong place.
		secret + "@relay.example.com via=" + secret, "relay.example.com@" + secret + " x",
		"nearspan://enroll?server=" + secret + "&code=" + secret, "nearspan://enroll?server=relay.example.com&code=" + secret + "&via=" + secret,
	} {
		_, err := Parse(text)
		if err == nil {
			t.Errorf("%.60q passed", text)
		} else if strings.Contains(err.Error(), secret) {
			t.Errorf("the error quotes the key: %v", err)
		}
	}
}

// A key for servers works as it is written, a device's key in any case.
func TestServerKeysKeepTheirCase(t *testing.T) {
	const key = "nss_aB3-dE6_gH9jK2mN5pQ8sT1vW4xY7zA0"
	for text, want := range map[string]string{
		key: key, key + "@relay.example.com": key,
		"nearspan://enroll?server=relay.example.com&code=" + key: key,
		strings.ToLower(secret):                                  secret,
	} {
		if got, err := Parse(text); err != nil || got.Code != want {
			t.Errorf("%s: %q %v, want %q", text, got.Code, err, want)
		}
	}
	for _, text := range []string{"nss_", "nss_short", key + "!", "NSS_" + key[4:]} {
		if _, err := Parse(text); err == nil {
			t.Errorf("%q passed", text)
		}
	}
}
