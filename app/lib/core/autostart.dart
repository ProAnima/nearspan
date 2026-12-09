import 'dart:io';

/// Starts the app in the tray when the user signs in. The VPN itself starts
/// with the system through the Nearspan service, so this is the tray
/// icon (the VPN's state at a glance) and the window on a click.
abstract class Autostart {
  Future<bool> enabled();
  Future<void> set(bool on);

  factory Autostart.forPlatform() => Platform.isWindows ? WindowsAutostart() : const NoAutostart();
}

class NoAutostart implements Autostart {
  const NoAutostart();
  @override
  Future<bool> enabled() async => false;
  @override
  Future<void> set(bool on) async {}
}

/// HKCU\...\Run: per user, no administrator rights needed.
class WindowsAutostart implements Autostart {
  WindowsAutostart({String? exe}) : exe = exe ?? Platform.resolvedExecutable;

  static const _key = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
  static const _value = 'Nearspan';
  final String exe;

  /// The Run value: the app, started hidden in the tray.
  String get command => '"$exe" --tray';

  @override
  Future<bool> enabled() async {
    final r = await Process.run('reg', ['query', _key, '/v', _value]);
    final out = '${r.stdout}'.toLowerCase();
    if (r.exitCode != 0 || !out.contains(exe.toLowerCase())) return false;
    // Older versions opened the window at sign-in: start in the tray now.
    if (!out.contains('--tray')) await set(true);
    return true;
  }

  @override
  Future<void> set(bool on) async {
    final r = on
        ? await Process.run('reg', ['add', _key, '/v', _value, '/t', 'REG_SZ', '/d', command, '/f'])
        : await Process.run('reg', ['delete', _key, '/v', _value, '/f']);
    if (r.exitCode != 0 && on) {
      throw Exception('reg: ${'${r.stderr}'.trim()}');
    }
  }
}

/// PC\name of the signed-in Windows user, or '' elsewhere.
String currentWindowsAccount() {
  if (!Platform.isWindows) return '';
  final env = Platform.environment;
  final user = env['USERNAME'] ?? '';
  final domain = env['USERDOMAIN'] ?? '';
  if (user.isEmpty) return '';
  return domain.isEmpty ? user : '$domain\\$user';
}
