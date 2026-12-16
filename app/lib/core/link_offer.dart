import 'dart:convert';
import 'dart:io';
import 'dart:math';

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

List<String> _lines(String text) => text.trim().split(RegExp(r'\s*\n\s*')).where((l) => l.isNotEmpty).toList();

/// Whether [text] may be routes or a subscription: every line a link of a
/// scheme the core reads, an https URL alone on its line, and none aimed at
/// this computer or the local network (a server is never there). Anything
/// else (a word, an address, a password) is never sent to the core to ask.
/// A relay's link is [enrollOffer].
bool looksLikeLinks(String text) {
  final t = text.trim();
  if (t.isEmpty || t.length > maxOfferLength) return false;
  final lines = _lines(t);
  final schemes = lines.map(_scheme).toList();
  if (schemes.any((s) => !_schemes.contains(s))) return false;
  if (lines.any((l) => isLocalHost(_lineHost(l)))) return false;
  // A subscription is one URL; several http(s) lines are not anything.
  return lines.length == 1 || schemes.every((s) => s != 'http' && s != 'https');
}

/// Whether [text] from the clipboard is worth a question: [looksLikeLinks],
/// and every http(s) line is clearly a proxy (a login, or an IP address and
/// port with nothing after them) or clearly a subscription (its path says
/// so: /sub/…, /subscribe…). People copy web addresses all day; a page is
/// never offered as a server or a subscription. A QR code the person
/// scanned to add something is read with [looksLikeLinks] alone.
bool clipboardLinks(String text) {
  if (!looksLikeLinks(text)) return false;
  for (final line in _lines(text)) {
    final scheme = _scheme(line);
    if (scheme != 'http' && scheme != 'https') continue;
    final uri = Uri.tryParse(line);
    if (uri == null) return false;
    final bare = (uri.path.isEmpty || uri.path == '/') && !uri.hasQuery && uri.fragment.isEmpty;
    final proxy = uri.userInfo.isNotEmpty || (InternetAddress.tryParse(uri.host) != null && uri.hasPort && bare);
    if (proxy) continue;
    if (scheme == 'https' && _subscriptionPath(uri)) continue;
    return false;
  }
  return true;
}

/// Path segments subscription services use (Marzban and 3x-ui /sub/…,
/// V2Board /api/v1/client/subscribe, Remnawave /api/sub/…).
const _subscriptionSegments = {'sub', 'subs', 'subscribe', 'subscription', 'subscriptions'};

bool _subscriptionPath(Uri uri) => uri.pathSegments.any((s) => _subscriptionSegments.contains(s.toLowerCase()));

/// The host a link line points at, or '' when it cannot be told without
/// guessing (then the core decides).
String _lineHost(String line) {
  final scheme = _scheme(line);
  if (scheme == 'vmess' && !line.contains('@')) {
    // vmess://BASE64 of a JSON with the address in "add".
    try {
      var b64 = line.substring(8).split('#').first.trim();
      b64 = b64.padRight((b64.length + 3) ~/ 4 * 4, '=');
      final j = jsonDecode(utf8.decode(base64.decode(b64.replaceAll('-', '+').replaceAll('_', '/'))));
      return j is Map && j['add'] is String ? (j['add'] as String).toLowerCase() : '';
    } on Object {
      return '';
    }
  }
  if (!line.contains('@') && !scheme.startsWith('http') && !scheme.startsWith('socks')) return '';
  return Uri.tryParse(line)?.host.toLowerCase() ?? '';
}

/// Whether [host] is this computer or the local network: localhost, a
/// .local / .lan / .home.arpa / .internal name, a loopback, private,
/// link-local or unspecified address.
bool isLocalHost(String host) {
  var h = host.toLowerCase();
  if (h.startsWith('[') && h.endsWith(']')) h = h.substring(1, h.length - 1);
  if (h.isEmpty) return false;
  if (h == 'localhost' || h.endsWith('.localhost')) return true;
  for (final suffix in const ['.local', '.lan', '.home.arpa', '.internal']) {
    if (h.endsWith(suffix)) return true;
  }
  final ip = InternetAddress.tryParse(h);
  if (ip == null) return false;
  if (ip.isLoopback || ip.isLinkLocal) return true;
  final b = ip.rawAddress;
  if (ip.type == InternetAddressType.IPv4) {
    return b[0] == 0 ||
        b[0] == 10 ||
        (b[0] == 172 && b[1] >= 16 && b[1] < 32) ||
        (b[0] == 192 && b[1] == 168);
    // 100.64/10 is left out: private networks (the mesh) give such addresses
    // to servers that are reachable.
  }
  // fc00::/7 (unique local), :: (unspecified), ::ffff:a.b.c.d (mapped).
  if ((b[0] & 0xfe) == 0xfc) return true;
  if (b.every((x) => x == 0)) return true;
  final mapped = b.sublist(0, 10).every((x) => x == 0) && b[10] == 0xff && b[11] == 0xff;
  return mapped && isLocalHost(b.sublist(12).join('.'));
}

/// A relay's connection link in [text] (the server and the key), or null:
/// nearspan://enroll ([parseEnrollLink]) or the https form
/// ("https://relay.example.com/?code=ABCD-EFGH", [parseEnrollHttpsLink]),
/// both read strictly: any web address with a code= in it is not one.
EnrollInput? enrollOffer(String text) {
  final t = text.trim();
  if (t.isEmpty || t.length > maxOfferLength || t.contains(RegExp(r'\s'))) return null;
  return parseEnrollLink(t) ?? parseEnrollHttpsLink(t);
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
/// (also across restarts). Only a hash of each is kept, salted with a
/// random value of this install kept in the same file: the clipboard may
/// hold a server's secret, nothing of it is written down, and a short proxy
/// link cannot be found from its hash by trying likely ones.
class ClipboardOffers {
  ClipboardOffers([this._file]);

  /// Next to the UI settings file ([LocaleController]).
  factory ClipboardOffers.besides(File uiFile) =>
      ClipboardOffers(File('${uiFile.parent.path}${Platform.pathSeparator}clipboard.json'));

  final File? _file;
  final _seen = <String>[];
  bool _loaded = false;
  String _salt = '';

  /// How many hashes are kept: the latest ones.
  static const keep = 50;

  Future<void> _load() async {
    if (_loaded) return;
    _loaded = true;
    final f = _file;
    if (f != null) {
      try {
        final j = jsonDecode(await f.readAsString());
        // Hashes count only with the salt they were made with: a file from
        // before the salt (plain SHA-256) is dropped.
        final salt = j is Map ? j['salt'] : null;
        if (salt is String && salt.length >= _saltBytes && j['offered'] is List) {
          _salt = salt;
          _seen.addAll((j['offered'] as List).whereType<String>().take(keep));
        }
      } on Object {
        // No file yet, or a broken one: nothing was offered.
      }
    }
    if (_salt.isEmpty) _salt = _newSalt();
  }

  static const _saltBytes = 32;

  static String _newSalt() {
    final random = Random.secure();
    return base64Url.encode([for (var i = 0; i < _saltBytes; i++) random.nextInt(256)]);
  }

  String _hash(String text) => sha256Hex('$_salt\n${text.trim()}');

  Future<bool> seen(String text) async {
    await _load();
    return _seen.contains(_hash(text));
  }

  /// Forgets every text offered and the salt (the person deleted their
  /// data).
  Future<void> forget() async {
    _seen.clear();
    _salt = _newSalt();
    _loaded = true;
    try {
      await _file?.delete();
    } on Object {
      // Never written, or already gone.
    }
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
      await f.writeAsString(jsonEncode({'salt': _salt, 'offered': _seen}));
    } on Object {
      // Not kept for the next start; this run still remembers.
    }
  }
}
