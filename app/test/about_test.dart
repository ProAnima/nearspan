import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_info.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/theme/theme.dart';
import 'package:nearspan/ui/about.dart';
import 'package:nearspan/ui/settings_screen.dart';

import 'screens_test.dart' show desktop, fakeState, languages, phone, pumpApp, settle;

/// Shows the About card alone, in the app's theme and the given language.
Future<void> openAbout(WidgetTester tester, String lang, Size size, {String channel = ''}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final state = fakeState();
  if (channel.isNotEmpty) state.settings = state.settings.copyWith(updateChannel: channel);
  await tester.pumpWidget(
    MaterialApp(
      key: UniqueKey(),
      theme: buildTheme(),
      locale: Locale(lang),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: SingleChildScrollView(padding: const EdgeInsets.all(16), child: AboutCard(state: state)),
      ),
    ),
  );
  await settle(tester);
}

/// Waits for a page that reads its text from the app's files: that happens
/// outside the test clock.
Future<void> loaded(WidgetTester tester, Finder what) async {
  for (var i = 0; i < 50 && what.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await settle(tester);
  }
}

void main() {
  // The packaging scripts read the version from pubspec.yaml; the app shows
  // its own constants. One number, written twice, kept equal here.
  test('the version the app shows is the one in pubspec.yaml', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final version = RegExp(r'^version:\s*(\S+)\s*$', multiLine: true).firstMatch(pubspec)!.group(1);
    expect('$appVersion+$appBuild', version);
  });

  // The year of the copyright line is written once more in the app's Windows
  // resource; the installer and the core get it from app_info.dart at build.
  test('the Windows resource of the app carries the same publisher and year', () {
    final rc = File('windows/runner/Runner.rc').readAsStringSync();
    expect(rc, contains('VALUE "CompanyName", "ProAnima Studio"'));
    // \251 is the copyright sign in the resource's code page.
    expect(rc, contains('VALUE "LegalCopyright", "\\251 $appCopyrightYear ProAnima Studio"'));
  });

  test('the version label names the build, and the channel when it is not stable', () {
    expect(appVersionLabel(), '$appVersion ($appBuild)');
    expect(appVersionLabel(channel: 'stable'), '$appVersion ($appBuild)');
    expect(appVersionLabel(channel: 'beta'), '$appVersion ($appBuild) · beta');
  });

  test('the product page is in the interface language where the site has it', () {
    expect(appSiteUrl('ru'), 'https://proanima.net/ru/products/nearspan/');
    expect(appSiteUrl('ja'), 'https://proanima.net/ja/products/nearspan/');
  });

  test('privacy and the legal line are the studio\'s pages, in the interface language where it has them', () {
    expect(appPrivacyUrl('ru'), 'https://proanima.net/ru/privacy/');
    expect(appPrivacyUrl('ja'), 'https://proanima.net/ja/privacy/');
    expect(appLegalUrl('es'), 'https://proanima.net/es/privacy/#operator');
  });

  test('the copied details name the build and nothing about the person', () {
    final details = appDetails(channel: 'beta', system: 'windows 10.0.22621', language: 'ru');
    expect(details, contains('Nearspan $appVersion ($appBuild) · beta'));
    expect(details, contains('System: windows 10.0.22621'));
    expect(details, contains('Language: ru'));
    expect(details, contains('Licence: GPL-3.0-or-later'));
    expect(details.split('\n'), hasLength(5));
  });

  // The file core/cmd/nearspan-licenses writes; a Go test keeps it equal to
  // what the build links.
  test('the core licences carry our own terms and those of every module', () {
    final notices = parseCoreNotices(File('assets/licenses/core.json').readAsStringSync());
    expect(notices.product.name, 'Nearspan');
    expect(notices.product.text, contains('GNU GENERAL PUBLIC LICENSE'));
    expect(notices.product.text, contains('Version 3, 29 June 2007'));
    expect(notices.core.length, greaterThan(50));
    for (final item in notices.core) {
      expect(item.texts, isNotEmpty, reason: item.name);
      expect(item.text.trim(), isNotEmpty, reason: item.name);
    }
    final names = notices.core.map((m) => m.name).toList();
    expect(names, contains('github.com/sagernet/sing-box'));
    expect(names.first, startsWith('Go '));
    // Our patched copies say so (the licence asks to mark changed versions).
    final vendored = notices.core.where((m) => m.vendored).map((m) => m.name);
    expect(vendored, containsAll(['github.com/sagernet/tailscale', 'github.com/amnezia-vpn/amneziawg-go']));
  });

  for (final lang in languages) {
    for (final size in [desktop, phone]) {
      testWidgets('About says what this is, which version and who made it ($lang ${size.width.toInt()}px)', (
        tester,
      ) async {
        await openAbout(tester, lang, size);
        final card = find.byType(AboutCard);
        Finder inCard(Finder f) => find.descendant(of: card, matching: f);
        // Names and the signature are never translated.
        expect(inCard(find.text('Nearspan')), findsOneWidget);
        expect(inCard(find.text('by ProAnima')), findsOneWidget);
        expect(inCard(find.text('© 2026 ProAnima Studio')), findsOneWidget);
        expect(inCard(find.textContaining('$appVersion ($appBuild)')), findsOneWidget);
        // Site, what is new, source, privacy, legal, own licence, third-party
        // licences, feedback, copy.
        expect(inCard(find.byType(OutlinedButton)), findsNWidgets(9));
        expect(inCard(find.byKey(const Key('about-privacy'))), findsOneWidget);
        expect(inCard(find.byKey(const Key('about-legal'))), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('Settings end with About', (tester) async {
    await pumpApp(tester, fakeState(), 'ru', desktop);
    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await settle(tester);
    // The page builds its cards as they come into view: go to its end.
    final page = find.descendant(of: find.byType(SettingsScreen), matching: find.byType(Scrollable)).first;
    for (var i = 0; i < 8 && find.byType(AboutCard).evaluate().isEmpty; i++) {
      final position = tester.state<ScrollableState>(page).position;
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
    }
    expect(find.byType(AboutCard), findsOneWidget);
    expect(find.text('О программе'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('About shows the channel when it is not the stable one', (tester) async {
    await openAbout(tester, 'ru', desktop, channel: 'beta');
    expect(tester.widget<Text>(find.byKey(const Key('about-version'))).data, 'Версия $appVersion ($appBuild) · beta');
  });

  testWidgets('"Copy details" puts the build on the clipboard', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') copied = (call.arguments as Map)['text'] as String?;
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
    await openAbout(tester, 'ru', desktop);
    final button = find.widgetWithText(OutlinedButton, 'Скопировать сведения');
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    expect(copied, startsWith('Nearspan $appVersion ($appBuild)'));
    expect(copied, contains('Language: ru'));
    await tester.pump(const Duration(seconds: 5)); // the snack bar leaves
  });

  testWidgets('the licences open from About: ours, the core modules, the app packages', (tester) async {
    await openAbout(tester, 'ru', desktop);
    final own = find.widgetWithText(OutlinedButton, 'Лицензия');
    await tester.ensureVisible(own);
    await tester.pump();
    await tester.tap(own);
    await loaded(tester, find.textContaining('GNU GENERAL PUBLIC LICENSE'));
    expect(find.textContaining('GNU GENERAL PUBLIC LICENSE'), findsOneWidget);
    Navigator.of(tester.element(find.byType(LicenceTextPage))).pop();
    await settle(tester);

    final third = find.widgetWithText(OutlinedButton, 'Лицензии третьих сторон');
    await tester.ensureVisible(third);
    await tester.pump();
    await tester.tap(third);
    await loaded(tester, find.text('Сетевое ядро'));
    expect(find.text('Сетевое ядро'), findsOneWidget);
    expect(find.text('Go (standard library and runtime)'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
