import 'dart:io';

/// The shell script that starts the app again once an update is installed
/// on Linux: it waits until the core next to the app reports a version
/// other than [from] (the package tool has replaced the files), at most five
/// minutes, then starts the app, in the tray unless the window was open.
/// The app quits right after starting it, so the new app is the only one.
const relaunchScript = r'''
from="$1"; core="$2"; app="$3"; tray="$4"
i=0
while [ "$i" -lt 300 ]; do
  sleep 1
  v=$("$core" version 2>/dev/null)
  if [ -n "$v" ] && [ "$v" != "$from" ]; then break; fi
  i=$((i + 1))
done
sleep 1
if [ "$tray" = 1 ]; then exec "$app" --tray; else exec "$app"; fi
''';

/// The arguments of `/bin/sh -c` for [relaunchScript].
List<String> relaunchArgs({required String from, required String exe, required bool show}) {
  final dir = File(exe).parent.path;
  return ['-c', relaunchScript, 'nearspan-relaunch', from, '$dir/nearspan-core', exe, show ? '0' : '1'];
}

/// Starts [relaunchScript] apart from the app, which then quits.
Future<void> relaunchAfterUpdate({required String from, required bool show}) async {
  await Process.start(
    '/bin/sh',
    relaunchArgs(from: from, exe: Platform.resolvedExecutable, show: show),
    mode: ProcessStartMode.detached,
  );
}
