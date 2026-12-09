# Patched dependencies

`core/go.mod` replaces these modules with the copies in this folder. Each copy
is the upstream module as published, plus the patches listed here. When
upgrading sing-box, copy the new version of the module from the Go module
cache and re-apply the patches (or drop them once upstream has the fix).

## github.com/sagernet/tailscale

Version: `v1.102.1-sing-box-1.14-mod.5.0.20261019070639-79c1732442a9`
(the one sing-box 1.14.4 requires).

### net/netmon/netmon.go — `Monitor.Close` deadlock on Windows

`Monitor.Close` held `m.mu` while calling the OS monitor's `Close`. On
Windows that unregisters the `winipcfg` route and address callbacks and
waits for callbacks already running; each of them starts with
`isActive()`, which takes `m.mu`. Closing the private network removes its
adapter's routes, so a callback is almost always in flight at that moment,
and the two waited for each other forever. Every later Tailscale start
then blocked in `winipcfg.RegisterRouteChangeCallback` behind the stuck
unregister (seen in the installed service via `GET /v1/debug/stacks`).

The patch releases `m.mu` before closing the OS monitor. `m.closed` is
already set, so in-flight callbacks see an inactive monitor and return.

### derp/derphttp/derphttp_client.go — DERP through the endpoint's dialer

sing-box's fork dials DERP nodes with `netns.NewDialerAlwaysDirect`: a
socket bound to the physical interface, past the endpoint's `detour`. The
control plane goes through the detour, DERP did not. Where a provider blocks
the address of the private network's server (Russian providers do block
ours), the control connection came up through a route, every device showed
as online, and no DERP connection was ever made: with no direct path between
two devices behind NAT (STUN lives at the same blocked address) there was no
path at all. The path check answered "timeout" and Remote Desktop never
connected (seen in the installed service: `runDerpReader` sat in its
backoff, and the log had no dial of the relay through the detour).

`Client.dialContext` now uses `netns.NewDialer`, which returns the
monitor's dialer: the endpoint's own, with its detour (`mesh-path`, a
urltest of our routes and `direct`, so a network that reaches the server
directly still does). `dialNodeTimeout` is 5 s instead of 1.5 s: a
connection through a route waits for the route's handshake first, and a
region of ours has one node, so there is no next node to hurry to.
netcheck's HTTPS latency check (`DialRegionTLS`) uses the same dial, so the
home region is measured through the detour as well.

`core/engine/relay_test.go` connects to a local DERP server whose address
in the DERP map answers nobody, through a dialer that leads to it, and
again through a slow one.

## github.com/amnezia-vpn/amneziawg-go

Version: `v1.0.4`.

### device — message types per device

Upstream keeps the message types (AmneziaWG's magic headers H1-H4) and the
size tables that tell packets apart in package variables, set by whichever
device was configured last. Nearspan runs several AmneziaWG routes in
one process (the failover controller probes them all), so routes with
different settings broke each other's handshakes. The types now live in
`Device.mt` (`msgTypes`, `noise-protocol.go`), set in `handlePostConfig`
and read through the device everywhere; `CookieChecker.CreateReply` takes
the reply type as a parameter. `internal/awg`'s tests run two devices with
different H1 in one process and expect the handshake to fail.
