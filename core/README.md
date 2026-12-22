# nearspan-core

The client's Go core on top of upstream sing-box 1.14.4. The same code runs on Windows and Linux (as a service), on servers without a desktop (the private network only) and on Android (through gomobile). Architecture: [docs/architecture.md](../docs/architecture.md); the contract with the server: [docs/contracts/client-config-v1.md](../docs/contracts/client-config-v1.md).

| Package | What it does |
| --- | --- |
| `contract` | The server config `proanima.client-config/v1` and the local settings, with validation |
| `configgen` | Builds the sing-box config: TUN, mesh (Tailscale endpoint), the route ladder, DNS, rules |
| `failover` | T2: automatic switching along the ladder with a return to the primary, flap protection |
| `engine` | Runs sing-box in-process, switches the selector, probes routes |
| `traffic` | T5: the on-device connection log (app, destination, path, rule, bytes) |
| `service` | Ties it together: state on disk, connecting, the controller loop, seamless restarts, events |
| `killswitch` | Windows: WFP filters that keep traffic from leaving outside the VPN while it is down |
| `links` | Share links and configs to sing-box outbounds: VLESS, VMess, Trojan, Hysteria/Hysteria2, TUIC, AnyTLS, SS, SOCKS5, WireGuard/AmneziaWG (.conf, wireguard://, Amnezia vpn:// keys), other apps' configs (sing-box / Hiddify JSON, Xray JSON, Clash YAML) through a field whitelist (`Sanitize`), subscriptions of any of them (`Import`); `Format` writes a route back as a share link |
| `internal/systemdns` | The `system-first` DNS server of a server install: the machine's own DNS, then the config's |
| `internal/awg` | The `amneziawg` outbound: AmneziaWG (and WireGuard) on amneziawg-go with a userspace stack; vendored with a patch in `third_party/` |
| `update` | Auto-update through ProAnima Hub (signature-checked) and anonymous statistics |
| `panel` | The panel API client: enrollment with the server address the person gave and a connection key, config by device token, keys for other devices, route reports; the panel's mirrors and ingress forwarders come from its config (no built-in relay) |
| `routereport` | Route reports to the relay (`nearspan-relay/docs/route-reports.md`): failover probes summed in UTC-aligned windows, failure classes, the on-disk queue and the sender |
| `rdp` | "Allow connections to this PC" on Windows: RDP with NLA and a mesh-only firewall rule |
| `api` | The local API for the UI (JSON over HTTP with a token); what only administrators may do |
| `access` | Access files: where the API listens and the caller's token; the Windows service's file per signed-in user |
| `servercli` | The commands of a server install: `join`, `status`, `leave`, `update`, `prepare-template` ([docs/server.md](../docs/server.md)) |
| `joinkey` | Reads a connection key as it is given: the link from the panel, `KEY@relay` or the bare key |
| `preflight` | What on a server gets in the private network's way: Tailscale, addresses of the same range, a small MTU |
| `machine` | The ids that tell this machine from a copy of it |
| `mobile` | The gomobile binding for Android (the VpnService bridge) |
| `cmd/nearspan-core` | The binary: `run` (`--server`: the private network only), `import`, `service install/uninstall`, the commands of `servercli` |

## Build and tests

Needs Go 1.27 (ours is in `D:\Tools\go`) and the sing-box build tags:

```powershell
$env:PATH = "D:\Tools\go\bin;$env:PATH"
$tags = 'with_tailscale,with_utls,with_quic,with_gvisor'
go test -tags $tags ./...
go build -tags $tags -trimpath -ldflags '-s -w' -o ..\build\nearspan-core.exe ./cmd/nearspan-core
```

The tests need no administrator rights: configs are checked by sing-box itself (parsing and creating an instance, as in `sing-box check`), and the engine, the service and the API run against a live sing-box with a loopback inbound instead of a TUN.

## Running in development

```powershell
nearspan-core import --state D:\pa-state --config server-config.json --mesh-key-file mesh.key
nearspan-core run --state D:\pa-state --connect   # needs administrator rights (TUN)
```

The API listens on `127.0.0.1:47321`, or on a free port the system picks when another program holds that one: the core never fails to start because of its port. The port and a token new at every start are in `<state>\api.json` (`{"port": N, "token": "..."}`, owner only), written once the port is bound; a second core on the same state folder gives up (`<state>\core.lock`). The holder of that token may do everything.

The installed Windows service gives every user signed in to the computer a file of their own, `%ProgramData%\Nearspan\access\<user SID>.json`, of the same shape, with a token of their own:

- The folder's access list: SYSTEM and Administrators, full control; Authenticated Users may pass through only (no listing, no creating). A user's file: SYSTEM and Administrators, full control; that user, read. Both are set when they are created, nothing is inherited, and a folder the service did not make (a user's, a link) is moved aside, never entered.
- The users are those of the interactive sessions (`WTSEnumerateSessions`, `WTSQueryUserToken`), read at the start, at every sign-in, unlock, connect and sign-out, and every minute. A user keeps their token while they have a session; files of users who signed out, and all files at the start and the stop, are removed.
- The API knows the caller by the token: their name and whether they are a member of Administrators (with UAC, by their elevated token). Everyone may use the app's ordinary controls. Only administrators may set up Remote Desktop, get a route's or a subscription's link, change the private network or import a config, and issue enrolment codes for other devices; others get 403 with the code `admin_required` (the list is at the top of `api/api.go`).

A core up to 0.5 kept a bare token in `<state>\api.token` (the service's was readable by every user); a newer core removes that file at its start. Clients read the access file again on a 401 and when nothing answers on its port, and take the port 47321 only from a file that names none.
