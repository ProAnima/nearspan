import 'dart:io';

import 'package:flutter/foundation.dart';

import 'models.dart';

/// Overrides [appRulesWork] in tests.
@visibleForTesting
bool? debugAppRules;

/// Whether this system's core matches app rules: programs on Windows,
/// packages on Android. On Linux, macOS and iOS an app rule matches nothing
/// (core/configgen), so typed apps are not taken there.
bool get appRulesWork => debugAppRules ?? (Platform.isWindows || Platform.isAndroid);

/// Result of reading whatever the user typed into the smart exception field.
class DetectedRule {
  const DetectedRule(this.kind, this.value);
  final RuleKind kind;

  /// What the core gets: a domain in ASCII (an international name in
  /// punycode), an IP or CIDR, an app's name.
  final String value;

  /// What the user reads: an international domain in its own script.
  String get shown => kind == RuleKind.domain ? unicodeDomain(value) : value;
}

final _ipv4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})(/(\d{1,2}))?$');
final _ipv6 = RegExp(r'^[0-9a-fA-F:.]+(/\d{1,3})?$');
final _exe = RegExp(r'^[\w .+-]{1,250}$');
final _prefixShaped = RegExp(r'^[0-9a-fA-F:.]+/\d+$');
const _zones = {
  'com',
  'org',
  'net',
  'ru',
  'su',
  'io',
  'app',
  'me',
  'dev',
  'info',
  'biz',
  'co',
  'uk',
  'de',
  'tv',
  'pro',
  'by',
  'kz',
  'ua',
};

/// Detects a site, IP/subnet or app from free text (requirement T4):
/// a pasted link (with or without its scheme) becomes its domain or address,
/// "www.", "*." and a port are dropped, an international name becomes
/// punycode, an IP or CIDR stays as is, a Windows executable or Android
/// package becomes an app rule. Domains are read the way the set editor
/// reads them ([normalizeDomain]), except that a single rule is never a
/// whole zone: the core takes a domain of two labels at least.
/// Returns null when nothing sensible can be made of the input, and for an
/// app when [apps] is false.
DetectedRule? detectRule(String input, {bool apps = true}) {
  final d = _detectRule(input);
  return d == null || (!apps && d.kind == RuleKind.app) ? null : d;
}

DetectedRule? _detectRule(String input) {
  final v = input.trim();
  if (v.isEmpty) return null;

  final ip = plainIp(v);
  if (ip != null) return DetectedRule(RuleKind.ip, ip);

  final lower = v.toLowerCase();
  // A program; "example.com/setup.exe" is a link and is read as one below.
  if (lower.endsWith('.exe') && !v.contains('/')) {
    return _exe.hasMatch(v) && !v.contains(r'\') ? DetectedRule(RuleKind.app, v) : null;
  }
  // Android packages are domains reversed: they start with a zone
  // (com.example.bank) and end with something that is not one, whereas a
  // site ends with its zone (www.example.org).
  final parts = lower.split('.');
  if (parts.length >= 3 &&
      _zones.contains(parts.first) &&
      !_zones.contains(parts.last) &&
      RegExp(r'^[a-z][a-z0-9_]*(\.[a-z][a-z0-9_]*)+$').hasMatch(lower)) {
    return DetectedRule(RuleKind.app, lower);
  }

  // An address with a prefix that is out of range ("10.0.0.0/40") is not
  // an address and its path.
  if (_prefixShaped.hasMatch(v)) return null;
  // A link to an address ("http://192.0.2.1:8080/x") is that address.
  final host = hostOf(v);
  if (host != v) {
    final hostIp = plainIp(host);
    if (hostIp != null) return DetectedRule(RuleKind.ip, hostIp);
  }
  final domain = normalizeDomain(v);
  return domain == null ? null : DetectedRule(RuleKind.domain, domain);
}

/// An IP address or CIDR written as one, or null; nothing around it (no
/// link, no port, no brackets). The core validates it precisely.
String? plainIp(String raw) {
  final v = raw.trim();
  final ip = _ipv4.firstMatch(v);
  if (ip != null) {
    final octetsOk = [1, 2, 3, 4].every((i) => int.parse(ip.group(i)!) <= 255);
    final maskOk = ip.group(6) == null || int.parse(ip.group(6)!) <= 32;
    return octetsOk && maskOk ? v : null;
  }
  // IPv6 address or prefix.
  if (_ipv6.hasMatch(v) && ':'.allMatches(v).length >= 2) return v;
  return null;
}

final _port = RegExp(r':(\d{1,5})$');

/// The host part of what was pasted, as the core cuts it
/// (contract.NormalizeSetDomain): no scheme, user, port, path, query or
/// fragment. "*." and dots around it are kept.
String hostOf(String raw) {
  var s = raw.trim();
  final scheme = s.indexOf('://');
  if (scheme >= 0) s = s.substring(scheme + 3);
  final cut = s.indexOf(RegExp(r'[/?#]'));
  if (cut >= 0) s = s.substring(0, cut);
  final at = s.lastIndexOf('@');
  if (at >= 0) s = s.substring(at + 1);
  final port = _port.firstMatch(s);
  if (port != null && !s.substring(0, port.start).contains(':') && int.parse(port.group(1)!) <= 65535) {
    s = s.substring(0, port.start);
  }
  return s;
}

final _asciiLabel = RegExp(r'^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$');
final _asciiZone = RegExp(r'^([a-z]{2,63}|xn--[a-z0-9-]{1,59})$');
final _uniLabel = RegExp(r'^[\p{L}\p{N}]([\p{L}\p{N}\p{M}-]*[\p{L}\p{N}\p{M}])?$', unicode: true);

/// A domain as the core reads it (contract.NormalizeSetDomain), in ASCII:
/// a pasted link becomes its host, "*.", outer dots and "www." go, upper
/// case becomes lower, a name in another script becomes punycode
/// ("почта.рф" -> "xn--80a1acny.xn--p1ai"). Null when the text is no domain.
///
/// A single label is a whole top-level zone. It is taken only with
/// [zone] (a set) and only when written as one, ".telegram" or
/// "*.telegram": a bare word ("Telegram") is far more often an app's name
/// typed by mistake.
String? normalizeDomain(String raw, {bool zone = false}) {
  var s = hostOf(raw);
  final markedZone = s.startsWith('.') || s.startsWith('*.');
  if (s.startsWith('*.')) s = s.substring(2);
  s = s.replaceAll(RegExp(r'^\.+|\.+$'), '').toLowerCase();
  if (s.isEmpty || s.length > 253 * 4) return null;
  final labels = <String>[];
  for (final label in s.split('.')) {
    if (_asciiLabel.hasMatch(label)) {
      labels.add(label);
    } else if (_uniLabel.hasMatch(label) && label.runes.any((r) => r >= 0x80)) {
      final encoded = 'xn--${punycodeEncode(label)}';
      if (encoded.length > 63) return null;
      labels.add(encoded);
    } else {
      return null;
    }
  }
  if (labels.length > 2 && labels.first == 'www') labels.removeAt(0);
  final ascii = labels.join('.');
  if (ascii.length > 253 || !_asciiZone.hasMatch(labels.last)) return null;
  if (labels.length == 1 && !(zone && markedZone)) return null;
  return ascii;
}

/// [ascii] with every punycode label ("xn--…") in its own script, for
/// showing; a label that does not decode stays as it is.
String unicodeDomain(String ascii) => ascii
    .split('.')
    .map((label) {
      if (!label.startsWith('xn--')) return label;
      return punycodeDecode(label.substring(4)) ?? label;
    })
    .join('.');

// Punycode (RFC 3492), the encoding of international domain labels.
const _base = 36, _tMin = 1, _tMax = 26, _skew = 38, _damp = 700, _initialBias = 72, _initialN = 128;

int _adapt(int delta, int points, bool first) {
  var d = first ? delta ~/ _damp : delta ~/ 2;
  d += d ~/ points;
  var k = 0;
  while (d > ((_base - _tMin) * _tMax) ~/ 2) {
    d ~/= _base - _tMin;
    k += _base;
  }
  return k + ((_base - _tMin + 1) * d) ~/ (d + _skew);
}

String _digit(int d) => String.fromCharCode(d < 26 ? 0x61 + d : 0x30 + d - 26);

/// The punycode of one label (without "xn--").
String punycodeEncode(String label) {
  final input = label.runes.toList();
  final out = StringBuffer();
  for (final c in input) {
    if (c < 0x80) out.writeCharCode(c);
  }
  final basic = out.length;
  var handled = basic;
  if (basic > 0) out.write('-');
  var n = _initialN, delta = 0, bias = _initialBias;
  while (handled < input.length) {
    final m = input.where((c) => c >= n).reduce((a, b) => a < b ? a : b);
    delta += (m - n) * (handled + 1);
    n = m;
    for (final c in input) {
      if (c < n) delta++;
      if (c != n) continue;
      var q = delta;
      for (var k = _base; ; k += _base) {
        final t = k <= bias ? _tMin : (k >= bias + _tMax ? _tMax : k - bias);
        if (q < t) break;
        out.write(_digit(t + (q - t) % (_base - t)));
        q = (q - t) ~/ (_base - t);
      }
      out.write(_digit(q));
      bias = _adapt(delta, handled + 1, handled == basic);
      delta = 0;
      handled++;
    }
    delta++;
    n++;
  }
  return out.toString();
}

/// One label decoded from punycode (without "xn--"), or null when it is
/// not valid punycode.
String? punycodeDecode(String encoded) {
  final dash = encoded.lastIndexOf('-');
  final output = <int>[];
  if (dash > 0) {
    for (final c in encoded.substring(0, dash).codeUnits) {
      if (c >= 0x80) return null;
      output.add(c);
    }
  }
  var n = _initialN, i = 0, bias = _initialBias;
  var pos = dash > 0 ? dash + 1 : 0;
  while (pos < encoded.length) {
    final oldI = i;
    var w = 1;
    for (var k = _base; ; k += _base) {
      if (pos >= encoded.length) return null;
      final c = encoded.codeUnitAt(pos++);
      final digit = c >= 0x30 && c <= 0x39
          ? c - 0x30 + 26
          : c >= 0x61 && c <= 0x7a
          ? c - 0x61
          : c >= 0x41 && c <= 0x5a
          ? c - 0x41
          : -1;
      if (digit < 0) return null;
      i += digit * w;
      final t = k <= bias ? _tMin : (k >= bias + _tMax ? _tMax : k - bias);
      if (digit < t) break;
      w *= _base - t;
      if (i > 0x7fffffff || w > 0x7fffffff) return null;
    }
    bias = _adapt(i - oldI, output.length + 1, oldI == 0);
    n += i ~/ (output.length + 1);
    i %= output.length + 1;
    if (n > 0x10ffff) return null;
    output.insert(i, n);
    i++;
  }
  return String.fromCharCodes(output);
}

/// Everything recognised in a pasted list, plus the pieces that were not.
class DetectedRules {
  const DetectedRules(this.rules, [this.unknown = const []]);
  final List<DetectedRule> rules;

  /// The pieces that are none of these, as typed, in order.
  final List<String> unknown;

  int get skipped => unknown.length;
}

/// Reads a whole list (requirement T4): entries separated by new lines,
/// commas, semicolons or spaces. "My App.exe" keeps its space. Duplicates
/// are dropped, order is kept. Apps count as unknown when [apps] is false.
DetectedRules detectRules(String input, {bool apps = true}) {
  final pieces = <String>[];
  for (final chunk in input.split(RegExp(r'[\n\r,;]+'))) {
    final c = chunk.trim();
    if (c.isEmpty) continue;
    final words = c.split(RegExp(r'\s+'));
    // "My App.exe": only the last word has a dot, so it is one app name.
    if (c.toLowerCase().endsWith('.exe') && words.sublist(0, words.length - 1).every((w) => !w.contains('.'))) {
      pieces.add(c);
    } else {
      pieces.addAll(c.split(RegExp(r'\s+')).where((p) => p.isNotEmpty));
    }
  }
  final seen = <String>{};
  final rules = <DetectedRule>[];
  final unknown = <String>[];
  for (final p in pieces) {
    final d = detectRule(p, apps: apps);
    if (d == null) {
      if (!unknown.contains(p)) unknown.add(p);
    } else if (seen.add('${d.kind.name}:${d.value}')) {
      rules.add(d);
    }
  }
  return DetectedRules(rules, unknown);
}
