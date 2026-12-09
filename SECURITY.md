# Security policy

## Supported versions

Only the latest release of Nearspan gets security fixes. The version is in Settings → About and at the top of [CHANGELOG.md](CHANGELOG.md); the app offers the next one by itself.

## Reporting a vulnerability

Report it privately. Do not open a public issue, a pull request or a discussion about it.

- Write to **info@proanima.net** with "Nearspan security" in the subject.
- If private vulnerability reporting is enabled for this repository on GitHub, you can use "Report a vulnerability" on its Security tab instead.

Include:

- the version and the system: Settings → About → "Copy details" gives both;
- what an attacker can do and what they need for it: a place on the same network, another account on the same computer, a link or a file the person opens;
- the steps to reproduce it, or a proof of concept;
- whether anyone else already knows.

Do not send secrets. Leave out device codes, enrollment and mesh keys, the local API token, private keys, share links and configs of routes, the contents of the state folder, and replace real server addresses and device names with placeholders. If the issue cannot be shown without a secret, say so in the report and we will agree on how to pass it.

## What happens next

ProAnima Studio confirms the report, checks it and tells you what it found. A confirmed vulnerability is fixed in a new version, and the changelog says what people need to do. Please keep the details private until that version is out.
