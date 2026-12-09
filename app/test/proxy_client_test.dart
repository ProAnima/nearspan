import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/core/models.dart';

/// Made up, with the characters that break a URL or a seller's line.
const login = 'buyer-17';
const password = 'p@ss:w/ord "#%&?\' ё';
const proxyId = 'u-00000000b1';

// The proxy form's requests, against a server that records them. (A file of
// its own: a suite with widget tests gets no real HttpClient.)
void main() {
  late HttpServer server;
  late Directory dir;
  final seen = <({String method, String path, Map<String, dynamic> body})>[];

  setUp(() async {
    seen.clear();
    dir = await Directory.systemTemp.createTemp('pa-proxy-client');
    await File('${dir.path}/api.token').writeAsString('t1');
    server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((req) async {
      final text = await utf8.decoder.bind(req).join();
      seen.add((method: req.method, path: req.uri.path, body: jsonDecode(text) as Map<String, dynamic>));
      if (req.uri.path.endsWith('/u-0000000000/proxy')) {
        req.response.statusCode = 404;
        req.response.write(jsonEncode({'error': 'service: route not found', 'code': 'route_not_found'}));
      } else if (req.method == 'POST') {
        req.response.write(
          jsonEncode({
            'added': 1,
            'services': 1,
            'service_ids': ['u-00000000c9'],
            'status': {},
          }),
        );
      } else {
        req.response.write('{}');
      }
      await req.response.close();
    });
  });
  tearDown(() async {
    await server.close(force: true);
    await dir.delete(recursive: true);
  });

  test('sends a proxy as fields, the password as typed', () async {
    final client = CoreClient(
      base: Uri.parse('http://127.0.0.1:${server.port}'),
      tokenFile: File('${dir.path}/api.token'),
    );
    const proxy = ProxyInput(
      type: 'socks5',
      host: 'gate.example.net',
      port: 1080,
      username: login,
      password: password,
      name: 'Bought',
    );
    final report = await client.addProxy(proxy, services: true);
    expect(
      [report.added, report.services, report.serviceIds],
      [
        1,
        1,
        ['u-00000000c9'],
      ],
    );
    expect(seen.single.method, 'POST');
    expect(seen.single.path, '/v1/routes/custom');
    expect(seen.single.body, {
      'proxy': {
        'type': 'socks5',
        'host': 'gate.example.net',
        'port': 1080,
        'username': login,
        'password': password,
        'name': 'Bought',
        'services': true,
      },
    });

    await client.editProxy(proxyId, const ProxyInput(type: 'https', host: 'gate2.example.net', port: 443));
    expect(seen.last.method, 'PUT');
    expect(seen.last.path, '/v1/routes/custom/$proxyId/proxy');
    expect(seen.last.body, {
      'type': 'https',
      'host': 'gate2.example.net',
      'port': 443,
      'username': '',
      'password': '',
      'name': '',
    });
    await expectLater(
      client.editProxy('u-0000000000', proxy),
      throwsA(isA<CoreException>().having((e) => e.code, 'code', 'route_not_found')),
    );

    // Free text answers in the same shape.
    final text = await client.addRoutesReport('gate.example.net:7000:buyer:secret');
    expect(text.serviceIds, ['u-00000000c9']);
    expect(seen.last.body, {'input': 'gate.example.net:7000:buyer:secret'});
  });
}
