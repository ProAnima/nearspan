import 'models.dart';

/// Result of reading whatever the user typed into the smart exception field.
class DetectedRule {
  const DetectedRule(this.kind, this.value);
  final RuleKind kind;
  final String value;
}

final _ipv4 = RegExp(r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})(/(\d{1,2}))?$');
final _ipv6 = RegExp(r'^[0-9a-fA-F:.]+(/\d{1,3})?$');
final _label = RegExp(r'^[a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?$');
final _exe = RegExp(r'^[\w .+-]{1,250}$');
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
/// a pasted link becomes its domain, "www." is dropped, an IP or CIDR stays
/// as is, a Windows executable or Android package becomes an app rule.
/// Returns null when nothing sensible can be made of the input.
DetectedRule? detectRule(String input) {
  var v = input.trim();
  if (v.isEmpty) return null;

  final lower = v.toLowerCase();
  if (lower.startsWith('http://') || lower.startsWith('https://')) {
    final host = Uri.tryParse(v)?.host ?? '';
    return _domain(host);
  }

  final ip = _ipv4.firstMatch(v);
  if (ip != null) {
    final octetsOk = [1, 2, 3, 4].every((i) => int.parse(ip.group(i)!) <= 255);
    final maskOk = ip.group(6) == null || int.parse(ip.group(6)!) <= 32;
    return octetsOk && maskOk ? DetectedRule(RuleKind.ip, v) : null;
  }
  if (_ipv6.hasMatch(v) && ':'.allMatches(v).length >= 2) {
    // IPv6 address or prefix; the core validates it precisely.
    return DetectedRule(RuleKind.ip, v);
  }

  if (lower.endsWith('.exe')) {
    return _exe.hasMatch(v) && !v.contains('/') && !v.contains(r'\') ? DetectedRule(RuleKind.app, v) : null;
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

  return _domain(lower);
}

DetectedRule? _domain(String raw) {
  var d = raw.toLowerCase().trim();
  if (d.startsWith('www.')) d = d.substring(4);
  if (d.endsWith('.')) d = d.substring(0, d.length - 1);
  final labels = d.split('.');
  if (labels.length < 2 || d.length > 253 || !labels.every(_label.hasMatch)) return null;
  return DetectedRule(RuleKind.domain, d);
}

/// Everything recognised in a pasted list, plus how many pieces were not.
class DetectedRules {
  const DetectedRules(this.rules, this.skipped);
  final List<DetectedRule> rules;
  final int skipped;
}

/// Reads a whole list (requirement T4): entries separated by new lines,
/// commas, semicolons or spaces. "My App.exe" keeps its space. Duplicates
/// are dropped, order is kept.
DetectedRules detectRules(String input) {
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
  var skipped = 0;
  for (final p in pieces) {
    final d = detectRule(p);
    if (d == null) {
      skipped++;
    } else if (seen.add('${d.kind.name}:${d.value}')) {
      rules.add(d);
    }
  }
  return DetectedRules(rules, skipped);
}
