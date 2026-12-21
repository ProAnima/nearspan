# Contract `nearspan.rule-set/v1`

One of the user's own rule sets as a file: what the app writes on export and reads on import. A set is a list of domains, addresses and apps with one action. Own sets live only on the device (`own_rule_sets` in the local settings, see `client-config-v1.md`); a file is how they are passed around. The source of truth in code is `core/contract/rulesets.go` (checks) and `app/lib/core/rule_set_files.dart` (files).

## The file

One set per file, UTF-8 JSON (a byte order mark is tolerated), at most 2 MiB:

```json
{
  "schema": "nearspan.rule-set/v1",
  "id": "own.work-sites-3f9a2c",
  "name": "Work sites",
  "action": "proxy",
  "domains": ["example.com", "example.org"],
  "ips": ["192.0.2.0/24", "2001:db8::/32"],
  "apps": ["com.example.bank", "com.example.tools.*", "Example.exe"]
}
```

- `schema` (required) is `nearspan.rule-set/v1`. A file with another schema is not a set of this version.
- `id` (optional) is the set's id on the device that exported it: `own.` followed by 1–40 of `a-z`, `0-9` and `-` (not first or last). A bare id (`work`) is read as `own.work`. On import, a file whose id is one of the device's own sets **replaces** that set (after the app asks once); any other file is **added**, under its id or, without one, under a new id. Exporting and importing the same file again therefore updates the set instead of making a copy.
- `name` (required): 1–80 characters after trimming, no control characters.
- `action` (required): `direct`, `proxy` (through the VPN) or `block`.
- `domains`, `ips`, `apps`: the entries; together at least 1 and at most 5000 after repeats are dropped. Each domain is a suffix: `example.com` also matches `www.example.com` and `mail.example.com`. A whole top-level zone (`example`) is a valid suffix.
- `apps` (optional; a file without it has none) holds the names a single app rule takes: a Windows program (`Example.exe`: letters, digits, `_ .+-` and spaces, up to 250 characters, no path) or an Android package (`com.example.bank`: at least two parts of letters, digits and `_`, each starting with a letter; case is kept). A package may end in `.*` for every package under that name (`com.example.tools.*`); nothing else is a pattern, and there is no way to exclude an app from a pattern. On each platform only its own kind applies: programs on Windows, packages on Android.
- An app takes the set's action like a single app rule: `direct`, `proxy` and `block` all work on both platforms. On Android a `direct` app is also left out of the VPN interface, so it does not see a VPN at all.
- Never in the file: whether the set is switched on and which route it is given. Both are settings of one device (`rule_sets`, `rule_set_routes`).
- Other fields are ignored by this version.

The app reads every entry the way people paste them and the core checks it again: a link becomes its host (scheme, user, port, path, query dropped); `*.`, leading and trailing dots and `www.` go; upper case becomes lower; a name in another script becomes punycode (`bücher.example` → `xn--bcher-kva.example`); an IP address becomes a CIDR (`192.0.2.1` → `192.0.2.1/32`). In the editor, a line is an app when a single rule would read it as one (a `.exe` name, or a package name: the first part a common zone such as `com` or `org`, the last not one), or when it ends in `.*`; otherwise an address or a domain. An entry that is none of these refuses the whole file, with the entry named; entries are never dropped in silence.

## File names

Export names a file after the set: the name with characters Windows or another system refuses (`< > : " / \ | ? *`, control characters) and spaces turned into `-`, no leading or trailing dots, at most 60 characters and 180 bytes, not a reserved Windows name (`CON`, `NUL`, `COM1`… get `set-` in front), then `.nearspan-set.json`. Two sets with the same file name get `-2`, `-3`, …; a file already in the folder is never replaced: the new one gets a suffix.

## Import and export in the app

- **Export** of one set is the system's "save as", with the set's file name offered. On Windows and Linux, whose dialogs add no extension, a name typed without `.json` gets it, so the import's filter shows the file; a file already there is replaced only when the dialog asked about that very name (Windows, macOS), otherwise the new file gets `-2`, `-3`, …. Android saves with the JSON type (`ACTION_CREATE_DOCUMENT`), so the provider keeps `.json` or adds it. Several sets go into a folder the user picks, one file each; on Android through the Storage Access Framework, where the system adds its own suffix to a name that is taken. On iOS the system's export sheet saves the files, one or several, where the user picks.
- **Import** reads the files the user picks, several at once. Windows and Linux show JSON files first, with "All files" to switch to; on Linux the filter also names `application/json`, so `.JSON` shows as well. macOS shows JSON files (`public.json`) only: its panel has no switch, and a type that allows everything would turn the filter off. On Android and iOS every file can be picked: their providers do not all give a `.json` file the JSON type, and a filter would grey such a file out. Every file picked is meant as a set file, whatever its name: what it holds decides. A file is never read past 2 MiB; a larger one is skipped. A file that cannot be read, is not JSON, or has another schema is reported by name with the reason; the others go to the core in one request. The code and each system's dialog are described in `app/lib/core/file_dialogs.dart`.
- The app (running as the user) reads and writes the files. The core never opens a path the user chose: it gets only what the files hold, and checks it as it checks a set made in the app.

## The core's API

All routes need the API token, like the rest of `core/api`.

```
GET    /v1/rule-sets         {"rule_sets": [{id, name, action, domains, ips, apps}, ...]}  own sets with their entries
GET    /v1/rule-sets/{id}    one own set with its entries
POST   /v1/rule-sets         {"name", "action", "domains", "ips", "apps"} -> {"rule_set", "status"}; the core gives the id
PUT    /v1/rule-sets/{id}    the same body; the set keeps its id, switch and route
DELETE /v1/rule-sets/{id}    also forgets its switch and route
POST   /v1/rule-sets/copy    {"id": "<relay set id>"}: an own set made of a relay's set, under a new id
POST   /v1/rule-sets/import  {"sets": [{"file": "a.nearspan-set.json", "set": {<the file>}}], "dry_run": false}
                             -> {"added": [{file, id, name}], "updated": [...], "rejected": [{file, code, entry, error}], "status"}
```

`GET /v1/status` lists every set (`rule_sets[]`) without its entries but with `source`: `own` or `relay`. `GET /v1/settings` leaves own sets out and `PUT /v1/settings` does not change them; their switch and route are the settings `rule_sets` and `rule_set_routes`, as for a relay's set.

Refusals are `{"error", "code", "entry"}` (400, or 404 for `set_not_found` and `set_relay_gone`):

| Code | Meaning |
| --- | --- |
| `set_name` | the name is empty, longer than 80 characters or holds control characters |
| `set_action` | not `direct`, `proxy` or `block` |
| `set_empty` | no domains, no addresses and no apps |
| `set_domain`, `set_ip`, `set_app` | `entry` is not a domain / not an IP address or CIDR / not a program or package |
| `set_entries` | more than 5000 entries in the set |
| `set_limit` | more than 200 own sets |
| `set_total` | more than 50 000 entries in all own sets together |
| `set_id` | (import) the file's id is not an own set's id |
| `set_schema` | (import) not `nearspan.rule-set/v1` |
| `set_duplicate` | (import) the same id twice in one import |
| `set_not_found` | no own set has that id |
| `set_relay_gone` | (copy) no relay set has that id |

An import refuses bad files one by one and takes the rest; with `dry_run` it reports the same without storing anything, so the app can ask before sets are replaced.
