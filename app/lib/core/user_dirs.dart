import 'dart:io';

/// The folder of the app's own settings for this user (ui.json): on
/// Windows %APPDATA%\Nearspan, on Linux the XDG configuration folder
/// (~/.config/nearspan), elsewhere ~/Nearspan.
String userConfigDir({Map<String, String>? environment, bool? linux}) {
  final env = environment ?? Platform.environment;
  final sep = Platform.pathSeparator;
  if (linux ?? Platform.isLinux) {
    final xdg = env['XDG_CONFIG_HOME'] ?? '';
    // The XDG spec ignores a relative path here.
    final base = xdg.startsWith('/') ? xdg : '${env['HOME'] ?? '.'}/.config';
    return '$base/nearspan';
  }
  return '${env['APPDATA'] ?? env['HOME'] ?? '.'}${sep}Nearspan';
}
