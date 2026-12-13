import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/core_client.dart';

import 'fixtures.dart';

void main() {
  late HttpServer server;
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pa-core-client');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final ok = req.headers.value(HttpHeaders.authorizationHeader) == 'Bearer t1';
      req.response.statusCode = ok ? 200 : 401;
      if (ok) req.response.write(jsonEncode(statusJson()));
      await req.response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  Uri base() => Uri.parse('http://127.0.0.1:${server.port}');

  // The app may start before the service has written its token (sign-in,
  // a new computer): once the token appears, the app finds the core.
  test('a token written after the app started is found', () async {
    final service = File('${dir.path}/service/api.token');
    final client = CoreClient(base: base(), tokenFile: service, fallbackTokenFile: File('${dir.path}/dev/api.token'));
    await expectLater(
      client.status(),
      throwsA(isA<CoreException>().having((e) => e.message, 'message', 'core-not-running')),
    );
    await service.create(recursive: true);
    await service.writeAsString('t1\n');
    expect((await client.status()).enrolled, isTrue);
  });

  // Something else answering on the core's port, or a core dropping the
  // connection, ends as a CoreException the screen can show.
  test('a broken answer is an error, not a silent failure', () async {
    final token = File('${dir.path}/api.token');
    await token.writeAsString('t1');
    final odd = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => odd.close(force: true));
    odd.listen((req) async {
      if (req.uri.path == '/v1/status') {
        req.response.write('<html>not the core</html>');
        await req.response.close();
      } else {
        final socket = await req.response.detachSocket(writeHeaders: false);
        socket.destroy();
      }
    });
    final client = CoreClient(base: Uri.parse('http://127.0.0.1:${odd.port}'), tokenFile: token);
    await expectLater(
      client.status(),
      throwsA(isA<CoreException>().having((e) => e.message, 'message', startsWith('core-bad-answer'))),
    );
    await expectLater(client.addRoutes('vless://x'), throwsA(isA<CoreException>()));
  });

  test('a development core is found when no service runs', () async {
    final dev = File('${dir.path}/dev/api.token');
    await dev.create(recursive: true);
    await dev.writeAsString('t1');
    final client = CoreClient(base: base(), tokenFile: File('${dir.path}/service/api.token'), fallbackTokenFile: dev);
    expect((await client.status()).enrolled, isTrue);
  });

  // macOS: the core in the system extension hands the token over; until it
  // runs there is none, and a new one is asked for on a 401.
  test('a token source is asked instead of the files', () async {
    final stale = File('${dir.path}/api.token');
    await stale.writeAsString('t1');
    final answers = ['', 'old', 't1'];
    var asked = 0;
    final client = CoreClient(base: base(), tokenFile: stale, tokenSource: () async => answers[asked++]);
    await expectLater(
      client.status(),
      throwsA(isA<CoreException>().having((e) => e.message, 'message', 'core-not-running')),
    );
    expect((await client.status()).enrolled, isTrue);
    expect(asked, 3);
  });
}
