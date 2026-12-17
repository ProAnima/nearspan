# Names and marks

Nearspan's code is free software under the GNU General Public License, version 3 or later ([LICENSE](LICENSE)). The licence covers copyright in the code. It gives no rights to the names and marks of ProAnima Studio: GPL v3 section 7(e) lets a licensor decline to grant rights under trademark law, and ProAnima Studio does so in [ADDITIONAL-TERMS.md](ADDITIONAL-TERMS.md), together with the attribution notice every copy keeps and the marking of modified versions. This file says what that means in practice.

The studio asks you not to publish forks: send fixes and features here instead, so they reach everyone with signed updates.

## The names and marks

- the names **Nearspan**, **Nearspan Relay**, **ProAnima** and **ProAnima Hub**;
- the Nearspan mark and the ProAnima mark: `app/assets/brand/`, the app icons in `app/android`, `app/ios`, `app/macos`, `app/linux` and `app/windows`, the tray marks in `app/assets/tray/`, `packaging/linux/icons/`, `packaging/windows/assets/` and `docs/images/header.svg`.

The fonts Inter and JetBrains Mono in the app are not among them: they are under the SIL Open Font License, which travels with them.

## What you can do without asking

- Build Nearspan from this repository and use it yourself, at home or at work.
- Pass on the official builds, unchanged, as ProAnima Studio publishes them.
- Say truthfully what your work is: "based on Nearspan", "a fork of Nearspan", "works with Nearspan Relay".
- Change the code and send the change back here as a pull request.

## What needs written permission

- Passing on a changed build under the name Nearspan or with the marks above, or a build of this code under a name confusingly similar to it.
- Using the names or the marks in a way that suggests ProAnima Studio made, checked or endorses something it did not: a product, a service, a relay, a store listing, a domain or an account name.

## If you publish a fork

Before you pass your build on to anyone:

1. Give it a name of your own and replace every mark listed above. Keep the attribution notice of [ADDITIONAL-TERMS.md](ADDITIONAL-TERMS.md) in its About screen and its documentation, and say it is a modified version of Nearspan.
2. Change the identifiers the systems use: the application id and bundle id `net.proanima.nearspan` (with `.tunnel`), the App Group, the Windows service and the Linux service `nearspan`, the `nearspan:` link scheme and the install folders, so your build does not take the place of an installed Nearspan.
3. Point updates, statistics, feedback and crash reports away from ProAnima Hub (`HubURL` in `core/update/defaults.go`, `hub` in `app/lib/theme/proanima_tokens.dart`, the links in `app/lib/core/app_info.dart`), and build in your own update signing key. The official key signs only ProAnima Studio's releases, and the Hub takes reports only about them.

GPL v3 still applies to your fork in full: pass on its source with it, under the same licence.

## Asking

Write to **info@proanima.net** with "Nearspan name" in the subject.

<sub>© 2026 ProAnima Studio. ProAnima Studio is a trade name of Ian Panaev, Individual Entrepreneur (Republic of Armenia).</sub>
