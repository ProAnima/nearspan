import 'dart:io';

import 'models.dart';

/// The shell script that starts the app again once an update is installed
/// on Linux: it waits until the core next to the app is version [to] (the
/// package tool has replaced the files), at most five minutes, then starts
/// the app, in the tray unless the window was open. The app quits right
/// after starting it, so the new app is the only one.
const relaunchScript = r'''
to="$1"; core="$2"; app="$3"; tray="$4"
i=0
while [ "$i" -lt 300 ]; do
  v=$("$core" version 2>/dev/null)
  if [ "$v" = "$to" ]; then break; fi
  sleep 1
  i=$((i + 1))
done
if [ "$tray" = 1 ]; then exec "$app" --tray; else exec "$app"; fi
''';

/// The arguments of `/bin/sh -c` for [relaunchScript].
List<String> relaunchArgs({required String to, required String exe, required bool show}) {
  final dir = File(exe).parent.path;
  return ['-c', relaunchScript, 'nearspan-relaunch', to, '$dir/nearspan-core', exe, show ? '0' : '1'];
}

/// Starts [relaunchScript] apart from the app, which then quits.
Future<void> relaunchAfterUpdate({required String to, required bool show}) async {
  await Process.start(
    '/bin/sh',
    relaunchArgs(to: to, exe: Platform.resolvedExecutable, show: show),
    mode: ProcessStartMode.detached,
  );
}

/// After the core started installing [target] on Linux: true once the
/// core answers as [target] (the package tool replaced it and restarted the
/// service), false once it says the install failed, or after [limit]. The
/// app stays open meanwhile, so a failed install is shown, not a vanished
/// app. Errors while the core restarts are waited out.
Future<bool> waitForInstalled(
  Future<UpdateInfo> Function() read, {
  required String target,
  Duration every = const Duration(seconds: 2),
  Duration limit = const Duration(minutes: 21),
}) async {
  final end = DateTime.now().add(limit);
  while (DateTime.now().isBefore(end)) {
    await Future<void>.delayed(every);
    try {
      final u = await read();
      if (u.current == target) return true;
      if (u.state == 'error') return false;
    } on Object {
      // The service is restarting with the new core.
    }
  }
  return false;
}
