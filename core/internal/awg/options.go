// Package awg is an AmneziaWG outbound for sing-box, built on amneziawg-go
// with its userspace network stack. AmneziaWG is WireGuard with obfuscation that DPI cannot
// fingerprint: junk packets before the handshake (Jc, Jmin, Jmax), padded
// handshake messages (S1-S4), changed message headers (H1-H4) and custom
// signature packets (I1-I5). With all of them zero it is plain WireGuard.
//
// Register it with Register; the config uses an outbound
// {"type": "amneziawg", "server": ..., "amnezia": {...}} (see Options).
package awg

import (
	"errors"
	"fmt"
	"net/netip"
	"regexp"
	"strconv"
	"strings"

	"github.com/sagernet/sing-box/option"
)

// Options configure one AmneziaWG (or WireGuard) peer as an outbound.
type Options struct {
	option.DialerOptions
	// Server and ServerPort are the peer's endpoint.
	Server     string `json:"server"`
	ServerPort uint16 `json:"server_port"`
	// Address is this side's tunnel address(es), from [Interface] Address.
	Address       []netip.Prefix `json:"address"`
	PrivateKey    string         `json:"private_key"`
	PeerPublicKey string         `json:"peer_public_key"`
	PreSharedKey  string         `json:"pre_shared_key,omitempty"`
	// AllowedIPs default to everything.
	AllowedIPs          []netip.Prefix `json:"allowed_ips,omitempty"`
	PersistentKeepalive uint16         `json:"persistent_keepalive_interval,omitempty"`
	MTU                 uint32         `json:"mtu,omitempty"`
	// Amnezia is the obfuscation; all zero is plain WireGuard.
	Amnezia Params `json:"amnezia,omitempty"`
}

// Params are AmneziaWG's obfuscation settings, as in its .conf files.
// H1-H4 may be ranges ("100-200") since AmneziaWG 2.0; I1-I5 are packet
// templates ("<b 0x...><r 16>...").
type Params struct {
	Jc   int    `json:"jc,omitempty"`
	Jmin int    `json:"jmin,omitempty"`
	Jmax int    `json:"jmax,omitempty"`
	S1   int    `json:"s1,omitempty"`
	S2   int    `json:"s2,omitempty"`
	S3   int    `json:"s3,omitempty"`
	S4   int    `json:"s4,omitempty"`
	H1   string `json:"h1,omitempty"`
	H2   string `json:"h2,omitempty"`
	H3   string `json:"h3,omitempty"`
	H4   string `json:"h4,omitempty"`
	I1   string `json:"i1,omitempty"`
	I2   string `json:"i2,omitempty"`
	I3   string `json:"i3,omitempty"`
	I4   string `json:"i4,omitempty"`
	I5   string `json:"i5,omitempty"`
}

// Limits of the settings. amneziawg-go takes whatever it is given: it sends
// Jc junk packets of up to Jmax bytes on every handshake, its configuration
// is lines of text (a value with a line break in it would be more settings),
// and its parser of the I1-I5 templates panics on a tag it does not expect.
// These are the limits of harm, for every route whatever it came from; a
// route that is being added has narrower ones (links.Sanitize).
const (
	maxJunkPackets = 1024
	maxJunkSize    = 65535
	maxTemplateLen = 16 << 10
)

func (p Params) check() error {
	if p.Jc < 0 || p.Jc > maxJunkPackets {
		return fmt.Errorf("amneziawg: jc must be between 0 and %d", maxJunkPackets)
	}
	for name, v := range map[string]int{"jmin": p.Jmin, "jmax": p.Jmax, "s1": p.S1, "s2": p.S2, "s3": p.S3, "s4": p.S4} {
		if v < 0 || v > maxJunkSize {
			return fmt.Errorf("amneziawg: %s must be between 0 and %d", name, maxJunkSize)
		}
	}
	if p.Jmin > p.Jmax {
		return errors.New("amneziawg: jmin is above jmax")
	}
	for name, v := range map[string]string{"h1": p.H1, "h2": p.H2, "h3": p.H3, "h4": p.H4} {
		if len(v) > 64 || strings.ContainsFunc(v, func(r rune) bool { return r < 0x20 || r == 0x7f }) {
			return fmt.Errorf("amneziawg: %s is malformed", name)
		}
	}
	for name, v := range map[string]string{"i1": p.I1, "i2": p.I2, "i3": p.I3, "i4": p.I4, "i5": p.I5} {
		if v != "" && !validTemplate(v) {
			return fmt.Errorf("amneziawg: %s is not a packet template", name)
		}
	}
	return nil
}

// A packet template is tags one after another: <b 0x...> (bytes), <c> (a
// counter), <t> (a timestamp), <r N> (N random bytes, up to 1000) and
// <wt N> (wait N ms, up to 5000); <c> and <t> once each.
var templateTag = regexp.MustCompile(`^<(?:b 0[xX][0-9a-fA-F]+|c|t|r [0-9]{1,4}|wt [0-9]{1,4})>`)

func validTemplate(s string) bool {
	if len(s) > maxTemplateLen {
		return false
	}
	seen := map[string]bool{}
	for s != "" {
		tag := templateTag.FindString(s)
		if tag == "" {
			return false
		}
		name, param, _ := strings.Cut(strings.Trim(tag, "<>"), " ")
		switch name {
		case "c", "t":
			if seen[name] {
				return false
			}
			seen[name] = true
		case "r":
			if n, _ := strconv.Atoi(param); n > 1000 {
				return false
			}
		case "wt":
			if n, _ := strconv.Atoi(param); n > 5000 {
				return false
			}
		}
		s = s[len(tag):]
	}
	return true
}

// uapi renders the settings as amneziawg-go's UAPI lines (device level).
func (p Params) uapi() string {
	var b strings.Builder
	num := func(k string, v int) {
		if v != 0 {
			fmt.Fprintf(&b, "\n%s=%d", k, v)
		}
	}
	str := func(k, v string) {
		if v = strings.TrimSpace(v); v != "" {
			fmt.Fprintf(&b, "\n%s=%s", k, v)
		}
	}
	num("jc", p.Jc)
	num("jmin", p.Jmin)
	num("jmax", p.Jmax)
	num("s1", p.S1)
	num("s2", p.S2)
	num("s3", p.S3)
	num("s4", p.S4)
	str("h1", p.H1)
	str("h2", p.H2)
	str("h3", p.H3)
	str("h4", p.H4)
	str("i1", p.I1)
	str("i2", p.I2)
	str("i3", p.I3)
	str("i4", p.I4)
	str("i5", p.I5)
	return b.String()
}
