// Package panel talks to the client API of Nearspan Relay (nearspan-relay,
// docs/client-api.md): enroll with a one-time code, fetch the current config
// with the device token, issue a code for another device, and send route
// reports (docs/route-reports.md there).
//
// The app has no built-in panel: the person always gives the relay's server
// address, and everything else about reaching the panel (its mirrors and
// ingress forwarders, docs/client-api.md "Panel endpoints" there) comes from
// the panel's own config after enrollment.
//
// Every call tries the panel and then its mirrors; only network failures and
// 5xx answers move on to the next mirror. A definite answer (bad code,
// revoked device, inactive user) is returned at once. A POST (enrolling,
// issuing a code) that reached a panel is never sent to a mirror: the
// mirrors are the same panel, and an enrollment that used up its code there
// would come back from the mirror as "code invalid or expired".
package panel

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"net"
	"net/http"
	"net/http/httptrace"
	"net/netip"
	"net/url"
	"slices"
	"strconv"
	"strings"
	"time"

	"github.com/ProAnima/nearspan/core/contract"
)

var (
	// ErrNoBase: no server address was given (there is no default panel).
	ErrNoBase = errors.New("the relay's server address is required")
	// ErrInvalidBase: the server address is not one the client can use.
	ErrInvalidBase = errors.New("the relay's server address is not valid")

	ErrInvalidCode  = errors.New("enrollment code is invalid or expired")
	ErrRevoked      = errors.New("this device was revoked")
	ErrInactive     = errors.New("the account is not active")
	ErrRateLimited  = errors.New("too many attempts, try again later")
	ErrDeviceLimit  = errors.New("device limit reached")
	ErrUnavailable  = errors.New("the panel is unavailable")
	ErrInvalidReply = errors.New("the panel returned an invalid answer")

	// The answers to a server key (nearspan-relay, docs/client-api.md,
	// Servers).
	ErrServerKeySpent     = errors.New("the server key has expired, was revoked or is used up")
	ErrServerModeRequired = errors.New("this key is for servers: join with Nearspan in server mode")
	ErrMeshRulesExternal  = errors.New("the relay does not manage the access rules of its private network, so servers cannot be added")
	// ErrServerNameShared: two accounts of the relay are one user of its
	// private network, and one of them has servers.
	ErrServerNameShared = errors.New("another account of the relay has the same name in its private network: its administrator has to rename one of them")
)

// Enrollment is the panel's answer to a successful enrollment.
type Enrollment struct {
	DeviceID    string
	DeviceName  string
	DeviceToken string
	MeshAuthKey string
	Config      json.RawMessage
}

// Code is a one-time connection key issued by an enrolled device. Server
// (host[:port]) and Link (nearspan://enroll?server=...&code=...) come from
// panels that know them; an older panel sends only Code and ExpiresAt.
type Code struct {
	Code      string `json:"code"`
	ExpiresAt int64  `json:"expires_at"`
	Display   string `json:"display,omitempty"`
	Server    string `json:"server,omitempty"`
	Link      string `json:"link,omitempty"`
}

// Endpoints are the panel's other addresses, from its config
// (contract.PanelEndpoints) or, before the first config, from the
// enrollment link's via addresses.
type Endpoints struct {
	// Mirrors are https base URLs that serve the same panel; they are tried
	// in order after the enrolled base.
	Mirrors []string
	// Ingress are host:port TCP forwarders to the panel, used when its
	// hosts cannot be reached directly.
	Ingress []string
}

// Client calls the panel at Bases in order.
type Client struct {
	Bases []string
	HTTP  *http.Client
	// Server: this device is a server install, the private network only. The
	// panel lets it in with a server key and says so in its config.
	Server bool
	// Request, when set, goes with an enrollment and stays the same while one
	// machine repeats it: a relay that knows it takes no second use of the key
	// when only its answer was lost. It never goes to disk: copies of the
	// machine would take the place of one another.
	Request string
	// dialer is the ingress-aware dialer behind HTTP (nil when the client
	// was put together by hand).
	dialer *ingressDialer
}

// New returns a client for base, the address the device enrolled with,
// followed by the mirrors in ep. Mirrors and ingress addresses that are not
// valid are left out; the base itself must be valid.
func New(base string, ep Endpoints) (*Client, error) {
	base = strings.TrimRight(strings.TrimSpace(base), "/")
	if base == "" {
		return nil, ErrNoBase
	}
	if err := ValidateBase(base); err != nil {
		return nil, err
	}
	bases := []string{base}
	for _, m := range ep.Mirrors {
		if m, ok := contract.NormalizePanelMirror(m); ok && !slices.Contains(bases, m) {
			bases = append(bases, m)
		}
	}
	var ingress []string
	for _, a := range ep.Ingress {
		if a, ok := contract.NormalizeIngress(a); ok && !slices.Contains(ingress, a) {
			ingress = append(ingress, a)
		}
	}
	if override := envIngress(); override != nil {
		ingress = override
	}
	d := newIngressDialer(ingress, coverBases(bases))
	d.paths = sharedPaths
	return &Client{Bases: bases, HTTP: newHTTPClient(d), dialer: d}, nil
}

// NormalizeBase turns a server address as a person typed it into a base
// URL. The address is a host with an optional port ("relay.example.com",
// "relay.example.com:8443", "203.0.113.10", "[2001:db8::10]:8443"), with
// or without https:// in front and slashes at the end, and nothing else: no
// user name, path, query or fragment. Plain http is allowed only on
// loopback (local development). The host follows contract.ValidHost, the
// rule of the panel's mirrors and ingress addresses: a dotted name, an IP
// address or localhost. The result is scheme://host[:port], lower-cased.
//
// The app checks a server address by the same rule before it asks the core
// (app/lib/core/enroll_input.dart, normalizeServer); both are tested on the
// examples in contract/testdata/addresses.json.
func NormalizeBase(raw string) (string, error) {
	s := strings.TrimSpace(raw)
	if s == "" {
		return "", ErrNoBase
	}
	invalid := fmt.Errorf("%w: %q", ErrInvalidBase, raw)
	scheme := "https"
	if i := strings.Index(s, "://"); i >= 0 {
		scheme, s = strings.ToLower(s[:i]), s[i+len("://"):]
	}
	if scheme != "https" && scheme != "http" {
		return "", invalid
	}
	s = strings.TrimRight(s, "/")
	host, port := s, ""
	if strings.HasPrefix(s, "[") && strings.HasSuffix(s, "]") {
		host = s[1 : len(s)-1]
	} else if strings.Contains(s, ":") {
		var err error
		if host, port, err = net.SplitHostPort(s); err != nil || !contract.ValidPort(port) {
			return "", invalid
		}
	}
	host = strings.ToLower(host)
	if !contract.ValidHost(host) {
		return "", invalid
	}
	if scheme == "http" && !loopbackHost(host) {
		return "", fmt.Errorf("%w: %q must use https", ErrInvalidBase, raw)
	}
	if strings.Contains(host, ":") {
		host = "[" + host + "]"
	}
	if port != "" {
		host += ":" + port
	}
	return scheme + "://" + host, nil
}

// loopbackHost: localhost or a loopback address (an IPv4-mapped one too).
func loopbackHost(host string) bool {
	if host == "localhost" {
		return true
	}
	addr, err := netip.ParseAddr(host)
	return err == nil && addr.Unmap().IsLoopback()
}

// ValidateBase accepts https URLs, and plain http only on loopback (tests,
// local development).
func ValidateBase(base string) error {
	u, err := url.Parse(base)
	if err != nil || u.Hostname() == "" || u.User != nil || u.Path != "" && u.Path != "/" || u.RawQuery != "" ||
		u.Fragment != "" {
		return fmt.Errorf("%w: %q is not a base URL", ErrInvalidBase, base)
	}
	if p := u.Port(); p != "" && !contract.ValidPort(p) || strings.HasSuffix(u.Host, ":") {
		return fmt.Errorf("%w: %q has an invalid port", ErrInvalidBase, base)
	}
	if strings.EqualFold(u.Scheme, "https") {
		return nil
	}
	host := u.Hostname()
	if ip := net.ParseIP(host); strings.EqualFold(u.Scheme, "http") && (host == "localhost" || (ip != nil && ip.IsLoopback())) {
		return nil
	}
	return fmt.Errorf("%w: %q must use https", ErrInvalidBase, base)
}

// Enroll registers this device with a one-time code.
func (c *Client) Enroll(ctx context.Context, code, name, platform string) (*Enrollment, error) {
	body := map[string]string{"code": code, "name": name, "platform": platform}
	if c.Request != "" {
		body["request"] = c.Request
	}
	var reply struct {
		Device struct {
			ID   string `json:"id"`
			Name string `json:"name"`
		} `json:"device"`
		DeviceToken string          `json:"device_token"`
		MeshAuthKey string          `json:"mesh_auth_key"`
		Config      json.RawMessage `json:"config"`
	}
	if err := c.do(ctx, http.MethodPost, "/client/v1/enroll", "", body, &reply); err != nil {
		return nil, err
	}
	if reply.DeviceToken == "" || reply.Device.ID == "" || len(reply.Config) == 0 {
		return nil, ErrInvalidReply
	}
	return &Enrollment{
		DeviceID: reply.Device.ID, DeviceName: reply.Device.Name, DeviceToken: reply.DeviceToken,
		MeshAuthKey: reply.MeshAuthKey, Config: reply.Config,
	}, nil
}

// FetchConfig returns the current config for the device token.
func (c *Client) FetchConfig(ctx context.Context, token string) (json.RawMessage, error) {
	var raw json.RawMessage
	if err := c.do(ctx, http.MethodGet, "/client/v1/config", token, nil, &raw); err != nil {
		return nil, err
	}
	return raw, nil
}

// IssueCode asks the panel for a code to add another device.
func (c *Client) IssueCode(ctx context.Context, token string) (*Code, error) {
	var code Code
	if err := c.do(ctx, http.MethodPost, "/client/v1/enroll-codes", token, map[string]string{}, &code); err != nil {
		return nil, err
	}
	if code.Code == "" {
		return nil, ErrInvalidReply
	}
	return &code, nil
}

// Leave tells the panel that this device leaves: the panel then does what it
// does when its administrator removes the device. A panel that does not know
// the call answers 404.
func (c *Client) Leave(ctx context.Context, token string) error {
	var reply struct {
		Left bool `json:"left"`
	}
	return c.do(ctx, http.MethodPost, "/client/v1/leave", token, map[string]string{}, &reply)
}

// SendRouteReports posts a route report body (nearspan-relay,
// docs/route-reports.md) with the device token. An answer of 400 and up
// comes back as a *StatusError (with the sentinel errors above inside), so
// the caller can tell the statuses apart.
func (c *Client) SendRouteReports(ctx context.Context, token string, body []byte) error {
	var reply struct {
		Accepted int `json:"accepted"`
	}
	return c.do(ctx, http.MethodPost, "/client/v1/route-reports", token, json.RawMessage(body), &reply)
}

// StatusError is a definite answer of 400-499: its HTTP status, and the
// error it means (ErrRevoked, ErrInactive, ...). A 5xx stays ErrUnavailable.
type StatusError struct {
	Status int
	Err    error
	// After is how long the panel asks to wait (Retry-After), 0 when it
	// does not say.
	After time.Duration
}

func (e *StatusError) Error() string   { return e.Err.Error() }
func (e *StatusError) Unwrap() error   { return e.Err }
func (e *StatusError) HTTPStatus() int { return e.Status }

// laterError is an answer of 500 and up that says when to come back.
type laterError struct {
	error
	after time.Duration
}

func (e *laterError) Unwrap() error { return e.error }

// RetryAfter is how long the panel asked to wait before the next try, 0
// when err says nothing about it.
func RetryAfter(err error) time.Duration {
	var answer *StatusError
	if errors.As(err, &answer) {
		return answer.After
	}
	var later *laterError
	if errors.As(err, &later) {
		return later.after
	}
	return 0
}

// retryAfter reads the header, in seconds (the panel sends no dates); a day
// is the longest wait.
func retryAfter(h http.Header) time.Duration {
	n, err := strconv.Atoi(strings.TrimSpace(h.Get("Retry-After")))
	if err != nil || n <= 0 {
		return 0
	}
	return time.Duration(min(n, 24*60*60)) * time.Second
}

// OutboundsHeader tells the panel which route types this client supports.
const OutboundsHeader = "X-ProAnima-Outbounds"

// FeaturesHeader names the config features this client understands. The
// panel sends a newer config field (route_reports, panel) only to a client
// that names it: earlier clients refuse a config with a field they do not
// know.
const FeaturesHeader = "X-Nearspan-Features"

// Features is the value of FeaturesHeader: route reports, the panel's
// mirrors and ingress addresses ("panel" in the config), and apps in the
// relay's rule sets ("apps" in rule_sets).
const Features = "route-reports,panel-endpoints,rule-set-apps"

// ServerFeature is added to Features by a server install: it takes a server
// key, and "kind" in the config's device.
const ServerFeature = "server-mode"

func (c *Client) features() string {
	if c.Server {
		return Features + "," + ServerFeature
	}
	return Features
}

func (c *Client) do(ctx context.Context, method, path, token string, body, out any) error {
	var payload []byte
	if body != nil {
		var err error
		if payload, err = json.Marshal(body); err != nil {
			return err
		}
	}
	lastErr := ErrUnavailable
	for _, base := range c.Bases {
		req, err := http.NewRequestWithContext(ctx, method, base+path, bytes.NewReader(payload))
		if err != nil {
			return err
		}
		req.Header.Set("Accept", "application/json")
		// The route types this client can run; the panel offers only those.
		req.Header.Set(OutboundsHeader, strings.Join(contract.OutboundTypes, ","))
		req.Header.Set(FeaturesHeader, c.features())
		if body != nil {
			req.Header.Set("Content-Type", "application/json")
		}
		if token != "" {
			req.Header.Set("Authorization", "Bearer "+token)
		}
		var sent bool
		req = req.WithContext(httptrace.WithClientTrace(req.Context(), &httptrace.ClientTrace{
			WroteRequest: func(httptrace.WroteRequestInfo) { sent = true },
		}))
		delivered := func() bool { return sent && method != http.MethodGet }
		resp, err := c.HTTP.Do(req)
		if err != nil {
			if ctx.Err() != nil {
				return ctx.Err()
			}
			lastErr = fmt.Errorf("%w: %v", ErrUnavailable, err)
			if delivered() {
				return lastErr
			}
			continue
		}
		data, readErr := io.ReadAll(io.LimitReader(resp.Body, 4<<20))
		resp.Body.Close()
		if readErr != nil {
			lastErr = fmt.Errorf("%w: %v", ErrUnavailable, readErr)
			if delivered() {
				return lastErr
			}
			continue
		}
		if resp.StatusCode >= 500 {
			lastErr = &laterError{
				fmt.Errorf("%w: %s", ErrUnavailable, httpStatus(resp.StatusCode, detailOf(data))), retryAfter(resp.Header),
			}
			if delivered() {
				return lastErr
			}
			continue
		}
		if resp.StatusCode >= 400 {
			return statusError(resp.StatusCode, retryAfter(resp.Header), data)
		}
		if err := json.Unmarshal(data, out); err != nil {
			return ErrInvalidReply
		}
		return nil
	}
	return lastErr
}

// detailOf is the panel's error text ("detail"), if any.
// httpStatus words an answer; what is not the relay (a proxy) gives no detail.
func httpStatus(status int, detail string) string {
	return strings.TrimSpace(fmt.Sprintf("HTTP %d %s", status, detail))
}

func detailOf(data []byte) string {
	var detail struct {
		Detail string `json:"detail"`
	}
	_ = json.Unmarshal(data, &detail)
	return detail.Detail
}

func statusError(status int, after time.Duration, data []byte) error {
	return &StatusError{Status: status, After: after, Err: statusMeaning(status, data)}
}

func statusMeaning(status int, data []byte) error {
	var detail struct {
		Detail string `json:"detail"`
		Code   string `json:"code"`
	}
	_ = json.Unmarshal(data, &detail)
	switch detail.Code {
	case "server_key_spent":
		return ErrServerKeySpent
	case "server_mode_required":
		return ErrServerModeRequired
	case "mesh_rules_external":
		return ErrMeshRulesExternal
	case "server_name_shared":
		return ErrServerNameShared
	}
	switch status {
	case http.StatusBadRequest, http.StatusNotFound:
		if text := strings.ToLower(detail.Detail); strings.Contains(text, "code") || strings.Contains(text, "server key") {
			return ErrInvalidCode
		}
		if detail.Detail != "" {
			return fmt.Errorf("panel: %s", detail.Detail)
		}
	case http.StatusUnauthorized:
		// The relay says why; a proxy or a hotel's sign-in page in front of it
		// answers 401 as well, and takes no device out of the network.
		if detail.Detail != "" {
			return ErrRevoked
		}
	case http.StatusForbidden:
		return ErrInactive
	case http.StatusConflict:
		return ErrDeviceLimit
	case http.StatusTooManyRequests:
		return ErrRateLimited
	}
	return errors.New("panel: " + httpStatus(status, detail.Detail))
}
