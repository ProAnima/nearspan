<p align="center">
  <img src="docs/images/header.svg" alt="Nearspan by ProAnima: your devices in one private network, your traffic through your own relay" width="100%">
</p>

<p align="center">
  <b>English</b> · <a href="README.ru.md">Русский</a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/client-free-43D9FF?style=flat-square&labelColor=1B1B1E" alt="Client: free">
  <img src="https://img.shields.io/badge/platforms-Windows%20%C2%B7%20Android%20%C2%B7%20Linux-43D9FF?style=flat-square&labelColor=1B1B1E" alt="Platforms: Windows, Android and Linux">
  <img src="https://img.shields.io/badge/licence-GPL--3.0--or--later-43D9FF?style=flat-square&labelColor=1B1B1E" alt="Licence: GPL-3.0-or-later">
</p>

**Nearspan is a VPN client and a private network in one app.** It joins your computers, phones and tablets into one network you can reach from anywhere, and sends your internet traffic through servers you control. When a route stops answering, Nearspan moves to the next one in seconds, and it comes back to the primary once that is stable again.

- **Remote desktop to your home PC from anywhere**, with no port forwarding and nothing opened to the internet.
- **A connection that holds:** routes in order of priority, failover in seconds, a kill switch when every route is down.
- **Exceptions in one field:** paste a site, a link, an address or an app, and send it direct, through the VPN or nowhere.
- **No server of ours in the middle:** your traffic goes through your relay or your own VPN servers, and your logs stay on your device.

Nearspan is the free client for Windows, Android and Linux, with macOS and iOS on the way. It works with **Nearspan Relay**, the server you run on your own VPS, and with your own VPN servers, Headscale or Tailscale.

<p align="center">
  <img src="docs/images/tour.webp" alt="A short tour of Nearspan: the connect button, a route that fails over to the next one, the devices of the private network, exceptions, the app on a phone and in the light theme" width="880">
  <br><sub>A short tour of the app. The names, addresses and servers are demo data.</sub>
</p>

## Why Nearspan

- **Your computers, from anywhere.** Every device gets a permanent address in your private network. One switch allows remote desktop to a Windows PC from your own devices only; nothing is opened to the internet.
- **A VPN that does not drop.** Routes are kept in order of priority. When one fails, Nearspan moves to the next working route in seconds and comes back to the primary once it is stable again, without cutting open connections.
- **Exceptions in one field.** Paste a link, a domain, an address or an app name and choose direct, through the VPN or blocked. Keep whole lists as sets and pass them around as files.
- **Your servers, your data.** There is no built-in server: traffic goes through your relay or your own servers. The activity log and your rules stay on the device, route health goes only to your relay, and what goes to ProAnima Hub is listed under [Privacy](#privacy).
- **Free and open.** The client is free software under the GNU GPL, with signed updates.

## Features

A short overview; every feature in detail is in [docs/features.md](docs/features.md).

### Connection and routes

- Add a device with your relay's **server address** and a one-time **connection key**, or open the `nearspan://` link from the relay's panel: it fills in both.
- Any connected device can issue a key for the next one: "Devices" → "Add device".
- Routes from the relay (VLESS with REALITY, Trojan, Hysteria2) in a **priority ladder** with automatic failover, return to the primary, flap protection and endless reconnecting with backoff.
- Pin a route by hand, or drag routes to change their priority.
- **Your own routes:** share links of VLESS, VMess, Trojan, Hysteria2, Hysteria, TUIC, AnyTLS and Shadowsocks, Amnezia keys, WireGuard and AmneziaWG configs, whole sing-box, Hiddify, Xray and Clash configs, and subscriptions.
- **Proxies you bought** (SOCKS5, HTTP, HTTPS), for all traffic or for chosen services only; "Check the exit" shows the address and country sites see.
- A relay whose address is blocked is reached through its mirrors and ingress points; the last working settings keep the VPN running if the relay cannot be reached at all.

### Exceptions and rule sets

<p align="center">
  <img src="docs/images/exceptions.png" alt="The Exceptions screen: the field for a new exception, your rules and the rule sets" width="880">
</p>

- One field for sites, links, IP addresses, subnets and apps, with three actions: "Direct", "Via VPN", "Block". Paste a whole list at once.
- **Rule sets:** your own lists of sites, addresses and apps (Windows programs and Android packages) with one action each. Export them to files and import them on another device.
- Sets offered by your relay sit next to yours and can be copied and changed. A single rule wins over every set, your sets win over the relay's.
- On Android, "Apps outside the VPN" for apps that refuse to work when they see a VPN.
- Nothing about a country or a service is built in: the app ships with no sets.

### Private network between devices

<p align="center">
  <img src="docs/images/devices.png" alt="The Devices screen: the devices of the private network with their state, path and latency" width="880">
</p>

- The network of your relay, your own Headscale or the official Tailscale; WireGuard, end to end.
- Devices reach each other directly or, when they cannot, through the relay's servers. The private network works even with every VPN route down.
- "Allow connections to this PC": one click sets up remote desktop with NLA and opens it to your own devices only. "Connect" opens Remote Desktop on Windows and Windows App on Android.
- Online state, path and latency of every device, "Check connection", search and folders.

### Privacy and safety

- **Kill switch:** if every route is down, the internet stays closed until the VPN is back.
- The **activity log** shows which app goes where, by which path and why, and stays on the device for 24 hours.
- Route reports go only to your own relay, without addresses, names or traffic volumes, and can be turned off.
- Diagnostics with the core's log, free of passwords and keys.

### Updates

- New versions come through ProAnima Hub, are **signed**, and are verified against the key built into the app before they install.
- Stable and beta channels; "What is new" shows the release notes.

### Languages and themes

<p align="center">
  <img src="docs/images/home-light.png" alt="The Nearspan home screen in the light theme" width="880">
</p>

- Russian, English, German, French, Spanish, Portuguese (Brazil), Chinese (Simplified), Japanese, Korean, Hindi and Arabic (right to left), the eleven languages of the ProAnima brand; the language follows the system and changes without a restart.
- **Dark and light themes**, or the system's, in two ProAnima palettes: Graphite (the default) and ProAnima. Settings → "Appearance".
- A **guided tour** of every section after the first setup, and again from Settings at any time.
- A tray icon on Windows that shows the state of the VPN; Ctrl+, opens Settings.

## How it works

```mermaid
flowchart LR
  subgraph Devices["Your devices with Nearspan"]
    PC["Windows PC"]
    Phone["Android phone"]
  end
  Relay["Nearspan Relay on your server"]
  Internet(("Internet"))
  Hub["ProAnima Hub"]

  PC -. "private network, WireGuard end to end" .- Phone
  PC -- "VPN routes with failover" --> Relay
  Phone -- "VPN routes with failover" --> Relay
  Relay --> Internet
  PC -. "exceptions: direct" .-> Internet
  Hub -. "signed updates" .-> Devices
```

- **Nearspan** (this repository) runs on each device: a Flutter interface on top of a network core in Go built on sing-box.
- **Nearspan Relay** is a separate, paid product of ProAnima Studio, sold on the studio's site through [ProAnima Hub](https://hub.proanima.net). The operator installs it on their own server. It issues connection keys, sends each device its routes, rule sets and private-network settings, and runs the routes themselves.
- **ProAnima Hub** delivers signed updates of the app.

## Getting started

1. **Download** the latest release from [GitHub Releases](https://github.com/ProAnima/nearspan/releases): `Nearspan-Setup-<version>.exe` for Windows or `Nearspan-<version>.apk` for Android.
2. **Install.**
   - Windows: run the installer. It asks for administrator rights once, because the core runs as a Windows service for every user of the computer. Silent install: `Nearspan-Setup-<version>.exe /S`.
   - Android: open the APK and allow your browser or file manager to install it.
3. **Add the device.** At "How do you connect?" choose "Nearspan Relay server" and enter the server address and the connection key from your relay's panel, or open the `nearspan://` link from the panel, which fills in both. Then press "Add to relay". A key works once and expires in 10 minutes.
4. **Answer one question.** Nearspan asks once whether to send anonymous usage statistics. Nothing is sent until you answer, and "Do not send" weighs the same as "Send statistics".
5. **Connect.** Press the big button on the home screen. On Android, the system asks once for permission to set up a VPN.

No relay yet? Choose "Own server" and paste a link or a config, or "Only a private network" for your own Headscale or Tailscale. You can add the others later in Settings.

> [!NOTE]
> Nearspan 0.3.0 is a clean start. It does not update over ProAnima Bridge or over Nearspan 0.2.0 and earlier: install it fresh and add the device again with a connection key.

### iPhone: installing by hand

There is no App Store or TestFlight version yet, only a [test build](https://github.com/ProAnima/nearspan/releases/tag/iphone-1.0.4-test1). iOS runs nothing that is not signed, so unlike an APK the file is signed with an Apple account of your own while it is being installed.

> [!IMPORTANT]
> **The VPN needs a paid account.** Apple gives the right to a VPN only to members of the paid [Apple Developer Program](https://developer.apple.com/help/account/reference/supported-capabilities-ios). With a free Apple ID Nearspan installs and opens, but neither the VPN nor the private network can start, and it says so when you press Connect. Nobody has run the VPN of this build on an iPhone yet.

1. Download `Nearspan-<version>-ios-unsigned.ipa` to a computer.
2. Sign and install it with a tool for that, for example [Sideloadly](https://sideloadly.io) (Windows, macOS). It is not ours and it asks for your Apple account, so a separate account is the safer choice. Leave the app extensions in: the VPN is one of them.
3. iOS 16 and later: turn on Settings → Privacy & Security → Developer Mode. The switch appears after the first installation.
4. If iOS does not trust the developer, allow the account in Settings → General → VPN & Device Management.

With a free Apple ID the app stops opening after 7 days until it is installed again. A test build does not update itself.

## Platforms

| Platform | State | Package |
| --- | --- | --- |
| Windows 10 and 11 (x64) | available | `Nearspan-Setup-<version>.exe` |
| Android 7.0 and later | available | `Nearspan-<version>.apk` |
| macOS 12 and later | in progress: builds in CI, not released ([docs/apple.md](docs/apple.md)) | |
| iOS 15 and later | test build to sign and install by hand ([how](#iphone-installing-by-hand)); not in the App Store | `Nearspan-<version>-ios-unsigned.ipa` |
| Linux, x86_64 (Ubuntu 22.04, Debian 12, Fedora 36 and later) | available since 1.0.0, without app rules and Remote Desktop ([docs/linux.md](docs/linux.md)) | `nearspan_<version>_amd64.deb`, `nearspan-<version>-1.x86_64.rpm` |
| Linux servers without a desktop, Proxmox VE, virtual machines and containers, x86_64 and arm64 | available since 1.0.3: the private network only, never a VPN ([docs/server.md](docs/server.md)) | `nearspan-server_<version>_amd64.deb`, `nearspan-server-<version>-1.x86_64.rpm`; for arm64 `_arm64.deb`, `.aarch64.rpm` |

<p align="center">
  <img src="docs/images/android.png" alt="The Nearspan home screen on Android" width="320">
</p>

## Privacy

What leaves the device, and to whom:

| What | To whom | When | Turned off by |
| --- | --- | --- | --- |
| Update checks: the version, the system, the architecture, the update channel and a random install ID | ProAnima Hub | Two minutes after start, then every six hours | Not a setting; development builds do not check |
| Anonymous statistics: the same random install ID, version, system, architecture and channel, with the events "launch", "heartbeat" (every five minutes while the core runs) and "updated" | ProAnima Hub | Only if you said yes: off until you answer the question at the first start. Without a connection "launch" and "updated" wait on the device for up to a week | Settings → "Privacy" → "Send usage statistics"; turning it off deletes what waits and gives the installation a new random ID |
| Route reports: for each of the relay's routes, how many checks answered and failed, latency, failure classes and time in use; your own routes only as one anonymous total. No site addresses, names, error texts or traffic volumes | Only the relay that issued the device's settings | Only when that relay asks for them, in windows of 5 to 60 minutes | Settings → "Privacy" → "Send connection health to the server"; turning it off also deletes reports not yet sent |
| Crash reports: what the core said as it stopped and the last lines of its log, cleaned of names, folders, addresses and secrets, with the version, the system, the architecture and the language | ProAnima Hub | After a crash, only when you press "Send the report", or by itself if you chose "Always send" | Settings → "Privacy" → "Crash reports" → "Never send" |
| Enrolment and settings requests, with the device's token | Your relay | When you add the device and when settings are refreshed | Leave the relay |

What stays on the device: the activity log (24 hours), your rules and your own rule sets, the settings and the device's identity. Settings → "Privacy" → "Your data" saves a copy of all of it to a JSON file and deletes it, as on a fresh install. Records of the install ID in ProAnima Hub are deleted on request to the studio. Nearspan has no third-party analytics or advertising.

Other connections the app makes: DNS lookups through the resolvers your relay names (a device without a relay uses public DNS-over-HTTPS resolvers), small connectivity checks through each route, an address lookup through a route when you press "Check the exit", and Tailscale's own servers if you choose Tailscale as your private network.

## Building from source

You need Go (the version in `core/go.mod`) and Flutter (stable, the version in `.github/workflows/ci.yml`). Setup and tests: [CONTRIBUTING.md](CONTRIBUTING.md); the app's own commands: [app/README.md](app/README.md).

```powershell
.\packaging\windows\build.ps1   # the core, the app and build\Nearspan-Setup-<version>.exe
.\packaging\android\build.ps1   # the core as an AAR with gomobile, and build\Nearspan-<version>.apk
```

```powershell
.\packaging\linux\build.ps1     # the core and, in Docker, build\linux\nearspan_<version>_amd64.deb, the .rpm
                                # and the server packages (-ServerOnly: only those)
```

iOS and macOS build on a Mac: [docs/apple.md](docs/apple.md#building).

Every change to `main` is also built in GitHub Actions: the "Packages" workflow keeps the Linux packages, an APK signed with the debug key and the Windows app as a zip, and the "Apple" workflow builds the iOS and macOS apps and keeps the iOS one, all unsigned. An iPhone does not install an unsigned app ([docs/apple.md](docs/apple.md#building)). They are for trying a change; the releases are the signed builds from ProAnima Hub.

<details>
<summary>The Windows installer, versions and third-party licences</summary>

The installer is ProAnima Setup, the shared installer of the studio: its code is in `proanima-brand\setup` (checked out next to this repository, or `-Brand <path>`), what it does for Nearspan is in `packaging\windows\setup.toml`, and it needs Rust (cargo). It puts the app into `C:\Program Files\Nearspan` and registers the `Nearspan` service, which starts with Windows, connects on its own and restarts after a crash; its data is in `%ProgramData%\Nearspan\state`, readable only by SYSTEM and administrators. Running a newer installer updates the app and keeps the device's enrolment and settings. Uninstall from Settings → Apps.

One number names a release: `version:` in `app/pubspec.yaml`, as `X.Y.Z+build`. The packaging scripts read it from there and give it to the core, the installer and the packages. The app shows it in Settings → About from `app/lib/core/app_info.dart`; a test keeps the two equal. A release adds a `## [X.Y.Z]` section to [CHANGELOG.md](CHANGELOG.md), which becomes its release notes. `nearspan-core version` prints the version of the core; a local build says `dev`.

The Go modules of the core are listed in `app/assets/licenses/core.json`, written by `core/cmd/nearspan-licenses` at every build; a test fails when the file no longer matches what the build links.

```powershell
cd core; go run ./cmd/nearspan-licenses -out ..\app\assets\licenses\core.json
```

</details>

## Documentation

| Document | What it covers |
| --- | --- |
| [docs/features.md](docs/features.md) | Every feature in detail |
| [docs/architecture.md](docs/architecture.md) | The design: the private network, failover, exceptions, the activity log |
| [docs/mcp.md](docs/mcp.md) | Letting an AI agent (Claude Desktop, Claude Code) look at and tune the VPN |
| [docs/contracts/client-config-v1.md](docs/contracts/client-config-v1.md) | What the app expects from a relay, enrolment and `nearspan://` links |
| [docs/contracts/rule-set-v1.md](docs/contracts/rule-set-v1.md) | The rule set file format and its import and export |
| [app/README.md](app/README.md) | Building and testing the app |
| [CHANGELOG.md](CHANGELOG.md) | What changed in each release |
| [CONTRIBUTING.md](CONTRIBUTING.md) | How to take part |
| [SECURITY.md](SECURITY.md) | How to report a vulnerability, privately and not in a public issue |

## Licence

Nearspan is free software: you can redistribute it and modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License or, at your option, any later version. It is distributed in the hope that it will be useful, but without any warranty. The full text is in [LICENSE](LICENSE) and in the app: Settings → About → Licence.

The network core is built on [sing-box](https://github.com/SagerNet/sing-box) (GPL-3.0-or-later) and on modified copies of two modules, kept in `core/third_party` with their own licences: `tailscale` (the sing-box fork) and `amneziawg-go`. Nearspan is not sing-box and is not endorsed by its authors. The licences of everything the program is built from are in the app: Settings → About → Third-party licences.

The licence comes with additional terms under its section 7, in [ADDITIONAL-TERMS.md](ADDITIONAL-TERMS.md): every copy keeps the notice "Based on Nearspan by ProAnima Studio" and the trademark notice, a modified version carries a name of its own and says it is modified, and the names **Nearspan™** and **ProAnima™** and their marks are not licensed. What is allowed without asking is in [TRADEMARKS.md](TRADEMARKS.md). Please do not publish forks: open an issue or a pull request here instead.

Nearspan and ProAnima are trademarks of ProAnima Studio.

---

<p align="center">
  <b>Nearspan</b> by ProAnima<br>
  © 2026 ProAnima Studio
</p>
