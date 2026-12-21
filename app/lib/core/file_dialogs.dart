import 'dart:io';
import 'dart:typed_data';

import 'package:file_selector/file_selector.dart' as fs;

import 'android_bridge.dart';

// The system's file dialogs for the app's JSON files: the rule sets
// (rule_set_files.dart) and the copy of the person's data (ui/your_data.dart).
// What each system's dialog can do, and what the app asks of it:
//
// - Windows (IFileDialog): filters by extension, ignoring case, and has a list
//   to switch filters: "JSON" (*.json) first, then "All files". The save
//   dialog asks before it replaces a file, but adds no extension to a name
//   typed without one.
// - Linux (GtkFileChooserNative, through the desktop portal where there is
//   one): a "*.json" pattern is case-sensitive, so the JSON filter also names
//   the MIME type, which the system reads from the extension in any case;
//   "All files" as on Windows. The save dialog does not promise to ask
//   before it replaces a file, and adds no extension.
// - macOS (NSOpenPanel, NSSavePanel; the sandbox lets the app use the files
//   the person chose there, com.apple.security.files.user-selected.read-write):
//   one set of allowed types and no list to switch, and a type that allows
//   everything turns the filter off, so the JSON type alone; the panel reads
//   it from the extension, in any case. The save panel adds ".json" and asks
//   before it replaces a file.
// - Android (the Storage Access Framework, MainActivity.kt): a filter is a
//   MIME type, and providers do not all give a .json file the JSON type, so a
//   filter would grey some out. Every file can be picked, and what it holds is
//   checked. Saving offers the name with the JSON type, so the provider keeps
//   ".json" or adds it.
// - iOS (UIDocumentPickerViewController, app/apple/App/CoreHost.swift): files
//   of other apps' providers do not always carry the JSON type either, so
//   every file can be picked too (public.data). Saving is the system's export
//   sheet.

/// Where the dialogs run; tests name one.
enum DialogOs {
  windows,
  linux,
  macos,
  android,
  ios;

  static DialogOs get current => Platform.isWindows
      ? windows
      : Platform.isMacOS
      ? macos
      : Platform.isAndroid
      ? android
      : Platform.isIOS
      ? ios
      : linux;

  /// The dialog shows the files of a folder and returns plain paths.
  bool get desktop => this == windows || this == linux || this == macos;
}

/// The JSON type in every form a dialog takes it: the extension (Windows,
/// Linux, macOS), the MIME type (Linux, macOS) and the uniform type
/// identifier (macOS, iOS).
const jsonTypeGroup = fs.XTypeGroup(
  label: 'JSON',
  extensions: ['json'],
  mimeTypes: ['application/json'],
  uniformTypeIdentifiers: ['public.json'],
);

/// The filters of a dialog that opens JSON files ([allFiles] names the one
/// that shows every file). Android does not use file_selector (see above);
/// an empty list on iOS allows every file.
List<fs.XTypeGroup> openTypeGroups(DialogOs os, {required String allFiles}) => switch (os) {
  DialogOs.windows || DialogOs.linux => [jsonTypeGroup, fs.XTypeGroup(label: allFiles)],
  DialogOs.macos => const [jsonTypeGroup],
  DialogOs.android || DialogOs.ios => const [],
};

/// The dialogs of file_selector, behind a seam for tests.
abstract class FileDialogs {
  static FileDialogs instance = const SystemFileDialogs();

  /// Files to open; empty when the person chose none.
  Future<List<fs.XFile>> openFiles(List<fs.XTypeGroup> groups);

  /// Where to save a file, [suggestedName] offered; null when cancelled.
  Future<String?> savePath(String suggestedName, List<fs.XTypeGroup> groups);

  /// A folder; null when cancelled.
  Future<String?> folder();
}

class SystemFileDialogs implements FileDialogs {
  const SystemFileDialogs();

  @override
  Future<List<fs.XFile>> openFiles(List<fs.XTypeGroup> groups) => fs.openFiles(acceptedTypeGroups: groups);

  @override
  Future<String?> savePath(String suggestedName, List<fs.XTypeGroup> groups) async =>
      (await fs.getSaveLocation(suggestedName: suggestedName, acceptedTypeGroups: groups))?.path;

  @override
  Future<String?> folder() => fs.getDirectoryPath();
}

/// A file the person chose to open: its name and what it holds, or why it
/// was not read ([code]: too_large, unreadable).
class ChosenFile {
  const ChosenFile(this.name, {this.bytes, this.code = ''});
  final String name;
  final Uint8List? bytes;
  final String code;
}

/// Asks for files to open and reads each, at most [maxBytes] of it; null
/// when the person chose none. [allFiles] names the filter that shows every
/// file (Windows, Linux).
Future<List<ChosenFile>?> chooseFilesToOpen({required int maxBytes, required String allFiles, DialogOs? os}) async {
  final on = os ?? DialogOs.current;
  if (on == DialogOs.android) {
    final picked = chosenFilesFromChannel(await AndroidBridge.pickFiles(maxBytes: maxBytes));
    return picked.isEmpty ? null : picked;
  }
  final files = await FileDialogs.instance.openFiles(openTypeGroups(on, allFiles: allFiles));
  if (files.isEmpty) return null;
  return [for (final f in files) await readChosenFile(f, maxBytes)];
}

/// Reads one chosen file, never more than [maxBytes] + 1 bytes of it: its
/// size may be unknown or wrong (a pipe, a file that grows, a provider that
/// does not say it).
Future<ChosenFile> readChosenFile(fs.XFile file, int maxBytes) async {
  final name = file.name;
  try {
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in file.openRead(0, maxBytes + 1)) {
      bytes.add(chunk);
      if (bytes.length > maxBytes) return ChosenFile(name, code: 'too_large');
    }
    return ChosenFile(name, bytes: bytes.takeBytes());
  } on Exception {
    return ChosenFile(name, code: 'unreadable');
  }
}

/// The files Android's picker gave (MainActivity.kt, "pickFiles"): for each a
/// map with its name and either its bytes or a code.
List<ChosenFile> chosenFilesFromChannel(List<Object?>? answer) => [
  for (final item in answer ?? const <Object?>[])
    if (item is Map)
      switch (item['bytes']) {
        final Uint8List bytes => ChosenFile('${item['name'] ?? ''}', bytes: bytes),
        _ => ChosenFile('${item['name'] ?? ''}', code: item['code'] is String ? item['code'] as String : 'unreadable'),
      },
];

/// Asks where to save one JSON file, [name] offered, and writes [text] there.
/// Returns the path written, '' when the system chose the place and does not
/// say it (Android, iOS), or null when nothing was saved.
Future<String?> saveJsonFile(String name, String text, {DialogOs? os}) async {
  final on = os ?? DialogOs.current;
  switch (on) {
    case DialogOs.android:
      return await AndroidBridge.saveFile(name, text) ? '' : null;
    case DialogOs.ios:
      final n = await AndroidBridge.exportFiles([(name: name, content: text)]);
      return n == null || n == 0 ? null : '';
    case DialogOs.windows || DialogOs.linux || DialogOs.macos:
      final path = await FileDialogs.instance.savePath(name, const [jsonTypeGroup]);
      if (path == null) return null;
      // Windows and macOS ask before they replace the file chosen; Linux's
      // dialog does not promise to.
      return writeJsonFile(path, text, replace: on != DialogOs.linux);
  }
}

/// [path] ending in ".json" (in any case): as it is, or with ".json" added.
String jsonPath(String path) {
  if (path.toLowerCase().endsWith('.json')) return path;
  return path.endsWith('.') ? '${path}json' : '$path.json';
}

/// Writes [text] to [path] made to end in ".json" ([jsonPath]): a name typed
/// without it gets it, so the import's filter shows the file. The file there
/// is replaced only when [replace] is true and the name is the one the dialog
/// returned (and asked about); otherwise a taken name gets "-2", "-3", ...
/// Returns the path written.
Future<String> writeJsonFile(String path, String text, {required bool replace}) async {
  final named = jsonPath(path);
  if (replace && named == path) {
    await File(named).writeAsString(text, flush: true);
    return named;
  }
  final stem = named.substring(0, named.length - '.json'.length);
  final ending = named.substring(stem.length);
  for (var n = 1; ; n++) {
    final file = File(n == 1 ? named : '$stem-$n$ending');
    try {
      // exclusive: a file that is there, or appeared meanwhile, stays.
      await file.create(exclusive: true);
    } on FileSystemException {
      if (n < 1000 && await file.exists()) continue;
      rethrow;
    }
    try {
      await file.writeAsString(text, flush: true);
    } on FileSystemException {
      await file.delete().catchError((Object _) => file);
      rethrow;
    }
    return file.path;
  }
}
