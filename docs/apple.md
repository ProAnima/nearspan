# Nearspan on iPhone, iPad and Mac

Status on 12 December 2026: the code and the Xcode projects are in the repository and a GitHub Actions workflow ([apple.yml](../.github/workflows/apple.yml)) builds both apps unsigned on a macOS runner. Nothing has run on a device yet: there was no Mac when this was written, and a packet tunnel does not run in the iOS simulator at all. Signing, notarization and the App Store come later ([Signing and release](#signing-and-release)), and one legal question comes before the App Store ([GPL v3 and the App Store](#gpl-v3-and-the-app-store)).

## The shape

| Target | Bundle id | What it is |
| --- | --- | --- |
| iOS app | `net.proanima.nearspan` | The Flutter app (`app/ios`, Runner) |
| iOS packet tunnel | `net.proanima.nearspan.tunnel` | An app extension, `NearspanTunnel.appex` in the app's `PlugIns` |
| macOS app | `net.proanima.nearspan` | The Flutter app (`app/macos`, `Nearspan.app`) with a menu bar item |
| macOS packet tunnel | `net.proanima.nearspan.tunnel` | A system extension, `net.proanima.nearspan.tunnel.systemextension` in `Contents/Library/SystemExtensions`, for Developer ID distribution outside the App Store |

App Group, shared by the app and its tunnel: `group.net.proanima.nearspan` on iOS, `<team id>.net.proanima.nearspan` on macOS (the team id comes in front there, `$(TeamIdentifierPrefix)`; in an unsigned build it is empty). The value reaches the Swift code through the `NearspanAppGroup` key of each Info.plist.

Entitlements:

| Target | File | Entitlements |
| --- | --- | --- |
| iOS app | `app/ios/Runner/Runner.entitlements` | Network Extensions (`packet-tunnel-provider`), App Groups |
| iOS tunnel | `app/apple/Tunnel/iOS/Tunnel.entitlements` | the same |
| macOS app | `app/macos/Runner/{DebugProfile,Release}.entitlements` | App Sandbox, network client and server (the core listens on 127.0.0.1), App Groups, Network Extensions (`packet-tunnel-provider-systemextension`), System Extension install, user-selected files read/write (rule set import and export) |
| macOS tunnel | `app/apple/Tunnel/macOS/Tunnel.entitlements` | App Sandbox, network client and server, App Groups, Network Extensions (`packet-tunnel-provider-systemextension`) |

Where the code is:

| Path | What |
| --- | --- |
| `app/apple/Shared/` | Swift both the app and the tunnel compile: the names above, the state folder, the device name, the default-network monitor (`NWPathMonitor`) |
| `app/apple/App/CoreHost.swift` | The app's side, iOS and macOS: the channels `nearspan/core` and `nearspan/links` (the same as Android's MainActivity.kt), the core while the tunnel is off, the VPN configuration, the hand-over, the macOS system extension activation |
| `app/apple/App/StatusItem.swift` | macOS: the menu bar item, the channel `nearspan/tray` (the same as the Windows tray) |
| `app/apple/Tunnel/` | `PacketTunnelProvider.swift` for both systems, `iOS/` and `macOS/` with each one's Info.plist and entitlements, `macOS/main.swift` (a system extension is a process of its own) |
| `app/ios`, `app/macos` | The Flutter runners (`flutter create`), with the tunnel targets added to their Xcode projects |
| `core/mobile` | The gomobile library, now also for Apple: `fd_darwin.go` (the utun descriptor), `kind_iphone.go`, `kind_macos.go`, `SetNetworkExtension`, `SetStateOwner` |
| `core/configgen` | The platforms `ios` and `macos` |
| `packaging/apple/build-core.sh` | gomobile bind into `app/apple/Frameworks/NearspanCore.xcframework` (not in git) |

The Dart side needs almost nothing of its own: iOS and macOS answer the same channel as Android (`lib/core/android_bridge.dart`), `lib/main.dart` treats them like Android (the core inside the app, its token in the state folder), and macOS shows the tray state of `lib/core/tray.dart` in the menu bar.

## How the core runs

On Android the core runs in the app's process and the VPN service only hands it a file descriptor. Apple does not allow that: the tunnel's packets reach only the packet tunnel provider, a process of its own, and iOS suspends the app in the background. So on Apple the core has **one home at a time**:

- **Tunnel off**: the core runs in the app, as on Android, and serves the local API on 127.0.0.1:47321. The UI can read and change everything.
- **Tunnel on**: the core runs in the packet tunnel provider, on the same state folder and the same port. The UI does not notice the move, apart from a moment while the API is down and a new token (the client reads it again on a 401, as it does after a Windows service restart).

The hand-over, for a connect from the UI (and for turning on the always-on private network):

1. `AppState` calls `beforeConnect`, which on Apple is `prepareVpn` on the channel.
2. macOS: the system extension is activated (`OSSystemExtensionRequest`; the person allows it once in System Settings → Privacy & Security; the app must run from `/Applications`).
3. The VPN configuration (`NETunnelProviderManager`) is saved; the first time the system asks the person. Its `providerConfiguration` carries the state folder, the device name and, on macOS, the user's uid and gid.
4. The app stops its core, starts the tunnel and waits until the API answers again (up to 30 s).
5. The provider calls `SetNetworkExtension(true)` and `Start` with the same folder. It retries while the port is still taken (20 s).
6. The UI's `connect` reaches the extension's core, which opens the tunnel interface: `OpenTun` sets `NEPacketTunnelNetworkSettings` (addresses, routes, DNS, MTU) and finds the utun descriptor (`TunnelFileDescriptor`); the engine reads and writes a copy of it. Only now does the system show the VPN as connected. If the core asks for nothing within 60 s, the start fails.
7. When the VPN and the private network are both off, the core says so (`Hold(false)`); 3 s later the provider ends the tunnel, the app sees the status change and starts its own core again.

The app also stops its core whenever the tunnel is connecting or connected (it was started from the system's settings, say), and on iOS when it goes to the background: a suspended app keeps its sockets, and the extension could not take the port.

What does not work yet, and why:

- A start the core begins by itself while it runs in the app (auto-connect at launch, the always-on private network after a restart of the app) fails with "VPN permission is not granted": the app's core has no tunnel to give. The person presses Connect. TODO: connect on demand (`onDemandRules`) from the auto-connect setting, and a hand-over at launch.
- The kill switch: Android and Windows block outside the VPN; on Apple the equivalent is `includeAllNetworks` of the VPN configuration. TODO.
- App rules and "apps outside the VPN": a packet tunnel is not told which app a connection belongs to. The config generator leaves app rules out on Apple.
- The private network alone (VPN off) routes only its own ranges; the system's DNS stays as it is, so device names of the private network do not resolve there yet (TODO: its domain as `matchDomains`).
- Updates: the core's own updater finds nothing for `ios` or `macos` on the Hub, and the app does not answer `installUpdate`. iOS updates come from the App Store; for the Developer ID Mac app a signed update path is still to choose (the Hub's signed releases, as on Windows, or Sparkle).
- Notifications: none are sent on Apple, so none are asked for.
- Remote Desktop: the address goes to the clipboard; opening Microsoft's Windows App is TODO.
- Rule set export on iOS (already a TODO in `rule_set_files.dart`).

## Where the state lives

`<App Group container>/state`, the same folder the core uses on Android (`files/state`) and Windows (`%ProgramData%\Nearspan\state`): settings, the device's keys and enrolment, the API token (`api.token`, mode 0600), logs, the UI's `ui.json`. Both the app and the extension reach it through the App Group.

macOS: the system extension runs as root, and root's App Group container is not the user's. So the app passes its own folder in `providerConfiguration`, and the extension's core hands every file to the user (`SetStateOwner`: the token at once, everything else when the core stops), so that the app's core, which runs as the user, can read and write them again. To check on a Mac: that the sandbox of a system extension lets it into the user's group container (sing-box's own macOS client does the same); if it does not, the state moves to a folder both can reach and the app's core reads it through the extension.

## Memory on iOS

iOS ends a packet tunnel extension that uses more than about 50 MB, and the VPN with it. The core keeps under it like this:

- `SetNetworkExtension(true)` on iOS: the Go garbage collector runs at 50 % (`SetGCPercent(50)`) and under a soft limit of 36 MB (`SetMemoryLimit`), leaving room for what is not Go's heap (the Swift side, thread stacks, the binary's dirty pages).
- The iOS config carries sing-box's `oom-killer` service, which in a Network Extension takes the 50 MB limit by itself and closes connections before the system steps in. Not on macOS, which has no such limit (the macOS library is built for GOOS `ios` as well, so the killer would take the iOS limit there too; the config generator tells the two apart).
- gvisor as the tunnel's stack, as on Android, with sing-box's MTU for a Network Extension (4064).

What to measure on a device (Xcode's memory gauge, or `footprint`), and what to turn off if it does not fit, roughly by weight:

1. The private network (Tailscale in sing-box) is the largest part. If the VPN and the private network together do not fit, the private network on iOS may have to be off by default or lighter (no Taildrop).
2. The traffic log and the route statistics kept in memory: smaller windows on iOS.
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
packaging/apple/build-core.sh              # app/apple/Frameworks/NearspanCore.xcframework
cd app
flutter build ios --simulator --no-codesign  # builds; the tunnel does not run in the simulator
flutter build macos                          # needs signing set up (below) to run
```

CI does the same on `macos-latest` without signing: [apple.yml](../.github/workflows/apple.yml). The macOS step uses `flutter build macos --config-only` and then `xcodebuild` with signing off, because `flutter build macos` signs to run locally and a system extension with its entitlements cannot be signed so.

The Go side is checked on Windows too: `GOOS=darwin go vet` (with and without the tag `macos`) covers the Apple files of `core/mobile`; `GOOS=ios` needs cgo and runs only on the Mac.

## Not verified without a Mac

Everything below is written against the documentation and sing-box's own Apple client, not run:

- That both Xcode projects build: the tunnel targets were added to the generated `project.pbxproj` files by hand (the first CI run is the check), the Swift signatures of the gomobile protocols (`MobilePlatformProtocol`, `MobileNetworkListenerProtocol`), and the link flags the Go library needs (`-lresolv`, Security, CoreFoundation, SystemConfiguration).
- Everything at run time: the hand-over, the utun descriptor, routes and DNS of the tunnel, the memory use on iOS, the system extension's access to the user's group container, the file ownership hand-back on macOS, the menu bar item, links.
- The app icons and menu bar marks in the asset catalogs (copied from the brand, not looked at on a Mac).

## Signing and release

In this order, once the Apple Developer account exists:

1. **Account.** VPN apps on the App Store must come from a developer enrolled as an organization (App Store Review Guideline 5.4); the studio is an Armenian sole proprietor (ИП), so check whether it can enrol as an organization (it needs a D-U-N-S number) before anything else for iOS. Developer ID for macOS has no such rule.
2. **Identifiers and capabilities.** App IDs `net.proanima.nearspan` and `net.proanima.nearspan.tunnel` for iOS and macOS with Network Extensions and App Groups; the App Group `group.net.proanima.nearspan` (iOS); System Extension for the macOS app.
3. **Profiles.** iOS: App Store (and development) profiles for both ids. macOS: Developer ID profiles for both, because the Network Extension entitlement needs one even outside the store; `packet-tunnel-provider-systemextension` is the value for Developer ID.
4. **Projects.** `DEVELOPMENT_TEAM` in both projects (or from CI), manual signing for release builds, and the hardened runtime (already on for the macOS targets).
5. **CI release job.** In a protected environment, on a tag only: import the certificates into a temporary keychain, build signed, notarize the macOS app (`xcrun notarytool submit --wait`, then `xcrun stapler staple`), upload the iOS build to TestFlight, delete the keychain. The steps are listed at the end of [apple.yml](../.github/workflows/apple.yml); every new action pinned by commit hash (`sec-dep-actions`), the signing material only in the environment's secrets (`sec-upd-key`, `sec-dep-ci`).
6. **Export compliance.** A VPN uses encryption beyond the exempt cases: App Store Connect asks, and `ITSAppUsesNonExemptEncryption` goes into the iOS Info.plist once the answer is known.
7. **Licence notices.** `core/cmd/nearspan-licenses` lists the modules of the Windows and Android builds; add the iOS and macOS targets before an Apple release so About lists what those builds link.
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

- `sec-net-listen`: the core's API still listens on 127.0.0.1 only, in the app and in the extension; the token is a file of the App Group, mode 0600.
- `sec-input-boundary`, `sec-inj-url`, `sec-shell-links`: links from the system are passed on only when they are `nearspan:` and at most 8192 characters long, and the app parses them as before; `openUrl` opens only http and https addresses with a host, in the system's browser.
- `sec-shell-files`: the macOS app is sandboxed; it reaches its group container and the files the person picks, nothing else.
- `sec-shell-rights`: the only root process is the system extension, which the system starts; it hands the state files back to the user.
- `sec-dep-new`: no new dependency. gomobile and gobind come from `golang.org/x/mobile`, already a tool of `core/go.mod`, at its pinned version; NetworkExtension and SystemExtensions are system frameworks.
- `sec-dep-actions`: the workflow uses only the actions `ci.yml` already pins.
