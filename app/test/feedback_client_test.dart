import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/feedback.dart';
import 'package:nearspan/core/sha256.dart';

// Real HTTP to a Hub on this machine: kept apart from the widget tests,
// whose binding answers every request with 400.

/// A core log as the service writes it, with everything the cleaning must
/// take out (all of it made up: example names and documentation addresses).
const rawLog = r'''
2026-12-10 13:21:22.123 core: start, state C:\Users\Анна\AppData\Local\Nearspan\state
2026-12-10 13:21:22.140 core: api on 127.0.0.1:47321 and [::1]:47321
2026-12-10 13:21:23.001 mesh: this device HOME-PC (anna-laptop) as Анна, 100.64.0.7 fd7a:115c:a1e0::7
2026-12-10 13:21:23.050 route: vless://5f0c1a2e-8d4b-4c7a-9e3f-1b2c3d4e5f60@203.0.113.7:443 up
2026-12-10 13:21:23.051 route: subscription https://sub.example.net/s/abc?token=Zx81kQ0pLm then 2001:db8:85a3::8a2e:370:7334
2026-12-10 13:21:23.052 wg: peer key yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk= iface fe80::1%eth0 mac 0a:1b:2c:3d:4e:5f
2026-12-10 13:21:23.060 relay: device dev_0123456789abcdef0123456789abcdef owner anna@example.com
2026-12-10 13:21:24.000 linux: /home/anna/.config/nearspan and PCI bus ok; listen [::]:443 0.0.0.0:53
''';

const privacy = LogPrivacy(computer: ['HOME-PC', 'anna-laptop'], users: ['Анна', 'anna'], folders: []);

/// A Hub on this machine: [handle] answers each request; what came is kept.
Future<(HttpServer, List<({String method, String path, Map<String, String> headers, List<int> body})>)> localHub(
  Future<void> Function(HttpRequest request, List<int> body, int n) handle,
) async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final seen = <({String method, String path, Map<String, String> headers, List<int> body})>[];
  server.listen((request) async {
    final body = await request.fold<List<int>>([], (all, chunk) => all..addAll(chunk));
    final headers = <String, String>{};
    request.headers.forEach((name, values) => headers[name] = values.join(','));
    seen.add((method: request.method, path: request.uri.path, headers: headers, body: body));
    await handle(request, body, seen.length);
  });
  return (server, seen);
}

Future<void> answer(HttpRequest request, int status, Object body) async {
  request.response.statusCode = status;
  request.response.headers.contentType = ContentType.json;
  if (status == 429) request.response.headers.set(HttpHeaders.retryAfterHeader, '120');
  request.response.write(jsonEncode(body));
  await request.response.close();
}

const meta = FeedbackMeta(version: '0.3.0 (17)', os: 'windows 10.0', arch: 'x64', lang: 'ru', screen: 'settings');

void main() {
  group('SHA-256', () {
    test('gives the digests of FIPS 180-4', () {
      expect(sha256Hex(''), 'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855');
      expect(sha256Hex('abc'), 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad');
      expect(
        sha256Hex('abcdbcdecdefdefgefghfghighijhijkijkljklmklmnlmnomnopnopq'),
        '248d6a61d20638b8e5c026930c3e6039a33ce45964ff2167f6ecedd419db06c1',
      );
      expect(sha256Hex('a' * 1000000), 'cdc76e5c9914fb9281a1c7e284d73e67f1809a48a497200e046d39ccc7112cd0');
    });

    test("solves the Hub's task: the number whose hash after the salt is the challenge", () {
      const salt = '0123456789abcdef01234567.1796000600';
      expect(solveHubTask(salt, sha256Hex('${salt}4242'), 50000), 4242);
      expect(solveHubTask(salt, sha256Hex('${salt}4242'), 4242), isNull, reason: 'the number is below maxnumber');
    });
  });

  group('the log', () {
    final clean = scrubLog(rawLog, privacy);

    test('loses the names, folders, addresses and secrets', () {
      for (final secret in [
        'Анна',
        'anna',
        'HOME-PC',
        'anna-laptop',
        '100.64.0.7',
        'fd7a:115c:a1e0::7',
        '5f0c1a2e-8d4b-4c7a-9e3f-1b2c3d4e5f60',
        '203.0.113.7',
        'token=',
        'Zx81kQ0pLm',
        '2001:db8:85a3::8a2e:370:7334',
        'yAnz5TF+lXXJte14tji3zlMNq+hd2rYUIgJBgB3fBmk=',
        'fe80::1',
        '0a:1b:2c:3d:4e:5f',
        '0123456789abcdef0123456789abcdef',
        'anna@example.com',
      ]) {
        expect(clean.toLowerCase(), isNot(contains(secret.toLowerCase())), reason: secret);
      }
    });

    test('keeps what a developer needs: times, loopback, hosts, words around names', () {
      expect(clean, contains('2026-12-10 13:21:22.123 core: start, state C:\\Users\\<user>\\AppData'));
      expect(clean, contains('api on 127.0.0.1:47321 and [::1]:47321'));
      expect(clean, contains('this device <computer> (<computer>) as <user>, <ip> <ip>'));
      expect(clean, contains('vless://<secret>@<ip>:443 up'));
      expect(clean, contains('https://<host>/<path>?<query> then <ip>'));
      expect(clean, contains('peer key <key> iface <ip> mac <mac>'));
      expect(clean, contains('owner <email>'));
      expect(clean, contains('/home/<user>/.config/nearspan and PCI bus ok; listen [::]:443 0.0.0.0:53'));
    });

    test('loses what the scrubber missed before 1.0', () {
      const none = LogPrivacy();
      final out = scrubLog(
        'dst:2001:db8:1::5 port 443\n'
        'GET https://sub.example.com/api/v1/client/subscribe/a1b2c3d4e5f6a7b8 200\n'
        'dial tcp my-private-vpn.example.org:443: refused\n'
        r'open C:\Users\Ivan Petrov\AppData\x' '\n'
        'Authorization: Basic YW5uYTpzZWNyZXQ= and tskey-auth-k123\n'
        'hub https://hub.proanima.net/v1/nearspan at 127.0.0.1:8080\n'
        'panic at service/service.go:1234 and core.log:12\n',
        none,
      );
      for (final gone in [
        '2001:db8',
        'a1b2c3d4e5f6a7b8',
        'sub.example.com',
        'my-private-vpn',
        'Ivan',
        'Petrov',
        'YW5uYTpzZWNyZXQ',
        'tskey-auth',
      ]) {
        expect(out, isNot(contains(gone)), reason: gone);
      }
      for (final kept in [
        'dst:<ip> port 443',
        'https://<host>/<path> 200',
        'dial tcp <host>:443',
        r'C:\Users\<user>\AppData',
        'Basic <secret>',
        'https://hub.proanima.net/v1/nearspan at 127.0.0.1:8080',
        'service/service.go:1234 and core.log:12',
      ]) {
        expect(out, contains(kept), reason: kept);
      }
    });

    test("takes out the user's folder as the system names it, in either slash", () {
      const folders = LogPrivacy(folders: [r'D:\Profiles\anna.k']);
      expect(
        scrubLog(r'D:\Profiles\anna.k\Nearspan and d:/profiles/anna.k/x', folders),
        '<home>\\Nearspan and <home>/x',
      );
    });

    test('keeps the newest lines within the Hub limit', () {
      final long = List.generate(60000, (i) => 'line $i ${'x' * 40}').join('\n');
      final kept = scrubLog(long, privacy);
      expect(utf8.encode(kept).length, lessThanOrEqualTo(feedbackMaxLogBytes));
      expect(kept, endsWith('line 59999 ${'x' * 40}'));
    });
  });

  group('the Hub client', () {
    test('posts the form in the fields the Hub reads and returns its number', () async {
      final (server, seen) = await localHub((req, body, n) => answer(req, 202, {'id': '0123456789abcdef'}));
      addTearDown(() => server.close(force: true));
      final client = FeedbackClient(hub: Uri.parse('http://127.0.0.1:${server.port}'));
      final id = await client.send(
        FeedbackReport(
          message: '  The VPN drops at night  ',
          email: 'me@example.com',
          meta: meta,
          screenshot: base64Decode('iVBORw0KGgo='),
          log: 'cleaned log',
        ),
      );
      expect(id, '0123456789abcdef');
      expect(seen.single.method, 'POST');
      expect(seen.single.path, '/v1/nearspan/feedback');
      expect(seen.single.headers['content-type'], startsWith('multipart/form-data; boundary=nearspan-'));
      expect(seen.single.headers.keys, isNot(contains('x-install-id')), reason: 'nothing about the install');
      final text = latin1.decode(seen.single.body);
      expect(
        text,
        contains('name="message"\r\nContent-Type: text/plain; charset=utf-8\r\n\r\nThe VPN drops at night\r\n'),
      );
      expect(text, contains('name="email"\r\nContent-Type: text/plain; charset=utf-8\r\n\r\nme@example.com\r\n'));
      expect(text, contains('name="meta"\r\nContent-Type: application/json\r\n\r\n${jsonEncode(meta.toJson())}\r\n'));
      expect(text, contains('name="screenshot"; filename="screenshot.png"\r\nContent-Type: image/png'));
      expect(
        text,
        contains('name="log"; filename="nearspan.log"\r\nContent-Type: text/plain; charset=utf-8\r\n\r\ncleaned log'),
      );
      expect(meta.toJson().keys, ['version', 'os', 'arch', 'lang', 'screen']);
    });

    test('leaves out an empty address and unticked files', () async {
      final (server, seen) = await localHub((req, body, n) => answer(req, 202, {'id': 'a1'}));
      addTearDown(() => server.close(force: true));
      final client = FeedbackClient(hub: Uri.parse('http://127.0.0.1:${server.port}'));
      await client.send(const FeedbackReport(message: 'Hi', meta: meta));
      final text = utf8.decode(seen.single.body);
      expect(text, isNot(contains('name="email"')));
      expect(text, isNot(contains('name="screenshot"')));
      expect(text, isNot(contains('name="log"')));
    });

    test("reports the Hub's refusal with its code and wait", () async {
      final (server, _) = await localHub(
        (req, body, n) => answer(req, 429, {
          'error': {
            'code': 'feedback.rate_limited',
            'params': {'retry_after_s': '120'},
          },
        }),
      );
      addTearDown(() => server.close(force: true));
      final client = FeedbackClient(hub: Uri.parse('http://127.0.0.1:${server.port}'));
      await expectLater(
        client.send(const FeedbackReport(message: 'Hi', meta: meta)),
        throwsA(
          isA<FeedbackException>()
              .having((e) => e.code, 'code', 'feedback.rate_limited')
              .having((e) => e.retryAfter, 'retryAfter', const Duration(seconds: 120)),
        ),
      );
    });

    test('a Hub that cannot be reached is a network failure', () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final port = server.port;
      await server.close(force: true);
      final client = FeedbackClient(hub: Uri.parse('http://127.0.0.1:$port'));
      await expectLater(
        client.send(const FeedbackReport(message: 'Hi', meta: meta)),
        throwsA(isA<FeedbackException>().having((e) => e.code, 'code', 'network')),
      );
    });

    test('a page that is not the Hub (a captive portal, not UTF-8) is a failure the form can show', () async {
      final (server, _) = await localHub((req, body, n) async {
        req.response.statusCode = 200;
        req.response.headers.contentType = ContentType('text', 'html', charset: 'windows-1251');
        req.response.add([0x3c, 0x68, 0x31, 0x3e, 0xc2, 0xf5, 0xee, 0xe4, 0xff, 0xfe, 0x3c, 0x2f, 0x68, 0x31, 0x3e]);
        await req.response.close();
      });
      addTearDown(() => server.close(force: true));
      final client = FeedbackClient(hub: Uri.parse('http://127.0.0.1:${server.port}'));
      await expectLater(
        client.send(const FeedbackReport(message: 'Hi', meta: meta)),
        throwsA(
          isA<FeedbackException>().having((e) => e.code, 'code', 'unexpected').having((e) => e.status, 'status', 200),
        ),
      );
    });

    test('a task with a maxnumber that is not a number is a failure, not a crash', () async {
      final (server, _) = await localHub((req, body, n) async {
        if (req.uri.path == '/v1/nearspan/challenge') {
          return answer(req, 200, {'salt': 's', 'challenge': 'c', 'maxnumber': '1000', 'signature': 'f'});
        }
        return answer(req, 403, {
          'error': {'code': 'human.required', 'params': {}},
        });
      });
      addTearDown(() => server.close(force: true));
      final client = FeedbackClient(hub: Uri.parse('http://127.0.0.1:${server.port}'));
      await expectLater(
        client.send(const FeedbackReport(message: 'Hi', meta: meta)),
        throwsA(isA<FeedbackException>().having((e) => e.code, 'code', 'challenge')),
      );
    });

    test('anything else that goes wrong is a failure the form can show', () async {
      // An address HttpClient refuses with an ArgumentError, not an
      // exception the client names.
      final client = FeedbackClient(hub: Uri.parse('ftp://127.0.0.1:9'));
      await expectLater(
        client.send(const FeedbackReport(message: 'Hi', meta: meta)),
        throwsA(isA<FeedbackException>().having((e) => e.code, 'code', 'unexpected')),
      );
    });

    test("solves the Hub's task when it asks for one and sends the form again", () async {
      const salt = '0123456789abcdef01234567.1796000600';
      final (server, seen) = await localHub((req, body, n) async {
        if (req.uri.path == '/v1/nearspan/challenge') {
          return answer(req, 200, {
            'algorithm': 'SHA-256',
            'salt': salt,
            'challenge': sha256Hex('${salt}317'),
            'maxnumber': 1000,
            'signature': 'f' * 64,
            'expires': 1796000600,
          });
        }
        if (req.headers.value('X-Human') == '$salt.317.${'f' * 64}') return answer(req, 202, {'id': 'b2'});
        return answer(req, 403, {
          'error': {'code': 'human.required', 'params': {}},
        });
      });
      addTearDown(() => server.close(force: true));
      final client = FeedbackClient(hub: Uri.parse('http://127.0.0.1:${server.port}'));
      expect(await client.send(const FeedbackReport(message: 'Hi', meta: meta)), 'b2');
      expect(
        [for (final r in seen) r.path],
        ['/v1/nearspan/feedback', '/v1/nearspan/challenge', '/v1/nearspan/feedback'],
      );
    });
  });
}
