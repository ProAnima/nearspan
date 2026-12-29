# Nearspan: features in detail

The full reference behind the overview in [README.md](../README.md). Names in quotes are the app's own words in the English interface. Where a feature works on one platform only, it says so.

- [Connecting](#connecting)
- [Routes and failover](#routes-and-failover)
- [Your own routes](#your-own-routes)
- [Exceptions and rule sets](#exceptions-and-rule-sets)
- [Private network between devices](#private-network-between-devices)
- [Remote desktop](#remote-desktop)
- [Activity](#activity)
- [Privacy and safety](#privacy-and-safety)
- [Updates](#updates)
- [Interface, languages and themes](#interface-languages-and-themes)

## Connecting

On first launch Nearspan asks "How do you connect?" and offers three ways. Start with any of them and add the others later in Settings.

| Way | What you give it | What you get |
| --- | --- | --- |
| "Nearspan Relay server" | The relay's server address and a one-time connection key | The relay's routes, its rule sets and its private network |
| "Own server" | A share link, a key or a config | A VPN on your own servers |
| "Only a private network" | Your own Headscale or Tailscale | Remote desktop between your devices without a VPN |

**Adding a device to a relay.** The relay's panel gives a server address (a domain, `host:port` or an `https://` address, for example `relay.example.com`) and a connection key such as `ABCD-EFGH`. A key works once and expires in 10 minutes. A device that is already connected can issue one too: "Devices" → "Add device" shows the server address and a fresh key, each with a copy button, and a link with both.

**Links.** The relay's panel also gives a link, `nearspan://enroll?server=relay.example.com&code=ABCD-EFGH`. Opening it starts Nearspan (or brings the running window forward) and fills in both fields; nothing is sent until you press "Add to relay". On a device that is already added to a relay, the link changes nothing and the app names the relay it is connected to. The link is checked as untrusted input: only `nearspan://enroll` with one valid server and one key is read, everything else is ignored. The installer registers the scheme on Windows, the package on Linux (its `.desktop` entry); on Android the app registers it itself.

**Reaching a relay whose address is blocked.** After enrolment the relay tells the device its mirrors and its ingress addresses. When the main address does not answer, Nearspan tries the mirrors and then connects through an ingress, still checking the relay's own TLS certificate, so the forwarder sees nothing. The last working settings are kept on the device: if the panel cannot be reached at all, the VPN keeps running on them.

**Servers.** A server, a Proxmox host, a virtual machine or a container without a desktop joins the private network with one command, `nearspan-core join`, from the package `nearspan-server`. It has no window and never starts a VPN or a kill switch ([server.md](server.md)).

**Leaving a relay.** "Leave the relay" in Settings removes the relay's routes, rule sets and private network from the device. Your own servers and your own network stay. A new connection key brings the relay back.

**Staying connected.** "Connect automatically": Nearspan connects on its own when the computer starts and after failures. On Windows the core is a Windows service, on Linux the systemd service `nearspan.service`; both start with the system and restart after a crash, and closing the window or the tray icon leaves the VPN running.

## Routes and failover

A relay sends its routes as a ladder ordered by priority: VLESS (with REALITY), Trojan and Hysteria2, on its own servers or through ingress points near you. The home screen lists every route with its state ("active", "ready", "checking", "down") and latency.

- **Checks.** The active route is checked every 15 seconds, and every 5 seconds after a check has failed. A check asks two independent addresses through that route; one answer is enough. A burst of connection timeouts through the route triggers a check at once.
- **Switching.** After 3 failed checks in a row (about 10 to 15 seconds) Nearspan checks every route in parallel and moves to the highest-priority route that answers, without waiting for slower ones below it.
- **Returning.** Routes that are not in use are checked every 60 seconds. Nearspan returns to a higher route once it has answered 3 checks in a row over at least 2 minutes. New connections take the returned route; connections already open (a remote desktop session, a download, a call) finish on the backup and are not cut.
- **Flapping.** If a route fails again within 5 minutes of a return, Nearspan waits twice as long before the next return (2, 4, 8 minutes and so on, up to 30). An hour of stable work resets this.
- **Everything down.** "Reconnecting…" cycles through all routes with growing pauses (5, 10, 20, 40, 60 seconds, then every 60), for as long as it takes, and asks the relay for fresh settings every few rounds.
- **Network changes.** A change of Wi-Fi or mobile network starts the checks again from the top. Waking from sleep is not treated as a network change: the active route is checked two seconds later and nothing is reselected.
- **Manual choice.** "Pin" keeps one route; automatic switching stays off until "Back to auto". When the pinned route stops answering, Home and the tray say so: nothing goes through the VPN until it answers or you go back to auto. Drag a route's number to change its priority. Routes that do not answer move below the others and return to their place once they answer.
- **Groups of routes.** Routes can be gathered into groups, a country say: "By country" makes them from the route names, and the folder button on the routes card renames, reorders and fills them. A press on a group keeps the VPN to it: if the Polish route stops answering, the VPN moves to the next route of Poland first. When the whole group is down it goes on to the next group and comes back once the group works again, or, if the group is set to "Wait for this group", waits for it (with the kill switch on, so does the internet). Choosing a group does not reconnect the tunnel. A rule or a rule set can also be sent to a group: its traffic gets a failover of its own inside the group, whatever group the VPN is on. Details in [docs/route-groups.md](route-groups.md).
- **Home screen.** The state reads at a glance: "Protected", "Protected · backup" with how long the primary has been down, "Reconnecting…" with the attempt and the next try. "Recent events" lists each switch and why it happened.

## Your own routes

Nearspan works with your own servers next to a relay's routes, or without a relay at all. Your routes follow the relay's in the ladder and take part in failover like any other.

- **What it reads.** Share links (`vless://`, `vmess://`, `trojan://`, `hy2://` and `hysteria2://`, `hysteria://`, `tuic://`, `anytls://`, `ss://`), Amnezia keys (`vpn://`), WireGuard and AmneziaWG configs, whole configs of sing-box, Hiddify, Xray (V2Ray) and Clash (Mihomo), and subscription URLs of any of these. Paste several at once; the app says how many it recognised and how many it skipped. Up to 32 routes of your own.
- **Subscriptions.** Listed with their route count and the time of the last update; "Update" refreshes them.
- **Proxies you bought.** "Add proxy" takes a SOCKS5, HTTP or HTTPS proxy as fields (type, address, port, login, password), or the seller's whole line (`host:port:login:password`) or a link pasted into the address field. The password never comes back from the core to the interface; a plain HTTP proxy is marked as sending the password unencrypted.
- **For all traffic or for chosen services.** A proxy is either a route for everything, with failover, or "For chosen services only": it carries only the rules and sets you give it and stays out of automatic switching, so a proxy paid by the gigabyte does not end up carrying everything. Traffic given to such a route never falls back to another one. By default the connection to it runs inside the VPN ("Connect to it through the VPN"), so your provider sees neither the proxy nor its password.
- **Check the exit.** Shows the address and country sites see through a route, and its latency.
- **TCP-only routes.** A route that cannot carry UDP is marked "TCP only". While it is in use, apps get an immediate refusal for UDP (QUIC, calls) and switch to TCP instead of waiting.
- **Share.** "Share" turns a route or a subscription back into a link and a QR code for another device, with a warning that the link holds the key to the server.

## Exceptions and rule sets

Everything goes through the VPN unless an exception says otherwise. Each exception and each set has one of three actions: "Direct", "Via VPN" or "Block".

- **One field for everything.** "Add an exception" takes a link (the site is taken from it), a domain (with all its subdomains), an IP address or subnet, or an app, and says what it recognised before you add it. A whole list can be pasted at once, separated by commas, spaces or new lines. The same field is on the home screen: "Send a site or app direct".
- **Apps.** A Windows program by its name (`Example.exe`) or an Android package (`com.example.bank`). Not on Linux yet.
- **A route for a rule.** A "Via VPN" rule can name one route ("Through which route"), for example a proxy kept for chosen services.
- **Your own sets.** A set is a list of sites, addresses and apps with a name and one action, one entry per line. Lines that are not a domain, an address or an app are pointed out by number. A set may hold apps too: Windows programs, Android packages, or every package under a name (`com.example.*`). Up to 200 sets, 5,000 entries in one set and 50,000 in all.
- **Sets as files.** "Export" saves a set as a `.nearspan-set.json` file through the system's "save as"; several sets go into a folder you pick, one file each (on iOS, the system's export sheet). "Import" reads the set files you pick, wherever they are kept, and asks once before replacing a set you already have. Importing a file you exported earlier updates that set instead of making a copy. The format is in [contracts/rule-set-v1.md](contracts/rule-set-v1.md).
- **Sets from your relay.** A relay can offer sets of its own, with sites, addresses and apps. They are shown next to yours ("From the relay"), can be switched on and off, and can be copied to your sets ("Copy to my sets") to change them.
- **Order.** Your single rules win over every set, your sets win over the relay's, and the first match decides. Nothing about a country or a service is built into the app: it ships with no sets.
- **"Apps outside the VPN"** (Android). Some apps refuse to work when they see a VPN. Apps you choose here, and the apps of "Direct" rules and sets, get the regular network and do not see the VPN at all. No app is left out unless you choose it.
- **DNS.** Sites sent direct are resolved outside the tunnel, so they see your own network and nearby servers.

## Private network between devices

Your devices join one private network: each gets a permanent address and name, and they reach each other wherever they are, without port forwarding or router settings.

- **Which network.** In Settings → "Private network": your relay's network ("Nearspan Relay", every device added with a connection key), "Own Headscale" (your server's address and a preauth key), "Tailscale" (sign in to your account in the browser), or "No private network".
- **Encryption.** Traffic between devices is WireGuard, end to end. It goes direct when it can and through the relay's servers when it cannot; the relay sees only encrypted packets.
- **Independent of the VPN.** The private network does not use the VPN routes, so your devices keep reaching each other while every route is down. "Private network always on" keeps it up with the VPN off.
- **Devices.** "Devices" lists the devices of your network: online or offline, the path ("Direct · 12 ms" or through a relay) and whether a computer accepts remote desktop. "Check connection" tests the path to one device. Search by name, address, note or group, and sort devices into folders: the relay's folders from its panel, or "My folders" of your own; the switch between them is remembered. A device can be a favourite (shown on top and still in its folder), have a name and a note of your own and be in any number of groups; chips filter by online, system and group, and the list sorts by name, online first or system. Several devices are selected with Ctrl or Shift and a click, or a long press on a phone, and moved, grouped or starred together; dragging one of them moves them all. Names, notes, favourites and groups stay on the device (`device_marks` and `device_groups` of the core's local settings).

## Remote desktop

Reach your Windows computers from your other devices over RDP, through the private network.

- **"Allow connections to this PC"** (Windows). One button sets everything up: turns on Remote Desktop with Network Level Authentication, starts its service, opens port 3389 in the firewall to your own devices only (closed to the internet and the local network), allows ping from your devices and checks that your account may sign in. Each step is shown as a checklist with "Fix" if one breaks. "Turn off access" rolls it back.
- **Plain warnings.** Windows Home cannot accept remote desktop connections, and an account without a password cannot sign in remotely; the app says so instead of failing quietly. When Windows' own firewall rules let RDP in from any address, the app reports it, and "Allow my devices only" closes them on your request, leaving RDP open to the devices of your private network alone.
- **Connecting.** On Windows, "Connect" next to a computer opens Remote Desktop with its address in the private network. On Android, the app copies the address and opens Windows App, with the steps to add the computer once.

## Activity

"Activity" shows which app goes where, by which path and why.

- Each connection with its app, destination, path ("Direct", "Between devices" or "VPN" with the route), the reason ("Default rule" or the rule that matched), and how much went each way. View by connection or by app (each app's share of the traffic, in the colours of its paths); the list updates live, and waits while a row is open.
- "Send … direct" or "Send … via VPN" on an entry adds an exception in one tap.
- The home screen sums up the last 24 hours: through the VPN, direct and between devices.
- The log stays on the device only, for 24 hours.

## Privacy and safety

- **Kill switch.** If every VPN route is down, the internet stays closed until the VPN is back; turned off, traffic goes direct meanwhile. The local network and remote desktop always work. On Windows it also holds traffic while the tunnel itself restarts. On Linux it is an nftables table that lets out only Nearspan, its DNS and the addresses it allows ([docs/linux.md](linux.md)). Android uses the system's "Block connections without VPN"; iPhone, iPad and Mac have no kill switch yet ([docs/apple.md](apple.md)).
- **What leaves the device, and to whom,** is listed in the README, section [Privacy](../README.md#privacy).
- **Secrets.** On Windows the core's data (the device's identity, its token, the settings) is in `%ProgramData%\Nearspan\state`, readable only by the system and administrators. The interface talks to the core only on the device, with a token, and the core never hands a stored proxy password back to it.
- **Crash reports.** If the core closes because of an error, the next start keeps a report: what the core said as it stopped and the last 300 lines of its log (`crash-reports` in the state folder, the last five). The app asks whether to send it; "Show the report" shows it exactly as it would go, cleaned like a log sent with feedback. It goes to ProAnima Hub with the feedback form's metadata and the screen `crash`, and is removed once sent. The report leaves out the names of the computer's users that the core's log holds. On a computer several people use, the reports are an administrator's: only their app asks. Settings → "Privacy" → "Crash reports": ask (the default), always send, never send. A crash of the app's own window is not caught yet; the window rarely takes the VPN with it.
- **Debug log.** Settings → "Debug log" shows the service's detailed log, to copy for troubleshooting (not the Activity tab). It holds addresses, routes and device names, so it is shared only with people you trust; sent with feedback, it is cleaned first. With the service not answering, the page says so in words and there is nothing to copy.

## Updates

- Nearspan checks ProAnima Hub for a new version two minutes after start and then every six hours; "Check now" asks at once.
- Every release is signed. The app verifies the signature against the key built into it and installs nothing without a valid one.
- Windows: the new version downloads in the background and is installed by "Install"; the app restarts. Linux: the same, with the package of the format Nearspan came in (`.deb` or `.rpm`). Android: the app downloads the new APK and Android asks to install it.
- "Beta versions" gets new versions earlier.
- "What is new" in Settings → "About" shows the release notes.

## Interface, languages and themes

- **Languages.** Russian, English, German, French, Spanish, Portuguese (Brazil), Chinese (Simplified), Japanese, Korean, Hindi and Arabic, with the whole interface mirrored for Arabic. The language follows the system (English when the system's is not one of these) and can be changed in Settings without a restart. The Windows installer speaks six of them for now: the brand's shared installer has no German, French, Portuguese, Korean or Arabic yet.
- **Fonts.** Inter for the interface and JetBrains Mono for keys, links and logs, both from the brand and bundled with the app; Chinese, Japanese, Korean, Hindi and Arabic use the system's fonts.
- **Themes.** Dark, light or the system's, in two palettes of the ProAnima brand: Graphite (the default, "Frost" in its light mode) and ProAnima. Settings → "Appearance" shows each palette as a small preview. The window frame on Windows and the system bars on Android follow the theme. Colour always comes with an icon and words.
- **Introduction.** After the first setup, a tour opens each section in turn: the connect button and what its ring says, the routes, Devices, Exceptions, Activity and Settings, each with what can be done there. "Show guided tours" in Settings → Language keeps it from opening by itself, and "Show the introduction again" under it opens it at any time.
- **Statistics question.** On Windows the installer asks whether to send anonymous usage statistics, with a tick above "Install" that is on until it is taken off. Left on, it is the yes, and the app does not ask. Taken off, nothing is sent and the app asks once itself, as it does where there was no such tick (an update, a silent installation, the other systems): the last step of the first start, with two answers of equal weight. An answer given in the app before stays, and nothing is sent before an answer. Settings → "Privacy" changes it later. The answer is kept under the brand's `statistics.enabled` and `statistics.asked` (the day of the answer). With statistics on, events noticed without a connection wait on the device (`stats-queue.json` in the core's folder) and go in batches of up to 50 with the time they happened; an event older than a week is dropped, and turning statistics off deletes the queue.
- **Install number.** Settings → "Privacy" shows the installation's random number under the statistics switch, with statistics on or off, because the update checks send it too; the studio finds the data of an installation only by it. Turning statistics off replaces the number, and a message with the previous one takes the place of the row until it is closed; several wait one behind another, the latest first. The same message appears when the tick taken off in the Windows installer turned them off. The previous number is only in the memory of the core and of the app: not in the settings, a log or the copy of the data. On a computer several people use the number is one for all of them: each of them sees it, and closes the message about the previous one for themselves. A core of an earlier version names no number, and the row is not there.
- **Your data.** Settings → "Privacy" → "Your data": "Save a copy" writes a JSON file (`nearspan.data/v1`: the settings with the links and passwords of your own routes, the relay's address and this device's name there, crash reports, the last day's activity and connections, the install ID, and the app's own choices under `app`); "Delete my data" asks, then turns the VPN off, leaves the relay and deletes routes, subscriptions, rule sets, folders, trusted networks, settings, the node of a private network of your own, logs (the crash log too) and crash reports; the installation gets a new ID, which is why the question shows the present one first (the previous one, while the message about it is open and statistics are off), and the app starts over with its first setup. The relay's own config and the secrets that only open a session are not in the copy. On a shared Windows computer both are an administrator's. Remote Desktop set up by an administrator stays: its own screen undoes it.
- **The installer's choices** (Windows). ProAnima Setup writes `setup-choice.json` into the install folder: the language, when the person picks another one in its window than the one it opened in, and the answer about statistics. The app takes the language once at its next start (the stamp is kept as `setup.handoff` in `ui.json`). The service takes the answer about statistics once, when the installer starts it (its own `setup.handoff`, in the core's settings): the answer is one for all users of the computer. From then on both change in Settings only.
- **Shortcut.** Ctrl+, opens Settings.
- **Tray** (Windows, Linux). "Start in the tray when you sign in". On Linux the icon needs a panel that shows StatusNotifierItems (KDE, Xfce, Cinnamon, MATE; GNOME with the AppIndicator extension); without one, closing the window ends the app and the VPN keeps running. The icon by the clock shows the state of the VPN by the shape of its mark: a dot (on), an arc (connecting), a cross (internet held), a ring (off).
- **AI agents** (Windows, Linux). Claude Desktop, Claude Code and other MCP clients can look at the VPN and, if you allow it, pin a route or choose a group of routes, change exceptions and turn rule sets on or off; through this server they can never turn the VPN on or off or see route secrets (an agent that runs programs on this computer can reach the core around it, so connect only agents you trust). Settings → "AI agents" shows what to copy; details in [docs/mcp.md](mcp.md).
- **About.** The version, the licence, the licences of everything the app is built from, a link to the source code and "Copy details" for a support request.
