import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/linux_update.dart';
import 'package:nearspan/core/user_dirs.dart';

void main() {
  group('LinuxAutostart', () {
    late Directory home;
    setUp(() => home = Directory.systemTemp.createTempSync('nearspan-autostart'));
    tearDown(() => home.deleteSync(recursive: true));

    test('writes, reads and removes the XDG autostart entry', () async {
      final a = LinuxAutostart(exe: '/opt/nearspan/nearspan', environment: {'HOME': home.path});
      expect(a.file.path, '${home.path}/.config/autostart/net.proanima.nearspan.desktop');
      expect(await a.enabled(), isFalse);

      await a.set(true);
      final text = a.file.readAsStringSync();
      expect(text, startsWith('[Desktop Entry]\n'));
      expect(text, contains('Exec="/opt/nearspan/nearspan" --tray\n'));
      expect(await a.enabled(), isTrue);

      await a.set(false);
      expect(a.file.existsSync(), isFalse);
      expect(await a.enabled(), isFalse);
      // Off twice is not an error.
      await a.set(false);
    });

    test('a desktop that turned the entry off is off', () async {
      final a = LinuxAutostart(exe: '/opt/nearspan/nearspan', environment: {'HOME': home.path});
      await a.set(true);
      a.file.writeAsStringSync('${a.entry}Hidden=true\n');
      expect(await a.enabled(), isFalse);
    });

    test('an entry of another copy of the app is not ours', () async {
      final a = LinuxAutostart(exe: '/opt/nearspan/nearspan', environment: {'HOME': home.path});
      await a.set(true);
      final other = LinuxAutostart(exe: '/home/u/dev/nearspan', environment: {'HOME': home.path});
      expect(await other.enabled(), isFalse);
    });

    test('takes an absolute XDG_CONFIG_HOME, not a relative one', () {
      expect(
        LinuxAutostart(exe: '/x', environment: {'HOME': '/home/u', 'XDG_CONFIG_HOME': '/cfg'}).file.path,
        '/cfg/autostart/net.proanima.nearspan.desktop',
      );
      expect(
        LinuxAutostart(exe: '/x', environment: {'HOME': '/home/u', 'XDG_CONFIG_HOME': 'cfg'}).file.path,
        '/home/u/.config/autostart/net.proanima.nearspan.desktop',
      );
    });

    test('quotes the path as the Desktop Entry Specification asks', () {
      expect(LinuxAutostart.execArgument('/opt/near span/app'), '"/opt/near span/app"');
      expect(LinuxAutostart.execArgument(r'/a"b$c`d'), r'"/a\\"b\\$c\\`d"');
      expect(LinuxAutostart.execArgument(r'/a\b'), r'"/a\\\\b"');
    });
  });

  test('userConfigDir follows XDG on Linux', () {
    expect(userConfigDir(environment: {'HOME': '/home/u'}, linux: true), '/home/u/.config/nearspan');
    expect(userConfigDir(environment: {'HOME': '/home/u', 'XDG_CONFIG_HOME': '/c'}, linux: true), '/c/nearspan');
    expect(
      userConfigDir(environment: {'HOME': '/home/u', 'XDG_CONFIG_HOME': 'c'}, linux: true),
      '/home/u/.config/nearspan',
    );
    final sep = Platform.pathSeparator;
    expect(userConfigDir(environment: {'APPDATA': 'A'}, linux: false), 'A${sep}Nearspan');
  });

  test('the relaunch after an update waits for the new core next to the app', () {
    final args = relaunchArgs(from: '0.7.2', exe: '/opt/nearspan/nearspan', show: false);
    expect(args.first, '-c');
    expect(args[1], relaunchScript);
    expect(args.sublist(2), [
      'nearspan-relaunch',
      '0.7.2',
      '/opt/nearspan/nearspan-core',
      '/opt/nearspan/nearspan',
      '1',
    ]);
    expect(relaunchArgs(from: '1', exe: '/opt/nearspan/nearspan', show: true).last, '0');
  });
}
