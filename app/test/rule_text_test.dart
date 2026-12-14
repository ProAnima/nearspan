import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/rule_text.dart';

void main() {
  test('the shapes the app writes are read: items, lists and actions', () {
    final bank = summarizeRule('domain_suffix=[bank.example.com] => route(direct)')!;
    expect(bank.values, ['bank.example.com']);
    expect((bank.outbound, bank.block, bank.ruleSet), ('direct', false, false));

    final one = summarizeRule('domain=example.com => route(proxy)')!;
    expect(one.values, ['example.com']);
    expect(one.outbound, 'proxy');

    final many = summarizeRule(
      'domain_suffix=[a.com b.com c.com...] ip_cidr=[10.0.0.0/8] => route(group-g-0123456789)',
    )!;
    expect(many.values, ['a.com', 'b.com', 'c.com', '10.0.0.0/8']);
    expect((many.truncated, many.outbound), (true, 'group-g-0123456789'));

    expect(summarizeRule('process_name=chrome.exe => reject')!.block, isTrue);
    expect(summarizeRule('package_name=[org.app] => reject(drop)')!.block, isTrue);
    expect(summarizeRule('domain_keyword=shop => route(hy2-main,network-strategy=fallback)')!.outbound, 'hy2-main');

    final sets = summarizeRule('rule_set=[partners ads] => route(direct)')!;
    expect(sets.ruleSet, isTrue);
    expect(sets.values, ['partners', 'ads']);

    final local = summarizeRule('ip_is_private => route(direct)')!;
    expect((local.privateRange, local.values.isEmpty, local.outbound), (true, true, 'direct'));
  });

  test('without an action the record\'s own path stands for it', () {
    // core/traffic/log.go keeps only rule.String(), which names no action.
    final s = summarizeRule('ip_cidr=[100.64.0.0/10]', path: 'mesh')!;
    expect(s.values, ['100.64.0.0/10']);
    expect(s.outbound, 'mesh');
    expect(summarizeRule('domain_suffix=example.com'), isNull, reason: 'no action and no path');
  });

  test('anything else is left as it is', () {
    for (final raw in [
      '',
      '!(domain=example.com) => route(direct)',
      '(domain=a.com) && (network=udp) => reject',
      'network=udp domain=a.com => reject',
      'domain_regex=^a => route(direct)',
      'domain=a.com => hijack-dns',
      'domain=a.com => sniff',
      'domain=[a.com => route(direct)',
      'rule_set=x domain=a.com => route(direct)',
      'ip_is_private domain=a.com => route(direct)',
      'domain= => route(direct)',
    ]) {
      expect(summarizeRule(raw, path: 'direct'), isNull, reason: raw);
    }
  });
}
