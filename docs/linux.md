# Nearspan on Linux

Nearspan for Linux is the same app and core as on Windows: the Flutter app
(GTK runner in `app/linux`) shows the state and the settings, and
`nearspan-core` runs as a system service that keeps the VPN, the private
network and the kill switch up for every user of the computer.

For a server, a hypervisor or a virtual machine without a desktop there is a
package of its own, `nearspan-server`, for x86_64 and arm64: the private network
only, never a VPN ([server.md](server.md)).

## What is supported

- **x86_64**, glibc 2.35 or newer: Ubuntu 22.04 and later, Debian 12 and
  later, Linux Mint 21 and later, Fedora 36 and later, and the distributions
  built on them. The app is built on Ubuntu 22.04 for that reason.
- **Packages:** `nearspan_<version>_amd64.deb` (Debian, Ubuntu, Mint) and
  `nearspan-<version>-1.x86_64.rpm` (Fedora, RHEL-like). Each updates itself
  with its own format.
- **systemd** is required: the core is the `nearspan.service` unit.
- **Tray icon:** a StatusNotifierItem through libayatana-appindicator3. KDE,
  Xfce, Cinnamon, MATE and Budgie show it as is; Ubuntu's GNOME shows it with
  its AppIndicator extension (on by default). On Fedora's GNOME the .rpm
  brings the "AppIndicator and KStatusNotifierItem Support" extension and the
  app turns it on for the user at its first start under GNOME, once (turned
  off afterwards, it stays off); GNOME Shell takes an extension installed
  while it runs at the next sign-in. The mark is white on a dark panel and
  dark on a light one: KDE's colour scheme says which, GNOME's, Cinnamon's
  and Budgie's panels are dark, and Xfce's or MATE's follow the GTK theme.
  The icon's menu has Connect or Disconnect (the VPN itself), Open and Quit
  (the window and the icon; the VPN keeps running). With no tray,
  closing the window ends the app (the VPN keeps running in the service),
  and the app started at sign-in shows its window after 15 seconds instead
  of staying hidden.
- **Trusted Wi-Fi** reads the network from NetworkManager (`nmcli`); without
  NetworkManager every network counts as unknown.

## Installed files

| Path | What |
| --- | --- |
| `/opt/nearspan/` | the app (Flutter bundle) and `nearspan-core` |
| `/usr/bin/nearspan`, `/usr/bin/nearspan-core` | links to them |
| `/usr/lib/systemd/system/nearspan.service` | the service |
| `/usr/share/applications/net.proanima.nearspan.desktop` | the menu entry and the `nearspan:` link handler |
| `/usr/share/icons/hicolor/<n>x<n>/apps/net.proanima.nearspan.png` | the icon |
| `/var/lib/nearspan/state/` | the core's state and `core.log`, root only (0700) |
| `/run/nearspan/access/<uid>.json` | each signed-in user's access file |
| `~/.config/nearspan/ui.json` | the app's own choices (language, theme) |
| `/etc/xdg/autostart/net.proanima.nearspan.desktop` | the tray icon at sign-in, for every user |
| `~/.config/autostart/net.proanima.nearspan.desktop` | the user's own "Start with the system" (off: `Hidden=true`) |

Removing the package stops the service and removes the kill switch's
firewall table; purging the .deb (or removing the .rpm) removes
`/var/lib/nearspan` as well.

## How it works

**Access.** The service reads the signed-in users from logind
(`/run/systemd/users/<uid>`, sessions that are active or online, every three
seconds; the login screen's own user, whose session is a "greeter" one, is
left out) and writes each one an access file with a key of their own:
`/run/nearspan/access` is `0711 root`, each file `0400` and owned by its user,
so a user can read only their own. Root and members of `sudo`, `wheel` or
`admin` (from `/etc/group`; groups from LDAP or SSSD are not seen) are
administrators, as on Windows.

**Kill switch.** An nftables table `inet nearspan` with an output chain whose
policy is drop. It lets out: loopback, the VPN interface (`nearspan-tun`), the
core itself (its cgroup v2), DNS to the private network's resolver, then the
ranges it allows (the local network, the private network's addresses, so
the mesh keeps working). Where the kernel cannot match a cgroup (no
`nft_socket`, as in WSL2's kernel, or cgroup v1) the core is matched by its
user instead: every process of root then gets out, which root could arrange
anyway; the core log says when this happens. A forward chain holds what the
computer passes on for others the same way (containers, virtual machines
behind NAT, a shared hotspot), without the core's rule. Should another
program remove the table (`nft flush ruleset`, a restart of
`nftables.service`, a firewall manager), the core sees it within seconds and
puts it back. The table is replaced in one transaction and removed whenever
the core stops (`ExecStopPost=nearspan-core service release`), after a crash
too: as on Windows, where the filters live in a dynamic WFP session, a core
that crashed never leaves the computer cut off. The service starts it again
after three seconds, as often as it takes, and it sets the kill switch up
again.

**Updates.** The core downloads the package named in `latest.json`
(`linux-x86_64-deb` or `linux-x86_64-rpm`), checks its signature like on
every platform, and installs it in a unit of its own (`systemd-run`), so the
install outlives the service's restart: with `apt-get` (which waits up to
five minutes for another package tool's lock and installs new dependencies)
or `dnf`, else `dpkg -i` or `rpm -U`. The package's scripts restart the
service; the app waits for the new core to answer, then quits and a small
script starts the new app. A failed install leaves the old version running,
the app open with the error, and what the package tool said in `core.log`.
An upgrade restarts the service only if it runs: one an administrator
disabled or stopped stays so.

## Not on Linux yet

- App rules match Windows programs and Android packages; on Linux they match
  nothing yet.
- Remote Desktop: the "Connect" button is not shown on Linux, and "Allow
  connections to this PC" is Windows only.
- arm64.

## Building

`packaging/linux/build.ps1` (Windows, Docker Desktop) builds the core for
Linux here, the server packages (`-ServerOnly` stops there), then the app and
both packages in the image of `packaging/linux/Dockerfile`; the packages land in
`build/linux/`.
`packaging/release.ps1` runs it, signs the packages and adds them to
`latest.json`.
