// The Windows UI fonts for tests that measure or render real text.
import 'dart:io';

import 'package:flutter/services.dart';

const _fonts = {
  // The test framework's default family; mapped to the Windows UI font.
  'Roboto': ['segoeui.ttf', 'seguisb.ttf', 'segoeuib.ttf'],
  'Segoe UI': ['segoeui.ttf', 'seguisb.ttf', 'segoeuib.ttf'],
  'Microsoft YaHei': ['msyh.ttc', 'msyhbd.ttc'],
  'Microsoft YaHei UI': ['msyh.ttc', 'msyhbd.ttc'],
  'Yu Gothic UI': ['YuGothR.ttc', 'YuGothB.ttc'],
  'Nirmala UI': ['Nirmala.ttc', 'Nirmala.ttf', 'NirmalaB.ttf'],
  'Malgun Gothic': ['malgun.ttf', 'malgunbd.ttf'],
  'Consolas': ['consola.ttf'],
  'MaterialIcons': [],
};

// The brand's fonts the app bundles (pubspec.yaml).
const _bundled = {'Inter': 'assets/fonts/Inter-opsz-wght.ttf', 'JetBrains Mono': 'assets/fonts/JetBrainsMono-wght.ttf'};

Future<void> loadRealFonts() async {
  for (final entry in _bundled.entries) {
    final loader = FontLoader(entry.key)..addFont(Future.value(ByteData.view(File(entry.value).readAsBytesSync().buffer)));
    await loader.load();
  }
  final dir = Platform.environment['WINDIR'] ?? r'C:\Windows';
  for (final entry in _fonts.entries) {
    final loader = FontLoader(entry.key);
    var any = false;
    for (final file in entry.value) {
      final f = File('$dir\\Fonts\\$file');
      if (f.existsSync()) {
        final bytes = f.readAsBytesSync();
        loader.addFont(Future.value(ByteData.view(bytes.buffer)));
        any = true;
      }
    }
    if (entry.key == 'MaterialIcons') {
      // Icons come from the Flutter SDK's bundled font.
      final sdk = Platform.environment['FLUTTER_ROOT'] ?? r'D:\Tools\flutter';
      final icons = File('$sdk\\bin\\cache\\artifacts\\material_fonts\\MaterialIcons-Regular.otf');
      if (icons.existsSync()) {
        loader.addFont(Future.value(ByteData.view(icons.readAsBytesSync().buffer)));
        any = true;
      }
    }
    if (any) await loader.load();
  }
}
