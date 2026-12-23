import 'dart:io';

/// Starts the app in the tray when the user signs in. The VPN itself starts
/// with the system through the Nearspan service, so this is the tray
/// icon (the VPN's state at a glance) and the window on a click.
abstract class Autostart {
  Future<bool> enabled();
  Future<void> set(bool on);

  factory Autostart.forPlatform() {
    if (Platform.isWindows) return WindowsAutostart();
    if (Platform.isLinux) return LinuxAutostart();
    return const NoAutostart();
  }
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

  /// Where Windows keeps what Task Manager's and Settings' lists of startup
  /// apps say of an entry of [_key]: no value while it was never touched.
  static const _approvedKey = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StartupApproved\Run';
  final String exe;

  /// Whether that value ([out]: what `reg query` prints) says "disabled": the
  /// first byte is odd (03, 07); 02 and 06 are enabled.
  static bool disabledByWindows(String out) {
    final first = RegExp(r'REG_BINARY\s+([0-9A-Fa-f]{2})').firstMatch(out)?.group(1);
    return first != null && int.parse(first, radix: 16).isOdd;
  }

  /// The Run value: the app, started hidden in the tray.
  String get command => '"$exe" --tray';

  @override
  Future<bool> enabled() async {
    final r = await Process.run('reg', ['query', _key, '/v', _value]);
    final out = '${r.stdout}'.toLowerCase();
    if (r.exitCode != 0 || !out.contains(exe.toLowerCase())) return false;
    // Switched off in Task Manager: the entry is there, but does not run.
    final approved = await Process.run('reg', ['query', _approvedKey, '/v', _value]);
    if (approved.exitCode == 0 && disabledByWindows('${approved.stdout}')) return false;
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
    // Turned on here: Windows' own "disabled" goes, or the entry would not
    // run. There is none to delete on most computers, which is fine.
    if (on) await Process.run('reg', ['delete', _approvedKey, '/v', _value, '/f']);
  }
}

/// An XDG autostart entry, ~/.config/autostart/net.proanima.nearspan.desktop:
/// per user, read by every desktop that follows the freedesktop spec (GNOME,
/// KDE, Xfce, Cinnamon, MATE). The packages install the same entry for
/// everyone ([systemEntry], /etc/xdg/autostart), so the tray icon is there
/// after the first sign-in, as the Windows installer does it; the user's
/// own entry of the same name overrides it, and turning the setting off
/// writes one that says Hidden=true.
class LinuxAutostart implements Autostart {
  LinuxAutostart({String? exe, Map<String, String>? environment, File? systemEntry})
    : exe = exe ?? Platform.resolvedExecutable,
      _env = environment ?? Platform.environment,
      systemEntry = systemEntry ?? File('/etc/xdg/autostart/net.proanima.nearspan.desktop');

  final String exe;
  final Map<String, String> _env;
  final File systemEntry;

  File get file {
    final xdg = _env['XDG_CONFIG_HOME'] ?? '';
    final base = xdg.startsWith('/') ? xdg : '${_env['HOME'] ?? '.'}/.config';
    return File('$base/autostart/net.proanima.nearspan.desktop');
  }

  /// [arg] quoted for an Exec line: the quoting rule escapes `"`, `` ` ``,
  /// `$` and `\` inside the quotes, then the string rule doubles every `\`
  /// and a literal `%` is written `%%` (Desktop Entry Specification, "The
  /// Exec key").
  static String execArgument(String arg) {
    final quoted = arg.replaceAllMapped(RegExp(r'["`$\\]'), (m) => '\\${m[0]}');
    return '"${quoted.replaceAll(r'\', r'\\').replaceAll('%', '%%')}"';
  }

  /// The entry: the app, started hidden in the tray.
  String get entry =>
      '[Desktop Entry]\n'
      'Type=Application\n'
      'Name=Nearspan\n'
      'Exec=${execArgument(exe)} --tray\n'
      // Removed with the package: the desktop skips the entry.
      'TryExec=$exe\n'
      'Icon=net.proanima.nearspan\n'
      'Terminal=false\n'
      'NoDisplay=true\n'
      'X-GNOME-Autostart-enabled=true\n';

  /// The user's entry that turns the packages' one off.
  String get hiddenEntry =>
      '[Desktop Entry]\n'
      'Type=Application\n'
      'Name=Nearspan\n'
      'Hidden=true\n';

  static bool _off(String text) => text.contains('Hidden=true') || text.contains('X-GNOME-Autostart-enabled=false');

  @override
  Future<bool> enabled() async {
    String text;
    try {
      text = await file.readAsString();
    } on FileSystemException {
      // No entry of the user's: the packages' one decides.
      try {
        return !_off(await systemEntry.readAsString());
      } on FileSystemException {
        return false;
      }
    }
    return text.contains(execArgument(exe)) && !_off(text);
  }

  @override
  Future<void> set(bool on) async {
    if (on) {
      await file.parent.create(recursive: true);
      await file.writeAsString(entry, flush: true);
    } else if (await systemEntry.exists()) {
      await file.parent.create(recursive: true);
      await file.writeAsString(hiddenEntry, flush: true);
    } else if (await file.exists()) {
      await file.delete();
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
