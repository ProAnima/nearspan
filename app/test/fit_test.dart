// Every main screen opens without a scrollbar in the default window
// (requirement: "opens fully, no slider by default"). Measured with the real
// Windows fonts, so run explicitly:
//
//   flutter test --tags screenshots test/fit_test.dart
@Tags(['screenshots'])
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/main.dart';

import 'fixtures.dart';
import 'platforms.dart';
import 'real_fonts.dart';
import 'screens_test.dart' show fakeState;

/// Client area of the default 1280x840 window at 100% (title bar and frame
/// excluded), and of a 1366x768 laptop where the window is clamped.
const _sizes = [Size(1264, 800), Size(1334, 680)];

const _screens = [
  (Icons.shield_outlined, 'home'),
  (Icons.desktop_windows_outlined, 'devices'),
  (Icons.alt_route_rounded, 'exceptions'),
  (Icons.receipt_long_outlined, 'activity'),
];

void main() {
  setUpAll(loadRealFonts);

  for (final lang in ['ru', 'en', 'de', 'fr', 'es', 'pt', 'zh', 'ja', 'ko', 'hi', 'ar']) {
    for (final size in _sizes) {
      testWidgets('main screens fit $lang ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        final locale = LocaleController(File('${Directory.systemTemp.path}/pa-fit.json'))..locale = Locale(lang);
        await tester.pumpWidget(NearspanApp(state: fakeState(), locale: locale));
        await tester.pump(const Duration(milliseconds: 500));
        final over = <String>[];
        for (final (icon, name) in _screens) {
          await tester.tap(find.byIcon(icon).first);
          await tester.pump(); // the tap's frame starts the transition
          await tester.pump(const Duration(milliseconds: 400));
          await tester.pump();
          final scrollable = find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first;
          final extent = tester.state<ScrollableState>(scrollable).position.maxScrollExtent;
          // ignore: avoid_print
          print('$lang ${size.width.toInt()}x${size.height.toInt()} $name: ${extent.round()} px over');
          // Home must always fit; the rest must fit the default window.
          if (extent > 0 && (name == 'home' || size.height >= 800)) over.add('$name +${extent.round()}px');
        }
        expect(over, isEmpty);
      }, variant: variantAt(size.width));
    }
    // With groups of routes: one group open, the others one line each.
    testWidgets('home with groups fits $lang 1334x680', (tester) async {
      tester.view.physicalSize = _sizes.last;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final locale = LocaleController(File('${Directory.systemTemp.path}/pa-fit.json'))..locale = Locale(lang);
      final state = fakeState()
        ..settings = LocalSettings.fromJson({...settingsJson(), 'route_groups': routeGroupsJson()});
      await tester.pumpWidget(NearspanApp(state: state, locale: locale));
      await tester.pump(const Duration(milliseconds: 500));
      final scrollable = find.descendant(of: find.byType(ListView).first, matching: find.byType(Scrollable)).first;
      final extent = tester.state<ScrollableState>(scrollable).position.maxScrollExtent;
      // ignore: avoid_print
      print('$lang 1334x680 home with groups: ${extent.round()} px over');
      expect(extent, lessThanOrEqualTo(0));
    }, variant: variantAt(_sizes.last.width));
  }
}
