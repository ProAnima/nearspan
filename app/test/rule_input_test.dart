import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/core/rule_input.dart';

void main() {
  void expectRule(String input, RuleKind kind, String value) {
    final d = detectRule(input);
    expect(d, isNotNull, reason: input);
    expect(d!.kind, kind, reason: input);
    expect(d.value, value, reason: input);
  }

  test('links become their domain without www', () {
    expectRule('https://www.Example.com/en/person?x=1', RuleKind.domain, 'example.com');
    expectRule('http://online.bank.example.org/', RuleKind.domain, 'online.bank.example.org');
  });

  test('plain domains are normalised', () {
    expectRule('  WWW.Example.NET. ', RuleKind.domain, 'example.net');
    expectRule('com.example.org', RuleKind.domain, 'com.example.org');
  });

  test('IPs and subnets', () {
    expectRule('192.168.1.10', RuleKind.ip, '192.168.1.10');
    expectRule('10.0.0.0/8', RuleKind.ip, '10.0.0.0/8');
    expectRule('2a13:d201::/32', RuleKind.ip, '2a13:d201::/32');
    expect(detectRule('300.1.1.1'), isNull);
    expect(detectRule('10.0.0.0/40'), isNull);
  });

  test('apps: Windows executables and Android packages', () {
    expectRule('steam.exe', RuleKind.app, 'steam.exe');
    expectRule('com.example.bank', RuleKind.app, 'com.example.bank');
    expectRule('org.example.android.app.community', RuleKind.app, 'org.example.android.app.community');
    expect(detectRule(r'C:\Games\steam.exe'), isNull);
  });

  test('a pasted list becomes many rules', () {
    final found = detectRules(
      'bank.example.com, https://www.example.org/x\n10.0.0.0/8; steam.exe\n\nexample.net example.net  hello',
    );
    expect(found.rules.map((r) => r.value).toList(), [
      'bank.example.com',
      'example.org',
      '10.0.0.0/8',
      'steam.exe',
      'example.net',
    ]);
    expect(found.skipped, 1);
  });

  test('an app name may contain spaces, a list of domains may not', () {
    expect(detectRules('My Game.exe').rules.single.value, 'My Game.exe');
    expect(detectRules('example.net steam.exe').rules.map((r) => r.value).toList(), ['example.net', 'steam.exe']);
  });

  test('garbage is rejected', () {
    expect(detectRule(''), isNull);
    expect(detectRule('hello world'), isNull);
    expect(detectRule('localhost'), isNull);
  });
}
