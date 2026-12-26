# Nearspan on iPhone, iPad and Mac

Status on 26 December 2026: the code and the Xcode projects are in the repository and a GitHub Actions workflow ([apple.yml](../.github/workflows/apple.yml)) builds both apps unsigned on a macOS runner, the iOS app for a device too, and starts it in a simulator. Nothing has run on a device yet: there is no Mac and no Apple Developer account, and a packet tunnel does not run in the iOS simulator at all. Signing, notarization and the App Store come later ([Signing and release](#signing-and-release)), and one legal question comes before the App Store ([GPL v3 and the App Store](#gpl-v3-and-the-app-store)).

## The shape

| Target | Bundle id | What it is |
| --- | --- | --- |
| iOS app | `net.proanima.nearspan` | The Flutter app (`app/ios`, Runner) |
| iOS packet tunnel | `net.proanima.nearspan.tunnel` | An app extension, `NearspanTunnel.appex` in the app's `PlugIns` |
| macOS app | `net.proanima.nearspan` | The Flutter app (`app/macos`, `Nearspan.app`) with a menu bar item |
| macOS packet tunnel | `net.proanima.nearspan.tunnel` | A system extension, `net.proanima.nearspan.tunnel.systemextension` in `Contents/Library/SystemExtensions`, for Developer ID distribution outside the App Store |

App Group, shared by the app and its tunnel: `group.net.proanima.nearspan` on iOS, `<team id>.net.proanima.nearspan` on macOS (the team id comes in front there, `$(TeamIdentifierPrefix)`; in an unsigned build it is empty). The value reaches the Swift code through the `NearspanAppGroup` key of each Info.plist; an iOS copy signed with another account finds its own group in its profile (below).

Entitlements:

| Target | File | Entitlements |
| --- | --- | --- |
| iOS app | `app/ios/Runner/Runner.entitlements` | Network Extensions (`packet-tunnel-provider`), App Groups |
| iOS tunnel | `app/apple/Tunnel/iOS/Tunnel.entitlements` | the same |
| macOS app | `app/macos/Runner/{DebugProfile,Release}.entitlements` | App Sandbox, network client (the core's API), network server in the debug build only (Flutter's debugger), App Groups, Network Extensions (`packet-tunnel-provider-systemextension`), System Extension install, user-selected files read/write (rule set import and export) |
| macOS tunnel | `app/apple/Tunnel/macOS/Tunnel.entitlements` | App Sandbox, network client and server (the core and its API), App Groups (its `NEMachServiceName` must begin with one; it keeps no files there), Network Extensions (`packet-tunnel-provider-systemextension`) |

Where the code is:

| Path | What |
| --- | --- |
| `app/apple/Shared/` | Swift both the app and the tunnel compile: the names above, the state folders, the device name, the default-network monitor (`NWPathMonitor`) |
| `app/apple/App/CoreHost.swift` | The app's side, iOS and macOS: the channels `nearspan/core` and `nearspan/links` (the same as Android's MainActivity.kt), the VPN configuration; on iOS the core while the tunnel is off and the hand-over, on macOS the system extension's activation and the token from it |
| `app/apple/App/StatusItem.swift` | macOS: the menu bar item, the channel `nearspan/tray` (the same as the Windows tray) |
| `app/apple/Tunnel/` | `PacketTunnelProvider.swift` for both systems, `iOS/` and `macOS/` with each one's Info.plist and entitlements, `macOS/main.swift` (a system extension is a process of its own) |
| `app/ios`, `app/macos` | The Flutter runners (`flutter create`), with the tunnel targets added to their Xcode projects |
| `core/mobile` | The gomobile library, now also for Apple: `fd_darwin.go` (the utun descriptor), `kind_iphone.go`, `kind_macos.go`, `SetNetworkExtension` |
| `core/configgen` | The platforms `ios` and `macos` |
| `packaging/apple/build-core.sh` | gomobile bind into `app/apple/Frameworks/NearspanCore.xcframework` (not in git) |

The Dart side needs almost nothing of its own: iOS and macOS answer the same channel as Android (`lib/core/android_bridge.dart`), `lib/main.dart` treats them like Android (the core started through the channel; on iOS its token in the state folder, on macOS from the channel's `token`, which carries the port too), and macOS shows the tray state of `lib/core/tray.dart` in the menu bar and keeps it current while the window is closed.

## How the core runs

On Android the core runs in the app's process and the VPN service only hands it a file descriptor. Apple does not allow that: the tunnel's packets reach only the packet tunnel provider, a process of its own. iOS and macOS then go different ways.

### iOS: one home at a time

iOS suspends the app in the background and gives the extension a few tens of megabytes, so the core has **one home at a time**:

- **Tunnel off**: the core runs in the app, as on Android, and serves the local API on 127.0.0.1:47321. The UI can read and change everything. On iOS the port is fixed (`daemon.Options.FixedPort`): it is what keeps the two cores from running at once; elsewhere the core takes a free port when 47321 is taken.
- **Tunnel on**: the core runs in the packet tunnel provider, on the same state folder (the App Group) and the same port. The UI does not notice the move, apart from a moment while the API is down and a new token (the client reads it again on a 401, as it does after a Windows service restart).

The hand-over, for a connect from the UI (and for turning on the always-on private network):

1. `AppState` calls `beforeConnect`, which on Apple is `prepareVpn` on the channel.
2. The VPN configuration (`NETunnelProviderManager`) is saved; the first time the system asks the person. It carries nothing for the extension (no folder, no name): the extension finds its state itself.
3. The app stops its core, starts the tunnel and waits until the API answers again (up to 30 s).
4. The provider calls `SetNetworkExtension(true)` and `Start` on the App Group folder. It retries while the port is still taken (20 s); a core that finds the port taken gives up before it writes a token, so the app's token stays good until the hand-over.
5. The UI's `connect` reaches the extension's core, which opens the tunnel interface: `OpenTun` sets `NEPacketTunnelNetworkSettings` (addresses, routes, DNS, MTU) and finds the utun descriptor (`TunnelFileDescriptor`); the engine reads and writes a copy of it. Only now does the system show the VPN as connected. If the core asks for nothing within 60 s, the start fails.
6. When the VPN and the private network are both off, the core says so (`Hold(false)`); 3 s later the provider ends the tunnel, the app sees the status change and starts its own core again.

The app also stops its core whenever the tunnel is connecting or connected (it was started from the system's settings, say), and when it goes to the background, inside a background task so the stop can finish: a suspended app keeps its sockets, and the extension could not take the port.

### macOS: the system extension is the core's home

A system extension runs as root, and the app as the signed-in user; neither should reach the other's files. So on macOS the core runs **only in the system extension**, the way it runs only in the service on Windows, and the app talks to it through the local API alone:

1. At launch the app's `start` activates the system extension (`OSSystemExtensionRequest`; the person allows it once in System Settings → Privacy & Security; the app must run from `/Applications`; the app waits up to 2 minutes, then asks again on its next try), saves the VPN configuration (the system asks the person once) and starts the tunnel. Calls that come while a start runs wait for it.
2. The provider starts the core on its own state folder (below) and comes up at once, with no addresses or routes: the system shows the Nearspan VPN as connected, though nothing goes through it yet.
3. The app asks the extension for the API's port and token with a provider message (`token` on the channel, `sendProviderMessage`): the extension answers with the core's `api.json` while the core runs, nothing otherwise. The client asks again on every 401 and when nothing answers on the port; the app checks that the core answers on the port it was given.
4. A connect, or the private network, makes the core open the interface: `OpenTun` sets the addresses, routes and DNS. When it needs the interface no more (`Hold(false)`), the provider goes back to no routes after 3 s and stays up, so the API stays too.
5. A tunnel the person stops in System Settings stays stopped: the app shows that the core is not running, and the next Connect starts it again.

### What does not work yet, and why

- iOS: the core in the app starts nothing by itself (`service.Options.NoTunnel`): it has no tunnel to give, so auto-connect at launch and the always-on private network wait until the person presses Connect. In the tunnel's core both work as elsewhere. TODO: connect on demand (`onDemandRules`) from the auto-connect setting, and a hand-over at launch.
- macOS starts the core with the system, as the Windows service is: the VPN configuration has an on-demand "always" rule, so the system brings the tunnel up at boot and again after it ended it. A person who disconnects it in System Settings turns the rule off with it; the app's next start turns it on again. The core keeps the person's intent across its restarts as the services do (`vpn-wanted`, `service.keepsIntent`); since no shutdown reaches the system extension, an intent written in an earlier run of the Mac (the boot id `kern.bootsessionuuid` in the file, which a clock set after the start does not move) does not count, and auto-connect alone decides, as on Windows.
- No kill switch on iOS and macOS yet; the setting is not shown there, and the app saves the configuration with `includeAllNetworks` off. TODO(apple), to be built and tested on a Mac: `includeAllNetworks` stays in the system's configuration across restarts and uninstalls while the core's intent does not, so tied to the moment's state (VPN wanted) it can leave a Mac without internet behind an idle tunnel, after a restart with auto-connect off, after an agent disconnects while the app is closed, or after the app is removed. A sound design ties it to the setting alone and has the core in the extension pass traffic directly while the VPN is off, and must check that the extension's own sockets (Go, DNS through mDNSResponder) still get out under `includeAllNetworks`; removing the app needs a step that removes the configuration (`removeFromPreferences`).
- App rules and "apps outside the VPN": a packet tunnel is not told which app a connection belongs to. The config generator leaves app rules out on Apple.
- The private network alone (VPN off) routes only its own ranges; the system's DNS stays as it is, so device names of the private network do not resolve there yet (TODO: its domain as `matchDomains`).
- Trusted Wi-Fi networks: the core learns the network's name from Windows or from the Android app; nothing reports it on Apple yet (iOS: `NEHotspotNetwork.fetchCurrent`, with the location permission and the Wi-Fi information entitlement).
- Updates: the core's own updater finds nothing for `ios` or `macos` on the Hub (and does not run in the iOS tunnel at all), and the app does not answer `installUpdate`. iOS updates come from the App Store; for the Developer ID Mac app a signed update path is still to choose (the Hub's signed releases, as on Windows, or Sparkle).
- Notifications: none are sent on Apple, so none are asked for.
- Remote Desktop: the address goes to the clipboard; opening Microsoft's Windows App is TODO.

- Updates of the Developer ID app: the release job makes a signed, notarized `Nearspan-<version>.dmg`; the app does not update itself yet. The way that fits the rest: the core in the extension downloads the release named in `latest.json` and checks its signature as on Windows, leaves it in the App Group, and the app opens it for the person (the extension, root and sandboxed, cannot replace the app in /Applications). TODO, with a `macos-*` key in `latest.json`.

## Where the state lives

iOS: `<App Group container>/state`, the same folder the core uses on Android (`files/state`): settings, the device's keys and enrolment, the API's port and token (`api.json`, mode 0600), logs, the UI's `ui.json`. Both the app and the extension reach it through the App Group.

macOS: the core's state is in the system extension's own Application Support, `Nearspan/state` under root's home in the extension's sandbox container. The folder is fixed in the extension's code; nothing the app sends names a folder, a user or a group, and the root process changes the owner of no file (`sec-shell-rights`). The app keeps only its own `ui.json`, in its App Group container. Moving the app to the Trash should remove its system extension as well (Apple documents that for system extensions; not checked on a Mac yet); the folder stays (TODO: delete it on deactivation, or a "Remove Nearspan" step).

## Memory on iOS

iOS ends a packet tunnel extension that uses more than about 50 MB, and the VPN with it. The core keeps under it like this:

- `SetNetworkExtension(true)` on iOS: the Go garbage collector runs at 50 % (`SetGCPercent(50)`) and under a soft limit of 36 MB (`SetMemoryLimit`), leaving room for what is not Go's heap (the Swift side, thread stacks, the binary's dirty pages).
- The iOS config carries sing-box's `oom-killer` service, which in a Network Extension takes the 50 MB limit by itself and closes connections before the system steps in. Not on macOS, which has no such limit (the macOS library is built for GOOS `ios` as well, so the killer would take the iOS limit there too; the config generator tells the two apart).
- gvisor as the tunnel's stack, as on Android, with sing-box's MTU for a Network Extension (4064).
- The core in the iOS tunnel is a small one (`daemon.Options.Small`): no update checks (the App Store updates the app) and no route reports run there, and its traffic log keeps 500 connections instead of 5000. The statistics stay (one timer, and only after consent: ProAnima Brand's standard asks for them).

The soft limit is not a guarantee: the extension carries the whole core (the API, the services, sing-box and the private network), and Go's limit holds back only the Go heap.

What to measure on a device (Xcode's memory gauge, or `footprint`), and what to turn off if it does not fit, roughly by weight:

1. The private network (Tailscale in sing-box) is the largest part. If the VPN and the private network together do not fit, the private network on iOS may have to be off by default or lighter (no Taildrop).
2. The route statistics kept in memory, and the traffic log if 500 is still too many.
3. The checks of every route (failover probes run through all routes): fewer at once.
4. Large rule sets: they are compiled into the config.
5. The log level: `info`, never `debug`, in the extension.

The app's own core (tunnel off) runs in the app's process, where this limit does not apply.

## The menu bar on macOS

`lib/core/tray.dart` drives it as it drives the Windows tray: the brand's state mark (rule `sys-tray`: the template images `<state>Template.png` from `icons/platform/nearspan/tray/macos`, put into the asset catalog by `packaging/windows/assets/make_assets.py`), the tooltip and the menu (status, connect or disconnect, open, quit). Closing the window keeps the app in the menu bar; the Dock icon and "Open" bring the window back. The Windows-only turning arc and the taskbar overlay have no macOS counterpart: the working mark is the brand's still picture.

## Links

`nearspan:` links from a relay's panel open the app (`CFBundleURLTypes` on both systems), as on Android and Windows: iOS through the scene delegate, macOS through the app delegate. Only `nearspan:` links of at most 8192 characters reach the app, which reads them as untrusted (`EnrollLinks`).

## Building

On a Mac with Xcode, Go (the version of `core/go.mod`) and Flutter (the version of `ci.yml`):

```sh
packaging/apple/build-core.sh       # app/apple/Frameworks/NearspanCore.xcframework
(cd app && flutter pub get)
packaging/apple/build-ios.sh        # the iOS app for a device, unsigned: build/ios/Nearspan-<version>-ios-unsigned.ipa
packaging/apple/check-resigned.sh   # what the app makes of a copy signed with another account
(cd app && flutter build ios --simulator)
packaging/apple/check-simulator.sh  # starts it in a simulator and checks the core; the tunnel does not run there
(cd app && flutter build macos)     # needs signing set up (below) to run
```

CI does the same on `macos-latest` without signing: [apple.yml](../.github/workflows/apple.yml). Each run keeps the iOS app for a device (`nearspan-ios-<version>`) and the pictures the simulator check took (`nearspan-ios-simulator-screens`) for 14 days.

**The unsigned `.ipa`** has the tunnel inside and carries its entitlements in an ad hoc signature. An iPhone does not install it as it is. Signed again with a team of the paid Apple Developer Program it works like the TestFlight build; the tools that sign with a free Apple ID install the app, but Apple gives such an account no Network Extensions, so the VPN cannot start.

Signing with another account changes the ids: the app, the tunnel and the App Group get names of that account. So on iOS the app reads the tunnel's id from the extension inside it, and the app and the tunnel look for a group with "nearspan" in its name in their profiles (`embedded.mobileprovision`) when the one of Info.plist does not open (`NearspanShared.swift`). When a profile has no `packet-tunnel-provider`, or the tool took the extension out, a connect says that this copy is signed without the right to a VPN instead of asking for a permission nobody can give. `check-resigned.sh` runs this code on a copy of the built app with made-up profiles; no such copy has run on an iPhone yet.

**A test build for people who sign it themselves** is a GitHub prerelease with a tag that is not a version (`iphone-<version>-test<N>`): "latest", the download buttons of the site and the update channels of ProAnima Hub all leave it alone. Its file is the artifact of an "Apple" run on exactly the tagged commit. The steps for people are in the [README](../README.md#iphone-installing-by-hand).

`build-ios.sh` also looks for what App Store Connect would refuse: a tunnel with another version than the app, a missing architecture, and a system call that needs a reason without one in `app/apple/PrivacyInfo.xcprivacy` (the privacy manifest of the app and of the tunnel; it also lists what goes to ProAnima Hub, so it changes together with the table in the README).

The macOS step uses `flutter build macos --config-only` and then `xcodebuild` with signing off, because `flutter build macos` signs to run locally and a system extension with its entitlements cannot be signed so.

gomobile builds every Apple slice with `GOOS=ios`, the macOS one with the tag `macos` added (`golang.org/x/mobile/cmd/gomobile/env.go`: GOOS darwin with the tag ios gives broken builds, go.dev/issue/52299). So sing-box takes the macOS library for iOS (`C.IsIos`), which is why the config generator has `macos` apart from `ios`. The library's cgo flags do not travel with the static archive: the Xcode targets link the frameworks they ask for themselves (`-lresolv`, Security, CoreFoundation, SystemConfiguration, Network; UIKit on iOS, IOKit on macOS; the full list is the `#cgo LDFLAGS` lines of the packages `go list -deps` gives).

On Windows only part of this can be checked: `GOOS=darwin go vet` (with and without the tag `macos`) type-checks the Apple files of `core/mobile`, but that is not what gomobile builds; `GOOS=ios` needs cgo and the iOS SDK and runs only on the Mac.

## Not verified without a Mac

CI builds both projects, and `check-simulator.sh` runs the iOS app: its first start, the core in the app with its state in the App Group, a restart, and the port given up in the background and taken again. Everything below is written against the documentation, gomobile's sources and sing-box's own Apple client, not run:

- The rest at run time: the hand-over to the tunnel on iOS, the utun descriptor, routes and DNS of the tunnel, the memory use on iOS; on macOS the extension's state folder under root, a tunnel that stays up with no routes (`NEPacketTunnelNetworkSettings` without addresses), the token by provider message, a second activation request for an extension already active, the menu bar item; links.
- The menu bar marks in the asset catalog (copied from the brand, not looked at on a Mac).
- The signing and the upload to TestFlight.

## Signing and release

### iOS: to TestFlight, without a Mac

[testflight.yml](../.github/workflows/testflight.yml) builds, signs and sends the iOS app; Apple keeps the distribution certificate and signs with it for the API key (cloud signing). All of the preparation is done in a browser, once:

1. The paid Apple Developer Program, and its agreements accepted. For the team's own testers (up to 100 people of the App Store Connect team, no review) an individual account is enough; outside testers and a public link go through Apple's beta review, where the VPN rule below (an organization) can be asked for.
2. [Identifiers](https://developer.apple.com/account/resources/identifiers/list): the App Group `group.net.proanima.nearspan`, then the App IDs `net.proanima.nearspan` and `net.proanima.nearspan.tunnel`, both with Network Extensions and with App Groups set to that group.
3. [App Store Connect](https://appstoreconnect.apple.com/apps): a new iOS app "Nearspan" with the bundle ID `net.proanima.nearspan`.
4. App Store Connect → Users and Access → Integrations: a team key with the role Admin (only that role may use cloud signing). Its `.p8` file can be downloaded once.
5. GitHub → Settings → Environments → `apple-release`: deployments from `main` only, a required reviewer, and the secrets `APPLE_TEAM_ID`, `ASC_KEY_ID`, `ASC_ISSUER_ID` and `ASC_KEY_P8` (the `.p8` file as base64).
6. Actions → TestFlight → Run workflow. Some minutes later the build is in App Store Connect under TestFlight; it asks about encryption (point 6 below), then the testers get it.

The signing and the upload have not run yet: there is no account. What comes before them, the archive, is built and checked by every run of apple.yml.

### The whole list

In this order, once the Apple Developer account exists:

1. **Account.** VPN apps on the App Store must come from a developer enrolled as an organization (App Store Review Guideline 5.4); the studio is an Armenian sole proprietor (ИП), so check whether it can enrol as an organization (it needs a D-U-N-S number) before anything else for iOS. Developer ID for macOS has no such rule.
2. **Identifiers and capabilities.** App IDs `net.proanima.nearspan` and `net.proanima.nearspan.tunnel` for iOS and macOS with Network Extensions and App Groups; the App Group `group.net.proanima.nearspan` (iOS); System Extension for the macOS app.
3. **Profiles.** iOS: none by hand, Xcode makes the App Store profiles for both ids through the API key. macOS: Developer ID profiles for both, because the Network Extension entitlement needs one even outside the store; `packet-tunnel-provider-systemextension` is the value for Developer ID.
4. **Projects.** The team comes from CI, not from the projects; the hardened runtime is already on for the macOS targets.
5. **CI release jobs.** Run by hand in the protected environment `apple-release`, their headers list the secrets: [testflight.yml](../.github/workflows/testflight.yml) for iOS (above) and [apple-release.yml](../.github/workflows/apple-release.yml) for macOS (with the draft's tag and commit; the certificate goes into a temporary keychain, the app is notarized and stapled). Every new action pinned by commit hash (`sec-dep-actions`), the signing material only in the environment's secrets (`sec-upd-key`, `sec-dep-ci`).
6. **Export compliance.** A VPN uses encryption beyond the exempt cases: App Store Connect asks, and `ITSAppUsesNonExemptEncryption` goes into the iOS Info.plist once the answer is known.
7. **Licence notices.** `core/cmd/nearspan-licenses` lists the modules of every build, the iOS and macOS slices of the gomobile library included.
8. **Brand and standard.** Record the new platforms and Swift in `engineering.products.nearspan` and the product's row of `standard.products` in ProAnima Brand (AGENTS.md: "another stack or a new technology is recorded in the brand first"; Swift is in the brand's table of languages).

## GPL v3 and the App Store

Open legal item; nothing goes to the App Store before it is settled.

- Nearspan is GPL-3.0-or-later and embeds sing-box (GPL-3.0-or-later, by SagerNet) and other GPL code it does not own.
- The App Store's terms (usage rules, the device limits, the ban on redistributing) are widely held to add restrictions that GPL v3 forbids (section 10: no further restrictions). In 2011 VLC was taken off the App Store after one of its copyright holders objected; sing-box's own iOS client is in the App Store because its authors hold its copyright.
- For the studio's own code an additional permission under GPL v3 section 7 can allow App Store distribution. For sing-box and the other third-party GPL code only their authors can give such a permission.
- Ways forward, for a lawyer to weigh: ask SagerNet for an App Store exception; publish on iOS only outside the App Store where that is possible (the EU's alternative marketplaces; TestFlight is a beta channel, not distribution); or leave iOS for later. The Developer ID macOS app, distributed outside the App Store, has no such conflict.
- Also relevant to the audience: since 2024 Apple has removed VPN apps from the Russian App Store at the regulator's request.

## Security notes

The trust boundaries this touches, by the rules of ProAnima Brand (`dist/engineering/security.md`):

- `sec-net-listen`: the core's API still listens on 127.0.0.1 only, in the app and in the extension. On iOS the port and the token are a file of the App Group (`api.json`), mode 0600; on macOS they stay in root's folder and reach the app by provider message, only while the core runs. On macOS the core takes a free port when another program holds 47321, so a program that took the port cannot keep the VPN down.
- `sec-shell-ipc`: the provider answers one message only, matched byte for byte, with the core's access file (port and token); the system delivers provider messages only from the app that saved the VPN configuration.
- `sec-input-boundary`, `sec-inj-url`, `sec-shell-links`: links from the system are passed on only when they are `nearspan:` and at most 8192 characters long, and the app parses them as before; `openUrl` opens only http and https addresses with a host, in the system's browser.
- `sec-shell-files`: the macOS app is sandboxed; it reaches its group container and the files the person picks, nothing else.
- `sec-input-boundary`, `sec-shell-files`: on iOS the names in the signing profile and in the extension's Info.plist come from whoever signed the copy. They only choose which tunnel is started and which App Group is opened, never grant anything, and a group without "nearspan" in its name is not used: the other apps of that account in it could read the device's keys.
- `sec-shell-rights`: the only root process is the system extension, which the system starts. It keeps its state in a folder fixed in its code, takes no path, user or group from the app and changes the owner of no file.
- `sec-dep-new`: no new dependency. gomobile and gobind come from `golang.org/x/mobile`, already a tool of `core/go.mod`, at its pinned version; NetworkExtension and SystemExtensions are system frameworks.
- `sec-dep-actions`: the workflow uses only the actions `ci.yml` already pins.
