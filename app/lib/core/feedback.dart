/// Feedback to the studio through ProAnima Hub (ProAnima Brand, area
/// "feedback": `fb-form`, `fb-meta`, `fb-hub`, `fb-explicit`, `fb-result`).
///
/// The form goes to `POST /v1/nearspan/feedback` as multipart, in the fields
/// the Hub reads (`pas-Hub/src/feedback/form.rs`): `message` (required),
/// `email`, `meta` (a JSON object of short strings: version, os, arch, lang,
/// screen), one `screenshot` (PNG) and one `log` (text). The Hub answers
/// `202 {"id"}`, or `{"error": {"code", "params"}}`. Where the project asks
/// for it, the Hub first wants a solved task (`human.required`): the client
/// fetches one from `GET /v1/nearspan/challenge`, solves it and sends the
/// form again with the answer in `X-Human`.
///
/// Nothing here depends on the statistics consent: a form is sent only when
/// the person presses Send, and only what the form shows goes with it.
///
/// Security (ProAnima Brand, engineering): `sec-net-*` — HTTPS to the Hub
/// only, fixed timeouts; `sec-data-*` — the log is cleaned of the computer
/// and user names, the user's folder, addresses and secrets before it is
/// shown or sent; nothing about the install (no install id) goes with it.
library;

import 'dart:async';
import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import '../theme/proanima_tokens.dart';
import 'app_info.dart';
import 'sha256.dart';

/// The app's id in ProAnima Hub.
const feedbackProject = 'nearspan';

/// The Hub's limits (`form.rs`): the message in characters, a log in bytes.
const feedbackMaxMessage = 20000;
const feedbackMaxLogBytes = 2 << 20;

/// What the app says about itself with a message: the Hub's `META_KEYS`
/// the standard names (`fb-meta`). The form shows them before sending.
class FeedbackMeta {
  const FeedbackMeta({
    required this.version,
    required this.os,
    required this.arch,
    required this.lang,
    required this.screen,
  });

  /// This build on this device; [screen] names the screen the form was
  /// opened from, in English ("settings").
  factory FeedbackMeta.current({required String channel, required String lang, required String screen}) => FeedbackMeta(
    version: appVersionLabel(channel: channel),
    os: '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
    arch: currentArch(),
    lang: lang,
    screen: screen,
  );

  final String version;
  final String os;
  final String arch;
  final String lang;
  final String screen;

  Map<String, String> toJson() => {'version': version, 'os': os, 'arch': arch, 'lang': lang, 'screen': screen};

  /// The values in one line, as the form shows them.
  String get summary => [version, os, arch, lang, screen].where((v) => v.isNotEmpty).join(' · ');
}

/// The processor architecture the app runs on: x64, arm64, ia32, arm.
String currentArch() {
  final abi = Abi.current().toString();
  final cut = abi.lastIndexOf('_');
  return cut < 0 ? abi : abi.substring(cut + 1);
}

/// One message as it is sent.
class FeedbackReport {
  const FeedbackReport({required this.message, this.email = '', required this.meta, this.screenshot, this.log});
  final String message;

  /// Where an answer goes; empty when the person gave none.
  final String email;
  final FeedbackMeta meta;

  /// PNG bytes of the app's window, when the person ticked it.
  final Uint8List? screenshot;

  /// The cleaned log ([scrubLog]), when the person ticked it.
  final String? log;
}

/// Why a form was not taken. [code] is the Hub's (`feedback.rate_limited`,
/// `feedback.email_invalid`, ...) or `network` when the Hub was not reached.
class FeedbackException implements Exception {
  const FeedbackException(this.code, {this.status, this.retryAfter});
  final String code;
  final int? status;
  final Duration? retryAfter;

  @override
  String toString() => 'feedback: $code${status == null ? '' : ' ($status)'}';
}

/// Whether [text] looks like a mail address: something@domain.tld, no
/// spaces. The Hub checks it properly; this only catches a slip early.
bool looksLikeEmail(String text) => RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(text.trim());

/// Sends forms to ProAnima Hub.
class FeedbackClient {
  FeedbackClient({Uri? hub, this.project = feedbackProject}) : hub = hub ?? Uri.parse(ProAnimaStandard.hub);

  final Uri hub;
  final String project;

  Uri _route(String route) => hub.resolve(route.replaceFirst('{project}', project));

  /// Sends [report]; returns the Hub's number for it. Throws
  /// [FeedbackException], and only that: whatever else goes wrong (an
  /// answer nobody expected) is 'unexpected', so the form says it could
  /// not send and keeps the text.
  Future<String> send(FeedbackReport report) async {
    try {
      return await _send(report);
    } on FeedbackException {
      rethrow;
    } on Object {
      throw const FeedbackException('unexpected');
    }
  }

  Future<String> _send(FeedbackReport report) async {
    var answer = await _post(report);
    if (answer.code == 'human.required' || answer.code == 'human.invalid') {
      answer = await _post(report, human: await _solveTask());
    }
    final id = answer.body['id'];
    if (answer.status == HttpStatus.accepted && id is String && id.isNotEmpty) return id;
    throw FeedbackException(
      answer.code.isEmpty ? 'unexpected' : answer.code,
      status: answer.status,
      retryAfter: answer.retryAfter,
    );
  }

  Future<_Answer> _post(FeedbackReport report, {String? human}) {
    final boundary = 'nearspan-${_randomHex(16)}';
    final body = feedbackMultipart(report, boundary);
    return _exchange('POST', _route(ProAnimaStandard.routeFeedback), (req) {
      req.headers.contentType = ContentType('multipart', 'form-data', parameters: {'boundary': boundary});
      req.contentLength = body.length;
      if (human != null) req.headers.set('X-Human', human);
      req.add(body);
    });
  }

  /// Fetches the Hub's task and finds its number off the UI's thread.
  Future<String> _solveTask() async {
    final task = await _exchange('GET', _route(ProAnimaStandard.routeChallenge), (_) {});
    if (task.status != HttpStatus.ok) throw FeedbackException(task.code.isEmpty ? 'challenge' : task.code);
    final salt = '${task.body['salt'] ?? ''}';
    final challenge = '${task.body['challenge'] ?? ''}';
    final maxNumber = task.body['maxnumber'];
    final max = maxNumber is num ? maxNumber.toInt() : 0;
    final signature = '${task.body['signature'] ?? ''}';
    final number = await Isolate.run(() => solveHubTask(salt, challenge, max));
    if (number == null) throw const FeedbackException('challenge');
    return '$salt.$number.$signature';
  }

  Future<_Answer> _exchange(String method, Uri url, void Function(HttpClientRequest) write) async {
    final http = HttpClient()
      ..connectionTimeout = const Duration(seconds: 15)
      ..userAgent = '$appName/$appVersion';
    try {
      final req = await http.openUrl(method, url);
      write(req);
      // A form may carry megabytes over a slow line.
      final resp = await req.close().timeout(const Duration(seconds: 90));
      // A captive portal's page need not be UTF-8: read it anyway, the
      // status says what happened.
      final text = await resp
          .transform(const Utf8Decoder(allowMalformed: true))
          .join()
          .timeout(const Duration(seconds: 30));
      Map<String, dynamic> body = const {};
      try {
        final decoded = text.isEmpty ? null : jsonDecode(text);
        if (decoded is Map<String, dynamic>) body = decoded;
      } on FormatException {
        // Not the Hub's JSON (a proxy's page): the status says enough.
      }
      final error = body['error'];
      final code = error is Map ? '${error['code'] ?? ''}' : '';
      final retry = int.tryParse(resp.headers.value(HttpHeaders.retryAfterHeader) ?? '');
      return _Answer(resp.statusCode, body, code, retry == null ? null : Duration(seconds: retry));
    } on SocketException {
      throw const FeedbackException('network');
    } on TlsException {
      throw const FeedbackException('network');
    } on HttpException {
      throw const FeedbackException('network');
    } on TimeoutException {
      throw const FeedbackException('network');
    } finally {
      http.close(force: true);
    }
  }
}

class _Answer {
  const _Answer(this.status, this.body, this.code, this.retryAfter);
  final int status;
  final Map<String, dynamic> body;
  final String code;
  final Duration? retryAfter;
}

String _randomHex(int bytes) {
  final r = Random.secure();
  return [for (var i = 0; i < bytes; i++) r.nextInt(256).toRadixString(16).padLeft(2, '0')].join();
}

/// The number below [max] whose SHA-256 after [salt] is [challenge]
/// (`human.rs` of the Hub); null when there is none.
int? solveHubTask(String salt, String challenge, int max) {
  for (var n = 0; n < max; n++) {
    if (sha256Hex('$salt$n') == challenge) return n;
  }
  return null;
}

/// The form as the Hub reads it: multipart/form-data with [boundary].
Uint8List feedbackMultipart(FeedbackReport report, String boundary) {
  final out = BytesBuilder(copy: false);
  void part(String name, List<int> bytes, {String? file, String type = 'text/plain; charset=utf-8'}) {
    final filename = file == null ? '' : '; filename="$file"';
    out.add(utf8.encode('--$boundary\r\nContent-Disposition: form-data; name="$name"$filename\r\n'));
    out.add(utf8.encode('Content-Type: $type\r\n\r\n'));
    out.add(bytes);
    out.add(utf8.encode('\r\n'));
  }

  part('message', utf8.encode(report.message.trim()));
  final email = report.email.trim();
  if (email.isNotEmpty) part('email', utf8.encode(email));
  part('meta', utf8.encode(jsonEncode(report.meta.toJson())), type: 'application/json');
  final screenshot = report.screenshot;
  if (screenshot != null) part('screenshot', screenshot, file: 'screenshot.png', type: 'image/png');
  final log = report.log;
  if (log != null && log.isNotEmpty) part('log', utf8.encode(log), file: 'nearspan.log');
  out.add(utf8.encode('--$boundary--\r\n'));
  return out.takeBytes();
}

/// What identifies this computer and its user in a log: names and folders
/// that [scrubLog] replaces.
class LogPrivacy {
  const LogPrivacy({this.computer = const [], this.users = const [], this.folders = const []});

  /// The names of this computer and user as the system and the relay know
  /// them; [deviceName] is the device's name in the private network.
  factory LogPrivacy.ofThisDevice({String deviceName = ''}) {
    final env = Platform.environment;
    String host = '';
    try {
      host = Platform.localHostname;
    } on Object {
      // No name to hide.
    }
    return LogPrivacy(
      computer: [host, ?env['COMPUTERNAME'], ?env['USERDOMAIN'], deviceName],
      users: [?env['USERNAME'], ?env['USER'], ?env['LOGNAME']],
      folders: [?env['USERPROFILE'], ?env['HOME'], ?env['LOCALAPPDATA'], ?env['APPDATA']],
    );
  }

  final List<String> computer;
  final List<String> users;
  final List<String> folders;
}

// A user's folder name may hold spaces ("Ivan Petrov"): up to the next
// separator.
final _usersFolder = RegExp(
  r'([A-Za-z]:[\\/]+(?:Users|Documents and Settings)[\\/]+)[^\\/"<>|:;,\r\n]+',
  caseSensitive: false,
);
final _homeFolder = RegExp(r'(/(?:home|Users)/)[^/"<>|:;,\r\n]+');
// A link's host and path: a server of the person's own names them, a
// subscription's path holds its token. Loopback and the studio's own hosts
// stay.
final _urlHostPath = RegExp(r'([A-Za-z][A-Za-z0-9+.-]*://(?:<secret>@)?)([^/\s"<>?#]+)(/[^\s"<>?#]*)?');
// host:port outside a link (a dial, a handshake); not a source file and
// its line in a crash's stack (service.go:120).
final _hostPort = RegExp(
  r'(?<![\w.-])((?:[A-Za-z0-9-]+\.)+(?!(?:go|dart|cc|cpp|c|h|swift|kt|java|log|txt|json|yaml|yml|rs|s|js|ts|py)\b)'
  r'[A-Za-z]{2,63})(:\d{1,5})\b',
);
final _authHeader = RegExp(r'\b(Basic|Bearer)\s+[A-Za-z0-9+/=._~-]{6,}');
final _tailscaleKey = RegExp(r'\btskey-[A-Za-z0-9-]+');
final _urlSecret = RegExp(r'([A-Za-z][A-Za-z0-9+.-]*://)[^/@\s"<>]+@');
final _urlQuery = RegExp(r'(https?://[^\s?#"<>]+)\?[^\s#"<>]*');
final _email = RegExp(r'[\w.+-]+@[\w-]+(?:\.[\w-]+)+');
final _mac = RegExp(r'(?<![0-9A-Fa-f:-])(?:[0-9A-Fa-f]{2}[:-]){5}[0-9A-Fa-f]{2}(?![0-9A-Fa-f:-])');
final _uuid = RegExp(
  r'(?<![0-9A-Fa-f])[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}(?![0-9A-Fa-f])',
);
final _ipv4 = RegExp(r'(?<![\d.])(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})(?![\d.]*\d)');
// Also right after a colon ("dst:2001:db8::5"): what is not an address
// stays (the parse below).
final _ipv6 = RegExp(r'(?<![\w.])(?:[0-9A-Fa-f]{0,4}:){2,7}[0-9A-Fa-f]{0,4}(?:%[\w.-]+)?(?![\w:])');

/// Hosts a log may name: this computer and the studio's own services.
bool _keptHost(String host) {
  final h = host.toLowerCase().replaceAll(RegExp(r':\d+$'), '');
  return h == 'localhost' ||
      h.startsWith('127.') ||
      h.startsWith('[::1]') ||
      h == 'proanima.net' ||
      h.endsWith('.proanima.net') ||
      // An address: the address rules below decide.
      RegExp(r'^[\d.]+$').hasMatch(h) ||
      h.startsWith('[');
}
final _wgKey = RegExp(r'(?<![A-Za-z0-9+/=])[A-Za-z0-9+/]{42,43}=(?![A-Za-z0-9+/=])');
final _token = RegExp(r'(?<![A-Za-z0-9_-])[A-Za-z0-9_-]{32,}(?![A-Za-z0-9_-])');

/// The log with what names the person and their computer taken out
/// (`fb-meta`): the user's folder, the computer and user names, addresses
/// (IP, MAC, mail) and what looks like a secret (the user part of a link,
/// query strings, ids, keys and tokens). Loopback addresses stay: they say
/// how the app talks to its own core. At most [feedbackMaxLogBytes], the
/// newest lines kept.
String scrubLog(String log, LogPrivacy privacy) {
  var text = log;
  String replaceAll(String text, String what, String by) =>
      text.replaceAll(RegExp(RegExp.escape(what), caseSensitive: false), by);
  // Folders first: a folder holds the user's name.
  final folders = {
    for (final f in privacy.folders)
      if (f.trim().length > 3) ...[f.trim(), f.trim().replaceAll(r'\', '/'), f.trim().replaceAll('/', r'\')],
  }.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final f in folders) {
    text = replaceAll(text, f, '<home>');
  }
  text = text
      .replaceAllMapped(_usersFolder, (m) => '${m[1]}<user>')
      .replaceAllMapped(_homeFolder, (m) => '${m[1]}<user>')
      .replaceAllMapped(_urlSecret, (m) => '${m[1]}<secret>@')
      .replaceAllMapped(_urlQuery, (m) => '${m[1]}?<query>')
      .replaceAllMapped(_urlHostPath, (m) {
        if (_keptHost(m[2]!)) return m[0]!;
        final path = m[3] ?? '';
        return '${m[1]}<host>${path.isEmpty || path == '/' ? path : '/<path>'}';
      })
      .replaceAllMapped(_hostPort, (m) => _keptHost(m[1]!) ? m[0]! : '<host>${m[2]}')
      .replaceAllMapped(_authHeader, (m) => '${m[1]} <secret>')
      .replaceAll(_tailscaleKey, '<secret>')
      .replaceAll(_email, '<email>')
      .replaceAll(_mac, '<mac>')
      .replaceAll(_uuid, '<id>')
      .replaceAllMapped(_ipv4, (m) {
        final octets = [for (var i = 1; i <= 4; i++) int.parse(m[i]!)];
        if (octets.any((o) => o > 255)) return m[0]!;
        if (octets[0] == 127 || octets.every((o) => o == 0)) return m[0]!;
        return '<ip>';
      })
      .replaceAllMapped(_ipv6, (m) {
        final candidate = m[0]!;
        final address = InternetAddress.tryParse(candidate.split('%').first);
        if (address == null || address.type != InternetAddressType.IPv6) return candidate;
        if (address.isLoopback || address.address == '::') return candidate;
        return '<ip>';
      })
      .replaceAll(_wgKey, '<key>')
      .replaceAllMapped(_token, (m) {
        final t = m[0]!;
        return t.contains(RegExp(r'\d')) && t.contains(RegExp(r'[A-Za-z]')) ? '<secret>' : t;
      });
  // Names last, whole words only ("PC" must not eat "PCI"), the longest
  // first: "anna-laptop" is the computer, not the user "anna" and a suffix.
  final names = <String, String>{
    for (final n in privacy.computer)
      if (n.trim().length >= 2) n.trim().toLowerCase(): '<computer>',
    for (final n in privacy.users)
      if (n.trim().length >= 2) n.trim().toLowerCase(): '<user>',
  };
  for (final n in names.keys.toList()..sort((a, b) => b.length.compareTo(a.length))) {
    text = text.replaceAll(
      RegExp('(?<![\\p{L}\\p{N}_-])${RegExp.escape(n)}(?![\\p{L}\\p{N}_-])', caseSensitive: false, unicode: true),
      names[n]!,
    );
  }
  return _tail(text, feedbackMaxLogBytes);
}

/// The last whole lines of [text] that fit in [maxBytes] of UTF-8.
String _tail(String text, int maxBytes) {
  if (utf8.encode(text).length <= maxBytes) return text;
  final lines = text.split('\n');
  final kept = <String>[];
  var size = 0;
  for (final line in lines.reversed) {
    final n = utf8.encode(line).length + 1;
    if (size + n > maxBytes) break;
    kept.add(line);
    size += n;
  }
  return kept.reversed.join('\n');
}
