# nearspan-core

The client's Go core on top of upstream sing-box 1.14.4. The same code runs on Windows (as a service) and on Android (through gomobile). Architecture: [docs/architecture.md](../docs/architecture.md); the contract with the server: [docs/contracts/client-config-v1.md](../docs/contracts/client-config-v1.md).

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
| `internal/awg` | The `amneziawg` outbound: AmneziaWG (and WireGuard) on amneziawg-go with a userspace stack; vendored with a patch in `third_party/` |
| `update` | Auto-update through ProAnima Hub (signature-checked) and anonymous statistics |
| `panel` | The panel API client: enrollment with the server address the person gave and a connection key, config by device token, keys for other devices, route reports; the panel's mirrors and ingress forwarders come from its config (no built-in relay) |
| `routereport` | Route reports to the relay (`nearspan-relay/docs/route-reports.md`): failover probes summed in UTC-aligned windows, failure classes, the on-disk queue and the sender |
| `rdp` | "Allow connections to this PC" on Windows: RDP with NLA and a mesh-only firewall rule |
| `api` | The local API for the UI (JSON over HTTP with a token) |
| `mobile` | The gomobile binding for Android (the VpnService bridge) |
| `cmd/nearspan-core` | The binary: `run`, `import`, `service install/uninstall` |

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

The API listens on `127.0.0.1:47321`; the token is in `<state>\api.token` (owner only).
