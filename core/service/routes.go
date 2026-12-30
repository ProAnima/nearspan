package service

import (
	"context"
	"crypto/sha256"
	"encoding/hex"
	"encoding/json"
	"errors"
	"fmt"
	"io"
	"math"
	"net/http"
	"net/url"
	"slices"
	"strconv"
	"strings"
	"time"

	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/engine"
	"github.com/ProAnima/nearspan/core/internal/fallbackdns"
	"github.com/ProAnima/nearspan/core/links"
)

// subscriptionClient fetches subscriptions; tests replace it. Its DNS
// falls back to public servers when the system's fail.
var subscriptionClient = &http.Client{Transport: fallbackdns.Transport(), CheckRedirect: keepTLS}

// keepTLS follows at most five redirects of a subscription and never one
// from https to plain http: a subscription carries the keys of its routes,
// and on the way down anyone on the path could read them or put their own
// server in their place (sec-net-tls).
func keepTLS(req *http.Request, via []*http.Request) error {
	if len(via) > 5 {
		return errors.New("subscription: too many redirects")
	}
	if strings.EqualFold(via[0].URL.Scheme, "https") && !strings.EqualFold(req.URL.Scheme, "https") {
		return errors.New("subscription: redirected from https to plain http, which is not followed")
	}
	return nil
}

// checkOutbound is sing-box's own reading of an outbound; tests replace it.
var checkOutbound = engine.CheckOutbound

// ErrRoutesUnrecognized: nothing in what was pasted (or in a subscription)
// is a route this app reads.
var ErrRoutesUnrecognized = errors.New("no supported routes found: share links, configs of other apps, " +
	"subscription URLs and proxies (socks5://, http://, https://, host:port:login:password) are read")

// ErrRoutesLimit: the settings already hold contract.MaxExtraRoutes routes.
var ErrRoutesLimit = errors.New("too many own routes")

// RouteInvalidError: a route was recognised but cannot be used (a field an
// imported config must not set, a missing key, a value sing-box refuses).
type RouteInvalidError struct{ Detail string }

func (e *RouteInvalidError) Error() string { return e.Detail }

func routesError(err error) error {
	if err == nil || errors.Is(err, links.ErrUnsupported) {
		return ErrRoutesUnrecognized
	}
	return &RouteInvalidError{Detail: err.Error()}
}

func shortID(prefix string, parts ...string) string {
	sum := sha256.Sum256([]byte(strings.Join(parts, "\n")))
	return prefix + hex.EncodeToString(sum[:])[:10]
}

// SubscriptionID names a subscription to the callers of the local API. Its
// URL holds the person's token at the provider: Share gives it out, to an
// administrator, and nothing else does. "" is no subscription.
func SubscriptionID(subURL string) string {
	if subURL == "" {
		return ""
	}
	return shortID("sub-", subURL)
}

// SubscriptionInfo is a subscription as the callers of the local API get it:
// with its id and host in place of its URL (see SubscriptionID).
type SubscriptionInfo struct {
	ID        string `json:"id"`
	Host      string `json:"host"`
	UpdatedAt int64  `json:"updated_at,omitempty"`
	Error     string `json:"error,omitempty"`
	contract.SubscriptionUsage
}

// SubscriptionView is sub as SubscriptionInfo.
func SubscriptionView(sub contract.Subscription) SubscriptionInfo {
	info := SubscriptionInfo{ID: SubscriptionID(sub.URL), UpdatedAt: sub.UpdatedAt, Error: sub.Error,
		SubscriptionUsage: sub.SubscriptionUsage}
	if u, err := url.Parse(sub.URL); err == nil {
		info.Host = u.Hostname()
	}
	// Versions up to 1.0.4 stored errors with the URL or a link in quotes;
	// such a one stays until the next download.
	if strings.Contains(info.Error, "://") || strings.Contains(info.Error, `Get "`) {
		info.Error, _, _ = strings.Cut(info.Error, `"`)
		info.Error = strings.TrimSuffix(strings.TrimSpace(info.Error), ": Get")
	}
	return info
}

// withoutURL is an error of net/http without the URL it names: the
// subscription's, or the one it was redirected to.
func withoutURL(err error) error {
	var named *url.Error
	for errors.As(err, &named) {
		err = named.Err
	}
	if strings.Contains(err.Error(), "Location header") {
		return errors.New("redirected to a malformed address")
	}
	return err
}

// isSubscription: key, an id (SubscriptionID) or the URL itself, names sub.
func isSubscription(sub contract.Subscription, key string) bool {
	return sub.URL == key || SubscriptionID(sub.URL) == key
}

// extraRoute makes an entry a stored route. Its id is a hash of what it was
// added as - the link's text, or the outbound of a route from a config - so
// adding the same thing twice (or refreshing a subscription) gives the same
// id.
func extraRoute(prefix, source string, e links.Entry) (contract.ExtraRoute, error) {
	// What the route is aimed at, then sing-box building it for real: a
	// route that fails either is not stored.
	if err := links.Vet(e.Outbound); err != nil {
		return contract.ExtraRoute{}, err
	}
	if err := checkOutbound(e.Outbound); err != nil {
		return contract.ExtraRoute{}, errors.New(scrub(err.Error(), e.Outbound))
	}
	return routeShape(prefix, source, e)
}

// routeShape is the stored form of an entry, unchecked: its link, its
// outbound when it came from a config, and its id.
func routeShape(prefix, source string, e links.Entry) (contract.ExtraRoute, error) {
	r := contract.ExtraRoute{Label: e.Label, Link: e.Link, Source: source}
	key := []string{e.Link}
	if e.Config {
		data, err := json.Marshal(e.Outbound)
		if err != nil {
			return r, err
		}
		r.Outbound, key = data, []string{"outbound", string(data)}
	}
	if source != "" {
		key = append([]string{source}, key...)
	}
	r.ID = shortID(prefix, key...)
	return r, nil
}

// AddRoutes adds the user's own routes from free input: share links (one
// per line), a WireGuard config, another app's config (sing-box, Xray,
// Clash) or an https subscription URL, which is fetched now and refreshed
// with the config later. It returns how many routes were added.
func (s *Service) AddRoutes(ctx context.Context, input string) (int, error) {
	report, err := s.AddRoutesReport(ctx, input)
	return report.Added, err
}

// What text the user pasted or scanned holds (InputKind).
const (
	InputRoutes       = "routes"
	InputSubscription = "subscription"
)

// maxKindInput bounds the text InputKind reads: a QR code or a clipboard
// holds far less, and nothing larger is offered.
const maxKindInput = 64 << 10

// subscriptionURL reads input as AddRoutes does: an http(s) URL alone is a
// subscription, unless it is a proxy's address.
func subscriptionURL(input string) (*url.URL, bool) {
	u, err := url.Parse(input)
	ok := err == nil && (u.Scheme == "https" || u.Scheme == "http") &&
		!strings.ContainsAny(input, "\n ") && !links.IsProxyURL(input)
	return u, ok
}

// InputKind says what text holds without adding anything: a subscription
// (InputSubscription), routes (InputRoutes: share links, a config, a proxy)
// or nothing this app reads (""), and whether all of it is stored already.
// The app asks before it offers what it found on the clipboard or in a QR
// code: nothing is fetched, built, kept or logged here.
func (s *Service) InputKind(input string) (kind string, known bool) {
	input = strings.TrimSpace(input)
	if input == "" || len(input) > maxKindInput {
		return "", false
	}
	settings := s.Settings()
	if u, ok := subscriptionURL(input); ok {
		if u.Scheme != "https" {
			// Refused when added: nothing to offer.
			return "", false
		}
		for _, sub := range settings.Subscriptions {
			if sub.URL == input {
				return InputSubscription, true
			}
		}
		return InputSubscription, false
	}
	entries, _ := links.Import(input)
	if len(entries) == 0 {
		return "", false
	}
	known = true
	for _, e := range entries {
		r, err := routeShape("u-", "", e)
		if err != nil || !slices.ContainsFunc(settings.ExtraRoutes, func(old contract.ExtraRoute) bool {
			return old.Source == r.Source && old.Link == r.Link && string(old.Outbound) == string(r.Outbound)
		}) {
			known = false
			break
		}
	}
	return InputRoutes, known
}

// AddRoutesReport is AddRoutes that also says what the routes were added
// as: a plain proxy (http://, socks5://) is kept for chosen services when
// there is another route to connect through (proxyForServices).
func (s *Service) AddRoutesReport(ctx context.Context, input string) (AddReport, error) {
	input = strings.TrimSpace(input)
	if u, ok := subscriptionURL(input); ok {
		if u.Scheme != "https" {
			return AddReport{}, errors.New("subscriptions must use https")
		}
		n, err := s.addSubscription(ctx, input)
		return AddReport{Added: n}, err
	}
	entries, firstErr := links.Import(input)
	if len(entries) == 0 {
		return AddReport{}, routesError(firstErr)
	}
	// The routes that are new to the settings as they are now; asking the
	// SOCKS5 proxies among them about UDP takes seconds, so they are placed
	// again, among the settings as they are then, when they are stored.
	type candidate struct {
		route    contract.ExtraRoute
		outbound map[string]any
	}
	var fresh []candidate
	snapshot := s.Settings().ExtraRoutes
	for _, e := range entries {
		r, err := extraRoute("u-", "", e)
		if err != nil {
			if firstErr == nil {
				firstErr = err
			}
			continue
		}
		if placeNew(&r, snapshot) {
			continue
		}
		snapshot = append(snapshot, r)
		fresh = append(fresh, candidate{route: r, outbound: e.Outbound})
	}
	// Only the ones there is room for are asked.
	room := contract.MaxExtraRoutes - (len(snapshot) - len(fresh))
	routes := make([]contract.ExtraRoute, 0, len(fresh))
	for _, c := range fresh[:max(0, min(room, len(fresh)))] {
		routes = append(routes, c.route)
	}
	s.askAll(ctx, routes, nil)
	for i := range routes {
		fresh[i].route = routes[i]
	}
	var report AddReport
	full := false
	err := s.editSettings(ctx, func(next *contract.LocalSettings) error {
		report, full = AddReport{}, false
		ladder := len(next.LadderIDs(s.effLocked()))
		for _, c := range fresh {
			r := c.route
			if placeNew(&r, next.ExtraRoutes) {
				continue
			}
			if len(next.ExtraRoutes) >= contract.MaxExtraRoutes {
				full = true
				break
			}
			if proxyForServices(c.outbound, ladder) {
				r.Services = true
				report.Services++
				report.ServiceIDs = append(report.ServiceIDs, r.ID)
			} else {
				ladder++
			}
			next.ExtraRoutes = append(next.ExtraRoutes, r)
			report.Added++
		}
		if report.Added == 0 {
			return errUnchanged
		}
		return nil
	})
	switch {
	case err != nil:
		return report, err
	case report.Added > 0:
		return report, nil
	case full:
		return AddReport{}, ErrRoutesLimit
	case firstErr != nil:
		return AddReport{}, routesError(firstErr)
	}
	// Everything in the input is there already.
	return AddReport{}, nil
}

func (s *Service) addSubscription(ctx context.Context, subURL string) (int, error) {
	snapshot := s.Settings()
	for _, sub := range snapshot.Subscriptions {
		if sub.URL == subURL {
			return 0, s.RefreshSubscriptions(ctx)
		}
	}
	routes, usage, err := fetchSubscription(ctx, subURL)
	if err != nil {
		return 0, err
	}
	if room := contract.MaxExtraRoutes - len(snapshot.ExtraRoutes); room <= 0 {
		return 0, ErrRoutesLimit
	} else if len(routes) > room {
		routes = routes[:room]
	}
	s.askAll(ctx, routes, nil)
	// Stored among the settings as they are now: the fetch and the questions
	// took seconds, and anything changed meanwhile stays.
	added := 0
	err = s.editSettings(ctx, func(next *contract.LocalSettings) error {
		added = 0
		for _, sub := range next.Subscriptions {
			if sub.URL == subURL {
				// Added meanwhile by another request.
				return errUnchanged
			}
		}
		room := contract.MaxExtraRoutes - len(next.ExtraRoutes)
		if room <= 0 {
			return ErrRoutesLimit
		}
		take := routes[:min(len(routes), room)]
		next.Subscriptions = append(next.Subscriptions, contract.Subscription{
			URL: subURL, UpdatedAt: s.opts.Now().Unix(), SubscriptionUsage: usage,
		})
		next.ExtraRoutes = append(next.ExtraRoutes, take...)
		added = len(take)
		return nil
	})
	return added, err
}

// fetchSubscription downloads a subscription and reads its routes: share
// links (plain or base64) or a whole config (sing-box, Xray, Clash), and
// what the provider says of its traffic and expiry.
func fetchSubscription(ctx context.Context, subURL string) ([]contract.ExtraRoute, contract.SubscriptionUsage, error) {
	var usage contract.SubscriptionUsage
	ctx, cancel := context.WithTimeout(ctx, 20*time.Second)
	defer cancel()
	req, err := http.NewRequestWithContext(ctx, http.MethodGet, subURL, nil)
	if err != nil {
		return nil, usage, withoutURL(err)
	}
	// Providers return plain share links to v2rayN-style clients.
	req.Header.Set("User-Agent", "Nearspan/0.1 (v2rayN compatible)")
	resp, err := subscriptionClient.Do(req)
	if err != nil {
		return nil, usage, fmt.Errorf("subscription unreachable: %w", withoutURL(err))
	}
	defer resp.Body.Close()
	if resp.StatusCode != http.StatusOK {
		return nil, usage, fmt.Errorf("subscription answered HTTP %d", resp.StatusCode)
	}
	usage = parseUserInfo(resp.Header.Get("Subscription-Userinfo"))
	body, err := io.ReadAll(io.LimitReader(resp.Body, 2<<20))
	if err != nil {
		return nil, usage, err
	}
	// A link's id is a hash of its text, so it stays the same across
	// refreshes.
	entries, firstErr := links.Import(string(body))
	var out []contract.ExtraRoute
	seen := map[string]bool{}
	for _, e := range entries {
		r, err := extraRoute("s-", subURL, e)
		if err != nil {
			if firstErr == nil {
				firstErr = err
			}
			continue
		}
		if seen[r.ID] {
			continue
		}
		seen[r.ID] = true
		if out = append(out, r); len(out) == contract.MaxExtraRoutes {
			break
		}
	}
	if len(out) == 0 {
		return nil, usage, routesError(firstErr)
	}
	return out, usage, nil
}

// parseUserInfo reads the "subscription-userinfo" header providers send
// ("upload=455727941; download=6174315083; total=1073741824000;
// expire=1671815872"). It is the provider's text: only those four keys are
// taken, as whole non-negative numbers (some send them as floats), and the
// header is bounded; anything else is ignored. A value past what can be real
// (more than maxUsageBytes, an expiry after the year 9999) is ignored too, so
// the app can always turn it into a date and add the counters up.
func parseUserInfo(header string) contract.SubscriptionUsage {
	var u contract.SubscriptionUsage
	if len(header) > 1024 {
		return u
	}
	for _, part := range strings.Split(header, ";") {
		key, value, ok := strings.Cut(strings.TrimSpace(part), "=")
		if !ok {
			continue
		}
		f, err := strconv.ParseFloat(strings.TrimSpace(value), 64)
		if err != nil || math.IsNaN(f) || f < 0 {
			continue
		}
		key = strings.ToLower(strings.TrimSpace(key))
		limit := float64(maxUsageBytes)
		if key == "expire" {
			limit = maxUsageExpire
		}
		if f > limit {
			continue
		}
		n := int64(f)
		switch key {
		case "upload":
			u.Upload = n
		case "download":
			u.Download = n
		case "total":
			u.Total = n
		case "expire":
			u.Expire = n
		}
	}
	return u
}

const (
	// maxUsageBytes is 8 PiB, far past any plan; three of them still add up
	// without overflow, also as a double in the app.
	maxUsageBytes = 1 << 53
	// maxUsageExpire is 9999-12-31 23:59:59 UTC in Unix seconds.
	maxUsageExpire = 253402300799
)

// RefreshSubscriptions re-downloads every subscription; a failing one keeps
// its previous routes and records the error.
//
// The downloads and the questions about UDP take seconds: they are made
// first, and only then are the subscriptions' routes put into the settings
// as they are by that time, so a change made meanwhile (a setting switched,
// a route added, a subscription removed) is kept.
func (s *Service) RefreshSubscriptions(ctx context.Context) error {
	snapshot := s.Settings()
	if len(snapshot.Subscriptions) == 0 {
		return nil
	}
	type result struct {
		url   string
		fresh []contract.ExtraRoute
		usage contract.SubscriptionUsage
		err   error
	}
	results := make([]result, 0, len(snapshot.Subscriptions))
	var firstErr error
	for _, sub := range snapshot.Subscriptions {
		fresh, usage, err := fetchSubscription(ctx, sub.URL)
		if err != nil {
			results = append(results, result{url: sub.URL, err: err})
			if firstErr == nil {
				firstErr = err
			}
			continue
		}
		// Asked only as far as there is room now; the room is counted again
		// when they are stored.
		others := 0
		for _, r := range snapshot.ExtraRoutes {
			if r.Source != sub.URL {
				others++
			}
		}
		if room := contract.MaxExtraRoutes - others; len(fresh) > room {
			fresh = fresh[:max(room, 0)]
		}
		// A SOCKS5 proxy that stays keeps the UDP an earlier probe found;
		// the others are asked.
		carries := map[string]string{}
		for _, r := range snapshot.ExtraRoutes {
			if r.Source == sub.URL && r.UDP == contract.UDPYes {
				carries[r.ID] = r.UDP
			}
		}
		s.askAll(ctx, fresh, carries)
		results = append(results, result{url: sub.URL, fresh: fresh, usage: usage})
	}

	// merge puts what was fetched into the settings as they are now and
	// reports whether a route changed (otherwise only the subscriptions'
	// times and errors did).
	merge := func(next *contract.LocalSettings) (routesChanged bool) {
		now := s.opts.Now().Unix()
		for _, res := range results {
			at := slices.IndexFunc(next.Subscriptions, func(sub contract.Subscription) bool { return sub.URL == res.url })
			if at < 0 {
				// Removed meanwhile: its routes went with it.
				continue
			}
			if res.err != nil {
				next.Subscriptions[at].Error = res.err.Error()
				continue
			}
			kept := next.ExtraRoutes[:0:0]
			for _, r := range next.ExtraRoutes {
				if r.Source != res.url {
					kept = append(kept, r)
				}
			}
			// The subscription grew: it gets the room the other routes leave.
			fresh := res.fresh
			if room := contract.MaxExtraRoutes - len(kept); len(fresh) > room {
				fresh = fresh[:max(room, 0)]
			}
			if !sameRoutes(next.ExtraRoutes, res.url, fresh) {
				routesChanged = true
			}
			next.ExtraRoutes = append(kept, fresh...)
			next.Subscriptions[at].UpdatedAt, next.Subscriptions[at].Error = now, ""
			next.Subscriptions[at].SubscriptionUsage = res.usage
		}
		return routesChanged
	}

	// First as if only times and errors moved: persisted without
	// reconnecting. When a route changed after all, nothing is written here
	// and the change goes the way every change of the routes does.
	routesChanged := false
	err := s.saveSettingsOnly(func(next *contract.LocalSettings) error {
		if merge(next) {
			routesChanged = true
			return errUnchanged
		}
		return nil
	})
	if err != nil {
		return err
	}
	if routesChanged {
		err = s.editSettings(ctx, func(next *contract.LocalSettings) error {
			merge(next)
			return nil
		})
		if err != nil {
			return err
		}
	}
	return firstErr
}

func sameRoutes(current []contract.ExtraRoute, source string, fresh []contract.ExtraRoute) bool {
	var old []contract.ExtraRoute
	for _, r := range current {
		if r.Source == source {
			old = append(old, r)
		}
	}
	if len(old) != len(fresh) {
		return false
	}
	for i := range old {
		// What is known about UDP is part of the VPN's config.
		if old[i].ID != fresh[i].ID || old[i].UDP != fresh[i].UDP {
			return false
		}
	}
	return true
}

// RemoveRoute removes one of the user's own routes.
func (s *Service) RemoveRoute(ctx context.Context, id string) error {
	next := s.Settings()
	kept := next.ExtraRoutes[:0:0]
	for _, r := range next.ExtraRoutes {
		if r.ID != id {
			kept = append(kept, r)
		}
	}
	if len(kept) == len(next.ExtraRoutes) {
		return fmt.Errorf("route %q not found", id)
	}
	next.ExtraRoutes = kept
	next.ForgetRoute(id)
	return s.UpdateSettings(ctx, next)
}

// RemoveSubscription removes a subscription, given by its id or its URL, and
// every route it brought.
func (s *Service) RemoveSubscription(ctx context.Context, key string) error {
	next := s.Settings()
	subs := next.Subscriptions[:0:0]
	subURL := ""
	for _, sub := range next.Subscriptions {
		if isSubscription(sub, key) {
			subURL = sub.URL
		} else {
			subs = append(subs, sub)
		}
	}
	if len(subs) == len(next.Subscriptions) {
		return fmt.Errorf("subscription not found")
	}
	routes := next.ExtraRoutes[:0:0]
	var gone []string
	for _, r := range next.ExtraRoutes {
		if r.Source != subURL {
			routes = append(routes, r)
		} else {
			gone = append(gone, r.ID)
		}
	}
	next.Subscriptions, next.ExtraRoutes = subs, routes
	for _, id := range gone {
		next.ForgetRoute(id)
	}
	return s.UpdateSettings(ctx, next)
}
