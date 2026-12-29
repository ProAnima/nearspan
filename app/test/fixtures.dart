// JSON shaped exactly like the core's local API returns it.

Map<String, dynamic> statusJson({
  String mode = 'reserve',
  bool connected = true,
  bool enrolled = true,
  bool wanted = false,
  bool meshOnly = false,
}) => {
  'enrolled': enrolled,
  'connected': connected,
  'wanted': wanted,
  'mesh_only': meshOnly,
  'can_connect': enrolled,
  'network': enrolled ? 'relay' : 'none',
  'next_retry_at': wanted && !connected
      ? DateTime.now().toUtc().add(const Duration(seconds: 25)).toIso8601String()
      : '0001-01-01T00:00:00Z',
  'device': {'id': 'dev_1', 'name': 'work-pc'},
  'routes': [
    {'id': 'vless-main', 'label': 'VLESS · сервер 1'},
    {'id': 'vless-ingress', 'label': 'VLESS · через вход'},
    {'id': 'hy2-main', 'label': 'Hysteria2 · сервер 1'},
    {'id': 'trojan-main', 'label': 'Trojan · сервер 1'},
    {'id': 'u-0a1b2c3d4e', 'label': 'Мой VLESS · белый список', 'custom': true},
  ],
  'rule_sets': [
    {'id': 'partner-sites', 'label': 'Сайты партнёров', 'action': 'direct', 'count': 48, 'enabled': true},
    {'id': 'office', 'label': 'Офис', 'action': 'direct', 'count': 3, 'enabled': false},
  ],
  'failover': {
    'mode': mode,
    'active': mode == 'reserve' ? 'hy2-main' : 'vless-main',
    'reserve_since': DateTime.now().toUtc().subtract(const Duration(minutes: 4)).toIso8601String(),
    'attempt': mode == 'reconnecting' ? 7 : 0,
    'next_attempt_at': mode == 'reconnecting'
        ? DateTime.now().toUtc().add(const Duration(seconds: 40)).toIso8601String()
        : '0001-01-01T00:00:00Z',
    'routes': [
      {
        'id': 'vless-main',
        'health': mode == 'reserve' ? 'down' : 'up',
        'latency': 38000000,
        'last_check': '0001-01-01T00:00:00Z',
        'active': mode != 'reserve',
      },
      {'id': 'vless-ingress', 'health': 'down', 'latency': 0, 'last_check': '0001-01-01T00:00:00Z', 'active': false},
      {
        'id': 'hy2-main',
        'health': 'up',
        'latency': 47000000,
        'last_check': '0001-01-01T00:00:00Z',
        'active': mode == 'reserve',
      },
      {'id': 'trojan-main', 'health': 'up', 'latency': 55000000, 'last_check': '0001-01-01T00:00:00Z', 'active': false},
    ],
  },
};

/// The install's random number in [settingsJson].
const installNumber = '6f1c2f0e-3a67-4d53-9a3c-0d8a4f5e7b21';

Map<String, dynamic> settingsJson() => {
  'rules': [
    {'kind': 'domain', 'value': 'office.example.org', 'action': 'direct'},
    {'kind': 'app', 'value': 'steam.exe', 'action': 'direct'},
    {'kind': 'domain', 'value': 'doubleclick.net', 'action': 'block'},
  ],
  'rule_sets': {'partner-sites': true},
  // The statistics question was answered (the screens under test follow it).
  'statistics.enabled': true,
  'statistics.asked': '2026-12-01',
  'install_id': installNumber,
  'pinned_route': '',
  'kill_switch': true,
  'auto_connect': true,
  'extra_routes': [
    {'id': 'u-0a1b2c3d4e', 'label': 'Мой VLESS · белый список', 'link': 'vless://secret@1.2.3.4:443'},
    {
      'id': 's-9f8e7d6c5b',
      'label': 'Server-1',
      'link': 'trojan://secret@5.6.7.8:443',
      'source': 'https://sub.example.net/s/abc',
    },
  ],
  'subscriptions': [
    {'url': 'https://sub.example.net/s/abc', 'updated_at': 1795000000},
    {'url': 'https://broken.example.org/sub', 'error': 'HTTP 404'},
  ],
};

/// Two groups of the fixture's routes, as the core keeps them; the user's
/// own route is in none.
List<Map<String, dynamic>> routeGroupsJson() => [
  {
    'id': 'g-00000000a1',
    'label': 'Польша',
    'country': 'PL',
    'auto': true,
    'routes': ['vless-main', 'vless-ingress'],
  },
  {
    'id': 'g-00000000b2',
    'label': 'Германия',
    'country': 'DE',
    'routes': ['hy2-main', 'trojan-main', 'gone-route'],
    'when_down': 'wait',
  },
];

List<Map<String, dynamic>> connectionsJson() => [
  {
    'id': 1,
    'start': DateTime.now().toUtc().toIso8601String(),
    'end': '0001-01-01T00:00:00Z',
    'app': 'chrome.exe',
    'dest': 'youtube.com',
    'network': 'udp',
    'path': 'hy2-main',
    'rule': '',
    'up': 2000000,
    'down': 310000000,
  },
  {
    'id': 2,
    'start': DateTime.now().toUtc().toIso8601String(),
    'end': DateTime.now().toUtc().toIso8601String(),
    'app': 'ExampleBank.exe',
    'dest': 'online.bank.example.com',
    'network': 'tcp',
    'path': 'direct',
    'rule': 'domain_suffix=[bank.example.com] => route(direct)',
    'up': 40000,
    'down': 1100000,
  },
  {
    'id': 3,
    'start': DateTime.now().toUtc().toIso8601String(),
    'end': '0001-01-01T00:00:00Z',
    'app': 'mstsc.exe',
    'dest': '100.64.0.1',
    'network': 'tcp',
    'path': 'mesh',
    'rule': 'ip_cidr=[100.64.0.0/10] => route(mesh)',
    'up': 12000000,
    'down': 84000000,
  },
];

List<Map<String, dynamic>> eventsJson() => [
  {
    'at': DateTime.now().toUtc().toIso8601String(),
    'kind': 'switched',
    'from': 'vless-main',
    'to': 'hy2-main',
    'reason': 'vless-main stopped answering',
  },
];

Map<String, dynamic> meshJson() => {
  'state': 'Running',
  'network': 'relay',
  'devices': [
    {
      'name': 'work-pc',
      'dns_name': 'work-pc.pa.internal',
      'os': 'windows',
      'ips': ['100.64.0.3', 'fd7a:115c:a1e0::3'],
      'online': true,
      'self': true,
    },
    {
      'name': 'home-pc',
      'dns_name': 'home-pc.pa.internal',
      'os': 'windows',
      'ips': ['100.64.0.4'],
      'online': true,
      'self': false,
    },
    {
      'name': 'phone',
      'dns_name': 'phone.pa.internal',
      'os': 'android',
      'ips': ['100.64.0.1'],
      'online': false,
      'self': false,
    },
  ],
};

Map<String, dynamic> rdpJson({bool done = false}) => {
  'supported': true,
  'edition': 'Professional',
  'allowed': true,
  'builtin_open': true,
  'rdp_enabled': true,
  'service_running': true,
  'nla': true,
  'mesh_rule': true,
  'ping_rule': done,
  'user': r'HOME-PC\Анна',
  'user_allowed': done,
  'listening': true,
};

/// What POST /v1/routes/share answers. The code's pattern is arbitrary:
/// the tests look at the layout, not at what a scanner would read.
Map<String, dynamic> shareJson({required String label, required String link, int size = 33}) => {
  'label': label,
  'link': link,
  'qr': [
    for (var y = 0; y < size; y++)
      [for (var x = 0; x < size; x++) (x * 7 + y * 13 + x * y) % 3 == 0 ? '1' : '0'].join(),
  ],
};

const shareRouteLink =
    'vless://11111111-1111-4111-8111-111111111111@203.0.113.5:443?encryption=none&fp=chrome&pbk=jNXHt1yRo0vDuchQlIP6Z0ZvjT3KtzVI-T4E7RoLJS0&security=reality&sid=ab&sni=ya.ru&type=tcp#%D0%9C%D0%BE%D0%B9%20VLESS';
