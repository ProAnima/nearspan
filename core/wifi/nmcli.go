package wifi

import (
	"strings"
)

// nmcliArgs ask NetworkManager for the Wi-Fi networks it sees, from its
// cache (no new scan), in terse form: whether the device uses the network,
// the name as hex digits (any bytes, no escaping) and its security.
var nmcliArgs = []string{"-t", "-f", "ACTIVE,SSID-HEX,SECURITY", "device", "wifi", "list", "--rescan", "no"}

// parseNmcli reads nmcliArgs' answer: the network in use, or none.
// SECURITY lists what the network offers ("WPA2", "WPA1 WPA2", "WPA3",
// "802.1X", "OWE", "WEP", or nothing for an open one).
func parseNmcli(out string) Network {
	for _, line := range strings.Split(out, "\n") {
		fields := strings.SplitN(strings.TrimRight(line, "\r"), ":", 3)
		if len(fields) != 3 || fields[0] != "yes" {
			continue
		}
		ssid := SSIDFromHex(fields[1])
		if ssid == "" {
			continue
		}
		return Network{SSID: ssid, Security: nmcliSecurity(fields[2])}
	}
	return Network{}
}

func nmcliSecurity(s string) Security {
	s = strings.ToUpper(strings.TrimSpace(s))
	switch {
	case strings.Contains(s, "WPA"), strings.Contains(s, "802.1X"), strings.Contains(s, "SAE"):
		return SecuritySecured
	case s == "", s == "--", strings.Contains(s, "WEP"), strings.Contains(s, "OWE"):
		return SecurityOpen
	}
	return SecurityUnknown
}
