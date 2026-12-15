package service

import (
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"slices"
	"strings"
	"testing"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
)

func newSetService(t *testing.T) *Service {
	t.Helper()
	svc, err := New(Options{StateDir: t.TempDir(), Platform: configgen.Windows, BuildMesh: stubMeshBuild})
	if err != nil {
		t.Fatal(err)
	}
	return svc
}

func ruleSetCode(err error) string {
	var e *contract.RuleSetError
	if errors.As(err, &e) {
		return e.Code
	}
	return fmt.Sprint(err)
}

func statusSet(svc *Service, id string) (RuleSetInfo, bool) {
	for _, s := range svc.Status().RuleSets {
		if s.ID == id {
			return s, true
		}
	}
	return RuleSetInfo{}, false
}

// An own set is made, changed and removed through the core, which checks
// it, gives it its id and keeps it with the settings across a restart.
func TestOwnRuleSetLifecycle(t *testing.T) {
	t.Parallel()
	svc := newSetService(t)
	ctx := context.Background()
	if st := svc.Status(); len(st.RuleSets) != 0 {
		t.Fatalf("no sets on a clean start: %+v", st.RuleSets)
	}
	set, err := svc.CreateRuleSet(ctx, contract.OwnRuleSet{ID: "own.chosen-by-caller", Name: " Work ",
		Action: contract.ActionProxy, Domains: []string{"https://Example.com/x", "example.com"}, IPs: []string{"192.0.2.1"}})
	if err != nil {
		t.Fatal(err)
	}
	if !contract.IsOwnRuleSetID(set.ID) || !strings.HasPrefix(set.ID, "own.work-") || set.Name != "Work" ||
		!slices.Equal(set.Domains, []string{"example.com"}) || !slices.Equal(set.IPs, []string{"192.0.2.1/32"}) {
		t.Fatalf("the core gives the id and normalises: %+v", set)
	}
	info, ok := statusSet(svc, set.ID)
	if !ok || info.Source != RuleSetOwn || info.Count != 2 || !info.Enabled || info.Label != "Work" {
		t.Fatalf("in the status, on: %+v", info)
	}
	if _, err := svc.CreateRuleSet(ctx, contract.OwnRuleSet{Name: "Bad", Action: contract.ActionDirect,
		Domains: []string{"example.com", "not a domain"}}); ruleSetCode(err) != contract.CodeSetDomain {
		t.Fatalf("a bad entry is refused, with its code: %v", err)
	}

	// Switch and route are settings, as for a relay's set.
	next := svc.Settings()
	next.RuleSets[set.ID] = false
	next.RuleSetRoutes = map[string]string{set.ID: "some-route"}
	if err := svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	updated, err := svc.UpdateRuleSet(ctx, set.ID, contract.OwnRuleSet{Name: "Work 2", Action: contract.ActionProxy,
		Domains: []string{"example.org"}})
	if err != nil || updated.ID != set.ID {
		t.Fatalf("%v %+v", err, updated)
	}
	info, _ = statusSet(svc, set.ID)
	if info.Enabled || info.Route != "some-route" || info.Label != "Work 2" || info.Count != 1 {
		t.Fatalf("an edit keeps the switch and the route: %+v", info)
	}
	if _, err := svc.UpdateRuleSet(ctx, "own.missing", updated); !errors.Is(err, ErrRuleSetNotFound) {
		t.Fatalf("an unknown set: %v", err)
	}

	// The settings file holds them: a restarted core has them back.
	again, err := New(Options{StateDir: svc.opts.StateDir, Platform: configgen.Windows, BuildMesh: stubMeshBuild})
	if err != nil {
		t.Fatal(err)
	}
	if got, err := again.OwnRuleSet(set.ID); err != nil || got.Name != "Work 2" || got.Domains[0] != "example.org" {
		t.Fatalf("after a restart: %v %+v", err, got)
	}

	if err := svc.DeleteRuleSet(ctx, set.ID); err != nil {
		t.Fatal(err)
	}
	s := svc.Settings()
	if len(s.OwnRuleSets) != 0 || len(s.RuleSetRoutes) != 0 {
		t.Fatalf("deleted with its switch and route: %+v", s)
	}
	if _, has := s.RuleSets[set.ID]; has {
		t.Fatal("the switch is forgotten too")
	}
	if err := svc.DeleteRuleSet(ctx, set.ID); !errors.Is(err, ErrRuleSetNotFound) {
		t.Fatalf("deleted twice: %v", err)
	}
}

// The number of sets and of all their entries is bounded.
func TestOwnRuleSetCaps(t *testing.T) {
	t.Parallel()
	svc := newSetService(t)
	ctx := context.Background()
	big := make([]string, contract.MaxOwnRuleSetEntries)
	for i := range big {
		big[i] = fmt.Sprintf("h%d.example.com", i)
	}
	for i := range contract.MaxOwnRuleSetsTotal / contract.MaxOwnRuleSetEntries {
		if _, err := svc.CreateRuleSet(ctx, contract.OwnRuleSet{Name: fmt.Sprintf("Big %d", i),
			Action: contract.ActionBlock, Domains: big}); err != nil {
			t.Fatal(err)
		}
	}
	if _, err := svc.CreateRuleSet(ctx, contract.OwnRuleSet{Name: "One more", Action: contract.ActionBlock,
		Domains: []string{"example.org"}}); ruleSetCode(err) != contract.CodeSetTotal {
		t.Fatalf("over the total: %v", err)
	}
	sets := svc.OwnRuleSets()
	// Making one smaller makes room.
	if _, err := svc.UpdateRuleSet(ctx, sets[0].ID, contract.OwnRuleSet{Name: "Small", Action: contract.ActionBlock,
		Domains: []string{"example.org"}}); err != nil {
		t.Fatal(err)
	}
	for _, s := range sets {
		if err := svc.DeleteRuleSet(ctx, s.ID); err != nil {
			t.Fatal(err)
		}
	}
	for i := range contract.MaxOwnRuleSets {
		if _, err := svc.CreateRuleSet(ctx, contract.OwnRuleSet{Name: "S", Action: contract.ActionDirect,
			Domains: []string{fmt.Sprintf("s%d.example.com", i)}}); err != nil {
			t.Fatal(err)
		}
	}
	if _, err := svc.CreateRuleSet(ctx, contract.OwnRuleSet{Name: "S", Action: contract.ActionDirect,
		Domains: []string{"example.org"}}); ruleSetCode(err) != contract.CodeSetLimit {
		t.Fatalf("over the number of sets: %v", err)
	}
}

func setFile(id, name string, domains ...string) contract.RuleSetFile {
	return contract.RuleSetFile{Schema: contract.RuleSetFileSchema, ID: id, Name: name, Action: contract.ActionDirect,
		Domains: domains}
}

// An import adds new sets, replaces own sets with the same id and refuses
// the bad files alone; a dry run says the same without storing anything.
func TestImportRuleSets(t *testing.T) {
	t.Parallel()
	svc := newSetService(t)
	ctx := context.Background()
	existing, err := svc.CreateRuleSet(ctx, contract.OwnRuleSet{Name: "Existing", Action: contract.ActionProxy,
		Domains: []string{"example.com"}})
	if err != nil {
		t.Fatal(err)
	}
	items := []RuleSetImport{
		{File: "existing.nearspan-set.json", Set: setFile(existing.ID, "Existing, new", "example.org")},
		{File: "new.nearspan-set.json", Set: setFile("", "New", "example.net")},
		{File: "bare-id.json", Set: setFile("shared", "Shared", "shared.example.com")},
		{File: "other.json", Set: contract.RuleSetFile{Schema: "something/v2", Name: "X", Action: "direct",
			Domains: []string{"example.com"}}},
		{File: "bad-entry.json", Set: setFile("", "Bad", "example.com", "not a domain")},
		{File: "bad-id.json", Set: setFile("../../x", "Bad id", "example.com")},
		{File: "empty.json", Set: setFile("", "Empty")},
		{File: "apps.json", Set: contract.RuleSetFile{Schema: contract.RuleSetFileSchema, Name: "Apps",
			Action: contract.ActionDirect, Apps: []string{"com.example.bank", "com.example.*", "Example.exe"}}},
		{File: "bad-app.json", Set: contract.RuleSetFile{Schema: contract.RuleSetFileSchema, Name: "Bad app",
			Action: contract.ActionDirect, Apps: []string{"com.example.bank", "not an app"}}},
		{File: "again.json", Set: setFile("shared", "Shared again", "example.com")},
	}
	before, _ := json.Marshal(svc.Settings())
	dry, err := svc.ImportRuleSets(ctx, items, true)
	if err != nil {
		t.Fatal(err)
	}
	if after, _ := json.Marshal(svc.Settings()); string(after) != string(before) {
		t.Fatal("a dry run stores nothing")
	}
	report, err := svc.ImportRuleSets(ctx, items, false)
	if err != nil {
		t.Fatal(err)
	}
	for _, r := range []ImportReport{dry, report} {
		if len(r.Added) != 3 || len(r.Updated) != 1 || len(r.Rejected) != 6 {
			t.Fatalf("3 added, 1 updated, 6 refused: %+v", r)
		}
	}
	if u := report.Updated[0]; u.ID != existing.ID || u.Name != "Existing, new" || u.File != "existing.nearspan-set.json" {
		t.Fatalf("updated: %+v", u)
	}
	if a := report.Added[1]; a.ID != "own.shared" || a.File != "bare-id.json" {
		t.Fatalf("a bare id becomes an own id: %+v", a)
	}
	codes := map[string]string{}
	for _, r := range report.Rejected {
		codes[r.File] = r.Code
	}
	want := map[string]string{"other.json": contract.CodeSetSchema, "bad-entry.json": contract.CodeSetDomain,
		"bad-id.json": contract.CodeSetID, "empty.json": contract.CodeSetEmpty, "again.json": contract.CodeSetDuplicate,
		"bad-app.json": contract.CodeSetApp}
	for file, code := range want {
		if codes[file] != code {
			t.Errorf("%s: %q, want %q", file, codes[file], code)
		}
	}
	if report.Rejected[1].Entry != "not a domain" {
		t.Fatalf("the entry at fault is named: %+v", report.Rejected[1])
	}
	sets := svc.OwnRuleSets()
	if apps := sets[3].Apps; len(apps) != 3 || apps[1] != "com.example.*" {
		t.Fatalf("a file's apps are imported: %+v", sets[3])
	}
	if info, ok := statusSet(svc, sets[3].ID); !ok || info.Count != 3 {
		t.Fatalf("the status counts a set's apps: %+v", info)
	}
	if len(sets) != 4 || sets[0].ID != existing.ID || sets[0].Domains[0] != "example.org" ||
		sets[0].Action != contract.ActionDirect {
		t.Fatalf("the existing set is replaced in place: %+v", sets)
	}

	// The same file again updates instead of adding a copy.
	report, err = svc.ImportRuleSets(ctx, items[2:3], false)
	if err != nil || len(report.Added) != 0 || len(report.Updated) != 1 || len(svc.OwnRuleSets()) != 4 {
		t.Fatalf("re-import: %+v %v", report, err)
	}
	// Nothing valid: nothing written.
	stat, _ := os.Stat(svc.path(localFile))
	report, err = svc.ImportRuleSets(ctx, items[3:4], false)
	if err != nil || len(report.Rejected) != 1 {
		t.Fatalf("%+v %v", report, err)
	}
	if again, _ := os.Stat(svc.path(localFile)); !again.ModTime().Equal(stat.ModTime()) {
		t.Fatal("a refused import writes nothing")
	}
}

// An own set never takes the place of a relay's set: a file whose id is a
// relay set's id becomes an own set beside it, and copying a relay's set
// makes a new own set.
func TestOwnSetsBesideRelaySets(t *testing.T) {
	t.Parallel()
	svc := newSetService(t)
	ctx := context.Background()
	cfg := `{"schema": "proanima.client-config/v1", "revision": "r1", "issued_at": "2026-12-01T00:00:00Z",
		"device": {"id": "dev_1", "name": "pc"},
		"routes": [{"id": "main", "label": "Main", "outbound": {"type": "vless"}}],
		"probe": {"targets": ["https://probe.example.com/"]},
		"rule_sets": [{"id": "media", "label": "Media", "action": "proxy", "default_enabled": false,
			"domain_suffixes": ["example", "media.example.com"], "ip_cidrs": ["198.51.100.0/24"]}],
		"mesh": {"control_url": "https://hs.example.net", "base_domain": "pa.internal"},
		"dns": {"remote": "1.1.1.1", "direct": "192.0.2.53"}}`
	if err := svc.ImportServerConfig([]byte(cfg), ""); err != nil {
		t.Fatal(err)
	}
	report, err := svc.ImportRuleSets(ctx, []RuleSetImport{{File: "media.json", Set: setFile("media", "Mine", "example.org")}}, false)
	if err != nil || len(report.Added) != 1 || report.Added[0].ID != "own.media" {
		t.Fatalf("%+v %v", report, err)
	}
	next := svc.Settings()
	next.RuleSets["media"] = true
	next.RuleSets["own.media"] = false
	if err := svc.UpdateSettings(ctx, next); err != nil {
		t.Fatal(err)
	}
	relay, _ := statusSet(svc, "media")
	own, _ := statusSet(svc, "own.media")
	if relay.Source != RuleSetRelay || !relay.Enabled || relay.Count != 3 || own.Source != RuleSetOwn || own.Enabled {
		t.Fatalf("two sets, each with its own switch: %+v %+v", relay, own)
	}
	if st := svc.Status(); st.RuleSets[0].ID != "own.media" || st.RuleSets[1].ID != "media" {
		t.Fatalf("own sets first: %+v", st.RuleSets)
	}
	if _, err := svc.OwnRuleSet("media"); !errors.Is(err, ErrRuleSetNotFound) {
		t.Fatalf("a relay's set is not an own set: %v", err)
	}
	if err := svc.DeleteRuleSet(ctx, "media"); !errors.Is(err, ErrRuleSetNotFound) {
		t.Fatalf("nor can it be deleted: %v", err)
	}

	cp, err := svc.CopyRuleSet(ctx, "media")
	if err != nil {
		t.Fatal(err)
	}
	if cp.ID == "own.media" || !strings.HasPrefix(cp.ID, "own.media-") || cp.Name != "Media" ||
		cp.Action != contract.ActionProxy || !slices.Equal(cp.Domains, []string{"example", "media.example.com"}) ||
		!slices.Equal(cp.IPs, []string{"198.51.100.0/24"}) {
		t.Fatalf("a copy: %+v", cp)
	}
	if _, err := svc.CopyRuleSet(ctx, "own.media"); ruleSetCode(err) != contract.CodeSetNotRelay {
		t.Fatalf("only a relay's set is copied: %v", err)
	}
	if len(svc.OwnRuleSets()) != 2 {
		t.Fatal("the copy is added")
	}
	if _, has := svc.Settings().RuleSets["media"]; !has {
		t.Fatal("the relay's set keeps its switch")
	}
}
