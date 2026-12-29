// Mirrors the JSON of the core's local API (core/api, core/service).

DateTime? _time(Object? v) {
  if (v is! String || v.isEmpty || v.startsWith('0001-')) return null;
  return DateTime.tryParse(v)?.toLocal();
}

int _int(Object? v) => v is num ? v.toInt() : 0;
String _str(Object? v) => v is String ? v : '';
List<Map<String, dynamic>> _list(Object? v) => v is List ? v.whereType<Map<String, dynamic>>().toList() : const [];

enum Mode { starting, primary, reserve, reconnecting, pinned, off }

Mode _mode(String v) => switch (v) {
  'primary' => Mode.primary,
  'reserve' => Mode.reserve,
  'reconnecting' => Mode.reconnecting,
  'pinned' => Mode.pinned,
  'starting' => Mode.starting,
  _ => Mode.off,
};

enum Health { unknown, up, down }

/// Where the traffic of the rules sent to a group goes right now (its own
/// failover, apart from the VPN's).
class GroupState {
  GroupState.fromJson(Map<String, dynamic> j)
    : id = _str(j['id']),
      mode = _mode(_str(j['mode'])),
      active = _str(j['active']);
  final String id;
  final Mode mode;
  final String active;
}

/// What a group does when none of its routes answers.
enum WhenDown {
  /// Go on to the next groups in their order, and come back once the group
  /// works again.
  next,

  /// Keep to the group (with the kill switch on, the internet waits).
  wait,
}

/// A group of routes the user treats as one choice, a country say (core
/// contract.RouteGroup).
class RouteGroup {
  const RouteGroup({
    required this.id,
    required this.label,
    this.country = '',
    this.auto = false,
    this.routes = const [],
    this.whenDown = WhenDown.next,
  });

  RouteGroup.fromJson(Map<String, dynamic> j)
    : id = _str(j['id']),
      label = _str(j['label']),
      country = _str(j['country']),
      auto = j['auto'] == true,
      routes = _strings(j['routes']),
      whenDown = j['when_down'] == 'wait' ? WhenDown.wait : WhenDown.next;

  /// "g-" and ten hex digits.
  final String id;
  final String label;

  /// The ISO 3166 code of a group made by country; empty for one the user
  /// made.
  final String country;

  /// New routes of [country] join the group.
  final bool auto;

  /// Route ids in priority order.
  final List<String> routes;
  final WhenDown whenDown;

  RouteGroup copyWith({String? label, List<String>? routes, WhenDown? whenDown, bool? auto}) => RouteGroup(
    id: id,
    label: label ?? this.label,
    country: country,
    auto: auto ?? this.auto,
    routes: routes ?? this.routes,
    whenDown: whenDown ?? this.whenDown,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    if (country.isNotEmpty) 'country': country,
    if (auto) 'auto': true,
    'routes': routes,
    if (whenDown == WhenDown.wait) 'when_down': 'wait',
  };

  @override
  bool operator ==(Object other) =>
      other is RouteGroup &&
      other.id == id &&
      other.label == label &&
      other.country == country &&
      other.auto == auto &&
      other.whenDown == whenDown &&
      _sameList(other.routes, routes);

  @override
  int get hashCode => Object.hash(id, label, country, auto, whenDown, Object.hashAll(routes));
}

bool _sameList(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// The flag of an ISO 3166 code ("PL" -> 🇵🇱); empty for anything else.
String countryFlag(String code) {
  if (code.length != 2) return '';
  final up = code.toUpperCase();
  final a = up.codeUnitAt(0), b = up.codeUnitAt(1);
  if (a < 0x41 || a > 0x5A || b < 0x41 || b > 0x5A) return '';
  return String.fromCharCodes([0x1F1E6 + a - 0x41, 0x1F1E6 + b - 0x41]);
}

class RouteStatus {
  RouteStatus.fromJson(Map<String, dynamic> j)
    : id = _str(j['id']),
      health = switch (_str(j['health'])) {
        'up' => Health.up,
        'down' => Health.down,
        _ => Health.unknown,
      },
      latencyMs = _int(j['latency']) ~/ 1000000,
      active = j['active'] == true,
      lastCheck = _time(j['last_check']);

  final String id;
  final Health health;
  final int latencyMs;
  final bool active;
  final DateTime? lastCheck;
}

class FailoverSnapshot {
  FailoverSnapshot.fromJson(Map<String, dynamic> j)
    : mode = _mode(_str(j['mode'])),
      active = _str(j['active']),
      reserveSince = _time(j['reserve_since']),
      attempt = _int(j['attempt']),
      nextAttemptAt = _time(j['next_attempt_at']),
      routes = _list(j['routes']).map(RouteStatus.fromJson).toList();

  /// The route in use was pinned by hand and does not answer: the core stays
  /// on it, so nothing gets through.
  bool get pinnedDown => mode == Mode.pinned && routes.any((r) => r.id == active && r.health == Health.down);

  const FailoverSnapshot.empty()
    : mode = Mode.off,
      active = '',
      reserveSince = null,
      attempt = 0,
      nextAttemptAt = null,
      routes = const [];

  final Mode mode;
  final String active;
  final DateTime? reserveSince;
  final int attempt;
  final DateTime? nextAttemptAt;
  final List<RouteStatus> routes;
}

class RouteInfo {
  RouteInfo.fromJson(Map<String, dynamic> j)
    : id = _str(j['id']),
      label = _str(j['label']),
      custom = j['custom'] == true,
      source = _str(j['source']),
      protocol = _str(j['protocol']),
      error = _str(j['error']),
      services = j['services'] == true,
      throughVpn = j['through_vpn'] == true,
      local = j['local'] == true,
      tcpOnly = j['tcp_only'] == true,
      country = _str(j['country']),
      group = _str(j['group']);
  final String id;
  final String label;

  /// The ISO 3166 code of the route's country ("PL"), as the core reads it
  /// from the label or the user gave it; empty when not known.
  final String country;

  /// The id of the group the route is in; empty for none.
  final String group;

  /// The route carries no UDP (an HTTP proxy, a SOCKS5 proxy whose server is
  /// not known to carry any): while it is in use, applications' UDP is
  /// refused at once and they fall back to TCP.
  final bool tcpOnly;

  /// Why an own route is left out of the ladder (the core cannot build it);
  /// empty for a route in use.
  final String error;

  /// Kept for chosen services: outside the failover ladder, used only by
  /// the rules and rule sets that name it (a bought proxy).
  final bool services;

  /// Such a route is reached through the VPN's own route.
  final bool throughVpn;

  /// Its server is this device or the local network: always reached directly.
  final bool local;

  /// vless, hysteria2, amneziawg, ...
  final String protocol;

  /// The user's own route (a pasted link or a subscription), after ours.
  final bool custom;

  /// Subscription URL the route came from; empty for a pasted link.
  final String source;
}

enum RuleAction { direct, proxy, block }

RuleAction _action(String v) => switch (v) {
  'proxy' => RuleAction.proxy,
  'block' => RuleAction.block,
  _ => RuleAction.direct,
};

/// A rule set as the status lists it: one of the user's own ([own]) or the
/// relay's. The entries of an own set come from CoreClient.ruleSet.
class RuleSetInfo {
  RuleSetInfo.fromJson(Map<String, dynamic> j)
    : id = _str(j['id']),
      label = _str(j['label']),
      action = _action(_str(j['action'])),
      count = _int(j['count']),
      enabled = j['enabled'] == true,
      route = _str(j['route']),
      group = _str(j['group']),
      own = j['source'] == 'own';
  final String id;
  final String label;
  final RuleAction action;
  final int count;
  final bool enabled;

  /// The route the user gave the set; empty for the VPN's own route.
  final String route;

  /// The group of routes the user gave the set (instead of a route).
  final String group;

  /// The user's own set (made here or imported); otherwise the relay's,
  /// which can be switched and routed but not changed.
  final bool own;
}

/// One of the user's own rule sets with its entries (core/contract
/// OwnRuleSet): domains in punycode, addresses as CIDRs.
class OwnRuleSet {
  const OwnRuleSet({
    this.id = '',
    required this.name,
    required this.action,
    this.domains = const [],
    this.ips = const [],
    this.apps = const [],
  });

  OwnRuleSet.fromJson(Map<String, dynamic> j)
    : id = _str(j['id']),
      name = _str(j['name']),
      action = _action(_str(j['action'])),
      domains = _strings(j['domains']),
      ips = _strings(j['ips']),
      apps = _strings(j['apps']);

  final String id;
  final String name;
  final RuleAction action;
  final List<String> domains;
  final List<String> ips;

  /// Windows programs ("Steam.exe") and Android packages
  /// ("com.example.bank", "com.example.*").
  final List<String> apps;

  int get count => domains.length + ips.length + apps.length;

  /// The body the core takes to create or change a set (it gives the id).
  Map<String, dynamic> toJson() => {
    'name': name,
    'action': action.name,
    'domains': domains,
    'ips': ips,
    'apps': apps,
  };
}

List<String> _strings(Object? v) => v is List ? v.whereType<String>().toList() : const [];

/// A set an import added or updated.
typedef ImportedSet = ({String file, String id, String name});

/// A file an import skipped: the core's code (set_domain, ...) or the
/// app's own (too_large, unreadable, json), and the entry at fault.
typedef SkippedSet = ({String file, String code, String entry});

/// What came of an import, file by file.
class RuleSetImportReport {
  const RuleSetImportReport({this.added = const [], this.updated = const [], this.skipped = const []});

  RuleSetImportReport.fromJson(Map<String, dynamic> j)
    : added = _list(j['added']).map(_imported).toList(),
      updated = _list(j['updated']).map(_imported).toList(),
      skipped = [
        for (final r in _list(j['rejected'])) (file: _str(r['file']), code: _str(r['code']), entry: _str(r['entry'])),
      ];

  static ImportedSet _imported(Map<String, dynamic> j) => (file: _str(j['file']), id: _str(j['id']), name: _str(j['name']));

  final List<ImportedSet> added;
  final List<ImportedSet> updated;
  final List<SkippedSet> skipped;

  /// The same report with the files the app skipped before asking the core.
  RuleSetImportReport withSkipped(List<SkippedSet> more) =>
      RuleSetImportReport(added: added, updated: updated, skipped: [...more, ...skipped]);
}

/// One crash of the core as it keeps it (GET /v1/crash-reports); [text]
/// is raw, only when read one by one, and is cleaned before it is shown.
class CrashReportInfo {
  CrashReportInfo({required this.id, required this.time, this.text = ''});
  CrashReportInfo.fromJson(Map<String, dynamic> j)
    : id = _str(j['id']),
      time = _time(j['time']) ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      text = _str(j['text']);

  final String id;
  final DateTime time;
  final String text;
}

class CoreStatus {
  CoreStatus.fromJson(Map<String, dynamic> j)
    : enrolled = j['enrolled'] == true,
      connected = j['connected'] == true,
      deviceName = _str((j['device'] as Map<String, dynamic>?)?['name']),
      routes = _list(j['routes']).map(RouteInfo.fromJson).toList(),
      serviceRoutes = _list(j['service_routes']).map(RouteInfo.fromJson).toList(),
      ruleSets = _list(j['rule_sets']).map(RuleSetInfo.fromJson).toList(),
      failover = j['failover'] is Map<String, dynamic>
          ? FailoverSnapshot.fromJson(j['failover'] as Map<String, dynamic>)
          : const FailoverSnapshot.empty(),
      lastError = _str(j['last_error']),
      wanted = j['wanted'] == true,
      starting = j['starting'] == true,
      nextRetryAt = _time(j['next_retry_at']),
      meshOnly = j['mesh_only'] == true,
      blocking = j['blocking'] == true,
      failOpen = j['fail_open'] == true,
      adapterStuck = j['adapter_stuck'] == true,
      notRecovering = j['not_recovering'] == true,
      dnsError = _str(j['dns_error']),
      killSwitchError = _str(j['kill_switch_error']),
      routeTakenBy = _str(j['route_taken_by']),
      canConnect = j['can_connect'] != false,
      network = _str(j['network']).isEmpty ? 'relay' : _str(j['network']),
      quickMode = _str(j['mode']).isEmpty ? 'rules' : _str(j['mode']),
      wifi = _str(j['wifi']),
      wifiError = _str(j['wifi_error']),
      wifiOpen = j['wifi_open'] == true,
      wifiLockdown = j['wifi_lockdown'] == true,
      trustedNetwork = _str(j['trusted_network']),
      crashReports = (j['crash_reports'] as num?)?.toInt() ?? 0,
      crashReportNewest = _str(j['crash_report_newest']),
      stateReset = j['state_reset'] is List ? (j['state_reset'] as List).whereType<String>().toList() : const [],
      selectedGroup = _str(j['selected_group']),
      groups = _list(j['groups']).map(GroupState.fromJson).toList();

  /// The group of routes the VPN keeps to; empty for all routes.
  final String selectedGroup;

  /// Where the traffic of the rules sent to a group goes right now.
  final List<GroupState> groups;

  /// The quick mode of this session: rules, global (everything through the
  /// VPN) or direct (everything direct but the private network).
  final String quickMode;

  /// The Wi-Fi network the device is on, as the core knows it (only while
  /// there are trusted networks); [wifiError] why it could not be read.
  final String wifi;
  final String wifiError;

  /// The device is on [wifi] without a password: it is not trusted, even if
  /// it is on the list.
  final bool wifiOpen;

  /// Android's always-on VPN blocks connections without it: no trusted
  /// network pauses the VPN.
  final bool wifiLockdown;

  /// Crashes of the core the app has not asked about yet (ui/crash_report.dart).
  final int crashReports;

  /// The id of the newest crash report waiting (see [crashReports]).
  final String crashReportNewest;

  /// The saved files the core could not read at its start (settings,
  /// relay_config, device): it started without them and kept a copy.
  final List<String> stateReset;

  /// The VPN is paused because the device is on this trusted Wi-Fi network.
  /// It stays wanted and comes back on another network.
  final String trustedNetwork;

  /// Paused on a trusted Wi-Fi ([trustedNetwork]).
  bool get trustedPause => trustedNetwork.isNotEmpty && !connected;

  /// Connected in the quick mode "all direct": the VPN runs but protects
  /// nothing; every screen says so.
  bool get allDirect => connected && quickMode == 'direct';

  /// Enrolled with a Nearspan Relay (by code).
  final bool enrolled;

  /// There is a route to connect through (the relay's or the user's own).
  final bool canConnect;

  /// The private network: relay, headscale, tailscale or none.
  final String network;
  final bool connected;

  /// The user asked to be connected; with connected == false the core is
  /// retrying the start (next attempt at nextRetryAt).
  final bool wanted;
  final DateTime? nextRetryAt;

  /// A start of the VPN is under way right now (the adapter is coming up),
  /// as opposed to waiting for the next retry.
  final bool starting;

  /// The VPN is off but the private network runs: RDP still works.
  final bool meshOnly;

  /// The kill switch holds the internet closed until the VPN is back.
  final bool blocking;

  /// Every route is down and the kill switch is off: traffic goes direct.
  final bool failOpen;

  /// The VPN is wanted and cannot start: the system does not let go of an
  /// earlier connection's network adapter. As a rule only a restart of the
  /// computer ends that.
  final bool adapterStuck;

  /// A server of the VPN answers, but nothing goes through the VPN, and
  /// starting it anew did not help.
  final bool notRecovering;

  /// While the VPN runs, names do not resolve on the device the way apps ask
  /// for them, so sites do not open although the route answers; the core's
  /// reason, for the log. Empty while names resolve.
  final String dnsError;

  /// Connected, and names do not resolve (see [dnsError]).
  bool get dnsFailing => connected && dnsError.isNotEmpty;

  /// The kill switch could not be set (the VPN itself still works).
  final String killSwitchError;

  /// The adapter that carries the device's traffic instead of the VPN's
  /// own while the VPN runs (most likely another VPN); '' while it is ours.
  final String routeTakenBy;
  final String deviceName;
  final List<RouteInfo> routes;

  /// Own routes kept for chosen services (not in [routes]).
  final List<RouteInfo> serviceRoutes;
  final List<RuleSetInfo> ruleSets;
  final FailoverSnapshot failover;

  /// Every route a rule can name: the ladder, then the ones kept for
  /// chosen services.
  List<RouteInfo> get allRoutes => [...routes, ...serviceRoutes];
  final String lastError;

  /// The effective state shown on the big button.
  Mode get mode => connected ? failover.mode : Mode.off;

  /// Connected, or trying to connect: the big button stops it. Paused on a
  /// trusted Wi-Fi is not: the button connects (the person's press wins
  /// until the network changes).
  bool get active => connected || (wanted && !trustedPause);

  String labelFor(String routeId) => allRoutes
      .firstWhere((r) => r.id == routeId, orElse: () => RouteInfo.fromJson({'id': routeId, 'label': routeId}))
      .label;
}

enum RuleKind { domain, ip, app }

class LocalRule {
  const LocalRule({required this.kind, required this.value, required this.action, this.route = '', this.group = ''});

  LocalRule.fromJson(Map<String, dynamic> j)
    : kind = switch (_str(j['kind'])) {
        'ip' => RuleKind.ip,
        'app' => RuleKind.app,
        _ => RuleKind.domain,
      },
      value = _str(j['value']),
      action = _action(_str(j['action'])),
      route = _str(j['route']),
      group = _str(j['group']);

  final RuleKind kind;
  final String value;
  final RuleAction action;

  /// With the proxy action: the one route this traffic takes (its id);
  /// empty for whichever route the VPN is on.
  final String route;

  /// With the proxy action, instead of [route]: the group of routes this
  /// traffic takes, with a failover of its own.
  final String group;

  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    'value': value,
    'action': action.name,
    if (route.isNotEmpty && action == RuleAction.proxy) 'route': route,
    // One of the two: a route wins over a group.
    if (group.isNotEmpty && route.isEmpty && action == RuleAction.proxy) 'group': group,
  };
}

class ExtraRoute {
  ExtraRoute.fromJson(Map<String, dynamic> j)
    : id = _str(j['id']),
      label = _str(j['label']),
      source = _str(j['source']),
      services = j['services'] == true,
      direct = j['direct'] == true,
      proxy = j['proxy'] is Map<String, dynamic> ? ProxyFields.fromJson(j['proxy'] as Map<String, dynamic>) : null;
  final String id;
  final String label;
  final String source;

  /// Kept for chosen services (see [RouteInfo.services]).
  final bool services;

  /// Such a route is reached directly rather than through the VPN.
  final bool direct;

  /// The fields of the proxy form, when the route is a plain proxy that can
  /// be edited; null for every other route.
  final ProxyFields? proxy;
}

/// A stored proxy as its form shows it (GET /v1/settings). The core never
/// sends the password, only whether there is one.
class ProxyFields {
  ProxyFields.fromJson(Map<String, dynamic> j)
    : type = _str(j['type']),
      host = _str(j['host']),
      port = _int(j['port']),
      username = _str(j['username']),
      hasPassword = j['has_password'] == true;

  /// socks5, http or https.
  final String type;
  final String host;
  final int port;
  final String username;
  final bool hasPassword;
}

/// A proxy as its form sends it (POST /v1/routes/custom, PUT
/// /v1/routes/custom/{id}/proxy). When a proxy is edited, an empty
/// [password] keeps the stored one.
class ProxyInput {
  const ProxyInput({
    required this.type,
    required this.host,
    required this.port,
    this.username = '',
    this.password = '',
    this.name = '',
  });
  final String type;
  final String host;
  final int port;
  final String username;
  final String password;
  final String name;

  Map<String, dynamic> toJson() => {
    'type': type,
    'host': host,
    'port': port,
    'username': username,
    'password': password,
    'name': name,
  };
}

/// What a site sees of traffic that leaves through a route (POST
/// /v1/routes/exit).
class ExitInfo {
  ExitInfo.fromJson(Map<String, dynamic> j)
    : ip = _str(j['ip']),
      country = _str(j['country']),
      latencyMs = _int(j['latency_ms']);
  final String ip;

  /// Two-letter country code of the address; may be empty.
  final String country;
  final int latencyMs;
}

/// An own route or a subscription to pass on (POST /v1/routes/share).
class ShareInfo {
  ShareInfo.fromJson(Map<String, dynamic> j)
    : label = _str(j['label']),
      link = _str(j['link']),
      qr = ((j['qr'] as List?) ?? const []).whereType<String>().toList();
  final String label;

  /// The share link (a .conf for WireGuard, the URL of a subscription). It
  /// holds the server's secret.
  final String link;

  /// The link as a QR code: rows of '1' (dark) and '0'. Empty when the link
  /// is too long for a code.
  final List<String> qr;
}

class Subscription {
  Subscription.fromJson(Map<String, dynamic> j)
    : url = _str(j['url']),
      updatedAt = _int(j['updated_at']) == 0 ? null : DateTime.fromMillisecondsSinceEpoch(_int(j['updated_at']) * 1000),
      error = _str(j['error']),
      upload = _bounded(j['upload'], _maxBytes),
      download = _bounded(j['download'], _maxBytes),
      total = _bounded(j['total'], _maxBytes),
      expire = _bounded(j['expire'], _maxExpire) == 0
          ? null
          : DateTime.fromMillisecondsSinceEpoch(_bounded(j['expire'], _maxExpire) * 1000, isUtc: true).toLocal();

  // The core drops values past these; a settings file written before that
  // must still load, so they are checked here too (0 = not reported).
  static const _maxBytes = 9007199254740992; // 8 PiB
  static const _maxExpire = 253402300799; // 9999-12-31 23:59:59 UTC

  static int _bounded(Object? v, int max) => v is num && v >= 0 && v <= max ? v.toInt() : 0;
  final String url;
  final DateTime? updatedAt;
  final String error;

  /// Traffic as the provider reported it at the last update (bytes); 0 when
  /// it did not say.
  final int upload;
  final int download;
  final int total;

  /// When the plan ends, if the provider said.
  final DateTime? expire;

  int get used => upload + download;

  /// The share of the plan used, 0..1; null without a total.
  double? get usedShare => total > 0 ? (used / total).clamp(0.0, 1.0) : null;

  /// Near its end: nine tenths of the traffic used, or a week or less left.
  bool nearEnd(DateTime now) =>
      (usedShare ?? 0) >= 0.9 || (expire != null && expire!.difference(now) <= const Duration(days: 7));

  /// Out of traffic or past its end.
  bool ended(DateTime now) => (total > 0 && used >= total) || (expire != null && !expire!.isAfter(now));
}

class LocalSettings {
  const LocalSettings({
    this.rules = const [],
    this.ruleSets = const {},
    this.ruleSetRoutes = const {},
    this.pinnedRoute = '',
    this.killSwitch = true,
    this.autoConnect = true,
    this.meshAlways = true,
    this.extraRoutes = const [],
    this.subscriptions = const [],
    this.updateChannel = '',
    this.statisticsEnabled = false,
    this.statisticsAsked = '',
    this.serverReports = true,
    this.routeOrder = const [],
    this.folderSource = '',
    this.folders = const [],
    this.deviceMarks = const {},
    this.deviceGroups = const [],
    this.trustedWifi = const [],
    this.routeGroups = const [],
    this.ruleSetGroups = const {},
    this.selectedGroup = '',
    this.installId = '',
    this.previousInstallIds = const [],
    bool sendGroups = false,
  }) : _sendGroups = sendGroups;

  LocalSettings.fromJson(Map<String, dynamic> j)
    : rules = _list(j['rules']).map(LocalRule.fromJson).toList(),
      ruleSets = {
        for (final e in ((j['rule_sets'] as Map<String, dynamic>?) ?? const {}).entries)
          if (e.value is bool) e.key: e.value as bool,
      },
      ruleSetRoutes = {
        for (final e in ((j['rule_set_routes'] as Map<String, dynamic>?) ?? const {}).entries)
          if (e.value is String) e.key: e.value as String,
      },
      pinnedRoute = _str(j['pinned_route']),
      killSwitch = j['kill_switch'] != false,
      autoConnect = j['auto_connect'] != false,
      meshAlways = j['mesh_always'] != false,
      extraRoutes = _list(j['extra_routes']).map(ExtraRoute.fromJson).toList(),
      subscriptions = _list(j['subscriptions']).map(Subscription.fromJson).toList(),
      updateChannel = _str(j['update_channel']),
      // A core up to 0.7 sends no_stats and stats_asked instead.
      statisticsEnabled = j['statistics.enabled'] is bool
          ? j['statistics.enabled'] == true
          : j['stats_asked'] == true && j['no_stats'] != true,
      statisticsAsked = j['statistics.asked'] is String
          ? j['statistics.asked'] as String
          : (j['stats_asked'] == true ? isoDay(DateTime.now()) : ''),
      serverReports = j['server_reports'] != false,
      routeOrder = ((j['route_order'] as List?) ?? const []).whereType<String>().toList(),
      folderSource = _str(j['folder_source']),
      folders = _list(j['folders']).map(DeviceFolder.fromJson).toList(),
      deviceMarks = {
        for (final e in ((j['device_marks'] as Map<String, dynamic>?) ?? const {}).entries)
          if (e.value is Map<String, dynamic>) e.key: DeviceMark.fromJson(e.value as Map<String, dynamic>),
      },
      deviceGroups = ((j['device_groups'] as List?) ?? const []).whereType<String>().toList(),
      trustedWifi = ((j['trusted_wifi'] as List?) ?? const []).whereType<String>().toList(),
      routeGroups = _list(j['route_groups']).map(RouteGroup.fromJson).toList(),
      ruleSetGroups = {
        for (final e in ((j['rule_set_groups'] as Map<String, dynamic>?) ?? const {}).entries)
          if (e.value is String) e.key: e.value as String,
      },
      selectedGroup = _str(j['selected_group']),
      installId = _str(j['install_id']),
      previousInstallIds = ((j['previous_install_ids'] as List?) ?? const []).whereType<String>().toList(),
      _sendGroups = false;

  /// The groups of routes, in the user's order.
  final List<RouteGroup> routeGroups;

  /// Rule set id -> the group the set goes through. An empty group takes
  /// the set off its group.
  final Map<String, String> ruleSetGroups;

  /// The group the VPN keeps to; empty for all routes. Read only here:
  /// changed through /v1/routes/group, as the pin through /v1/routes/pin.
  final String selectedGroup;

  /// The install's random number (ProAnima Brand `stat-number`), empty when
  /// the core names none (an earlier version). It comes with the settings
  /// but is not one: never sent back.
  final String installId;

  /// The numbers replaced because the statistics were turned off, the latest
  /// first, as this core knows them. The screens show
  /// AppState.previousInstallIds.
  final List<String> previousInstallIds;

  /// The groups were changed here and go to the core with the next save.
  /// Otherwise they are not sent: a copy read before a subscription refresh
  /// must not take back the routes that refresh put in a group.
  final bool _sendGroups;

  final List<LocalRule> rules;
  final Map<String, bool> ruleSets;

  /// Rule set id -> the route the set goes through. An empty route takes
  /// the set off its route (the core only ever adds to this map).
  final Map<String, String> ruleSetRoutes;
  final String pinnedRoute;
  final bool killSwitch;
  final bool autoConnect;

  /// Keep the private network up while the VPN is off (RDP stays reachable).
  final bool meshAlways;

  /// Read-only here: changed through /v1/routes/custom and /v1/subscriptions.
  final List<ExtraRoute> extraRoutes;
  final List<Subscription> subscriptions;

  /// ProAnima Hub channel: '' (stable) or 'beta'.
  final String updateChannel;

  /// `statistics.enabled`: the person agreed to the anonymous usage
  /// statistics (ProAnima Brand, off by default).
  final bool statisticsEnabled;

  /// `statistics.asked`: the day the person answered the statistics
  /// question (ISO 8601), empty until then; until then nothing is sent
  /// (rule stat-consent).
  final String statisticsAsked;

  bool get statsAsked => statisticsAsked.isNotEmpty;

  /// The statistics go to ProAnima Hub: asked, and the answer was yes.
  bool get statsOn => statsAsked && statisticsEnabled;

  /// Route reports to the relay that issued the config (ProAnima Brand
  /// setting `server_reports`, on by default).
  final bool serverReports;

  /// The user's failover priority (route ids).
  final List<String> routeOrder;

  /// relay or local ('' lets the core pick).
  final String folderSource;

  /// This device's own device folders.
  final List<DeviceFolder> folders;

  /// What the user keeps about the devices of the private network, by
  /// device name: their own name, a note, a star and groups. Only on this
  /// device.
  final Map<String, DeviceMark> deviceMarks;

  /// The user's device groups, in their order; a device may be in several.
  final List<String> deviceGroups;

  /// Wi-Fi networks where the VPN is not needed: on one of them it turns
  /// off, on any other network on.
  final List<String> trustedWifi;

  LocalSettings copyWith({
    List<LocalRule>? rules,
    Map<String, bool>? ruleSets,
    Map<String, String>? ruleSetRoutes,
    bool? killSwitch,
    bool? autoConnect,
    bool? meshAlways,
    String? updateChannel,
    bool? statisticsEnabled,
    String? statisticsAsked,
    bool? serverReports,
    List<String>? routeOrder,
    String? folderSource,
    List<DeviceFolder>? folders,
    Map<String, DeviceMark>? deviceMarks,
    List<String>? deviceGroups,
    List<String>? trustedWifi,
    List<RouteGroup>? routeGroups,
    Map<String, String>? ruleSetGroups,
  }) => LocalSettings(
    rules: rules ?? this.rules,
    ruleSets: ruleSets ?? this.ruleSets,
    ruleSetRoutes: ruleSetRoutes ?? this.ruleSetRoutes,
    pinnedRoute: pinnedRoute,
    killSwitch: killSwitch ?? this.killSwitch,
    autoConnect: autoConnect ?? this.autoConnect,
    meshAlways: meshAlways ?? this.meshAlways,
    extraRoutes: extraRoutes,
    subscriptions: subscriptions,
    updateChannel: updateChannel ?? this.updateChannel,
    statisticsEnabled: statisticsEnabled ?? this.statisticsEnabled,
    statisticsAsked: statisticsAsked ?? this.statisticsAsked,
    serverReports: serverReports ?? this.serverReports,
    routeOrder: routeOrder ?? this.routeOrder,
    folderSource: folderSource ?? this.folderSource,
    folders: folders ?? this.folders,
    deviceMarks: deviceMarks ?? this.deviceMarks,
    deviceGroups: deviceGroups ?? this.deviceGroups,
    trustedWifi: trustedWifi ?? this.trustedWifi,
    routeGroups: routeGroups ?? this.routeGroups,
    ruleSetGroups: ruleSetGroups ?? this.ruleSetGroups,
    selectedGroup: selectedGroup,
    installId: installId,
    previousInstallIds: previousInstallIds,
    sendGroups: _sendGroups || routeGroups != null,
  );

  /// The user's routes and subscriptions are left out on purpose: the core
  /// keeps fields that are not sent, so a stale copy here can never undo a
  /// subscription refresh that happened in the meantime. So are the pin and
  /// the selected group (each has its own call; a stale one sent here would
  /// undo a choice made meanwhile, and the two together are refused) and
  /// the groups unless they were changed here.
  Map<String, dynamic> toJson() => {
    'rules': rules.map((r) => r.toJson()).toList(),
    'rule_sets': ruleSets,
    'rule_set_routes': ruleSetRoutes,
    'rule_set_groups': ruleSetGroups,
    if (_sendGroups) 'route_groups': routeGroups.map((g) => g.toJson()).toList(),
    'kill_switch': killSwitch,
    'auto_connect': autoConnect,
    'mesh_always': meshAlways,
    'update_channel': updateChannel,
    'statistics.enabled': statisticsEnabled,
    if (statisticsAsked.isNotEmpty) 'statistics.asked': statisticsAsked,
    'server_reports': serverReports,
    'route_order': routeOrder,
    'folder_source': folderSource,
    'folders': folders.map((f) => f.toJson()).toList(),
    'device_marks': {
      for (final e in deviceMarks.entries)
        if (!e.value.isEmpty) e.key: e.value.toJson(),
    },
    'device_groups': deviceGroups,
    'trusted_wifi': trustedWifi,
  };
}

/// The updater's state (GET /v1/update).
class UpdateInfo {
  const UpdateInfo.none()
    : current = '',
      state = 'idle',
      latest = '',
      notes = '',
      received = 0,
      total = 0,
      error = '',
      offline = false,
      file = '',
      enabled = false,
      checkedAt = null;

  UpdateInfo.fromJson(Map<String, dynamic> j)
    : current = _str(j['current']),
      state = _str(j['state']).isEmpty ? 'idle' : _str(j['state']),
      latest = _str(j['latest']),
      notes = _str(j['notes']),
      received = _int(j['received']),
      total = _int(j['total']),
      error = _str(j['error']),
      offline = j['offline'] == true,
      file = _str(j['file']),
      enabled = j['enabled'] == true,
      checkedAt = _time(j['checked_at']);

  final String current;

  /// idle, checking, downloading, ready, installing, error.
  final String state;
  final String latest;
  final String notes;
  final int received;
  final int total;
  final String error;

  /// The error is that the update server could not be reached at all
  /// (the core tries again by itself).
  final bool offline;

  /// The verified file (Android installs it from the app).
  final String file;

  /// False for a dev build.
  final bool enabled;
  final DateTime? checkedAt;

  bool get ready => state == 'ready';
}

class TrafficRecord {
  TrafficRecord.fromJson(Map<String, dynamic> j)
    : id = _int(j['id']),
      start = _time(j['start']) ?? DateTime.now(),
      end = _time(j['end']),
      app = _str(j['app']),
      dest = _str(j['dest']),
      network = _str(j['network']),
      path = _str(j['path']),
      rule = _str(j['rule']),
      up = _int(j['up']),
      down = _int(j['down']);

  final int id;
  final DateTime start;
  final DateTime? end;
  final String app;
  final String dest;
  final String network;
  final String path;
  final String rule;
  final int up;
  final int down;
}

class RouteEvent {
  RouteEvent.fromJson(Map<String, dynamic> j)
    : at = _time(j['at']) ?? DateTime.now(),
      kind = _str(j['kind']),
      from = _str(j['from']),
      to = _str(j['to']),
      reason = _str(j['reason']);

  final DateTime at;
  final String kind;
  final String from;
  final String to;
  final String reason;
}

class MeshDevice {
  MeshDevice.fromJson(Map<String, dynamic> j)
    : name = _str(j['name']),
      dnsName = _str(j['dns_name']),
      os = _str(j['os']),
      ips = ((j['ips'] as List?) ?? const []).whereType<String>().toList(),
      online = j['online'] == true,
      self = j['self'] == true;

  final String name;
  final String dnsName;
  final String os;
  final List<String> ips;
  final bool online;
  final bool self;

  /// IPv4 mesh address, used for ping and as the RDP target.
  String get address => ips.firstWhere((ip) => !ip.contains(':'), orElse: () => ips.isEmpty ? '' : ips.first);

  bool get isWindows => os.toLowerCase().contains('windows');
}

class MeshInfo {
  MeshInfo.fromJson(Map<String, dynamic> j)
    : state = _str(j['state']),
      devices = _list(j['devices']).map(MeshDevice.fromJson).toList(),
      network = _str(j['network']),
      controlUrl = _str(j['control_url']),
      authUrl = _str(j['auth_url']),
      name = _str(j['name']),
      folders = _list(j['folders']).map(DeviceFolder.fromJson).toList(),
      folderSource = _str(j['folder_source']).isEmpty ? 'local' : _str(j['folder_source']),
      relayFolders = j['relay_folders'] == true;

  const MeshInfo.empty()
    : state = 'stopped',
      devices = const [],
      network = '',
      controlUrl = '',
      authUrl = '',
      name = '',
      folders = const [],
      folderSource = 'local',
      relayFolders = false;

  final String state;
  final List<MeshDevice> devices;

  /// relay, headscale, tailscale or none.
  final String network;
  final String controlUrl;

  /// The network wants a sign-in in the browser (Tailscale).
  final String authUrl;
  final String name;

  /// The device folders shown (the relay's or this device's own).
  final List<DeviceFolder> folders;
  final String folderSource;

  /// The relay offers folders, so the user may choose them.
  final bool relayFolders;
}

/// A folder of the private network's devices (by device name).
class DeviceFolder {
  DeviceFolder.fromJson(Map<String, dynamic> j)
    : name = _str(j['name']),
      devices = ((j['devices'] as List?) ?? const []).whereType<String>().toList();

  const DeviceFolder(this.name, [this.devices = const []]);

  final String name;
  final List<String> devices;

  Map<String, dynamic> toJson() => {'name': name, 'devices': devices};
}

/// What the user keeps about one device of the private network: their own
/// name for it, a note, a star (Favourites) and the groups it is in.
class DeviceMark {
  const DeviceMark({this.label = '', this.note = '', this.favorite = false, this.groups = const []});

  DeviceMark.fromJson(Map<String, dynamic> j)
    : label = _str(j['label']),
      note = _str(j['note']),
      favorite = j['favorite'] == true,
      groups = ((j['groups'] as List?) ?? const []).whereType<String>().toList();

  static const none = DeviceMark();

  final String label;
  final String note;
  final bool favorite;
  final List<String> groups;

  /// Nothing kept: the mark need not be stored.
  bool get isEmpty => label.isEmpty && note.isEmpty && !favorite && groups.isEmpty;

  DeviceMark copyWith({String? label, String? note, bool? favorite, List<String>? groups}) => DeviceMark(
    label: label ?? this.label,
    note: note ?? this.note,
    favorite: favorite ?? this.favorite,
    groups: groups ?? this.groups,
  );

  Map<String, dynamic> toJson() => {
    if (label.isNotEmpty) 'label': label,
    if (note.isNotEmpty) 'note': note,
    if (favorite) 'favorite': true,
    if (groups.isNotEmpty) 'groups': groups,
  };
}

class PathInfo {
  PathInfo.fromJson(Map<String, dynamic> j)
    : latencyMs = (j['latency_ms'] is num) ? (j['latency_ms'] as num).round() : 0,
      direct = j['direct'] == true,
      relay = _str(j['relay']),
      error = _str(j['error']);

  final int latencyMs;
  final bool direct;
  final String relay;
  final String error;
}

/// What a device of the private network says about itself (GET
/// /v1/devices/peer): who to sign in as over Remote Desktop and whether it
/// accepts connections.
class PeerInfo {
  PeerInfo.fromJson(Map<String, dynamic> j)
    : known = true,
      supported = _rdp(j)['supported'] == true,
      ready = _rdp(j)['ready'] == true,
      user = _str(_rdp(j)['user']),
      noPassword = _rdp(j)['no_password'] == true;

  /// The device did not answer: an older version, a phone, or no path.
  const PeerInfo.unknown() : known = false, supported = false, ready = false, user = '', noPassword = false;

  static Map<String, dynamic> _rdp(Map<String, dynamic> j) => (j['rdp'] as Map<String, dynamic>?) ?? const {};

  final bool known;
  final bool supported;

  /// Remote Desktop is on and open to the private network.
  final bool ready;

  /// The Windows account to sign in as ("PC\name"); '' when not known.
  final String user;

  /// That account has no password: Windows refuses remote sign-in.
  final bool noPassword;
}

class RdpStatus {
  RdpStatus.fromJson(Map<String, dynamic> j)
    : supported = j['supported'] == true,
      edition = _str(j['edition']),
      allowed = j['allowed'] == true,
      builtinOpen = j['builtin_open'] == true,
      rdpEnabled = j['rdp_enabled'] == true,
      serviceRunning = j['service_running'] == true,
      nla = j['nla'] == true,
      meshRule = j['mesh_rule'] == true,
      pingRule = j['ping_rule'] == true,
      user = _str(j['user']),
      userAllowed = j['user_allowed'] == true,
      userNoPassword = j['user_no_password'] == true,
      listening = j['listening'] == true;

  const RdpStatus.unknown()
    : supported = false,
      edition = '',
      allowed = false,
      builtinOpen = false,
      rdpEnabled = false,
      serviceRunning = false,
      nla = false,
      meshRule = false,
      pingRule = false,
      user = '',
      userAllowed = false,
      userNoPassword = false,
      listening = false;

  final bool supported;
  final String edition;
  final bool allowed;
  final bool builtinOpen;
  final bool rdpEnabled;
  final bool serviceRunning;
  final bool nla;
  final bool meshRule;
  final bool pingRule;
  final String user;
  final bool userAllowed;

  /// The account has no password: Windows refuses remote sign-in with it.
  final bool userNoPassword;
  final bool listening;

  /// Every item of the setup checklist is green.
  bool get complete => allowed && nla && pingRule && listening && (user.isEmpty || userAllowed);
}

class EnrollmentInfo {
  EnrollmentInfo.fromJson(Map<String, dynamic> j)
    : panelBase = _str(j['panel_base']),
      deviceId = _str(j['device_id']),
      revoked = j['revoked'] == true,
      refreshError = _str(j['refresh_error']);

  const EnrollmentInfo.none() : panelBase = '', deviceId = '', revoked = false, refreshError = '';

  final String panelBase;
  final String deviceId;
  final bool revoked;
  final String refreshError;
}

/// A connection key for another device. [server] (host[:port]) and [link]
/// ("nearspan://enroll?server=...&code=...") are empty from a relay that
/// predates them; [display] is the bare key.
class EnrollCode {
  EnrollCode.fromJson(Map<String, dynamic> j)
    : code = _str(j['code']),
      expiresAt = DateTime.fromMillisecondsSinceEpoch(_int(j['expires_at']) * 1000),
      display = _str(j['display']),
      server = _str(j['server']),
      link = _str(j['link']);

  final String code;
  final DateTime expiresAt;
  final String display;
  final String server;
  final String link;
}

/// One route's result of a speed test (POST /v1/routes/speedtest): its
/// latency, or why it has none. [method] says how it was measured: 'vpn'
/// through the running VPN, 'request' through the route with the VPN off,
/// 'tcp' as the time to reach its server.
class RouteSpeed {
  RouteSpeed.fromJson(Map<String, dynamic> j)
    : id = _str(j['id']),
      latencyMs = _int(j['latency_ms']),
      error = _str(j['error']),
      method = _str(j['method']);

  final String id;
  final int latencyMs;
  final String error;
  final String method;

  bool get ok => error.isEmpty && latencyMs > 0;

  /// A route over UDP that a TCP connection cannot time (the core's
  /// ErrSpeedNeedsVPN).
  bool get needsVpn => error == 'measured with the VPN on';
}

/// The day of [t] in UTC as ISO 8601 (2026-12-16): ProAnima Brand's
/// `statistics.asked`.
String isoDay(DateTime t) => t.toUtc().toIso8601String().substring(0, 10);
