import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/link_offer.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/core/tray.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/main.dart';
import 'package:nearspan/ui/common.dart';
import 'package:nearspan/ui/exceptions_screen.dart';
import 'package:nearspan/ui/network_setup.dart';
import 'package:nearspan/ui/qr_scan.dart';
import 'package:nearspan/ui/route_groups.dart';

import 'fixtures.dart';
import 'rule_sets_test.dart' show SetCore, openExceptions, setsState;
import 'screens_test.dart' show FakeCore, afterAction, desktop, fakeState, phone, pumpApp, settle;

/// A core that answers everything, keeps the settings it is given, and can
/// hold ([gate]) or refuse ([refuse]) whatever changes something.
class _Core extends FakeCore {
  LocalSettings stored = LocalSettings.fromJson(settingsJson());
  Map<String, dynamic> statusNow = statusJson();
  Map<String, dynamic> meshNow = meshJson();
  final asked = <String>[];
  Completer<void>? gate;
  CoreException? refuse;

  Future<void> _change(String what) async {
    asked.add(what);
    if (gate != null) await gate!.future;
    if (refuse != null) throw refuse!;
  }

  @override
  Future<CoreStatus> status() async => CoreStatus.fromJson(statusNow);
  @override
  Future<LocalSettings> settings() async => stored;
  @override
  Future<LocalSettings> updateSettings(LocalSettings next) async {
    await _change('settings');
    stored = LocalSettings.fromJson(next.toJson());
    if (stored.folderSource == 'local') {
      meshNow = {
        ...meshNow,
        'folder_source': 'local',
        'folders': [
          for (final f in stored.folders) {'name': f.name, 'devices': f.devices},
        ],
      };
    }
    return stored;
  }

  @override
  Future<MeshInfo> devices() async => MeshInfo.fromJson(meshNow);
  @override
  Future<CoreStatus> connect() async {
    await _change('connect');
    return status();
  }

  @override
  Future<CoreStatus> disconnect() async {
    await _change('disconnect');
    return status();
  }

  @override
  Future<RdpStatus> rdp({String user = ''}) async => RdpStatus.fromJson({...rdpJson(done: true), 'builtin_open': true});
  @override
  Future<RdpStatus> rdpAction(String action, {String user = ''}) async {
    await _change('rdp $action');
    return rdp();
  }

  @override
  Future<MeshInfo> setNetwork({required String kind, String controlUrl = '', String authKey = ''}) async {
    await _change('network $kind');
    statusNow = {...statusNow, 'network': kind};
    meshNow = {...meshNow, 'network': kind, 'control_url': controlUrl, 'state': 'Running'};
    return devices();
  }

  @override
  Future<void> eraseData() => _change('erase');

  @override
  Future<PeerInfo> peer(String ip) async {
    asked.add('peer');
    return PeerInfo.fromJson({'known': false});
  }

  @override
  Future<AddReport> addRoutesReport(String input) async {
    await _change('add');
    return (added: 1, services: 0, serviceIds: const <String>[]);
  }
}

AppState _state(_Core core) => AppState(core, autostart: const NoAutostart(), windowsAccount: r'HOME-PC\Anna')
  ..status = CoreStatus.fromJson(core.statusNow)
  ..settings = core.stored
  ..settingsLoaded = true
  ..connections = connectionsJson().map(TrafficRecord.fromJson).toList()
  ..mesh = MeshInfo.fromJson(core.meshNow)
  ..enrollment = EnrollmentInfo.fromJson({'panel_base': 'https://relay.example.com', 'device_id': 'dev_1'})
  ..rdp = RdpStatus.fromJson({...rdpJson(done: true), 'builtin_open': true});

final _no = CoreException('administrator required', status: 403, code: 'admin_required');

/// Opens a section of the desktop window by its place in the navigation.
Future<void> _open(WidgetTester tester, IconData icon) async {
  await tester.tap(find.byIcon(icon).first);
  await settle(tester);
}

Future<void> _press(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pump();
  await tester.tap(f);
  await afterAction(tester);
}

/// What [gate] holds goes on.
Future<void> _release(WidgetTester tester, _Core core) async {
  core.gate!.complete();
  core.gate = null;
  await afterAction(tester);
}

Map<String, List<String>> _foldersOf(_Core core) => {for (final f in core.stored.folders) f.name: f.devices};

String _typed(WidgetTester tester, Finder field) => tester.widget<TextField>(field).controller!.text;

/// The route in use was pinned by hand and is down.
Map<String, dynamic> _pinnedDown() {
  final s = statusJson(mode: 'pinned');
  final failover = {...s['failover'] as Map<String, dynamic>};
  failover['routes'] = [
    for (final r in failover['routes'] as List)
      {...r as Map<String, dynamic>, if (r['id'] == 'vless-main') 'health': 'down'},
  ];
  return {...s, 'failover': failover};
}

void _folders(_Core core, Map<String, List<String>> folders) {
  final json = [
    for (final MapEntry(:key, :value) in folders.entries) {'name': key, 'devices': value},
  ];
  core
    ..stored = LocalSettings.fromJson({...settingsJson(), 'folder_source': 'local', 'folders': json})
    ..meshNow = {...meshJson(), 'folder_source': 'local', 'folders': json};
}

void main() {
  late AppLocalizations en;
  setUpAll(() async => en = await AppLocalizations.delegate.load(const Locale('en')));

  // A phone with a camera cut into its screen (iPhone 17: 59 and 34 points).
  testWidgets('the bar of sections keeps no room for the top of the screen', (tester) async {
    tester.view.padding = const FakeViewPadding(top: 59, bottom: 34);
    tester.view.viewPadding = const FakeViewPadding(top: 59, bottom: 34);
    await pumpApp(tester, fakeState(), 'en', phone);
    final bar = tester.getRect(find.byType(NavigationBar));
    expect(bar.height, 68 + 34);
    expect(bar.bottom, phone.height);
    expect(tester.getTopLeft(find.text('Home').first).dy, greaterThan(59));
  });

  group('home', () {
    testWidgets('a pinned route that is down is no protection: said, with the way out', (tester) async {
      final core = _Core()..statusNow = _pinnedDown();
      final state = _state(core);
      await pumpApp(tester, state, 'en', desktop);
      expect(find.text(en.statePinnedDown), findsOneWidget);
      expect(find.text(en.statePinned), findsNothing);
      expect(find.text(en.routeActive), findsNothing, reason: 'the dead route is not "in use" in green');
      expect(trayStateFor(state.status, coreDown: false), TrayState.blocked);
      await tester.tap(find.byKey(const Key('home-unpin')));
      await afterAction(tester);
      expect(core.pins, ['']);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the connect button works from the keyboard and shows the focus', (tester) async {
      final core = _Core();
      await pumpApp(tester, _state(core), 'en', desktop);
      final button = find.ancestor(of: find.text('Disconnect'), matching: find.byType(FocusableActionDetector)).first;
      bool focused() =>
          FocusManager.instance.primaryFocus?.context?.findAncestorWidgetOfExactType<FocusableActionDetector>() ==
          tester.widget(button);
      for (var i = 0; i < 40 && !focused(); i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }
      expect(focused(), isTrue, reason: 'Tab reaches it');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await afterAction(tester);
      expect(core.asked, ['disconnect']);
    });

    testWidgets('a refused change is said, whatever control asked for it', (tester) async {
      final core = _Core()..refuse = _no;
      final state = _state(core)..update = UpdateInfo.fromJson({'state': 'ready', 'latest': '9.9.9', 'enabled': true});
      await pumpApp(tester, state, 'en', desktop);
      await tester.tap(find.byKey(const Key('update-install')));
      await afterAction(tester);
      expect(find.byKey(const Key('action-failed')), findsOneWidget);
    });

    testWidgets('a clipboard link stays offered until it is added', (tester) async {
      final core = _Core()..refuse = CoreException('core-timeout');
      final state = _state(core)
        ..clipboardOffer = (
          kind: OfferKind.routes,
          text: 'vless://x@203.0.113.5:443',
          host: '203.0.113.5',
          enroll: null,
        );
      await pumpApp(tester, state, 'en', desktop);
      await tester.tap(find.byKey(const Key('clipboard-offer-add')));
      await afterAction(tester);
      expect(find.text(en.errCoreTimeout), findsOneWidget, reason: 'plain words, not "core-timeout"');
      expect(state.clipboardOffer, isNotNull);
      core.refuse = null;
      await tester.tap(find.byKey(const Key('clipboard-offer-add')));
      await afterAction(tester);
      expect(state.clipboardOffer, isNull);
      expect(find.text(en.customRoutesAdded(1)), findsOneWidget);
    });

    testWidgets('typed text outlives a visit to another section, "Add a server" goes to its field', (tester) async {
      final core = _Core();
      await pumpApp(tester, _state(core), 'en', desktop);
      await tester.enterText(find.byKey(const Key('quick-add-field')), 'half-typed.example');
      await _open(tester, Icons.tune_rounded);
      final field = find.byKey(const Key('custom-routes-input'));
      await tester.ensureVisible(field);
      await tester.enterText(field, 'vless://half');
      await tester.tap(find.byIcon(Icons.shield_outlined).first);
      await settle(tester);
      String text(Finder f) => tester.widget<TextField>(f).controller!.text;
      expect(text(find.byKey(const Key('quick-add-field'))), 'half-typed.example');
      await _open(tester, Icons.tune_rounded);
      expect(text(field), 'vless://half');
    });

    testWidgets('a link added while another section is open does not wait in its field', (tester) async {
      final core = _Core()..gate = Completer<void>();
      final state = _state(core);
      await pumpApp(tester, state, 'en', desktop);
      await _open(tester, Icons.tune_rounded);
      final field = find.byKey(const Key('custom-routes-input'));
      await tester.ensureVisible(field);
      await tester.enterText(field, 'vless://secret@203.0.113.5:443');
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('custom-routes-add')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custom-routes-add')));
      await tester.pump();
      await _open(tester, Icons.shield_outlined);
      await _open(tester, Icons.tune_rounded);
      expect(_typed(tester, field), 'vless://secret@203.0.113.5:443', reason: 'not added yet');
      await _release(tester, core);
      expect(core.asked, ['add']);
      expect(state.drafts, isEmpty);
      expect(_typed(tester, field), isEmpty, reason: 'also in the page opened anew');
    });

    testWidgets('a site sent direct from Home while Home is left is no draft; refused, it is said', (tester) async {
      final core = _Core()..gate = Completer<void>();
      final state = _state(core);
      await pumpApp(tester, state, 'en', desktop);
      Future<void> add() async {
        await tester.enterText(find.byKey(const Key('quick-add-field')), 'example.net');
        await tester.pump();
        await tester.tap(find.byKey(const Key('quick-add-button')));
        await tester.pump();
        await _open(tester, Icons.tune_rounded);
        await _release(tester, core);
      }

      await add();
      expect(state.drafts, isEmpty);
      await _open(tester, Icons.shield_outlined);
      core
        ..gate = Completer<void>()
        ..refuse = _no;
      await add();
      expect(state.drafts, {'quick-add': 'example.net'});
      expect(find.byKey(const Key('action-failed')), findsOneWidget);
    });

    testWidgets('"Delete my data" deletes what was typed and not sent', (tester) async {
      final core = _Core();
      final state = _state(core);
      await pumpApp(tester, state, 'en', desktop);
      await _open(tester, Icons.tune_rounded);
      final field = find.byKey(const Key('custom-routes-input'));
      await tester.ensureVisible(field);
      await tester.enterText(field, 'vless://secret@203.0.113.5:443');
      await tester.runAsync(state.eraseData);
      await tester.pump();
      expect(state.drafts, isEmpty);
      expect(field.evaluate().isEmpty || _typed(tester, field).isEmpty, isTrue);
    });

    testWidgets('Settings opened by "Add a server" stay where they are when the window changes', (tester) async {
      final core = _Core()
        ..statusNow = {...statusJson(connected: false, enrolled: false), 'routes': <Object>[], 'network': 'tailscale'};
      await pumpApp(tester, _state(core), 'en', desktop);
      await tester.tap(find.byKey(const Key('home-add-server')));
      await tester.pumpAndSettle();
      FocusManager.instance.primaryFocus?.unfocus();
      final page = find.byKey(const PageStorageKey('settings'));
      await tester.drag(page, const Offset(0, 5000));
      await tester.pumpAndSettle();
      tester.view.physicalSize = const Size(700, 800);
      await tester.pumpAndSettle();
      final field = tester.widget<TextField>(find.byKey(const Key('custom-routes-input')));
      expect(field.focusNode!.hasFocus, isFalse);
      final scroll = find.descendant(of: page, matching: find.byType(Scrollable)).first;
      expect(tester.state<ScrollableState>(scroll).position.pixels, 0);
    });

    testWidgets('two routes moved in a row are both moved', (tester) async {
      Future<void> move(int index, String how) async {
        await tester.tap(find.byKey(ValueKey('route-menu-$index')).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text(how).last);
        await tester.pumpAndSettle();
      }

      final ids = [for (final r in statusJson()['routes'] as List) (r as Map)['id'] as String];
      final wanted = [ids[1], ids[0], ids[3], ids[2], ...ids.skip(4)];
      // In a group of the person's own.
      final core = _Core()
        ..stored = LocalSettings.fromJson({
          ...settingsJson(),
          'route_groups': [
            {'id': 'g-0000000001', 'label': 'First', 'routes': ids},
          ],
        })
        ..gate = Completer<void>();
      await pumpApp(tester, _state(core), 'en', desktop);
      await move(1, en.routeMoveDown);
      await move(4, en.routeMoveUp);
      await _release(tester, core);
      await afterAction(tester);
      expect(core.stored.routeGroups.single.routes, wanted);
      await tester.pumpWidget(const SizedBox());

      // And in the plain list.
      // The second route is down: it keeps its place and is not moved.
      final plain = _OrderCore()
        ..statusNow = statusJson(mode: 'primary')
        ..gate = Completer<void>();
      await pumpApp(tester, _state(plain), 'en', desktop);
      await move(1, en.routeMoveDown);
      await move(5, en.routeMoveUp);
      await _release(tester, plain);
      await afterAction(tester);
      expect(plain.stored.routeOrder, [ids[2], ids[1], ids[0], ids[4], ids[3]]);
    });

    testWidgets('a screen reader is told of a new state, not of every second', (tester) async {
      final handle = tester.ensureSemantics();
      Map<String, dynamic> retry(int seconds) => {
        ...statusJson(mode: 'reconnecting'),
        'failover': {
          ...statusJson(mode: 'reconnecting')['failover'] as Map<String, dynamic>,
          'mode': 'reconnecting',
          'next_attempt_at': DateTime.now().toUtc().add(Duration(seconds: seconds)).toIso8601String(),
        },
      };
      final core = _Core()..statusNow = retry(30);
      final state = _state(core);
      await pumpApp(tester, state, 'en', desktop);
      await tester.pump(const Duration(seconds: 1));
      final live = find.semantics.byPredicate((n) => n.getSemanticsData().flagsCollection.isLiveRegion);
      final before = live.evaluate().single;
      expect(before.label, en.stateReconnecting);
      state
        ..status = CoreStatus.fromJson(retry(20))
        ..notifyListeners();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      final after = live.evaluate().single;
      expect((after.id, after.label), (before.id, en.stateReconnecting));
      handle.dispose();
    });

    testWidgets('"Add a server" opens Settings at the field for the link', (tester) async {
      final core = _Core()
        ..statusNow = {...statusJson(connected: false, enrolled: false), 'routes': <Object>[], 'network': 'tailscale'};
      await pumpApp(tester, _state(core), 'en', desktop);
      await tester.tap(find.byKey(const Key('home-add-server')));
      await tester.pumpAndSettle();
      final field = find.byKey(const Key('custom-routes-input'));
      expect(tester.widget<TextField>(field).focusNode!.hasFocus, isTrue);
      final y = tester.getCenter(field).dy;
      expect(y > 0 && y < desktop.height, isTrue, reason: 'in sight, at $y');
    });
  });

  testWidgets('the statistics question does not lock the app when its answer cannot be saved', (tester) async {
    final core = _Core()..refuse = _no;
    core.stored = core.stored.copyWith(statisticsAsked: '');
    await pumpApp(tester, _state(core), 'en', desktop);
    await tester.tap(find.byKey(const Key('consent-yes')));
    await afterAction(tester);
    expect(find.byKey(const Key('consent-error')), findsOneWidget);
    await tester.tap(find.byKey(const Key('consent-later')));
    await settle(tester);
    expect(find.byKey(const Key('consent-yes')), findsNothing);
    expect(find.byKey(const Key('quick-add-field')), findsOneWidget, reason: 'the app itself');
  });

  group('devices', () {
    Future<void> open(WidgetTester tester, AppState state) async {
      await pumpApp(tester, state, 'en', const Size(1280, 1600));
      await _open(tester, Icons.desktop_windows_outlined);
    }

    testWidgets('remote access that could not be closed is said, not passed over', (tester) async {
      final core = _Core()..refuse = _no;
      await open(tester, _state(core));
      final why = errorText(en, 'admin_required', _no.message);
      expect(find.text(why), findsNothing);
      await _press(tester, find.text(en.rdpCloseBuiltin));
      expect(find.text(why), findsOneWidget);
      await _press(tester, find.byKey(const Key('rdp-turn-off')));
      await _press(tester, find.descendant(of: find.byType(AlertDialog), matching: find.byType(FilledButton)));
      expect(core.asked, ['rdp close-builtin', 'rdp disallow']);
      expect(find.text(why), findsOneWidget);
    });

    testWidgets('"Add device" opens its window at once, and a failed key can be asked for again', (tester) async {
      final core = _KeyCore();
      await open(tester, _state(core));
      await tester.tap(find.text(en.addDevice));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byKey(const Key('add-device-wait')), findsOneWidget);
      core.key.completeError(CoreException('panel: unavailable', code: 'panel_unavailable'));
      await afterAction(tester);
      expect(find.text(en.errPanelUnavailable), findsOneWidget);
      core.key = Completer()..complete(EnrollCode.fromJson(core.issueAnswer));
      await _press(tester, find.byKey(const Key('add-device-retry')));
      expect(find.text('ABCD-EFGH'), findsOneWidget);
      expect(find.byKey(const Key('add-device-error')), findsNothing);
    });

    testWidgets('Enter and Space on a button in a row press that button only', (tester) async {
      final core = _Core();
      final state = _state(core);
      await open(tester, state);
      final star = find.descendant(
        of: find.byKey(const ValueKey('device-home-pc')),
        matching: find.byTooltip(en.favoriteAdd),
      );
      Focus.of(tester.element(find.descendant(of: star, matching: find.byType(Icon)))).requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await afterAction(tester);
      expect(core.asked, ['settings'], reason: 'the star, not a remote desktop');
      expect(core.stored.deviceMarks['home-pc']!.favorite, isTrue);
    });

    testWidgets('stars pressed in a row are all kept', (tester) async {
      final core = _Core()..gate = Completer<void>();
      core.meshNow = {
        ...core.meshNow,
        'devices': [
          ...core.meshNow['devices'] as List,
          {
            'name': 'nas',
            'dns_name': 'nas.pa.internal',
            'os': 'linux',
            'ips': ['100.64.0.9'],
            'online': true,
            'self': false,
          },
        ],
      };
      await open(tester, _state(core));
      Finder star(String name) =>
          find.descendant(of: find.byKey(ValueKey('device-$name')), matching: find.byTooltip(en.favoriteAdd));
      await tester.tap(star('home-pc'));
      await tester.pump();
      await tester.tap(star('phone'));
      await tester.pump();
      await tester.tap(star('nas'));
      await tester.pump();
      await _release(tester, core);
      await afterAction(tester);
      expect(core.stored.deviceMarks.keys, containsAll(['home-pc', 'phone', 'nas']));
      expect(find.byKey(const Key('action-failed')), findsNothing);
    });

    testWidgets('"Connect VPN" is done at once and only once, whatever else runs', (tester) async {
      final core = _Core()
        ..statusNow = statusJson(connected: false)
        ..stored = LocalSettings.fromJson({...settingsJson(), 'mesh_always': false})
        ..meshNow = {...meshJson(), 'state': 'stopped'}
        ..gate = Completer<void>();
      final state = _state(core);
      await open(tester, state);
      await tester.tap(find.byKey(const Key('mesh-turn-on')));
      await tester.pump();
      final connect = find.byKey(const Key('mesh-connect-vpn'));
      await tester.tap(connect);
      await tester.pump(const Duration(milliseconds: 300));
      expect(core.asked, ['settings', 'connect'], reason: 'not after the slow one');
      expect(tester.widget<OutlinedButton>(connect).onPressed, isNull);
      await tester.tap(connect, warnIfMissed: false);
      await tester.pump();
      await _release(tester, core);
      expect(core.asked, ['settings', 'connect']);
      expect(find.byKey(const Key('action-failed')), findsNothing);
    });

    testWidgets('a window stays while its save runs, and closing it never takes the page along', (tester) async {
      final core = _Core();
      _folders(core, {'Office': []});
      await open(tester, _state(core));
      Future<void> save(String name) async {
        core.gate = Completer<void>();
        await tester.enterText(find.byKey(const Key('folder-name')), name);
        await tester.pump();
        await tester.tap(find.byKey(const Key('folder-save')));
        await tester.pump(const Duration(milliseconds: 50));
      }

      await tester.tap(find.text(en.folderNew));
      await tester.pumpAndSettle();
      core.refuse = _no;
      await save('Accounting');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.tap(find.text(en.cancel), warnIfMissed: false);
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const Key('unsaved-dialog')), findsNothing);
      await _release(tester, core);
      expect(_typed(tester, find.byKey(const Key('folder-name'))), 'Accounting');
      expect(find.text(errorText(en, _no.code, _no.message)), findsOneWidget);

      core.refuse = null;
      await save('Accounting');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await _release(tester, core);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('folder-name')), findsNothing);
      expect(find.byKey(const Key('devices-search')), findsOneWidget, reason: 'the page is still there');
      expect(_foldersOf(core).keys, ['Office', 'Accounting']);
    });

    for (final many in [true, false]) {
      testWidgets('a move can be taken back from another section (${many ? 'several' : 'one'})', (tester) async {
        final core = _Core();
        _folders(core, {'Office': [], 'Home': []});
        await open(tester, _state(core));
        if (many) {
          await tester.longPress(find.byKey(const ValueKey('device-home-pc')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('bulk-select-all')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('bulk-move')));
        } else {
          await tester.tap(find.byKey(const Key('device-menu-home-pc')));
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('menu-move')));
        }
        await tester.pumpAndSettle();
        await _press(tester, find.byKey(const Key('folder-pick-Office')));
        expect(_foldersOf(core)['Office'], contains('home-pc'));
        await _open(tester, Icons.receipt_long_outlined);
        await tester.tap(find.text(en.undo));
        await afterAction(tester);
        expect(_foldersOf(core), {'Office': <String>[], 'Home': <String>[]});
      });
    }

    testWidgets('a new folder to move into is asked for until it could be made', (tester) async {
      final core = _Core()..refuse = _no;
      _folders(core, {'Office': []});
      await open(tester, _state(core));
      await tester.tap(find.byKey(const Key('device-menu-home-pc')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-move')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(Key('folder-pick-${en.folderNew}')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('folder-name')), 'Servers');
      await tester.pump();
      await _press(tester, find.byKey(const Key('folder-save')));
      expect(_typed(tester, find.byKey(const Key('folder-name'))), 'Servers');
      core.refuse = null;
      await _press(tester, find.byKey(const Key('folder-save')));
      expect(find.byKey(const Key('folder-name')), findsNothing);
      expect(_foldersOf(core), {
        'Office': <String>[],
        'Servers': ['home-pc'],
      });
    });

    testWidgets('the groups window and the Undo of a deleted group survive a refusal', (tester) async {
      final core = _Core()..refuse = _no;
      core.stored = LocalSettings.fromJson({
        ...settingsJson(),
        'device_groups': ['Office'],
        'device_marks': {
          'home-pc': {
            'groups': ['Office'],
          },
        },
      });
      await open(tester, _state(core));
      await tester.tap(find.byKey(const Key('device-menu-home-pc')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-groups')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('group-new')), 'Servers');
      await tester.pump();
      await _press(tester, find.byKey(const Key('groups-save')));
      expect(find.byKey(const Key('groups-save-error')), findsOneWidget);
      core.refuse = null;
      await _press(tester, find.byKey(const Key('groups-save')));
      expect(find.byKey(const Key('group-new')), findsNothing);
      expect(core.stored.deviceMarks['home-pc']!.groups, ['Office', 'Servers']);

      await tester.tap(find.byKey(const Key('groups-manage')));
      await tester.pumpAndSettle();
      await _press(tester, find.byKey(const Key('group-delete-Office')));
      core.refuse = _no;
      await _press(tester, find.byKey(const Key('group-undo')));
      expect(find.byKey(const Key('groups-error')), findsOneWidget);
      core.refuse = null;
      await _press(tester, find.byKey(const Key('group-undo')));
      expect(find.byKey(const Key('groups-error')), findsNothing);
      expect(find.byKey(const Key('group-undo')), findsNothing);
      expect(core.stored.deviceGroups, ['Office', 'Servers']);
      expect(core.stored.deviceMarks['home-pc']!.groups, unorderedEquals(['Office', 'Servers']));
    });

    testWidgets('a folder brought back leaves the list at the folders it shows', (tester) async {
      final core = _Core();
      _folders(core, {
        'Office': ['home-pc'],
      });
      final state = _state(core);
      await open(tester, state);
      await tester.tap(find.byTooltip(en.folderActions).first);
      await tester.pumpAndSettle();
      await _press(tester, find.text(en.folderDelete).last);
      await tester.runAsync(() => state.setFolderSource('relay'));
      core.meshNow = {...core.meshNow, 'folder_source': 'relay'};
      await tester.pump();
      await tester.tap(find.text(en.undo));
      await afterAction(tester);
      expect(core.stored.folderSource, 'relay');
      expect(_foldersOf(core), {
        'Office': ['home-pc'],
      });
    });

    testWidgets('a press on a folder during a search does not fold it for later', (tester) async {
      final core = _Core();
      _folders(core, {
        'Office': ['home-pc'],
      });
      await open(tester, _state(core));
      await tester.enterText(find.byKey(const Key('devices-search')), 'home');
      await tester.pumpAndSettle();
      await tester.tap(find.text('Office'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('devices-search-clear')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('device-home-pc')), findsOneWidget);
    });

    for (final (scale, beside) in [(1.0, true), (1.3, false)]) {
      testWidgets('on a phone the address has its place at text size $scale', (tester) async {
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(tester, _state(_Core()), 'en', const Size(360, 2400));
        await tester.tap(find.byIcon(Icons.desktop_windows_outlined).last);
        await settle(tester);
        // A phone has no Remote Desktop: only the star and the menu.
        final row = find.byKey(const ValueKey('device-phone'));
        final address = tester.getRect(find.descendant(of: row, matching: find.textContaining('100.64.0.')).first);
        final star = tester.getRect(find.descendant(of: row, matching: find.byKey(const Key('device-star-phone'))));
        expect(star.top < address.bottom, beside);
      });
    }

    testWidgets('a key that has just come is not called expired by a clock ahead of time', (tester) async {
      final core = _KeyCore();
      core.key.complete(
        EnrollCode.fromJson({
          ...core.issueAnswer,
          'expires_at': DateTime.now().subtract(const Duration(minutes: 5)).millisecondsSinceEpoch ~/ 1000,
        }),
      );
      await open(tester, _state(core));
      await _press(tester, find.text(en.addDevice));
      expect(find.text(en.keyExpired), findsNothing);
      await tester.pump(const Duration(minutes: 11));
      expect(find.text(en.keyExpired), findsOneWidget);
    });

    testWidgets('a deleted folder comes back alone, and its offer leaves by itself', (tester) async {
      final core = _Core();
      _folders(core, {
        'Office': ['home-pc'],
        'Home': [],
      });
      final state = _state(core);
      await open(tester, state);
      Future<void> delete() async {
        await tester.tap(find.byTooltip(en.folderActions).first);
        await tester.pumpAndSettle();
        await _press(tester, find.text(en.folderDelete).last);
      }

      await delete();
      expect(core.stored.folders.map((f) => f.name), ['Home']);
      unawaited(state.saveFolders([...core.stored.folders, DeviceFolder('Servers')]));
      await afterAction(tester);
      await _press(tester, find.text(en.undo));
      expect(
        {for (final f in core.stored.folders) f.name: f.devices},
        {
          'Office': ['home-pc'],
          'Home': <String>[],
          'Servers': <String>[],
        },
      );

      await delete();
      expect(find.text(en.undo), findsOneWidget);
      await tester.pump(const Duration(seconds: 9));
      await tester.pumpAndSettle();
      expect(find.text(en.undo), findsNothing, reason: 'later messages must not wait behind it');
    });

    testWidgets('a folder that could not be made keeps its window and name', (tester) async {
      final core = _Core()..refuse = _no;
      _folders(core, {'Office': []});
      await open(tester, _state(core));
      await tester.tap(find.text(en.folderNew));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('folder-name')), 'Компьютеры бухгалтерии на втором этаже');
      await tester.pump();
      await _press(tester, find.byKey(const Key('folder-save')));
      expect(find.byKey(const Key('folder-name')), findsOneWidget);
      expect(find.text(errorText(en, _no.code, _no.message)), findsOneWidget);
      core.refuse = null;
      await _press(tester, find.byKey(const Key('folder-save')));
      expect(find.byKey(const Key('folder-name')), findsNothing);
      expect(core.stored.folders.last.name, 'Компьютеры бухгалтерии на втором этаже');
    });

    testWidgets('Save in the groups window takes a new group that was typed but not added', (tester) async {
      final core = _Core();
      await open(tester, _state(core));
      await tester.tap(find.byKey(const Key('device-menu-home-pc')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('menu-groups')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('group-new')), 'Servers');
      await tester.pump();
      await _press(tester, find.byKey(const Key('groups-save')));
      expect(core.stored.deviceGroups, contains('Servers'));
      expect(core.stored.deviceMarks['home-pc']!.groups, ['Servers']);
    });

    testWidgets('the search looks into folded folders, and Ctrl+F, Ctrl+A and Esc are its own', (tester) async {
      final core = _Core();
      _folders(core, {
        'Office': ['home-pc'],
      });
      await open(tester, _state(core));
      await tester.tap(find.text('Office'));
      await tester.pumpAndSettle();
      expect(find.text('home-pc'), findsNothing);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      final search = tester.widget<TextField>(find.byKey(const Key('devices-search')));
      expect(search.focusNode!.hasFocus, isTrue);
      await tester.enterText(find.byKey(const Key('devices-search')), 'home');
      await tester.pumpAndSettle();
      expect(find.text('home-pc'), findsOneWidget);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pump();
      expect(find.byKey(const Key('bulk-clear')), findsNothing, reason: 'the text is selected, not the devices');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      expect(search.controller!.text, isEmpty);
    });

    testWidgets('a device dropped with a finger does not stay selected', (tester) async {
      final core = _Core();
      _folders(core, {'Office': []});
      await open(tester, _state(core));
      final g = await tester.startGesture(tester.getCenter(find.text('home-pc')));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await g.moveBy(const Offset(0, -12));
      await tester.pump();
      await g.moveTo(tester.getCenter(find.text('Office')));
      await tester.pump();
      await g.up();
      await afterAction(tester);
      expect(core.stored.folders.single.devices, ['home-pc']);
      expect(find.byKey(const Key('bulk-clear')), findsNothing);
    });
  });

  group('exceptions', () {
    testWidgets('what is typed while a rule is saved stays; a refused rule comes back', (tester) async {
      final core = _Core()..gate = Completer<void>();
      final state = _state(core);
      await openExceptions(tester, state);
      final field = find.byType(TextField).first;
      String text() => tester.widget<TextField>(field).controller!.text;
      await tester.enterText(field, 'example.com');
      await tester.pump();
      await tester.tap(find.byKey(const Key('exceptions-add')));
      await tester.pump(const Duration(milliseconds: 50));
      expect(text(), isEmpty, reason: 'free for the next one at once');
      await tester.enterText(field, 'example.org');
      core.gate!.complete();
      core.gate = null;
      await afterAction(tester);
      expect(text(), 'example.org');
      expect(core.stored.rules.map((r) => r.value), contains('example.com'));

      core.refuse = _no;
      await tester.tap(find.byKey(const Key('exceptions-add')));
      await afterAction(tester);
      expect(text(), 'example.org');
    });

    testWidgets('rules refused after the section was left come back into the field, and it is said', (tester) async {
      final core = _Core()
        ..gate = Completer<void>()
        ..refuse = _no;
      await openExceptions(tester, _state(core));
      const typed = 'one.example.com\ntwo.example.com';
      await tester.enterText(find.byType(TextField).first, typed);
      await tester.pump();
      await tester.tap(find.byKey(const Key('exceptions-add')));
      await tester.pump();
      await _open(tester, Icons.receipt_long_outlined);
      await _release(tester, core);
      expect(find.byKey(const Key('action-failed')), findsOneWidget);
      await _open(tester, Icons.alt_route_rounded);
      expect(_typed(tester, find.byType(TextField).first), typed);
    });

    testWidgets('a set that could not be read cannot be saved over', (tester) async {
      const own = OwnRuleSet(id: 'own.work', name: 'Work', action: RuleAction.direct, domains: ['example.com']);
      final core = _BadSetCore(own: [own]);
      await openExceptions(tester, setsState(core));
      await _press(tester, find.byTooltip(en.setEditTitle));
      expect(find.byKey(const Key('set-entries')), findsNothing);
      expect(tester.widget<FilledButton>(find.byKey(const Key('set-save'))).onPressed, isNull);
      core.broken = false;
      await _press(tester, find.byKey(const Key('set-retry')));
      expect(tester.widget<TextField>(find.byKey(const Key('set-entries'))).controller!.text, contains('example.com'));
      expect(tester.widget<FilledButton>(find.byKey(const Key('set-save'))).onPressed, isNotNull);
    });

    testWidgets('a set saved without its route says so and goes on with the same set', (tester) async {
      final core = _SetRouteCore();
      final state = setsState(core);
      await openExceptions(tester, state);
      await _press(tester, find.text(en.setNew).first);
      await tester.enterText(find.byType(TextField).at(1), 'Work');
      await tester.enterText(find.byKey(const Key('set-entries')), 'example.com');
      final window = find.byType(AlertDialog);
      await tester.tap(find.descendant(of: window, matching: find.text(en.actionProxy)));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: window, matching: find.byType(RoutePicker)));
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Trojan').last);
      await tester.pumpAndSettle();
      await _press(tester, find.byKey(const Key('set-save')));
      expect(window, findsOneWidget, reason: 'not closed as if all was done');
      expect(find.textContaining(errorText(en, _no.code, _no.message)), findsOneWidget);
      core.readOnly = false;
      await _press(tester, find.byKey(const Key('set-save')));
      expect(window, findsNothing);
      expect(core.sets, hasLength(1), reason: 'the second try did not make a second set');
      expect(core.saved!.ruleSetRoutes[core.sets.single.id], 'trojan-main');
    });

    testWidgets('the app list that cannot be read says so and can be read again', (tester) async {
      debugAndroidRules = true;
      final before = installedApps;
      addTearDown(() {
        debugAndroidRules = null;
        installedApps = before;
      });
      installedApps = () async => throw PlatformException(code: 'x');
      final state = _state(_Core());
      await tester.pumpWidget(
        MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          home: AppBypassPicker(state: state),
        ),
      );
      await tester.pump();
      expect(find.text(en.appsReadFailed), findsOneWidget);
      installedApps = () async => [(package: 'com.bank.app', label: 'Bank')];
      await tester.tap(find.byKey(const Key('app-bypass-retry')));
      await tester.pump();
      await tester.pump();
      expect(find.text('Bank'), findsOneWidget);
      await tester.enterText(find.byType(TextField), 'zzz');
      await tester.pump();
      expect(find.text(en.devicesNoMatch('zzz')), findsOneWidget);
    });
  });

  group('activity', () {
    testWidgets('an open row does not move as new ones come', (tester) async {
      final state = _state(_Core())..events = [];
      await pumpApp(tester, state, 'en', const Size(1280, 1000));
      await tester.tap(find.text(en.navActivity).first);
      await settle(tester);
      final row = find.byKey(const ValueKey('activity-row-1'));
      await tester.tap(row);
      await tester.pumpAndSettle();
      final y = tester.getTopLeft(row).dy;
      state
        ..connections = [
          for (var i = 0; i < 3; i++)
            TrafficRecord.fromJson({
              ...connectionsJson().first,
              'id': 9000 + i,
              'start': DateTime.now().add(Duration(minutes: i + 1)).toUtc().toIso8601String(),
            }),
          ...state.connections,
        ]
        ..notifyListeners();
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('activity-row-9000')), findsNothing);
      expect(find.text(en.activityNewEntries(3)), findsOneWidget);
      // Only by the height of the button that says there is more.
      expect(tester.getTopLeft(row).dy - y, lessThan(60));
      await tester.tap(find.byKey(const Key('activity-new')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('activity-row-9000')), findsOneWidget);
    });

    testWidgets('an open row whose time has left the log does not hold an empty list', (tester) async {
      final state = _state(_Core())..events = [];
      await pumpApp(tester, state, 'en', const Size(1280, 1000));
      await tester.tap(find.text(en.navActivity).first);
      await settle(tester);
      await tester.tap(find.byKey(const ValueKey('activity-row-1')));
      await tester.pumpAndSettle();
      state
        ..connections = [
          TrafficRecord.fromJson({
            ...connectionsJson().first,
            'id': 9000,
            'start': DateTime.now().add(const Duration(minutes: 1)).toUtc().toIso8601String(),
          }),
        ]
        ..notifyListeners();
      await tester.pumpAndSettle();
      expect(find.text(en.noConnections), findsNothing);
      expect(find.byKey(const ValueKey('activity-row-9000')), findsOneWidget);
    });

    testWidgets('a filter that hides everything says that, not "no connections yet"', (tester) async {
      final state = _state(_Core())
        ..connections = [TrafficRecord.fromJson(connectionsJson()[1])]
        ..events = [];
      await pumpApp(tester, state, 'en', desktop);
      await tester.tap(find.text(en.navActivity).first);
      await settle(tester);
      await tester.tap(find.text(en.statMesh));
      await tester.pumpAndSettle();
      expect(find.text(en.noConnections), findsNothing);
      await tester.tap(find.byKey(const Key('activity-show-all')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('activity-row-2')), findsOneWidget);
    });
  });

  testWidgets('the tour goes forward to the left in Arabic', (tester) async {
    tester.view.physicalSize = desktop;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final locale = LocaleController(File('${Directory.systemTemp.path}/pa-ux-tour.json'))
      ..locale = const Locale('ar')
      ..tours = true
      ..tourPending = true;
    await tester.pumpWidget(NearspanApp(state: _state(_Core()), locale: locale));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(find.text('1 / 8'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('2 / 8'), findsOneWidget);
  });

  Future<BuildContext> pumpWidget(WidgetTester tester, Widget Function() child) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Scaffold(
          body: Builder(
            builder: (c) {
              context = c;
              return child();
            },
          ),
        ),
      ),
    );
    return context;
  }

  testWidgets('a network that is being typed in outlives its page', (tester) async {
    final state = _state(_Core());
    Widget page() => SingleChildScrollView(child: NetworkSetup(state: state));
    await pumpWidget(tester, page);
    await tester.tap(find.byKey(const Key('network-chip-headscale')));
    await tester.pump();
    await tester.enterText(find.byType(TextField).first, 'https://hs.example.com');
    await pumpWidget(tester, SizedBox.new);
    await pumpWidget(tester, page);
    expect(tester.widget<TextField>(find.byType(TextField).first).controller!.text, 'https://hs.example.com');
  });

  testWidgets('the key of a joined network is forgotten, also when its page has gone', (tester) async {
    final core = _SlowRdpCore()
      ..statusNow = {...statusJson(), 'network': 'none'}
      ..meshNow = {...meshJson(), 'network': 'none', 'state': '', 'devices': <Object>[]};
    final state = _state(core);
    await pumpApp(tester, state, 'en', const Size(1280, 1600));
    await _open(tester, Icons.desktop_windows_outlined);
    await tester.tap(find.byKey(const Key('network-chip-headscale')));
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(0), 'https://hs.example.com');
    await tester.enterText(find.byType(TextField).at(1), 'secret-key');
    await tester.pump();
    await tester.tap(find.byKey(const Key('network-join')));
    await afterAction(tester);
    await afterAction(tester);
    expect(core.asked, ['network headscale']);
    expect(find.byKey(const Key('network-join')), findsNothing, reason: 'the devices took its place');
    expect(state.drafts, isEmpty);
  });

  testWidgets('a network another page offers is no choice on this one', (tester) async {
    final core = _Core()
      ..statusNow = {...statusJson(), 'network': 'none'}
      ..meshNow = {...meshJson(), 'network': 'none', 'state': ''};
    final state = _state(core);
    await pumpWidget(tester, () => SingleChildScrollView(child: NetworkSetup(state: state)));
    await tester.tap(find.byKey(const Key('network-chip-none')));
    await tester.pump();
    await pumpWidget(tester, SizedBox.new);
    await pumpWidget(tester, () => SingleChildScrollView(child: NetworkSetup(state: state, allowNone: false)));
    expect(find.byKey(const Key('network-join')), findsOneWidget);
    // Left the relay with its chip chosen: the chip is gone, and so is the choice.
    state
      ..setDraft('network', 'relay')
      ..status = CoreStatus.fromJson({...statusJson(enrolled: false), 'network': 'tailscale'});
    await pumpWidget(tester, SizedBox.new);
    await pumpWidget(tester, () => SingleChildScrollView(child: NetworkSetup(state: state)));
    expect(find.text(en.networkSwitchTo(en.networkRelay)), findsNothing);
  });

  testWidgets('a scanned code of another relay is not "added already"', (tester) async {
    final state = _state(_Core());
    final context = await pumpWidget(tester, SizedBox.new);
    final locale = LocaleController(File('${Directory.systemTemp.path}/pa-ux-qr.json'));
    final said = await handleScanned(
      context,
      state,
      locale,
      'nearspan://enroll?server=other.example.com&code=ABCD-EFGH',
      add: (_) async => fail('nothing is added'),
    );
    expect(said, contains(en.linkEnrolledTitle));
    expect(said, contains('relay.example.com'));
  });

  testWidgets('Save in the group editor goes to the name that is missing; routes move without a mouse', (tester) async {
    tester.view.physicalSize = const Size(1000, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final core = _Core();
    core.stored = LocalSettings.fromJson({
      ...settingsJson(),
      'route_groups': [
        {
          'id': 'g-0000000001',
          'label': 'First',
          'routes': ['vless-main', 'hy2-main', 'trojan-main'],
        },
        for (var i = 2; i < 6; i++) {'id': 'g-000000000$i', 'label': 'Group $i', 'routes': <String>[]},
      ],
    });
    final state = _state(core);
    await pumpWidget(tester, () => RouteGroupsEditor(state: state));
    final menu = find.byKey(const ValueKey('route-move-hy2-main'));
    await tester.ensureVisible(menu);
    await tester.pumpAndSettle();
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.routeMoveUp));
    await tester.pumpAndSettle();
    final name = find.byKey(const ValueKey('group-name-g-0000000001'));
    await tester.enterText(name, '');
    await tester.ensureVisible(find.byKey(const ValueKey('group-name-g-0000000005')));
    await tester.pumpAndSettle();
    await _press(tester, find.widgetWithText(FilledButton, en.save));
    await tester.pumpAndSettle();
    expect(core.asked, isEmpty);
    expect(tester.widget<TextField>(name).focusNode!.hasFocus, isTrue);
    expect(tester.getRect(name).overlaps(const Rect.fromLTWH(0, 0, 1000, 600)), isTrue);
    await tester.enterText(name, 'First');
    await _press(tester, find.widgetWithText(FilledButton, en.save));
    expect(core.stored.routeGroups.first.routes, ['hy2-main', 'vless-main', 'trojan-main']);
  });

  test('errors of the core are said in words', () {
    for (final raw in ['core-not-running', 'core-timeout', 'core-connection: reset', 'core-bad-answer (502)']) {
      expect(errorText(en, '', raw), isNot(contains('core-')), reason: raw);
    }
    for (final code in [
      'server_mode_required',
      'server_key_spent',
      'mesh_rules_external',
      'server_name_shared',
      'server_mode',
      'machine_copied',
    ]) {
      expect(errorText(en, code, 'panel: raw words'), isNot(contains('raw words')), reason: code);
    }
    expect(plainReason(en, 'subscription answered HTTP 404'), en.reasonServerCode('404'));
    expect(plainReason(en, 'update: hub answered 503 Service Unavailable'), en.reasonServerCode('503'));
    expect(plainReason(en, 'subscription unreachable: Get "https://x": dial tcp: no such host'), en.reasonNoConnection);
    expect(plainReason(en, 'the archive is damaged'), 'the archive is damaged');
  });

  test('sign-in start switched off in Task Manager is off', () {
    String value(String bytes) => '\r\nHKEY_CURRENT_USER\\...\\Run\r\n    Nearspan    REG_BINARY    $bytes\r\n';
    expect(WindowsAutostart.disabledByWindows(value('030000000A1B2C3D4E5F6071')), isTrue);
    expect(WindowsAutostart.disabledByWindows(value('020000000000000000000000')), isFalse);
    expect(WindowsAutostart.disabledByWindows(value('060000000000000000000000')), isFalse);
    expect(WindowsAutostart.disabledByWindows(''), isFalse);
  });

  testWidgets('a time of another day carries its date', (tester) async {
    late BuildContext context;
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        home: Builder(
          builder: (c) {
            context = c;
            return const SizedBox();
          },
        ),
      ),
    );
    final now = DateTime.now();
    expect(formatWhen(context, now), formatTime(context, now));
    final old = now.subtract(const Duration(days: 3));
    expect(formatWhen(context, old), endsWith(formatTime(context, old)));
    expect(formatWhen(context, old).length, greaterThan(formatTime(context, old).length));
    await tester.pumpWidget(
      MaterialApp(
        home: Localizations.override(
          context: context,
          locale: const Locale('ar'),
          child: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    expect(formatWhen(context, old), isNot(matches('[٠-٩]')), reason: 'one system of digits');
  });

  test('an action started while another runs waits for it', () async {
    final core = _Core()..gate = Completer<void>();
    final state = _state(core);
    final first = state.saveFolders([DeviceFolder('One')]);
    final second = attempt(en, state, () => state.saveFolders([...state.settings.folders, DeviceFolder('Two')]));
    await Future<void>.delayed(Duration.zero);
    expect(core.asked, ['settings']);
    core.gate!.complete();
    core.gate = null;
    await first;
    expect(await second, isNull);
    expect(core.stored.folders.map((f) => f.name), ['One', 'Two']);
  });

  test('actions asked for in a row are done one after another', () async {
    final core = _Core()..gate = Completer<void>();
    final state = _state(core);
    final all = [
      for (final name in ['One', 'Two', 'Three', 'Four', 'Five'])
        attempt(en, state, () => state.saveFolders([...state.settings.folders, DeviceFolder(name)])),
    ];
    await Future<void>.delayed(Duration.zero);
    expect(core.asked, ['settings']);
    core.gate!.complete();
    core.gate = null;
    expect(await Future.wait(all), everyElement(isNull));
    expect(core.stored.folders.map((f) => f.name), ['One', 'Two', 'Three', 'Four', 'Five']);
  });

  test('settings read before a change do not take its place', () async {
    final core = _LateCore();
    final state = _state(core);
    final refresh = state.refresh();
    while (core.late.isEmpty) {
      await Future<void>.delayed(Duration.zero);
    }
    expect(state.settings.meshAlways, isTrue);
    unawaited(state.setMeshAlways(false));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    core.answer();
    await refresh;
    expect(state.settings.meshAlways, isFalse);
  });
}

/// Puts its routes in the order it is given, as the core does.
class _OrderCore extends _Core {
  @override
  Future<CoreStatus> status() async {
    final order = stored.routeOrder;
    final routes = [...statusNow['routes'] as List];
    int at(Object? r) => order.indexOf((r! as Map)['id'] as String);
    if (order.isNotEmpty) routes.sort((a, b) => at(a).compareTo(at(b)));
    return CoreStatus.fromJson({...statusNow, 'routes': routes});
  }
}

/// Answers about Remote Desktop late: the page changes before a refresh is over.
class _SlowRdpCore extends _Core {
  @override
  Future<RdpStatus> rdp({String user = ''}) async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    return super.rdp(user: user);
  }
}

/// Reads its settings at once and hands them over when told to.
class _LateCore extends _Core {
  final late = <(Completer<LocalSettings>, LocalSettings)>[];

  void answer() {
    for (final (to, what) in late) {
      if (!to.isCompleted) to.complete(what);
    }
  }

  @override
  Future<LocalSettings> settings() {
    if (late.isNotEmpty) return super.settings();
    final to = Completer<LocalSettings>();
    late.add((to, stored));
    return to.future;
  }
}

/// Keeps sets, but refuses to change settings (a set's route is one).
class _SetRouteCore extends SetCore {
  _SetRouteCore() : super(relay: false);
  bool readOnly = true;

  @override
  Future<LocalSettings> updateSettings(LocalSettings next) async => readOnly ? throw _no : super.updateSettings(next);
}

class _KeyCore extends _Core {
  Completer<EnrollCode> key = Completer();

  @override
  Future<EnrollCode> issueCode() => key.future;
}

class _BadSetCore extends SetCore {
  _BadSetCore({super.own});
  bool broken = true;

  @override
  Future<OwnRuleSet> ruleSet(String id) async => broken ? throw CoreException('core-timeout') : super.ruleSet(id);
}
