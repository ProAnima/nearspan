// Package joinkey reads a connection key as the relay's panel gives it to a
// person: for the join command (core/servercli) and for the file a server
// joins with at its first start (core/service).
package joinkey

import (
	"errors"
	"fmt"
	"net/url"
	"regexp"
	"strings"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/panel"
)

// Key is a connection key, alone or with its relay.
type Key struct {
	Code   string
	Server string // "" when the text names none
	Via    []string
}

// MaxText is the longest text read as a key: the app's limit for a link.
const MaxText = 8192

// codeShape is a connection key as the relay writes it, in capitals.
// serverKeyShape is a key for servers, which works for several machines: its
// letters count as they are.
var (
	codeShape      = regexp.MustCompile(`^[A-Z0-9-]{1,64}$`)
	serverKeyShape = regexp.MustCompile(`^nss_[A-Za-z0-9_-]{16,128}$`)
)

// The errors never quote what was given: any part of it may be a key put in
// the wrong place, and they go to the log and the status.
var (
	ErrShape  = errors.New("this is not a connection key: give the key from the relay's panel (ABCD-EFGH or nss_...), or its whole link")
	ErrServer = fmt.Errorf("%w: a host name or an IP address is expected after the @ or in server=, reached over https", panel.ErrInvalidBase)
	ErrVia    = errors.New("an ingress address (via) is not host:port")
)

// Parse reads a connection key as the relay's panel gives it: the key,
// "KEY@relay.example.com", nearspan://enroll?server=...&code=...&via=..., or
// https://relay.example.com/?code=... (also after #). It is text from
// outside, so a link is read strictly (sec-inj-url): one server, one key,
// no login, no path.
func Parse(text string) (Key, error) {
	text = strings.TrimSpace(text)
	switch {
	case text == "":
		return Key{}, errors.New("the connection key is empty")
	case len(text) > MaxText || strings.ContainsAny(text, "\r\n"):
		return Key{}, ErrShape
	case strings.Contains(text, "://"):
		return parseLink(text)
	}
	key := Key{Code: text}
	if at := strings.LastIndex(text, "@"); at > 0 {
		key.Code, key.Server = text[:at], text[at+1:]
	}
	return key.checked()
}

func parseLink(text string) (Key, error) {
	u, err := url.Parse(text)
	if err != nil || u.User != nil || (u.Path != "" && u.Path != "/") {
		return Key{}, ErrShape
	}
	query, server := u.RawQuery, ""
	switch strings.ToLower(u.Scheme) {
	case "nearspan":
		if strings.ToLower(u.Host) != "enroll" || u.Fragment != "" {
			return Key{}, ErrShape
		}
	case "https":
		if query == "" {
			query = u.EscapedFragment()
		}
		server = "https://" + u.Host
	default:
		return Key{}, ErrShape
	}
	q, err := url.ParseQuery(query)
	if err != nil || len(q["code"]) != 1 {
		return Key{}, ErrShape
	}
	if server == "" {
		if len(q["server"]) != 1 {
			return Key{}, ErrShape
		}
		server = q["server"][0]
	}
	return Key{Code: q["code"][0], Server: server, Via: q["via"]}.checked()
}

// checked normalises the parts and refuses what the service would.
func (k Key) checked() (Key, error) {
	k.Code = strings.TrimSpace(k.Code)
	if !serverKeyShape.MatchString(k.Code) {
		if k.Code = strings.ToUpper(k.Code); !codeShape.MatchString(k.Code) {
			return Key{}, ErrShape
		}
	}
	if k.Server != "" {
		base, err := panel.NormalizeBase(k.Server)
		if err != nil {
			return Key{}, ErrServer
		}
		k.Server = base
	}
	via, err := CheckVia(k.Via)
	if err != nil {
		return Key{}, err
	}
	k.Via = via
	return k, nil
}

// CheckVia normalises ingress addresses (host:port).
func CheckVia(list []string) ([]string, error) {
	var out []string
	for _, v := range list {
		a, ok := contract.NormalizeIngress(v)
		if !ok {
			return nil, ErrVia
		}
		out = append(out, a)
	}
	if len(out) > contract.MaxPanelEndpoints {
		return nil, fmt.Errorf("at most %d ingress addresses", contract.MaxPanelEndpoints)
	}
	return out, nil
}
