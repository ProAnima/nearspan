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

  test('one reader for the field and the set editor', () {
    // International names: punycode for the core, their script for people.
    expectRule('почта.рф', RuleKind.domain, 'xn--80a1acny.xn--p1ai');
    expect(detectRule('Почта.РФ')!.shown, 'почта.рф');
    expectRule('bücher.example', RuleKind.domain, 'xn--bcher-kva.example');
    // "*." and a leading dot mean the same as the domain with its subdomains.
    expectRule('*.example.com', RuleKind.domain, 'example.com');
    expectRule('.example.com', RuleKind.domain, 'example.com');
    // A link without its scheme, a host with a port.
    expectRule('youtube.com/watch?v=dQw4w9WgXcQ', RuleKind.domain, 'youtube.com');
    expectRule('example.com:8443', RuleKind.domain, 'example.com');
    expectRule('example.com/setup.exe', RuleKind.domain, 'example.com');
    expectRule('http://192.0.2.7:8080/x', RuleKind.ip, '192.0.2.7');
    expectRule('192.0.2.7:443', RuleKind.ip, '192.0.2.7');
    // A single rule is never a whole zone: the core takes two labels at least.
    expect(detectRule('Telegram'), isNull);
    expect(detectRule('.telegram'), isNull);
    expect(detectRule('example.123'), isNull);
  });

  test('punycode both ways', () {
    for (final (uni, ascii) in [
      ('рф', 'p1ai'),
      ('пример', 'e1afmkfd'),
      ('bücher', 'bcher-kva'),
      ('münchen', 'mnchen-3ya'),
      ('例え', 'r8jz45g'),
    ]) {
      expect(punycodeEncode(uni), ascii, reason: uni);
      expect(punycodeDecode(ascii), uni, reason: ascii);
    }
    expect(unicodeDomain('xn--e1afmkfd.xn--p1ai'), 'пример.рф');
    expect(unicodeDomain('example.com'), 'example.com');
    expect(unicodeDomain('xn--!!.com'), 'xn--!!.com');
  });

  test('the pieces not recognised are kept, in order, once each', () {
    final found = detectRules('youtube.com почта.рф Telegram ??? Telegram');
    expect(found.rules.map((r) => r.value), ['youtube.com', 'xn--80a1acny.xn--p1ai']);
    expect(found.unknown, ['Telegram', '???']);
    expect(found.skipped, 2);
  });

  test('garbage is rejected', () {
    expect(detectRule(''), isNull);
    expect(detectRule('hello world'), isNull);
    expect(detectRule('localhost'), isNull);
  });

  test('apps are not taken where app rules match nothing', () {
    expect(detectRule('steam.exe', apps: false), isNull);
    expect(detectRule('com.example.bank', apps: false), isNull);
    expect(detectRule('example.com', apps: false)!.value, 'example.com');
    final found = detectRules('example.net steam.exe', apps: false);
    expect(found.rules.map((r) => r.value).toList(), ['example.net']);
    expect(found.unknown, ['steam.exe']);
  });
}
