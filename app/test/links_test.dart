// nearspan://enroll links the system opens the app with (lib/core/enroll_links.dart):
// they fill the connect step and never enroll by themselves.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/enroll_links.dart';
import 'package:nearspan/core/models.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, afterAction, desktop, fakeState, pumpApp, settle;

const _link = 'nearspan://enroll?server=relay.example.com:8443&code=abcd-efgh&via=203.0.113.7:443&via=ingress:443&x=1';

String _field(WidgetTester tester, String key) => tester.widget<TextField>(find.byKey(Key(key))).controller!.text;

/// A device with an own route and no relay: the app, not the first run.
AppState _ownRouteOnly() => fakeState(enrolled: false)
  ..enrollment = const EnrollmentInfo.none()
  ..status = CoreStatus.fromJson({
    ...statusJson(enrolled: false, connected: false),
    'can_connect': true,
    'network': 'none',
    'routes': [
      {'id': 'u-0000000001', 'label': 'My VLESS', 'custom': true},
    ],
  });

void main() {
  test('the action of a link follows the enrollment', () {
    final enrolled = CoreStatus.fromJson(statusJson());
    final fresh = CoreStatus.fromJson(statusJson(enrolled: false));
    final relay = EnrollmentInfo.fromJson({'panel_base': 'https://relay.example.com', 'device_id': 'dev_1'});
    expect(linkAction(null, const EnrollmentInfo.none()), LinkAction.wait);
    expect(linkAction(fresh, const EnrollmentInfo.none()), LinkAction.fill);
    expect(linkAction(enrolled, relay), LinkAction.alreadyEnrolled);
    // The server is named: wait until the enrollment is known.
    expect(linkAction(enrolled, const EnrollmentInfo.none()), LinkAction.wait);
    // A revoked device takes a new key.
    final revoked = EnrollmentInfo.fromJson({'panel_base': 'https://relay.example.com', 'revoked': true});
    expect(linkAction(enrolled, revoked), LinkAction.fill);
  });

  test('a link waits for a screen, and one that cannot be read is noted once', () {
    final links = EnrollLinks()..open('https://relay.example.com/?code=ABCD-EFGH');
    expect(links.pending, isNull);
    expect(links.waiting, isTrue);
    expect(links.takeUnreadable(), isTrue);
    expect(links.takeUnreadable(), isFalse);
    links.open(_link);
    expect(links.pending?.code, 'ABCD-EFGH');
    expect(links.take()?.server, 'https://relay.example.com:8443');
    expect(links.take(), isNull);
    expect(links.waiting, isFalse);
  });

  testWidgets('on the first run a link fills the connect step and sends nothing', (tester) async {
    final state = fakeState(enrolled: false);
    await pumpApp(tester, state, 'en', desktop);
    expect(find.byKey(const Key('enroll-server')), findsNothing, reason: 'the language step');
    state.openLink(_link);
    await settle(tester);
    expect(_field(tester, 'enroll-server'), 'relay.example.com:8443');
    expect(_field(tester, 'enroll-key'), 'ABCD-EFGH');
    final core = state.core as FakeCore;
    await afterAction(tester);
    expect(core.enrolls, isEmpty, reason: 'the person presses Connect');

    await tester.tap(find.text('Connect device'));
    await afterAction(tester);
    expect(core.enrolls, [
      {
        'code': 'ABCD-EFGH',
        'server': 'https://relay.example.com:8443',
        'via': ['203.0.113.7:443'],
      },
    ]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a link the app was started with fills the connect step', (tester) async {
    final state = fakeState(enrolled: false)..openLink(_link);
    await pumpApp(tester, state, 'ru', desktop);
    await settle(tester);
    expect(_field(tester, 'enroll-server'), 'relay.example.com:8443');
    expect(_field(tester, 'enroll-key'), 'ABCD-EFGH');
    expect(state.links.pending, isNull);
    expect((state.core as FakeCore).enrolls, isEmpty);
  });

  testWidgets('without a relay but with an own route, a link opens the connect step', (tester) async {
    final state = _ownRouteOnly();
    await pumpApp(tester, state, 'en', desktop);
    expect(find.text('Connect'), findsOneWidget, reason: 'the app, not the first run');
    state.openLink(_link);
    await settle(tester);
    await settle(tester);
    expect(_field(tester, 'enroll-server'), 'relay.example.com:8443');
    expect(_field(tester, 'enroll-key'), 'ABCD-EFGH');

    // A second link goes to the step already open, not to another one.
    state.openLink('nearspan://enroll?server=other.example.net&code=WXYZ-2345');
    await settle(tester);
    expect(find.byKey(const Key('enroll-server')), findsOneWidget);
    expect(_field(tester, 'enroll-server'), 'other.example.net');
    expect(_field(tester, 'enroll-key'), 'WXYZ-2345');
    expect((state.core as FakeCore).enrolls, isEmpty);
    expect(tester.takeException(), isNull);
  });

  for (final lang in ['en', 'ru']) {
    testWidgets('on a device already added a link only says so ($lang)', (tester) async {
      final state = fakeState();
      await pumpApp(tester, state, lang, desktop);
      state.openLink(_link);
      await settle(tester);
      expect(find.byKey(const Key('link-enrolled')), findsOneWidget);
      expect(find.textContaining('relay.example.com'), findsOneWidget, reason: 'the relay it is on');
      expect(find.textContaining('8443'), findsNothing, reason: "not the link's server");
      expect(find.byKey(const Key('enroll-server')), findsNothing);
      expect(state.links.pending, isNull);
      await tester.tap(find.text(lang == 'en' ? 'Close' : 'Закрыть'));
      await settle(tester);
      expect(find.byKey(const Key('link-enrolled')), findsNothing);
      expect((state.core as FakeCore).enrolls, isEmpty);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a link that is not a connection link is refused in words', (tester) async {
    final state = fakeState(enrolled: false);
    await pumpApp(tester, state, 'en', desktop);
    for (final bad in [
      'https://relay.example.com/?code=ABCD-EFGH',
      'nearspan://other?server=relay.example.com&code=ABCD-EFGH',
      'nearspan://enroll?server=relay&code=ABCD-EFGH',
    ]) {
      state.openLink(bad);
      await settle(tester);
      expect(find.textContaining('This link cannot be used to connect'), findsOneWidget, reason: bad);
      expect(find.byKey(const Key('enroll-server')), findsNothing, reason: bad);
      ScaffoldMessenger.of(tester.element(find.byType(Scaffold).first)).removeCurrentSnackBar();
      await settle(tester);
    }
    expect((state.core as FakeCore).enrolls, isEmpty);
  });
}
