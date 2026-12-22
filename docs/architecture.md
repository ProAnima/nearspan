# Nearspan — architecture

Status: design document from 2026-11-25, written before any code. Most of it is implemented in the 0.1.x releases; where the code differs, the code and the package READMEs are current. Anything marked "spike" was a hypothesis to confirm on the test bench before development (results: [spikes/README.md](../spikes/README.md)).

## What we are building

One client that at the same time:

1. **Joins devices into a private network** (like Tailscale): every device has a permanent address and name, and a Windows machine can be reached over RDP without configuring the router or forwarding ports. The connection goes direct, and through the relay's servers when it cannot.
2. **Sends internet traffic through Nearspan Relay** (VLESS/REALITY, Trojan, Hysteria2), **switches to backup routes on its own** when the primary fails, and returns to the primary once it recovers.
3. **Makes exceptions easy to set up**: banks, government services and the like go direct.

## Key requirements

Two requirements matter more than the rest; every version is accepted against them:

- **T1. Connecting computers takes a couple of clicks.** Install the client, enter the relay's server address and a connection key (or paste one link with both), and the computer is in the list. One switch "Allow connections to this PC", one "Connect" button on the other device. No IP addresses, ports, firewall rules or router settings by hand.
- **T2. The VPN is never left without a connection.** If the primary route or profile stops working, after a few failed attempts the client moves to the next backup on its own, and round again until one works. Meanwhile it keeps checking the primary and returns to it as soon as it has stably recovered.

Details: [T1](#t1-easy-connections-between-computers-and-rdp) and [T2](#t2-automatic-route-failover-with-a-return-to-the-primary).

Product requirements every version is also accepted against:

- **T3. A stylish, pleasant interface; connecting without thinking.** See [Design and UX](#design-and-ux).
- **T4. Adding an exception is as simple as it gets**: one field, or one tap straight from the traffic log.
- **T5. The traffic log is informative and clear**: which app goes where, by which path, and why.
- **T6. Languages: the eleven of the ProAnima brand** (Russian, English, German, French, Spanish, Portuguese (Brazil), Chinese (Simplified), Japanese, Korean, Hindi, Arabic; six until 0.5), with no "partial" translations. Arabic runs right to left: paddings and alignments are directional.

## Settled decisions

| Question | Decision | Why |
| --- | --- | --- |
| Audience | Me and my own devices/people | Not commercial; no store publishing needed |
| First-version platforms | Windows + Android | Windows: RDP and the main desktop; Android: the mobile client. iOS/macOS later (needs Apple Developer and a Network Extension) |
| UI | Flutter | One codebase for desktop and mobile |
| Network core | **Upstream sing-box ≥ 1.14** as a Go library | VPN and mesh in one engine, see below |
| Our own logic | **The Go core `nearspan-core`** on top of sing-box | The failover controller, config generation and the UI API are the same on Windows and Android |
| Hiddify code | **Not used** | See "Licences" |
| Mesh control | **Headscale** (our own server instead of the Tailscale cloud) | BSD-3; supports peer relays since v0.29.0 |
| Repository | `nearspan` (this one); the server side in `nearspan-relay` | The client and the infrastructure release independently |
| Visual style | ProAnima Brand: the dark Graphite palette with the Nearspan accent #43D9FF (since 2026-12-09; before, the own "graphite and pastel" theme approved 2026-11-26), screen mockups in Claude (`ProAnima Client — screen mockups`) for the layout | The reference for the Flutter design system |

### What sing-box can do (checked against the docs and releases, 2026-11-25)

- The latest stable release is **v1.14.4** (2026-10-24).
- **Tailscale endpoint** (since 1.12): `control_url` (can point at our own Headscale), `auth_key`, `hostname`, `accept_routes`, `exit_node`, `advertise_routes`, `advertise_tags`.
- `system_interface` (since 1.13): **a real TUN interface for the mesh**. Inbound RDP to the device's address is handled by the normal Windows network stack; no separate `tailscaled` is needed.
- `relay_server_port` (since 1.13): a node can act as a **relay for other nodes** (Tailscale peer relay).
- The endpoint's dial fields affect **only the connection to the control plane**: the link to Headscale can go through our VLESS if it gets blocked.
- **DERP service** (since 1.12): our own DERP server with client verification and STUN.
- Proxy groups: only `selector` (manual choice) and `urltest` (the fastest within a tolerance). **There is no "by priority with a return to the primary" group**, so T2 is implemented by our controller, which drives a `selector`.

### Licences

- **sing-box** is GPLv3-or-later. A client that embeds it is GPL too: if we give the app to someone, we must give them the source as well. For "me and my own people" this is no obstacle.
- **hiddify-core** is GPLv3 with an extra ban on commercial use. **hiddify-app** is GPLv3 with requirements: a public fork on GitHub, releases only through GitHub Actions, a name and interface unlike Hiddify. On top of that, hiddify-core sits on its own sing-box fork at the 1.13 level and lags behind upstream.
- Decided in December 2026: the whole client is GPL-3.0-or-later ([LICENSE](../LICENSE)); the app shows its licence and those of everything it is built from in Settings → About.
- Conclusion: we take upstream sing-box. The official sing-box clients (SFA for Android, the graphical client for Windows) are GPL and can serve as references.

## Overview

```mermaid
flowchart TB
  subgraph Devices["The user's devices"]
    Win["Windows client\nFlutter UI + nearspan-core service"]
    And["Android client\nFlutter UI + VpnService with nearspan-core"]
  end

  subgraph Primary["Primary relay server"]
    Panel["Nearspan Relay panel\n+ client API /client/v1"]
    HS["Headscale\n(control plane, loopback)"]
    DERP1["DERP + STUN"]
    Xray["Xray: VLESS / Trojan"]
    Hy["Hysteria2"]
  end

  subgraph Near["Ingress near the users"]
    Relay["TCP/UDP forwarders\n(routes and the panel)"]
    PR["Peer relay / DERP"]
  end

  Win -- "enrollment, config" --> Panel
  And -- "enrollment, config" --> Panel
  And -. "panel through an ingress\nwhen its address is blocked" .-> Relay
  Panel -- "device keys, tags, ACL" --> HS
  Win -. "mesh: direct (WireGuard/UDP)" .- And
  Win -. "mesh: when direct fails" .- DERP1
  Win -. "mesh: relaying near the users" .- PR
  Win -- "internet: primary and backups" --> Xray
  Win -- "backup through the ingress" --> Relay
  And -- "internet" --> Hy
  Win -- "exceptions: banks etc." --> Internet["Internet, direct"]
```

How many servers a relay has, and where, is the operator's business: the client knows only what the relay's config tells it. Traffic between devices is **end-to-end WireGuard** (Tailscale): DERP and the peer relay see only encrypted packets. **The mesh does not depend on the VPN routes**: the mesh ranges are excluded from the VPN tunnel, so RDP works even when every VPN route is down and the client is cycling through backups.

## T1. Easy connections between computers and RDP

### What the user sees

1. **Add a computer.** Install the client → enter the relay's **server address** and an 8-character **connection key**, or paste a link (or scan a QR code) that carries both. The app has no built-in relay: the address always comes from the person. The key comes from the panel or **from a device that is already connected**: "My devices → Add a device" shows the server address and the key, each with its own copy button, and a link with both (no need to open the panel). The device name is suggested from the computer name and can be changed.
2. **Allow connections to this PC**: one switch. The client itself:
   - checks the Windows edition. **Windows Home does not accept inbound RDP**: the client says so in plain words right away instead of silently not working;
   - turns on Remote Desktop and the TermService service, requires NLA;
   - creates a firewall rule: 3389 TCP/UDP **only** from mesh addresses (`100.64.0.0/10`, `fd7a:115c:a1e0::/48`); the port is closed to the internet and the local network;
   - tags the device `tag:rdp` in Headscale (through the panel), after which the ACL allows RDP to it from your own devices;
   - shows which Windows account to sign in with and warns if it has no password (RDP does not admit accounts without a password).
   Turning the switch off rolls back everything the client turned on.
3. **Connect.** "My devices" → the computer's "Connect" button. The client generates an `.rdp` file (the address is the device's mesh name, clipboard, screen resolution) and starts `mstsc`. The login and password can be saved once in the Windows Credential Manager; after that, signing in is one click.
4. **If it does not connect**: a "Check connection" button walks through the steps and names the actual cause: the device is offline; there is no direct path and traffic is relayed (with latency); remote access is off on the target PC; Windows Home; the port does not answer.

### What the device list shows

The name, online/offline and when it was last seen, the path (**direct** / **via the relay** / **via a relay near the users**) with latency, whether RDP is allowed, and the "Connect" button.

### Limitations we are honest about

- A sleeping or powered-off computer cannot be woken over the internet. An option "Do not sleep while remote access is allowed" is the user's choice.
- Windows Home works only as an RDP client, not as a server.

## T2. Automatic route failover with a return to the primary

### The route ladder

The panel returns routes **ordered by priority**; the routes, their order and their addresses are data the relay's operator edits, not code. A typical ladder:

| Priority | Route | When it helps |
| --- | --- | --- |
| 1 | VLESS/REALITY direct to the primary relay | Primary |
| 2 | VLESS through an ingress near the users | The direct path abroad is blocked |
| 3 | Hysteria2 (UDP) | TCP is cut or badly degraded |
| 4 | Trojan/TLS | UDP is cut |
| 5 | A route through another, independent server | The primary host or provider fails |

The user can pin a route by hand; automatic switching is then off until they return to "Auto".

**Groups of routes.** The user may gather routes into groups (a country, say; "by country" reads the country from the route names) and keep the VPN to one group. The controller then runs on that group's routes in their order and, when none answers, on the next groups in theirs (or only on the group, if it is set to wait for itself), returning as it returns to a primary. A change of the chosen group or of the order hands the running controller its new ladder (`failover.SetLadder`) and keeps what it measured: the tunnel is not restarted. A rule or a rule set sent to a group gets a `selector` of that group in the config and a controller of its own, which shares the probes of the main one (`engine.Probe` runs one probe per route at a time). Details: [route-groups.md](route-groups.md).

**A proxy as a route.** The user's own routes follow the panel's in the ladder, and a device with no relay runs on them alone. One kind is a plain proxy (SOCKS5, HTTP, HTTPS), added and edited as fields in Settings: the core builds the outbound itself, so a password may hold any characters, and an edit keeps the route's id, so rules, the pin and the order keep pointing at it. A proxy is either a rung of the ladder (all traffic, with failover like any route) or kept for chosen services (only the rules that name it). The local API never returns the password: the settings list a proxy's type, host, port, login and whether it has a password.

Such a route may carry TCP only: an HTTP proxy always, a SOCKS5 proxy unless a probe (UDP ASSOCIATE and one small exchange, made when the proxy is added and again by "Check the exit") found UDP working. The config says so to sing-box (`"network": "tcp"` on the SOCKS outbound; an HTTP outbound is TCP by its type), and sing-box then refuses an application's UDP at once while that route is the selected one, so the application falls back to TCP instead of waiting; DNS is unaffected (DoH over TCP through the route). The refusal follows the selector: after a switch to a route that carries UDP, UDP works again and TCP connections are not touched. TCP-only routes are left out of `mesh-path`: the private network's packets are UDP.

One level up is the **profile** (the whole config from the panel). The client keeps the last working config locally: if the panel is unreachable, the VPN keeps running on it. Config updates try the address the device enrolled with, then the panel's mirrors in the order its config names them (`panel.mirrors`), then the already running tunnel. When a host of the panel cannot be reached at all (some networks block the server's own address), the client connects through one of the ingress forwarders the config names (`panel.ingress`) and still does TLS with the panel's own host name, so the certificate is checked as usual and the forwarder sees nothing. These endpoints are kept with the device identity, so a restart uses them; every new config replaces them ([client-config-v1](contracts/client-config-v1.md)).

### How the controller decides

Each route's state: `unknown / up / suspect / down`, with the time of the last check.

**Checking.** A request through a specific route to two independent URLs (success if at least one answers). One HTTP probe is not enough, so real connection errors from sing-box are taken into account too: a wave of connection timeouts triggers an unscheduled check.

**DNS on the device.** A route check fetches its URLs through the route and the server resolves their names there, so it says nothing about the DNS the device's apps use (DNS over HTTPS, through the route or directly, by the config's rules). While the VPN runs, the service also resolves the probe URLs' names through the engine's own DNS router, as an app's query is resolved, past the cache (`engine.CheckDNS`, `service.watchDNS`): 5 s after a start, then every minute, every 15 s after a failure. Two failures in a row set `dns_error` in the status; the app then shows "Sites do not open" instead of "Protected" and the tray its error mark. It switches nothing: a route that answers is not the cause, and another one would not help.

**Certificates.** Every engine trusts the system's roots and, after them, the roots Mozilla includes (the list sing-box carries for its `mozilla` store, `internal/roots`), and so do the core's own HTTPS clients. Windows fetches most roots from Windows Update the first time a certificate needs one; with the VPN on, that fetch needs the VPN's DNS, which needs the root: 1.1.1.1's certificate from SSL.com left such computers without any name through the VPN. On Windows the system verifier is asked first and Mozilla's list only when it fails, so roots a company or the user installed keep working.

**Failure of the active route.** A check every 15 s; once a check has failed, the next ones come 5 s apart. After **3 failures in a row** (≈10–15 s from the first failed check) the route is considered down. A wave of errors makes the check immediate, and a check that fails then counts as two failures: the next one, 5 s later, decides. One lost probe never switches. The wave is four connections through the active route, to at least three different destinations, that ended without a byte coming back within 20 s, while nothing came back over any other connection through that route either: connections that get no answer are normal on a healthy route too (a dead site, a tracker sent to 0.0.0.0), and the good ones are long-lived and say nothing by closing.

**Switching.** The controller checks every route in parallel and activates **the highest-priority route that answered within 5 s**, not the first one that did. It switches as soon as that route is known, when every route above it has failed, without waiting for the routes below it to time out.

**Slow routes.** A route that is not in use is given 10 s to answer, the route in use 5 s. A route that answers after 5 s but within 10 s is up, only slow: the list shows it ready with its latency, not among the routes that do not answer. It is never switched to while another route answers in time, nor returned to while it stays that slow (it would fail the checks of the route in use, and the VPN would go back and forth); when no route answers in time, the slow one carries the traffic instead of the VPN reconnecting. Seen on a home network in Russia: a VLESS Reality route that worked in another client was listed as not answering, because a cold connection through it (TCP with lost SYNs, then the TLS handshake) now and then took 4.5–5.5 s.

**Everything down.** "Reconnecting" mode: cycling through all routes with pauses of 5 → 10 → 20 → 40 → 60 s (then every 60 s), **forever, never giving up**. Every few rounds the client tries to download the config again (the server's address may have changed). With the kill switch on, traffic does not go direct meanwhile; with it off, traffic goes direct until a route answers.

**Return to the primary.** The routes that are not in use are checked in the background every 60 s, in every connected state, so the list never shows a state older than that. The client returns once the primary has passed **3 checks in a row over at least 2 minutes**, each answered within 5 s. New connections then go through the primary; **existing ones (RDP, downloads, calls) live out their lives on the backup**; we do not cut them.

**Flap protection.** If the primary fails again within 5 minutes of a return, the hold time on the backup doubles (2 → 4 → 8 → … up to 30 minutes). After an hour of stable operation the counter resets.

**Network change** (Wi-Fi ↔ mobile, sleep/wake): old observations no longer count; checking starts again from the primary. A change from one interface to another is given 3 s to settle; a network that comes back after there was none is used after 1 s. A wake from sleep (the clock having jumped between two ticks of the supervisor) is not a network change: the active route is checked 2 s later instead of at its next interval, and nothing known is dropped or reselected. A phone in doze wakes many times an hour; each wake costs one probe.

### Where the logic lives

In the Go core `nearspan-core`, next to sing-box: the routes are gathered in a `selector`, and the controller switches it through the sing-box API. It is **a pure state machine with injectable clocks and probes**: every scenario (the primary fails, everything fails, flapping, recovery, a network change) is covered by unit tests without a network. The same core runs in the Windows service and in the Android VpnService.

### What the interface shows

- "Connected · Primary (VLESS)" or "Connected · Backup: Hysteria2 · primary down for 4 min, checking".
- "Reconnecting… attempt 7, next in 40 s".
- A switch log: when, from which route to which, and why.

### Route reports to the relay

The relay's watchdog checks the routes from the server; only the clients see whether they get through from where they are. So the client tells the relay that issued its config what its own checks found. The contract is `nearspan-relay/docs/route-reports.md`; the client side lives in `core/routereport` and `core/service/reports.go`.

- **When.** Only for a relay's config that offers reports (`"route_reports": {"interval_s": 900}`), while the device is enrolled with that relay and the setting `server_reports` (Settings, next to the usage statistics; on by default) is on. A device without a relay (own routes only, its own Headscale or Tailscale, no network) collects nothing. Turning the setting off stops at once and deletes the queue; a config without the offer stops collecting and keeps the queue; leaving the relay deletes it.
- **What.** The failover controller tells an `OnProbe` hook the outcome of every probe it counts (the hook runs under the controller's lock and only touches memory). The aggregator sums them in windows aligned to multiples of `interval_s` in UTC: per route the probes, how many answered and failed, the median and the largest latency of the answered ones, the seconds it was the route in use, and the failures by class (`timeout`, `refused`, `reset`, `tls`, `dns`, `other`, from the error's types first and its text only then); per window the seconds connected (the engine running, the time spent reconnecting included), the seconds every route was down, the switches and the network changes. The device's own routes are one anonymous bucket, `custom`. A window that saw no connected second is dropped. No address, name, error text or traffic figure is ever in a report.
- **How.** A ticker observes the VPN every second; a gap of more than 30 s between two observations is sleep and counts for nothing. Closed windows wait in `route-reports.json` in the state folder (owner only, replaced atomically, at most 672 windows, none older than seven days, tied to the device id so another enrollment does not send them), and after each closed window one `POST /client/v1/route-reports` takes up to 50 of them through the panel client, with its mirrors and the device token: windows are dropped from the end of the batch until its JSON is at most 128 KiB (the panel takes 256 KiB), and a single window that is still larger leaves the queue, as it could never be taken. With windows of at least 5 minutes that is at most 12 requests an hour, well under the panel's 30. `400` drops the batch; `404` stops until a config with another revision offers reports; `401` and `403` stop until the device is enrolled again (another token); `413` keeps the queue and halves the batch for the next attempt (down to one window, for as long as the service runs); anything else keeps the queue for the next window.

### The mesh switches paths on its own

The Tailscale part chooses its path itself: direct → DERP → peer relay. The relay's part: DERP points (on the primary server and near the users) and a link to Headscale that goes direct, or through the VPN when blocked.

## Design and UX

### Principles (T3)

- **One main action per screen.** The home screen has a big connect button and the state; everything else is secondary and stays out of the way.
- **The state reads in a second**: colour + icon + a short phrase ("Protected · Primary route"), not technical terms. Details on a tap.
- **A calm premium style**: plenty of air, soft shadows, rounded cards, smooth animations between states (no blinking). The colours are ProAnima Brand's: the dark **Graphite** palette (a neutral grey without blue, window `#121214`, cards `#1B1B1E`, text `#ECECEF`), the Nearspan accent `#43D9FF` for the main button, the selection and the focus, and one colour per meaning: pa-success — protected / direct, pa-info — via VPN / checking, pa-warning — backup, pa-critical — error / blocked, a colour of the brand's data palette — links between devices. The mapping is in `app/lib/theme/tokens.dart`. Colour is always backed by an icon and text. A light theme later, from the brand's light Graphite ("Frost").
- **Our own design system** in Flutter: colour, typography, spacing and radius tokens in one place; Material 3 as the base, with our own look.
- **Accessibility**: contrast at least WCAG AA, font scaling up to 200 % without clipping, labels for screen readers, keyboard control on Windows.
- **First launch in at most three steps**: language (detected automatically) → server address and connection key (or one link / QR with both) → "Done, connecting". No choosing protocols.
- **Tray on Windows**: connect/disconnect, the current route, "Send this app direct" for the focused window.

### Exceptions as simple as it gets (T4)

- **One smart "Add an exception" field**: takes anything — a domain, a link (the domain is extracted), an IP or a subnet — and figures out the type itself. For apps, a pick from a list with icons (running ones first).
- **Sets with one switch**: lists of sites, addresses and apps with one action, made by the user (or imported from a file) or offered by the user's relay. The app ships with none: nothing about a country or a service is built in.
- **From the traffic log in one tap**: every entry has "Send direct" / "Send through the VPN" for that site or app.
- **A check**: "Where will bank.example.com go?" → "Direct · the 'Partner sites' set".
- Every exception has three states: **Direct / Through the VPN / Block**. Own rules win over the server's sets; a conflict is shown explicitly.

### The traffic log (T5)

Each entry is one connection, in plain words:

| Field | Example |
| --- | --- |
| Time and duration | 14:02:31 · 3 min 12 s |
| App (icon and name) | Chrome / Telegram / Example Bank |
| Destination | `web.telegram.org` (or an IP if there is no name) |
| Path | **VPN · VLESS** / **Direct** / **Mesh · office-pc** / **Blocked** |
| Why this path | "Set: Partner sites", "Default rule", "Your rule" |
| Protocol | TCP / UDP |
| Volume | ↑ 120 KB · ↓ 4.3 MB |
| Result | ✓ or a clear reason: "Timeout through the VPN", "The site refused the connection" |

- **A summary on top**: "Last hour: 1.2 GB through the VPN, 310 MB direct, 3 errors".
- **Filters and search**: by path, by app, errors only; grouping by app or site; a live mode.
- **Route events in the same feed**: "14:05 Primary down → switched to Hysteria2", "14:09 Back on the primary".
- **Privacy**: the log is kept **only on the device**, 24 hours by default, in a ring buffer; it is never sent to the server. Export for diagnostics, with an option to hide site addresses.
- The data comes from sing-box's connection tracker through `nearspan-core`; the app is identified by process (Windows) or package (Android).

### Languages (T6)

- Eleven languages, the brand's set in its order: **ru** (source), **en**, **de**, **fr**, **es**, **pt-BR**, **zh-Hans**, **ja**, **ko**, **hi**, **ar**. The language comes from the system and can be switched in the settings without a restart; the installer's window offers the same eleven. Arabic is right to left: the interface is mirrored.
- Strings live in Flutter ARB files (`intl`); dates, numbers and sizes are formatted per locale. **The build fails if a language is missing a key.**
- The translations other than ru and en are machine-assisted but **proofread by a native speaker** before a release; a language does not ship before that.
- The layout is checked on a pseudo-locale with lengthened strings and on Hindi: no clipped text anywhere in the interface.
- **Fonts**: Inter (the brand's variable font, bundled; Flutter drives its weight axis from FontWeight) for Latin, Cyrillic and Greek, JetBrains Mono for code-like text. Chinese, Japanese, Korean, Hindi and Arabic use the system's fonts (Microsoft YaHei, Yu Gothic, Malgun Gothic, Nirmala UI, Segoe UI on Windows) rather than tens of MB of embedded CJK fonts.

## Server side (in `nearspan-relay`)

Deployed the same way as Hysteria2: a separate Compose project with its own healthcheck, no restart of the panel or Marzban, a guarded deploy and a rollback.

1. **Headscale** on the primary relay server, listening on loopback only; exposed through nginx on its own subdomain (e.g. `hs.example.net`) with HTTP Upgrade support. A Headscale user = a panel user.
2. **DERP + STUN** on the primary relay server (Headscale's embedded DERP or sing-box `derp`). TCP 443 is taken by nginx; decided in a spike: DERP behind nginx, a separate SNI or a separate port. STUN on UDP 3478.
3. **An ingress near the users** (optional): TCP/UDP forwarders for the routes and the panel, and a peer relay and/or DERP, so traffic between users in one country does not cross the border. It may filter inbound connections from the primary server; that does not affect the mesh (clients connect to it themselves), but it has to be monitored from outside.
4. **The client API in the panel** (`/client/v1/...`), separate from the Marzban subscriptions:
   - `POST /client/v1/enroll`: a one-time connection key → a device token;
   - `POST /client/v1/enroll-codes`: an already enrolled device issues a connection key for a new one, with the server address and a link (T1, step 1);
   - `GET /client/v1/config`: a versioned config: **the route ladder with priorities** (T2), the server's exception lists, the Headscale address, a one-time pre-auth key, and the panel's own mirrors and ingress addresses;
   - `PUT /client/v1/devices/self/rdp`: turn the `tag:rdp` tag on/off;
   - `POST /client/v1/devices/{id}/revoke`: from the panel, revoke the token and remove the node from Headscale.
   The panel calls the Headscale API over loopback with its own API key.
5. **Headscale ACL**: one user's devices see each other; RDP (3389) only to devices with `tag:rdp` and only from your own devices; the peer relay is allowed through a Headscale capability; different users are isolated.

The server-side selection of healthy transports (as in Composer) stays, but the client **does not rely** on it: if the panel is unreachable, its own cached ladder works.

## Client

### The core and config generation

One sing-box config per device:

- **A TUN inbound** for the internet, with the mesh ranges excluded;
- **A Tailscale endpoint** with `control_url` = our Headscale;
  - on Windows: `system_interface: true` (needed for inbound RDP);
  - on Android: no `system_interface`: Android allows only one VpnService, so mesh traffic is sent to the endpoint by routing rules;
- **the ladder's routes** in a `selector` driven by the T2 controller;
- **rules**: mesh addresses → the Tailscale endpoint; exceptions → `direct`; everything else → the active route.

The principle: **the server builds the base config** (the ladder, the server rules, DNS); the client adds what depends on the platform (TUN, the Tailscale state path) and the user's local exceptions.

### Windows

- **A Windows service** (`nearspan-core`, Go) runs with administrator rights and holds the TUN, the T2 controller and the RDP setup. The Flutter interface is an ordinary user application and talks to the service over the local API on 127.0.0.1 with a bearer token: every signed-in user has their own token and port in `%ProgramData%\Nearspan\access\<SID>.json`, readable by that user only, and what changes the computer beyond the VPN or gives out a secret is for administrators only (`core/README.md`, `core/api/api.go`). The service performs only its own operations, not arbitrary commands.
- The Tailscale state and the device token live in `%ProgramData%` with an ACL (secrets through DPAPI) and never reach the logs.

### Servers

- The package `nearspan-server` is the same core as a systemd service without the app: **the private network only** ([server.md](server.md)). A VPN there would cut off the administrator, a kill switch the virtual machines of a hypervisor.
- The mode belongs to the state on disk (`core/service/servermode.go`), not to the command line: the mark is written once and read at every start, and an unreadable one counts as set. The core gets no kill switch, route or Wi-Fi hooks, builds only the private network's config and refuses to run one with an inbound, a service or a route for others (`onlyPrivateNetwork`).
- A copy of a joined machine is recognised by the machine's ids and stays out of the network until it has a key of its own (`core/service/machine.go`).
- The commands (`core/servercli`) are a client of the local API, which on a server answers root only.
- It names `server-mode` to the relay, joins with a key for several machines (`nss_...`) and tells the relay when it leaves (`POST /client/v1/leave`). A config whose `device.kind` is `server` turns the mode on; nothing the relay sends turns it off.
- Unattended, the service joins with a key file that cloud-init leaves (`core/service/joinfile.go`): it waits out a missing network, deletes the file after joining and never repeats a key the relay refused.
- The local API of a server has a closed list of changing calls (`serverCalls` in `core/api/api.go`); every other one is refused.
- An update is downloaded and checked, and installed only by `nearspan-core update`.

### Android

- `VpnService` + `nearspan-core` through gomobile, as in the official SFA; Flutter talks to it over a platform channel.
- Per-app exceptions use the standard rules by package name.
- The phone is the initiator: an RDP client to your own computers by name. Inbound connections to the phone are not needed.

### Exceptions ("direct")

- **Sets**: the user's own (made in the app or imported from files, `contracts/rule-set-v1.md`) and the relay's (from the panel, e.g. `partner-sites`, `office`; updated without updating the client). None by default.
- **Local rules**: a domain, an IP/subnet, an app (a process on Windows, a package on Android). A local rule wins over every set, an own set over the relay's. A set's apps work like app rules: on Android a "direct" app is left out of the VPN interface.
- In the interface: "Direct / Through the VPN / Block" and "Add an app" from the list of running ones.
- DNS for direct domains is resolved outside the tunnel (the relay's `dns.direct`, or Google Public DNS on a device without a relay), so a site sent direct sees the device's own network.

### First-version interface

1. First launch: language → server address and connection key (or a link / QR) → connecting (T3).
2. Home: a big button, the state and the active route (T2).
3. "Devices": the path, the RDP switch for this PC, "Connect", "Check connection", "Add a device" (T1).
4. "Exceptions": the smart field, ready-made sets, own rules, an address check (T4).
5. "Log": connections, route events, a summary, filters (T5).
6. Settings: language (T6), theme, autostart, kill switch, log retention.

## Risks: checked with spikes before development

| # | What we check | Success criterion |
| --- | --- | --- |
| C1 | On Windows, the sing-box TUN and the Tailscale `system_interface` at the same time | Internet through the VPN, the mesh through Tailscale, both alive after sleep and a network change |
| C2 | Inbound RDP over the mesh | Two Windows machines behind different NATs: RDP direct; through DERP when UDP is blocked |
| C3 | RDP with the VPN down | Every VPN route is off and RDP between your own PCs keeps working |
| C4 | Switching the `selector` from Go code at runtime | New connections take the new route; existing ones are not cut |
| C5 | Headscale + DERP behind nginx on the primary relay server | Nodes enroll; DERP works without conflicting with the panel |
| C6 | The link to Headscale through our VLESS | Enrollment works when direct access to `hs.` is blocked |
| C7 | A peer relay near the users | Nodes in one country without a direct path are relayed there, not abroad |
| C8 | Android: the mesh through the endpoint inside one VpnService | The RDP client on the phone connects to Windows by name |
| C9 | Exceptions | A banking app and site go direct (checked by the exit IP) |
| C10 | The log from sing-box's connection tracker | The app, domain, path and matched rule are visible; the CPU load is negligible |
| C11 | Fonts and layout in 6 languages | Chinese, Japanese and Hindi without "tofu" or clipped text; the build size is acceptable |

## Stages

0. **Spikes C1–C9** on a test Headscale and two of our own machines, with sing-box configs written by hand. The working routes and production profiles are not touched.
1. **Server**: Headscale + DERP as an isolated project in `nearspan-relay`, the client API with the route ladder, tests, a guarded deploy.
2. **Core**: `nearspan-core`: config generation and the T2 controller with a full set of unit tests for failure scenarios.
3. **Windows MVP**: the service + Flutter. Done when T1 and T2 work on two of my computers.
4. **Android MVP**.
5. **Polish**: auto-update, kill switch (the protected mode from `windows-traffic-research.md`), monitoring the ingress near the users from outside, an independent second server in the ladder.

## Open questions

- Names in the mesh (MagicDNS): which domain, e.g. `*.pa.internal`?
- Do we need an exit node (internet through a home PC), or is the relay enough?
- Do we need access to the local networks behind devices (a subnet router), e.g. a home NAS?
- Should the kill switch be on or off by default?
- The T2 thresholds (15 s, 3 failures, 2 minutes before returning) are starting values; to be refined from spike measurements.

## Brand and themes

Colours, palettes and themes, fonts, motion and icons of Nearspan are defined in ProAnima Brand: https://github.com/ProAnima/proanima-brand (local checkout `../proanima-brand`; the repository is private).

- Product in the brand: `nearspan` (Nearspan), line Infra, accent `#43D9FF`.
- Palettes from the brand catalogue (`palettes` in `tokens/tokens.json`): proanima, **graphite**; the default is in bold. Modes: dark.
- In the code on 9 December 2026: the colours come from the brand. `app/lib/theme/proanima_tokens.dart` is the brand's `dist/flutter/proanima_tokens.dart`, copied unchanged; `app/lib/theme/tokens.dart` (`Pa`) builds the dark Graphite palette, the accent #43D9FF and the state colours on it and maps each meaning of the app to a brand colour (`test/theme_test.dart` checks the values and the contrast). The app icon, the in-app mark, the Android launcher and notification icons and the tray icons come from the brand's `icons/` through `packaging/windows/assets/make_assets.py`. Not yet: the fonts (the app uses the system font, the brand asks for Inter) and the radii and durations of the brand.
- Rule: a colour, palette, font, duration or icon changes in the brand first; this repository then takes the generated files from `dist/`. Do not add a palette or a theme here.

## Product standard

Language, statistics and consent, feedback, recommendations of neighbouring products, purchase and licence, updates, About and settings work the same way in every product of the studio: this is the `standard` group of ProAnima Brand (https://github.com/ProAnima/proanima-brand). The checklist of this product is `../proanima-brand/dist/standard/nearspan.md`: the rules by area and the state of the code. Shared setting keys, events and ProAnima Hub routes are in `dist/json/standard.json`, shared strings in `dist/l10n/`. More in `AGENTS.md`, section "Product standard".

## Security and stack

Security requirements and the rules for choosing a stack are the same for every product of the studio: the `engineering` group of ProAnima Brand (https://github.com/ProAnima/proanima-brand). Full text: `../proanima-brand/dist/engineering/security.md` and `../proanima-brand/dist/engineering/stack.md`; what applies to this product and which stack is recorded for it is in the sections "Стек" and "Безопасность" of the checklist `../proanima-brand/dist/standard/nearspan.md`. Another stack or a new technology is recorded in the brand first. More in `AGENTS.md`, section "Security and stack".

### Accepted risks

Reviewed on 16 December 2026 against `sec-net-tls`; kept on purpose, so a later review need not raise them again:

- **Subscriptions on plain http.** A subscription URL may be `http://`: many providers hand out only such links, and refusing them would leave those people without their routes. The routes' keys then travel unencrypted on the way to the device. A subscription on https is never followed down to http (`keepTLS` in `core/service/routes.go`).
- **Routes that skip the certificate check.** A share link or a config may say `allowInsecure` (`insecure`): the route then accepts any certificate, which servers with a self-signed one need. Such a route is imported as it is, without a mark; anyone on the path can stand in for the server and read the traffic of that route.

Both come from what the person pastes or subscribes to, not from the relay or ProAnima Hub, whose addresses are fixed and on https.
