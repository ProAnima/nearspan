import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';

import 'android_bridge.dart';
import 'models.dart';
import 'rule_input.dart';

// The user's own rule sets as files (docs/contracts/rule-set-v1.md): one set
// per UTF-8 JSON file. The app, running as the user, reads and writes them;
// the core only ever gets what they hold, and checks it again.

/// The schema every set file names.
const ruleSetFileSchema = 'nearspan.rule-set/v1';

/// The ending of an exported set's file name.
const ruleSetFileSuffix = '.nearspan-set.json';

/// Files larger than this are not read.
const maxRuleSetFileBytes = 2 * 1024 * 1024;

/// The core's limits (core/contract/rulesets.go), checked here too so the
/// editor can say what is wrong in the user's language.
const maxRuleSetEntries = 5000;
const maxRuleSetName = 80;

final _asciiLabel = RegExp(r'^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$');
final _asciiZone = RegExp(r'^([a-z]{2,63}|xn--[a-z0-9-]{1,59})$');
final _uniLabel = RegExp(r'^[\p{L}\p{N}]([\p{L}\p{N}\p{M}-]*[\p{L}\p{N}\p{M}])?$', unicode: true);
final _uniZone = RegExp(r'^\p{L}[\p{L}\p{M}]*$', unicode: true);
final _port = RegExp(r':(\d{1,5})$');

/// A domain of a set as the core reads it (contract.NormalizeSetDomain): a
/// pasted link becomes its host, "*." and outer dots and "www." go, upper
/// case becomes lower. A whole top-level zone ("example") counts. A name in
/// another script is kept as it is (the core turns it into punycode); null
/// when the text is no domain.
String? normalizeSetDomain(String raw) {
  var s = raw.trim();
  final scheme = s.indexOf('://');
  if (scheme >= 0) s = s.substring(scheme + 3);
  final cut = s.indexOf(RegExp(r'[/?#]'));
  if (cut >= 0) s = s.substring(0, cut);
  final at = s.lastIndexOf('@');
  if (at >= 0) s = s.substring(at + 1);
  final port = _port.firstMatch(s);
  if (port != null && !s.substring(0, port.start).contains(':')) s = s.substring(0, port.start);
  if (s.startsWith('*.')) s = s.substring(2);
  s = s.replaceAll(RegExp(r'^\.+|\.+$'), '').toLowerCase();
  if (s.isEmpty || s.length > 253) return null;
  final rest = s.startsWith('www.') ? s.substring(4) : '';
  if (rest.contains('.')) s = rest;
  final labels = s.split('.');
  bool label(String l) => l.length <= 63 && (_asciiLabel.hasMatch(l) || _uniLabel.hasMatch(l));
  if (!labels.every(label)) return null;
  final zone = labels.last;
  return _asciiZone.hasMatch(zone) || (_uniZone.hasMatch(zone) && !_asciiLabel.hasMatch(zone)) ? s : null;
}

/// An IP address or CIDR of a set, or null; an IPv6 address may come in
/// brackets. The core writes it as a CIDR.
String? normalizeSetIp(String raw) {
  var s = raw.trim();
  if (s.startsWith('[')) {
    final end = s.indexOf(']');
    if (end > 0) s = s.substring(1, end) + s.substring(end + 1);
  }
  final d = detectRule(s);
  return d?.kind == RuleKind.ip ? d!.value : null;
}

final _packagePrefix = RegExp(r'^[A-Za-z][A-Za-z0-9_]*(\.[A-Za-z][A-Za-z0-9_]*)*\.\*$');

/// An app of a set, or null: what a single app rule takes (detectRule: a
/// Windows program, an Android package), or every package under a name
/// ("com.example.*"). The core checks it again (contract.NormalizeSetApp).
String? setApp(String raw) {
  final s = raw.trim();
  if (_packagePrefix.hasMatch(s)) return s;
  return detectRule(s)?.kind == RuleKind.app ? s : null;
}

/// What the editor's text holds: one domain, IP or app per line. Blank lines
/// and lines starting with "#" are skipped; [badLines] are the line numbers
/// (from 1) that are none of these, never dropped in silence.
class SetLines {
  const SetLines({
    this.domains = const [],
    this.ips = const [],
    this.apps = const [],
    this.badLines = const [],
    this.count = 0,
  });

  /// The lines as typed (trimmed): the core normalises them.
  final List<String> domains;
  final List<String> ips;
  final List<String> apps;
  final List<int> badLines;

  /// Entries without repeats.
  final int count;
}

SetLines parseSetLines(String text) {
  final domains = <String>[];
  final ips = <String>[];
  final apps = <String>[];
  final bad = <int>[];
  final seen = <String>{};
  final lines = text.split(RegExp(r'\r\n|\r|\n'));
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i].trim();
    if (line.isEmpty || line.startsWith('#')) continue;
    final ip = normalizeSetIp(line);
    if (ip != null) {
      ips.add(line);
      seen.add('ip:$ip');
      continue;
    }
    // Before domains: "com.example.bank" would pass for one.
    final app = setApp(line);
    if (app != null) {
      apps.add(line);
      seen.add('app:$app');
      continue;
    }
    final domain = normalizeSetDomain(line);
    if (domain != null) {
      domains.add(line);
      seen.add('d:$domain');
      continue;
    }
    bad.add(i + 1);
  }
  return SetLines(domains: domains, ips: ips, apps: apps, badLines: bad, count: seen.length);
}

/// The line numbers (from 1) of [text] that hold [entry] as typed: where
/// the entry the core refused came from.
List<int> linesOf(String text, String entry) {
  final lines = text.split(RegExp(r'\r\n|\r|\n'));
  return [
    for (var i = 0; i < lines.length; i++)
      if (lines[i].trim() == entry.trim()) i + 1,
  ];
}

/// The text the editor shows for a stored set: domains, addresses, apps.
String setText(OwnRuleSet set) => [...set.domains, ...set.ips.map(_shortIp), ...set.apps].join('\n');

/// "192.0.2.1/32" reads as "192.0.2.1".
String _shortIp(String cidr) => cidr.endsWith('/32') && !cidr.contains(':')
    ? cidr.substring(0, cidr.length - 3)
    : cidr.endsWith('/128') && cidr.contains(':')
    ? cidr.substring(0, cidr.length - 4)
    : cidr;

const _reservedNames = {
  'CON', 'PRN', 'AUX', 'NUL', //
  'COM1', 'COM2', 'COM3', 'COM4', 'COM5', 'COM6', 'COM7', 'COM8', 'COM9',
  'LPT1', 'LPT2', 'LPT3', 'LPT4', 'LPT5', 'LPT6', 'LPT7', 'LPT8', 'LPT9',
};

/// A safe file name (without [ruleSetFileSuffix]) for a set's name: no path
/// separators or characters Windows refuses, no control characters, no
/// leading or trailing dots, not a reserved Windows name, at most 60
/// characters and 180 bytes. Letters of any script stay.
String setFileBase(String name) {
  var s = name
      .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F\x7F]'), '-')
      .replaceAll(RegExp(r'\s+'), '-')
      .replaceAll(RegExp(r'-{2,}'), '-');
  String trim(String v) => v.replaceAll(RegExp(r'^[-.]+|[-.]+$'), '');
  s = trim(s);
  var runes = s.runes.toList();
  if (runes.length > 60) runes = runes.sublist(0, 60);
  while (utf8.encode(String.fromCharCodes(runes)).length > 180) {
    runes.removeLast();
  }
  s = trim(String.fromCharCodes(runes));
  if (s.isEmpty) return 'rule-set';
  if (_reservedNames.contains(s.split('.').first.toUpperCase())) s = 'set-$s';
  return s;
}

/// File names for [names] in order, none equal (ignoring case) to another or
/// to one of [taken]: a repeat gets "-2", "-3", ...
List<String> setFileNames(List<String> names, {Iterable<String> taken = const []}) {
  final used = {for (final t in taken) t.toLowerCase()};
  final out = <String>[];
  for (final n in names) {
    final base = setFileBase(n);
    var file = '$base$ruleSetFileSuffix';
    for (var i = 2; used.contains(file.toLowerCase()); i++) {
      file = '$base-$i$ruleSetFileSuffix';
    }
    used.add(file.toLowerCase());
    out.add(file);
  }
  return out;
}

/// A set's file: its id, name, action and entries ("apps" only when it has
/// some). Never its switch or its route: those belong to this device.
String ruleSetFileJson(OwnRuleSet set) =>
    '${const JsonEncoder.withIndent('  ').convert({'schema': ruleSetFileSchema, 'id': set.id, 'name': set.name, 'action': set.action.name, 'domains': set.domains, 'ips': set.ips, if (set.apps.isNotEmpty) 'apps': set.apps})}\n';

/// One file read for an import: the set it holds (the fields the core
/// takes), or why it was skipped: too_large, unreadable, json, set_schema.
class SetFileRead {
  const SetFileRead(this.file, {this.set, this.code = ''});
  final String file;
  final Map<String, dynamic>? set;
  final String code;
}

/// Reads one file's bytes. A plain ".json" that is not a set file is not
/// one of ours: null (nothing to report). A file whose name says it is a set
/// file, or one the user chose by itself ([chosen]), is meant as one:
/// whatever is wrong with it is reported.
SetFileRead? parseSetFile(String file, List<int> bytes, {bool chosen = false}) {
  final named = chosen || file.toLowerCase().endsWith(ruleSetFileSuffix);
  SetFileRead? skip(String code) => named ? SetFileRead(file, code: code) : null;
  if (bytes.length > maxRuleSetFileBytes) return skip('too_large');
  final String text;
  try {
    text = utf8.decode(bytes);
  } on FormatException {
    return skip('unreadable');
  }
  final Object? data;
  try {
    data = jsonDecode(text.startsWith('﻿') ? text.substring(1) : text);
  } on FormatException {
    return skip('json');
  }
  if (data is! Map<String, dynamic>) return skip('json');
  if (data['schema'] != ruleSetFileSchema) return skip('set_schema');
  List<String>? strings(Object? v) {
    if (v == null) return const [];
    if (v is! List || v.any((e) => e is! String)) return null;
    return v.cast<String>();
  }

  final domains = strings(data['domains']);
  final ips = strings(data['ips']);
  final apps = strings(data['apps']);
  String str(Object? v) => v is String ? v : '';
  if (domains == null || ips == null || apps == null) return SetFileRead(file, code: 'json');
  return SetFileRead(
    file,
    set: {
      'schema': ruleSetFileSchema,
      'id': str(data['id']),
      'name': str(data['name']),
      'action': str(data['action']),
      'domains': domains,
      'ips': ips,
      'apps': apps,
    },
  );
}

/// Reads every set file in [dir], not in its subfolders, by name.
Future<List<SetFileRead>> readSetFolder(Directory dir) async {
  final files = <File>[];
  await for (final e in dir.list(followLinks: false)) {
    if (e is File && e.path.toLowerCase().endsWith('.json')) files.add(e);
  }
  files.sort((a, b) => _name(a.path).toLowerCase().compareTo(_name(b.path).toLowerCase()));
  final out = <SetFileRead>[];
  for (final f in files) {
    final name = _name(f.path);
    try {
      if (await f.length() > maxRuleSetFileBytes) {
        if (name.toLowerCase().endsWith(ruleSetFileSuffix)) out.add(SetFileRead(name, code: 'too_large'));
        continue;
      }
      final read = parseSetFile(name, await f.readAsBytes());
      if (read != null) out.add(read);
    } on FileSystemException {
      if (name.toLowerCase().endsWith(ruleSetFileSuffix)) out.add(SetFileRead(name, code: 'unreadable'));
    }
  }
  return out;
}

/// Writes every set into [dir], one file each; an existing file is never
/// replaced (the new one gets a suffix). Returns how many were written.
Future<int> writeSetFolder(Directory dir, List<OwnRuleSet> sets) async {
  final taken = <String>[await for (final e in dir.list(followLinks: false)) _name(e.path)];
  var written = 0;
  final names = setFileNames([for (final s in sets) s.name], taken: taken);
  for (var i = 0; i < sets.length; i++) {
    var name = names[i];
    for (var n = 2; ; n++) {
      final file = File('${dir.path}${Platform.pathSeparator}$name');
      try {
        // exclusive: a file that appeared meanwhile is not overwritten.
        await file.create(exclusive: true);
        await file.writeAsString(ruleSetFileJson(sets[i]), flush: true);
        written++;
        break;
      } on FileSystemException {
        if (await file.exists() && n < 1000) {
          name = '${setFileBase(sets[i].name)}-x$n$ruleSetFileSuffix';
          continue;
        }
        rethrow;
      }
    }
  }
  return written;
}

String _name(String path) => path.split(RegExp(r'[\\/]')).last;

/// Where set files come from and go to: a folder on Windows and Linux;
/// chosen files (import) on Android and iOS, where a folder is not a plain
/// path. Tests put their own in [instance].
abstract class RuleSetIo {
  static RuleSetIo instance = PlatformRuleSetIo();

  /// Import picks files rather than a folder (the button says so).
  bool get picksFiles;

  /// Export works on this platform.
  bool get canExport;

  /// The files to import, read; null when the user chose nothing.
  Future<List<SetFileRead>?> pickImport();

  /// Writes the sets; how many files were written, or null when the user
  /// chose no folder.
  Future<int?> export(List<OwnRuleSet> sets);
}

class PlatformRuleSetIo implements RuleSetIo {
  bool get _mobile => Platform.isAndroid || Platform.isIOS;

  @override
  bool get picksFiles => _mobile;

  // iOS: file_selector cannot choose a folder there, and the app has no
  // share sheet. TODO(rule-sets): export on iOS (UIDocumentPickerViewController
  // in export mode through a method channel).
  @override
  bool get canExport => !Platform.isIOS;

  @override
  Future<List<SetFileRead>?> pickImport() async {
    if (_mobile) {
      final files = await openFiles();
      if (files.isEmpty) return null;
      final out = <SetFileRead>[];
      for (final f in files) {
        if (await f.length() > maxRuleSetFileBytes) {
          out.add(SetFileRead(f.name, code: 'too_large'));
          continue;
        }
        // Chosen one by one: every file is meant as a set file.
        out.add(parseSetFile(f.name, await f.readAsBytes(), chosen: true)!);
      }
      return out;
    }
    final dir = await getDirectoryPath();
    if (dir == null) return null;
    return readSetFolder(Directory(dir));
  }

  @override
  Future<int?> export(List<OwnRuleSet> sets) async {
    if (Platform.isAndroid) {
      // The Storage Access Framework: the system picks the folder and makes
      // the files, with its own suffix for a name that is taken.
      final names = setFileNames([for (final s in sets) s.name]);
      return AndroidBridge.exportFiles([
        for (var i = 0; i < sets.length; i++) (name: names[i], content: ruleSetFileJson(sets[i])),
      ]);
    }
    final dir = await getDirectoryPath();
    if (dir == null) return null;
    return writeSetFolder(Directory(dir), sets);
  }
}
