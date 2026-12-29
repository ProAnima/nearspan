import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'linux_user.dart';
import 'models.dart';
import 'windows_user.dart';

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

/// Where the core's API is and the token that lets this app in: the
/// content of an access file (core/access).
typedef CoreAccess = ({Uri base, String token});

/// Talks to nearspan-core's local API (core/api). The port and the token
/// come from the core's access file, read again on every 401 (the core
/// issues new tokens at each start) and whenever nothing answers on the port
/// (a core that restarted may have taken another one, when another program
/// held its own).
class CoreClient {
  CoreClient({
    required this.base,
    required this.tokenFile,
    this.fallbackTokenFile,
    this.tokenSource,
    this.portFromFile = true,
    this.statusTimeout = const Duration(seconds: 8),
  });

  /// How long the state may take to come: the core answers it at once, so
  /// one that takes longer is hung, and the screens must not go on showing
  /// its last answer as the present (AppState.coreNotAnswering).
  final Duration statusTimeout;

  /// The installed Windows service gives every signed-in user an access
  /// file of their own, %ProgramData%\Nearspan\access\<SID>.json, which
  /// only they can read (the Linux service:
  /// `/run/nearspan/access/<uid>.json`); a development core (`nearspan-core run`) writes
  /// api.json into its state in %LOCALAPPDATA%. Which one runs is decided on
  /// every read, not once at start: the app may start (at sign-in, or on a
  /// new computer) before the service has written the file, and must find
  /// it once the service is up.
  factory CoreClient.fromEnvironment() {
    final env = Platform.environment;
    final sep = Platform.pathSeparator;
    final programData = env['ProgramData'] ?? env['PROGRAMDATA'] ?? r'C:\ProgramData';
    final dev = '${env['LOCALAPPDATA'] ?? env['HOME'] ?? '.'}${sep}Nearspan${sep}state';
    final forcedPort = int.tryParse(env['NEARSPAN_CORE_PORT'] ?? '');
    final base = Uri(scheme: 'http', host: '127.0.0.1', port: forcedPort ?? defaultPort);
    final fromFile = forcedPort == null;
    final forced = env['NEARSPAN_STATE'];
    if (forced != null) {
      return CoreClient(
        base: base,
        tokenFile: File('$forced${sep}api.json'),
        fallbackTokenFile: File('$forced${sep}api.token'),
        portFromFile: fromFile,
      );
    }
    final devFile = File('$dev${sep}api.json');
    final uid = linuxUserId();
    if (uid != null) {
      return CoreClient(
        base: base,
        tokenFile: File(linuxAccessFile(uid)),
        fallbackTokenFile: devFile,
        portFromFile: fromFile,
      );
    }
    final sid = Platform.isWindows ? windowsUserSid() : null;
    if (sid == null) return CoreClient(base: base, tokenFile: devFile, portFromFile: fromFile);
    return CoreClient(
      base: base,
      tokenFile: File('$programData${sep}Nearspan${sep}access$sep$sid.json'),
      fallbackTokenFile: devFile,
      portFromFile: fromFile,
    );
  }

  /// The port the core tries first, and the one used with an access file
  /// that names none (a core up to 0.5).
  static const defaultPort = 47321;

  /// Where the core is when its access file names no port.
  final Uri base;

  /// The core's access file, looked at first: {"port": N, "token": "..."},
  /// or a bare token (a core up to 0.5).
  final File tokenFile;

  /// Where it is looked for when [tokenFile] is missing (a development core).
  final File? fallbackTokenFile;

  /// Gives the access file's content instead of the files (macOS: the core
  /// in the system extension hands it to the app); an empty one or an error
  /// means the core is not running.
  final Future<String> Function()? tokenSource;

  /// Whether the port in the access file wins over [base]'s
  /// (NEARSPAN_CORE_PORT turns it off).
  final bool portFromFile;
  final HttpClient _http = HttpClient()..connectionTimeout = const Duration(seconds: 3);
  CoreAccess? _access;

  /// Reads an access file: JSON with the port and the token, or a bare
  /// token (then [base]'s port). Null when it holds no token.
  CoreAccess? parseAccess(String text) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;
    var token = trimmed;
    int? port;
    if (trimmed.startsWith('{')) {
      final Object? j;
      try {
        j = jsonDecode(trimmed);
      } on FormatException {
        return null;
      }
      if (j is! Map) return null;
      token = j['token'] is String ? (j['token'] as String).trim() : '';
      final p = j['port'];
      if (p is int && p > 0 && p < 65536) port = p;
    }
    if (token.isEmpty || token.contains(RegExp(r'[^\x21-\x7e]'))) return null;
    return (base: portFromFile && port != null ? base.replace(port: port) : base, token: token);
  }

  Future<CoreAccess> _readAccess() async {
    final source = tokenSource;
    if (source != null) {
      final String text;
      try {
        text = await source();
      } on Exception {
        throw CoreException('core-not-running');
      }
      return parseAccess(text) ?? (throw CoreException('core-not-running'));
    }
    for (final f in [tokenFile, ?fallbackTokenFile]) {
      try {
        final access = parseAccess(await f.readAsString());
        if (access != null) return access;
      } on FileSystemException {
        continue;
      }
    }
    throw CoreException('core-not-running');
  }

  /// Nothing listens on the port: WSAECONNREFUSED or ERROR_CONNECTION_REFUSED
  /// (Windows, the text in the system's language), ECONNREFUSED (Linux,
  /// Android; 61 on Apple).
  static bool _refused(SocketException e) =>
      const {10061, 1225, 111, 61}.contains(e.osError?.errorCode) || e.message.contains('refused');

  Future<dynamic> _call(
    String method,
    String path, {
    Object? body,
    bool retried = false,
    Duration timeout = const Duration(seconds: 35),
  }) async {
    final access = _access ??= await _readAccess();
    final int statusCode;
    final String text;
    // Every way the exchange can fail ends as a CoreException, so the screen
    // that asked always has something to show (a core that dropped the
    // connection mid-answer used to leave the button doing nothing).
    try {
      final req = await _http.openUrl(method, access.base.resolve(path));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${access.token}');
      if (body != null) {
        req.headers.contentType = ContentType.json;
        req.write(jsonEncode(body));
      }
      final resp = await req.close().timeout(timeout);
      statusCode = resp.statusCode;
      text = await resp.transform(utf8.decoder).join().timeout(timeout);
    } on SocketException catch (e) {
      // Nothing listens (refused) or the core went away mid-request.
      if (_refused(e)) {
        // The core may be back on another port: the file says, once.
        _access = null;
        if (!retried) return _call(method, path, body: body, retried: true, timeout: timeout);
        throw CoreException('core-not-running');
      }
      _access = null; // the next call reads the file again
      throw CoreException('core-connection: ${e.message}');
    } on TimeoutException {
      throw CoreException('core-timeout');
    } on HttpException catch (e) {
      // The core went away mid-answer: the next call reads the file again
      // (not this one: the request may have been carried out).
      _access = null;
      throw CoreException('core-connection: ${e.message}');
    }
    if (statusCode == 401) {
      _access = null;
      if (!retried) return _call(method, path, body: body, retried: true, timeout: timeout);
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

  Future<CoreStatus> status() async =>
      CoreStatus.fromJson(await _call('GET', '/v1/status', timeout: statusTimeout) as Map<String, dynamic>);

  Future<CoreStatus> connect() async => CoreStatus.fromJson(await _call('POST', '/v1/connect') as Map<String, dynamic>);

  Future<CoreStatus> disconnect() async =>
      CoreStatus.fromJson(await _call('POST', '/v1/disconnect') as Map<String, dynamic>);

  Future<LocalSettings> settings() async =>
      LocalSettings.fromJson(await _call('GET', '/v1/settings') as Map<String, dynamic>);

  Future<LocalSettings> updateSettings(LocalSettings next) async =>
      LocalSettings.fromJson(await _call('PUT', '/v1/settings', body: next.toJson()) as Map<String, dynamic>);

  /// The person closed the message about a previous install number: the core
  /// does not name it to this user again.
  Future<void> closePreviousInstallId(String id) => _call('POST', '/v1/install-id/close', body: {'id': id});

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

  /// A copy of the person's data (nearspan.data/v1): an administrator's on
  /// a shared Windows computer.
  Future<Map<String, dynamic>> exportData() async => await _call('GET', '/v1/data') as Map<String, dynamic>;

  /// Deletes the person's data, as on a fresh install.
  Future<void> eraseData() => _call('POST', '/v1/data/erase');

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

  /// Crashes of the core not asked about yet, the oldest first.
  Future<List<CrashReportInfo>> crashReports() async {
    final j = await _call('GET', '/v1/crash-reports') as Map<String, dynamic>;
    return [for (final r in (j['reports'] as List<dynamic>? ?? const [])) CrashReportInfo.fromJson(r as Map<String, dynamic>)];
  }

  /// One crash report with its raw text.
  Future<CrashReportInfo> crashReport(String id) async =>
      CrashReportInfo.fromJson(await _call('GET', '/v1/crash-reports/${Uri.encodeComponent(id)}') as Map<String, dynamic>);

  /// Sent, or the person did not want it sent.
  Future<void> removeCrashReport(String id) => _call('DELETE', '/v1/crash-reports/${Uri.encodeComponent(id)}');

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
    final access = _access ??= await _readAccess();
    final HttpClientResponse resp;
    try {
      final req = await _http.openUrl('GET', access.base.resolve('/v1/debug/log?lines=$lines'));
      req.headers.set(HttpHeaders.authorizationHeader, 'Bearer ${access.token}');
      resp = await req.close().timeout(const Duration(seconds: 20));
    } on SocketException catch (e) {
      if (_refused(e)) _access = null; // read again next time
      rethrow;
    }
    // The core cuts its logs by bytes: a letter split at the start of the
    // tail must not lose the whole log.
    final text = await resp.transform(const Utf8Decoder(allowMalformed: true)).join();
    if (resp.statusCode != HttpStatus.ok) {
      if (resp.statusCode == HttpStatus.unauthorized) _access = null; // read again next time
      throw CoreException('core answered ${resp.statusCode}', status: resp.statusCode);
    }
    return text;
  }

  void close() => _http.close(force: true);
}
