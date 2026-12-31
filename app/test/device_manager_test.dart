import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/core/app_state.dart';
import 'package:nearspan/core/autostart.dart';
import 'package:nearspan/core/device_view.dart';
import 'package:nearspan/core/locale_controller.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/main.dart';

import 'fixtures.dart';
import 'screens_test.dart' show FakeCore, afterAction, settle;

/// The private network of these tests (invented): this PC and five others.
List<Map<String, dynamic>> _devices() => [
  {
    'name': 'work-pc',
    'dns_name': 'work-pc.pa.internal',
    'os': 'windows',
    'ips': ['100.64.0.3'],
    'online': true,
    'self': true,
  },
  for (final (name, os, ip, online) in [
    ('home-pc', 'windows', '100.64.0.4', true),
    ('nas', 'linux', '100.64.0.7', true),
    ('office-pc', 'windows', '100.64.0.9', false),
    ('phone', 'android', '100.64.0.1', false),
    ('backup-01', 'linux', '100.64.0.12', false),
  ])
    {
      'name': name,
      'dns_name': '$name.pa.internal',
      'os': os,
      'ips': [ip],
      'online': online,
      'self': false,
    },
];

/// Keeps the settings like the core does and answers the device list from
/// them: the relay's folders when it has some and the person did not pick
/// their own (service.foldersLocked).
class _ManagerCore extends FakeCore {
  _ManagerCore({this.relayFolders = const [], LocalSettings? settings})
    : current = settings ?? LocalSettings.fromJson(settingsJson());

  final List<Map<String, dynamic>> relayFolders;
  LocalSettings current;
  var saves = 0;

  Map<String, dynamic> meshJson() {
    final relayHas = relayFolders.isNotEmpty;
    var source = current.folderSource.isEmpty ? (relayHas ? 'relay' : 'local') : current.folderSource;
    if (source == 'relay' && !relayHas) source = 'local';
    return {
      'state': 'Running',
      'network': 'relay',
      'devices': _devices(),
      'folder_source': source,
      'relay_folders': relayHas,
      'folders': source == 'relay' ? relayFolders : [for (final f in current.folders) f.toJson()],
    };
  }

  @override
  Future<LocalSettings> updateSettings(LocalSettings next) async {
    saves++;
    return current = LocalSettings.fromJson(next.toJson());
  }

  @override
  Future<LocalSettings> settings() async => current;

  @override
  Future<MeshInfo> devices() async => MeshInfo.fromJson(meshJson());

  @override
  Future<CoreStatus> status() async => CoreStatus.fromJson(statusJson());

  @override
  Future<PathInfo> ping(String ip) async => PathInfo.fromJson({'latency_ms': 9, 'direct': true});
}

AppState _state(_ManagerCore core) => AppState(core, autostart: const NoAutostart(), windowsAccount: r'HOME-PC\Anna')
  ..status = CoreStatus.fromJson(statusJson())
  ..settings = core.current
  ..settingsLoaded = true
  ..mesh = MeshInfo.fromJson(core.meshJson())
  ..enrollment = EnrollmentInfo.fromJson({
    'panel_base': 'https://relay.example.com',
    'device_id': 'dev_0123456789abcdef',
  })
  ..rdp = RdpStatus.fromJson(rdpJson(done: true));

/// Own folders, saved like the core keeps them.
_ManagerCore _ownCore(Map<String, List<String>> folders, {Map<String, dynamic> extra = const {}}) => _ManagerCore(
  settings: LocalSettings.fromJson({
    ...settingsJson(),
    'folder_source': 'local',
    'folders': [
      for (final MapEntry(:key, :value) in folders.entries) {'name': key, 'devices': value},
    ],
    ...extra,
  }),
);

const _tall = Size(1280, 1500);
const _phone = Size(390, 1500);

LocaleController _locale() =>
    LocaleController(File('${Directory.systemTemp.path}/pa-devices-test.json'))..locale = const Locale('en');

Future<void> _open(WidgetTester tester, AppState state, {Size size = _tall, LocaleController? locale}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(NearspanApp(state: state, locale: locale ?? _locale()));
  await tester.pump(const Duration(milliseconds: 500));
  final icons = find.byIcon(Icons.desktop_windows_outlined);
  await tester.tap(size.width >= 900 ? icons.first : icons.last);
  await settle(tester);
}

final _rows = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_DeviceRow');
Finder _row(String name) => find.byKey(ValueKey('device-$name'));

Future<void> _ctrlTap(WidgetTester tester, String name) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.tap(find.descendant(of: _row(name), matching: find.text(name)).first);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

double _top(WidgetTester tester, String name) => tester.getTopLeft(_row(name)).dy;

void main() {
  group('the list', () {
    MeshDevice dev(String name, {bool online = true, String os = 'windows'}) => MeshDevice.fromJson({
      'name': name,
      'os': os,
      'online': online,
      'ips': ['100.64.0.1'],
    });

    test('Favourites come first and the devices stay in their folders too', () {
      final peers = [dev('pc-10'), dev('pc-2'), dev('nas', os: 'linux')];
      final sections = deviceSections(
        peers: peers,
        folders: const [
          DeviceFolder('Office', ['pc-10', 'pc-2']),
          DeviceFolder('Empty'),
        ],
        marks: const {'pc-10': DeviceMark(favorite: true)},
        filter: const DeviceFilter(),
      );
      expect([for (final s in sections) s.key], ['favorites', 'folder:Office', 'folder:Empty', 'none']);
      expect(sections[0].devices.map((d) => d.name), ['pc-10']);
      // As people read numbers: 2 before 10.
      expect(sections[1].devices.map((d) => d.name), ['pc-2', 'pc-10']);
      expect(sections[3].devices.map((d) => d.name), ['nas']);

      // Narrowed, a folder without a match is left out.
      final found = deviceSections(
        peers: peers,
        folders: const [
          DeviceFolder('Office', ['pc-10', 'pc-2']),
          DeviceFolder('Empty'),
        ],
        marks: const {},
        filter: const DeviceFilter(query: 'nas'),
      );
      expect([for (final s in found) s.key], ['none']);
    });

    test('hidden by the filters: only what the search would show', () {
      final peers = [dev('pc-1'), dev('pc-2', online: false), dev('nas', os: 'linux', online: false)];
      expect(hiddenByFilters(peers, const {}, const DeviceFilter()), 0);
      expect(hiddenByFilters(peers, const {}, const DeviceFilter(query: 'pc')), 0);
      expect(hiddenByFilters(peers, const {}, const DeviceFilter(onlineOnly: true)), 2);
      expect(hiddenByFilters(peers, const {}, const DeviceFilter(query: 'pc', onlineOnly: true)), 1);
    });

    test('filters: online, system and group together; search reads own names and notes', () {
      final marks = {
        'a': const DeviceMark(label: 'Accounting', groups: ['Office']),
        'b': const DeviceMark(note: 'Near the stairs', groups: ['Office', 'Servers']),
      };
      final peers = [dev('a'), dev('b', os: 'linux'), dev('c', online: false)];
      List<String> names(DeviceFilter f) => [
        for (final d in peers)
          if (deviceMatches(d, marks[d.name] ?? DeviceMark.none, f)) d.name,
      ];
      expect(names(const DeviceFilter(onlineOnly: true)), ['a', 'b']);
      expect(names(const DeviceFilter(systems: {'linux'})), ['b']);
      expect(names(const DeviceFilter(groups: {'Servers'})), ['b']);
      expect(names(const DeviceFilter(groups: {'Office'}, systems: {'windows'})), ['a']);
      expect(names(const DeviceFilter(query: 'account')), ['a']);
      expect(names(const DeviceFilter(query: 'STAIRS')), ['b']);
      expect(names(const DeviceFilter(query: 'servers')), ['b']);
      expect(deviceTitle(peers[0], marks['a']!), 'Accounting');
      expect(deviceTitle(peers[2], DeviceMark.none), 'c');
    });

    test('moves and group changes keep everything else', () {
      final folders = moveDevices(
        const [
          DeviceFolder('A', ['x', 'y']),
          DeviceFolder('B', ['z']),
        ],
        ['x', 'z'],
        'B',
      );
      expect(
        {for (final f in folders) f.name: f.devices},
        {
          'A': ['y'],
          'B': ['x', 'z'],
        },
      );
      final marks = setGroups(
        const {
          'x': DeviceMark(groups: ['Old', 'Keep']),
        },
        ['x', 'y'],
        {'Old': false, 'New': true},
      );
      expect(marks['x']!.groups, ['Keep', 'New']);
      expect(marks['y']!.groups, ['New']);
      final renamed = renameGroup(marks, 'New', 'Fresh');
      expect(renamed['x']!.groups, ['Keep', 'Fresh']);
      expect(renameGroup(marks, 'Keep', null)['x']!.groups, ['New']);
    });

    test('marks go to the core and back; an empty one is not stored', () {
      final s = LocalSettings.fromJson({
        ...settingsJson(),
        'device_groups': ['Office'],
        'device_marks': {
          'nas': {
            'label': 'Storage',
            'note': 'Hall',
            'favorite': true,
            'groups': ['Office'],
          },
        },
      });
      final json = s.copyWith(deviceMarks: {...s.deviceMarks, 'phone': DeviceMark.none}).toJson();
      expect(json['device_marks'], {
        'nas': {
          'label': 'Storage',
          'note': 'Hall',
          'favorite': true,
          'groups': ['Office'],
        },
      });
      expect(json['device_groups'], ['Office']);
      final back = LocalSettings.fromJson(json);
      expect(back.deviceMarks['nas']!.favorite, isTrue);
      expect(back.deviceMarks['nas']!.label, 'Storage');
    });

    test('the order, the online filter and the folded sections are kept in ui.json', () async {
      final dir = await Directory.systemTemp.createTemp('pa-devices-ui');
      addTearDown(() => dir.delete(recursive: true));
      final file = File('${dir.path}/ui.json');
      final a = LocaleController(file);
      await a.setDevicesSort('online');
      await a.setDevicesOnlineOnly(true);
      await a.setDeviceSectionCollapsed('local', 'folder:Office', true);
      await a.setDeviceSectionCollapsed('relay', 'favorites', true);
      await a.setDeviceSectionCollapsed('relay', 'favorites', false);
      final b = LocaleController(file);
      await b.load();
      expect(b.devicesSort, 'online');
      expect(b.devicesOnlineOnly, isTrue);
      expect(b.devicesCollapsed['local'], {'folder:Office'});
      expect(b.devicesCollapsed['relay'] ?? const <String>{}, isEmpty);
      await b.erase();
      expect(b.devicesSort, 'name');
      expect(b.devicesCollapsed, isEmpty);
    });
  });

  testWidgets('the folder mode picked is the one shown on the next start', (tester) async {
    final core = _ManagerCore(
      relayFolders: [
        {
          'name': 'Head office',
          'devices': ['office-pc'],
        },
      ],
    );
    await _open(tester, _state(core));
    SegmentedButton<String> modes() => tester.widget(find.byKey(const Key('folder-source')));
    expect(modes().selected, {'relay'}, reason: "the relay's folders by default");
    expect(find.text('Head office'), findsOneWidget);
    expect(find.text('New folder'), findsNothing, reason: "the relay's folders are not changed here");

    await tester.tap(find.text('My folders'));
    await afterAction(tester);
    expect(core.current.folderSource, 'local');
    expect(core.current.folders.map((f) => f.name), ['Head office'], reason: "own folders start from the relay's");

    // The app starts again: the core still has the choice.
    await tester.pumpWidget(const SizedBox());
    final next = _state(core)..mesh = await core.devices();
    await _open(tester, next);
    expect(modes().selected, {'local'});
    expect(find.text('New folder'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a star puts a device in Favourites, above the folders and still in its own', (tester) async {
    final core = _ownCore({
      'Office': ['office-pc', 'home-pc'],
    });
    final state = _state(core);
    await _open(tester, state);
    expect(find.byKey(const Key('section-favorites')), findsNothing);
    await tester.tap(find.byKey(const Key('device-star-nas')));
    await afterAction(tester);
    expect(core.current.deviceMarks['nas']!.favorite, isTrue);
    expect(find.byKey(const Key('section-favorites')), findsOneWidget);
    expect(find.byKey(const ValueKey('fav-device-nas')), findsOneWidget);
    expect(_row('nas'), findsOneWidget, reason: 'and still where it was');
    expect(
      tester.getTopLeft(find.byKey(const Key('section-favorites'))).dy,
      lessThan(tester.getTopLeft(find.text('Office')).dy),
    );

    await tester.tap(find.byKey(const Key('device-star-nas')).first);
    await afterAction(tester);
    expect(core.current.deviceMarks, isEmpty, reason: 'an empty mark is not kept');
    expect(find.byKey(const Key('section-favorites')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('an own name and a note: shown in the row and found by the search', (tester) async {
    final core = _ManagerCore();
    await _open(tester, _state(core));
    await tester.tap(find.byKey(const Key('device-menu-office-pc')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('menu-edit')));
    await tester.pumpAndSettle();
    expect(find.textContaining('Network name: office-pc'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('device-label')), 'Accounting');
    await tester.enterText(find.byKey(const Key('device-note')), 'By the window');
    await tester.tap(find.byKey(const Key('device-mark-save')));
    await afterAction(tester);
    expect(core.current.deviceMarks['office-pc']!.label, 'Accounting');
    expect(find.descendant(of: _row('office-pc'), matching: find.text('Accounting')), findsOneWidget);
    expect(find.textContaining('offline · office-pc · Windows', findRichText: true), findsOneWidget);
    expect(find.byKey(const Key('device-note-office-pc')), findsOneWidget);

    await tester.enterText(find.byKey(const Key('devices-search')), 'window');
    await tester.pump();
    expect(find.text('Accounting'), findsOneWidget);
    expect(_row('nas'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Ctrl selects several devices; the bar moves them all and Undo takes them back', (tester) async {
    final core = _ownCore({'Office': <String>[]});
    await _open(tester, _state(core));
    expect(find.text('Drag a device here, or choose “Move to folder” in its menu'), findsOneWidget);
    expect(find.byKey(const Key('bulk-bar')), findsNothing);
    await _ctrlTap(tester, 'nas');
    await _ctrlTap(tester, 'home-pc');
    expect(find.text('2 selected'), findsOneWidget);
    await tester.tap(find.byKey(const Key('bulk-move')));
    await tester.pumpAndSettle();
    expect(find.text('Move 2 devices'), findsOneWidget);
    await tester.tap(find.byKey(const Key('folder-pick-Office')));
    await afterAction(tester);
    // In the list's order: by name.
    expect(core.current.folders.single.devices, ['home-pc', 'nas']);
    expect(find.text('2 devices moved to Office'), findsOneWidget);
    expect(find.byKey(const Key('bulk-bar')), findsNothing, reason: 'the selection is done with');

    await tester.tap(find.text('Undo'));
    await afterAction(tester);
    expect(core.current.folders.single.devices, isEmpty);
    expect(tester.takeException(), isNull);
  });

  testWidgets('dragging one of the selected devices carries the others', (tester) async {
    final core = _ownCore({'Office': <String>[]});
    await _open(tester, _state(core));
    await _ctrlTap(tester, 'nas');
    await _ctrlTap(tester, 'phone');
    final gesture = await tester.startGesture(tester.getCenter(find.text('phone')), kind: PointerDeviceKind.mouse);
    await gesture.moveBy(const Offset(0, -12));
    await tester.pump();
    expect(find.text('+1'), findsOneWidget, reason: 'the card says how many go along');
    await gesture.moveTo(tester.getCenter(find.text('Office')));
    await tester.pump();
    await gesture.up();
    await afterAction(tester);
    expect(core.current.folders.single.devices, ['nas', 'phone']);
    expect(find.text('2 devices moved to Office'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('groups: several devices at once, then a chip shows only them', (tester) async {
    final core = _ManagerCore();
    await _open(tester, _state(core));
    // On a desktop the button is an icon with its name in the tooltip.
    expect(find.byTooltip('Create a group'), findsOneWidget);
    await _ctrlTap(tester, 'nas');
    await _ctrlTap(tester, 'backup-01');
    await tester.tap(find.byKey(const Key('bulk-groups')));
    await tester.pumpAndSettle();
    expect(find.text('Groups of 2 devices'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('group-new')), 'Servers');
    await tester.pump();
    await tester.tap(find.byKey(const Key('group-add')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('groups-save')));
    await afterAction(tester);
    expect(core.current.deviceGroups, ['Servers']);
    expect(core.current.deviceMarks.keys.toSet(), {'nas', 'backup-01'});

    await tester.tap(find.byKey(const Key('bulk-clear')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('filter-group-Servers')));
    await tester.pump();
    expect(_row('nas'), findsOneWidget);
    expect(_row('backup-01'), findsOneWidget);
    expect(_row('home-pc'), findsNothing);
    expect(find.byTooltip('Edit groups'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a group renamed or deleted in the groups window; Undo brings it back', (tester) async {
    final core = _ManagerCore(
      settings: LocalSettings.fromJson({
        ...settingsJson(),
        'device_groups': ['Servers'],
        'device_marks': {
          'nas': {
            'groups': ['Servers'],
          },
        },
      }),
    );
    final state = _state(core);
    await _open(tester, state);
    await tester.tap(find.byKey(const Key('groups-manage')));
    await tester.pumpAndSettle();
    expect(find.text('1 device'), findsOneWidget);
    await tester.tap(find.byKey(const Key('group-rename-Servers')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('folder-name')), 'Storage');
    await tester.tap(find.byKey(const Key('folder-save')));
    await afterAction(tester);
    expect(core.current.deviceGroups, ['Storage']);
    expect(core.current.deviceMarks['nas']!.groups, ['Storage']);
    await tester.tap(find.byKey(const Key('group-delete-Storage')));
    await afterAction(tester);
    expect(core.current.deviceGroups, isEmpty);
    expect(core.current.deviceMarks, isEmpty);
    expect(find.text('Group Storage deleted'), findsOneWidget);
    await tester.tap(find.byKey(const Key('group-undo')));
    await afterAction(tester);
    expect(core.current.deviceGroups, ['Storage']);
    expect(core.current.deviceMarks['nas']!.groups, ['Storage']);
    expect(find.byKey(const Key('group-deleted')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final local in [false, true]) {
    testWidgets('on a phone a long press selects, a tap adds (${local ? 'own' : "relay's"} folders)', (tester) async {
      final core = local
          ? _ownCore({
              'Office': ['office-pc'],
            })
          : _ManagerCore(
              relayFolders: [
                {
                  'name': 'Office',
                  'devices': ['office-pc'],
                },
              ],
            );
      await _open(tester, _state(core), size: _phone);
      await tester.ensureVisible(find.text('nas'));
      await tester.pumpAndSettle();
      await tester.longPress(find.text('nas'));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('bulk-bar')), findsOneWidget);
      expect(find.text('1 selected'), findsOneWidget);
      await tester.ensureVisible(find.text('home-pc'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('home-pc'));
      await tester.pump();
      expect(find.text('2 selected'), findsOneWidget);
      // A phone: the bar's actions are icons with tooltips.
      expect(find.byTooltip('Add to Favourites'), findsWidgets);
      expect(find.byKey(const Key('bulk-move')), local ? findsOneWidget : findsNothing);
      await tester.tap(find.byKey(const Key('bulk-favorite')));
      await afterAction(tester);
      expect(core.current.deviceMarks.keys.toSet(), {'nas', 'home-pc'});
      await tester.tap(find.byKey(const Key('bulk-clear')));
      await tester.pump();
      expect(find.byKey(const Key('bulk-bar')), findsNothing);
      expect(core.saves, 1, reason: 'a hold saves nothing');
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('keys: Space selects, Escape lets go, F2 names the device, Ctrl+A selects all', (tester) async {
    final core = _ManagerCore();
    await _open(tester, _state(core));
    await tester.tap(find.text('nas'));
    await tester.pump();
    expect(find.byKey(const Key('bulk-bar')), findsNothing, reason: 'a plain click only focuses the row');
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(find.text('1 selected'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(find.byKey(const Key('bulk-bar')), findsNothing);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    expect(find.text('5 selected'), findsOneWidget);
    expect(find.byKey(const Key('bulk-select-all')), findsNothing, reason: 'all are selected');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.f2);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('device-label')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a folded folder stays folded on the next start', (tester) async {
    final core = _ownCore({
      'Office': ['office-pc'],
    });
    final locale = _locale();
    await _open(tester, _state(core), locale: locale);
    expect(_row('office-pc'), findsOneWidget);
    await tester.tap(find.text('Office'));
    await tester.pump();
    expect(_row('office-pc'), findsNothing);
    expect(locale.devicesCollapsed['local'], {'folder:Office'});
    expect(find.text('0 of 1 online'), findsOneWidget, reason: 'the count stays on the folded folder');

    await tester.pumpWidget(const SizedBox());
    await _open(tester, _state(core), locale: locale);
    expect(_row('office-pc'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('filters by online state and system; nothing left says how to reset', (tester) async {
    final locale = _locale();
    await _open(tester, _state(_ManagerCore()), locale: locale);
    await tester.tap(find.byKey(const Key('filter-online')));
    await tester.pump();
    expect(locale.devicesOnlineOnly, isTrue);
    expect(_row('phone'), findsNothing);
    expect(_row('nas'), findsOneWidget);
    await tester.tap(find.byKey(const Key('filter-os-android')));
    await tester.pump();
    expect(find.text('No device matches these filters'), findsOneWidget);
    await tester.tap(find.byKey(const Key('devices-filters-reset')));
    await tester.pump();
    expect(locale.devicesOnlineOnly, isFalse);
    expect(_row('phone'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the list says how many devices the filters hide, and shows them all again', (tester) async {
    final locale = _locale();
    final core = _ManagerCore();
    await _open(tester, _state(core), locale: locale);
    expect(find.byKey(const Key('devices-hidden')), findsNothing);
    final all = _rows.evaluate().length;
    // Every chip on, as they are easy to take for a legend of what is shown.
    await tester.tap(find.byKey(const Key('filter-online')));
    for (final chip in find.byType(FilterChip).evaluate().toList()) {
      final key = chip.widget.key! as ValueKey<String>;
      if (key.value.startsWith('filter-os-')) await tester.tap(find.byKey(key));
    }
    await tester.pump();
    final left = _rows.evaluate().length;
    expect(left, lessThan(all));
    expect(find.text('Hidden by filters: ${all - left}'), findsOneWidget);

    // The online filter is still on after a restart, and so is the line.
    await tester.pumpWidget(const SizedBox());
    await _open(tester, _state(core), locale: locale);
    expect(find.text('Hidden by filters: ${all - left}'), findsOneWidget);
    await tester.tap(find.byKey(const Key('devices-show-all')));
    await tester.pump();
    expect(locale.devicesOnlineOnly, isFalse);
    expect(_rows, findsNWidgets(all));
    expect(find.byKey(const Key('devices-hidden')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the order: by name, or online first', (tester) async {
    final locale = _locale();
    await _open(tester, _state(_ManagerCore()), locale: locale);
    expect(_top(tester, 'backup-01'), lessThan(_top(tester, 'home-pc')));
    await tester.tap(find.byKey(const Key('devices-sort')));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(CheckedPopupMenuItem<String>).at(1));
    await tester.pumpAndSettle();
    expect(locale.devicesSort, 'online');
    expect(_top(tester, 'nas'), lessThan(_top(tester, 'backup-01')));
    expect(_top(tester, 'home-pc'), lessThan(_top(tester, 'nas')));
    expect(tester.takeException(), isNull);
  });
}
