import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/enroll_input.dart';
import 'package:nearspan/core/models.dart';

/// The examples the core is tested on too (core/contract/addresses_test.go,
/// core/panel/addresses_test.go): `out` is null when the address is refused.
List<({String input, String? out})> _examples(String kind) {
  final all = jsonDecode(File('../core/contract/testdata/addresses.json').readAsStringSync()) as Map<String, dynamic>;
  return [
    for (final e in all[kind] as List) (input: (e as Map)['in'] as String, out: e['out'] as String?),
  ];
}

void main() {
  test('ingress addresses: the same rule as the core', () {
    final examples = _examples('ingress');
    expect(examples, isNotEmpty);
    for (final e in examples) {
      expect(normalizeIngress(e.input), e.out, reason: e.input);
    }
    // A one-word host is not an ingress address, on either side.
    expect(ingressAddresses(['ingress:443', 'ingress.example.net:443']), ['ingress.example.net:443']);
  });

  test('server addresses: the same rule as the core', () {
    final examples = _examples('server');
    expect(examples, isNotEmpty);
    for (final e in examples) {
      expect(normalizeServer(e.input), e.out, reason: e.input);
    }
  });

  test('a link the system opens is read strictly', () {
    final ok = parseEnrollLink(
      'nearspan://enroll?server=Relay.Example.com:8443&code=abcd-efgh&via=203.0.113.7:443&via=ingress:443&via=%5B2001:db8::1%5D:8443&utm_source=x',
    );
    expect(ok, isNotNull);
    expect((ok!.code, ok.server), ('ABCD-EFGH', 'https://relay.example.com:8443'));
    expect(ok.via, ['203.0.113.7:443', '[2001:db8::1]:8443'], reason: 'a one-word via is dropped, unknown parameters ignored');
    expect(parseEnrollLink('NEARSPAN://ENROLL?server=relay.example.com&code=ABCD-EFGH')?.code, 'ABCD-EFGH');
    expect(parseEnrollLink('nearspan://enroll/?server=relay.example.com&code=ABCD-EFGH')?.code, 'ABCD-EFGH');
    for (final bad in [
      '',
      'https://relay.example.com/?code=ABCD-EFGH',
      'http://relay.example.com/enroll?server=relay.example.com&code=ABCD-EFGH',
      'file:///C:/enroll?server=relay.example.com&code=ABCD-EFGH',
      'nearspan://other?server=relay.example.com&code=ABCD-EFGH',
      'nearspan://enroll/x?server=relay.example.com&code=ABCD-EFGH',
      'nearspan://user@enroll?server=relay.example.com&code=ABCD-EFGH',
      'nearspan://enroll:1?server=relay.example.com&code=ABCD-EFGH',
      'nearspan://enroll?server=relay.example.com&code=ABCD-EFGH#x',
      'nearspan://enroll?server=relay&code=ABCD-EFGH',
      'nearspan://enroll?server=http://relay.example.com&code=ABCD-EFGH',
      'nearspan://enroll?server=relay.example.com/path&code=ABCD-EFGH',
      'nearspan://enroll?code=ABCD-EFGH',
      'nearspan://enroll?server=relay.example.com',
      'nearspan://enroll?server=relay.example.com&code=',
      'nearspan://enroll?server=relay.example.com&code=AB%20CD',
      'nearspan://enroll?server=relay.example.com&code=%3Cscript%3E',
      'nearspan://enroll?server=relay.example.com&server=other.example.net&code=ABCD-EFGH',
      'nearspan://enroll?server=relay.example.com&code=ABCD-EFGH&code=WXYZ-2345',
      'nearspan://enroll?server=relay.example.com&code=ABCD-EFGH&x=${'a' * maxEnrollLinkLength}',
    ]) {
      expect(parseEnrollLink(bad), isNull, reason: bad);
    }
  });

  test('a key alone names no server', () {
    final p = parseEnrollInput(' abcd-efgh ');
    expect((p.code, p.server), ('ABCD-EFGH', ''));
    expect(p.via, isEmpty);
    expect(carriesBoth(p), isFalse);
  });

  test('a link with a broken %-escape does not throw', () {
    for (final link in ['https://relay.example.com/?code=%FF', 'nearspan://enroll?code=AB%2', 'https://x.y/#code=%E0%A4']) {
      expect(() => parseEnrollInput(link), returnsNormally, reason: link);
      expect(carriesBoth(parseEnrollInput(link)), isFalse, reason: link);
    }
  });

  test('a bare host is not a key with a server', () {
    expect(carriesBoth(parseEnrollInput('relay.example.com')), isFalse);
    expect(carriesBoth(parseEnrollInput('https://relay.example.com/')), isFalse);
  });

  test('a server the core would refuse is not taken from a link or a key', () {
    expect(parseEnrollInput('nearspan://enroll?server=relay&code=ABCD-EFGH').server, isEmpty);
    expect(carriesBoth(parseEnrollInput('ABCD-EFGH@relay')), isFalse);
    expect(parseEnrollInput('ABCD-EFGH@http://relay.example.com').server, isEmpty);
  });

  test('a key can carry its server', () {
    final p = parseEnrollInput('ABCD-EFGH@relay.example.com');
    expect((p.code, p.server), ('ABCD-EFGH', 'https://relay.example.com'));
    expect(carriesBoth(p), isTrue);
    expect(parseEnrollInput('abcd-efgh@https://relay.example.com:8443/').server, 'https://relay.example.com:8443');
  });

  test('links carry both, and the relay link its ingress addresses', () {
    final a = parseEnrollInput('https://relay.example.com/?code=ABCD-EFGH');
    expect((a.code, a.server), ('ABCD-EFGH', 'https://relay.example.com'));
    final b = parseEnrollInput('nearspan://enroll?server=relay.example.com&code=abcd-efgh');
    expect((b.code, b.server), ('ABCD-EFGH', 'https://relay.example.com'));
    expect(b.via, isEmpty);
    final c = parseEnrollInput('https://relay.example.com:8443/#code=ABCD-EFGH');
    expect((c.code, c.server), ('ABCD-EFGH', 'https://relay.example.com:8443'));
    final d = parseEnrollInput(
      'nearspan://enroll?server=relay.example.com&code=ABCD-EFGH&via=203.0.113.7:443&via=%5B2001:db8::1%5D:8443',
    );
    expect(d.via, ['203.0.113.7:443', '[2001:db8::1]:8443']);
    expect(carriesBoth(d), isTrue);
  });

  test('ingress addresses the core would refuse are dropped, at most 8 kept', () {
    expect(
      ingressAddresses([
        'ingress.example.net:443',
        '198.51.100.4:8443',
        '[2001:db8::2]:443',
        'no-port.example.net',
        '2001:db8::3:443',
        'host:0',
        'host:70000',
        'https://ingress.example.net:443',
        'ingress.example.net:443',
        'Ingress.Example.NET:443',
        'ingress:443',
      ]),
      ['ingress.example.net:443', '198.51.100.4:8443', '[2001:db8::2]:443'],
    );
    expect(ingressAddresses([for (var i = 1; i <= 10; i++) '192.0.2.$i:443']), hasLength(8));
  });

  test('server addresses: as the core takes them and as the relay shows them', () {
    expect(serverAddress(' relay.example.com/ '), 'https://relay.example.com');
    expect(serverAddress('http://127.0.0.1:8088'), 'http://127.0.0.1:8088');
    expect(serverAddress(''), '');
    expect(serverHost('https://relay.example.com'), 'relay.example.com');
    expect(serverHost('https://relay.example.com:443/'), 'relay.example.com');
    expect(serverHost('relay.example.com:8443'), 'relay.example.com:8443');
    expect(serverHost('https://[2001:db8::1]:8443'), '[2001:db8::1]:8443');
    expect(serverHost('http://127.0.0.1:8088'), 'http://127.0.0.1:8088');
  });

  test('the link is built the way the relay builds it and reads back', () {
    final link = enrollLink('relay.example.com:8443', 'ABCD-EFGH', ['203.0.113.7:443']);
    expect(link, 'nearspan://enroll?server=relay.example.com:8443&code=ABCD-EFGH&via=203.0.113.7:443');
    final back = parseEnrollInput(link);
    expect((back.code, back.server), ('ABCD-EFGH', 'https://relay.example.com:8443'));
    expect(back.via, ['203.0.113.7:443']);
  });

  test('a new device gets the relay\'s server and link, or this device\'s own relay', () {
    final relay = newDeviceShare(
      EnrollCode.fromJson({
        'code': 'ABCD-EFGH',
        'expires_at': 1,
        'display': 'ABCD-EFGH',
        'server': 'relay.example.com',
        'link': 'nearspan://enroll?server=relay.example.com&code=ABCD-EFGH&via=203.0.113.7:443',
      }),
      'https://mirror.example.net',
    );
    expect(relay.server, 'relay.example.com');
    expect(relay.code, 'ABCD-EFGH');
    expect(relay.link, 'nearspan://enroll?server=relay.example.com&code=ABCD-EFGH&via=203.0.113.7:443');

    // An older relay sends the key only.
    final older = newDeviceShare(
      EnrollCode.fromJson({'code': 'ABCD-EFGH', 'expires_at': 1}),
      'https://relay.example.com/',
    );
    expect(older.server, 'relay.example.com');
    expect(older.link, 'nearspan://enroll?server=relay.example.com&code=ABCD-EFGH');
    final port = newDeviceShare(EnrollCode.fromJson({'code': 'ABCD-EFGH'}), 'https://relay.example.com:8443');
    expect(port.server, 'relay.example.com:8443');
    expect(port.link, 'nearspan://enroll?server=relay.example.com:8443&code=ABCD-EFGH');
  });
}
