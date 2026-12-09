/// What a pasted line says about a proxy: the fields the form fills in.
class PastedProxy {
  const PastedProxy({
    required this.host,
    required this.port,
    this.type,
    this.username = '',
    this.password = '',
    this.name = '',
  });

  /// socks5, http or https; null when the line does not say (a seller's
  /// line has no scheme): the form keeps the type that is chosen.
  final String? type;
  final String host;
  final int port;
  final String username;
  final String password;
  final String name;
}

final _scheme = RegExp(r'^(socks5h?|socks|https?)://', caseSensitive: false);
final _hostName = RegExp(r'^[A-Za-z0-9]([A-Za-z0-9.-]{0,251}[A-Za-z0-9])?$');
final _ipv4 = RegExp(r'^\d{1,3}(\.\d{1,3}){3}$');

/// Reads a proxy as people get it: a URL (socks5://, http://, https://, with
/// or without a login) or a seller's line - host:port:login:password,
/// login:password@host:port, host:port@login:password,
/// login:password:host:port - or just host:port. An IPv6 host comes in
/// brackets ([2001:db8::7]:1080). Returns null for anything else, a bare
/// address included: then the text is the address as typed.
///
/// Nothing here is sent anywhere or kept: the result only fills the form.
PastedProxy? parseProxyLine(String input) {
  final text = input.trim();
  if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
  final scheme = _scheme.firstMatch(text);
  if (scheme != null) return _fromUrl(text.substring(scheme.end), scheme.group(1)!.toLowerCase());
  // No scheme: the address must be found by its shape, and whatever is left
  // is the login and the password, which may hold anything but a space.
  if (text.contains('://')) return null;

  final at = text.lastIndexOf('@');
  if (at >= 0) {
    final left = text.substring(0, at), right = text.substring(at + 1);
    final after = _hostPort(right, dotted: true), before = _hostPort(left, dotted: true);
    if (after != null) return _withLogin(after, left);
    if (before != null) return _withLogin(before, right);
    // Neither side is an address: the "@" is part of the password.
  }
  final parts = _colonParts(text);
  if (parts.length == 2) {
    final alone = _hostPort(text, dotted: true);
    return alone == null ? null : PastedProxy(host: alone.$1, port: alone.$2);
  }
  if (parts.length < 4) return null;
  final first = _hostPort('${parts[0]}:${parts[1]}', dotted: true);
  // login:password:host:port - the address is the last two parts.
  final last = parts.length == 4 ? _hostPort('${parts[2]}:${parts[3]}', dotted: true) : null;
  // Both pairs may look like an address (a login with dots in it and a
  // password of digits): an IP address is the likelier one.
  if (last != null && (first == null || (_isIp(last.$1) && !_isIp(first.$1)))) {
    return _withLogin(last, '${parts[0]}:${parts[1]}');
  }
  // The password is whatever follows, colons and all.
  if (first != null) return _withLogin(first, parts.sublist(2).join(':'));
  return null;
}

/// The text split at its colons, except inside a bracketed IPv6 address
/// ("[2001:db8::7]"), which stays one part. Joined with ":" the parts give
/// the text back.
List<String> _colonParts(String text) {
  final raw = text.split(':');
  final parts = <String>[];
  var i = 0;
  while (i < raw.length) {
    var taken = 1;
    if (raw[i].startsWith('[')) {
      final close = raw.indexWhere((p) => p.endsWith(']'), i + 1);
      if (close > i) {
        final inside = raw.sublist(i, close + 1).join(':');
        if (_isIPv6(inside.substring(1, inside.length - 1))) taken = close + 1 - i;
      }
    }
    parts.add(raw.sublist(i, i + taken).join(':'));
    i += taken;
  }
  return parts;
}

bool _isIp(String host) => _ipv4.hasMatch(host) || _isIPv6(host);

bool _isIPv6(String text) {
  if (!text.contains(':') || !RegExp(r'^[0-9A-Fa-f:.]+$').hasMatch(text)) return false;
  try {
    Uri.parseIPv6Address(text);
    return true;
  } on FormatException {
    return false;
  }
}

/// Whether the core takes [text] as a proxy's address (links.Proxy): a host
/// name or an IP address, an IPv6 one in brackets or without, and nothing
/// else - no port, no scheme, no spaces.
bool isProxyHost(String text) {
  var host = text.trim();
  if (host.startsWith('[') && host.endsWith(']')) host = host.substring(1, host.length - 1);
  return _proxyHost.hasMatch(host) || _isIPv6(host);
}

/// The core's pattern of a host name (links.hostPattern).
final _proxyHost = RegExp(r'^[A-Za-z0-9._-]{1,253}$');

/// The longest login or password the core takes, in bytes of UTF-8: SOCKS5
/// sends each behind one byte of length (links.maxCredential).
const maxProxyCredential = 255;

/// How many characters an edit that turned [before] into [after] put in: the
/// text between what the two share at the start and at the end. Typing puts
/// in one at a time (over a selection too), deleting none; a paste puts in
/// all it holds but for what happens to match the text it replaced.
int insertedLength(String before, String after) {
  final shorter = before.length < after.length ? before.length : after.length;
  var start = 0;
  while (start < shorter && before.codeUnitAt(start) == after.codeUnitAt(start)) {
    start++;
  }
  var end = 0;
  while (end < shorter - start &&
      before.codeUnitAt(before.length - 1 - end) == after.codeUnitAt(after.length - 1 - end)) {
    end++;
  }
  return after.length - start - end;
}

PastedProxy? _fromUrl(String rest, String scheme) {
  var name = '';
  final hash = rest.indexOf('#');
  if (hash >= 0) {
    name = _decoded(rest.substring(hash + 1));
    rest = rest.substring(0, hash);
  }
  if (rest.endsWith('/')) rest = rest.substring(0, rest.length - 1);
  var login = '';
  final at = rest.lastIndexOf('@');
  if (at >= 0) {
    login = rest.substring(0, at);
    rest = rest.substring(at + 1);
  }
  if (rest.contains(RegExp(r'[/?]'))) return null;
  final address = _hostPort(rest, dotted: false);
  if (address == null) return null;
  final colon = login.indexOf(':');
  return PastedProxy(
    type: scheme.startsWith('socks') ? 'socks5' : scheme,
    host: address.$1,
    port: address.$2,
    username: _decoded(colon < 0 ? login : login.substring(0, colon)),
    password: colon < 0 ? '' : _decoded(login.substring(colon + 1)),
    name: name,
  );
}

PastedProxy? _withLogin((String, int) address, String login) {
  final colon = login.indexOf(':');
  if (colon <= 0) return null;
  return PastedProxy(
    host: address.$1,
    port: address.$2,
    username: login.substring(0, colon),
    password: login.substring(colon + 1),
  );
}

/// A host and a port. [dotted]: the host of a line with no scheme must look
/// like one - an IP address (an IPv6 one in brackets) or a name with a dot -
/// or a login would pass for an address.
(String, int)? _hostPort(String text, {required bool dotted}) {
  final String host, portText;
  if (text.startsWith('[')) {
    final end = text.indexOf(']:');
    if (end < 0) return null;
    host = text.substring(1, end);
    portText = text.substring(end + 2);
    if (!_isIPv6(host)) return null;
  } else {
    final colon = text.lastIndexOf(':');
    if (colon <= 0) return null;
    host = text.substring(0, colon);
    portText = text.substring(colon + 1);
    if (!_hostName.hasMatch(host)) return null;
    if (dotted && !_ipv4.hasMatch(host) && (!host.contains('.') || RegExp(r'^[0-9.]+$').hasMatch(host))) return null;
  }
  if (!RegExp(r'^\d{1,5}$').hasMatch(portText)) return null;
  final port = int.parse(portText);
  return port >= 1 && port <= 65535 ? (host, port) : null;
}

/// Percent-decoding of a URL's part; text that is not encoded properly is
/// taken as it stands.
String _decoded(String text) {
  try {
    return Uri.decodeComponent(text);
  } on ArgumentError {
    return text;
  } on FormatException {
    return text;
  }
}
