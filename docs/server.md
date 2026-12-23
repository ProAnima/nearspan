# Nearspan on a server

The package `nearspan-server` puts a machine without a desktop into your
private network: a hypervisor, a virtual machine, a container, a server at a
hosting company. It has no window and no VPN. You join with one command and
reach the machine from your other devices by its private address.

A computer with a desktop needs the package `nearspan` instead
([linux.md](linux.md)). The two do not install next to each other.

## What it never does

A VPN on a server cuts off the people who manage it, and a kill switch on a
hypervisor cuts off its virtual machines. So a server install is **the private
network only**. It never:

- starts a VPN, changes the default route or takes the machine's traffic;
- turns the kill switch on or adds a firewall rule of any kind;
- changes the system's DNS;
- passes on traffic for other machines, accepts routes from the network or
  uses an exit node.

The core refuses all of this itself, whoever asks: the local API answers 409
with the code `server_mode` to every call that would change more than the
private network, and so do the tools of the MCP server ([mcp.md](mcp.md)). A
server cannot make keys for other devices either. The mode is kept in the state
folder (the file `server-mode`), so a restart, an update, new settings from the
relay or a state folder copied from a desktop do not change it. If the mark
cannot be read, the core counts as a server.

The relay can turn the mode on and never off: when it says that this device is a
server (`device.kind`), the core of any computer becomes a server install and
stays one.

What does change on the machine: a network interface `nearspan-mesh` with the
machine's private addresses, and routes through it to the addresses of your
other devices (all within `100.64.0.0/10` and `fd7a:115c:a1e0::/48`). Leaving
the network takes both away.

Two things follow from this:

- Names of the private network do not resolve on the server, since its DNS is
  left alone. Use the addresses that `nearspan-core status` shows. Your other
  devices still find the server by name.
- Everything the server listens on for all addresses can be reached from the
  private network, as far as the policy of your Headscale allows. To narrow it,
  set rules for the interface `nearspan-mesh` in the server's own firewall.

The names of the relay, of Headscale and of the relay's routes are asked of the
machine's own DNS first (`/etc/hosts` counts too). When it fails or says nothing
for a second, a public DNS server is asked as well: for Headscale and the routes
the one the relay names, over HTTPS. So a name that only your own network knows
works, also behind a firewall that lets nothing else out, and a public server
sees a name only when the machine's DNS did not give it in time.

## What is supported

x86_64 and arm64 with systemd: Debian 12 and later, Ubuntu 22.04 and later,
Fedora and RHEL-like distributions. The core is one static binary and needs
nothing else.
A Windows virtual machine uses the ordinary client with "Only a private
network".

## Install

Download the package and `SHA256SUMS` from the release and check it:
`sha256sum -c --ignore-missing SHA256SUMS`.

```sh
apt install ./nearspan-server_<version>_amd64.deb      # Debian, Ubuntu, Proxmox VE
dnf install ./nearspan-server-<version>-1.x86_64.rpm   # Fedora, RHEL-like
```

On arm64 the names end in `_arm64.deb` and `.aarch64.rpm`.

The service starts and waits. Nothing on the network changes until you join.

## Join

As root:

```sh
nearspan-core join
```

It asks for the key without showing it. Paste the link from the relay's panel
(`nearspan://enroll?server=...&code=...`), or give the address yourself and
paste the key alone:

```sh
nearspan-core join --server relay.example.com --name web-1
```

**A key is never taken from the command line**: other users of the machine see
it in the process list, and it stays in the shell's history. A script passes it
through standard input or a file:

```sh
nearspan-core join --server relay.example.com < /run/nearspan-key
nearspan-core join --server relay.example.com --key-file /run/nearspan-key
```

| Option | What it does |
| --- | --- |
| `--server ADDRESS` | the relay's address, when the key is not a link |
| `--key-file FILE` | read the key or the link from a file |
| `--name NAME` | the machine's name in the relay's panel; its host name by default |
| `--via HOST:PORT` | an ingress to reach a blocked relay through; may be repeated |
| `--headscale URL` | join your own Headscale without a relay; the key is a pre-auth key |
| `--wait 1m` | how long to wait for the network to come up |
| `--json` | print the result as JSON |
| `--same-machine` | see [Clones and backups](#clones-and-backups) |
| `--force` | join although something on this machine gets in the way, see below |

Which key to use:

- **A server key** (`nss_...`) from the relay's panel is made for this. It works
  for as many machines and for as long as you choose when you make it. With it
  your own devices reach the server, and the server opens no connection to them
  or to other servers. It needs a relay whose panel has server keys (Nearspan
  Relay later than 0.5.2).
- **A device's key** (`ABCD-EFGH`) works once and expires in 10 minutes. The
  machine then counts as one of your devices, towards their limit too.
- **A pre-auth key of your own Headscale**, with `--headscale`, when you have no
  relay. Such a machine gets no routes from a relay: if the address of your
  Headscale is blocked where the machine stands, it has no way around.

Running `join` again on a joined machine changes nothing and does not use the
key. An answer lost on the way costs no second use of a server key either: the
machine repeats the same join, and the relay knows it by that.

`join` does not repeat a key that the relay refused: the relay counts wrong keys
by address and locks the address out for a while, together with every machine
behind the same NAT.

### Before it joins

`join` looks at the machine before it asks for the key:

- **Tailscale runs here.** `join` stops. Tailscale's firewall rules drop what
  comes from `100.64.0.0/10` through any other adapter, so the machine would join
  and nothing would reach it. Stop Tailscale, or add `--force` if you have
  changed those rules.
- **The machine has an address from `100.64.0.0/10`**, as behind the NAT of some
  providers. A warning: it joins and works. Only a neighbour with the same
  address as one of your devices cannot be reached.
- **The way out carries packets under 1340 bytes.** A warning: large packets of
  the private network are split, which is slower, or lost on some networks.

`status` shows the same warnings later.

### With a key file, unattended

The service also joins by itself with a key it finds in
`/var/lib/nearspan-server/join`: the whole link from the relay's panel, or
`KEY@relay.example.com`, on one line. The folder is open to root only; give the
file the mode 0600. It is looked for every five seconds, at the first start and
at any time later, so whatever sets the machine up only has to leave it there
([cloud-init](#templates-and-cloud-init)). An empty file, or one that is still
being written, is left alone until it is complete.

| What happens | What the service does |
| --- | --- |
| it joined | deletes the file |
| no network yet, the relay does not answer or asks to wait | tries again after 15 seconds, then less and less often, up to every 10 minutes |
| the relay's limit of servers, its licence, a disabled user | tries again every hour: an administrator can change it |
| Tailscale runs here | keeps the file and looks again every minute |
| the key is unknown, expired, revoked or used up | deletes the file and does not ask again, after a restart either |
| the machine is in another network already | keeps the file and says so: `nearspan-core leave` first |

`nearspan-core status` shows where it stands. The reason of a refusal, without
the key, stays in `/var/lib/nearspan-server/join.refused` until the machine
joins. After a refusal, put a new file in place.

## Check

```console
# nearspan-core status
Nearspan:  1.1.0 (server: private network only, no VPN)
Network:   relay https://relay.example.com
State:     running
Name:      web-1
Address:   100.64.0.2, fd7a:115c:a1e0::2
Relay:     answered 2027-01-12 09:41:07

Devices:
  100.64.0.1       online   pve
```

A machine that joined with a server key may see no other devices at all: that is
no error, those that may reach it see it.

`nearspan-core status --json` prints the same as one JSON object. For
monitoring:

| Field | Meaning |
| --- | --- |
| `joined` | this machine is in a private network |
| `running` | the network is up on it |
| `online` | the network's own server answers it; losing it takes about 20 seconds to show |
| `name`, `addresses` | its name and its private addresses |
| `network.state`, `network.error` | the state in words, and why the network is not up |
| `network.relay_answered`, `network.relay_error` | when the relay last answered since the service started, and why it did not the last time |
| `key_file` | where joining with the key file stands: `state` (`waiting`, `held`, `refused`), `error`, `next` |
| `warnings` | what on this machine gets in the way: `code` (`tailscale`, `address_range`, `small_mtu`), `text`, `blocks` |
| `update` | a version that is ready to install |

Every command ends with one of these codes:

| Code | Meaning |
| --- | --- |
| 0 | done; for `status`, the private network is up (also while its server does not answer: machines with a direct path stay connected) |
| 1 | the command failed, standard error says why |
| 2 | the command line is wrong, nothing was done |
| 3 | not joined, or the network is not up yet |
| 4 | the service is not running |

The log is `/var/lib/nearspan-server/state/core.log`; the start and the stop of
the service are in `journalctl -u nearspan-server`.

## Updates

The service looks for a new version two minutes after its start and then every
six hours, downloads it and checks its signature. **It never installs one by
itself.** You decide when:

```sh
nearspan-core update --check   # is there a new version?
nearspan-core update           # install it
```

The private network is down for a few seconds while the service restarts. A
package installed over the old one with `apt` or `dnf` does the same. An SSH
session through the private network survives it.

The package restarts the service only if the new core runs on this machine. If it
does not, the old core keeps the network up until the service or the machine
restarts: install the old version again before that. `nearspan-core update` and
`apt` report an error; `dnf` only prints a line about it and ends with
"Complete!". Still, do not update a machine whose only way in is the private
network without another way within reach.

The check sends ProAnima Hub the version, the system, the architecture and a
random install ID. Usage statistics are off.

## Leave and remove

```sh
nearspan-core leave
apt purge nearspan-server      # or: dnf remove nearspan-server
```

`leave` deletes this machine's keys and tells the relay, which removes the
machine from its list. If the relay cannot be reached, or is 0.5.2 or older,
`leave` says so: remove the machine in the panel. `apt remove` keeps the state in
`/var/lib/nearspan-server`, `apt purge` and `dnf remove` delete it.

If you are connected through the private network, `leave`, `update` and a
restart of the service interrupt your session. `leave` and `prepare-template`
warn you about it, also under `sudo`.

A script adds `--yes` to `leave` and `prepare-template`; without it and without a
terminal they do nothing and end with exit code 2. A
[key file](#with-a-key-file-unattended) that still waits stays where it is, and
the service joins with it: delete it if the machine must stay out.

## Proxmox VE

Each machine joins by itself: the host, every virtual machine and every
container that you want to reach. The host does not route for its guests.

### The host

Install and join as above. Bridges (`vmbr*`), the guests' traffic, NAT rules and
the address of the web interface stay as they are. The web interface and SSH
then also answer at the private address: `https://100.64.0.1:8006`.

**The Proxmox firewall**, when it is on, lets only the local network reach ports
8006 and 22 of the host. The private network is another range, so add it to the
`management` set: Datacenter → Firewall → IPSet, or in
`/etc/pve/firewall/cluster.fw`:

```ini
[IPSET management]
100.64.0.0/10
fd7a:115c:a1e0::/48
```

To let in only some of your devices, list their addresses instead.

The Proxmox firewall of a guest does not see what comes through the private
network: it arrives encrypted and is opened inside the guest. To limit it, use a
firewall in the guest itself.

### Virtual machines

Linux: the same package, the same command. Windows: the ordinary client.

### LXC containers

A container needs the tunnel device of the host. With the container stopped, on
the host (Proxmox VE 8.2 and later):

```sh
pct set 101 --dev0 /dev/net/tun --features nesting=1
```

Before 8.2, add this to `/etc/pve/lxc/101.conf`:

```ini
features: nesting=1
lxc.cgroup2.devices.allow: c 10:200 rwm
lxc.mount.entry: /dev/net/tun dev/net/tun none bind,create=file
```

If the container has other features set already, list them together with
`nesting=1`. systemd needs nesting for the protections of the service's unit;
without it the service can fail to start with `status=226/NAMESPACE`.

Without the device, `nearspan-core status` stays at "starting" with the error
`open /dev/net/tun: no such file or directory`.

## Templates and cloud-init

A copy must not carry the identity of the machine it was made from. In the
machine that becomes the template, install the package and do not join. If it
has joined already, or you are not sure:

```sh
nearspan-core prepare-template
```

It stops the service and deletes everything Nearspan keeps on this machine. The
service starts again with each copy and waits for a key. It does not tell the
relay: run `nearspan-core leave` first, or remove the machine in the panel.

Then clear the machine's own ids, as for any template, and shut it down:

```sh
truncate -s 0 /etc/machine-id
rm -f /var/lib/dbus/machine-id
cloud-init clean               # if cloud-init is installed
poweroff
```

A copy joins at its first start with cloud-init, which leaves the link in the
[key file](#with-a-key-file-unattended). On Proxmox this is a snippet. The storage
`local` does not take snippets at first: Datacenter → Storage → local → Edit →
Content → Snippets. Then save this on the host as
`/var/lib/vz/snippets/nearspan.yaml` (create the folder if it is missing),
readable by root only:

```yaml
#cloud-config
write_files:
  - path: /var/lib/nearspan-server/join
    permissions: "0600"
    content: |
      PUT-THE-LINK-FROM-THE-PANEL-HERE
```

and give it to the copy as vendor data, which leaves the user, the SSH keys and
the network from the Proxmox interface in force:

```sh
qm set 120 --cicustom "vendor=local:snippets/nearspan.yaml"
```

The machine is named after its host name, which cloud-init takes from the name
of the virtual machine. The service starts after cloud-init has set it.

The key stays readable to root in the copy (`/var/lib/cloud`) and on the
cloud-init drive. Make it for the number of machines you are about to start and
for a few hours, and revoke it in the panel afterwards. The key file is for a
relay only: with your own Headscale, write a reusable pre-auth key to a file of
its own and run `nearspan-core join --headscale https://hs.example.com
--key-file FILE` from `runcmd`.

Proxmox does not set containers up through cloud-init. Join one from the host
after it starts:

```sh
pct exec 101 -- nearspan-core join --server relay.example.com < /root/nearspan-key
```

## Clones and backups

Two machines with one identity push each other off the network. So the service
remembers which machine it joined on (salted hashes of `/etc/machine-id` and of
the hardware id of a virtual machine) and compares them at every start. On a
copy of a joined machine the private network stays down, the relay is not asked
for anything, and `status` says:

```
State:     held down: this machine is a copy of another one
```

- **It is a copy:** `nearspan-core join` with a key of its own, or a
  [key file](#with-a-key-file-unattended), which the service takes by itself. The
  original keeps its place in the network.
- **It is the same machine** with new hardware, or restored from a backup in
  place of the old one: `nearspan-core join --same-machine`.

This works for `qm clone` and `pct clone`. One case cannot be told apart: a
backup restored next to its running original with the same ids, such as a
container restored under another number. Start the copy without its network,
run `nearspan-core prepare-template` in it, give it another `/etc/machine-id`,
then restart it with the network and join it.

## When the private network is down

Nothing else on the server depends on it. The machine keeps its local address,
its default route and its DNS, so these keep working:

- SSH and the Proxmox web interface at the **local** address;
- the console of a virtual machine or a container in the Proxmox web interface;
- the console the hosting company gives you.

Keep at least one of them within reach before you rely on the private address.

If the relay's panel goes away, machines that are connected stay so. If Headscale
goes away, it depends on the path between two machines:

- with a **direct** path they keep talking to each other;
- a pair that cannot reach each other directly talks through a DERP server. When
  that is the one inside Headscale, as with a Headscale that runs its own DERP
  and lists no others, the pair loses the connection at once and gets it back
  when Headscale returns.

A machine that restarts meanwhile comes back by itself when Headscale does.

If an administrator removes the machine in the relay's panel, it is out of the
network at once. Within half a minute `status` says so, and the service waits for
a new key. It asks the relay again once an hour: if the answer was a mistake (a
panel restored from a backup, for example), the machine comes back by itself. A
disabled user or an expired licence does not take a joined machine out, nor does
a proxy that answers "401" in the relay's place.

A full disk does not take the network down, nor does a restart with one. A new
machine does not join while it cannot keep what the relay sends, and says so
before the key is used.

| `status` says | What to do |
| --- | --- |
| the service is not running | `systemctl status nearspan-server`, `journalctl -u nearspan-server` |
| starting, with an error | the error names the reason; the service keeps trying with the key it has, no new one is needed. "no such host", "server misbehaving": neither the machine's DNS nor the public one knows the name of Headscale. "i/o timeout", "connection refused": a firewall on the way, or Headscale is down |
| waiting for a new key | Headscale refused the key (the error has its words) or no longer knows this machine: join with a new key |
| starting, no error | the relay or Headscale does not answer: check the machine's own network, then the relay |
| running, but the network's server does not answer | the same; meanwhile only machines with a direct path reach this one |
| not joined: the key file waits, or was refused | [With a key file](#with-a-key-file-unattended) |
| removed from the relay by its administrator | join with a new key |
| held down: a copy | [Clones and backups](#clones-and-backups) |
| running, but a device does not answer | with a server key only your devices open connections, not the server; otherwise the policy of your Headscale, then the firewall of that device |

## Installed files

| Path | What |
| --- | --- |
| `/opt/nearspan-server/nearspan-core` | the core |
| `/usr/bin/nearspan-core` | a link to it |
| `/usr/lib/systemd/system/nearspan-server.service` | the service |
| `/var/lib/nearspan-server/state/` | the state with the machine's keys, and `core.log`; root only |
| `/var/lib/nearspan-server/join` | a key to join with, until it is used; `join.refused` says why the last one was not taken |
| `/run/nearspan-server/access/0.json` | root's access to the local API |

The service runs as root with two capabilities, `CAP_NET_ADMIN` and
`CAP_NET_RAW`, and a read-only system. Its local API listens on `127.0.0.1` and
answers root only.

## Building

`packaging/linux/build.ps1 -ServerOnly` builds the four packages into
`build/linux/` in a few minutes; without the option it builds the desktop
packages too. `packaging/release.ps1` signs them and lists them in `latest.json`
as `linux-x86_64-server-deb`, `linux-x86_64-server-rpm`,
`linux-aarch64-server-deb` and `linux-aarch64-server-rpm`.
