# Route groups: design

Status: the core is built (13 December 2026, branch feat/route-groups);
the app and the MCP tools are next. Builds on the merged branches
(feat/dialogs-routes-killswitch + MCP + comfort + Apple).

## What the user asked for

- The home screen shows routes by group (a country, say), not as one list.
- If the Polish route fails, the VPN moves to the Polish reserve in the same
  group, if there is one.
- Switching rules and priorities are easy to set: the order of the groups,
  the order of routes inside a group, what happens when a whole group is down.
- Decisions taken (13 Dec): when a whole group is down the default is "go to
  the next group" (per group: "wait for this group"); groups are made by
  country automatically and can be edited; a rule or rule set may send its
  traffic to a group, with failover inside it.

## The idea

A group is an ordering of the ladder. The failover controller already does
everything a group needs: it keeps the highest-priority route that answers,
moves down when it fails and returns up once the higher route is stable again.
So a choice on the home screen becomes a ladder:

| choice            | ladder for the controller                            |
|-------------------|------------------------------------------------------|
| Auto              | all groups in their order, each group's routes        |
| Group G, "next"   | G's routes, then the other groups in their order      |
| Group G, "wait"   | G's routes only                                       |
| Route R (pinned)  | as today: R stays, whatever its health                |

"Return to Poland when it is stable" is the controller's existing return to a
higher rung. "Wait for Poland" is a ladder of Polish routes only: when all of
them fail the controller is in "reconnecting", and the kill switch decides as
today (on: the internet is held; off: traffic goes direct). The UI says so.

## Data (contract.LocalSettings)

```go
type RouteGroup struct {
    ID       string   `json:"id"`                  // "g-" + 10 hex
    Label    string   `json:"label"`               // "Poland"
    Country  string   `json:"country,omitempty"`   // ISO 3166 code when made by country
    Auto     bool     `json:"auto,omitempty"`      // new routes of its country join it
    Routes   []string `json:"routes"`              // route ids, priority order
    WhenDown string   `json:"when_down,omitempty"` // "" (= next group) or "wait"
}

RouteGroups    []RouteGroup      `json:"route_groups,omitempty"`
SelectedGroup  string            `json:"selected_group,omitempty"`  // excludes PinnedRoute
// LocalRule.Group (proxy action only; excludes LocalRule.Route)
RuleSetGroups  map[string]string `json:"rule_set_groups,omitempty"`
RouteCountries map[string]string `json:"route_countries,omitempty"` // route id -> ISO code
```

- A route is in at most one group. Routes in no group form an implicit last
  group "Other" (shown, not stored).
- The ladder order is groups in order, routes in group order, then the others
  in RouteOrder. RouteOrder stays for versions before groups and is written
  from the groups whenever they change.
- Validation: ids unique, at most 32 groups, a route id named once, unknown
  route ids dropped (like ApplyOrder), `when_down` in {"", "wait"},
  SelectedGroup names an existing group, PinnedRoute and SelectedGroup never
  both set. ForgetRoute takes a removed route out of its group; removing a
  group returns its routes to "Other" and clears what names it (selection,
  rules: back to the VPN's own route).

## Core

1. Ladders (contract/groups.go): `LadderIDs` is the full ladder in the
   user's order; `ActiveLadder` the one for the selected group (table above);
   `GroupLadder(id)` the one of a rule to a group.
2. `failover.Controller.SetLadder(ids)` gives the automatic choice another
   order or fewer routes as it runs. The controller keeps every route it was
   made with (any may be pinned) and what it measured of them; the ladder is
   a rank over them. The "proxy" selector keeps every route, so a new order
   never rebuilds sing-box: the service compares configs without the order,
   the selected group and the pin (`withoutChoice`) and hands those to the
   running controller (`applyChoice`).
3. `Service.SelectGroup(id)` like `Pin`: validate, apply to the controller,
   save. `Pin` clears the group and `SelectGroup` clears the pin. API:
   `PUT /v1/routes/group {"group": "g-..."}` ("" = all routes). Status has
   `selected_group`, and each route its `country` and `group`.
4. Rules to a group: configgen adds a selector `group-<id>` per group that a
   rule or rule set names, holding that group's ladder ("next": the group,
   then the rest; "wait": the group only), members sorted so that an order
   inside the group builds the same selector. The service runs a controller
   per such group switching that selector (`engine.Switcher(tag)`); Status
   `groups` says where each goes. Probes are shared while they run:
   `engine.Probe` lets a controller wait on a probe of the route that is
   under way. An outcome that has ended is not reused: a check called early
   by failing connections must see the route as it is now (reuse for 2 s
   made it miss a route that had just died). A change of network or a wake
   from sleep drops the running probes (`ForgetProbes`).
5. Country (contract/country.go): the user's word or the exit check's answer
   (`RouteCountries`, kept by `RouteExit` only for a route whose country is
   otherwise unknown), else the label: a flag, a code ("PL-2", "[DE]"; codes
   that are English words only as the first or last word) or an English or
   Russian name of the country or its main cities. `POST
   /v1/routes/groups/by-country` makes one Auto group per country found, in
   the order of the ladder, and keeps the groups the user made; a group of a
   country there already takes that country's routes in no group. A route
   that appears later (an own route, a subscription refresh) joins the Auto
   group of its country; a route the user took out of a group stays out. Not
   yet: a relay's new routes join only on the next "group by country".

## App

- Home: the route card lists groups. A group header shows the flag, the
  name, the route in use or the best latency, and a mark on the selected
  group. A tap on the header uses the group; a tap on a route pins it (as
  today). The state line says "Poland · reserve 2" or "Poland is down ·
  Germany for now".
- Settings, "Groups and priorities": drag groups, drag routes inside a group
  or onto another group; rename; "If the whole group is down: next group /
  wait for this group"; "Group by country"; a new empty group. The speed test
  of the comfort branch sorts inside a group.
- Exceptions and rule sets: the route picker lists groups first, then routes.
- Every window through showPaDialog; the group editor with UnsavedGuard; copy
  in ru (template), en, es, zh, ja, hi.
- MCP: `list_route_groups`, `select_route_group` (configure tools, never
  connect/disconnect).

## Tests

- contract: validation, ladder building, ForgetRoute/removal of a group,
  RouteOrder kept in step.
- failover: SetLadder keeps state and the active route; a group "next" goes
  to the next group and comes back after RecoverMin; "wait" reconnects inside
  the group only; a pin during SetLadder stands.
- service: SelectGroup survives a restart; a rule to a group fails over
  inside the group while the main VPN stays on another group; the shared
  prober probes a route once for two controllers.
- configgen: group selectors only for groups named by rules.
- app: grouped home list, header tap selects, route tap pins, the "down, for
  now" line, the group editor (drag, when-down, by country), layout sweep in
  6 languages on narrow screens.

## Order of work

1. Core data, ladder, SetLadder, SelectGroup, API, tests.
2. Country detection and "group by country".
3. App: home, group editor, pickers, l10n, tests.
4. Rules to groups: selectors, extra controllers, shared prober, tests.
5. MCP tools; docs (docs/features.md, docs/architecture.md T2).
