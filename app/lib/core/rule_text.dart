/// Reads the routing rule the core reports for a connection of the
/// activity log (core/traffic/log.go: sing-box's rule.String(), sometimes
/// followed by " => " and the action), so the log can say it in words.
///
/// Only the shapes the app's own configuration produces are understood:
/// `domain`, `domain_suffix`, `domain_keyword`, `ip_cidr`, `process_name`,
/// `package_name`, `rule_set` and `ip_is_private`, with the actions
/// `route(<outbound>)` and `reject`. Anything else (an inverted or a
/// logical rule, another item, another action) gives null, and the log
/// shows the raw text. The text is data from the core: it is only split,
/// never evaluated.
library;

/// What a rule matched and where it sent the traffic.
class RuleSummary {
  const RuleSummary({
    required this.values,
    required this.truncated,
    required this.ruleSet,
    required this.privateRange,
    required this.outbound,
    required this.block,
  });

  /// The domains, addresses, apps or set names the rule names, in order.
  final List<String> values;

  /// The core cut the list short ("[a b c...]").
  final bool truncated;

  /// The values are names of rule sets.
  final bool ruleSet;

  /// The rule is the core's own "private addresses go direct" rule.
  final bool privateRange;

  /// The outbound the rule routes to (`direct`, `proxy`, `mesh`, a route or
  /// a group tag); empty with [block], or when the text named no action.
  final String outbound;

  /// The rule rejects the traffic.
  final bool block;
}

const _known = {
  'domain',
  'domain_suffix',
  'domain_keyword',
  'ip_cidr',
  'process_name',
  'package_name',
  'rule_set',
};

final _item = RegExp(r'^([a-z_]+)(?:=(\[[^\]]*\]|\S+))?$');
final _route = RegExp(r'^route\(([^,()]+)(?:,[^()]*)?\)$');
final _reject = RegExp(r'^reject(?:\([a-z_-]*\))?$');

/// The rule in [raw] as a [RuleSummary]; [path] (the record's own path)
/// stands for the action when the text names none. Null when the text is
/// not one of the shapes above.
RuleSummary? summarizeRule(String raw, {String path = ''}) {
  var text = raw.trim();
  var action = '';
  final arrow = text.indexOf(' => ');
  if (arrow >= 0) {
    action = text.substring(arrow + 4).trim();
    text = text.substring(0, arrow).trim();
  }
  if (text.isEmpty || text.startsWith('!') || text.contains('&&') || text.contains('||')) return null;

  // Items are separated by spaces; a list in brackets has spaces inside.
  final items = <String>[];
  final buffer = StringBuffer();
  var depth = 0;
  for (final ch in text.split('')) {
    if (ch == '[') depth++;
    if (ch == ']') depth--;
    if (ch == ' ' && depth == 0) {
      if (buffer.isNotEmpty) items.add(buffer.toString());
      buffer.clear();
      continue;
    }
    buffer.write(ch);
  }
  if (buffer.isNotEmpty) items.add(buffer.toString());
  if (depth != 0 || items.isEmpty) return null;

  final values = <String>[];
  var truncated = false;
  var sets = false;
  var private = false;
  for (final item in items) {
    final m = _item.firstMatch(item);
    if (m == null) return null;
    final key = m.group(1)!;
    final value = m.group(2);
    if (key == 'ip_is_private' && value == null) {
      private = true;
      continue;
    }
    if (!_known.contains(key) || value == null) return null;
    var list = value;
    if (list.startsWith('[')) list = list.substring(1, list.length - 1);
    if (list.endsWith('...')) {
      truncated = true;
      list = list.substring(0, list.length - 3);
    }
    final parts = list.split(' ').where((v) => v.isNotEmpty);
    if (key == 'rule_set') sets = true;
    values.addAll(parts);
  }
  // A rule set next to plain items, or private addresses next to named
  // ones: not a shape the app writes.
  if (sets && items.any((i) => !i.startsWith('rule_set='))) return null;
  if (private && values.isNotEmpty) return null;
  if (!private && values.isEmpty) return null;

  var outbound = '';
  var block = false;
  if (action.isEmpty) {
    outbound = path;
  } else if (_reject.hasMatch(action)) {
    block = true;
  } else {
    final m = _route.firstMatch(action);
    if (m == null) return null;
    outbound = m.group(1)!.trim();
  }
  if (outbound.isEmpty && !block) return null;
  return RuleSummary(
    values: values,
    truncated: truncated,
    ruleSet: sets,
    privateRange: private,
    outbound: outbound,
    block: block,
  );
}
