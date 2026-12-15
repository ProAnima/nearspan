import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/windows_user.dart';

import 'fixtures.dart';

void main() {
  late HttpServer server;
  late Directory dir;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('pa-core-client');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      // No connection kept for the next request: a closed server is then
      // refused at once, as a stopped core is.
      req.response.persistentConnection = false;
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

  // The core takes a free port when another program holds its own, and
  // says which in its access file: the file's port wins over the default.
  test('the port comes from the access file', () async {
    final file = File('${dir.path}/api.json');
    await file.writeAsString('{"port": ${server.port}, "token": "t1"}');
    final client = CoreClient(base: Uri.parse('http://127.0.0.1:1'), tokenFile: file);
    expect((await client.status()).enrolled, isTrue);
    // NEARSPAN_CORE_PORT: the given port, whatever the file says.
    await file.writeAsString('{"port": 1, "token": "t1"}');
    final pinned = CoreClient(base: base(), tokenFile: file, portFromFile: false);
    expect((await pinned.status()).enrolled, isTrue);
  });

  // A core that restarted on another port (its own was taken meanwhile):
  // nothing answers where the client last found it, so it reads the file
  // again and goes on there, within the same call.
  test('the file is read again when nothing answers', () async {
    final file = File('${dir.path}/api.json');
    await file.writeAsString('{"port": ${server.port}, "token": "t1"}');
    final client = CoreClient(base: Uri.parse('http://127.0.0.1:1'), tokenFile: file);
    expect((await client.status()).enrolled, isTrue);

    final moved = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => moved.close(force: true));
    moved.listen((req) async {
      req.response.persistentConnection = false;
      final ok = req.headers.value(HttpHeaders.authorizationHeader) == 'Bearer t2';
      req.response.statusCode = ok ? 200 : 401;
      if (ok) req.response.write(jsonEncode(statusJson()));
      await req.response.close();
    });
    await server.close(force: true);
    await file.writeAsString('{"port": ${moved.port}, "token": "t2"}');
    expect((await client.status()).enrolled, isTrue);

    // Gone for good: the core is not running.
    await moved.close(force: true);
    await expectLater(
      client.status(),
      throwsA(isA<CoreException>().having((e) => e.message, 'message', 'core-not-running')),
    );
  });

  // Windows: the user's own file of the installed service first, then a
  // development core's.
  test("the service's file of this user wins over a development core's", () async {
    final mine = File('${dir.path}/access/S-1-5-21-1-2-3-1001.json');
    final dev = File('${dir.path}/dev/api.json');
    await dev.create(recursive: true);
    await dev.writeAsString('{"port": ${server.port}, "token": "t1"}');
    CoreClient client() => CoreClient(base: Uri.parse('http://127.0.0.1:1'), tokenFile: mine, fallbackTokenFile: dev);
    expect((await client().status()).enrolled, isTrue, reason: 'no service: the development core');
    await mine.create(recursive: true);
    await mine.writeAsString('{"port": ${server.port}, "token": "the-service-token"}');
    await expectLater(client().status(), throwsA(isA<CoreException>().having((e) => e.status, 'status', 401)));
  });

  // macOS: the extension hands over the whole access file.
  test('a token source may give the port too', () async {
    final client = CoreClient(
      base: Uri.parse('http://127.0.0.1:1'),
      tokenFile: File('${dir.path}/none'),
      tokenSource: () async => '{"port": ${server.port}, "token": "t1"}',
    );
    expect((await client.status()).enrolled, isTrue);
  });

  test('access files that hold no token are refused', () {
    final client = CoreClient(base: base(), tokenFile: File('${dir.path}/none'));
    for (final text in ['', '{}', '{"port": 5}', '{"token": ""}', 'not json {', '{"token": "a b"}']) {
      expect(client.parseAccess(text), isNull, reason: text);
    }
    expect(client.parseAccess('{"port": 70000, "token": "x"}')?.base.port, server.port);
    expect(client.parseAccess(' t1 \n')?.token, 't1');
  });

  test('the SID of this account names its access file on Windows', () async {
    final sid = windowsUserSid();
    if (!Platform.isWindows) {
      expect(sid, isNull);
      return;
    }
    final who = await Process.run('whoami', ['/user', '/fo', 'csv', '/nh']);
    expect(sid, isNotNull);
    expect('${who.stdout}', contains('"$sid"'));
    if (Platform.environment['NEARSPAN_STATE'] == null) {
      final path = CoreClient.fromEnvironment().tokenFile.path;
      expect(path, endsWith('\\Nearspan\\access\\$sid.json'));
    }
  });
}
