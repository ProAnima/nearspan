package contract

import (
	"crypto/rand"
	"encoding/hex"
	"fmt"
	"net"
	"net/netip"
	"regexp"
	"strings"
	"unicode"
	"unicode/utf8"

	"golang.org/x/net/idna"
)

// Own rule sets are the user's: made on this device or imported from a file
// (docs/contracts/rule-set-v1.md). They live only in LocalSettings and are
// never sent anywhere. In the effective config they come before the relay's
// sets, and the user's single rules come before both (Effective).

// OwnRuleSet is a set the user made or imported. Domains and IPs are stored
// normalised (NormalizeOwnRuleSet): punycode, lower case, CIDRs; apps as
// NormalizeSetApp reads them.
type OwnRuleSet struct {
	ID      string   `json:"id"`
	Name    string   `json:"name"`
	Action  Action   `json:"action"`
	Domains []string `json:"domains,omitempty"`
	IPs     []string `json:"ips,omitempty"`
	Apps    []string `json:"apps,omitempty"`
}

// Count is how many entries the set holds.
func (s OwnRuleSet) Count() int { return len(s.Domains) + len(s.IPs) + len(s.Apps) }

// Limits of own rule sets.
const (
	MaxOwnRuleSets       = 200
	MaxOwnRuleSetEntries = 5000
	MaxOwnRuleSetsTotal  = 50000
	MaxOwnRuleSetName    = 80
)

// RuleSetFileSchema names the file format of one exported set.
const RuleSetFileSchema = "nearspan.rule-set/v1"

// RuleSetFile is one exported set as its file holds it
// (docs/contracts/rule-set-v1.md). It never carries the set's switch or
// route: those belong to the device.
type RuleSetFile struct {
	Schema  string   `json:"schema"`
	ID      string   `json:"id,omitempty"`
	Name    string   `json:"name"`
	Action  Action   `json:"action"`
	Domains []string `json:"domains"`
	IPs     []string `json:"ips"`
	// Apps is optional: files written before sets held apps have none.
	Apps []string `json:"apps,omitempty"`
}

// OwnRuleSetPrefix starts every own set's id. A relay's set id cannot hold a
// dot (idPattern), so an own set never shares an id with a relay's set: the
// on/off and route maps of LocalSettings hold both without ambiguity.
const OwnRuleSetPrefix = "own."

var (
	ownSetIDPattern = regexp.MustCompile(`^own\.[a-z0-9]([a-z0-9-]{0,38}[a-z0-9])?$`)
	// A whole top-level zone is a valid suffix ("example", "xn--p1ai"); it
	// is never all digits.
	zoneLabel = regexp.MustCompile(`^([a-z]{2,63}|xn--[a-z0-9-]{1,59})$`)
	// A Windows program, the way the app's rule field takes one.
	exeName = regexp.MustCompile(`^[\w .+-]{1,250}$`)
	// An Android package ("com.example.bank"), or every package under a
	// name ("com.example.*").
	packageName   = regexp.MustCompile(`^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)+$`)
	packagePrefix = regexp.MustCompile(`^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)*\.\*$`)
)

// IsOwnRuleSetID reports whether id is an own set's id.
func IsOwnRuleSetID(id string) bool { return ownSetIDPattern.MatchString(id) }

// Codes of RuleSetError: the API passes them on, the app turns them into
// its own words.
const (
	CodeSetName      = "set_name"       // the name is empty, too long or holds control characters
	CodeSetAction    = "set_action"     // not direct, proxy or block
	CodeSetEmpty     = "set_empty"      // no domains and no IPs
	CodeSetDomain    = "set_domain"     // Entry is not a domain
	CodeSetIP        = "set_ip"         // Entry is not an IP address or CIDR
	CodeSetApp       = "set_app"        // Entry is not a program (.exe) or an Android package
	CodeSetEntries   = "set_entries"    // more than MaxOwnRuleSetEntries in one set
	CodeSetLimit     = "set_limit"      // more than MaxOwnRuleSets sets
	CodeSetTotal     = "set_total"      // more than MaxOwnRuleSetsTotal entries in all sets
	CodeSetID        = "set_id"         // an id that is not an own set's id
	CodeSetSchema    = "set_schema"     // a file that is not nearspan.rule-set/v1
	CodeSetDuplicate = "set_duplicate"  // the same id twice in one import
	CodeSetNotFound  = "set_not_found"  // no own set has that id
	CodeSetNotRelay  = "set_relay_gone" // no relay set has that id (copy)
)

// RuleSetError is a refused set: a stable Code, and the Entry at fault for
// set_domain, set_ip and set_app.
type RuleSetError struct {
	Code   string
	Entry  string
	Detail string
}

func (e *RuleSetError) Error() string {
	msg := "rule set: " + e.Code
	if e.Detail != "" {
		msg += ": " + e.Detail
	}
	if e.Entry != "" {
		msg += fmt.Sprintf(" (%q)", e.Entry)
	}
	return msg
}

// Is lets errors.Is match a RuleSetError by its code.
func (e *RuleSetError) Is(target error) bool {
	t, ok := target.(*RuleSetError)
	return ok && t.Code == e.Code && t.Entry == "" && t.Detail == ""
}

func setError(code, entry, detail string) error {
	return &RuleSetError{Code: code, Entry: entry, Detail: detail}
}

// NormalizeSetDomain reads one domain of a set as people write them: a
// pasted link becomes its host (scheme, user, port, path, query dropped),
// "*." and leading or trailing dots and "www." go, an international name
// becomes punycode, upper case becomes lower. A whole top-level zone
// ("example") is a valid suffix too. An IP address is not a domain.
func NormalizeSetDomain(raw string) (string, bool) {
	s := strings.TrimSpace(raw)
	if i := strings.Index(s, "://"); i >= 0 {
		s = s[i+3:]
	}
	if i := strings.IndexAny(s, "/?#"); i >= 0 {
		s = s[:i]
	}
	if i := strings.LastIndex(s, "@"); i >= 0 {
		s = s[i+1:]
	}
	if host, port, err := net.SplitHostPort(s); err == nil && ValidPort(port) {
		s = host
	}
	s = strings.TrimPrefix(s, "*.")
	s = strings.Trim(s, ".")
	if s == "" || len(s) > 253*4 {
		return "", false
	}
	ascii, err := idna.Lookup.ToASCII(s)
	if err != nil {
		return "", false
	}
	ascii = strings.ToLower(ascii)
	if rest, ok := strings.CutPrefix(ascii, "www."); ok && strings.Contains(rest, ".") {
		ascii = rest
	}
	if _, err := netip.ParseAddr(ascii); err == nil {
		return "", false
	}
	if validDomain(ascii) {
		if last := ascii[strings.LastIndex(ascii, ".")+1:]; zoneLabel.MatchString(last) {
			return ascii, true
		}
		return "", false
	}
	if zoneLabel.MatchString(ascii) {
		return ascii, true
	}
	return "", false
}

// NormalizeSetIP reads an IP address or CIDR as a CIDR ("192.0.2.1" ->
// "192.0.2.1/32"); an IPv6 address may come in brackets.
func NormalizeSetIP(raw string) (string, bool) {
	s := strings.TrimSpace(raw)
	if strings.HasPrefix(s, "[") {
		if end := strings.Index(s, "]"); end > 0 {
			s = s[1:end] + s[end+1:]
		}
	}
	p, err := NormalizePrefix(s)
	if err != nil {
		return "", false
	}
	return p, true
}

// validAppName is what any app name must be, in a single rule or a set.
func validAppName(s string) bool {
	return strings.TrimSpace(s) != "" && len(s) <= 255 && !strings.ContainsAny(s, `/\`)
}

// NormalizeSetApp reads one app of a set: a Windows program ("Steam.exe")
// or an Android package ("com.example.bank"), which may end in ".*" for
// every package under that name ("com.example.*"). It takes the names a
// single app rule takes (validAppName), in one of these two shapes; case is
// kept, as Android package names are case-sensitive.
func NormalizeSetApp(raw string) (string, bool) {
	s := strings.TrimSpace(raw)
	if !validAppName(s) {
		return "", false
	}
	if IsExeName(s) {
		return s, exeName.MatchString(s)
	}
	return s, packageName.MatchString(s) || packagePrefix.MatchString(s)
}

// IsExeName reports whether an app name is a Windows program's.
func IsExeName(app string) bool { return strings.HasSuffix(strings.ToLower(app), ".exe") }

// NormalizeOwnRuleSet checks a set from outside (the app, a file) and
// returns it as it is stored: the name trimmed, every entry normalised,
// repeats dropped (first one kept). The id is not looked at. The core is
// where this is decided; the app's checks only help the user type.
func NormalizeOwnRuleSet(in OwnRuleSet) (OwnRuleSet, error) {
	out := OwnRuleSet{ID: in.ID, Name: strings.TrimSpace(in.Name), Action: in.Action}
	if err := checkSetName(out.Name); err != nil {
		return OwnRuleSet{}, err
	}
	if !out.Action.valid() {
		return OwnRuleSet{}, setError(CodeSetAction, "", string(in.Action))
	}
	if len(in.Domains)+len(in.IPs)+len(in.Apps) > 2*MaxOwnRuleSetEntries {
		// Not worth reading: even without repeats it cannot fit.
		return OwnRuleSet{}, setError(CodeSetEntries, "", "")
	}
	seen := map[string]bool{}
	for _, d := range in.Domains {
		n, ok := NormalizeSetDomain(d)
		if !ok {
			return OwnRuleSet{}, setError(CodeSetDomain, d, "")
		}
		if !seen[n] {
			seen[n] = true
			out.Domains = append(out.Domains, n)
		}
	}
	for _, p := range in.IPs {
		n, ok := NormalizeSetIP(p)
		if !ok {
			return OwnRuleSet{}, setError(CodeSetIP, p, "")
		}
		if !seen[n] {
			seen[n] = true
			out.IPs = append(out.IPs, n)
		}
	}
	for _, app := range in.Apps {
		n, ok := NormalizeSetApp(app)
		if !ok {
			return OwnRuleSet{}, setError(CodeSetApp, app, "")
		}
		if !seen["app:"+n] {
			seen["app:"+n] = true
			out.Apps = append(out.Apps, n)
		}
	}
	if out.Count() == 0 {
		return OwnRuleSet{}, setError(CodeSetEmpty, "", "")
	}
	if out.Count() > MaxOwnRuleSetEntries {
		return OwnRuleSet{}, setError(CodeSetEntries, "", fmt.Sprintf("%d entries, at most %d", out.Count(),
			MaxOwnRuleSetEntries))
	}
	return out, nil
}

func checkSetName(name string) error {
	n := utf8.RuneCountInString(name)
	if n == 0 || n > MaxOwnRuleSetName || !utf8.ValidString(name) {
		return setError(CodeSetName, "", "1-80 characters")
	}
	for _, r := range name {
		if unicode.IsControl(r) || r == ' ' || r == ' ' {
			return setError(CodeSetName, "", "control characters")
		}
	}
	return nil
}

// NormalizeOwnRuleSetID reads the id a file carries: "" (none: the set gets
// a new one), an own id ("own.work-3f9a2c") or a bare one ("work"), which
// becomes "own.work". ok is false for anything else.
func NormalizeOwnRuleSetID(id string) (string, bool) {
	id = strings.TrimSpace(id)
	if id == "" {
		return "", true
	}
	if !strings.HasPrefix(id, OwnRuleSetPrefix) {
		id = OwnRuleSetPrefix + id
	}
	return id, IsOwnRuleSetID(id)
}

// NewOwnRuleSetID makes an id for a new set: a short slug of the name's
// Latin letters and digits and a random suffix ("own.work-sites-3f9a2c"),
// or the random part alone when the name has none. taken says which ids
// are in use.
func NewOwnRuleSetID(name string, taken func(string) bool) string {
	var b strings.Builder
	dash := false
	for _, r := range strings.ToLower(name) {
		switch {
		case r >= 'a' && r <= 'z', r >= '0' && r <= '9':
			if dash && b.Len() > 0 {
				b.WriteByte('-')
			}
			dash = false
			b.WriteRune(r)
		default:
			dash = true
		}
		if b.Len() >= 24 {
			break
		}
	}
	slug := strings.Trim(b.String(), "-")
	if len(slug) > 24 {
		slug = strings.Trim(slug[:24], "-")
	}
	for {
		raw := make([]byte, 4)
		_, _ = rand.Read(raw)
		suffix := hex.EncodeToString(raw)
		id := OwnRuleSetPrefix + suffix
		if slug != "" {
			id = OwnRuleSetPrefix + slug + "-" + suffix[:6]
		}
		if !taken(id) {
			return id
		}
	}
}

// RuleSet is the set as the effective config holds it: on unless the user
// turned it off.
func (s OwnRuleSet) RuleSet() RuleSet {
	return RuleSet{ID: s.ID, Label: s.Name, Action: s.Action, DefaultEnabled: true, DomainSuffixes: s.Domains,
		IPCIDRs: s.IPs, Apps: s.Apps, Own: true}
}

// OwnRuleSet finds an own set by id.
func (l *LocalSettings) OwnRuleSet(id string) (OwnRuleSet, bool) {
	for _, s := range l.OwnRuleSets {
		if s.ID == id {
			return s, true
		}
	}
	return OwnRuleSet{}, false
}

// CheckOwnRuleSetLimits checks the number of own sets and of their entries.
func CheckOwnRuleSetLimits(sets []OwnRuleSet) error {
	if len(sets) > MaxOwnRuleSets {
		return setError(CodeSetLimit, "", fmt.Sprintf("at most %d sets", MaxOwnRuleSets))
	}
	total := 0
	for _, s := range sets {
		total += s.Count()
	}
	if total > MaxOwnRuleSetsTotal {
		return setError(CodeSetTotal, "", fmt.Sprintf("at most %d entries in all sets", MaxOwnRuleSetsTotal))
	}
	return nil
}

// validateOwnRuleSets checks stored own sets: cheaper than
// NormalizeOwnRuleSet, since what is stored was normalised on the way in.
func validateOwnRuleSets(sets []OwnRuleSet) []error {
	var errs []error
	if err := CheckOwnRuleSetLimits(sets); err != nil {
		errs = append(errs, fmt.Errorf("own_rule_sets: %w", err))
	}
	ids := map[string]bool{}
	for i, s := range sets {
		if !IsOwnRuleSetID(s.ID) || ids[s.ID] {
			errs = append(errs, fmt.Errorf("own_rule_sets[%d]: invalid or duplicate id %q", i, s.ID))
		}
		ids[s.ID] = true
		if err := checkSetName(s.Name); err != nil || s.Name != strings.TrimSpace(s.Name) {
			errs = append(errs, fmt.Errorf("own_rule_sets[%d]: invalid name %q", i, s.Name))
		}
		if !s.Action.valid() {
			errs = append(errs, fmt.Errorf("own_rule_sets[%d]: invalid action %q", i, s.Action))
		}
		if s.Count() == 0 || s.Count() > MaxOwnRuleSetEntries {
			errs = append(errs, fmt.Errorf("own_rule_sets[%d]: %d entries", i, s.Count()))
		}
		for _, d := range s.Domains {
			if n, ok := NormalizeSetDomain(d); !ok || n != d {
				errs = append(errs, fmt.Errorf("own_rule_sets[%d]: invalid domain %q", i, d))
				break
			}
		}
		for _, p := range s.IPs {
			if n, ok := NormalizeSetIP(p); !ok || n != p {
				errs = append(errs, fmt.Errorf("own_rule_sets[%d]: invalid CIDR %q", i, p))
				break
			}
		}
		for _, app := range s.Apps {
			if n, ok := NormalizeSetApp(app); !ok || n != app {
				errs = append(errs, fmt.Errorf("own_rule_sets[%d]: invalid app %q", i, app))
				break
			}
		}
	}
	return errs
}
