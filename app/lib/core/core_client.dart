import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'models.dart';

class CoreException implements Exception {
  CoreException(this.message, {this.status, this.code = '', this.entry = ''});
  final String message;
  final int? status;

  /// Stable machine code from the core (invalid_code, revoked, ...).
  final String code;

  /// The entry of a rule set the core refused (set_domain, set_ip).
  final String entry;
  @override
  String toString() => message;
}

/// What adding routes came to: how many came in, how many of them are kept
/// for chosen services, and which those are.
typedef AddReport = ({int added, int services, List<String> serviceIds});

/// Talks to nearspan-core's local API (core/api). The token is re-read on
/// every 401 because the core issues a fresh one on each start.
class CoreClient {
  CoreClient({required this.base, required this.tokenFile, this.fallbackTokenFile, this.tokenSource});

  /// The installed Windows service keeps its state in %ProgramData%; a
  /// development core (`nearspan-core run`) in %LOCALAPPDATA%. Which one
  /// runs is decided on every read of the token, not once at start: the app
  /// may start (at sign-in, or on a new computer) before the service has
  /// written its token, and must find it once the service is up.
  factory CoreClient.fromEnvironment() {
    final env = Platform.environment;
    final sep = Platform.pathSeparator;
    final service = '${env['ProgramData'] ?? env['PROGRAMDATA'] ?? r'C:\ProgramData'}${sep}Nearspan${sep}state';
    final dev = '${env['LOCALAPPDATA'] ?? env['HOME'] ?? '.'}${sep}Nearspan${sep}state';
    final port = int.tryParse(env['NEARSPAN_CORE_PORT'] ?? '') ?? 47321;
    final base = Uri(scheme: 'http', host: '127.0.0.1', port: port);
    final forced = env['NEARSPAN_STATE'];
    if (forced != null) return CoreClient(base: base, tokenFile: File('$forced${sep}api.token'));
    if (!Platform.isWindows) return CoreClient(base: base, tokenFile: File('$dev${sep}api.token'));
    return CoreClient(
      base: base,
      tokenFile: File('$service${sep}api.token'),
      fallbackTokenFile: File('$dev${sep}api.token'),
    );
  }

  final Uri base;

  /// Where the core's token is looked for first.
  final File tokenFile;

  /// Where it is looked for when [tokenFile] is missing (a development core).
  final File? fallbackTokenFile;

  /// Gives the token instead of the files (macOS: the core in the system
  /// extension hands it to the app); an empty one or an error means the
  /// core is not running.
  final Future<String> Function()? tokenSource;
  final HttpClient _http = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  String? _token;

  Future<String> _readToken() async {
    final source = tokenSource;
    if (source != null) {
      final String token;
      try {
        token = (await source()).trim();
      } on Exception {
        throw CoreException('core-not-running');
      }
      if (token.isEmpty) throw CoreException('core-not-running');
      return token;
    }
    for (final f in [tokenFile, ?fallbackTokenFile]) {
      try {
        return (await f.readAsString()).trim();
      } on FileSystemException {
        continue;
      }
    }
    throw CoreException('core-not-running');
  }

  Future<dynamic> _call(
    String method,
    String path, {
    Object? body,
    bool retried = false,
    Duration timeout = const Duration(seconds: 35),
  }) async {
    _token ??= await _readToken();
    final int statusCode;
    final String text;
    // Every way the exchange can fail ends as a CoreException, so the screen
    // that asked always has something to show (a core that dropped the
    // connection mid-answer used to leave the button doing nothing).
    try {
      final req = await _http.openUrl(method, base.resolve(path));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode(body));
      }
      final resp = await req.close().timeout(timeout);
      statusCode = resp.statusCode;
      text = await resp.transform(utf8.decoder).join().timeout(timeout);
    } on SocketException catch (e) {
      // Nothing listens (refused) or the core went away mid-request.
      if (e.osError?.errorCode == 10061 || e.osError?.errorCode == 111 || e.message.contains('refused')) {
        throw CoreException('core-not-running');
      }
      throw CoreException('core-connection: ${e.message}');
    } on TimeoutException {
      throw CoreException('core-timeout');
    } on HttpException catch (e) {
      throw CoreException('core-connection: ${e.message}');
    }
    if (statusCode == 401 && !retried) {
      _token = null;
      return _call(method, path, body: body, retried: true, timeout: timeout);
    }
    final Object? decoded;
    try {
      decoded = text.isEmpty ? null : jsonDecode(text);
    } on FormatException {
      throw CoreException('core-bad-answer ($statusCode)', status: statusCode);
    }
    if (statusCode >= 400) {
      final msg = decoded is Map ? (decoded['error'] ?? 'error') : 'error';
      final code = decoded is Map ? (decoded['code'] ?? '') : '';
      final entry = decoded is Map ? (decoded['entry'] ?? '') : '';
      throw CoreException('$msg', status: statusCode, code: '$code', entry: '$entry');
    }
    return decoded;
  }

  Future<CoreStatus> status() async => CoreStatus.fromJson(await _call('GET', '/v1/status') as Map<String, dynamic>);

  Future<CoreStatus> connect() async => CoreStatus.fromJson(await _call('POST', '/v1/connect') as Map<String, dynamic>);

  Future<CoreStatus> disconnect() async =>
      CoreStatus.fromJson(await _call('POST', '/v1/disconnect') as Map<String, dynamic>);

  Future<LocalSettings> settings() async =>
      LocalSettings.fromJson(await _call('GET', '/v1/settings') as Map<String, dynamic>);

  Future<LocalSettings> updateSettings(LocalSettings next) async =>
      LocalSettings.fromJson(await _call('PUT', '/v1/settings', body: next.toJson()) as Map<String, dynamic>);

  Future<void> pin(String routeId) => _call('PUT', '/v1/routes/pin', body: {'route': routeId});

  /// The group of routes the VPN keeps to; '' for all routes. A pin gives
  /// way to it; the tunnel stays up.
  Future<CoreStatus> selectGroup(String groupId) async =>
      CoreStatus.fromJson(await _call('PUT', '/v1/routes/group', body: {'group': groupId}) as Map<String, dynamic>);

  /// Makes a group of each country among the routes; the user's own groups
  /// stay as they are.
  Future<LocalSettings> groupByCountry() async =>
      LocalSettings.fromJson(await _call('POST', '/v1/routes/groups/by-country') as Map<String, dynamic>);

  /// The quick mode of this session: 'rules', 'global' or 'direct'.
  Future<CoreStatus> setMode(String mode) async => CoreStatus.fromJson(
    await _call('PUT', '/v1/mode', body: {'mode': mode}, timeout: const Duration(seconds: 70)) as Map<String, dynamic>,
  );

  Future<void> unpin() => _call('DELETE', '/v1/routes/pin');

  /// Joins a private network: relay, headscale (url + key), tailscale or
  /// none. The key goes to the core only.
  Future<MeshInfo> setNetwork({required String kind, String controlUrl = '', String authKey = ''}) async =>
      MeshInfo.fromJson(
        await _call('PUT', '/v1/network', body: {'kind': kind, 'control_url': controlUrl, 'auth_key': authKey})
            as Map<String, dynamic>,
      );

  /// Forgets the relay; own routes and network stay.
  Future<void> leaveRelay() => _call('POST', '/v1/relay/leave');

  Future<UpdateInfo> update() async => UpdateInfo.fromJson(await _call('GET', '/v1/update') as Map<String, dynamic>);

  Future<void> checkUpdate() => _call('POST', '/v1/update/check');

  /// The core installs the update; [pid] is this window (it closes itself
  /// and the core brings it back), [show] reopens it rather than the tray.
  Future<void> installUpdate({required int pid, required bool show}) =>
      _call('POST', '/v1/update/install', body: {'pid': pid, 'show': show});

  Future<({List<TrafficRecord> connections, List<RouteEvent> events})> traffic({int since = 0}) async {
    final j = await _call('GET', '/v1/traffic?since=$since') as Map<String, dynamic>;
    return (
      connections: ((j['connections'] as List?) ?? const [])
          .whereType<Map<String, dynamic>>()
          .map(TrafficRecord.fromJson)
          .toList(),
      events: ((j['events'] as List?) ?? const []).whereType<Map<String, dynamic>>().map(RouteEvent.fromJson).toList(),
    );
  }

  Future<CoreStatus> importConfig(Map<String, dynamic> config, {String meshAuthKey = ''}) async => CoreStatus.fromJson(
    await _call('POST', '/v1/import', body: {'config': config, 'mesh_auth_key': meshAuthKey}) as Map<String, dynamic>,
  );

  Future<MeshInfo> devices() async => MeshInfo.fromJson(await _call('GET', '/v1/devices') as Map<String, dynamic>);

  /// Asks the device at [ip] how to sign in to it; throws when it does not
  /// answer (an older version, a phone, no path).
  Future<PeerInfo> peer(String ip) async => PeerInfo.fromJson(
    await _call('GET', '/v1/devices/peer?ip=${Uri.encodeQueryComponent(ip)}', timeout: const Duration(seconds: 6))
        as Map<String, dynamic>,
  );

  Future<PathInfo> ping(String ip) async =>
      PathInfo.fromJson(await _call('POST', '/v1/devices/ping', body: {'ip': ip}) as Map<String, dynamic>);

  /// [user] (PC\name) adds "may this account sign in" to the checklist.
  Future<RdpStatus> rdp({String user = ''}) async =>
      RdpStatus.fromJson(await _call('GET', '/v1/rdp${_userQuery(user)}') as Map<String, dynamic>);

  Future<RdpStatus> rdpAction(String action, {String user = ''}) async =>
      RdpStatus.fromJson(await _call('POST', '/v1/rdp/$action${_userQuery(user)}') as Map<String, dynamic>);

  static String _userQuery(String user) => user.isEmpty ? '' : '?user=${Uri.encodeQueryComponent(user)}';

  /// Adds share links, another app's config (sing-box, Xray, Clash) or a
  /// subscription URL; returns how many routes came in.
  Future<int> addRoutes(String input) async => (await addRoutesReport(input)).added;

  /// [addRoutes], also saying how many of the routes are kept for chosen
  /// services: a plain proxy (http://, socks5://) added next to another
  /// route is not a rung of the failover ladder.
  ///
  /// serviceIds names those routes, so the screen can offer to use them for
  /// all traffic instead ([setRouteUse]).
  Future<AddReport> addRoutesReport(String input) async =>
      _addReport(await _call('POST', '/v1/routes/custom', body: {'input': input}));

  /// Measures every route of the ladder, also with the VPN off.
  ///
  /// The core takes up to 6 s for every 8 of the [routes] (SpeedDeadline);
  /// this waits that long and a little more (for 64 routes when the number
  /// is not known).
  Future<List<RouteSpeed>> speedTest({int routes = 0}) async {
    final batches = routes <= 0 ? 8 : (routes + 7) ~/ 8;
    final timeout = Duration(seconds: 6 * batches + 15);
    final j = await _call('POST', '/v1/routes/speedtest', timeout: timeout) as Map<String, dynamic>;
    return ((j['results'] as List?) ?? const []).whereType<Map<String, dynamic>>().map(RouteSpeed.fromJson).toList();
  }

  /// What [input] holds - 'routes', 'subscription' or '' - and whether all
  /// of it is stored already. Nothing is added: the app asks before it
  /// offers a link from the clipboard or a QR code.
  Future<({String kind, bool known})> inputKind(String input) async {
    final j = await _call('POST', '/v1/routes/known', body: {'input': input}) as Map<String, dynamic>;
    return (kind: '${j['kind'] ?? ''}', known: j['known'] == true);
  }

  /// Adds a plain proxy by the fields of its form: nothing is packed into a
  /// link, so the password may hold any characters. [services] keeps it for
  /// chosen services; otherwise all traffic may leave through it.
  Future<AddReport> addProxy(ProxyInput proxy, {bool services = false}) async => _addReport(
    await _call(
      'POST',
      '/v1/routes/custom',
      body: {
        'proxy': {...proxy.toJson(), 'services': services},
      },
    ),
  );

  /// Changes a stored proxy in place: the route keeps its id, and with it
  /// its rules, its place in the order and what it is used for. An empty
  /// password keeps the stored one.
  Future<void> editProxy(String id, ProxyInput proxy) =>
      _call('PUT', '/v1/routes/custom/${Uri.encodeComponent(id)}/proxy', body: proxy.toJson());

  static AddReport _addReport(dynamic answer) {
    final j = answer as Map<String, dynamic>;
    final ids = j['service_ids'];
    return (
      added: (j['added'] as num?)?.toInt() ?? 0,
      services: (j['services'] as num?)?.toInt() ?? 0,
      serviceIds: ids is List ? ids.map((e) => '$e').toList() : const <String>[],
    );
  }

  /// What an own route is for: [services] keeps it for the rules that name
  /// it and out of the ladder; [direct] reaches such a route straight from
  /// this device instead of through the VPN.
  Future<void> setRouteUse(String id, {required bool services, bool direct = false}) => _call(
    'PUT',
    '/v1/routes/custom/${Uri.encodeComponent(id)}',
    body: {'services': services, 'direct': direct},
  );

  /// Where traffic through the route comes out; '' asks about the VPN's
  /// own route. Throws with code vpn_off or exit_failed.
  Future<ExitInfo> routeExit(String id) async => ExitInfo.fromJson(
    await _call('POST', '/v1/routes/exit', body: {'id': id}, timeout: const Duration(seconds: 20))
        as Map<String, dynamic>,
  );

  /// The share link and QR code of an own route ([id]) or of a subscription
  /// ([subscription], its URL). The link is the server's secret: ask for it
  /// only when the user wants to pass it on.
  Future<ShareInfo> share({String id = '', String subscription = ''}) async => ShareInfo.fromJson(
    await _call('POST', '/v1/routes/share', body: {'id': id, 'subscription': subscription}) as Map<String, dynamic>,
  );

  Future<void> removeRoute(String id) => _call('DELETE', '/v1/routes/custom/${Uri.encodeComponent(id)}');

  Future<void> removeSubscription(String url) => _call('POST', '/v1/subscriptions/remove', body: {'url': url});

  Future<void> refreshSubscriptions() => _call('POST', '/v1/subscriptions/refresh');

  /// The user's own rule sets with their entries (for export).
  Future<List<OwnRuleSet>> ruleSets() async {
    final j = await _call('GET', '/v1/rule-sets') as Map<String, dynamic>;
    return ((j['rule_sets'] as List?) ?? const []).whereType<Map<String, dynamic>>().map(OwnRuleSet.fromJson).toList();
  }

  /// One own set with its entries (for the editor).
  Future<OwnRuleSet> ruleSet(String id) async =>
      OwnRuleSet.fromJson(await _call('GET', '/v1/rule-sets/${Uri.encodeComponent(id)}') as Map<String, dynamic>);

  /// A new own set; the core checks it and gives it its id.
  Future<OwnRuleSet> createRuleSet(OwnRuleSet set) async =>
      _setOf(await _call('POST', '/v1/rule-sets', body: set.toJson()));

  /// Changes an own set; it keeps its id, switch and route.
  Future<OwnRuleSet> updateRuleSet(String id, OwnRuleSet set) async =>
      _setOf(await _call('PUT', '/v1/rule-sets/${Uri.encodeComponent(id)}', body: set.toJson()));

  Future<void> deleteRuleSet(String id) => _call('DELETE', '/v1/rule-sets/${Uri.encodeComponent(id)}');

  /// An own set made of the relay's set [relayId].
  Future<OwnRuleSet> copyRuleSet(String relayId) async =>
      _setOf(await _call('POST', '/v1/rule-sets/copy', body: {'id': relayId}));

  static OwnRuleSet _setOf(dynamic answer) =>
      OwnRuleSet.fromJson((answer as Map<String, dynamic>)['rule_set'] as Map<String, dynamic>);

  /// Sends the sets read from files ([file] names one, for the report only);
  /// [dryRun] says what would happen without storing anything.
  Future<RuleSetImportReport> importRuleSets(
    List<({String file, Map<String, dynamic> set})> files, {
    bool dryRun = false,
  }) async => RuleSetImportReport.fromJson(
    await _call(
          'POST',
          '/v1/rule-sets/import',
          body: {
            'dry_run': dryRun,
            'sets': [for (final f in files) {'file': f.file, 'set': f.set}],
          },
          timeout: const Duration(seconds: 90),
        )
        as Map<String, dynamic>,
  );

  Future<EnrollmentInfo> enrollment() async =>
      EnrollmentInfo.fromJson(await _call('GET', '/v1/enrollment') as Map<String, dynamic>);

  /// The core may take up to 90 s over a slow or filtered network (the
  /// panel, then its mirrors and the ingress): wait longer than it does.
  /// [server] is the relay's address, [code] the bare connection key, [via]
  /// the ingress addresses a link carried.
  Future<CoreStatus> enroll(
    String code, {
    required String server,
    List<String> via = const [],
    String name = '',
  }) async => CoreStatus.fromJson(
    await _call(
          'POST',
          '/v1/enroll',
          body: {'server': server, 'code': code, if (via.isNotEmpty) 'via': via, 'name': name},
          timeout: const Duration(seconds: 100),
        )
        as Map<String, dynamic>,
  );

  Future<bool> refreshConfig() async =>
      ((await _call('POST', '/v1/config/refresh') as Map<String, dynamic>)['changed']) == true;

  Future<EnrollCode> issueCode() async =>
      EnrollCode.fromJson(await _call('POST', '/v1/enroll-codes') as Map<String, dynamic>);

  /// The last lines of the core and sing-box logs as plain text.
  Future<String> debugLog({int lines = 400}) async {
    _token ??= await _readToken();
    final req = await _http.openUrl('GET', base.resolve('/v1/debug/log?lines=$lines'));
    req.headers.set(HttpHeaders.authorizationHeader, 'Bearer $_token');
    final resp = await req.close().timeout(const Duration(seconds: 20));
    // The core cuts its logs by bytes: a letter split at the start of the
    // tail must not lose the whole log.
    final text = await resp.transform(const Utf8Decoder(allowMalformed: true)).join();
    if (resp.statusCode != HttpStatus.ok) {
      if (resp.statusCode == HttpStatus.unauthorized) _token = null; // read again next time
      throw CoreException('core answered ${resp.statusCode}', status: resp.statusCode);
    }
    return text;
  }

  void close() => _http.close(force: true);
}
