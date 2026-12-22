package servercli

import (
	"errors"
	"fmt"
	"net/url"
	"regexp"
	"strings"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/panel"
)

// joinKey is what the administrator pasted: a connection key, alone or with
// its relay.
type joinKey struct {
	code   string
	server string // "" when the text names none
	via    []string
}

// maxKeyText is the longest text read as a key: the app's limit for a link.
const maxKeyText = 8192

// codeShape is a connection key as the relay writes it, in capitals.
// serverKeyShape is a key for servers, which works for several machines: its
// letters count as they are.
var (
	codeShape      = regexp.MustCompile(`^[A-Z0-9-]{1,64}$`)
	serverKeyShape = regexp.MustCompile(`^nss_[A-Za-z0-9_-]{16,128}$`)
)

// errKeyShape never quotes what was given: it may be a key.
var errKeyShape = errors.New("this is not a connection key: give the key from the relay's panel (ABCD-EFGH or nss_...), or its whole link")

// parseKey reads a connection key as the relay's panel gives it: the key,
// "KEY@relay.example.com", nearspan://enroll?server=...&code=...&via=..., or
// https://relay.example.com/?code=... (also after #). It is text from
// outside, so a link is read strictly (sec-inj-url): one server, one key,
// no login, no path.
func parseKey(text string) (joinKey, error) {
	text = strings.TrimSpace(text)
	switch {
	case text == "":
		return joinKey{}, errors.New("the connection key is empty")
	case len(text) > maxKeyText || strings.ContainsAny(text, "\r\n"):
		return joinKey{}, errKeyShape
	case strings.Contains(text, "://"):
		return parseLink(text)
	}
	key := joinKey{code: text}
	if at := strings.LastIndex(text, "@"); at > 0 {
		key.code, key.server = text[:at], text[at+1:]
	}
	return key.checked()
}

func parseLink(text string) (joinKey, error) {
	u, err := url.Parse(text)
	if err != nil || u.User != nil || (u.Path != "" && u.Path != "/") {
		return joinKey{}, errKeyShape
	}
	query, server := u.RawQuery, ""
	switch strings.ToLower(u.Scheme) {
	case "nearspan":
		if strings.ToLower(u.Host) != "enroll" || u.Fragment != "" {
			return joinKey{}, errKeyShape
		}
	case "https":
		if query == "" {
			query = u.EscapedFragment()
		}
		server = "https://" + u.Host
	default:
		return joinKey{}, errKeyShape
	}
	q, err := url.ParseQuery(query)
	if err != nil || len(q["code"]) != 1 {
		return joinKey{}, errKeyShape
	}
	if server == "" {
		if len(q["server"]) != 1 {
			return joinKey{}, errKeyShape
		}
		server = q["server"][0]
	}
	return joinKey{code: q["code"][0], server: server, via: q["via"]}.checked()
}

// checked normalises the parts and refuses what the service would.
func (k joinKey) checked() (joinKey, error) {
	k.code = strings.TrimSpace(k.code)
	if !serverKeyShape.MatchString(k.code) {
		if k.code = strings.ToUpper(k.code); !codeShape.MatchString(k.code) {
			return joinKey{}, errKeyShape
		}
	}
	if k.server != "" {
		base, err := panel.NormalizeBase(k.server)
		if err != nil {
			return joinKey{}, err
		}
		k.server = base
	}
	via, err := checkVia(k.via)
	if err != nil {
		return joinKey{}, err
	}
	k.via = via
	return k, nil
}

func checkVia(list []string) ([]string, error) {
	var out []string
	for _, v := range list {
		a, ok := contract.NormalizeIngress(v)
		if !ok {
			return nil, fmt.Errorf("%q is not an ingress address (host:port)", v)
		}
		out = append(out, a)
	}
	if len(out) > contract.MaxPanelEndpoints {
		return nil, fmt.Errorf("at most %d ingress addresses", contract.MaxPanelEndpoints)
	}
	return out, nil
}
