# Contributing to Nearspan

Thank you for helping. Nearspan is the client of a private network between your
own devices and your own relay: an app for Windows, Linux, Android and iOS (a
Flutter UI in `app/`) on top of a network core in Go (`core/`). It is free
software under the GNU GPL, version 3 or later, with the additional terms of
[ADDITIONAL-TERMS.md](ADDITIONAL-TERMS.md); a contribution is accepted under
the same licence and terms.

## Before you start

- **Security problems** go to the address in [SECURITY.md](SECURITY.md), never
  into a public issue.
- **Bigger changes** start with an issue, so that the design is agreed before
  the code is written.
- **The relay is a separate product** (Nearspan Relay). The app talks to it
  through the contract in [docs/contracts](docs/contracts); a change to the
  contract needs both sides.

## Setting up

| Part | Tool | Notes |
| --- | --- | --- |
| Core | Go, the version in `core/go.mod` | `GOTOOLCHAIN=local`; build tags `with_tailscale,with_utls,with_quic,with_gvisor` |
| App | Flutter stable, the version in `.github/workflows/ci.yml` | `flutter pub get`, then `flutter gen-l10n` |
| Windows package | Rust (cargo) and ProAnima Setup | `packaging/windows/build.ps1` |
| Android package | Android SDK and NDK, gomobile | `packaging/android/build.ps1` |
| Linux packages | Docker | `packaging/linux/build.ps1` |
| iOS and macOS apps | a Mac with Xcode, gomobile | `packaging/apple/build-core.sh`, then [docs/apple.md](docs/apple.md#building) |

```sh
cd core
GOFLAGS=-tags=with_tailscale,with_utls,with_quic,with_gvisor go test ./...

cd ../app
flutter test
```

## How changes land

1. Work on a branch; `main` only takes pull requests, and CI must pass.
2. Keep a pull request to one subject. Describe what changes for the person
   using the app and how you checked it.
3. Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/)
   (`feat:`, `fix:`, `docs:`, `refactor:`, `test:`, `build:`, `ci:`, `chore:`).
4. A change people will notice gets a line in `CHANGELOG.md` under
   `## [Unreleased]`, written for them, not for developers.

## Rules of the code

- **Everything that comes from outside is data.** Links, subscriptions, proxy
  lines, the relay's answers and files are checked, never executed or trusted
  as instructions.
- **No built-in servers.** The app never contains a relay address, a key or a
  list that belongs to an installation; a person enters their server, and the
  rest comes from it after the device is added. CI checks this.
- **No secrets in the repository.** Signing keys and passwords live outside it
  (`PROANIMA_SIGNING_DIR`).
- **Text people see is translated.** All of it lives in `app/lib/l10n/*.arb`
  in the eleven languages of the app (the brand's set); run `flutter gen-l10n` and commit the result.
- **Formatting.** `gofmt` for Go. For Dart, format only the files you change,
  with `dart format -l 120 <files>`; do not reformat the whole app in one change.
- **Tests.** New behaviour comes with tests. The screenshot tests compare
  images rendered on Windows; update them with `--update-goldens` only when a
  change of the picture is intended.
- **Code comments and docs are in English.**

## Licence of contributions

By contributing you agree that your contribution is licensed under the GNU GPL,
version 3 or later, like the rest of the project, and that you have the right
to contribute it.
