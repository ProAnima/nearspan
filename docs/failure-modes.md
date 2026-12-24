# Failure modes

How the Nearspan client (the Go core and the Flutter app) behaves when something around it fails: whether it notices, whether it recovers by itself, and whether the person is told the truth. Written after the December 2026 incident, in which Nearspan 0.7.2 said "Protected" on several Windows PCs while nothing went through the VPN.

The lesson of that incident, and the class of bug this page is about: **a green status while the device is broken**. Route checks go out through the physical adapter to the servers; they say nothing about the device's own DNS or about where the device's own traffic goes. Each check below is about what the person's traffic meets, not only what the core's probes meet.

"Open" marks what is known and not handled yet.

## Network

### The network changes, or the computer sleeps and wakes

- **Detected:** the engine reports a new default interface (`onDefaultInterface`); the supervisor notices a tick that came much later than it should (`noticeResume`).
- **Recovery:** a change is debounced (`netSettle`) and the failover controller drops what it saw and reselects from the primary route. After a wake a failed start is retried at once instead of at the next backoff step. An AmneziaWG route whose start failed is retried as soon as the interface changes.
- **Shown:** "Reconnecting" with the attempt and the countdown while it happens.

### DNS fails through the tunnel

Proxied names are resolved with DoH to 1.1.1.1 through the active route.

- **The 0.7.2 incident:** 1.1.1.1's certificate chains to SSL.com TLS ECC Root CA 2022, which Windows fetches on demand. With the VPN on, the fetch needed DNS and DNS needed the root. Every route check passed.
- **Handled** (PR #10): the core adds Mozilla's roots to the ones it trusts, checks every minute that names resolve the way apps ask for them (`engine.CheckDNS`, `service.watchDNS`) and reports `dns_error`; the home screen and the tray say "Sites do not open".

### DNS fails outside the tunnel

- **Recovery:** the core asks Windows' own DNS and the adapter's server; when neither answers within a second it asks public DNS servers as well and keeps doing so for two minutes (`internal/fallbackdns`, 0.7.1 and 0.7.2). This covers the relay, updates, subscriptions and the latency test.

### Every route is down

- **Kill switch on:** the internet stays closed; the status says "Internet closed" with the countdown to the next attempt.
- **Kill switch off:** traffic goes direct until a route answers (`FailOpen`); the status says so under "Reconnecting".
- Both are covered by `TestOutageBlocksWithKillSwitch` and `TestOutageGoesDirectOnlyWithoutKillSwitch`.

### Another VPN on the same machine

Throne in TUN mode, on the test PC, holds `0.0.0.0/2` to `192.0.0.0/2`. Nearspan's adapter holds the internet in wider routes (`0.0.0.0/2` … `128.0.0.0/1`, all of it but the private network's range), so the other VPN wins the quarters where its routes are narrower and ties where they are not.

- **Before:** the tunnel, its route checks and its DNS still worked (they leave through the physical adapter), so the status said "Protected" while the device's traffic went through the other VPN. With the kill switch on, that traffic could also be blocked outright.
- **Now:** every 10 seconds while the VPN runs, the core asks Windows which adapter carries one public address in each quarter of IPv4 (`internal/netroute`, `service/routeowner.go`). Another adapter for two checks in a row sets `route_taken_by`; the status card and the tray say "Traffic goes past the VPN" and name the adapter, with no shield. The addresses are only looked up in the routing table, never contacted.
- 0.7.2 already lets the core reach the relay through another VPN that drops DNS outside its tunnel.
- **Open:** Linux (the VPN's routes live in a table of their own, so the main table says nothing), the Mac and the phones (the system owns the route) are not checked. Nearspan does not take the route back by itself; the person turns the other VPN off.

### IPv6-only and captive networks

- **Open, IPv6-only:** DNS uses `ipv4_only`, and the relay's routes are IPv4 addresses. On an IPv6-only network without NAT64 every route fails, and the status says "Reconnecting", which is true but does not say why.
- **Open, captive portals:** the route checks fail behind a Wi-Fi sign-in page, so the status says "Reconnecting". With the kill switch on, the sign-in page cannot be opened until the person turns the VPN or the kill switch off; nothing tells them so.

## Routes and servers

### AmneziaWG routes

The relay's route reports showed `awg-nl` and `awg-msk` failing on every device, mostly as `dns` and `timeout`; on one device (0.5.0 and 0.7.1) both failed 100% as `other` for hours at a time. Three causes were on the client side, and are fixed:

- **A start that failed was never retried.** The outbound kept the error until the engine restarted: the hours of `other`. Now it is retried after 1, 2, 5, 10 and then every 30 seconds, and at once when the network changes (`TestFailedStartIsRetried`, `TestNetworkChangeRetriesAFailedStart`).
- **One read error ended reception for good.** amneziawg-go ends its receive loop on any non-temporary error from the socket; the route then timed out until the engine restarted: the long blocks of `dns` and `timeout`. The bind now opens a new socket after a short pause and keeps reading; only closing the bind ends it (`TestBindReadsOnAfterASocketFails`, `TestBindCloseEndsTheReader`).
- **Names were resolved through the active route's DoH**, so an AmneziaWG check could fail for another route's reasons, and a timeout there was reported as `dns`. Names are now resolved through the AmneziaWG tunnel itself, at 1.1.1.1 and 8.8.8.8 where the route's AllowedIPs let them through (`TestAmneziaWGResolvesNamesThroughItsTunnel`).

Found on 22 December 2026 and fixed in 1.0.3: **two tunnels with one key.** On Windows and Linux the VPN and the private network are two sing-box instances with the same routes, and each had an AmneziaWG device of its own with the route's one key. A WireGuard server keeps one session for a key, that of the last handshake. After a handshake of the private network's tunnel it answered the VPN's checks with the keys of that one, which the VPN's tunnel could not read until its own next handshake. So a route that worked passed 60-70% of its checks, and all AmneziaWG routes of a device failed in the same minute, while Hysteria2, Trojan and VLESS passed. A capture on the server (packet headers only) shows it: each answer of a failed check carries the session of the other tunnel. Now equal outbounds of one process share one tunnel (`tunnel` in `core/internal/awg`); when the engine whose sockets it uses stops, the other one carries it on (`TestTwoEnginesDoNotTakeTheSessionFromEachOther`, `TestTunnelIsSharedUntilTheLastOutboundCloses`).

With it, a leak: sing-box 1.14 closes only what a component adds to its scope at Start, and the outbound added nothing, so every engine that stopped left its device in memory, silent but never freed (`TestStoppedEngineLeavesNoTunnel`).

Found on the same day: **a change of network killed the tunnel.** sing-box closes every socket and then tells its outbounds that the network changed; it does so for a new default interface, before sleep and after a wake. The outbound answered with amneziawg-go's `BindUpdate`, which closes the bind and opens it again, and gives up on the first error of either. Closing a socket that sing-box had closed already is such an error; so is opening one while the network is not back yet. The tunnel was then left without a socket, and nothing tried again until the next change: every second change of network killed it, the one after brought it back. The relay's reports show it as 0% from the minute a computer wakes up. Now closing the bind has no errors, and a bind that is opened without a network keeps trying, from a quarter of a second to 4 s apart, until it has a socket (`TestTunnelOutlivesChangesOfNetwork`, `TestSharedTunnelOutlivesChangesOfNetwork`, `TestRebindWithoutANetworkComesBackByItself`).

The speed test, which runs while the VPN is off, has an engine whose sockets are not bound to the physical network. A shared tunnel is carried by an engine that binds them whenever there is one, so a VPN turned on during a speed test does not get its own tunnel routed into itself (`TestTunnelRunsOnTheSocketOfABoundEngine`). An engine gives a shared tunnel up when it begins to close, so one that hangs in its stop does not keep it (`TestEngineStuckInItsCloseGivesTheTunnelUp`).

A review of the shared tunnel on 23 December 2026 found what sharing it had brought along, all fixed before a release:

- **A server that moved was not found again.** The server's name is looked up when a tunnel starts, and turning the VPN off and on no longer starts one while the private network keeps it up. The name is now looked up again when an engine joins the tunnel and when the network changes. A tunnel in use that gets no handshake for half a minute looks for its server by itself: at the next address of the name, from a new socket (`TestServerThatMovedIsFoundAgain`, `TestSilentServerIsLookedForInTurn`, `TestTunnelWorksAtTheServersNewAddress`).
- **The VPN sat out the private network's wait.** After several failed starts the next one is up to 30 s away; an engine that joins such a tunnel now makes a start at once, its own way (`TestEngineThatJoinsADeadTunnelStartsItAtOnce`).
- **A change during a start was lost.** A start that waited for the server's name on the old network, or for the DNS of an engine that had stopped, ran to its end and set a new wait. It is now cut short and made again (`TestNetworkChangeDuringAStart`, `TestEngineThatLeavesDuringItsStart`).
- **Disconnect could wait for a proxy.** A route that goes through the VPN opens its socket through the proxy, which takes seconds when that does not answer, and closing the tunnel waited for it, up to the 15 s after which an engine is given up. Opening a socket now ends with the tunnel (`TestCloseDoesNotWaitForASocket`).
- **The private network kept a route that had changed.** Its engine goes on through new settings and new configs, so that connections to this computer last. An AmneziaWG route that had got another server or another setting with the same keys was then two tunnels with one key again. The private network now restarts for such a change, and only for it (`TestPrivateNetworkDoesNotKeepAnAmneziaWGRouteThatChanged`).

- **Open:** the same key in two routes with different servers, such as an own route imported twice through different relays, is still two tunnels.

What may still belong to the relay or the network, for the relay's side to look at:

- A lost handshake costs WireGuard's REKEY_TIMEOUT of 5 seconds, which equals the probe timeout of the route in use: one lost packet on a cold tunnel is a failed check of it. A route that is not in use is given 10 s, so there one lost handshake no longer counts as a failure.
- The obfuscation parameters and how DPI in Russia treats them.
- The persistent keepalive is set by the relay; without it a NAT mapping can expire between checks.

### The relay cannot be reached

- **Recovery:** the last relay config is kept and its routes keep working. A failed refresh is now retried after 30 seconds, 1, 2, 5 and 10 minutes, instead of an hour later (`TestRefreshRetriesAfterAFailure`). A revoked device is not retried.

### ProAnima Hub cannot be reached

- **Recovery:** an update check that cannot reach the server is tried again in a few seconds, then later by itself; Settings says so in words (0.7.1).

### Certificates and the clock

- Missing roots on Windows: see "DNS fails through the tunnel".
- **Open, clock skew:** a clock far off makes TLS fail on the routes that use it; the routes are reported down, and the status says only "Reconnecting".

## The core and its state

### A saved file is damaged

`device.json`, `server-config.json` and `local-settings.json` can be cut short by a power failure or changed by hand.

- **Before:** `service.New` failed, so the Windows service restarted every 30 seconds forever and the app said only "not running".
- **Now:** the file is renamed to `<name>.damaged`, the core starts without it (default settings, no relay config, no device) and the status names it in `state_reset`; the home screen shows a notice with "Report a problem" (`TestDamagedStateFilesAreSetAside`, `TestDeviceWithoutTokenIsSetAside`).

### The disk is full or read-only

- Saves return their error to the caller: the app shows it on the action that failed, and the log has it.
- **Open:** nothing in the status says that the state can no longer be saved.

### The VPN adapter is still busy

Windows may not have finished removing the previous adapter.

- **Recovery:** the engine alternates between two adapters, skips a busy one and retries (`TunRetryDelay`).

### The network driver hangs

On 24 December 2026, on a computer under heavy load, Windows hung while it removed Nearspan's adapter. A thread in such a call cannot be ended, nor can its process. An update gave the old process up and started the new version beside it. The old one still held the kill switch's rules, so the internet stayed closed while the new version showed a red status it could do nothing about. Only a restart of the computer helped. Why the VPN had failed some minutes before that is not known.

- **Before:** a stop of an engine was given up after 15 seconds, a start never. A start that hung kept the engine operations to itself, so Off, a reconnect and a stop of the service all waited for it. The kill switch only came off with the process.
- **Now** (`service/stuck.go`): a start is given a minute, and twice that after each one given up, up to four, because a busy computer is slow, not stuck. An adapter whose start or stop has not returned is left alone and the other one is used (`TestHungStartMovesToTheOtherAdapter`, `TestHungStopKeepsItsAdapterOutOfUse`). Off ends a start that has taken more than 15 seconds. `Shutdown` ends within 19 seconds and always takes the kill switch off (`TestShutdownLiftsTheKillSwitchThoughAnEngineDoesNotStop`, `TestShutdownDoesNotWaitForAHungStart`), and the Windows service ends within 25 seconds whatever the core does (`TestServiceStopsWithoutTheCore`).
- **Shown:** with both adapters held the status has `adapter_stuck`. Home says that a restart of the computer helps, with a button for it and one that opens the internet without the VPN; the tray says it too. When the system lets go after all, the VPN comes up by itself (`TestBothAdaptersHeldIsSaidAndEnds`).
- **Open:** the private network has one adapter. When that one is held, the VPN works and the private network waits for a restart of the computer; only the error in Devices says so.
- **Not tested on a real driver that hangs:** the tests make the engine's start and stop hang instead.

### The VPN runs, and nothing goes through it

- **Before:** it stayed so until the person turned the VPN off and on, or restarted the computer.
- **Now** (`service/heal.go`, on computers): when every route is down or names do not resolve for two minutes, and a server of the VPN takes a TCP connection past it, the VPN starts anew. Three minutes later the core itself restarts, if it runs as a service. That happens at most once in six hours. It is left out with the kill switch on, because the internet would be open until the next core closes it, and while an adapter is held, because the old process would not end. What is left then is `not_recovering` in the status, and Home says so.
- A core whose own checks have not come back for four minutes counts as sick too, whatever the servers say (`TestHealerSeesChecksThatHang`).
- `stall.log` in the state folder keeps the state at each step: routes, adapters, errors and the stacks of all goroutines. Diagnostics in Settings shows its beginning.
- **Open:** a route over UDP cannot be asked this way. With only such routes and no private network the healer does nothing unless the core's own checks hang.

### A panic

- **In the supervisor:** recovered (`guard`); the error is shown and the next tick runs.
- **Elsewhere:** the process ends, the service restarts it, and the next start keeps a crash report that the app offers to send.
- **Open:** the private network's status goroutine (`watchMesh`) is not guarded.

### The core crashes again and again

- **Recovery:** the Windows service is restarted after 1 second, 5 seconds, then every 30 seconds without end. The kill switch's firewall rules belong to the running core (a dynamic WFP session), so a dead core does not hold the internet closed; one that stops takes them off itself, in case its process does not end (see "The network driver hangs").
- **Open:** nothing stops auto-connect after several crashes in a row during a start; a start that crashes the core is tried again on every restart.

### The core runs but does not answer

- **Before:** a hung core, or one that drops every request, left the app showing its last state, "Protected" included: a status call waited up to 35 seconds and the app kept the old status.
- **Now:** the status call gives up after 8 seconds, and after 6 seconds without an answer the app treats the core as down: "The Nearspan service does not answer" on the home screen, in the tray, in Activity and in the first run (`a core that stops answering is shown as down, not as its last state`).

### An update fails halfway

- The update is installed only when its signature, its version and its file name match, and the version is newer than the one installed (0.6.0). On Linux a failed apt or dnf run leaves the old version running.
- **The old process does not end** (Windows): the installer writes the new files, registers the service for the next start of Windows (`nearspan-core service install --after-restart`) and asks for a restart instead of starting the new version beside the old one. The app finds no core and a mark that goes with the restart (`cmd/nearspan-core/restart_windows.go`), and says the same.
- **Open:** not audited in depth in this pass. On Windows the installer stops the service and replaces the files; a failure in between relies on the installer's own rollback.

## Servers

A server install ([server.md](server.md)) has nobody in front of it, so a mistake there costs the access to the machine.

### Something asks a server for a VPN

- **Prevented:** the core refuses it in every state: a restart, a start without the option, settings or an intent left by a desktop install, a new relay config (`TestServerNeverHasAVPN`, `TestServerIgnoresAnotherInstallsFiles`, `TestServerModeMark`, `TestServerRunsOnlyThePrivateNetwork`, `TestAServerStaysAServer`).

### A joined machine is cloned

- **Detected:** the ids of the machine differ from those it joined with (`checkMachine`).
- **Recovery:** the private network of the copy stays down until it joins with a key of its own; the original does not notice (`TestACopiedServerStaysOutUntilItJoins`).
- **Shown:** `nearspan-core status`: "held down: this machine is a copy of another one".
- **Open:** a backup restored next to its running original with the same ids cannot be told apart. The app on desktops and phones does not check at all.

### The key of an unattended server does not work, or the network is not there yet

- **Recovery:** without a network or an answer the service tries again, from 15 seconds to 10 minutes apart, and keeps to the relay's `Retry-After`; a limit, a licence or a disabled user is asked about once an hour.
- **Prevented:** a key the relay refused is deleted and not repeated, after a restart either: the relay counts wrong keys by address, and one machine would lock out all the others behind the same NAT (`core/service/joinfile_test.go`).
- **Shown:** `nearspan-core status`, and `join.refused` next to where the key was.

### A server reaches the relay but not Headscale

A firewall lets nothing out but a few addresses, or the name of Headscale is known only to the machine's own DNS.

- **Prevented:** on a server the private network's engine asks the machine's own DNS first and the config's DNS over HTTPS when that fails or says nothing for a second (`internal/systemdns`, `TestMeshFindsItsServerByTheMachinesDNS`). It used to ask only the latter, so such a server joined the relay and stayed out of the network.
- **Shown:** `nearspan-core status`: "starting" with the engine's reason, `sign_in_error` in the local API. "Waiting for a new key" is said only when Headscale refused the key, asks for a login or let this machine in before (`TestARefusedKeyIsToldFromAServerNotReached`); the engine has one state for all of it.
- **Prevented:** a key file dropped meanwhile is not spent: it waits until the machine is in the network and is then deleted unused, or is used once Headscale refuses the old key (`TestTheKeyFileOnAServerThatFellOut`).
- **Open:** ordinary clients ask the config's DNS alone, as before: their own DNS may be another VPN's.

### Tailscale runs on the same server

- **Prevented:** `join` stops before the key is used, and the key file waits: Tailscale's firewall rules drop what comes from `100.64.0.0/10` through any other adapter (`core/preflight`). `--force` joins all the same.

### A server is cut off from Headscale

- **Detected:** the core asks its network engine every 20 seconds; the engine does not report it by itself (`TestServerNoticesItIsCutOff`).
- **Recovery:** the engine connects again by itself. Meanwhile only pairs with a direct path stay connected.
- **Open:** a pair that goes through the DERP server inside Headscale loses the connection together with it and gets it back when Headscale returns.
- **Shown:** `nearspan-core status`: "running, but the network's server does not answer"; `online` in its JSON.

### A server is removed in the relay's panel

- **Detected:** the network wants a new key, and the core asks the relay why at once instead of at the next hourly refresh.
- **Recovery:** on the relay's 401 the core takes the private network down, stops asking and waits for a new key. A 403 (a disabled user) leaves the network as it is.

### One of the relay's routes is broken

- **Recovery:** a server leaves out a route that sing-box does not accept and says so in the log; the others still carry the private network's own traffic.
- **Open:** on an ordinary client such a route still keeps the private network down while the VPN is off.

### The disk of a server is full

- **Recovery:** the private network stays up and comes back after a restart; the settings and the log are not written until there is room.
- **Prevented:** a new machine checks that it can keep what the relay sends before it uses its key.

### A new version does not run on the server

- **Prevented:** the package restarts the service only after the new core has run once; otherwise the installation fails and the old core keeps the network up until the next restart.

### The core of a server is killed

- **Recovery:** systemd starts it again after three seconds, without end. The interface and its routes go with the process; the default route, the firewall and the DNS were never touched.
- **Open:** when the relay's routes and port 80 of Headscale are all closed, the way to Headscale is found again only at a later check of the paths, a minute or more after the start.

## Tests that depended on timing

- `TestSupervisorRetriesAFailedStart`, `TestKillSwitchHoldsTheInternetWhileTheVPNIsDown` and `TestPrivateNetworkCoversAFailedVPNStart` started the supervisor before the failed start they checked, so the supervisor's own retry could win the race (Windows CI run 50256871291). The supervisor now starts after the failed start is in place.
- `TestWakeFromSleepRetriesAFailedStartAtOnce` moved the clock while a tick was under way, and the end of that tick could absorb the jump. The test now moves the clock from a hook that runs after a tick ends (`afterTick`).
- The live service tests wait up to 30 seconds for a state instead of 10 to 15: they return as soon as the state is there, and a loaded machine took longer.
