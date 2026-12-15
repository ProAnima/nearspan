import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/link_offer.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/core/sha256.dart';
import 'package:nearspan/ui/qr_scan.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, pumpApp, settle, afterAction;

const _vless =
    'vless://11111111-1111-4111-8111-111111111111@203.0.113.5:443?security=reality&sni=ya.ru&pbk=k&sid=ab#Mine';

/// A core that says what a text is from [kinds] and records what it was
/// asked and what was added.
class _OfferCore extends FakeCore {
  final kinds = <String, ({String kind, bool known})>{};
  final asked = <String>[];
  final added = <String>[];

  @override
  Future<({String kind, bool known})> inputKind(String input) async {
    asked.add(input);
    return kinds[input] ?? (kind: '', known: false);
  }

  @override
  Future<AddReport> addRoutesReport(String input) async {
    added.add(input);
    return (added: 1, services: 0, serviceIds: const <String>[]);
  }
}

AppState _state(_OfferCore core, {bool enrolled = true, ClipboardOffers? offers}) {
  final s = AppState(core, autostart: const NoAutostart(), windowsAccount: r'PC\me', offers: offers);
  s.status = CoreStatus.fromJson(statusJson(enrolled: enrolled));
  s.settings = LocalSettings.fromJson(settingsJson());
  s.settingsLoaded = true;
  s.enrollment = enrolled
      ? EnrollmentInfo.fromJson({'panel_base': 'https://relay.example.com', 'device_id': 'dev_1'})
      : const EnrollmentInfo.none();
  return s;
}

void main() {
  group('what looks like a link', () {
    test('only links of schemes the core reads, never other text', () {
      expect(looksLikeLinks(_vless), isTrue);
      expect(looksLikeLinks('  $_vless\n\ntrojan://p@example.com:443#B\n'), isTrue);
      expect(looksLikeLinks('https://sub.example.net/s/abc'), isTrue);
      expect(looksLikeLinks('socks5://user:pass@203.0.113.9:1080'), isTrue);
      for (final text in [
        '',
        'hello',
        'my password 123',
        '203.0.113.5:443',
        'host:port:login:password',
        'mailto:someone@example.com',
        'file:///etc/passwd',
        'javascript://alert(1)',
        'https://a.example.com\nhttps://b.example.com',
        'vless://x\nhello',
        'vless://${'a' * maxOfferLength}',
        // Aimed at this computer or the local network: never a server.
        'http://localhost:3000',
        'socks5://127.0.0.1:1080',
        'vless://11111111-1111-4111-8111-111111111111@192.168.1.10:443#LAN',
        'trojan://p@[::1]:443',
        'trojan://p@router.local:443',
        'vmess://eyJhZGQiOiIxMC4wLjAuNSJ9',
      ]) {
        expect(looksLikeLinks(text), isFalse, reason: text.length > 60 ? text.substring(0, 60) : text);
      }
    });

    test('the clipboard offers only what is clearly a server or a subscription', () {
      for (final text in [
        _vless,
        'https://sub.example.net/sub/abc123',
        'https://panel.example.net/api/v1/client/subscribe?token=abc',
        'http://user:pass@203.0.113.9:8080',
        'http://203.0.113.9:3128',
        'socks5://203.0.113.9:1080',
      ]) {
        expect(clipboardLinks(text), isTrue, reason: text);
      }
      for (final text in [
        'https://github.com/x',
        'https://sub.example.net/s/abc',
        'https://example.com/',
        'http://example.com:8080',
        'http://203.0.113.9:3128/page',
        'http://localhost:3000',
        'https://192.168.0.1/sub/x',
      ]) {
        expect(clipboardLinks(text), isFalse, reason: text);
      }
    });

    test('local hosts', () {
      for (final host in ['localhost', 'a.localhost', 'nas.lan', '10.1.2.3', '172.20.0.1', '[fe80::1]', 'fd00::5', '::',
          '::ffff:192.168.1.1', '0.0.0.0']) {
        expect(isLocalHost(host), isTrue, reason: host);
      }
      for (final host in ['', 'example.com', '203.0.113.5', '172.32.0.1', '100.64.0.7', '2001:db8::1']) {
        expect(isLocalHost(host), isFalse, reason: host);
      }
    });

    test("a relay's link names its server and key", () {
      final link = enrollOffer('nearspan://enroll?server=relay.example.com&code=ABCD-EFGH&via=203.0.113.7:443');
      expect(link?.server, 'https://relay.example.com');
      expect(link?.code, 'ABCD-EFGH');
      expect(link?.via, ['203.0.113.7:443']);
      expect(enrollOffer('https://relay.example.com/?code=ABCD-EFGH')?.code, 'ABCD-EFGH');
      expect(enrollOffer('https://sub.example.net/s/abc'), isNull);
      expect(enrollOffer('nearspan://other?code=X'), isNull);
      expect(enrollOffer('ABCD-EFGH'), isNull);
    });

    test("a relay's https link is read as strictly as its nearspan:// one", () {
      final query = enrollOffer('https://relay.example.com/?code=ABCD-EFGH');
      expect(query?.server, 'https://relay.example.com');
      expect(query?.code, 'ABCD-EFGH');
      final fragment = enrollOffer('https://relay.example.com:8443/#code=K7M2-9QXZ&via=203.0.113.7:443');
      expect(fragment?.server, 'https://relay.example.com:8443');
      expect(fragment?.code, 'K7M2-9QXZ');
      expect(fragment?.via, ['203.0.113.7:443']);
      expect(enrollOffer('https://relay.example.com?code=ABCDEFGH')?.code, 'ABCDEFGH');
      expect(enrollOffer('https://203.0.113.7/?code=ABCD-EFGH')?.server, 'https://203.0.113.7');

      for (final text in [
        // A promo code, a sign-in callback, a word after #.
        'https://shop.example.com/promo?code=SALE20',
        'https://app.example.com/oauth/callback?code=4f2a9c_xyz&state=af0ifjsldkj',
        'https://app.example.com/?code=4f2a9c_xyz&state=af0ifjsldkj',
        'https://example.com/#code=hello',
        'https://example.com/page#code=hello',
        // The right key, but something else around it.
        'https://relay.example.com/?code=ABCD-EFGH&state=xyz',
        'https://relay.example.com/?code=ABCD-EFGH&utm_source=mail',
        'https://relay.example.com/enroll?code=ABCD-EFGH',
        'https://user@relay.example.com/?code=ABCD-EFGH',
        'https://relay.example.com/?code=ABCD-EFGH#code=ABCD-EFGH',
        'https://relay.example.com/?code=ABCD-EFGH&code=WXYZ-2345',
        'https://relay.example.com/?code=abcd-efgh',
        'https://relay.example.com/?code=',
        'https://relay.example.com/?server=other.example.com&code=ABCD-EFGH',
        'https://relay/?code=ABCD-EFGH',
        'http://relay.example.com/?code=ABCD-EFGH',
        'https://relay.example.com/?code=%FF',
      ]) {
        expect(enrollOffer(text), isNull, reason: text);
      }
    });

    test('only the host is shown, never the secret', () {
      expect(offerHost(_vless), '203.0.113.5');
      expect(offerHost('https://sub.example.net/s/abc'), 'sub.example.net');
      expect(offerHost('vmess://eyJhZGQiOiIxLjIuMy40In0='), 'vmess');
    });
  });

  group('the clipboard', () {
    test('a new link is offered once, and nothing is added without a tap', () async {
      final core = _OfferCore()..kinds[_vless] = (kind: 'routes', known: false);
      final s = _state(core);
      await s.offerFromClipboard(_vless);
      expect(s.clipboardOffer?.kind, OfferKind.routes);
      expect(s.clipboardOffer?.host, '203.0.113.5');
      expect(core.added, isEmpty);

      s.dismissClipboardOffer();
      await s.offerFromClipboard('  $_vless  ');
      expect(s.clipboardOffer, isNull, reason: 'the same text is not offered twice');
      expect(core.asked, hasLength(1));
    });

    test('what is stored already, and text that is no link, are not offered', () async {
      final core = _OfferCore()..kinds[_vless] = (kind: 'routes', known: true);
      final s = _state(core);
      await s.offerFromClipboard(_vless);
      await s.offerFromClipboard('my bank password');
      await s.offerFromClipboard('203.0.113.5:8080');
      await s.offerFromClipboard('https://github.com/x');
      await s.offerFromClipboard('http://localhost:3000');
      expect(s.clipboardOffer, isNull);
      // The password, the address and the web pages never reached the core.
      expect(core.asked, [_vless]);
    });

    test('Add adds the offered routes', () async {
      const sub = 'https://new.example.org/sub';
      final core = _OfferCore()..kinds[sub] = (kind: 'subscription', known: false);
      final s = _state(core);
      await s.offerFromClipboard(sub);
      expect(s.clipboardOffer?.kind, OfferKind.subscription);
      final n = await s.acceptClipboardOffer();
      expect(n, 1);
      expect(core.added, [sub]);
      expect(s.clipboardOffer, isNull);
    });

    test("a relay's link is offered only to a device that is not connected to one", () async {
      const link = 'nearspan://enroll?server=relay.example.com&code=ABCD-EFGH';
      final enrolled = _state(_OfferCore());
      await enrolled.offerFromClipboard(link);
      expect(enrolled.clipboardOffer, isNull);

      final fresh = _state(_OfferCore(), enrolled: false);
      await fresh.offerFromClipboard(link);
      expect(fresh.clipboardOffer?.kind, OfferKind.enroll);
      expect(fresh.clipboardOffer?.enroll?.code, 'ABCD-EFGH');
      // Not added here: the connect step opens and the person presses Connect.
      expect(await fresh.acceptClipboardOffer(), isNull);
    });

    test('a web address with a code= in it is never offered as a relay', () async {
      final core = _OfferCore();
      final s = _state(core, enrolled: false);
      for (final text in [
        'https://shop.example.com/promo?code=SALE20',
        'https://app.example.com/oauth/callback?code=4f2a9c_xyz&state=af0ifjsldkj',
        'https://example.com/#code=hello',
      ]) {
        await s.offerFromClipboard(text);
        expect(s.clipboardOffer, isNull, reason: text);
      }
      expect(core.asked, isEmpty, reason: 'none of them is shown to the core either');

      await s.offerFromClipboard('https://relay.example.com/?code=ABCD-EFGH');
      expect(s.clipboardOffer?.kind, OfferKind.enroll);
      expect(s.clipboardOffer?.host, 'relay.example.com');
    });

    test('offered texts are remembered across starts, by hash only', () async {
      final dir = await Directory.systemTemp.createTemp('pa-offers');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/clipboard.json');
      final core = _OfferCore()..kinds[_vless] = (kind: 'routes', known: false);
      await _state(core, offers: ClipboardOffers(file)).offerFromClipboard(_vless);
      final saved = await file.readAsString();
      expect(saved, isNot(contains('vless')));
      expect(saved, isNot(contains('203.0.113.5')));

      final again = _state(core, offers: ClipboardOffers(file));
      await again.offerFromClipboard(_vless);
      expect(again.clipboardOffer, isNull);
    });

    test('the hashes are salted per install, and a file without the salt is dropped', () async {
      final dir = await Directory.systemTemp.createTemp('pa-offers');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/clipboard.json');
      await ClipboardOffers(file).markSeen(_vless);
      final saved = jsonDecode(await file.readAsString()) as Map;
      final salt = saved['salt'] as String;
      expect(salt.length, greaterThanOrEqualTo(32));
      expect(saved['offered'], hasLength(1));
      expect(saved['offered'], isNot(contains(sha256Hex(_vless))), reason: 'not a plain hash anyone can recompute');
      expect(await ClipboardOffers(file).seen(_vless), isTrue);

      // Another install has another salt.
      final other = File('${dir.path}/other.json');
      await ClipboardOffers(other).markSeen(_vless);
      final otherSaved = jsonDecode(await other.readAsString()) as Map;
      expect(otherSaved['salt'], isNot(salt));
      expect(otherSaved['offered'], isNot(saved['offered']));

      // A file of an older version: plain hashes, no salt.
      await file.writeAsString(jsonEncode({
        'offered': [sha256Hex(_vless)],
      }));
      final old = ClipboardOffers(file);
      expect(await old.seen(_vless), isFalse);
      await old.markSeen(_vless);
      final rewritten = jsonDecode(await file.readAsString()) as Map;
      expect(rewritten['salt'], isA<String>());
      expect(rewritten['offered'], hasLength(1));
      expect(rewritten['offered'], isNot(contains(sha256Hex(_vless))));
    });
  });

  group('screens', () {
    testWidgets('home offers a link from the clipboard and adds it on a tap', (tester) async {
      final core = _OfferCore();
      final s = _state(core);
      s.clipboardOffer = (kind: OfferKind.routes, text: _vless, host: '203.0.113.5', enroll: null);
      await pumpApp(tester, s, 'en', const Size(1264, 900));
      expect(find.text('Add from the clipboard?'), findsOneWidget);
      expect(find.textContaining('203.0.113.5'), findsOneWidget);
      expect(find.textContaining('11111111'), findsNothing, reason: 'the secret is never shown');
      await tester.tap(find.byKey(const Key('clipboard-offer-add')));
      await afterAction(tester);
      expect(core.added, [_vless]);
      expect(find.byKey(const Key('clipboard-offer')), findsNothing);
    });

    testWidgets('a scanned code fills the field where own routes are added; Add adds it', (tester) async {
      debugCanScanQr = true;
      debugScanQr = () async => _vless;
      addTearDown(() {
        debugCanScanQr = null;
        debugScanQr = null;
      });
      final core = _OfferCore()..kinds[_vless] = (kind: 'routes', known: false);
      final s = _state(core);
      await pumpApp(tester, s, 'en', const Size(1264, 900));
      await tester.tap(find.byIcon(Icons.tune_rounded).first);
      await settle(tester);
      final scan = find.byKey(const Key('scan-qr'));
      await tester.dragUntilVisible(scan, find.byType(ListView).last, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 500));
      final field = tester.widget<TextField>(find.byKey(const Key('custom-routes-input'))).controller!;
      field.text = 'half-typed';
      await tester.tap(scan);
      await afterAction(tester);
      expect(core.added, isEmpty, reason: 'nothing is added before the person presses Add');
      expect(field.text, _vless, reason: 'the scanned code replaces what was typed');
      final add = find.byKey(const Key('custom-routes-add'));
      await Scrollable.ensureVisible(tester.element(add), alignment: 0.5);
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(add);
      await afterAction(tester);
      expect(core.added, [_vless]);
    });

    testWidgets('on the first run a scanned code fills the field; a relay link opens the key step', (tester) async {
      debugCanScanQr = true;
      var scanned = _vless;
      debugScanQr = () async => scanned;
      addTearDown(() {
        debugCanScanQr = null;
        debugScanQr = null;
      });
      final core = _OfferCore();
      final s = _state(core, enrolled: false);
      await pumpApp(tester, s, 'en', const Size(1264, 900));
      await tester.tap(find.text('Next'));
      await settle(tester);
      await tester.tap(find.text('Own server'));
      await settle(tester);
      await tester.tap(find.byKey(const Key('scan-qr')));
      await afterAction(tester);
      expect(core.added, isEmpty, reason: 'nothing is added before the person presses Add');
      expect(find.text(_vless), findsOneWidget);

      scanned = 'https://relay.example.com/?code=ABCD-EFGH';
      await tester.tap(find.byKey(const Key('scan-qr')));
      await afterAction(tester);
      expect(core.added, isEmpty, reason: "a relay's key never goes out as a subscription");
      expect(tester.widget<TextField>(find.byKey(const Key('enroll-key'))).controller!.text, 'ABCD-EFGH');
    });

    testWidgets('a scanned code that is no link is said, not sent', (tester) async {
      debugCanScanQr = true;
      debugScanQr = () async => 'WIFI:S:Home;T:WPA;P:secret;;';
      addTearDown(() {
        debugCanScanQr = null;
        debugScanQr = null;
      });
      final core = _OfferCore();
      final s = _state(core);
      await pumpApp(tester, s, 'en', const Size(1264, 900));
      await tester.tap(find.byIcon(Icons.tune_rounded).first);
      await settle(tester);
      final scan = find.byKey(const Key('scan-qr'));
      await tester.dragUntilVisible(scan, find.byType(ListView).last, const Offset(0, -300));
      await tester.pump(const Duration(milliseconds: 500));
      await tester.tap(scan);
      await afterAction(tester);
      expect(core.asked, isEmpty);
      expect(core.added, isEmpty);
      expect(find.textContaining('This code holds no server link'), findsOneWidget);
    });
  });
}
