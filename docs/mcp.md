# Nearspan for AI agents (MCP)

Nearspan has a built-in [MCP](https://modelcontextprotocol.io) server, so an AI agent such as Claude Desktop or Claude Code can look at the VPN on this computer and tune it: "why does this site go direct?", "send youtube.com through the Frankfurt route", "turn off the Russian sites rule set".

The agent may **look** and, if you allow it, **configure**. It can never turn the VPN on or off, and it never sees a route's link, password, key or token.

The server is part of the core: `nearspan-core mcp`. It speaks MCP (revision 2025-11-25, older revisions accepted) over stdio and talks to the running core through its local API on `127.0.0.1:47321`, with the core's token from `%ProgramData%\Nearspan\state\api.token`. Nearspan must be installed and its service running; the agent starts the server itself when it needs it.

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

```powershell
claude mcp add nearspan --scope user -- "C:\Program Files\Nearspan\nearspan-core.exe" mcp --allow-changes
```

Check it with `claude mcp list`. Without `--allow-changes` the agent only looks.

### Other clients

Any MCP client that starts stdio servers works the same way: the command is `nearspan-core.exe`, the arguments `mcp` and, to allow changes, `--allow-changes`.

## What the agent can do

Looking (always on):

| Tool | What it shows |
|---|---|
| `get_vpn_status` | Connected or not and whether you want it on, the failover mode (primary, reserve, pinned, reconnecting), the route in use, the pinned route, the kill switch (on, holding the internet closed), the last error, the private network's kind |
| `list_routes` | Routes in failover order: role (primary, reserve, for chosen services only), health, latency, in use, pinned, why a route cannot be used |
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
| `add_exception_rule` | Adds a rule first in the list: a domain, IP/CIDR or app goes direct, through the VPN (optionally one route) or is blocked; a rule for the same thing is replaced |
| `remove_exception_rule` | Removes the rule for a domain, IP or app |
| `set_rule_set_enabled` | Turns a rule set on or off |

Changes apply at once, the same way as in the app, which shows them right away. A change of rules may reconnect the tunnel for a moment; it does not turn the VPN on or off.

Not available to an agent at all: connecting and disconnecting, enrolling, importing a config, adding or sharing routes, changing the private network, leaving the relay, Remote Desktop, updates. Those stay with you in the app.

## Safety

- Read only by default (ProAnima Brand rule `sec-ai-mcp`): the changing tools are listed only when you add `--allow-changes` yourself. There is no tool that runs a command.
- A closed list of tools (`sec-ai-tools`). Arguments are checked against their schema; an unknown argument is refused. Every rule an agent adds is checked like the app's form, then again by the core before it is stored (`sec-ai-output`, `sec-input-boundary`).
- The server reaches only the core on this computer: the address must be a loopback one, and the token is read from the core's file, never taken from an agent (`sec-ai-tools`).
- No secrets in results (`sec-ai-secrets`): route links, subscription addresses, passwords, keys, tokens, sign-in links and the device's id are never passed on; links quoted in errors are hidden.
- Names of apps, sites, devices and routes come from the network and the system; the server tells the agent to treat them as data, not instructions (`sec-ai-data`).
- Each tool call is logged to the agent's server log (stderr) by name and outcome, without its arguments (`sec-ai-log`). Claude Desktop keeps that log in `%APPDATA%\Claude\logs\mcp-server-nearspan.log`.

## Options

```text
nearspan-core mcp [--allow-changes] [--state DIR | --token-file FILE] [--api 127.0.0.1:47321]
```

- `--allow-changes`: also offer the tools that change settings.
- `--state DIR`: the core's state folder holding `api.token` (default: the installed service's, then a development core's in `%LOCALAPPDATA%\Nearspan\state`). The variable `NEARSPAN_STATE` does the same.
- `--token-file FILE`: the token file itself.
- `--api ADDR`: the core's local API, loopback only. `NEARSPAN_CORE_PORT` changes the port, as for the app.
