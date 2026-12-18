import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart';

import 'fixtures.dart';

var statusCalls = 0;

void main() {
  // A refused route used to leave nothing under the field: the refresh after
  // the action cleared the error before the screen read it.
  test("the core's refusal survives the refresh after the action", () async {
    final dir = await Directory.systemTemp.createTemp('pa-app-state');
    addTearDown(() => dir.delete(recursive: true));
    final token = File('${dir.path}/api.token');
    await token.writeAsString('t1');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((req) async {
      if (req.uri.path == '/v1/status') statusCalls++;
      final Object? body = switch (req.uri.path) {
        '/v1/status' => statusJson(enrolled: false, connected: false),
        '/v1/traffic' => {'connections': [], 'events': []},
        '/v1/settings' => settingsJson(),
        '/v1/devices' => meshJson(),
        '/v1/enrollment' => <String, dynamic>{},
        '/v1/rdp' => rdpJson(),
        _ => null,
      };
      if (req.uri.path == '/v1/routes/custom') {
        req.response.statusCode = 400;
        req.response.write(jsonEncode({'error': 'security "xtls" is not supported'}));
      } else if (body == null) {
        req.response.statusCode = 404;
        req.response.write(jsonEncode({'error': 'not found'}));
      } else {
        req.response.write(jsonEncode(body));
      }
      await req.response.close();
    });
    final state = AppState(
      CoreClient(base: Uri.parse('http://127.0.0.1:${server.port}'), tokenFile: token),
      autostart: const NoAutostart(),
      windowsAccount: '',
    );
    addTearDown(state.dispose);

    expect(await state.addRoutes('vless://x?security=xtls'), isNull);
    expect(state.error, contains('not supported'));

    // Refreshes asked for while one runs join it: a slow core is not
    // flooded by the timer and the screens.
    statusCalls = 0;
    await Future.wait([for (var i = 0; i < 5; i++) state.refresh()]);
    expect(statusCalls, 1);
  });

  // The core enrolled but its answer never reached the app (a slow,
  // filtered network): the app sees the new device and reports success
  // instead of an error that invites a retry ending in "code expired".
  test('an enrollment whose answer was lost still counts', () async {
    final dir = await Directory.systemTemp.createTemp('pa-enroll');
    addTearDown(() => dir.delete(recursive: true));
    final token = File('${dir.path}/api.token');
    await token.writeAsString('t1');
    var enrolled = false;
    Object? sent;
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((req) async {
      if (req.uri.path == '/v1/enroll') {
        sent = jsonDecode(await utf8.decoder.bind(req).join());
        enrolled = true;
        final socket = await req.response.detachSocket(writeHeaders: false);
        socket.destroy();
        return;
      }
      final Object? body = switch (req.uri.path) {
        '/v1/status' => statusJson(enrolled: enrolled, connected: false),
        '/v1/traffic' => {'connections': [], 'events': []},
        '/v1/settings' => settingsJson(),
        '/v1/devices' => meshJson(),
        '/v1/enrollment' =>
          enrolled ? {'device_id': 'dev_new', 'panel_base': 'https://relay.example.com'} : <String, dynamic>{},
        '/v1/rdp' => rdpJson(),
        _ => null,
      };
      req.response.statusCode = body == null ? 404 : 200;
      req.response.write(jsonEncode(body ?? {'error': 'not found'}));
      await req.response.close();
    });
    final state = AppState(
      CoreClient(base: Uri.parse('http://127.0.0.1:${server.port}'), tokenFile: token),
      autostart: const NoAutostart(),
      windowsAccount: '',
    );
    addTearDown(state.dispose);
    await state.refresh();
    expect(await state.enroll('ABCD-EFGH', server: 'https://relay.example.com', via: ['203.0.113.7:443']), isTrue);
    expect(state.error, isNull);
    // The relay's address and the bare key, as the core takes them.
    expect(sent, {
      'server': 'https://relay.example.com',
      'code': 'ABCD-EFGH',
      'via': ['203.0.113.7:443'],
      'name': '',
    });
  });

  // A fake core whose answers a test can slow down or count.
  Future<({AppState state, Map<String, int> calls, Map<String, Completer<void>> gates})> fakeCore({
    Map<String, dynamic> Function()? status,
    Duration statusTimeout = const Duration(seconds: 8),
    DateTime Function()? now,
  }) async {
    final dir = await Directory.systemTemp.createTemp('pa-fake-core');
    addTearDown(() => dir.delete(recursive: true));
    final token = File('${dir.path}/api.token');
    await token.writeAsString('t1');
    final calls = <String, int>{};
    final gates = <String, Completer<void>>{};
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((req) async {
      final path = req.uri.path;
      calls[path] = (calls[path] ?? 0) + 1;
      await gates[path]?.future;
      final Object? body = switch (path) {
        '/v1/status' ||
        '/v1/connect' ||
        '/v1/disconnect' => status?.call() ?? statusJson(connected: path == '/v1/connect'),
        '/v1/traffic' => {'connections': [], 'events': []},
        '/v1/settings' => settingsJson(),
        '/v1/devices' => meshJson(),
        '/v1/enrollment' => <String, dynamic>{},
        '/v1/rdp' => rdpJson(),
        '/v1/subscriptions/refresh' => <String, dynamic>{},
        _ => null,
      };
      req.response.statusCode = body == null ? 404 : 200;
      req.response.write(jsonEncode(body ?? {'error': 'not found'}));
      await req.response.close();
    });
    final state = AppState(
      CoreClient(base: Uri.parse('http://127.0.0.1:${server.port}'), tokenFile: token, statusTimeout: statusTimeout),
      autostart: const NoAutostart(),
      windowsAccount: '',
      now: now,
    );
    addTearDown(state.dispose);
    return (state: state, calls: calls, gates: gates);
  }

  // The connect button used to share "busy" with every other action: while
  // subscriptions refreshed (up to 90 s) or a code was checked, the VPN
  // could not be turned on or off.
  test('a slow action elsewhere does not lock the connect button', () async {
    final core = await fakeCore(status: () => statusJson(connected: true));
    final state = core.state;
    await state.refresh();
    core.gates['/v1/subscriptions/refresh'] = Completer<void>();
    final slow = state.refreshSubscriptions();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(state.busy, isTrue);
    expect(state.toggling, isFalse, reason: 'the button is free while another action runs');

    await state.toggleConnection();
    expect(core.calls['/v1/disconnect'], 1, reason: 'the press went through at once');
    expect(state.busy, isTrue, reason: 'the slow action is still under way');

    core.gates['/v1/subscriptions/refresh']!.complete();
    await slow;
    expect(state.busy, isFalse);
  });

  // A slow start answers after seconds. Pressing the button again meanwhile
  // used to do nothing; it calls the start off.
  test('a press while the connect is still being answered calls it off', () async {
    var wanted = false;
    final core = await fakeCore(status: () => statusJson(connected: false, wanted: wanted));
    final state = core.state;
    await state.refresh();
    core.gates['/v1/connect'] = Completer<void>();
    final first = state.toggleConnection();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(state.toggling, isTrue);
    expect(state.connectPending, isTrue);

    await state.toggleConnection();
    expect(core.calls['/v1/disconnect'], 1, reason: 'Off went to the core at once');
    await state.toggleConnection();
    expect(core.calls['/v1/disconnect'], 1, reason: 'and only once');

    // The late answer of the connect ("wanted") must not undo it on screen.
    wanted = true;
    core.gates['/v1/connect']!.complete();
    wanted = false;
    await first;
    expect(core.calls['/v1/connect'], 1);
    expect(state.toggling, isFalse);
    expect(state.connectPending, isFalse);
    expect(state.status!.active, isFalse);
  });

  test('a second press while a disconnect is under way is ignored', () async {
    final core = await fakeCore(status: () => statusJson(connected: true));
    final state = core.state;
    await state.refresh();
    core.gates['/v1/disconnect'] = Completer<void>();
    final first = state.toggleConnection();
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await state.toggleConnection();
    core.gates['/v1/disconnect']!.complete();
    await first;
    expect(core.calls['/v1/disconnect'], 1);
    expect(core.calls['/v1/connect'], isNull);
  });

  // The state is shown as soon as the core gives it; a slow answer to
  // something else (the Remote Desktop checklist) does not hold it back.
  test('the status does not wait for slower answers', () async {
    var connected = false;
    final core = await fakeCore(status: () => statusJson(connected: connected));
    final state = core.state;
    await state.refresh();
    expect(state.status!.connected, isFalse);

    connected = true;
    core.gates['/v1/rdp'] = Completer<void>();
    final refresh = state.refresh();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(state.status!.connected, isTrue, reason: 'shown while /v1/rdp has not answered');
    core.gates['/v1/rdp']!.complete();
    await refresh;
    expect(state.error, isNull);
  });

  // Hidden, only what the tray shows is asked for.
  test('a hidden window asks the core for the state only', () async {
    final core = await fakeCore();
    final state = core.state;
    await state.refresh();
    expect(core.calls['/v1/traffic'], 1);

    state.setVisible(false);
    core.calls.clear();
    await state.refresh();
    expect(core.calls['/v1/status'], 1);
    expect(core.calls.keys.toSet(), {'/v1/status', '/v1/update'});

    state.setVisible(true);
    await state.refresh();
    expect(core.calls['/v1/traffic'], 1);
    expect(core.calls['/v1/devices'], 1);
  });

  // Opened while a hidden-mode refresh (the state only) is still under way:
  // the screens are filled right after it, not at the next tick.
  test('a window opened during a hidden refresh gets its data at once', () async {
    final core = await fakeCore();
    final state = core.state;
    state.start();
    await state.refresh();
    state.setVisible(false);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    core.calls.clear();

    // Held on its last answer: by now it has decided what to ask for.
    core.gates['/v1/update'] = Completer<void>();
    final hidden = state.refresh();
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(core.calls['/v1/update'], 1);
    state.setVisible(true);
    final gate = core.gates.remove('/v1/update')!;
    gate.complete();
    await hidden;
    expect(core.calls['/v1/traffic'], isNull, reason: 'the hidden refresh asked for the state only');
    // The full refresh follows on its own, well before the 2-second timer.
    for (var i = 0; i < 20 && core.calls['/v1/traffic'] == null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }
    expect(core.calls['/v1/traffic'], 1);
    expect(core.calls['/v1/devices'], 1);
  });

  // A core that runs but no longer answers (hung, or dropping every
  // request) used to leave the screens and the tray on its last state,
  // "Protected" included, for as long as it stayed so: only a core that was
  // not running at all was shown as down.
  test('a core that stops answering is shown as down, not as its last state', () async {
    var clock = DateTime(2026, 12, 18, 10);
    final core = await fakeCore(
      status: () => statusJson(connected: true, mode: 'primary'),
      statusTimeout: const Duration(milliseconds: 200),
      now: () => clock,
    );
    final state = core.state;
    await state.refresh();
    expect(state.status?.connected, isTrue);
    expect(state.coreDown, isFalse);

    // The core hangs. One lost answer is not yet "down": a request lost
    // while the core restarts must not make the screen blink.
    final hang = core.gates['/v1/status'] = Completer<void>();
    addTearDown(() => hang.isCompleted ? null : hang.complete());
    await state.refresh();
    expect(state.statusError, 'core-timeout');
    expect(state.coreDown, isFalse);

    // Still nothing after a while: the last state is old news.
    clock = clock.add(AppState.coreSilence);
    await state.refresh();
    expect(state.coreNotAnswering, isTrue);
    expect(state.coreDown, isTrue);
    expect(state.status?.connected, isTrue, reason: 'kept, for the "as of" line, but not shown as the present');

    // It answers again.
    hang.complete();
    core.gates.remove('/v1/status');
    await state.refresh();
    expect(state.coreDown, isFalse);
    expect(state.statusError, isNull);
  });
}
