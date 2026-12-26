#!/usr/bin/env bash
# Starts the iOS app in a simulator of its own and checks what can be
# checked without an iPhone: the app opens, its core answers on the local
# API and only with the token, what is set is still there after a restart,
# and the core gives the API's port up in the background and comes back
# (docs/apple.md, "iOS: one home at a time"). The packet tunnel itself does
# not run in a simulator.
#
# Pictures of the first start and of Home go to build/ios/.
#
#   (cd app && flutter build ios --simulator)
#   packaging/apple/check-simulator.sh
set -euo pipefail

root="$(cd "$(dirname "$0")/../.." && pwd)"
app="$root/app/build/ios/iphonesimulator/Runner.app"
out="$root/build/ios"
id=net.proanima.nearspan
# The simulator shares this Mac's network, its loopback included.
api=http://127.0.0.1:47321
mkdir -p "$out"

code() { curl -s -o /dev/null -w '%{http_code}' --max-time 5 "$@" || true; }
answers() { [ "$(code "$api/v1/status")" != 000 ]; }
silent() { ! answers; }
# within <seconds> <check>
within() {
  local end=$((SECONDS + $1))
  while [ $SECONDS -lt $end ]; do
    if "$2"; then return 0; fi
    sleep 1
  done
  return 1
}
silent || { echo "something answers on $api already: a Nearspan of this Mac?" >&2; exit 1; }

# A new simulator of the newest iOS here, deleted at the end.
read -r type runtime <<< "$(xcrun simctl list devices available --json | python3 -c '
import json, re, sys
found = []
for runtime, devices in json.load(sys.stdin)["devices"].items():
    m = re.search(r"\.iOS-(\d+)-(\d+)", runtime)
    if m:
        found += [((int(m[1]), int(m[2])), d["deviceTypeIdentifier"], runtime)
                  for d in devices if d["name"].startswith("iPhone")]
if found:
    print(*max(found, key=lambda f: f[0])[1:])
')"
[ -n "${runtime:-}" ] || { echo "no iPhone simulator on this Mac" >&2; exit 1; }
echo "Simulator: ${type##*.}, ${runtime##*.}"
device="$(xcrun simctl create nearspan-check "$type" "$runtime")"
trap 'xcrun simctl shutdown "$device" >/dev/null 2>&1 || true; xcrun simctl delete "$device" || true' EXIT

fail() {
  echo "check-simulator: $*" >&2
  xcrun simctl io "$device" screenshot "$out/simulator-failed.png" || true
  xcrun simctl spawn "$device" log show --last 5m --style compact --predicate 'process == "Runner"' 2>/dev/null | tail -80 || true
  find ~/Library/Logs/DiagnosticReports -name 'Runner*' -mmin -10 -exec head -60 {} \; 2>/dev/null || true
  exit 1
}

xcrun simctl bootstatus "$device" -b > /dev/null
xcrun simctl install "$device" "$app"
xcrun simctl launch "$device" "$id"
within 120 answers || fail "the core does not answer after the start"
echo "ok: the app started, the core answers"

[ "$(code "$api/v1/status")" = 401 ] || fail "the API answers without its token"
echo "ok: refused without the token"

# The state is in the App Group, as on an iPhone.
group="$(xcrun simctl get_app_container "$device" "$id" groups | cut -f2)"
state="$group/state"
[ -f "$state/api.json" ] || fail "no access file in the App Group ($group)"
token() { python3 -c 'import json, sys; print(json.load(open(sys.argv[1]))["token"])' "$state/api.json"; }
call() { # <method> <path> [body]
  curl -sS --fail-with-body --max-time 30 -X "$1" -H "Authorization: Bearer $(token)" \
    -H 'Content-Type: application/json' ${3:+--data "$3"} "$api$2"
}
call GET /v1/status > /dev/null || fail "the API refuses its own token"
echo "ok: the state is in the App Group, the token opens the API"

sleep 10
xcrun simctl io "$device" screenshot "$out/simulator-first-start.png"

# A route to an address nobody has (RFC 5737), the statistics question
# answered with no, the tour seen: the next start opens Home.
call POST /v1/routes/custom '{"input": "vless://00000000-0000-4000-8000-000000000000@192.0.2.10:443?security=tls&sni=example.com&type=tcp#Example"}' \
  > /dev/null || fail "a route could not be added"
call PUT /v1/settings '{"statistics.enabled": false, "statistics.asked": "2026-01-01"}' > /dev/null \
  || fail "the settings could not be saved"
xcrun simctl terminate "$device" "$id"
within 30 silent || fail "the core outlived the app"
python3 - "$state/ui.json" <<'PY'
import json, os, sys
path = sys.argv[1]
ui = json.load(open(path)) if os.path.exists(path) else {}
ui["tour"] = "done"
json.dump(ui, open(path, "w"))
PY
xcrun simctl launch "$device" "$id"
within 60 answers || fail "the core does not answer after the second start"
sleep 10
# Auto-connect is on by default; the core in the app leaves it alone.
call GET /v1/status | python3 -c '
import json, sys
status = json.load(sys.stdin)
assert any(r["label"] == "Example" for r in status["routes"]), "the route is gone"
assert not status["connected"] and not status["wanted"], "it connects by itself, with no tunnel"
assert not status.get("last_error"), status["last_error"]
' || fail "the second start"
echo "ok: the route and the settings are there after a restart, with no error"
xcrun simctl io "$device" screenshot "$out/simulator-home.png"

# Another app in front: iOS is about to suspend ours. It says so to our app
# only once the other one has opened, which takes a slow Mac a minute or two.
xcrun simctl launch "$device" com.apple.Preferences > /dev/null
within 240 silent || fail "the core keeps the port in the background: the tunnel could not start"
xcrun simctl launch "$device" "$id" > /dev/null
within 120 answers || fail "the core did not come back with the app"
echo "ok: the port is free in the background, the core is back with the app"
