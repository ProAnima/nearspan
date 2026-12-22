# Contract `proanima.client-config/v1`

What the panel returns to the client from `GET /client/v1/config` and what the client stores locally. The source of truth in code is `core/contract`. Changes must be compatible; an incompatible change is a new schema version.

## Server config

```json
{
  "schema": "proanima.client-config/v1",
  "revision": "2026-11-26T10:00:00Z#3",
  "issued_at": "2026-11-26T10:00:00Z",
  "device": { "id": "dev_7KQ4", "name": "home-pc" },
  "routes": [
    {
      "id": "vless-main",
      "label": "VLESS · Main server",
      "outbound": { "type": "vless", "server": "203.0.113.10", "server_port": 2053, "...": "..." }
    },
    { "id": "vless-ingress", "label": "VLESS · Via ingress", "outbound": { "type": "vless", "...": "..." } },
    { "id": "hy2-main", "label": "Hysteria2 · Main server", "outbound": { "type": "hysteria2", "...": "..." } },
    { "id": "trojan-main", "label": "Trojan · Main server", "outbound": { "type": "trojan", "...": "..." } }
  ],
  "probe": {
    "targets": ["https://www.gstatic.com/generate_204", "https://cp.cloudflare.com/generate_204"]
  },
  "rule_sets": [
    {
      "id": "partner-sites",
      "label": "Partner sites",
      "action": "direct",
      "default_enabled": true,
      "domain_suffixes": ["example.com", "partner.example.org"],
      "ip_cidrs": ["192.0.2.0/24"]
    }
  ],
  "mesh": {
    "control_url": "https://hs.example.net",
    "base_domain": "pa.internal"
  },
  "dns": {
    "remote": "1.1.1.1",
    "direct": "8.8.8.8"
  },
  "panel": {
    "mirrors": ["https://mirror.example.com"],
    "ingress": ["203.0.113.7:443", "[2001:db8::7]:443"]
  }
}
```

Rules:

- `routes` is a **priority ladder**: the first element is the primary route. `id` matches `[a-z0-9-]{1,32}` and is unique. `outbound` is a sing-box object without `tag`; `vless`, `trojan` and `hysteria2` are allowed. The client sets `tag = id`. Labels are shown as they are; the panel picks their language.
- `probe.targets`: 1–4 HTTPS URLs for checking routes; a route passes if any of them answers. The controller's thresholds (a check every 15 s, every 5 s after a failed one, 3 failures, 2 min before returning) live in the client; the server does not set them in v1.
- `rule_sets[].action` is `direct`, `proxy` or `block`. `rule_sets[].id` matches `[a-z0-9-]{1,32}`: it never holds a dot, so it never clashes with an own set's id (`own.…`, below). The app has no rule sets of its own: every set a device has comes from its relay here or was made (or imported) on the device. The relay's sets are in precedence order: the first set that matches decides, after the user's own rules and sets.
- `rule_sets[].apps` (optional): programs (`Example.exe`, matched on Windows) and Android packages (`com.example.app`, or `com.example.*` for a prefix), checked like the apps of an own set (`rule-set-v1.md`). The panel sends it only to a client that names `rule-set-apps` in `X-Nearspan-Features`; a set whose entries are all apps is left out for other clients. On Android the apps of a direct set are left out of the VPN interface, and the apps of a set ahead of it with another action stay in.
- `device.kind` is `"server"` for a device that joined with a server key. The panel sends it only to a client that names `server-mode` in `X-Nearspan-Features`, which only a server install does ([server.md](../server.md)). A client that gets it becomes a server install, the private network only, and stays one; a phone refuses such a config. No config turns the mode off: neither a missing field nor another value does, and a value the client does not know changes nothing.
- `mesh.auth_key` comes only in the response to a device enrollment and is not stored in this config.
- `dns.remote` is resolved through the active route, `dns.direct` directly (for exceptions and service names; see the spike finding about DNS next to another VPN). Both are IP addresses of DNS-over-HTTPS resolvers. A device without a relay uses `1.1.1.1` and `8.8.8.8` (Google Public DNS passes on the device's network, so a site sent direct gets nearby servers); the system's own resolver is not used, as the core cannot read it on Android and next to another VPN it may be out of reach.
- A relay's set has no apps in v1; only own sets do (`rule-set-v1.md`).
- `route_reports` (optional), `{"interval_s": 900}`: the panel asks for route reports in windows of that many seconds (300–3600), see `nearspan-relay/docs/route-reports.md`. Without it nothing is collected or sent. The client reads this object leniently: an unknown field in it is ignored, and an interval that is not a whole number in range means no reports, never an unusable config. The panel sends the field only to a client that names the feature in the request header `X-Nearspan-Features: route-reports`: earlier clients refuse a config with a field they do not know.
- `panel` (optional): other ways to reach the panel, see "Panel endpoints" in `nearspan-relay/docs/client-api.md`. The panel sends it only to a client that names `panel-endpoints` in `X-Nearspan-Features` (this client sends `route-reports,panel-endpoints,rule-set-apps`). Either key may be missing; at most 8 entries each are used.
  - `mirrors`: https base URLs (`https://host[:port]`, no user name, path, query or fragment) that serve the same panel. The client tries them in order after the address the device enrolled with, when that address does not answer (network failures and 5xx only; a POST that reached a panel is never repeated on a mirror).
  - `ingress`: TCP forwarders, `host:port` or `[IPv6]:port`, to the panel's host. When a host of the panel (the enrolled address or a mirror, on its own port) cannot be reached directly, or its TLS handshake stalls, the client connects through a forwarder and does TLS through it with the panel's own host name: the server name and the certificate check always name the panel's host, never the forwarder. Nothing else the client connects to goes through an ingress. `NEARSPAN_INGRESS` (comma-separated `host:port`) overrides the list for development.
  - Read leniently, like `route_reports`: unknown keys inside are ignored, entries that are not valid (and repeats) are dropped, a value that is not an object means no endpoints; it never makes the config unusable.
  - The client keeps the endpoints with the device identity (`device.json` in the state folder, next to the enrolled address), so a restart can reach a panel whose own address is blocked. Every config the panel sends replaces them; a config without `panel` clears them.

## Enrollment

The app has no built-in relay. To enroll, a person enters the relay's **server address** (a domain, `host:port` or an https base URL) and a **connection key** (`ABCD-EFGH`, one-time, 10 minutes). A link from the panel fills both: `nearspan://enroll?server=relay.example.com&code=ABCD-EFGH&via=203.0.113.7:443`; so do `https://relay.example.com/?code=ABCD-EFGH` and the older form `ABCD-EFGH@relay.example.com`.

The app passes them to the core's local API:

```
POST /v1/enroll  {"server": "relay.example.com", "code": "ABCD-EFGH", "via": ["203.0.113.7:443"], "name": ""}
```

- `server` (required) is a host with an optional port (`relay.example.com`, `relay.example.com:8443`, `203.0.113.10`, `[2001:db8::10]:8443`), with or without `https://` in front and slashes at the end, and nothing else (no user name, path, query or fragment). The host is a dotted name, an IP address or `localhost`, the same rule as `mirrors` and `ingress`: a one-word name (`relay`) is refused. It is normalised to `https://host[:port]`, lower-cased; plain `http://` is accepted only for loopback (development). Errors: `server_required`, `invalid_server` (400).
- `code` (required) is the bare key; the core sends it to `POST /client/v1/enroll` of that server. Errors: `code_required` (400), `invalid_code` (400: the key did not work on that server), `panel_unavailable` (503: the server could not be reached).
- `via` (optional, at most 8, each `host:port` or `[IPv6]:port` with a host as above, so not `ingress:443`; error `invalid_via`) are the link's ingress addresses, used for this enrollment only: the config that comes back names the panel's own endpoints (above).
- The app applies the same two rules before it asks the core: it refuses a server address the core would refuse, and drops the via addresses of a link that the core would refuse. Both sides are tested on the same examples, `core/contract/testdata/addresses.json`.
- `POST /v1/enroll-codes` returns the panel's answer for adding another device: `{"code", "expires_at", "display", "server", "link"}`. An older panel sends only `code` and `expires_at`; the app then shows its own enrolled address and builds the link the same way.

### Opening a link

The app registers the `nearspan` scheme (host `enroll`), so opening a link from the panel opens the app:

- Android: an intent filter on the main activity; the link reaches the app at a cold start and while it runs.
- Windows: the installer registers the URL protocol (`HKLM\Software\Classes\nearspan`, `packaging/windows/setup.toml`) with `"nearspan.exe" "%1"`. When the app is already running, the second start hands the link to its window (`WM_COPYDATA`) and brings it forward instead of opening another copy.
- Linux and iOS come later and register the same scheme.

A link is untrusted input. The app reads only `nearspan://enroll` with exactly one `server` and one `code` that pass the rules above, ignores other parameters, drops via addresses that are not valid, and follows no other scheme. On a device that is not enrolled (or was revoked) the link fills the server, the key and the via addresses on the connect step; nothing is sent until the person presses Connect. On a device already added to a relay the app only says so, naming that relay's server, and changes nothing.

## Local client settings

Stored only on the device; the server never sees them:

```json
{
  "rules": [
    { "kind": "domain", "value": "office.example.org", "action": "direct" },
    { "kind": "app", "value": "steam.exe", "action": "direct" },
    { "kind": "ip", "value": "192.168.0.0/16", "action": "direct" }
  ],
  "rule_sets": { "partner-sites": true, "shops": false, "own.work-3f9a2c": true },
  "own_rule_sets": [
    {
      "id": "own.work-3f9a2c", "name": "Work", "action": "direct",
      "domains": ["example.com"], "ips": ["192.0.2.0/24"], "apps": ["com.example.bank", "Example.exe"]
    }
  ],
  "pinned_route": "",
  "kill_switch": true
}
```

- Order of application: **own rules → enabled own rule sets (in their order) → enabled relay rule sets (in the relay's order) → private networks direct → the active route**. The first that matches decides: a single rule wins over every set, and an own set wins over the relay's.
- `own_rule_sets`: the user's own sets, made, changed, imported and exported in the app (file format and API: `rule-set-v1.md`). They stay on the device and are never sent to the relay. Each id is `own.` and a slug the core gives (`own.work-3f9a2c`); at most 200 sets, 5000 entries in one and 50 000 in all. An own set is on unless `rule_sets` turns it off, and takes a route through `rule_set_routes`, like a relay's set. `GET /v1/settings` leaves this list out and `PUT /v1/settings` keeps it; it changes only through `/v1/rule-sets`.
- `kind: app` is the process name on Windows (`steam.exe`) and the package name on Android (`com.example.game`).
- Android leaves out of the VPN interface (so they do not see a VPN at all) the apps of "direct" app rules and of enabled "direct" sets, and nothing else: there is no built-in list of apps. A set's app may be a prefix, `com.example.*` (every package under `com.example.`). The core passes the list in the order rules apply, with `!` before an app that a rule ahead of it keeps in the VPN; the app takes the first entry that names a package.
- An empty `pinned_route` means automatic switching; otherwise the route is pinned by hand.

### A route of its own for chosen traffic

Some services refuse the addresses of hosting providers, which is what a VPN server has (Google's Gemini, AI Studio and Antigravity do), and work through a proxy with a home or mobile address. Such a proxy is added like any own route (`http://`, `https://`, `socks5://`, or the way sellers write it: `host:port:user:pass`) and given the traffic that needs it:

```json
{
  "rules": [
    { "kind": "domain", "value": "ai.example.com", "action": "proxy", "route": "u-00000000b1" },
    { "kind": "app", "value": "Antigravity.exe", "action": "proxy", "route": "u-00000000b1" }
  ],
  "rule_sets": { "own.ai-tools-7c1d2e": true },
  "rule_set_routes": { "own.ai-tools-7c1d2e": "u-00000000b1" },
  "extra_routes": [
    { "id": "u-00000000b1", "label": "US home", "services": true, "direct": false }
  ]
}
```

- `rules[].route` (with `action: proxy`) and `rule_set_routes` (for a `proxy` rule set) name one route, by id: the relay's or an own one. That traffic goes to this route only and never falls back to another: if the route is down, the site does not open rather than open from the wrong address. A route that no longer exists leaves the rule an ordinary `proxy` one (stored settings never stop the VPN from starting). `PUT /v1/settings` takes a set off its route with `"rule_set_routes": {"own.ai-tools-7c1d2e": ""}`. The route's dialog in the app lists every `proxy` set, own and the relay's, with a switch that sends it through that route.
- `extra_routes[].services` keeps an own route **out of the failover ladder**: it carries only what names it. A plain proxy (HTTP, SOCKS) is added this way when there is another route to connect through, so a proxy paid for by the gigabyte never ends up carrying everything; with nothing else to connect through it is an ordinary route. `PUT /v1/routes/custom/{id}` changes this.
- A `services` route is reached **through the VPN's own route** (sing-box `detour`): a plain proxy speaks in the clear, and the way to it may be blocked. The VPN's server resolves its name. `direct: true` reaches it straight from the device; a route on this computer or the local network always is.
- For a plain proxy UDP is refused at once (QUIC falls back to TCP): an HTTP proxy carries none, a SOCKS one only where its seller allows it.
- For a service such as Google's, make an own `proxy` set of its sign-in and API hosts (or copy one the relay offers) and give it the route, so that signing in and calling the API come from one address.
- `POST /v1/routes/exit {"id"}` asks, through the running VPN, where a route's traffic comes out: `{"ip", "country", "latency_ms"}`.
- No route changes what an account is registered as: Google also checks the account's country.
- `server_reports` (absent: on): route reports go to the relay that issued the config (ProAnima Brand shared setting `server_reports`). `false` stops them at once and deletes the queue of reports not yet sent.
- `kill_switch`: while the VPN is wanted but down (a failed start, a restart, every route down), traffic does not leave outside it. Off: during an outage of every route, traffic goes direct until a route answers.
