# Nearspan

by ProAnima

Nearspan joins your devices into a private network and connects them through your own relay. You reach your home computer from anywhere, over RDP and without port forwarding, and the traffic you choose goes through your server while the rest stays direct.

Nearspan is the free client. It runs on Windows, Linux, Android and iOS and connects to a Nearspan Relay, the server you run on your own VDS. There is no built-in server: to add a device, enter your relay's address and a connection key from its panel, or open the link the panel gives you.

Status: pre-release. Until December 2026 the app was called ProAnima Bridge; this repository is a clean start and does not update over those copies or over Nearspan 0.2.0.

## Platforms

| Platform | State | Package |
| --- | --- | --- |
| Windows 10 and 11 (x64) | works | installer, `packaging/windows` |
| Android 8 and later | works | APK, `packaging/android` |
| Linux (x64) | planned | `.deb` and AppImage |
| iOS | planned | App Store |

## How it is built

| Folder | What it is |
| --- | --- |
| `app/` | The interface in Flutter, one code base for every platform |
| `core/` | The network core in Go: the VPN engine (sing-box), the private network (Tailscale's protocol), routing and failover between routes, the local API the app talks to |
| `packaging/` | Build and release scripts for each platform |
| `docs/` | The architecture and the contract with the relay |

The design is in [docs/architecture.md](docs/architecture.md), and what the app expects from a relay is in [docs/contracts](docs/contracts).

## Building

You need Go (the version in `core/go.mod`) and Flutter (stable, the version in `.github/workflows/ci.yml`). [CONTRIBUTING.md](CONTRIBUTING.md) explains how to set up and test.

### Windows

```powershell
.\packaging\windows\build.ps1
```

The script builds the core and the app and packs them into `build\Nearspan-Setup-<version>.exe`. The installer is ProAnima Setup, the shared installer of the studio: its code is in `proanima-brand\setup` (checked out next to this repository, or `-Brand <path>`), what it does for Nearspan is in `packaging\windows\setup.toml`, and it needs Rust (cargo).

The installer puts the app into `C:\Program Files\Nearspan` and registers the `Nearspan` service. The service starts with Windows, connects on its own and restarts after a crash; its data is in `%ProgramData%\Nearspan\state`, readable only by SYSTEM and administrators. Running a newer installer updates the app and keeps the device's enrollment and settings. Silent install: `Nearspan-Setup-<version>.exe /S`. Uninstall from Settings → Apps.

### Android

```powershell
.\packaging\android\build.ps1
```

Builds the core as an AAR with gomobile and the app as `build\Nearspan-<version>.apk`.

## Version

One number names a release: `version:` in `app/pubspec.yaml`, as `X.Y.Z+build`. The packaging scripts read it from there and give it to the core, the installer and the packages. The app shows it in Settings → About from `app/lib/core/app_info.dart`; a test keeps the two equal. A release adds a `## [X.Y.Z]` section to [CHANGELOG.md](CHANGELOG.md), which becomes its release notes. `nearspan-core version` prints the version of the core; a local build says `dev`.

## Licence

Nearspan is free software: you can redistribute it and modify it under the terms of the GNU General Public License as published by the Free Software Foundation, either version 3 of the License or, at your option, any later version. It is distributed in the hope that it will be useful, but without any warranty. The full text is in [LICENSE](LICENSE) and in the app: Settings → About → Licence.

© 2026 ProAnima Studio.

The network core is built on [sing-box](https://github.com/SagerNet/sing-box) (GPL-3.0-or-later) and on modified copies of two modules, kept in `core/third_party` with their own licences: `tailscale` (the sing-box fork) and `amneziawg-go`. Nearspan is not sing-box and is not endorsed by its authors.

The licences of everything the program is built from are in the app: Settings → About → Third-party licences. The Go modules of the core are listed in `app/assets/licenses/core.json`, written by `core/cmd/nearspan-licenses` at every build; a test fails when the file no longer matches what the build links.

```powershell
cd core; go run ./cmd/nearspan-licenses -out ..\app\assets\licenses\core.json
```

## Contributing and security

How to take part: [CONTRIBUTING.md](CONTRIBUTING.md). How to report a vulnerability: [SECURITY.md](SECURITY.md), not in a public issue.
