import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/ui/folder_drag.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, afterAction, desktop, phone, pumpApp, settle;

/// Answers what the Devices page and the private network card ask, and
/// keeps what they asked for.
class _DevicesCore extends FakeCore {
  final rdpActions = <String>[];
  final networks = <String>[];
  LocalSettings? saved;
  Map<String, dynamic> rdpAnswer = rdpJson(done: true);
  Map<String, dynamic> meshAnswer = meshJson();

  @override
  Future<RdpStatus> rdpAction(String action, {String user = ''}) async {
    rdpActions.add(action);
    return RdpStatus.fromJson(action == 'disallow' ? {...rdpAnswer, 'allowed': false} : rdpAnswer);
  }

  @override
  Future<MeshInfo> setNetwork({required String kind, String controlUrl = '', String authKey = ''}) async {
    networks.add(kind);
    return MeshInfo.fromJson({...meshJson(), 'network': kind});
  }

  @override
  Future<LocalSettings> updateSettings(LocalSettings next) async {
    saved = next;
    return LocalSettings.fromJson(next.toJson());
  }

  @override
  Future<CoreStatus> status() async => CoreStatus.fromJson(statusJson());

  @override
  Future<MeshInfo> devices() async => MeshInfo.fromJson(meshAnswer);

  @override
  Future<PathInfo> ping(String ip) async => PathInfo.fromJson({'latency_ms': 9, 'direct': true});
}

AppState _state(_DevicesCore core) => AppState(core, autostart: const NoAutostart(), windowsAccount: r'HOME-PC\Анна')
  ..status = CoreStatus.fromJson(statusJson())
  ..settings = LocalSettings.fromJson(settingsJson())
  ..settingsLoaded = true
  ..mesh = MeshInfo.fromJson(meshJson())
  ..enrollment = EnrollmentInfo.fromJson({
    'panel_base': 'https://relay.example.com',
    'device_id': 'dev_0123456789abcdef',
  })
  ..rdp = RdpStatus.fromJson(rdpJson());

Future<void> _openDevices(WidgetTester tester, AppState state, String lang, [Size size = desktop]) async {
  await pumpApp(tester, state, lang, size);
  final icons = find.byIcon(Icons.desktop_windows_outlined);
  await tester.tap(size.width >= 900 ? icons.first : icons.last);
  await settle(tester);
}

void main() {
  testWidgets('home says the private network runs when it is all there is', (tester) async {
    final state = _state(_DevicesCore())
      ..status = CoreStatus.fromJson({
        ...statusJson(connected: false, meshOnly: true),
        'can_connect': false,
        'network': 'tailscale',
      });
    await pumpApp(tester, state, 'ru', desktop);
    expect(find.text('Частная сеть работает'), findsOneWidget);
    expect(find.text('VPN не настроен · RDP между устройствами доступен'), findsOneWidget);
    expect(find.text('Отключено'), findsNothing);
  });

  testWidgets('the count is of the devices the list shows, this one not among them', (tester) async {
    await _openDevices(tester, _state(_DevicesCore()), 'en');
    // home-pc online, the phone not; work-pc is this PC.
    expect(find.textContaining('1 of 2 online'), findsOneWidget);
    // Online comes first in the row, the OS as people write it.
    expect(find.textContaining('online · Windows · 100.64.0.4', findRichText: true), findsOneWidget);
  });

  testWidgets('the path pill puts the latency first and hides raw errors in a tooltip', (tester) async {
    final state = _state(_DevicesCore())
      ..paths['100.64.0.4'] = PathInfo.fromJson({'latency_ms': 84, 'direct': false, 'relay': 'derp:fra'});
    await _openDevices(tester, state, 'en');
    expect(find.text('84 ms · relayed (fra)'), findsOneWidget);

    state.paths['100.64.0.4'] = PathInfo.fromJson({'error': 'ping 100.64.0.4: context deadline exceeded'});
    state.notifyListeners();
    await tester.pump();
    expect(find.text('No reply'), findsOneWidget);
    expect(find.textContaining('deadline'), findsNothing);
    final tip = tester.widget<Tooltip>(find.ancestor(of: find.text('No reply'), matching: find.byType(Tooltip)));
    expect(tip.message, contains('context deadline exceeded'));
  });

  test('a path is forgotten when its device goes offline', () async {
    final core = _DevicesCore()
      ..meshAnswer = {
        ...meshJson(),
        'devices': [
          for (final d in meshJson()['devices'] as List) {...d as Map<String, dynamic>, 'online': false},
        ],
      };
    final state = _state(core)..paths['100.64.0.4'] = PathInfo.fromJson({'latency_ms': 12, 'direct': true});
    await state.checkPath('100.64.0.4');
    expect(state.pathsChecking, isEmpty);
    expect(state.paths['100.64.0.4']!.latencyMs, 9);
    await state.refresh();
    expect(state.paths, isEmpty);
  });

  for (final size in [desktop, phone]) {
    testWidgets('no other device: say how to add one, no search (${size.width.toInt()}px)', (tester) async {
      final state = _state(_DevicesCore())
        ..mesh = MeshInfo.fromJson({
          ...meshJson(),
          'devices': [(meshJson()['devices'] as List).first],
        });
      await _openDevices(tester, state, 'en', size);
      // On a phone this PC's card comes first (Windows).
      await tester.scrollUntilVisible(
        find.byKey(const Key('devices-empty')),
        300,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.byKey(const Key('devices-empty')), findsOneWidget);
      expect(find.textContaining('No other devices yet'), findsOneWidget);
      expect(
        find.descendant(of: find.byKey(const Key('devices-empty')), matching: find.text('Add device')),
        findsOneWidget,
      );
      expect(find.byKey(const Key('devices-search')), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('a search without a match says so and clears with one tap', (tester) async {
    await _openDevices(tester, _state(_DevicesCore()), 'en');
    await tester.enterText(find.byKey(const Key('devices-search')), 'zzz');
    await tester.pump();
    expect(find.text('Nothing matches “zzz”'), findsOneWidget);
    expect(find.text('home-pc'), findsNothing);
    await tester.tap(find.byKey(const Key('devices-search-clear')));
    await tester.pump();
    expect(find.text('home-pc'), findsOneWidget);
    expect(find.byKey(const Key('devices-no-match')), findsNothing);
  });

  testWidgets('a folder name that is taken is refused inside the window', (tester) async {
    final core = _DevicesCore();
    final state = _state(core)
      ..settings = LocalSettings.fromJson({
        ...settingsJson(),
        'folder_source': 'local',
        'folders': [
          {'name': 'Office', 'devices': <String>[]},
        ],
      })
      ..mesh = MeshInfo.fromJson({
        ...meshJson(),
        'folder_source': 'local',
        'folders': [
          {'name': 'Office', 'devices': <String>[]},
        ],
      });
    await _openDevices(tester, state, 'en');
    expect(find.text('Empty'), findsOneWidget, reason: 'an empty folder says so, not "0 of 0"');
    await tester.tap(find.text('New folder'));
    await tester.pumpAndSettle();
    FilledButton save() => tester.widget<FilledButton>(find.byKey(const Key('folder-save')));
    expect(find.text('Create folder'), findsOneWidget);
    expect(find.text('Cancel'), findsOneWidget);
    expect(save().onPressed, isNull, reason: 'nothing typed yet');
    await tester.enterText(find.byKey(const Key('folder-name')), 'Office');
    await tester.pump();
    expect(find.text('A folder with this name already exists'), findsOneWidget);
    expect(save().onPressed, isNull);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(find.byKey(const Key('folder-name')), findsOneWidget, reason: 'the window stays open');
    expect(core.saved, isNull);
    await tester.enterText(find.byKey(const Key('folder-name')), 'Home');
    await tester.pump();
    await tester.tap(find.byKey(const Key('folder-save')));
    await afterAction(tester);
    expect(core.saved!.folders.map((f) => f.name), ['Office', 'Home']);
  });

  group('devices move between own folders by drag and drop', () {
    /// Own folders (or the relay's), the same in the settings and the list.
    AppState folderState(_DevicesCore core, Map<String, List<String>> folders, {String source = 'local'}) {
      final json = [
        for (final MapEntry(:key, :value) in folders.entries) {'name': key, 'devices': value},
      ];
      return _state(core)
        ..settings = LocalSettings.fromJson({...settingsJson(), 'folder_source': source, 'folders': json})
        ..mesh = MeshInfo.fromJson({
          ...meshJson(),
          'folder_source': source,
          'relay_folders': source == 'relay',
          'folders': json,
        });
    }

    Map<String, List<String>> savedFolders(_DevicesCore core) => {
      for (final f in core.saved!.folders) f.name: f.devices,
    };

    Future<TestGesture> grab(WidgetTester tester, String device, PointerDeviceKind kind) async {
      await tester.ensureVisible(find.text(device));
      await tester.pumpAndSettle();
      final gesture = await tester.startGesture(tester.getCenter(find.text(device)), kind: kind);
      if (kind == PointerDeviceKind.touch) await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
      await gesture.moveBy(const Offset(0, -12));
      await tester.pump();
      return gesture;
    }

    double bottomEdge(WidgetTester tester) => tester.view.physicalSize.height / tester.view.devicePixelRatio;

    /// Below the window, the target is reached by holding the pointer at
    /// the bottom edge: the page scrolls by itself. The device is let go
    /// on the target at once, while the page may still be scrolling.
    Future<void> dropOn(WidgetTester tester, TestGesture gesture, Finder target) async {
      final bottom = bottomEdge(tester);
      for (var i = 0; i < 60 && tester.getRect(target).bottom > bottom - 4; i++) {
        await gesture.moveTo(Offset(tester.getCenter(target).dx, bottom - 2));
        await tester.pump(const Duration(milliseconds: 50));
      }
      await gesture.moveTo(tester.getCenter(target));
      await tester.pump();
      await gesture.up();
      await afterAction(tester);
    }

    testWidgets('a mouse drags a device onto a folder; the snackbar can take it back', (tester) async {
      final core = _DevicesCore();
      final state = folderState(core, {
        'Office': ['home-pc'],
      });
      await _openDevices(tester, state, 'en');
      expect(find.byType(DraggableDevice), findsNWidgets(2));
      final gesture = await grab(tester, 'phone', PointerDeviceKind.mouse);
      await dropOn(tester, gesture, find.text('Office'));
      expect(savedFolders(core), {
        'Office': ['home-pc', 'phone'],
      });
      expect(find.text('phone moved to Office'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('Undo'));
      await afterAction(tester);
      expect(savedFolders(core), {
        'Office': ['home-pc'],
      }, reason: 'back in no folder');
    });

    testWidgets('"No folder" shows up during a drag when every device is in a folder', (tester) async {
      final core = _DevicesCore();
      final state = folderState(core, {
        'Office': ['home-pc', 'phone'],
      });
      await _openDevices(tester, state, 'ru');
      expect(find.text('Без папки'), findsNothing);
      final gesture = await grab(tester, 'home-pc', PointerDeviceKind.mouse);
      expect(find.byKey(const Key('folder-drop-out')), findsOneWidget);
      // Right under the folder the device comes from.
      expect(tester.getTopLeft(find.text('Без папки')).dy, greaterThan(tester.getTopLeft(find.text('phone')).dy));
      expect(find.text('Отпустите здесь, чтобы убрать устройство из папки'), findsOneWidget);
      await dropOn(tester, gesture, find.text('Без папки'));
      expect(savedFolders(core), {
        'Office': ['phone'],
      });
      expect(find.text('Устройство home-pc больше не в папке'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a drop back on its own folder changes nothing', (tester) async {
      final core = _DevicesCore();
      final state = folderState(core, {
        'Office': ['home-pc'],
        'Home': <String>[],
      });
      await _openDevices(tester, state, 'en');
      final gesture = await grab(tester, 'home-pc', PointerDeviceKind.mouse);
      await dropOn(tester, gesture, find.text('Office'));
      expect(core.saved, isNull);
    });

    testWidgets('on a phone a finger holds the row first; a quick swipe still scrolls', (tester) async {
      final core = _DevicesCore();
      final state = folderState(core, {
        'Office': ['home-pc'],
      });
      await _openDevices(tester, state, 'en', phone);
      await tester.scrollUntilVisible(find.text('phone'), 300, scrollable: find.byType(Scrollable).last);
      await tester.pumpAndSettle();

      final swipe = await tester.startGesture(tester.getCenter(find.text('phone')));
      await swipe.moveBy(const Offset(0, -40));
      await tester.pump();
      await swipe.up();
      await tester.pumpAndSettle();
      expect(core.saved, isNull, reason: 'a swipe is a scroll, not a drag');

      await tester.scrollUntilVisible(find.text('Office'), -300, scrollable: find.byType(Scrollable).last);
      await tester.pumpAndSettle();
      final gesture = await grab(tester, 'phone', PointerDeviceKind.touch);
      await dropOn(tester, gesture, find.text('Office'));
      expect(savedFolders(core), {
        'Office': ['home-pc', 'phone'],
      });
      expect(tester.takeException(), isNull);
    });

    testWidgets('a finger let go at the bottom edge while the page scrolls lands there', (tester) async {
      final core = _DevicesCore();
      final state = folderState(core, {
        'Office': ['home-pc', 'phone'],
      });
      // A short phone, so the page scrolls.
      await _openDevices(tester, state, 'en', const Size(390, 560));
      final scrollable = find.byWidgetPredicate((w) => w is Scrollable && w.axis == Axis.vertical).first;
      await tester.scrollUntilVisible(find.text('home-pc'), 300, scrollable: scrollable);
      final gesture = await grab(tester, 'home-pc', PointerDeviceKind.touch);
      final zone = find.byKey(const Key('folder-drop-'));
      expect(zone, findsOneWidget);
      // "No folder" just out of sight, under the bottom edge of the page.
      final bottom = tester.getRect(scrollable).bottom;
      final page = tester.state<ScrollableState>(scrollable).position;
      page.jumpTo(page.pixels - (bottom - tester.getRect(zone).top) - 24);
      await tester.pump();
      expect(tester.getRect(zone).top, greaterThan(bottom), reason: '"No folder" starts out of sight');
      // Held at the bottom edge until "No folder" comes up under the
      // finger, and let go there with no other move.
      final edge = Offset(tester.getCenter(zone).dx, bottom - 2);
      await gesture.moveTo(edge);
      for (var i = 0; i < 80 && !tester.getRect(zone).contains(edge); i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      // The finger has not moved since, and the page goes on scrolling.
      final scrolled = page.pixels;
      await tester.pump(const Duration(milliseconds: 16));
      expect(page.pixels, greaterThan(scrolled), reason: 'let go while the page still scrolls');
      expect(tester.getRect(zone).contains(edge), isTrue, reason: 'the page scrolled "No folder" under the finger');
      await gesture.up();
      await afterAction(tester);
      expect(savedFolders(core), {
        'Office': ['phone'],
      });
      expect(tester.takeException(), isNull);
    });

    testWidgets('Escape puts the dragged device back', (tester) async {
      final core = _DevicesCore();
      final state = folderState(core, {
        'Office': ['home-pc'],
      });
      await _openDevices(tester, state, 'en');
      final gesture = await grab(tester, 'phone', PointerDeviceKind.mouse);
      await gesture.moveTo(tester.getCenter(find.text('Office')));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 300));
      await gesture.up();
      await afterAction(tester);
      expect(core.saved, isNull);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a click on a row button with a shaky mouse stays a click; the menu says and undoes too', (tester) async {
      final core = _DevicesCore();
      final state = folderState(core, {
        'Office': ['home-pc', 'phone'],
      });
      await _openDevices(tester, state, 'en');
      final menu = find.byKey(const Key('device-menu-home-pc'));
      await tester.ensureVisible(menu);
      await tester.pumpAndSettle();
      final click = await tester.startGesture(tester.getCenter(menu), kind: PointerDeviceKind.mouse);
      await click.moveBy(const Offset(3, 2));
      await tester.pump();
      expect(find.byKey(const Key('folder-drop-out')), findsNothing, reason: 'no drag from a 3 px shake');
      await click.up();
      await tester.pumpAndSettle();
      // The menu opened: its move says where the device went, with Undo.
      await tester.tap(find.byKey(const Key('menu-move')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('No folder').last);
      await afterAction(tester);
      expect(savedFolders(core), {
        'Office': ['phone'],
      });
      expect(find.text('home-pc is in no folder now'), findsOneWidget);
      // The ring plays once and is gone.
      await tester.pump(const Duration(seconds: 2));
      expect(find.byType(LandingRing), findsNothing);
      await tester.tap(find.text('Undo'));
      await afterAction(tester);
      expect(savedFolders(core), {
        'Office': ['phone', 'home-pc'],
      });
      expect(find.text('home-pc moved to Office'), findsOneWidget, reason: 'Undo says where it went back');
      expect(find.text('Undo'), findsNothing, reason: 'an Undo is not undone again');
      expect(tester.takeException(), isNull);
    });

    testWidgets('a drop while a save is on its way waits for it', (tester) async {
      final core = _DevicesCore();
      final state = folderState(core, {
        'Office': ['home-pc'],
      });
      await _openDevices(tester, state, 'en');
      state.busy = true;
      final gesture = await grab(tester, 'phone', PointerDeviceKind.mouse);
      await gesture.moveTo(tester.getCenter(find.text('Office')));
      await tester.pump();
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 500));
      expect(core.saved, isNull, reason: 'not while the other save runs');
      state
        ..busy = false
        ..notifyListeners();
      await tester.pump(const Duration(milliseconds: 200));
      await afterAction(tester);
      expect(savedFolders(core), {
        'Office': ['home-pc', 'phone'],
      });
      expect(find.text('phone moved to Office'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets("the relay's folders take no drop", (tester) async {
      final core = _DevicesCore();
      final state = folderState(core, {
        'Office': ['home-pc'],
      }, source: 'relay');
      await _openDevices(tester, state, 'en');
      expect(find.byType(FolderDropZone), findsNothing);
      final gesture = await grab(tester, 'phone', PointerDeviceKind.mouse);
      await dropOn(tester, gesture, find.text('Office'));
      expect(core.saved, isNull);
    });
  });

  testWidgets('switching to another private network asks first', (tester) async {
    final core = _DevicesCore();
    final state = _state(core);
    await pumpApp(tester, state, 'en', desktop);
    await tester.tap(find.byIcon(Icons.tune_rounded).first);
    await settle(tester);
    final chip = find.byKey(const Key('network-chip-tailscale'));
    await tester.scrollUntilVisible(chip, 300, scrollable: find.byType(Scrollable).last);
    // Away from the window's top edge.
    await tester.drag(find.byType(Scrollable).last, const Offset(0, 300));
    await tester.pumpAndSettle();
    // The network in use keeps its mark and says that it runs.
    expect(find.text('Nearspan Relay · current'), findsOneWidget);
    expect(find.textContaining('Current: Nearspan Relay · up'), findsOneWidget);
    expect(find.byKey(const Key('network-join')), findsNothing, reason: 'no dead "Joined" button');
    await tester.tap(chip);
    await tester.pump();
    expect(find.text('Switch to Tailscale'), findsOneWidget);
    await tester.tap(find.byKey(const Key('network-join')));
    await tester.pumpAndSettle();
    expect(find.text('Switch to Tailscale?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(core.networks, isEmpty);
    await tester.tap(find.byKey(const Key('network-join')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirm-ok')));
    await afterAction(tester);
    expect(core.networks, ['tailscale']);
  });

  testWidgets('the private network stopped: no count, two ways to start it', (tester) async {
    final state = _state(_DevicesCore())
      ..status = CoreStatus.fromJson(statusJson(connected: false))
      ..settings = LocalSettings.fromJson({...settingsJson(), 'mesh_always': false})
      ..mesh = MeshInfo.fromJson({...meshJson(), 'state': 'stopped'});
    await _openDevices(tester, state, 'en');
    expect(find.byKey(const Key('mesh-stopped')), findsOneWidget);
    expect(find.textContaining('online'), findsNothing);
    expect(find.text('Turn the private network on'), findsOneWidget);
    expect(find.text('Connect VPN'), findsOneWidget);
  });

  if (Platform.isWindows) {
    testWidgets('turning access off asks first and clears the old "Done"', (tester) async {
      final core = _DevicesCore();
      final state = _state(core);
      await _openDevices(tester, state, 'en');
      await tester.tap(find.text('Fix setup'));
      await afterAction(tester);
      expect(core.rdpActions, ['allow']);
      expect(find.textContaining('Done'), findsOneWidget);
      // Everything green: one line instead of the list.
      expect(find.text('All 7 checks passed'), findsOneWidget);
      expect(find.text('Port 3389 accepts connections'), findsNothing);

      await tester.tap(find.byKey(const Key('rdp-turn-off')));
      await tester.pumpAndSettle();
      expect(find.text('Turn off access to this PC?'), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(core.rdpActions, ['allow']);

      await tester.tap(find.byKey(const Key('rdp-turn-off')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm-ok')));
      await afterAction(tester);
      expect(core.rdpActions, ['allow', 'disallow']);
      expect(find.textContaining('Done'), findsNothing);
    });
  }
}
