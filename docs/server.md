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
with the code `server_mode`. The mode is kept in the state folder (the file
`server-mode`), so a restart, an update, new settings from the relay or a state
folder copied from a desktop do not change it. If the mark cannot be read, the
core counts as a server.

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

## What is supported

x86_64 with systemd: Debian 12 and later, Ubuntu 22.04 and later, Fedora and
RHEL-like distributions. The core is one static binary and needs nothing else.
A Windows virtual machine uses the ordinary client with "Only a private
network".

## Install

Download the package and `SHA256SUMS` from the release and check it:
`sha256sum -c --ignore-missing SHA256SUMS`.

```sh
apt install ./nearspan-server_<version>_amd64.deb      # Debian, Ubuntu, Proxmox VE
dnf install ./nearspan-server-<version>-1.x86_64.rpm   # Fedora, RHEL-like
```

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
key.

## Check

```console
# nearspan-core status
Nearspan:  1.1.0 (server: private network only, no VPN)
Network:   relay https://relay.example.com
State:     running
Name:      web-1
Address:   100.64.0.2, fd7a:115c:a1e0::2

Devices:
  100.64.0.1       online   pve
```

`nearspan-core status --json` prints the same as one JSON object. Every command
ends with one of these codes:

| Code | Meaning |
| --- | --- |
| 0 | done; for `status`, the private network is up |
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
package installed over the old one with `apt` or `dnf` does the same.

The check sends ProAnima Hub the version, the system, the architecture and a
random install ID. Usage statistics are off.

## Leave and remove

```sh
nearspan-core leave
apt purge nearspan-server      # or: dnf remove nearspan-server
```

`leave` deletes this machine's keys and tells the relay, which removes the
machine from its list. If the relay cannot be reached, or is 0.5.2 or older,
`leave` says so: remove the machine in the panel. `apt remove` keeps the state in `/var/lib/nearspan-server`, `apt
purge` and `dnf remove` delete it.

If you are connected through the private network, `leave`, `update` and a
restart of the service interrupt your session. `leave` warns you about it.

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

A copy joins at its first start with cloud-init. On Proxmox, save this as a
snippet, for example `/var/lib/vz/snippets/nearspan.yaml`, readable by root only:

```yaml
#cloud-config
write_files:
  - path: /run/nearspan-key
    permissions: "0600"
    content: |
      PUT-THE-SERVER-KEY-HERE
runcmd:
  - nearspan-core join --server relay.example.com --key-file /run/nearspan-key
  - rm -f /run/nearspan-key
```

and give it to the copy as vendor data, which leaves the user, the SSH keys and
the network from the Proxmox interface in force:

```sh
qm set 120 --cicustom "vendor=local:snippets/nearspan.yaml"
```

The machine is named after its host name, which cloud-init takes from the name
of the virtual machine.

The key stays readable to root in the copy (`/var/lib/cloud`) and on the
cloud-init drive. Make it for the number of machines you are about to start and
for a few hours, and revoke it in the panel afterwards. Without a relay, use a
reusable pre-auth key with `--headscale https://hs.example.com` the same way.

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

- **It is a copy:** `nearspan-core join` with a key of its own. The original
  keeps its place in the network.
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

If the relay or Headscale goes away, machines that are connected keep talking to
each other. One that restarts meanwhile joins when the relay is back, by itself.

| `status` says | What to do |
| --- | --- |
| the service is not running | `systemctl status nearspan-server`, `journalctl -u nearspan-server` |
| starting, with an error | the error names the reason; the service keeps trying |
| starting, no error | the relay or Headscale does not answer: check the machine's own network, then the relay |
| held down: a copy | [Clones and backups](#clones-and-backups) |
| running, but a device does not answer | with a server key only your devices open connections, not the server; otherwise the policy of your Headscale, then the firewall of that device |

## Installed files

| Path | What |
| --- | --- |
| `/opt/nearspan-server/nearspan-core` | the core |
| `/usr/bin/nearspan-core` | a link to it |
| `/usr/lib/systemd/system/nearspan-server.service` | the service |
| `/var/lib/nearspan-server/state/` | the state with the machine's keys, and `core.log`; root only |
| `/run/nearspan-server/access/0.json` | root's access to the local API |

The service runs as root with two capabilities, `CAP_NET_ADMIN` and
`CAP_NET_RAW`, and a read-only system. Its local API listens on `127.0.0.1` and
answers root only.

## Building

`packaging/linux/build.ps1 -ServerOnly` builds both packages into `build/linux/`
in about a minute; without the option it builds the desktop packages too.
`packaging/release.ps1` signs them and lists them in `latest.json` as
`linux-x86_64-server-deb` and `linux-x86_64-server-rpm`.
