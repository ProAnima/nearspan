package service

import (
	"context"
	"log"
	"slices"
	"sync"
	"time"

	"github.com/ProAnima/nearspan/core/configgen"
	"github.com/ProAnima/nearspan/core/contract"
	"github.com/ProAnima/nearspan/core/engine"
	"github.com/ProAnima/nearspan/core/failover"
)

// Rules that send traffic to a group of routes (contract.LocalRule.Group,
// LocalSettings.RuleSetGroups): configgen gives each such group a selector
// of its own, and a failover controller of its own moves it between the
// group's routes, as the VPN's controller moves "proxy". Controllers that
// probe a route at the same time share one probe (engine.Probe).

// groupLoop is the failover controller of one group's selector.
type groupLoop struct {
	ctrl *failover.Controller
	wake chan struct{}
}

// GroupState is where the traffic of rules to a group goes.
type GroupState struct {
	ID     string        `json:"id"`
	Mode   failover.Mode `json:"mode"`
	Active string        `json:"active,omitempty"`
}

// startGroupLoops makes the controllers of the groups the engine has a
// selector for and runs them until ctx ends; wg counts them. Caller holds
// no lock.
func (s *Service) startGroupLoops(ctx context.Context, eng *engine.Engine, wg *sync.WaitGroup) map[string]*groupLoop {
	s.mu.Lock()
	local, eff := s.local.Clone(), s.effLocked()
	s.mu.Unlock()
	loops := map[string]*groupLoop{}
	for _, id := range local.UsedGroups() {
		tag := configgen.GroupTag(id)
		if !eng.HasSelector(tag) {
			continue
		}
		known := local.GroupLadder(eff, id)
		ctrl, err := failover.New(known, s.opts.Policy, eng, eng.Switcher(tag), failover.Options{
			OnEvent: func(e failover.Event) {
				if e.Kind == failover.EventSwitched || e.Kind == failover.EventAllDown {
					log.Printf("service: group %s: %s %s -> %s (%s)", id, e.Kind, e.From, e.To, e.Reason)
				}
			},
		})
		if err != nil {
			log.Printf("service: group %s runs without failover: %v", id, err)
			continue
		}
		l := &groupLoop{ctrl: ctrl, wake: make(chan struct{}, 1)}
		loops[id] = l
		wg.Add(1)
		go func() {
			defer wg.Done()
			s.groupLoop(ctx, l)
		}()
	}
	return loops
}

// groupLoop drives one group's controller, like loop drives the VPN's.
func (s *Service) groupLoop(ctx context.Context, l *groupLoop) {
	for {
		next := l.ctrl.Next()
		wait := next.Sub(s.opts.Now())
		if next.IsZero() || wait < 0 {
			wait = 0
		}
		timer := time.NewTimer(wait)
		select {
		case <-ctx.Done():
			timer.Stop()
			return
		case <-l.wake:
			timer.Stop()
		case <-timer.C:
		}
		s.guard("group failover", func() { l.ctrl.Act(ctx, s.opts.Now()) })
	}
}

// groupLoopsNow are the running group controllers.
func (s *Service) groupLoopsNow() map[string]*groupLoop {
	s.mu.Lock()
	defer s.mu.Unlock()
	return s.groups
}

// pokeGroups wakes the group controllers (a new ladder, a new network).
func pokeGroups(loops map[string]*groupLoop) {
	for _, l := range loops {
		select {
		case l.wake <- struct{}{}:
		default:
		}
	}
}

// applyGroupLadders gives the running group controllers the order local
// makes (a group reordered: the config stays the same, see configgen).
func (s *Service) applyGroupLadders(local contract.LocalSettings, eff *contract.ServerConfig) {
	loops := s.groupLoopsNow()
	for id, l := range loops {
		if local.Group(id) == nil {
			continue
		}
		if err := l.ctrl.SetLadder(controllerLadder(l.ctrl, local.GroupLadder(eff, id))); err != nil {
			log.Printf("service: group %s keeps its order: %v", id, err)
		}
	}
	pokeGroups(loops)
}

// groupLaddersChange reports whether the ladder of a group that rules use
// changes between two settings.
func groupLaddersChange(prevEff, nextEff *contract.ServerConfig, prev, next contract.LocalSettings) bool {
	for _, id := range next.UsedGroups() {
		if !slices.Equal(prev.GroupLadder(prevEff, id), next.GroupLadder(nextEff, id)) {
			return true
		}
	}
	return false
}

// groupStates is the state of each group controller, in the order of the
// groups. Caller holds s.mu.
func (s *Service) groupStatesLocked() []GroupState {
	var out []GroupState
	for _, g := range s.local.RouteGroups {
		if l := s.groups[g.ID]; l != nil {
			snap := l.ctrl.Snapshot()
			out = append(out, GroupState{ID: g.ID, Mode: snap.Mode, Active: snap.Active})
		}
	}
	return out
}
