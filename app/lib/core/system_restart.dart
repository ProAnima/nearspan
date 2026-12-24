import 'dart:io';

/// Restarting the computer, for what only that cures: a network adapter the
/// system does not let go of, or an update whose old process does not end.
class SystemRestart {
  const SystemRestart();

  /// The app can restart the computer itself (Windows).
  bool get supported => Platform.isWindows;

  /// The installer left the service to the next start of Windows
  /// (core/cmd/nearspan-core/restart_windows.go). The key goes with that
  /// start by itself.
  static const markKey = r'HKLM\SYSTEM\CurrentControlSet\Services\Nearspan\RestartNeeded';

  Future<bool> needed() async {
    if (!supported) return false;
    try {
      return (await Process.run('reg', ['query', markKey])).exitCode == 0;
    } on ProcessException {
      return false;
    }
  }

  /// Restarts now. Without a delay: with one, Windows closes the programs by
  /// force, and unsaved work is lost instead of asked about.
  Future<void> restart() async {
    final root = Platform.environment['SystemRoot'] ?? r'C:\Windows';
    final r = await Process.run('$root\\System32\\shutdown.exe', ['/r', '/t', '0']);
    if (r.exitCode != 0) throw Exception('shutdown: ${r.exitCode}');
  }
}
