import 'models.dart';

/// What a person typed or pasted to connect to a relay: a connection key
/// alone, a key with its server ("ABCD-EFGH@relay.example.com"), or a link
/// that carries both ("nearspan://enroll?server=relay.example.com&code=ABCD-EFGH&via=203.0.113.7:443",
/// "https://relay.example.com/?code=ABCD-EFGH").
///
/// [server] is the address as the core takes it ([normalizeServer]), empty
/// when the text names none or names one the core would refuse; [via] are a
/// link's ingress addresses ([ingressAddresses]), the ways to the relay where
/// its own address is blocked.
typedef EnrollInput = ({String code, String server, List<String> via});

EnrollInput parseEnrollInput(String raw) {
  final input = raw.trim();
  if (input.contains('://')) {
    final uri = Uri.tryParse(input);
    // A pasted link with a broken %-escape: read it as plain text below.
    if (uri != null && _queryReadable(uri)) {
      final fragment = _fragmentAll(uri.fragment);
      final code = uri.queryParameters['code'] ?? fragment['code']?.first ?? '';
      var server = normalizeServer(uri.queryParameters['server'] ?? fragment['server']?.first ?? '') ?? '';
      if (server.isEmpty && (uri.scheme == 'http' || uri.scheme == 'https') && uri.host.isNotEmpty) {
        server = normalizeServer('${uri.scheme}://${uri.authority}') ?? '';
      }
      final via = [...?uri.queryParametersAll['via'], ...?fragment['via']];
      return (code: _code(code), server: server, via: ingressAddresses(via));
    }
  }
  final at = input.lastIndexOf('@');
  if (at > 0 && at < input.length - 1) {
    final server = normalizeServer(input.substring(at + 1)) ?? '';
    return (code: _code(input.substring(0, at)), server: server, via: const <String>[]);
  }
  return (code: _code(input), server: '', via: const <String>[]);
}

/// Whether the link's query and fragment decode: Uri throws on a bad
/// %-escape only when they are read.
bool _queryReadable(Uri uri) {
  try {
    uri.queryParametersAll;
    _fragmentAll(uri.fragment);
    return true;
  } on FormatException {
    return false;
  } on ArgumentError {
    return false;
  }
}

/// True when [input] names both a server and a key (a link or "KEY@host"):
/// pasted into either field, it fills both.
bool carriesBoth(EnrollInput input) => input.code.isNotEmpty && input.server.isNotEmpty;

/// The longest link the app reads when the system opens it with one.
const maxEnrollLinkLength = 8192;

final _codeShape = RegExp(r'^[A-Z0-9-]{1,64}$');

/// A link the system opened the app with ("nearspan://enroll?server=...&code=...",
/// from a relay's panel): the server, the key and the via addresses, or
/// null when it is not such a link. It comes from outside and is read
/// strictly: only the nearspan scheme and the enroll host, exactly one
/// server the core takes ([normalizeServer]) and one key of letters, digits
/// and hyphens; other parameters are ignored, and via addresses the core
/// would refuse are dropped ([ingressAddresses]).
EnrollInput? parseEnrollLink(String raw) {
  final s = raw.trim();
  if (s.isEmpty || s.length > maxEnrollLinkLength) return null;
  final uri = Uri.tryParse(s);
  if (uri == null ||
      uri.scheme.toLowerCase() != 'nearspan' ||
      uri.host.toLowerCase() != 'enroll' ||
      uri.userInfo.isNotEmpty ||
      uri.hasPort ||
      (uri.path.isNotEmpty && uri.path != '/') ||
      uri.hasFragment) {
    return null;
  }
  final Map<String, List<String>> params;
  try {
    params = uri.queryParametersAll;
  } on FormatException {
    return null;
  }
  final servers = params['server'] ?? const <String>[];
  final codes = params['code'] ?? const <String>[];
  if (servers.length != 1 || codes.length != 1) return null;
  final server = normalizeServer(servers.single);
  final code = _code(codes.single);
  if (server == null || !_codeShape.hasMatch(code)) return null;
  return (code: code, server: server, via: ingressAddresses(params['via'] ?? const <String>[]));
}

/// A relay's link in its https form: the relay's own address with the key
/// after it, in the query or in the fragment
/// ("https://relay.example.com/?code=ABCD-EFGH",
/// "https://relay.example.com:8443/#code=ABCD-EFGH"), optionally with via
/// addresses. Text like this is copied all day (a shop's promo code, a
/// sign-in callback's ?code=...&state=...), so it is read as strictly as
/// [parseEnrollLink]: no login, no path, no parameter other than code and
/// via, exactly one key written the way the relay issues it (capital
/// letters, digits, hyphens), and a server the core takes. Null otherwise.
EnrollInput? parseEnrollHttpsLink(String raw) {
  final s = raw.trim();
  if (s.isEmpty || s.length > maxEnrollLinkLength) return null;
  final uri = Uri.tryParse(s);
  if (uri == null ||
      uri.scheme.toLowerCase() != 'https' ||
      uri.userInfo.isNotEmpty ||
      (uri.path.isNotEmpty && uri.path != '/') ||
      // The key is in the query or in the fragment, never in both.
      uri.hasQuery == uri.hasFragment) {
    return null;
  }
  final Map<String, List<String>> params;
  try {
    params = Uri(query: uri.hasQuery ? uri.query : uri.fragment).queryParametersAll;
  } on FormatException {
    return null;
  } on ArgumentError {
    return null;
  }
  if (params.keys.any((k) => k != 'code' && k != 'via')) return null;
  final codes = params['code'] ?? const <String>[];
  if (codes.length != 1 || !_codeShape.hasMatch(codes.single)) return null;
  final server = normalizeServer('https://${uri.authority}');
  if (server == null) return null;
  return (code: codes.single, server: server, via: ingressAddresses(params['via'] ?? const <String>[]));
}

/// A relay's address roughly as the core takes it: https:// added to a bare
/// host, no trailing slash. For showing an address only; whether the core
/// takes it is [normalizeServer].
String serverAddress(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return '';
  if (!s.contains('://')) s = 'https://$s';
  while (s.endsWith('/')) {
    s = s.substring(0, s.length - 1);
  }
  return s;
}

/// A relay's address as the relay itself shows it: the host, with :port
/// only when the port is not 443 ("relay.example.com",
/// "relay.example.com:8443"). Plain http (a relay on this computer, for
/// development) keeps its scheme, so the address still works when typed.
String serverHost(String address) {
  final base = serverAddress(address);
  final uri = Uri.tryParse(base);
  if (uri == null || uri.host.isEmpty) return address.trim();
  final host = uri.host.contains(':') ? '[${uri.host}]' : uri.host;
  final port = uri.hasPort ? uri.port : (uri.scheme == 'http' ? 80 : 443);
  final hostPort = port == 443 ? host : '$host:$port';
  return uri.scheme == 'https' ? hostPort : '${uri.scheme}://$hostPort';
}

/// A relay's server address as the core takes it (core/panel NormalizeBase,
/// the same rule): a host with an optional port, with or without https://
/// in front and slashes at the end, nothing else; plain http only on
/// loopback. The host is a dotted name, an IP address or localhost
/// ([validHost]). Returns scheme://host[:port] lower-cased, or null when the
/// core would refuse the address. The examples both sides are tested on are
/// in core/contract/testdata/addresses.json.
String? normalizeServer(String raw) {
  var s = raw.trim();
  if (s.isEmpty) return null;
  var scheme = 'https';
  final i = s.indexOf('://');
  if (i >= 0) {
    scheme = s.substring(0, i).toLowerCase();
    s = s.substring(i + 3);
  }
  if (scheme != 'https' && scheme != 'http') return null;
  while (s.endsWith('/')) {
    s = s.substring(0, s.length - 1);
  }
  var host = s;
  var port = '';
  if (s.startsWith('[') && s.endsWith(']')) {
    host = s.substring(1, s.length - 1);
  } else if (s.contains(':')) {
    final split = _splitHostPort(s);
    if (split == null || !_validPort(split.port)) return null;
    (host, port) = (split.host, split.port);
  }
  host = host.toLowerCase();
  if (!validHost(host)) return null;
  if (scheme == 'http' && !_loopback(host)) return null;
  return '$scheme://${_joinHostPort(host, port)}';
}

/// An ingress address as the core takes it (core/contract NormalizeIngress,
/// the same rule): "host:port" or "[IPv6]:port" with a host [validHost]
/// takes, returned lower-cased; null otherwise. A one-word host
/// ("ingress:443") is not one.
String? normalizeIngress(String raw) {
  final split = _splitHostPort(raw.trim());
  if (split == null || !_validPort(split.port)) return null;
  final host = split.host.toLowerCase();
  if (!validHost(host)) return null;
  return _joinHostPort(host, split.port);
}

/// The ingress addresses of a link the core takes ([normalizeIngress]),
/// without repeats, at most 8 (what the core accepts).
List<String> ingressAddresses(Iterable<String> raw) {
  final out = <String>[];
  for (final v in raw) {
    final s = normalizeIngress(v);
    if (s == null || out.contains(s)) continue;
    out.add(s);
    if (out.length == 8) break;
  }
  return out;
}

/// The core's host rule (core/contract ValidHost): an IP address without a
/// zone, "localhost", or a dotted name of letters, digits and hyphens.
bool validHost(String h) => _parseAddr(h) != null || h == 'localhost' || _validDomain(h);

final _domainLabel = RegExp(r'^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$');

bool _validDomain(String d) {
  if (d.isEmpty || d.length > 253 || d.endsWith('.')) return false;
  final labels = d.toLowerCase().split('.');
  return labels.length >= 2 && labels.every(_domainLabel.hasMatch);
}

final _portShape = RegExp(r'^[1-9][0-9]{0,4}$');

/// A decimal TCP port 1-65535 written the plain way (no sign, no leading
/// zero), as the core's ValidPort.
bool _validPort(String p) => _portShape.hasMatch(p) && int.parse(p) <= 65535;

/// Go's net.SplitHostPort: "host:port" or "[host]:port"; the port may be
/// empty, the host is not checked.
({String host, String port})? _splitHostPort(String s) {
  final i = s.lastIndexOf(':');
  if (i < 0) return null;
  String host;
  var j = 0, k = 0;
  if (s.startsWith('[')) {
    final end = s.indexOf(']');
    if (end < 0 || end + 1 != i) return null;
    host = s.substring(1, end);
    j = 1;
    k = end + 1;
  } else {
    host = s.substring(0, i);
    if (host.contains(':')) return null;
  }
  if (s.substring(j).contains('[') || s.substring(k).contains(']')) return null;
  return (host: host, port: s.substring(i + 1));
}

/// Go's net.JoinHostPort, with an empty port meaning none.
String _joinHostPort(String host, String port) {
  final h = host.contains(':') ? '[$host]' : host;
  return port.isEmpty ? h : '$h:$port';
}

bool _loopback(String host) {
  if (host == 'localhost') return true;
  final a = _parseAddr(host);
  if (a == null) return false;
  if (a.length == 4) return a[0] == 127;
  final mapped = a.sublist(0, 10).every((b) => b == 0) && a[10] == 0xff && a[11] == 0xff;
  if (mapped) return a[12] == 127;
  return a.sublist(0, 15).every((b) => b == 0) && a[15] == 1;
}

/// Go's netip.ParseAddr without zones: 4 bytes of an IPv4 address or 16 of
/// an IPv6 one, null when [s] is neither (or has a zone).
List<int>? _parseAddr(String s) {
  for (var i = 0; i < s.length; i++) {
    switch (s[i]) {
      case '.':
        return _parseIPv4(s);
      case ':':
        return _parseIPv6(s);
      case '%':
        return null;
    }
  }
  return null;
}

/// Four decimal fields 0-255, none with a leading zero.
List<int>? _parseIPv4(String s) {
  final fields = s.split('.');
  if (fields.length != 4) return null;
  final out = <int>[];
  for (final f in fields) {
    if (f.isEmpty || f.length > 3 || (f.length > 1 && f[0] == '0')) return null;
    if (!f.codeUnits.every((c) => c >= 0x30 && c <= 0x39)) return null;
    final v = int.parse(f);
    if (v > 255) return null;
    out.add(v);
  }
  return out;
}

int _hex(int c) {
  if (c >= 0x30 && c <= 0x39) return c - 0x30;
  if (c >= 0x61 && c <= 0x66) return c - 0x61 + 10;
  if (c >= 0x41 && c <= 0x46) return c - 0x41 + 10;
  return -1;
}

/// The IPv6 parser of Go's netip, step by step: groups of 1-4 hex digits,
/// one "::" at most, an embedded IPv4 address only in place of the last two
/// groups; a zone is refused.
List<int>? _parseIPv6(String input) {
  if (input.contains('%')) return null;
  var s = input;
  final ip = List<int>.filled(16, 0);
  var ellipsis = -1;
  if (s.length >= 2 && s[0] == ':' && s[1] == ':') {
    ellipsis = 0;
    s = s.substring(2);
    if (s.isEmpty) return ip;
  }
  var i = 0;
  while (i < 16) {
    var off = 0;
    var acc = 0;
    for (; off < s.length; off++) {
      final d = _hex(s.codeUnitAt(off));
      if (d < 0) break;
      acc = (acc << 4) + d;
      if (off > 3 || acc > 0xffff) return null;
    }
    if (off == 0) return null;
    if (off < s.length && s[off] == '.') {
      if (ellipsis < 0 && i != 12) return null;
      if (i + 4 > 16) return null;
      final v4 = _parseIPv4(s);
      if (v4 == null) return null;
      ip.setRange(i, i + 4, v4);
      s = '';
      i += 4;
      break;
    }
    ip[i] = acc >> 8;
    ip[i + 1] = acc & 0xff;
    i += 2;
    s = s.substring(off);
    if (s.isEmpty) break;
    if (s[0] != ':' || s.length == 1) return null;
    s = s.substring(1);
    if (s[0] == ':') {
      if (ellipsis >= 0) return null;
      ellipsis = i;
      s = s.substring(1);
      if (s.isEmpty) break;
    }
  }
  if (s.isNotEmpty) return null;
  if (i < 16) {
    if (ellipsis < 0) return null;
    final n = 16 - i;
    for (var j = i - 1; j >= ellipsis; j--) {
      ip[j + n] = ip[j];
    }
    ip.fillRange(ellipsis, ellipsis + n, 0);
  } else if (ellipsis >= 0) {
    return null;
  }
  return ip;
}

/// The link that fills in both fields on another device, built the way the
/// relay builds it: values URL-encoded, ':' left as is.
String enrollLink(String server, String code, [List<String> via = const []]) {
  String enc(String v) => Uri.encodeQueryComponent(v).replaceAll('%3A', ':');
  return 'nearspan://enroll?server=${enc(server)}&code=${enc(code)}${via.map((v) => '&via=${enc(v)}').join()}';
}

/// What "Add device" shows: the relay's server address, the key and the
/// link. A relay that sends no server or link (an older one) gets them from
/// the address this device enrolled with ([panelBase]).
({String server, String code, String link}) newDeviceShare(EnrollCode code, String panelBase) {
  final server = code.server.isNotEmpty ? code.server : serverHost(panelBase);
  final link = code.link.isNotEmpty ? code.link : enrollLink(server, code.code);
  return (server: server, code: code.code, link: link);
}

Map<String, List<String>> _fragmentAll(String fragment) {
  try {
    return Uri(query: fragment).queryParametersAll;
  } on FormatException {
    return const {};
  }
}

String _code(String s) => s.trim().toUpperCase();
