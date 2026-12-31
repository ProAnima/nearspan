import 'models.dart';

/// The device list as the Devices page shows it: which devices match the
/// search and the filters, in which order and in which sections. No widgets
/// here, so the rules are tested on their own.

/// What narrows the list: the search text and the filter chips. Within a
/// kind of chip any one matches (Windows or Linux); the kinds together must
/// all match (online, and Windows or Linux, and in the group Office).
class DeviceFilter {
  const DeviceFilter({this.query = '', this.onlineOnly = false, this.systems = const {}, this.groups = const {}});

  final String query;
  final bool onlineOnly;

  /// OS families ([osFamily]).
  final Set<String> systems;

  /// Names of the user's device groups.
  final Set<String> groups;

  /// Some chip is on.
  bool get filtersOn => onlineOnly || systems.isNotEmpty || groups.isNotEmpty;

  /// The list shows fewer devices than there are.
  bool get narrows => query.trim().isNotEmpty || filtersOn;
}

/// Where a section of the list comes from.
enum DeviceSectionKind { favorites, folder, none }

/// One section of the list: Favourites, a folder or the devices in no folder.
class DeviceSection {
  const DeviceSection(this.kind, this.devices, {this.folder});

  final DeviceSectionKind kind;
  final DeviceFolder? folder;
  final List<MeshDevice> devices;

  /// The name its folded state is kept under (`devices.collapsed`).
  String get key => switch (kind) {
    DeviceSectionKind.favorites => 'favorites',
    DeviceSectionKind.none => 'none',
    DeviceSectionKind.folder => 'folder:${folder!.name}',
  };
}

/// The name the list shows: the user's own, or the device's.
String deviceTitle(MeshDevice d, DeviceMark m) => m.label.trim().isNotEmpty ? m.label.trim() : d.name;

/// The OS as one word for the filter: "darwin" is "macos".
String osFamily(String os) {
  final o = os.trim().toLowerCase();
  return o == 'darwin' ? 'macos' : o;
}

bool deviceMatches(MeshDevice d, DeviceMark m, DeviceFilter f) {
  if (f.onlineOnly && !d.online) return false;
  if (f.systems.isNotEmpty && !f.systems.contains(osFamily(d.os))) return false;
  if (f.groups.isNotEmpty && !m.groups.any(f.groups.contains)) return false;
  final q = f.query.trim().toLowerCase();
  if (q.isEmpty) return true;
  return [d.name, d.dnsName, d.os, m.label, m.note, ...m.groups, ...d.ips].any((s) => s.toLowerCase().contains(q));
}

/// How many devices the filter chips alone keep out of the list: those the
/// search would show. The list says so, as the chips are easy to take for a
/// legend, and the online one stays on after a restart.
int hiddenByFilters(List<MeshDevice> peers, Map<String, DeviceMark> marks, DeviceFilter filter) {
  if (!filter.filtersOn) return 0;
  final search = DeviceFilter(query: filter.query);
  return peers.where((d) {
    final m = marks[d.name] ?? DeviceMark.none;
    return deviceMatches(d, m, search) && !deviceMatches(d, m, filter);
  }).length;
}

/// Compares names as people read them: "pc-2" before "pc-10", case aside.
int compareNatural(String a, String b) {
  final x = a.toLowerCase();
  final y = b.toLowerCase();
  var i = 0;
  var j = 0;
  while (i < x.length && j < y.length) {
    final cx = x.codeUnitAt(i);
    final cy = y.codeUnitAt(j);
    if (_digit(cx) && _digit(cy)) {
      final si = i;
      final sj = j;
      while (i < x.length && _digit(x.codeUnitAt(i))) {
        i++;
      }
      while (j < y.length && _digit(y.codeUnitAt(j))) {
        j++;
      }
      final nx = x.substring(si, i).replaceFirst(RegExp('^0+(?=.)'), '');
      final ny = y.substring(sj, j).replaceFirst(RegExp('^0+(?=.)'), '');
      final byLength = nx.length.compareTo(ny.length);
      if (byLength != 0) return byLength;
      final byDigits = nx.compareTo(ny);
      if (byDigits != 0) return byDigits;
      continue;
    }
    if (cx != cy) return cx.compareTo(cy);
    i++;
    j++;
  }
  final byRest = (x.length - i).compareTo(y.length - j);
  return byRest != 0 ? byRest : a.compareTo(b);
}

bool _digit(int c) => c >= 0x30 && c <= 0x39;

/// The order of [LocaleController.deviceSorts]: "name", "online" (online
/// first, then by name) or "os" (by system, then by name).
int Function(MeshDevice, MeshDevice) deviceOrder(String sort, Map<String, DeviceMark> marks) {
  int byName(MeshDevice a, MeshDevice b) => compareNatural(
    deviceTitle(a, marks[a.name] ?? DeviceMark.none),
    deviceTitle(b, marks[b.name] ?? DeviceMark.none),
  );
  return switch (sort) {
    'online' => (a, b) => a.online == b.online ? byName(a, b) : (a.online ? -1 : 1),
    'os' => (a, b) {
      final o = osFamily(a.os).compareTo(osFamily(b.os));
      return o != 0 ? o : byName(a, b);
    },
    _ => byName,
  };
}

/// The sections of the list: Favourites first (a favourite stays in its
/// folder too, so a folder's count is true), then the folders in their
/// order, then the devices in no folder. While the list is narrowed a
/// folder with no match is left out; a device named in two folders is in
/// the first.
List<DeviceSection> deviceSections({
  required List<MeshDevice> peers,
  required List<DeviceFolder> folders,
  required Map<String, DeviceMark> marks,
  required DeviceFilter filter,
  String sort = 'name',
}) {
  DeviceMark mark(MeshDevice d) => marks[d.name] ?? DeviceMark.none;
  final shown = [
    for (final d in peers)
      if (deviceMatches(d, mark(d), filter)) d,
  ]..sort(deviceOrder(sort, marks));
  final sections = <DeviceSection>[];
  final favorites = [
    for (final d in shown)
      if (mark(d).favorite) d,
  ];
  if (favorites.isNotEmpty) sections.add(DeviceSection(DeviceSectionKind.favorites, favorites));
  final placed = <String>{};
  for (final f in folders) {
    final names = {
      for (final n in f.devices)
        if (!placed.contains(n)) n,
    };
    final members = [
      for (final d in shown)
        if (names.contains(d.name)) d,
    ];
    placed.addAll(names);
    if (!filter.narrows || members.isNotEmpty) {
      sections.add(DeviceSection(DeviceSectionKind.folder, members, folder: f));
    }
  }
  final rest = [
    for (final d in shown)
      if (!placed.contains(d.name)) d,
  ];
  if (rest.isNotEmpty || (folders.isEmpty && !filter.narrows)) {
    sections.add(DeviceSection(DeviceSectionKind.none, rest));
  }
  return sections;
}

/// The folders with [names] taken out of the folder they are in and put in
/// [to] (null: in no folder), at its end, in the order given.
List<DeviceFolder> moveDevices(List<DeviceFolder> folders, Iterable<String> names, String? to) {
  final moving = names.toList();
  final set = moving.toSet();
  return [
    for (final f in folders)
      DeviceFolder(f.name, [
        for (final n in f.devices)
          if (!set.contains(n)) n,
        if (f.name == to) ...moving,
      ]),
  ];
}

/// The marks with the groups of [names] changed: a group with true is added,
/// one with false taken away, others left as they are.
Map<String, DeviceMark> setGroups(Map<String, DeviceMark> marks, Iterable<String> names, Map<String, bool> change) {
  final out = {...marks};
  for (final n in names) {
    final m = out[n] ?? DeviceMark.none;
    final groups = [
      for (final g in m.groups)
        if (change[g] != false) g,
      for (final e in change.entries)
        if (e.value && !m.groups.contains(e.key)) e.key,
    ];
    out[n] = m.copyWith(groups: groups);
  }
  return out;
}

/// The marks with group [from] renamed to [to], or taken away when [to] is
/// null.
Map<String, DeviceMark> renameGroup(Map<String, DeviceMark> marks, String from, String? to) => {
  for (final e in marks.entries)
    e.key: e.value.copyWith(
      groups: [
        for (final g in e.value.groups)
          if (g != from) g else if (to != null && !e.value.groups.contains(to)) to,
      ],
    ),
};
