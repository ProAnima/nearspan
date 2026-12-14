import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/core/proxy_input.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/theme/tokens.dart';
import 'package:nearspan/ui/proxy_form.dart';

import 'screens_test.dart' show desktop, languages, phone, pumpApp, settle;
import 'services_test.dart' show ServiceCore, proxyId, rowAction, serviceSettingsJson, serviceState, serviceStatusJson;

/// Made up, with the characters that break a URL or a seller's line.
const login = 'buyer-17';
const password = 'p@ss:w/ord "#%&?\' ё';

/// The settings with the bought proxy as the core sends it: the fields of
/// its form, and of the password only that there is one.
Map<String, dynamic> proxySettingsJson() {
  final s = serviceSettingsJson();
  final routes = (s['extra_routes'] as List).cast<Map<String, dynamic>>();
  routes[0] = {
    'id': proxyId,
    'label': 'US home proxy',
    'services': true,
    'proxy': {'type': 'http', 'host': 'gate.example.net', 'port': 7000, 'username': login, 'has_password': true},
  };
  return s;
}

/// The status with that proxy marked as carrying TCP only.
Map<String, dynamic> proxyStatusJson({String protocol = 'http'}) {
  final st = serviceStatusJson();
  final route = (st['service_routes'] as List).first as Map<String, dynamic>;
  route['tcp_only'] = true;
  route['protocol'] = protocol;
  return st;
}

/// A core that remembers the proxies it was given.
class ProxyCore extends ServiceCore {
  ProxyCore() {
    statusNow = proxyStatusJson();
  }
  final added = <({ProxyInput proxy, bool services})>[];
  final edited = <({String id, ProxyInput proxy})>[];
  CoreException? refusal;
  AddReport textReport = (added: 1, services: 1, serviceIds: const [proxyId]);

  /// The same proxy is stored already: the core adds nothing.
  bool duplicate = false;

  @override
  Future<LocalSettings> settings() async => saved ?? LocalSettings.fromJson(proxySettingsJson());

  @override
  Future<AddReport> addProxy(ProxyInput proxy, {bool services = false}) async {
    if (refusal != null) throw refusal!;
    added.add((proxy: proxy, services: services));
    if (duplicate) return (added: 0, services: 0, serviceIds: const <String>[]);
    return (added: 1, services: services ? 1 : 0, serviceIds: services ? const ['u-00000000c9'] : const <String>[]);
  }

  @override
  Future<void> editProxy(String id, ProxyInput proxy) async {
    if (refusal != null) throw refusal!;
    edited.add((id: id, proxy: proxy));
  }

  @override
  Future<AddReport> addRoutesReport(String input) async => textReport;
}

AppState proxyState(ProxyCore core) {
  final s = serviceState(core);
  s.status = CoreStatus.fromJson(core.statusNow);
  s.settings = LocalSettings.fromJson(proxySettingsJson());
  return s;
}

/// Opens Settings and scrolls the own routes into view.
Future<void> openOwnRoutes(WidgetTester tester, Size size, AppLocalizations l) async {
  await tester.tap(size == desktop ? find.byIcon(Icons.tune_rounded).first : find.byIcon(Icons.tune_rounded).last);
  await settle(tester);
  final button = find.widgetWithText(OutlinedButton, l.proxyAdd);
  await tester.scrollUntilVisible(button, 300, scrollable: find.byType(Scrollable).last);
  await tester.ensureVisible(button);
  await tester.pump();
}

Future<void> openAddForm(WidgetTester tester, Size size, AppLocalizations l) async {
  await openOwnRoutes(tester, size, l);
  await tester.tap(find.widgetWithText(OutlinedButton, l.proxyAdd));
  await settle(tester);
  expect(find.byType(ProxyFormDialog), findsOneWidget);
}

Finder field(String name) => find.byKey(ValueKey('proxy-$name'));

String textOf(WidgetTester tester, String name) => tester.widget<TextField>(field(name)).controller!.text;

Finder inForm(Finder matching) => find.descendant(of: find.byType(ProxyFormDialog), matching: matching);

/// Taps a control after bringing it to the middle of its list (at the very
/// edge it may sit under the window's frame).
Future<void> press(WidgetTester tester, Finder target) async {
  await Scrollable.ensureVisible(tester.element(target), alignment: 0.5);
  await tester.pump();
  await tester.tap(target);
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 100));
}

void main() {
  group('a pasted line', () {
    void expectProxy(
      String line, {
      String? type,
      required String host,
      required int port,
      String username = '',
      String password = '',
      String name = '',
    }) {
      final p = parseProxyLine(line);
      expect(p, isNotNull, reason: line);
      expect(
        [p!.type, p.host, p.port, p.username, p.password, p.name],
        [type, host, port, username, password, name],
        reason: line,
      );
    }

    test('as sellers write it', () {
      expectProxy(
        'gate.example.net:7000:buyer:secret',
        host: 'gate.example.net',
        port: 7000,
        username: 'buyer',
        password: 'secret',
      );
      expectProxy(
        '198.51.100.7:8080:buyer:se:cr:et',
        host: '198.51.100.7',
        port: 8080,
        username: 'buyer',
        password: 'se:cr:et',
      );
      expectProxy(
        'buyer:secret@gate.example.net:7000',
        host: 'gate.example.net',
        port: 7000,
        username: 'buyer',
        password: 'secret',
      );
      expectProxy(
        'gate.example.net:7000@buyer:secret',
        host: 'gate.example.net',
        port: 7000,
        username: 'buyer',
        password: 'secret',
      );
      expectProxy(
        'buyer:secret:gate.example.net:7000',
        host: 'gate.example.net',
        port: 7000,
        username: 'buyer',
        password: 'secret',
      );
      expectProxy(
        'buyer:p@ss@198.51.100.7:1080',
        host: '198.51.100.7',
        port: 1080,
        username: 'buyer',
        password: 'p@ss',
      );
      expectProxy('  198.51.100.7:1080\n', host: '198.51.100.7', port: 1080);
    });

    test('with an IPv6 address in brackets', () {
      expectProxy('[2001:db8::7]:1080', host: '2001:db8::7', port: 1080);
      expectProxy('[::1]:1080', host: '::1', port: 1080);
      for (final line in [
        'buyer:secret@[2001:db8::7]:1080',
        '[2001:db8::7]:1080@buyer:secret',
        '[2001:db8::7]:1080:buyer:secret',
        'buyer:secret:[2001:db8::7]:1080',
      ]) {
        expectProxy(line, host: '2001:db8::7', port: 1080, username: 'buyer', password: 'secret');
      }
      expectProxy(
        '[2001:db8::7]:1080:buyer:[se:cr]',
        host: '2001:db8::7',
        port: 1080,
        username: 'buyer',
        password: '[se:cr]',
      );
    });

    test('when both pairs look like an address, the IP address is the address', () {
      expectProxy(
        'login.with.dot:12345:1.2.3.4:8080',
        host: '1.2.3.4',
        port: 8080,
        username: 'login.with.dot',
        password: '12345',
      );
      expectProxy(
        'login.with.dot:12345:[2001:db8::7]:8080',
        host: '2001:db8::7',
        port: 8080,
        username: 'login.with.dot',
        password: '12345',
      );
      // Otherwise the first pair, as before.
      expectProxy(
        'gate.example.net:7000:buyer.name:8080',
        host: 'gate.example.net',
        port: 7000,
        username: 'buyer.name',
        password: '8080',
      );
      expectProxy(
        '198.51.100.7:7000:10.0.0.1:8080',
        host: '198.51.100.7',
        port: 7000,
        username: '10.0.0.1',
        password: '8080',
      );
      expectProxy(
        '198.51.100.7:7000:gate.example.net:8080',
        host: '198.51.100.7',
        port: 7000,
        username: 'gate.example.net',
        password: '8080',
      );
    });

    test('as a link', () {
      expectProxy(
        'socks5://buyer:p%40ss%3Aw%2Ford@gate.example.net:1080#My%20proxy',
        type: 'socks5',
        host: 'gate.example.net',
        port: 1080,
        username: 'buyer',
        password: 'p@ss:w/ord',
        name: 'My proxy',
      );
      expectProxy('SOCKS5H://gate.example.net:1080', type: 'socks5', host: 'gate.example.net', port: 1080);
      expectProxy('socks://localhost:1080/', type: 'socks5', host: 'localhost', port: 1080);
      expectProxy('http://buyer@198.51.100.7:8080', type: 'http', host: '198.51.100.7', port: 8080, username: 'buyer');
      expectProxy(
        'https://buyer:secret@gate.example.net:443',
        type: 'https',
        host: 'gate.example.net',
        port: 443,
        username: 'buyer',
        password: 'secret',
      );
      expectProxy('socks5://[2001:db8::7]:1080', type: 'socks5', host: '2001:db8::7', port: 1080);
      // A password that is not percent-encoded properly is taken as it stands.
      expectProxy(
        'http://buyer:100%@gate.example.net:8080',
        type: 'http',
        host: 'gate.example.net',
        port: 8080,
        username: 'buyer',
        password: '100%',
      );
    });

    test('anything else is left as the address the user typed', () {
      for (final line in [
        '',
        'gate.example.net',
        '198.51.100.7',
        '2001:db8::7',
        'gate.example.net:port',
        'gate.example.net:0',
        'gate.example.net:70000',
        'buyer:secret',
        'buyer:secret:third',
        'vless://id@gate.example.net:443',
        'https://sub.example.net/list?token=1',
        'http://gate.example.net',
        'two words:8080',
        'gate.example.net:7000 buyer secret',
        '[2001:db8::7]',
        '[2001:db8::7]:0',
        '[2001:db8::zz]:1080',
        '[gate.example.net]:1080',
        'buyer:secret@[2001:db8::7]',
      ]) {
        expect(parseProxyLine(line), isNull, reason: line);
      }
    });
  });

  test('the address field takes what the core takes: a host name or an IP address and nothing else', () {
    for (final host in [
      'gate.example.net',
      'localhost',
      '198.51.100.7',
      '2001:db8::7',
      '[2001:db8::7]',
      ' gate_1.x ',
    ]) {
      expect(isProxyHost(host), isTrue, reason: host);
    }
    for (final host in [
      '',
      'gate.example.net:7000',
      '198.51.100.7:8080',
      '[2001:db8::7]:1080',
      'http://gate.example.net',
      'gate example.net',
      'gate.example.net/path',
      'buyer@gate.example.net',
      'fe80::1%eth0',
      'шлюз.рф',
      'a' * 254,
    ]) {
      expect(isProxyHost(host), isFalse, reason: host);
    }
  });

  test('what an edit put in: one character for typing, all of it for a paste', () {
    expect(insertedLength('', 'g'), 1);
    expect(insertedLength('gate.test', 'gate.test:'), 1);
    expect(insertedLength('gate.tst', 'gate.test'), 1);
    expect(insertedLength('aa', 'aaa'), 1);
    // Typed over a selection, or deleted.
    expect(insertedLength('gate.test:8081', 'gate.test:8080'), 1);
    expect(insertedLength('gate.test:8080', 'gate.test:9'), 1);
    expect(insertedLength('gate.test:8080', 'gate.test'), 0);
    expect(insertedLength('gate.test', ''), 0);
    // Pasted, longer or shorter than what was there.
    expect(insertedLength('', 'a.io:1080'), 9);
    expect(insertedLength('a-very-long-name.example.net', 'a.io:1080:u:p'), 12);
    expect(insertedLength('gate.example.net', 'gate.example.net:7000:u:p'), 9);
  });

  test('the core says what a proxy is and never its password', () {
    final s = LocalSettings.fromJson(proxySettingsJson());
    final proxy = s.extraRoutes.first.proxy!;
    expect(
      [proxy.type, proxy.host, proxy.port, proxy.username, proxy.hasPassword],
      ['http', 'gate.example.net', 7000, login, true],
    );
    expect(s.extraRoutes[1].proxy, isNull);
    final st = CoreStatus.fromJson(proxyStatusJson());
    expect(st.serviceRoutes.single.tcpOnly, isTrue);
    expect(st.routes.any((r) => r.tcpOnly), isFalse);
    // The settings the app sends back still leave the routes out.
    expect(s.toJson().containsKey('extra_routes'), isFalse);
  });

  test('the state adds and edits a proxy and moves proxies into the ladder', () async {
    final core = ProxyCore();
    final state = proxyState(core);
    addTearDown(state.dispose);
    const proxy = ProxyInput(type: 'http', host: 'gate.example.net', port: 7000, username: login, password: password);
    expect(await state.addProxy(proxy, services: false), isTrue);
    expect(core.added.single.services, isFalse);
    expect(await state.editProxy(proxyId, proxy), isTrue);
    expect(core.edited.single.id, proxyId);
    core.refusal = CoreException('the only route', code: 'last_route');
    expect(await state.addProxy(proxy, services: true), isFalse);
    expect(state.errorCode, 'last_route');
    expect(await state.editProxy(proxyId, proxy), isFalse);

    expect(await state.addRoutes('gate.example.net:7000:buyer:secret'), 1);
    expect(state.lastAddedServiceIds, [proxyId]);
    expect(await state.useForAllTraffic(state.lastAddedServiceIds), isTrue);
    expect(core.uses.last, '$proxyId services=false direct=false');
  });

  testWidgets('the form: a pasted line fills it, the password is hidden, all traffic by default', (tester) async {
    final core = ProxyCore();
    final state = proxyState(core);
    final l = lookupAppLocalizations(const Locale('en'));
    await pumpApp(tester, state, 'en', desktop);
    await openAddForm(tester, desktop, l);

    // SOCKS5 at first; the login and password of a plain proxy are not
    // encrypted, and the form says so once there are any.
    expect(find.text(l.proxyPlainHint), findsNothing);
    await tester.enterText(field('login'), login);
    await tester.pump();
    expect(find.text(l.proxyPlainHint), findsOneWidget);
    await press(tester, inForm(find.text('HTTPS')));
    expect(find.text(l.proxyPlainHint), findsNothing);
    await press(tester, inForm(find.text('HTTP')));
    expect(find.text(l.proxyPlainHint), findsOneWidget);

    // Nothing to send yet.
    await press(tester, inForm(find.widgetWithText(FilledButton, l.add)));
    expect(find.text(l.proxyAddressRequired), findsOneWidget);
    expect(core.added, isEmpty);

    await tester.enterText(field('host'), 'gate.example.net:7000:$login:p@ss:w/ord#1?');
    await tester.pump();
    expect(textOf(tester, 'host'), 'gate.example.net');
    expect(textOf(tester, 'port'), '7000');
    expect(textOf(tester, 'login'), login);
    expect(textOf(tester, 'password'), 'p@ss:w/ord#1?');
    // Typed into its own field, a password may hold anything at all.
    await tester.enterText(field('password'), password);
    // A seller's line names no type: the chosen one stays.
    expect(tester.widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>)).selected, {'http'});

    expect(tester.widget<TextField>(field('password')).obscureText, isTrue);
    await press(tester, find.byTooltip(l.proxyPasswordShow));
    expect(tester.widget<TextField>(field('password')).obscureText, isFalse);
    await press(tester, find.byTooltip(l.proxyPasswordHide));
    expect(tester.widget<TextField>(field('password')).obscureText, isTrue);

    await tester.enterText(field('port'), '70000');
    await press(tester, inForm(find.widgetWithText(FilledButton, l.add)));
    expect(find.text(l.proxyPortInvalid), findsOneWidget);
    await tester.enterText(field('port'), '7000');
    await tester.enterText(field('name'), ' Bought ');

    await press(tester, inForm(find.widgetWithText(FilledButton, l.add)));
    await settle(tester);
    expect(find.byType(ProxyFormDialog), findsNothing);
    final sent = core.added.single;
    expect(sent.services, isFalse);
    expect(
      [sent.proxy.type, sent.proxy.host, sent.proxy.port, sent.proxy.username, sent.proxy.password, sent.proxy.name],
      ['http', 'gate.example.net', 7000, login, password, 'Bought'],
    );
    expect(find.text(l.customRoutesAdded(1)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the form: a link sets the type too; chosen services on request; the core may refuse', (tester) async {
    final core = ProxyCore();
    final state = proxyState(core);
    final l = lookupAppLocalizations(const Locale('ru'));
    await pumpApp(tester, state, 'ru', desktop);
    await openAddForm(tester, desktop, l);

    await press(tester, inForm(find.text('HTTP')));
    await tester.enterText(field('host'), 'socks5://buyer:p%40ss@198.51.100.7:1080#Домашний');
    await tester.pump();
    expect(tester.widget<SegmentedButton<String>>(find.byType(SegmentedButton<String>)).selected, {'socks5'});
    expect(
      [textOf(tester, 'host'), textOf(tester, 'port'), textOf(tester, 'login'), textOf(tester, 'password')],
      ['198.51.100.7', '1080', 'buyer', 'p@ss'],
    );
    expect(textOf(tester, 'name'), 'Домашний');

    // An address typed by hand is not taken apart.
    await tester.enterText(field('host'), '');
    for (final typed in [
      'g',
      'ga',
      'gat',
      'gate',
      'gate.',
      'gate.t',
      'gate.te',
      'gate.tes',
      'gate.test',
      'gate.test:',
      'gate.test:8',
    ]) {
      await tester.enterText(field('host'), typed);
    }
    expect(textOf(tester, 'host'), 'gate.test:8');
    await tester.enterText(field('host'), '198.51.100.7');

    // A password with no login is caught before the core is asked.
    await tester.enterText(field('login'), '');
    await press(tester, inForm(find.widgetWithText(FilledButton, l.add)));
    expect(find.text(l.proxyLoginRequired), findsOneWidget);
    await tester.enterText(field('login'), 'buyer');

    await press(tester, inForm(find.text(l.proxyUseServices)));
    core.refusal = CoreException('the only route', code: 'last_route');
    await press(tester, inForm(find.widgetWithText(FilledButton, l.add)));
    await settle(tester);
    // Refused: the form stays, with the reason in the user's language.
    expect(find.byType(ProxyFormDialog), findsOneWidget);
    expect(inForm(find.text(l.errLastRoute)), findsOneWidget);

    core.refusal = null;
    await press(tester, inForm(find.widgetWithText(FilledButton, l.add)));
    await settle(tester);
    expect(find.byType(ProxyFormDialog), findsNothing);
    expect(core.added.single.services, isTrue);
    expect(core.added.single.proxy.type, 'socks5');
    // Where the services are chosen, as after a proxy added as text.
    expect(find.text(l.proxyAddedForServices), findsOneWidget);
    expect(find.text(l.customRoutesAdded(1)), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the form: what the core would refuse is said in the user\'s language before it is asked', (
    tester,
  ) async {
    final core = ProxyCore();
    final state = proxyState(core);
    final l = lookupAppLocalizations(const Locale('ru'));
    await pumpApp(tester, state, 'ru', desktop);
    await openAddForm(tester, desktop, l);
    final add = inForm(find.widgetWithText(FilledButton, l.add));
    Future<void> expectProblem(String message) async {
      await press(tester, add);
      expect(inForm(find.text(message)), findsOneWidget, reason: message);
      expect(core.added, isEmpty);
    }

    await tester.enterText(field('port'), '8080');
    // A URL, spaces, a port typed by hand: none is an address.
    for (final host in ['http://gate.example.net', 'gate example.net', 'buyer@gate.example.net', 'fe80::1%eth0']) {
      await tester.enterText(field('host'), host);
      expect(textOf(tester, 'host'), host);
      await expectProblem(l.proxyAddressInvalid);
    }
    await tester.enterText(field('host'), 'gate.example.net:');
    await tester.enterText(field('host'), 'gate.example.net:7');
    expect(textOf(tester, 'host'), 'gate.example.net:7');
    await expectProblem(l.proxyAddressInvalid);

    await tester.enterText(field('host'), '[2001:db8::7]');
    await press(tester, inForm(find.text('HTTP')));
    await tester.enterText(field('login'), 'buy:er');
    await tester.enterText(field('password'), 'secret');
    await expectProblem(l.proxyLoginColon);
    await press(tester, inForm(find.text('HTTPS')));
    await expectProblem(l.proxyLoginColon);

    await tester.enterText(field('login'), 'b' * 256);
    await expectProblem(l.proxyCredentialsTooLong(maxProxyCredential));
    await tester.enterText(field('login'), 'buyer');
    // 128 Cyrillic letters are 256 bytes.
    await tester.enterText(field('password'), 'ё' * 128);
    await expectProblem(l.proxyCredentialsTooLong(maxProxyCredential));

    // Within the limits, and SOCKS5 takes a colon in the login.
    await tester.enterText(field('password'), 'ё' * 127);
    await press(tester, inForm(find.text('SOCKS5')));
    await tester.enterText(field('login'), 'buy:er');
    await press(tester, add);
    await settle(tester);
    expect(find.byType(ProxyFormDialog), findsNothing);
    final sent = core.added.single.proxy;
    expect([sent.type, sent.host, sent.port, sent.username], ['socks5', '[2001:db8::7]', 8080, 'buy:er']);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the form: a line pasted over a longer address fills it too; a proxy already there is no success', (
    tester,
  ) async {
    final core = ProxyCore()..duplicate = true;
    final state = proxyState(core);
    final l = lookupAppLocalizations(const Locale('en'));
    await pumpApp(tester, state, 'en', desktop);
    await openAddForm(tester, desktop, l);

    await tester.enterText(field('host'), 'a-very-long-host-name.example.net');
    expect(textOf(tester, 'host'), 'a-very-long-host-name.example.net');
    // Shorter than what it replaces.
    await tester.enterText(field('host'), 'a.io:1080:buyer:secret');
    await tester.pump();
    expect(
      [textOf(tester, 'host'), textOf(tester, 'port'), textOf(tester, 'login'), textOf(tester, 'password')],
      ['a.io', '1080', 'buyer', 'secret'],
    );
    // As long as what it replaces.
    await tester.enterText(field('host'), 'gate.example.net');
    await tester.enterText(field('host'), '[2001:db8::7]:99');
    await tester.pump();
    expect([textOf(tester, 'host'), textOf(tester, 'port')], ['2001:db8::7', '99']);

    await press(tester, inForm(find.widgetWithText(FilledButton, l.add)));
    await settle(tester);
    expect(find.byType(ProxyFormDialog), findsNothing);
    expect(find.text(l.customRoutesAdded(0)), findsNothing);
    final message = tester.widget<Text>(find.text(l.proxyAlreadyAdded));
    expect(message.style?.color, Pa.warning);
    expect(tester.takeException(), isNull);
  });

  testWidgets('editing: the fields come filled, the stored password is never shown and stays when left empty', (
    tester,
  ) async {
    final core = ProxyCore();
    final state = proxyState(core);
    final l = lookupAppLocalizations(const Locale('en'));
    await pumpApp(tester, state, 'en', desktop);
    await openOwnRoutes(tester, desktop, l);

    // Only the proxy has the edit button; the VLESS route does not.
    expect(find.byTooltip(l.proxyEdit), findsOneWidget);
    await press(tester, find.byTooltip(l.proxyEdit));
    await settle(tester);
    expect(find.byType(ProxyFormDialog), findsOneWidget);
    expect(inForm(find.text(l.proxyEdit)), findsOneWidget);
    expect(
      [textOf(tester, 'host'), textOf(tester, 'port'), textOf(tester, 'login'), textOf(tester, 'name')],
      ['gate.example.net', '7000', login, 'US home proxy'],
    );
    expect(textOf(tester, 'password'), isEmpty);
    expect(find.text(l.proxyPasswordKeep), findsOneWidget);
    // What the route is used for is not part of an edit.
    expect(find.text(l.proxyUseAll), findsNothing);
    expect(find.text(l.proxyUseServices), findsNothing);

    // Only the name changes: the stored password stays, nothing to type.
    await tester.enterText(field('name'), 'US home');
    await press(tester, inForm(find.widgetWithText(FilledButton, l.save)));
    await settle(tester);
    expect(find.byType(ProxyFormDialog), findsNothing);
    var sent = core.edited.single;
    expect(sent.id, proxyId);
    expect(
      [sent.proxy.type, sent.proxy.host, sent.proxy.port, sent.proxy.username, sent.proxy.password, sent.proxy.name],
      ['http', 'gate.example.net', 7000, login, '', 'US home'],
    );

    // Another server: the stored password is not sent to it, the form asks again.
    await press(tester, find.byTooltip(l.proxyEdit));
    await settle(tester);
    await tester.enterText(field('host'), 'gate2.example.net');
    await press(tester, inForm(find.text('SOCKS5')));
    await press(tester, inForm(find.widgetWithText(FilledButton, l.save)));
    await settle(tester);
    expect(inForm(find.text(l.proxyPasswordAgain)), findsOneWidget);
    expect(core.edited, hasLength(1));
    await tester.enterText(field('password'), 'new-secret');
    await press(tester, inForm(find.widgetWithText(FilledButton, l.save)));
    await settle(tester);
    expect(find.byType(ProxyFormDialog), findsNothing);
    sent = core.edited.last;
    expect(
      [sent.proxy.type, sent.proxy.host, sent.proxy.port, sent.proxy.username, sent.proxy.password],
      ['socks5', 'gate2.example.net', 7000, login, 'new-secret'],
    );

    // A route that stopped being a proxy meanwhile: the form says so.
    core.refusal = CoreException('service: the route is not a proxy that can be edited', code: 'not_proxy');
    await press(tester, find.byTooltip(l.proxyEdit));
    await settle(tester);
    await press(tester, inForm(find.widgetWithText(FilledButton, l.save)));
    await settle(tester);
    expect(inForm(find.text(l.errNotProxy)), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a TCP-only route has a badge, and its dialog says what that means', (tester) async {
    final core = ProxyCore()..statusNow = proxyStatusJson(protocol: 'socks');
    final state = proxyState(core);
    final l = lookupAppLocalizations(const Locale('en'));
    await pumpApp(tester, state, 'en', desktop);
    await openOwnRoutes(tester, desktop, l);
    await tester.scrollUntilVisible(find.text('US home proxy'), 100, scrollable: find.byType(Scrollable).last);
    expect(find.text(l.routeTcpOnlyBadge), findsOneWidget);

    await press(tester, find.byTooltip(l.routeUse).first);
    await settle(tester);
    expect(find.text('${l.routeTcpOnlyBody} ${l.routeTcpOnlySocks}'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a proxy pasted as text for chosen services can be used for all traffic in one press', (tester) async {
    final core = ProxyCore();
    final state = proxyState(core);
    final l = lookupAppLocalizations(const Locale('en'));
    await pumpApp(tester, state, 'en', desktop);
    await openOwnRoutes(tester, desktop, l);

    final text = find.byWidgetPredicate((w) => w is TextField && w.decoration?.hintText == l.customRoutesHint);
    await tester.ensureVisible(text);
    await tester.enterText(text, 'gate.example.net:7000:buyer:secret');
    expect(find.text(l.proxyUseForAll), findsNothing);
    await press(tester, find.widgetWithText(FilledButton, l.add));
    expect(find.text(l.proxyAddedForServices), findsOneWidget);
    await press(tester, find.widgetWithText(TextButton, l.proxyUseForAll));
    expect(core.uses, ['$proxyId services=false direct=false']);
    expect(find.text(l.proxyUseForAll), findsNothing);
    // Nothing was added: the proxy changed what it is used for.
    expect(find.text(l.proxyUsedForAll), findsOneWidget);
    expect(find.text(l.customRoutesAdded(1)), findsNothing);

    // Routes that came in as ordinary ones offer nothing.
    core.textReport = (added: 2, services: 0, serviceIds: const []);
    await tester.enterText(text, 'vless://…');
    await press(tester, find.widgetWithText(FilledButton, l.add));
    expect(find.text(l.customRoutesAdded(2)), findsOneWidget);
    expect(find.text(l.proxyUseForAll), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final lang in languages) {
    for (final size in [desktop, phone]) {
      testWidgets('the proxy form fits ($lang ${size.width.toInt()}px)', (tester) async {
        final core = ProxyCore();
        final state = proxyState(core);
        final l = lookupAppLocalizations(Locale(lang));
        await pumpApp(tester, state, lang, size);
        await openAddForm(tester, size, l);
        expect(find.text(l.proxyUseAll), findsOneWidget);
        await tester.enterText(field('login'), 'buyer');
        await tester.pump();
        expect(find.text(l.proxyPlainHint), findsOneWidget);
        // With an error under the fields.
        await press(tester, inForm(find.widgetWithText(FilledButton, l.add)));
        expect(find.text(l.proxyAddressRequired), findsOneWidget);
        expect(tester.takeException(), isNull);
        // The longest of the errors.
        await tester.enterText(field('host'), 'gate.example.net');
        await tester.enterText(field('port'), '8080');
        await press(tester, inForm(find.text('HTTP')));
        await tester.enterText(field('login'), 'buy:er');
        await press(tester, inForm(find.widgetWithText(FilledButton, l.add)));
        expect(find.text(l.proxyLoginColon), findsOneWidget);
        expect(tester.takeException(), isNull);
        await press(tester, inForm(find.widgetWithText(TextButton, l.cancel)));
        await settle(tester);

        // The same form for a stored proxy, and the row it is opened from.
        await tester.scrollUntilVisible(find.text('US home proxy'), 100, scrollable: find.byType(Scrollable).last);
        expect(find.text(l.routeTcpOnlyBadge), findsOneWidget);
        await rowAction(tester, 'US home proxy', l.proxyEdit);
        expect(find.text(l.proxyPasswordKeep), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  }
}
