# Nearspan for AI agents (MCP)

Nearspan has a built-in [MCP](https://modelcontextprotocol.io) server, so an AI agent such as Claude Desktop or Claude Code can look at the VPN on this computer and tune it: "why does this site go direct?", "send youtube.com through the Frankfurt route", "turn off the Russian sites rule set".

The agent may **look** and, if you allow it, **configure**. Through this server it can never turn the VPN on or off, and it never sees a route's link, password, key or token.

These limits hold for what goes through the MCP server. They are not a sandbox: an agent that can run programs on this computer (Claude Code can, Claude Desktop with a shell or file tool can too) runs as you, can read your token for the core (your own access file, so the app can reach the core) and can call the core's local API itself, around the server, with your rights: what only an administrator may do (Remote Desktop, a route's link, the private network) it may do only if you are one. Connect only agents you trust, and keep an eye on what they run.

The server is part of the core: `nearspan-core mcp`. It speaks MCP (revision 2025-11-25; 2025-06-18 and 2024-11-05 are accepted, 2025-03-26 is not, as this server takes no JSON-RPC batches) over stdio and talks to the running core through its local API on 127.0.0.1, with the port and your token from your access file, `%ProgramData%\Nearspan\access\<your SID>.json`. Nearspan must be installed and its service running; the agent starts the server itself when it needs it. On a [server install](server.md) it runs as root, and every tool that changes something is refused there: there is no VPN to tune.

## Connect an agent on Windows

The app shows the same snippets, ready to copy, in Settings → "AI agents".

### Claude Desktop

Open Settings → Developer → Edit Config (the file is `%APPDATA%\Claude\claude_desktop_config.json`) and add:

```json
{
  "mcpServers": {
    "nearspan": {
      "command": "C:\\Program Files\\Nearspan\\nearspan-core.exe",
      "args": ["mcp", "--allow-changes"]
    }
  }
}
```

Restart Claude Desktop. Leave out `"--allow-changes"` to let it only look.

### Claude Code

In PowerShell:

```powershell
cmd --% /c claude mcp add nearspan --scope user -- "C:\Program Files\Nearspan\nearspan-core.exe" mcp --allow-changes
```

Check it with `claude mcp list`. Without `--allow-changes` the agent only looks.

The command goes through `cmd --%` on purpose. Typed straight into PowerShell, npm's `claude.ps1` drops the `--`, and `--allow-changes` then goes to `claude mcp add` instead of the server; and Windows PowerShell 5.1 strips the quotes inside a JSON argument, so `claude mcp add-json` does not help. After `--%` PowerShell passes the rest of the line as it is. In Command Prompt or Git Bash, leave out `cmd --% /c`.

### Other clients

Any MCP client that starts stdio servers works the same way: the command is `nearspan-core.exe`, the arguments `mcp` and, to allow changes, `--allow-changes`.

## What the agent can do

Looking (always on):

| Tool | What it shows |
|---|---|
| `get_vpn_status` | Connected or not and whether you want it on, the failover mode (primary, reserve, pinned, reconnecting), the route in use, the pinned route, the kill switch (on, holding the internet closed), the last error, the private network's kind |
| `list_routes` | Routes in failover order: role (primary, reserve, for chosen services only), health, latency, in use, pinned, country and group, why a route cannot be used |
| `list_route_groups` | Your groups of routes in their order: name, country, routes in order with their health, what the group does when it is down (next group or wait), which group the VPN keeps to, where the traffic of rules sent to a group goes now |
| `get_connection_log` | Recent connections, newest first: app, destination, path (a route, direct, private network), why (the rule that matched), bytes; route switches with their reasons. Filters by app and destination |
| `list_devices` | Devices of the private network: name, system, addresses, online, which one is this computer |
| `list_exception_rules` | Your exception rules in the order they apply |
| `list_rule_sets` | Rule sets (the relay's and yours): on or off, action, size, route |
| `get_rule_set` | The entries of one of your own rule sets |

Configuring (only with `--allow-changes`):

| Tool | What it changes |
|---|---|
| `pin_route` | The VPN uses this one route until unpinned |
| `unpin_route` | Back to automatic choice of the best working route |
| `select_route_group` | The VPN keeps to one group of routes (a pin gives way), or `""` for all routes again. The tunnel stays up. Groups themselves are made and changed in the app only |
| `add_exception_rule` | Adds a rule first in the list: a domain, IP/CIDR or app goes direct, through the VPN (optionally one route) or is blocked; a rule for the same thing is replaced. An IP is stored as a CIDR (`10.0.0.1` becomes `10.0.0.1/32`) |
| `remove_exception_rule` | Removes the rule for a domain, IP or app |
| `set_rule_set_enabled` | Turns a rule set on or off. A set whose action is direct can be turned on again only if the same session turned it off |

Changes apply at once, the same way as in the app, which shows them right away. A change of rules may reconnect the tunnel for a moment; it does not turn the VPN on or off.

A direct or block IP rule from an agent is at most a /8 (IPv4) or a /16 (IPv6), and all direct and block IP rules for public addresses together, yours included, no more than that: `0.0.0.0/0 direct` would send everything past the tunnel while the VPN still says connected, and `block` would cut the internet. Private ranges (`10.0.0.0/8`, `192.168.0.0/16`, `fc00::/7` and the like) do not count. You can still add any rule in the app.

Direct and block domain and app rules have limits of their own, since one of them can take most traffic past the tunnel too:

- a domain rule needs a registrable domain: `example.co.uk`, not a public suffix such as `co.uk`, `com` or `ru`, which would cover every site under it;
- an app rule may not name a browser or a program that carries the whole system's traffic (`chrome.exe`, `msedge.exe`, `firefox.exe`, `com.android.chrome`, `svchost.exe`, `explorer.exe` and the like);
- one session (one run of the server) adds at most 5 of them; removing one it added frees its place;
- a rule set whose action is direct (a relay's set can hold a whole country's sites) is not turned on by an agent, unless that session turned it off before.
- your own block and proxy rules stay yours: an agent does not remove them, and does not replace one with a looser rule (block with anything else, proxy with direct). Text an agent read in a page or in the connection log therefore cannot get it to undo your protection. It may still tighten them (proxy to block), but a rule it put in place of one of yours stays held to what yours did, and it may not add a rule that takes part of your rule's traffic (a direct `www.news.example` under your proxy `news.example`, a direct range inside or around your proxy range): its rules come first. The rules its own session added otherwise it changes as it likes.

You can add or turn on any of these in the app.

The core has no call for one rule, so the server reads the whole list and stores it back with its change. If you change rules in the app at the same moment, the last one to store wins, as between two windows of the app.

Not available to an agent at all: connecting and disconnecting, enrolling, importing a config, adding or sharing routes, changing the private network, leaving the relay, Remote Desktop, updates. Those stay with you in the app.

## Safety

- Read only by default (ProAnima Brand rule `sec-ai-mcp`): the changing tools are listed only when you add `--allow-changes` yourself. There is no tool that runs a command.
- A closed list of tools (`sec-ai-tools`). Arguments are checked against their schema; an unknown argument is refused. Every rule an agent adds is checked like the app's form, then again by the core before it is stored (`sec-ai-output`, `sec-input-boundary`).
- The server reaches only the core on this computer: the address must be a loopback one, redirects are not followed, and the token is read from the core's file, never taken from an agent (`sec-ai-tools`). A read waits for the core at most 10 seconds and a change 35, so a hung core does not hold the next requests.
- Direct and block rules stay narrow and few, and direct rule sets stay as you set them (see above), so an agent cannot quietly take the traffic out of the tunnel or cut the internet (`sec-ai-tools`, `sec-ai-output`).
- The limits are the server's, not a sandbox: an agent that runs programs here can reach the local API itself (see the top of this page).
- No secrets in results (`sec-ai-secrets`): route links, subscription addresses, passwords, keys, tokens, sign-in links and the device's id are never passed on; links quoted in errors are hidden.
- Names of apps, sites, devices and routes come from the network and the system; the server tells the agent to treat them as data, not instructions, and clips them: names of routes, devices, groups and rule sets to 80 characters, apps and destinations to 255 (`sec-ai-data`).
- Each tool call is logged to the agent's server log (stderr) by name and outcome, without its arguments (`sec-ai-log`). Claude Desktop keeps that log in `%APPDATA%\Claude\logs\mcp-server-nearspan.log`.

## Options

```text
nearspan-core mcp [--allow-changes] [--state DIR | --token-file FILE] [--api 127.0.0.1:PORT]
```

- `--allow-changes`: also offer the tools that change settings.
- `--state DIR`: a core's state folder holding `api.json` (default: your own access file of the installed service, then a development core's in `%LOCALAPPDATA%\Nearspan\state`). The variable `NEARSPAN_STATE` does the same.
- `--token-file FILE`: the access file itself (`api.json`, or an older core's `api.token`).
- `--api ADDR`: the core's local API, loopback only; by default 127.0.0.1 on the port the access file names. `NEARSPAN_CORE_PORT` sets the port, as for the app.
