import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/models.dart';

import 'fixtures.dart';

void main() {
  test('status parses the core JSON including Go zero times', () {
    final st = CoreStatus.fromJson(statusJson());
    expect(st.enrolled, isTrue);
    expect(st.mode, Mode.reserve);
    expect(st.failover.active, 'hy2-main');
    expect(st.labelFor('hy2-main'), 'Hysteria2 · сервер 1');
    expect(st.failover.routes.first.latencyMs, 38);
    expect(st.failover.routes.first.lastCheck, isNull);
    expect(st.failover.nextAttemptAt, isNull);
    expect(st.ruleSets.first.enabled, isTrue);
  });

  test('status names the saved files the core had to set aside', () {
    expect(CoreStatus.fromJson(statusJson()).stateReset, isEmpty);
    final st = CoreStatus.fromJson({...statusJson(), 'state_reset': ['settings', 7, 'device']});
    expect(st.stateReset, ['settings', 'device']);
    expect(st.routeTakenBy, '');
    expect(CoreStatus.fromJson({...statusJson(), 'route_taken_by': 'throne-tun'}).routeTakenBy, 'throne-tun');
  });

  test('disconnected status shows off regardless of the last failover mode', () {
    expect(CoreStatus.fromJson(statusJson(connected: false)).mode, Mode.off);
  });

  test('settings round-trip keeps every field', () {
    final s = LocalSettings.fromJson(settingsJson());
    final again = LocalSettings.fromJson(s.toJson());
    expect(again.rules.map((r) => r.toJson()).toList(), s.rules.map((r) => r.toJson()).toList());
    expect(again.ruleSets, {'partner-sites': true});
    expect(again.killSwitch, isTrue);
    expect(s.rules[1].kind, RuleKind.app);
    expect(s.rules[2].action, RuleAction.block);
  });

  test('settings never send the user routes back: the core owns them', () {
    final s = LocalSettings.fromJson(settingsJson());
    expect(s.extraRoutes, hasLength(2));
    expect(s.subscriptions.first.updatedAt, isNotNull);
    expect(s.subscriptions.last.error, 'HTTP 404');
    final json = s.copyWith(autoConnect: false).toJson();
    expect(json.containsKey('extra_routes'), isFalse);
    expect(json.containsKey('subscriptions'), isFalse);
    expect(json['auto_connect'], isFalse);
  });

  test('a failed start that is being retried counts as active', () {
    final st = CoreStatus.fromJson(statusJson(connected: false, wanted: true));
    expect(st.active, isTrue);
    expect(st.mode, Mode.off);
    expect(st.nextRetryAt, isNotNull);
    expect(st.routes.last.custom, isTrue);
  });

  test('RDP checklist is complete only when every item is green', () {
    expect(RdpStatus.fromJson(rdpJson()).complete, isFalse);
    expect(RdpStatus.fromJson(rdpJson(done: true)).complete, isTrue);
  });

  test('traffic records treat a zero end time as still running', () {
    final r = connectionsJson().map(TrafficRecord.fromJson).toList();
    expect(r.first.end, isNull);
    expect(r[1].end, isNotNull);
    expect(r[2].path, 'mesh');
  });
}
