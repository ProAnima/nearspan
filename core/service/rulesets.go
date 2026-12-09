package service

import (
	"context"
	"errors"
	"slices"
	"strings"
	"unicode/utf8"

	"github.com/ProAnima/nearspan/core/contract"
)

// The user's own rule sets (contract.OwnRuleSet): made, changed, removed and
// imported here, stored with the local settings. Everything that comes in
// is checked by contract.NormalizeOwnRuleSet; the app's checks only help
// the user type. The core never reads or writes the user's files: the app
// reads them and sends what they hold.

// ErrRuleSetNotFound: no own set has that id.
var ErrRuleSetNotFound error = &contract.RuleSetError{Code: contract.CodeSetNotFound}

// errRelaySetNotFound: no relay set has that id (to copy).
var errRelaySetNotFound error = &contract.RuleSetError{Code: contract.CodeSetNotRelay}

// OwnRuleSets returns the user's own sets in their order, with their entries.
func (s *Service) OwnRuleSets() []contract.OwnRuleSet {
	s.mu.Lock()
	defer s.mu.Unlock()
	sets := s.local.Clone().OwnRuleSets
	if sets == nil {
		sets = []contract.OwnRuleSet{}
	}
	return sets
}

// OwnRuleSet returns one own set with its entries.
func (s *Service) OwnRuleSet(id string) (contract.OwnRuleSet, error) {
	s.mu.Lock()
	defer s.mu.Unlock()
	set, ok := s.local.OwnRuleSet(id)
	if !ok {
		return contract.OwnRuleSet{}, ErrRuleSetNotFound
	}
	set.Domains, set.IPs, set.Apps = slices.Clone(set.Domains), slices.Clone(set.IPs), slices.Clone(set.Apps)
	return set, nil
}

// CreateRuleSet adds an own set at the end of the list (the id in is
// ignored: the core gives the set one) and returns it as stored.
func (s *Service) CreateRuleSet(ctx context.Context, in contract.OwnRuleSet) (contract.OwnRuleSet, error) {
	set, err := contract.NormalizeOwnRuleSet(in)
	if err != nil {
		return contract.OwnRuleSet{}, err
	}
	err = s.editSettings(ctx, func(next *contract.LocalSettings) error {
		set.ID = newSetID(next, set.Name)
		return putOwnSet(next, set)
	})
	return set, err
}

// UpdateRuleSet replaces an own set's name, action and entries; it keeps its
// id, its place in the list, its switch and its route.
func (s *Service) UpdateRuleSet(ctx context.Context, id string, in contract.OwnRuleSet) (contract.OwnRuleSet, error) {
	set, err := contract.NormalizeOwnRuleSet(in)
	if err != nil {
		return contract.OwnRuleSet{}, err
	}
	set.ID = id
	err = s.editSettings(ctx, func(next *contract.LocalSettings) error {
		if _, ok := next.OwnRuleSet(id); !ok {
			return ErrRuleSetNotFound
		}
		return putOwnSet(next, set)
	})
	return set, err
}

// DeleteRuleSet removes an own set, its switch and its route.
func (s *Service) DeleteRuleSet(ctx context.Context, id string) error {
	return s.editSettings(ctx, func(next *contract.LocalSettings) error {
		i := slices.IndexFunc(next.OwnRuleSets, func(o contract.OwnRuleSet) bool { return o.ID == id })
		if i < 0 {
			return ErrRuleSetNotFound
		}
		next.OwnRuleSets = slices.Delete(next.OwnRuleSets, i, i+1)
		delete(next.RuleSets, id)
		delete(next.RuleSetRoutes, id)
		return nil
	})
}

// CopyRuleSet makes an own set of a relay's set (which cannot be changed):
// its name, action and entries, under a new id. The relay's set stays.
func (s *Service) CopyRuleSet(ctx context.Context, relayID string) (contract.OwnRuleSet, error) {
	var set contract.OwnRuleSet
	err := s.editSettings(ctx, func(next *contract.LocalSettings) error {
		relay := s.relayLocked()
		if relay == nil {
			return errRelaySetNotFound
		}
		i := slices.IndexFunc(relay.RuleSets, func(r contract.RuleSet) bool { return r.ID == relayID })
		if i < 0 {
			return errRelaySetNotFound
		}
		src := relay.RuleSets[i]
		name := strings.TrimSpace(src.Label)
		if name == "" {
			name = src.ID
		}
		if utf8.RuneCountInString(name) > contract.MaxOwnRuleSetName {
			name = strings.TrimSpace(string([]rune(name)[:contract.MaxOwnRuleSetName]))
		}
		var err error
		set, err = contract.NormalizeOwnRuleSet(contract.OwnRuleSet{Name: name, Action: src.Action,
			Domains: src.DomainSuffixes, IPs: src.IPCIDRs, Apps: src.Apps})
		if err != nil {
			return err
		}
		set.ID = newSetID(next, set.Name)
		return putOwnSet(next, set)
	})
	return set, err
}

// RuleSetImport is one file the app read: its name (for the report only,
// the core never opens it) and what it holds.
type RuleSetImport struct {
	File string               `json:"file"`
	Set  contract.RuleSetFile `json:"set"`
}

// ImportedSet is a set an import added or updated.
type ImportedSet struct {
	File string `json:"file"`
	ID   string `json:"id"`
	Name string `json:"name"`
}

// RejectedSet is a file an import refused, and why (a RuleSetError code).
type RejectedSet struct {
	File  string `json:"file"`
	Code  string `json:"code"`
	Entry string `json:"entry,omitempty"`
	Error string `json:"error"`
}

// ImportReport says what came of an import, file by file.
type ImportReport struct {
	Added    []ImportedSet `json:"added"`
	Updated  []ImportedSet `json:"updated"`
	Rejected []RejectedSet `json:"rejected"`
}

// ImportRuleSets takes the sets of several files in one go: a file whose id
// is an own set's replaces that set, any other is added; a file that is
// not valid, or would break a limit, is refused alone. dryRun reports
// without storing anything, so the app can ask before sets are replaced.
func (s *Service) ImportRuleSets(ctx context.Context, items []RuleSetImport, dryRun bool) (ImportReport, error) {
	var report ImportReport
	if dryRun {
		s.mu.Lock()
		next := s.local.Clone()
		s.mu.Unlock()
		return importSets(&next, items), nil
	}
	err := s.editSettings(ctx, func(next *contract.LocalSettings) error {
		report = importSets(next, items)
		if len(report.Added)+len(report.Updated) == 0 {
			return errUnchanged
		}
		return nil
	})
	return report, err
}

func importSets(next *contract.LocalSettings, items []RuleSetImport) ImportReport {
	report := ImportReport{Added: []ImportedSet{}, Updated: []ImportedSet{}, Rejected: []RejectedSet{}}
	done := map[string]bool{}
	for _, item := range items {
		reject := func(err error) {
			r := RejectedSet{File: item.File, Error: err.Error()}
			var e *contract.RuleSetError
			if errors.As(err, &e) {
				r.Code, r.Entry = e.Code, e.Entry
			}
			report.Rejected = append(report.Rejected, r)
		}
		f := item.Set
		if f.Schema != contract.RuleSetFileSchema {
			reject(&contract.RuleSetError{Code: contract.CodeSetSchema, Detail: f.Schema})
			continue
		}
		id, ok := contract.NormalizeOwnRuleSetID(f.ID)
		if !ok {
			reject(&contract.RuleSetError{Code: contract.CodeSetID, Detail: f.ID})
			continue
		}
		set, err := contract.NormalizeOwnRuleSet(contract.OwnRuleSet{Name: f.Name, Action: f.Action, Domains: f.Domains,
			IPs: f.IPs, Apps: f.Apps})
		if err != nil {
			reject(err)
			continue
		}
		if id != "" && done[id] {
			reject(&contract.RuleSetError{Code: contract.CodeSetDuplicate, Detail: id})
			continue
		}
		_, exists := next.OwnRuleSet(id)
		if id == "" {
			id = newSetID(next, set.Name)
		}
		set.ID = id
		if err := putOwnSet(next, set); err != nil {
			reject(err)
			continue
		}
		done[id] = true
		entry := ImportedSet{File: item.File, ID: id, Name: set.Name}
		if exists {
			report.Updated = append(report.Updated, entry)
		} else {
			report.Added = append(report.Added, entry)
		}
	}
	return report
}

// putOwnSet stores set in next: in place of the set with its id, or at the
// end; refused if it breaks a limit.
func putOwnSet(next *contract.LocalSettings, set contract.OwnRuleSet) error {
	sets := slices.Clone(next.OwnRuleSets)
	if i := slices.IndexFunc(sets, func(o contract.OwnRuleSet) bool { return o.ID == set.ID }); i >= 0 {
		sets[i] = set
	} else {
		sets = append(sets, set)
	}
	if err := contract.CheckOwnRuleSetLimits(sets); err != nil {
		return err
	}
	next.OwnRuleSets = sets
	return nil
}

func newSetID(next *contract.LocalSettings, name string) string {
	return contract.NewOwnRuleSetID(name, func(id string) bool {
		_, taken := next.OwnRuleSet(id)
		_, switched := next.RuleSets[id]
		_, routed := next.RuleSetRoutes[id]
		return taken || switched || routed
	})
}
