import 'dart:convert';
import 'dart:io';

import 'enroll_input.dart';
import 'sha256.dart';

/// What a link found on the clipboard or in a QR code is for.
enum OfferKind {
  /// Share links or a config: routes of the user's own.
  routes,

  /// An https URL whose routes the core fetches and keeps fresh.
  subscription,

  /// A relay's connection link (nearspan://enroll, or https with a key).
  enroll,
}

/// Something the app may offer to add, with a short name to show for it:
/// the host only, never the link (a link holds the server's secret).
typedef LinkOffer = ({OfferKind kind, String text, String host, EnrollInput? enroll});

/// The longest text read from the clipboard or a QR code: a link or a few
/// lines of them, never a whole config pasted from elsewhere.
const maxOfferLength = 8192;

/// The schemes of the links the core reads (core/links), and the app's own.
const _schemes = {
  'vless',
  'vmess',
  'trojan',
  'ss',
  'hysteria',
  'hysteria2',
  'hy2',
  'tuic',
  'wireguard',
  'wg',
  'anytls',
  'socks',
  'socks5',
  'socks5h',
  'http',
  'https',
};

String _scheme(String line) {
  final at = line.indexOf('://');
  return at <= 0 ? '' : line.substring(0, at).toLowerCase();
}

/// Whether [text] may be routes or a subscription: every line a link of a
/// scheme the core reads, an https URL alone on its line. Anything else on
/// the clipboard (a word, an address, a password) is never sent to the core
/// to ask. A relay's link is [enrollOffer].
bool looksLikeLinks(String text) {
  final t = text.trim();
  if (t.isEmpty || t.length > maxOfferLength) return false;
  final lines = t.split(RegExp(r'\s*\n\s*')).where((l) => l.isNotEmpty).toList();
  final schemes = lines.map(_scheme).toList();
  if (schemes.any((s) => !_schemes.contains(s))) return false;
  // A subscription is one URL; several http(s) lines are not anything.
  return lines.length == 1 || schemes.every((s) => s != 'http' && s != 'https');
}

/// A relay's connection link in [text] (the server and the key), or null:
/// nearspan://enroll read strictly ([parseEnrollLink]), or an https link
/// that names both ("https://relay.example.com/?code=ABCD-EFGH").
EnrollInput? enrollOffer(String text) {
  final t = text.trim();
  if (t.isEmpty || t.length > maxOfferLength || t.contains(RegExp(r'\s'))) return null;
  final link = parseEnrollLink(t);
  if (link != null) return link;
  if (_scheme(t) != 'https') return null;
  final uri = Uri.tryParse(t);
  if (uri == null || !(uri.queryParameters.containsKey('code') || uri.fragment.contains('code='))) return null;
  final input = parseEnrollInput(t);
  return carriesBoth(input) ? input : null;
}

/// What to show for a link: its host ("sub.example.net", "203.0.113.5"),
/// or the scheme when there is no host to show; the first one for a list.
String offerHost(String text) {
  final first = text.trim().split('\n').first.trim();
  final scheme = _scheme(first);
  // ss:// and vmess:// often carry everything in base64, which a URL parser
  // would take for the host: those are named by their protocol.
  final plain = first.contains('@') || scheme == 'http' || scheme == 'https';
  final host = plain ? (Uri.tryParse(first)?.host ?? '') : '';
  return host.isNotEmpty ? host : scheme;
}

/// The texts already offered from the clipboard, so none is offered twice
/// (also across restarts). Only a hash of each is kept: the clipboard may
/// hold a server's secret, and nothing of it is written down.
class ClipboardOffers {
  ClipboardOffers([this._file]);

  /// Next to the UI settings file ([LocaleController]).
  factory ClipboardOffers.besides(File uiFile) =>
      ClipboardOffers(File('${uiFile.parent.path}${Platform.pathSeparator}clipboard.json'));

  final File? _file;
  final _seen = <String>[];
  bool _loaded = false;

  /// How many hashes are kept: the latest ones.
  static const keep = 50;

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    final f = _file;
    if (f == null) return;
    try {
      final j = jsonDecode(await f.readAsString());
      if (j is Map && j['offered'] is List) {
        _seen.addAll((j['offered'] as List).whereType<String>().take(keep));
      }
    } on Object {
      // No file yet, or a broken one: nothing was offered.
    }
  }

  static String _hash(String text) => sha256Hex(text.trim());

  Future<bool> seen(String text) async {
    await _load();
    return _seen.contains(_hash(text));
  }

  Future<void> markSeen(String text) async {
    await _load();
    final h = _hash(text);
    _seen
      ..remove(h)
      ..add(h);
    while (_seen.length > keep) {
      _seen.removeAt(0);
    }
    final f = _file;
    if (f == null) return;
    try {
      await f.parent.create(recursive: true);
      await f.writeAsString(jsonEncode({'offered': _seen}));
    } on Object {
      // Not kept for the next start; this run still remembers.
    }
  }
}
