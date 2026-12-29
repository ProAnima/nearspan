// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Korean (`ko`).
class AppLocalizationsKo extends AppLocalizations {
  AppLocalizationsKo([String locale = 'ko']) : super(locale);

  @override
  String get appTitle => 'Nearspan';

  @override
  String get navHome => '홈';

  @override
  String get navDevices => '기기';

  @override
  String get navExceptions => '예외';

  @override
  String get navActivity => '활동';

  @override
  String get navSettings => '설정';

  @override
  String get stateProtected => '보호 중';

  @override
  String statePrimarySub(String route) {
    return '기본 경로 · $route';
  }

  @override
  String get stateReserve => '보호 중 · 예비';

  @override
  String stateReserveSub(String route, int minutes) {
    return '$route · 기본 경로 $minutes분째 끊김 — 확인 중';
  }

  @override
  String get stateReconnecting => '다시 연결 중…';

  @override
  String stateReconnectingSub(int attempt, int seconds) {
    return '$attempt번째 시도 · $seconds초 후 다시';
  }

  @override
  String get stateStarting => '연결 중…';

  @override
  String get stateStartingSub => '경로 확인 중';

  @override
  String get stateStartingNow => 'VPN 시작 중';

  @override
  String get statePinned => '보호 중 · 수동';

  @override
  String statePinnedSub(String route) {
    return '$route 경로 고정됨';
  }

  @override
  String get stateOff => '연결 끊김';

  @override
  String get stateOffSub => '연결을 눌러 VPN을 켜세요';

  @override
  String get connect => '연결';

  @override
  String get disconnect => '연결 해제';

  @override
  String get routesTitle => '경로';

  @override
  String get routesAuto => '자동 · 우선순위순';

  @override
  String get routesPinnedHint => '수동으로 고정됨';

  @override
  String get routeActive => '사용 중';

  @override
  String get routeReady => '준비됨';

  @override
  String get routeDown => '끊김';

  @override
  String get routeChecking => '확인 중';

  @override
  String get routeIdle => '대기';

  @override
  String get routePin => '고정';

  @override
  String get routeUnpin => '자동으로 되돌리기';

  @override
  String get routeSwitchHint => '이 경로로 전환';

  @override
  String latencyMs(int ms) {
    return '$ms ms';
  }

  @override
  String get statVpn => 'VPN 경유';

  @override
  String get statDirect => '직접';

  @override
  String get statMesh => '기기 간';

  @override
  String get statWindow => '최근 24시간';

  @override
  String get quickAddTitle => '사이트나 앱을 직접 연결로';

  @override
  String get quickAddHint => '도메인, 링크, IP 또는 앱(.exe)';

  @override
  String get add => '추가';

  @override
  String ruleAdded(String value, String action) {
    return '완료: $value → $action';
  }

  @override
  String get recentEvents => '최근 이벤트';

  @override
  String get openActivity => '활동 열기';

  @override
  String get noEvents => '아직 특별한 일이 없어요';

  @override
  String eventSwitched(String from, String to) {
    return '전환됨: $from → $to';
  }

  @override
  String get eventAllDown => '응답하는 경로가 없어요 — 다시 연결 중';

  @override
  String get eventRefresh => '서버에서 설정을 새로 받는 중';

  @override
  String get eventNetwork => '네트워크가 바뀌었어요 — 경로 다시 확인 중';

  @override
  String get coreNotRunningTitle => 'Nearspan 서비스가 실행되고 있지 않아요';

  @override
  String get coreNotRunningBody =>
      '앱이 클라이언트 코어에 연결할 수 없어요. Nearspan 서비스를 시작하고 몇 초 기다려 주세요.';

  @override
  String get coreNotAnsweringTitle => 'Nearspan 서비스가 응답하지 않아요';

  @override
  String get coreNotAnsweringBody =>
      '서비스는 실행 중이지만 상태를 알려 주지 않아요. 화면에 보이는 내용이 오래된 것일 수 있어요. Nearspan 서비스나 컴퓨터를 다시 시작해 주세요.';

  @override
  String get stateResetNotice =>
      '저장된 데이터 일부가 손상되어 읽을 수 없었어요. Nearspan은 그 데이터 없이 시작했고, 지원을 위해 사본을 남겨 두었어요. 설정과 경로를 확인해 주세요.';

  @override
  String get exceptionsSubtitle => '직접 연결, VPN 경유, 차단할 항목이에요. 나머지는 모두 VPN을 거쳐요';

  @override
  String get smartFieldLabel => '예외 추가';

  @override
  String get smartFieldHint => '링크, 도메인, IP 또는 프로그램(steam.exe)';

  @override
  String get detectedEmpty => '종류는 자동으로 인식돼요: 사이트, IP 또는 앱';

  @override
  String detectedSite(String value) {
    return '사이트 $value 및 모든 하위 도메인';
  }

  @override
  String detectedIp(String value) {
    return 'IP 주소 또는 서브넷 $value';
  }

  @override
  String detectedApp(String value) {
    return '앱 $value';
  }

  @override
  String get detectedNothing =>
      '사이트, IP, 앱이 아닌 것 같아요. 예: youtube.com, 10.0.0.0/8, steam.exe';

  @override
  String get actionDirect => '직접';

  @override
  String get actionProxy => 'VPN 경유';

  @override
  String get actionBlock => '차단';

  @override
  String get presetsTitle => '세트';

  @override
  String get appBypassTitle => 'VPN을 거치지 않는 앱';

  @override
  String get appBypassBody =>
      '일부 앱은 VPN을 감지하면 작동하지 않아요. 여기서 고른 앱은 일반 네트워크를 쓰고 VPN을 알아채지 못해요.';

  @override
  String get appBypassPick => '앱 선택';

  @override
  String get appBypassSearch => '앱 찾기';

  @override
  String presetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '항목 $count개',
    );
    return '$_temp0';
  }

  @override
  String get setsEmpty =>
      '세트는 사이트, 주소, 앱 목록에 직접 연결, VPN 경유, 차단 중 하나의 동작을 적용한 거예요. 아직 세트가 없어요. 새로 만들거나 세트 파일을 가져오세요.';

  @override
  String get setNew => '새 세트';

  @override
  String get setImport => '가져오기';

  @override
  String get setExport => '내보내기';

  @override
  String get fileTypeAll => '모든 파일';

  @override
  String get setFromRelay => '릴레이에서';

  @override
  String get setMine => '내 세트';

  @override
  String get setCopy => '내 세트로 복사';

  @override
  String get setEditTitle => '세트 편집';

  @override
  String get setDelete => '세트 삭제';

  @override
  String setDeleteTitle(String name) {
    return '$name 세트를 삭제할까요?';
  }

  @override
  String get setDeleteBody =>
      '이 세트의 사이트와 주소는 일반 경로로 돌아가요. 되돌릴 수 없어요. 사본을 남기려면 먼저 내보내기를 누르세요.';

  @override
  String get delete => '삭제';

  @override
  String get setName => '이름';

  @override
  String get setAction => '동작';

  @override
  String get setEntries => '사이트, 주소, 앱';

  @override
  String get setEntriesHint => '한 줄에 도메인, IP 주소 또는 앱 하나';

  @override
  String setCount(int count) {
    return '항목: $count개';
  }

  @override
  String setBadLines(String lines) {
    return '도메인, IP 주소, 앱이 아닌 줄: $lines';
  }

  @override
  String get setNameRequired => '이름을 입력하세요';

  @override
  String setNameTooLong(int max) {
    return '최대 $max자';
  }

  @override
  String get setEmptyEntries => '도메인, IP 주소 또는 앱을 하나 이상 추가하세요';

  @override
  String setTooMany(int max) {
    return '세트 하나에 최대 $max개 항목까지 넣을 수 있어요';
  }

  @override
  String errSetLimit(int max) {
    return '세트를 이미 최대 개수만큼 만들었어요: $max개';
  }

  @override
  String errSetTotal(int max) {
    return '모든 세트를 합쳐 최대 $max개 항목까지 넣을 수 있어요';
  }

  @override
  String errSetEntry(String entry) {
    return '도메인, IP 주소, 앱이 아니에요: $entry';
  }

  @override
  String get errSetNotFound => '이 세트는 더 이상 없어요';

  @override
  String get errSetRelayGone => '릴레이에 이 세트가 더 이상 없어요';

  @override
  String get errSetSchema => 'Nearspan 세트 파일이 아니에요';

  @override
  String get errSetId => '파일의 세트 ID가 올바르지 않아요';

  @override
  String get errSetDuplicate => '다른 파일에 같은 세트가 있어요';

  @override
  String get errSetAction => '알 수 없는 동작이에요';

  @override
  String get errSetName => '이름은 1~80자여야 해요';

  @override
  String get errSetFileTooLarge => '파일이 2 MB보다 커요';

  @override
  String get errSetFileUnreadable => '파일을 읽을 수 없어요';

  @override
  String get errSetFileJson => '파일이 손상됐거나 세트가 아니에요';

  @override
  String get setImportConfirmTitle => '세트를 바꿀까요?';

  @override
  String get setImportConfirmBody => '다음 세트가 이미 이 기기에 있어요. 파일 내용으로 바뀌어요:';

  @override
  String get setImportReplace => '세트 바꾸기';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return '추가: $added. 업데이트: $updated. 건너뜀: $skipped.';
  }

  @override
  String get setImportNone => '세트 파일을 찾지 못했어요';

  @override
  String setExportDone(int count) {
    return '저장한 파일: $count개';
  }

  @override
  String setCopied(String name) {
    return '내 세트로 복사했어요: $name';
  }

  @override
  String get routeSetBody => '이 세트의 사이트는 이 경로로 나가요.';

  @override
  String get yourRules => '내 규칙';

  @override
  String get noRules => '아직 내 규칙이 없어요';

  @override
  String removeRule(String value) {
    return '$value 규칙 삭제';
  }

  @override
  String get kindSite => '사이트';

  @override
  String get kindIp => 'IP';

  @override
  String get kindApp => '앱';

  @override
  String get activitySubtitle => '어떤 앱이 어디로, 어떤 경로로, 왜 연결했는지';

  @override
  String get live => '실시간';

  @override
  String get filterAll => '전체';

  @override
  String get viewConnections => '연결';

  @override
  String get viewApps => '앱별';

  @override
  String get pathDirect => '직접';

  @override
  String get pathMesh => '기기 간';

  @override
  String pathVpn(String route) {
    return 'VPN · $route';
  }

  @override
  String get whyDefault => '기본 규칙: 예외가 아닌 모든 트래픽은 VPN을 거쳐요';

  @override
  String whyRule(String rule) {
    return '적용된 규칙: $rule';
  }

  @override
  String get inProgress => '진행 중';

  @override
  String get unknownApp => '시스템';

  @override
  String get noConnections => '아직 연결이 없어요';

  @override
  String sendDirect(String dest) {
    return '$dest 직접 연결';
  }

  @override
  String sendVpn(String dest) {
    return '$dest VPN 경유';
  }

  @override
  String get privacyNote => '로그는 이 기기에만 24시간 동안 보관돼요.';

  @override
  String get devicesSubtitle => '내 프라이빗 네트워크';

  @override
  String thisDevice(String name) {
    return '이 컴퓨터 · $name';
  }

  @override
  String get allowRdp => '이 PC로의 연결 허용';

  @override
  String get allowRdpBody =>
      'RDP로, 내 기기에서만 연결할 수 있어요. 포트는 인터넷과 로컬 네트워크에 닫혀 있어요.';

  @override
  String get settingsLanguage => '언어';

  @override
  String get languageSystem => '시스템 설정과 동일';

  @override
  String get settingsAppearance => '화면';

  @override
  String get themeModeLabel => '테마';

  @override
  String get themeSystem => '시스템 설정과 동일';

  @override
  String get themeDark => '다크';

  @override
  String get themeLight => '라이트';

  @override
  String get paletteLabel => '팔레트';

  @override
  String get killSwitch => '킬 스위치';

  @override
  String get killSwitchBody =>
      '모든 경로가 끊기면 VPN이 돌아올 때까지 인터넷을 막아요. 로컬 네트워크와 RDP는 계속 작동해요. 끄면 그동안 트래픽이 보호 없이 직접 연결돼요.';

  @override
  String version(String version) {
    return '버전 $version';
  }

  @override
  String get welcomeTitle => '환영해요';

  @override
  String get welcomeBody => '언어를 선택하세요. 설정에서 언제든지 바꿀 수 있어요.';

  @override
  String get next => '다음';

  @override
  String get back => '이전';

  @override
  String get enrollTitle => '이 기기를 릴레이에 추가';

  @override
  String get enrollBody =>
      '릴레이의 서버 주소와 연결 키를 입력하세요. 둘 다 릴레이 패널이나 Nearspan이 설치된 내 기기의 기기 → 기기 추가에서 받을 수 있어요. 둘이 모두 담긴 링크를 열면 두 칸이 한 번에 채워져요.';

  @override
  String get enrollButton => '릴레이에 추가';

  @override
  String get doneTitle => '준비 완료';

  @override
  String get doneBody => '기기가 추가됐어요. 경로는 자동으로 설정돼요.';

  @override
  String get startUsing => '연결';

  @override
  String unitB(String n) {
    return '$n B';
  }

  @override
  String unitKB(String n) {
    return '$n KB';
  }

  @override
  String unitMB(String n) {
    return '$n MB';
  }

  @override
  String unitGB(String n) {
    return '$n GB';
  }

  @override
  String devicesCount(int online, int total) {
    return '$total대 중 $online대 온라인';
  }

  @override
  String get meshStopped => '프라이빗 네트워크가 꺼져 있어요. 내 기기에서 이 PC에 연결할 수 없어요.';

  @override
  String get deviceOnline => '온라인';

  @override
  String get deviceOffline => '오프라인';

  @override
  String get deviceThis => '이 PC';

  @override
  String pathDirectMs(int ms) {
    return '직접 · $ms ms';
  }

  @override
  String pathRelayMs(String relay, int ms) {
    return '$ms ms · 릴레이 경유($relay)';
  }

  @override
  String pathFailed(String error) {
    return '연결 안 됨: $error';
  }

  @override
  String get checkPath => '연결 확인';

  @override
  String get connectRdp => '연결';

  @override
  String get rdpOn => '켜짐 · 포트는 내 기기에만 열려 있어요';

  @override
  String rdpPeerSignIn(String user) {
    return '$user 계정과 그 Windows 계정의 비밀번호로 로그인하세요(PIN은 안 돼요)';
  }

  @override
  String get rdpPeerSignInUnknown =>
      '그 컴퓨터의 Windows 계정과 비밀번호로 로그인하세요(PIN은 안 돼요)';

  @override
  String get rdpPeerNotReady =>
      '이 PC는 연결을 허용하지 않아요. 그 PC에서: Nearspan → 기기 → “이 PC로의 연결 허용”.';

  @override
  String rdpPeerNoPassword(String user) {
    return '$user 계정에 비밀번호가 없어서 Windows가 원격 로그인을 허용하지 않아요. 그 컴퓨터에서 비밀번호를 설정하세요.';
  }

  @override
  String get rdpNoPassword =>
      '내 Windows 계정에 비밀번호가 없어서 원격으로 로그인할 수 없어요. Windows 설정에서 비밀번호를 설정하세요.';

  @override
  String get rdpOff => '꺼짐 · 아무도 이 PC에 연결할 수 없어요';

  @override
  String rdpUnsupported(String edition) {
    return 'Windows $edition은(는) 들어오는 RDP 연결을 받을 수 없어요. 이 PC에서 다른 PC로는 연결할 수 있어요.';
  }

  @override
  String get rdpBuiltinOpen =>
      'Windows 기본 규칙이 내 기기뿐 아니라 모든 주소에서 RDP를 허용하고 있어요.';

  @override
  String get rdpCloseBuiltin => '내 기기만 허용';

  @override
  String get rdpSignInHint => 'Windows 계정 비밀번호로 로그인하세요. RDP에서는 PIN을 쓸 수 없어요.';

  @override
  String get enrollCodeLabel => '연결 키';

  @override
  String get enrollServerLabel => '서버 주소';

  @override
  String get enrollServerRequired => '서버 주소를 입력하세요';

  @override
  String get enrollKeyRequired => '연결 키를 입력하세요';

  @override
  String get errInvalidCode => '연결 키가 틀렸거나 만료됐어요 — 새 키를 요청하세요';

  @override
  String errKeyNotOnServer(String server) {
    return '연결 키가 $server에서 작동하지 않았어요. 키가 틀렸거나, 만료됐거나, 다른 서버에서 발급됐어요. 주소와 키를 확인하거나 새 키를 요청하세요.';
  }

  @override
  String errServerUnreachable(String server) {
    return '$server에 연결할 수 없어요. 주소와 인터넷 연결을 확인하고 다시 시도하세요.';
  }

  @override
  String get errInvalidServer =>
      '서버 주소가 아니에요. 도메인 이름이나 IP 주소를 입력하세요(예: relay.example.com).';

  @override
  String get errInvalidLink =>
      '링크의 주소가 올바르지 않아요. 링크를 다시 복사하거나 서버 주소와 키를 입력하세요.';

  @override
  String get linkEnrolledTitle => '이 기기는 이미 추가돼 있어요';

  @override
  String linkEnrolledBody(String server) {
    return '릴레이 $server에 연결돼 있어서 링크를 사용하지 않았고 아무것도 바뀌지 않았어요. 이 기기를 다른 릴레이로 옮기려면 먼저 설정에서 “릴레이에서 나가기”를 누른 다음 링크를 다시 여세요.';
  }

  @override
  String get linkUnreadable =>
      '이 링크로는 연결할 수 없어요. 릴레이 패널에서 링크를 다시 복사하거나 서버 주소와 키를 입력하세요.';

  @override
  String get errRateLimited => '시도 횟수가 너무 많아요 — 15분 후에 다시 시도하세요';

  @override
  String get errInactive => '계정이 비활성 상태예요 — 관리자에게 문의하세요';

  @override
  String get errDeviceLimit => '기기 수 한도에 도달했어요 — 패널에서 오래된 기기를 해제하세요';

  @override
  String get errPanelUnavailable => '서버에 연결할 수 없어요 — 인터넷을 확인하고 다시 시도하세요';

  @override
  String get errRevoked => '이 기기는 해제됐어요. 다시 연결하려면 새 연결 키를 입력하세요.';

  @override
  String errGeneric(String error) {
    return '실패했어요: $error';
  }

  @override
  String get addDevice => '기기 추가';

  @override
  String get addDeviceTitle => '새 기기용 연결 키';

  @override
  String get addDeviceBody =>
      '새 기기에 Nearspan을 설치하고 서버 주소와 이 키를 입력하거나 링크를 붙여넣으세요. 키는 한 번만 쓸 수 있고 10분 후 만료돼요.';

  @override
  String get copyServer => '서버 주소 복사';

  @override
  String get copyKey => '키 복사';

  @override
  String get close => '닫기';

  @override
  String get dialogUnsavedTitle => '저장하지 않고 닫을까요?';

  @override
  String get dialogUnsavedBody => '이 창에 입력한 내용이 사라집니다.';

  @override
  String get dialogUnsavedKeep => '계속 편집';

  @override
  String get dialogUnsavedDiscard => '저장하지 않고 닫기';

  @override
  String get refreshConfig => '서버에서 설정 업데이트';

  @override
  String get configUpdated => '설정을 업데이트했어요';

  @override
  String get configUnchanged => '설정이 이미 최신이에요';

  @override
  String get enterNewCode => '새 연결 키 입력';

  @override
  String deviceIdentity(String id, String server) {
    return '기기 $id · $server';
  }

  @override
  String get stateRetrying => '연결 안 됨';

  @override
  String stateRetryingSub(int seconds) {
    return '$seconds초 후 다시 시도';
  }

  @override
  String get autoConnect => '자동 연결';

  @override
  String get autoConnectBody => '컴퓨터가 켜질 때와 장애 후에 Nearspan이 알아서 연결해요';

  @override
  String get launchAtLogin => '로그인 시 트레이에서 시작';

  @override
  String get launchAtLoginBody => '컴퓨터에 로그인하면 Nearspan이 트레이 아이콘으로 최소화된 채 시작돼요.';

  @override
  String get customRoutesTitle => '내 경로';

  @override
  String get customRoutesBody =>
      '릴레이 경로에 연결할 수 없으면(예: 화이트리스트 제한) Nearspan이 내 경로로 전환해요. 링크, 키, 설정 또는 구독 URL을 붙여넣으세요.';

  @override
  String get customRoutesHint => 'vless://… 또는 https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return '추가한 경로: $count개';
  }

  @override
  String get customRoutesEmpty => '내 경로가 없어요 — 릴레이 경로만 사용해요';

  @override
  String get routeCustomBadge => '내 경로';

  @override
  String get subscriptionsTitle => '구독';

  @override
  String subscriptionInfo(int count, String time) {
    return '경로: $count개 · $time 업데이트';
  }

  @override
  String subscriptionError(String error) {
    return '업데이트하지 못했어요: $error';
  }

  @override
  String get refreshSubscriptions => '구독 업데이트';

  @override
  String get remove => '제거';

  @override
  String detectedMany(int count) {
    return '인식됨: $count';
  }

  @override
  String detectedSkipped(int count) {
    return '인식 안 됨: $count';
  }

  @override
  String rulesAdded(int count, String action) {
    return '완료: $count → $action';
  }

  @override
  String get smartFieldBulkHint => '목록을 통째로 붙여넣을 수 있어요 — 쉼표, 공백, 줄바꿈으로 구분';

  @override
  String get rdpSetup => '원격 액세스 설정';

  @override
  String get rdpSetupBody =>
      '클릭 한 번으로 원격 데스크톱과 NLA를 켜고, 서비스를 시작하고, 방화벽을 내 기기에만 열고, 내 계정의 로그인을 허용해요.';

  @override
  String get rdpRepair => '설정 고치기';

  @override
  String get rdpTurnOff => '액세스 끄기';

  @override
  String get rdpDone => '완료 — 이제 내 기기에서 이 PC에 연결할 수 있어요';

  @override
  String get rdpCheckEnabled => '원격 데스크톱 켜짐';

  @override
  String get rdpCheckNla => 'NLA 켜짐';

  @override
  String get rdpCheckService => '원격 데스크톱 서비스 실행 중';

  @override
  String get rdpCheckFirewall => '방화벽: 내 기기에서만 RDP 허용';

  @override
  String get rdpCheckPing => '방화벽: 내 기기에서 ping';

  @override
  String rdpCheckUser(String user) {
    return '$user 계정 로그인 허용';
  }

  @override
  String get rdpCheckListening => '포트 3389에서 연결 수신 중';

  @override
  String get errNeedsAdmin => '관리자 권한이 필요해요. Nearspan을 다시 설치하면 서비스가 설정을 마쳐요.';

  @override
  String get meshAlways => '프라이빗 네트워크 항상 켜기';

  @override
  String get meshAlwaysBody => 'VPN이 꺼져 있어도 내 기기에서 이 PC에 연결할 수 있어요';

  @override
  String get stateOffMeshSub => 'VPN 꺼짐 · 프라이빗 네트워크 켜짐, RDP 사용 가능';

  @override
  String stateRetryingMeshSub(int seconds) {
    return '$seconds초 후 다시 시도 · RDP 사용 가능';
  }

  @override
  String get settingsConnection => '연결';

  @override
  String get settingsDevice => '이 기기';

  @override
  String get meshNeedsLogin => '이 기기가 프라이빗 네트워크에서 로그아웃됐어요. 새 연결 키를 입력하세요.';

  @override
  String get backToApp => '앱으로 돌아가기';

  @override
  String get errVpnPermission =>
      '연결하려면 Android의 VPN 권한이 필요해요. 연결을 다시 탭하고 허용하세요.';

  @override
  String rdpPhoneTitle(String name) {
    return '$name에 연결';
  }

  @override
  String get rdpPhoneSteps =>
      '주소가 복사돼요. Windows App에서 “+” → “PC 추가”를 탭하고 주소를 붙여넣은 다음 Windows 계정 비밀번호로 로그인하세요(PIN은 안 돼요). 한 번만 하면 돼요. 이후에는 PC가 목록에 남아요.';

  @override
  String get rdpPhoneOpen => '주소 복사 후 Windows App 열기';

  @override
  String get diagnostics => '진단';

  @override
  String get diagnosticsBody => '문제 해결용 코어 로그예요. 주소와 경로는 있지만 비밀번호나 키는 없어요.';

  @override
  String get showLog => '로그 보기';

  @override
  String get copyLog => '로그 복사';

  @override
  String get copied => '복사했어요';

  @override
  String get agentsTitle => 'AI 에이전트';

  @override
  String get agentsBody =>
      '에이전트는 VPN 상태, 경로, 연결 로그, 기기, 예외를 볼 수 있고, 변경을 허용하면 경로 고정과 예외·규칙 세트 관리도 할 수 있어요. 이 컴퓨터에서 프로그램을 실행하는 에이전트는 코어에 직접 접근할 수 있으니 신뢰하는 에이전트만 연결하세요.';

  @override
  String get agentsDesktopHint =>
      'Settings → Developer → Edit Config에 이 내용을 붙여넣고 앱을 다시 시작하세요.';

  @override
  String get agentsCodeHint => 'PowerShell에서 이 명령을 실행하세요.';

  @override
  String get agentsCopy => '복사';

  @override
  String stateBlockingSub(int seconds) {
    return 'VPN이 돌아올 때까지 · $seconds초 후 다시 시도';
  }

  @override
  String get stateHeldSub => '연결 해제를 누르면 풀려요';

  @override
  String killSwitchFailed(String error) {
    return '킬 스위치를 켜지 못했어요: $error';
  }

  @override
  String get trayOpen => 'Nearspan 열기';

  @override
  String get trayQuit => '앱 종료(VPN은 계속 작동)';

  @override
  String stateFailOpenSub(int seconds) {
    return '트래픽 직접 연결 중(킬 스위치 꺼짐) · $seconds초 후 다시 확인';
  }

  @override
  String get stateStuck => 'VPN을 시작할 수 없어요';

  @override
  String get stateStuckSub => '네트워크 어댑터가 사용 중이라 다시 시작해야 해요';

  @override
  String get adapterStuckTitle => '다시 시작하면 해결돼요';

  @override
  String get adapterStuckBody =>
      '시스템이 이전 연결의 네트워크 어댑터를 놓아주지 않아 VPN을 시작할 수 없어요.';

  @override
  String get adapterStuckHeld => '다시 시작할 때까지 킬 스위치가 인터넷을 차단해요.';

  @override
  String get notRecoveringTitle => 'VPN이 스스로 복구되지 않았어요';

  @override
  String get notRecoveringBody =>
      '서버는 응답하지만 VPN으로 아무것도 전달되지 않아요. 다시 연결해도 나아지지 않았어요. 컴퓨터를 다시 시작해 보세요.';

  @override
  String get updateRestartTitle => '업데이트를 마치려면 컴퓨터를 다시 시작하세요';

  @override
  String get updateRestartBody =>
      '이전 버전의 Nearspan이 종료되지 않았어요. 새 버전은 컴퓨터를 다시 시작한 뒤 실행되고, 그때까지 VPN과 사설 네트워크는 꺼져 있어요.';

  @override
  String get restartComputer => '다시 시작';

  @override
  String get openWithoutVpn => 'VPN 없이 인터넷 사용';

  @override
  String get restartConfirmTitle => '컴퓨터를 다시 시작할까요?';

  @override
  String get restartConfirmBody => '열려 있는 프로그램이 닫히니 먼저 작업을 저장하세요.';

  @override
  String get restartFailed => '다시 시작하지 못했어요. 시작 메뉴에서 컴퓨터를 다시 시작하세요.';

  @override
  String get stateNoDns => '사이트가 열리지 않아요';

  @override
  String stateNoDnsSub(String route) {
    return '$route은(는) 응답하지만 사이트 이름을 확인할 수 없어요';
  }

  @override
  String get updatesTitle => '업데이트';

  @override
  String get updateChecking => '업데이트 확인 중…';

  @override
  String updateDownloading(String version, int percent) {
    return '$version 버전 다운로드 중 · $percent%';
  }

  @override
  String updateReady(String version) {
    return '$version 버전이 준비됐어요';
  }

  @override
  String updateInstalling(String version) {
    return '$version 설치 중: 앱이 다시 시작돼요';
  }

  @override
  String updateFailed(String error) {
    return '업데이트하지 못했어요: $error';
  }

  @override
  String get updateOffline => '업데이트 서버에 연결하지 못했어요. Nearspan이 나중에 다시 시도해요.';

  @override
  String get updateUpToDate => '최신 버전을 사용 중입니다';

  @override
  String get updateDevBuild => '개발 빌드: 업데이트가 꺼져 있어요';

  @override
  String get updateCheck => '지금 확인';

  @override
  String get updateInstall => '설치';

  @override
  String updateInstallVersion(String version) {
    return '$version 업데이트 설치';
  }

  @override
  String get updateBeta => '베타 버전';

  @override
  String get updateBetaBody => '새 버전을 다른 사람보다 먼저 받아요';

  @override
  String get shareStats => '사용 통계 보내기';

  @override
  String get shareStatsBody => '버전, 시스템, 실행 횟수, 세션 길이. 파일, 이름, 주소는 포함되지 않습니다.';

  @override
  String get installIdLabel => '설치 번호';

  @override
  String get installIdHint => '데이터 삭제를 요청하시면 스튜디오가 이 번호로 이 설치의 데이터를 찾습니다.';

  @override
  String get installIdOld => '이전 설치 번호';

  @override
  String installIdOldHint(String email) {
    return '이미 보낸 데이터를 삭제하려면 이 번호를 $email(으)로 보내 주세요. 이 번호는 나중에 여기에 다시 표시되지 않습니다.';
  }

  @override
  String get installIdCopied => '번호를 복사했습니다';

  @override
  String get serverReports => '서버에 연결 상태 알리기';

  @override
  String get serverReportsBody =>
      '15분마다 기기가 Relay 서버에 어떤 경로가 응답하는지, 얼마나 빠른지 알려요. 사이트 주소, 트래픽 양, 내 경로의 주소는 보내지 않아요.';

  @override
  String get consentTitle => 'Nearspan 개선에 도움을 주시겠습니까?';

  @override
  String get consentBody =>
      'Nearspan은 익명 통계를 스튜디오에 보낼 수 있습니다: 버전, 시스템, 실행 횟수, 세션 길이. 파일, 이름, 주소는 절대 보내지 않습니다. 설정 → 개인정보 보호에서 바꿀 수 있습니다.';

  @override
  String get consentUpdates => '업데이트 확인은 따로 작동하며 버전, 시스템, 임의의 설치 번호를 보냅니다.';

  @override
  String get consentYes => '통계 보내기';

  @override
  String get consentNo => '보내지 않기';

  @override
  String get settingsPrivacy => '개인정보 보호';

  @override
  String get errInstallPermission =>
      'Nearspan의 앱 설치를 허용한 다음(화면이 열려 있어요) 설치를 다시 탭하세요';

  @override
  String get save => '저장';

  @override
  String get routesDragHint => '번호를 끌어서 우선순위 변경';

  @override
  String routesDownGroup(int count) {
    return '응답 없음($count): 응답하면 제자리로 돌아와요';
  }

  @override
  String routesShowAll(int count) {
    return '모든 경로 보기($count)';
  }

  @override
  String get routesShowFewer => '접기';

  @override
  String get networkTitle => '프라이빗 네트워크';

  @override
  String get networkBody =>
      '같은 네트워크의 기기끼리 서로 보여요. 포트 포워딩 없이, VPN이 꺼져 있어도 RDP가 작동해요.';

  @override
  String get networkRelay => 'Nearspan Relay';

  @override
  String get networkHeadscale => '내 Headscale';

  @override
  String get networkTailscale => 'Tailscale';

  @override
  String get networkNone => '프라이빗 네트워크 없음';

  @override
  String get networkRelayBody =>
      '내 릴레이의 네트워크: 연결 키로 추가한 모든 기기가 패널의 폴더와 함께 들어 있어요.';

  @override
  String get networkHeadscaleBody =>
      '내 Headscale 서버: 서버 주소와 이 기기용 키(preauth key)를 입력하세요.';

  @override
  String get networkTailscaleBody =>
      '공식 Tailscale: 참가를 누른 뒤 브라우저에서 계정에 로그인하세요.';

  @override
  String get networkNoneBody => 'VPN만 사용: 다른 기기에서 RDP로 이 기기에 연결할 수 없어요.';

  @override
  String get headscaleUrl => 'Headscale 주소';

  @override
  String get headscaleKey => '기기 키(preauth key)';

  @override
  String get headscaleKeyHint =>
      '서버에서: headscale preauthkeys create --user <이름>';

  @override
  String get networkJoin => '참가';

  @override
  String get networkJoined => '참가함';

  @override
  String get tailscaleSignIn => 'Tailscale 로그인';

  @override
  String get tailscaleSignInBody => '브라우저에서 로그인하면 기기가 네트워크에 참가해요';

  @override
  String networkOnline(String name) {
    return '$name 네트워크 연결됨';
  }

  @override
  String get networkUnnamed => '프라이빗 네트워크 연결됨';

  @override
  String get networkConnecting => '네트워크에 참가하는 중…';

  @override
  String get meshNeedsSignIn => '네트워크에서 다시 로그인하거나 새 키를 입력하라고 해요.';

  @override
  String get devicesSearch => '기기 검색';

  @override
  String get foldersRelay => '릴레이 폴더';

  @override
  String get foldersLocal => '내 폴더';

  @override
  String get folderNew => '새 폴더';

  @override
  String get folderName => '폴더 이름';

  @override
  String get folderRename => '이름 바꾸기';

  @override
  String get folderDelete => '폴더 삭제';

  @override
  String get folderNone => '폴더 없음';

  @override
  String get moveToFolder => '폴더로 이동';

  @override
  String get relayNotConnected => 'Nearspan Relay에 연결되지 않았어요. VPN은 내 서버를 사용해요.';

  @override
  String get relayConnect => '릴레이에 연결';

  @override
  String get chooseTitle => '어떻게 연결할까요?';

  @override
  String get chooseBody => '아무거나 먼저 시작하세요. 나머지는 나중에 설정에서 추가할 수 있어요.';

  @override
  String get chooseRelay => 'Nearspan Relay 서버';

  @override
  String get chooseRelayBody => '서버 주소와 일회용 연결 키로 패널의 VPN, 예외, 프라이빗 네트워크 사용';

  @override
  String get chooseServer => '내 서버';

  @override
  String get chooseServerBody =>
      '링크 또는 키: VLESS, Hysteria, Trojan, VMess, TUIC, WireGuard, AmneziaWG';

  @override
  String get chooseNetwork => '프라이빗 네트워크만';

  @override
  String get chooseNetworkBody => '내 Headscale 또는 Tailscale: VPN 없이 기기 간 RDP';

  @override
  String get serverTitle => '서버 추가';

  @override
  String get serverBody =>
      '링크(vless://, hy2://, trojan://, vmess://, tuic://, ss://…), Amnezia 키(vpn://), WireGuard 또는 AmneziaWG 설정, sing-box, Hiddify, Xray, Clash 설정 또는 구독 URL을 붙여넣으세요.';

  @override
  String get serverField => '링크, 키 또는 설정';

  @override
  String get serverAdd => '추가';

  @override
  String get serverNothingFound => '이 텍스트에서 사용할 수 있는 서버를 찾지 못했어요.';

  @override
  String get errNoRoutes => '먼저 서버를 추가하세요: 연결 키로 릴레이를 연결하거나 내 링크를 추가하면 돼요.';

  @override
  String get noRoutesHint => 'VPN을 켜려면 서버를 추가하세요: 내 링크 또는 연결 키로 릴레이.';

  @override
  String get addServer => '서버 추가';

  @override
  String get routesEmpty =>
      '아직 경로가 없어요. 내 서버를 추가하거나 연결 키로 Nearspan Relay에 연결하세요.';

  @override
  String get leaveRelay => '릴레이에서 나가기';

  @override
  String get leaveRelayTitle => 'Nearspan Relay에서 나갈까요?';

  @override
  String get leaveRelayBody =>
      '릴레이의 경로, 규칙 세트, 프라이빗 네트워크가 이 기기에서 사라져요. 내 서버와 네트워크는 남아요. 새 연결 키로 다시 연결할 수 있어요.';

  @override
  String get workWithoutRelay => '릴레이 없이 계속';

  @override
  String get networkTurnOff => '프라이빗 네트워크 끄기';

  @override
  String get networkIsOff => '프라이빗 네트워크가 꺼져 있어요';

  @override
  String get signInPage => '로그인 페이지 열기';

  @override
  String get errRoutesUnrecognized =>
      '경로를 찾지 못했어요. 사용할 수 있는 것: 링크(vless://, vmess://, trojan://, hy2://, ss://, tuic://…), sing-box, Hiddify, Xray, Clash 설정, WireGuard 또는 AmneziaWG 설정, 구독 URL, 프록시(socks5://, http://, https:// 또는 호스트:포트:사용자 이름:비밀번호 형식의 줄).';

  @override
  String errRouteInvalid(String detail) {
    return '경로를 인식했지만 사용할 수 없어요: $detail';
  }

  @override
  String get errRoutesLimit => '내 경로는 최대 32개까지예요. 일부를 삭제하고 다시 시도하세요.';

  @override
  String get share => '공유';

  @override
  String get shareRouteTitle => '경로 공유';

  @override
  String get shareSubscriptionTitle => '구독 공유';

  @override
  String get shareSecretWarning =>
      '링크에는 서버 접속 키가 들어 있어요. 링크를 받은 사람은 누구나 내 비용으로 서버를 쓸 수 있어요. 신뢰하는 사람에게만 보내세요.';

  @override
  String get shareQrHint => '다른 기기의 앱으로 코드를 스캔하거나, 링크를 복사해 거기에 붙여넣으세요.';

  @override
  String get shareQrTooLong => '링크가 너무 길어 QR 코드로 만들 수 없어요 — 대신 복사하세요.';

  @override
  String get shareQrLabel => '링크 QR 코드';

  @override
  String get shareCopy => '링크 복사';

  @override
  String get routeBroken => '잘못됨';

  @override
  String get routeServicesBadge => '선택한 서비스 전용';

  @override
  String get routeViaVpn => 'VPN 경유';

  @override
  String get routeDirectly => '직접';

  @override
  String get routeUse => '경로 용도';

  @override
  String get routeServicesOnly => '선택한 서비스 전용';

  @override
  String get routeServicesOnlyBody =>
      '이 경로는 자동 전환에 참여하지 않고, 내가 보낸 트래픽만 전달해요. 유료 프록시가 모든 트래픽을 떠맡는 일이 없어요.';

  @override
  String get routeThroughVpn => 'VPN을 거쳐 연결';

  @override
  String get routeThroughVpnBody =>
      '프록시 연결이 VPN 안에서 이뤄져요. 통신사는 프록시도 비밀번호도 볼 수 없고 차단할 수도 없어요. 프록시가 집 주소만 허용한다면 끄세요.';

  @override
  String get routeThroughVpnLocal => '프록시가 이 기기나 로컬 네트워크에 있어서 항상 직접 연결해요.';

  @override
  String get exitCheck => '사이트에 보이는 주소 확인';

  @override
  String exitResult(String ip, String country, int ms) {
    return '사이트에 보이는 주소: $ip($country), 응답 $ms ms';
  }

  @override
  String get exitVpnOff => '주소를 확인하려면 VPN을 켜세요.';

  @override
  String get exitFailed => '경로가 응답하지 않아요. 주소, 사용자 이름, 비밀번호를 확인하세요.';

  @override
  String get proxyAddedForServices =>
      '프록시를 선택한 서비스용 출구로 추가했어요. 옆의 설정 아이콘을 눌러 서비스를 고르세요.';

  @override
  String get errLastRoute => '연결할 수 있는 유일한 경로라서 선택한 서비스 전용으로 둘 수 없어요.';

  @override
  String get errBusy => '잠시만요. 이전 작업이 아직 끝나지 않았어요.';

  @override
  String get ruleRouteAuto => 'VPN 경로(자동)';

  @override
  String get ruleRouteLabel => '사용할 경로';

  @override
  String ruleVia(String route) {
    return '$route 경유';
  }

  @override
  String get tourWelcomeTitle => 'Nearspan에 오신 것을 환영해요';

  @override
  String get tourWelcomeBody =>
      'Nearspan은 내 컴퓨터와 휴대폰을 하나의 프라이빗 네트워크로 묶고, 인터넷 트래픽을 내 서버로 보내요. 몇 분이면 어디에 무엇이 있는지 알 수 있어요.';

  @override
  String get tourStart => '시작';

  @override
  String get tourSkip => '건너뛰기';

  @override
  String get tourDone => '완료';

  @override
  String get tourConnectTitle => '연결';

  @override
  String get tourConnectBody =>
      '버튼 하나로 보호를 켜고 꺼요. 버튼을 둘러싼 링과 아래 문구가 지금 상태를 알려 줘요.';

  @override
  String get tourSettingsTitle => '설정';

  @override
  String get tourSettingsBody => '가끔 바꾸는 모든 것이 여기 있어요.';

  @override
  String get tourConnectPoints =>
      '초록 링: 보호 중, 트래픽이 기본 경로로 가요\n노랑: 기본 경로가 응답하지 않아 예비 경로로 연결 중\n파랑에 움직이는 호: 연결 중';

  @override
  String get tourRoutesBody =>
      '서버까지 여러 경로가 있어요. Nearspan은 경로를 확인하고, 지금 경로가 응답하지 않으면 알아서 다음 경로로 넘어가요.';

  @override
  String get tourRoutesPoints =>
      '경로를 탭하면 그 경로로 전환돼요. \"자동으로 되돌리기\"는 경로 메뉴에 있어요\n번호를 끌어서 순서 변경\n내 프록시와 구독은 설정에서 추가';

  @override
  String get tourDevicesBody => '내 컴퓨터와 휴대폰이 어디에 있든 하나의 프라이빗 네트워크로 연결돼요.';

  @override
  String get tourDevicesPoints =>
      '기기마다 주소와 경로가 있어요: 직접 또는 서버 경유\n클릭 한 번으로 Windows 원격 데스크톱\n기기가 많으면 폴더와 검색';

  @override
  String get tourExceptionsBody =>
      '여기서 직접 연결하거나 차단할 항목을 정해요. 나머지는 모두 VPN을 거쳐요.';

  @override
  String get tourExceptionsPoints =>
      '사이트, IP, 앱을 붙여넣으면 종류를 알아서 인식\n세 가지 동작: 직접, VPN 경유, 차단\n내 규칙 세트와 릴레이의 규칙 세트를 각각 스위치 하나로 켜기';

  @override
  String get tourActivityBody =>
      '기록을 탭하면 왜 그 경로로 갔는지 보고 다른 경로로 보낼 수 있어요. 기록은 이 기기에만 24시간 동안 보관돼요.';

  @override
  String get tourSettingsPoints =>
      '언어, 테마, 팔레트\n링크나 구독으로 추가하는 내 경로, QR 코드로 공유\n업데이트, 프라이빗 네트워크, 이 둘러보기 다시 보기';

  @override
  String get tourDoneTitle => '준비 완료';

  @override
  String get tourDoneBody => '이 버튼을 누르면 VPN이 켜져요.';

  @override
  String get tourDoneBodyNoRoutes => 'VPN을 켜려면 설정에서 서버를 추가하세요.';

  @override
  String get tourDoneAndroid =>
      '처음에는 Android가 VPN 권한을, Nearspan이 알림 허용 여부를 물어봐요.';

  @override
  String get tourAgainTitle => '앱 둘러보기';

  @override
  String get tourAgainBody =>
      '연결, 경로, 기기, 예외, 활동 로그, 설정까지 모든 화면을 안내해요. 몇 분이면 끝나요.';

  @override
  String get tourAgain => '둘러보기 다시 보기';

  @override
  String get aboutTitle => '정보';

  @override
  String get aboutFree =>
      '자유 소프트웨어예요. GNU GPL 버전 3 이상의 조건에 따라 연구, 수정, 공유할 수 있어요. 어떠한 보증도 제공하지 않아요.';

  @override
  String get aboutSite => '제품 웹사이트';

  @override
  String get aboutWhatsNew => '새로운 기능';

  @override
  String get aboutSource => '소스 코드';

  @override
  String get aboutLicence => '라이선스';

  @override
  String get licenceCopy => '텍스트 복사';

  @override
  String get aboutLicences => '타사 라이선스';

  @override
  String get aboutCopy => '정보 복사';

  @override
  String get licencesCore => '네트워크 코어';

  @override
  String get licencesApp => '앱';

  @override
  String get licencesVendored => 'Nearspan에 포함된 사본, 자체 수정 포함';

  @override
  String get proxyAdd => '프록시 추가';

  @override
  String get proxyEdit => '프록시 편집';

  @override
  String get proxyType => '유형';

  @override
  String get proxyAddress => '주소';

  @override
  String get proxyAddressHint =>
      '판매자에게 받은 줄이나 링크를 통째로 붙여넣어도 돼요. 나머지 칸은 자동으로 채워져요.';

  @override
  String get proxyPort => '포트';

  @override
  String get proxyLogin => '사용자 이름(있는 경우)';

  @override
  String get proxyPassword => '비밀번호(있는 경우)';

  @override
  String get proxyPasswordKeep => '현재 비밀번호를 유지하려면 비워 두세요.';

  @override
  String get proxyPasswordShow => '비밀번호 표시';

  @override
  String get proxyPasswordHide => '비밀번호 숨기기';

  @override
  String get proxyName => '이름(선택 사항)';

  @override
  String get proxyUseAll => '모든 트래픽에 사용';

  @override
  String get proxyUseAllBody =>
      '다른 경로처럼 기기가 이 프록시를 통해 인터넷에 연결하고, 프록시가 응답하지 않으면 다른 경로로 넘어가요.';

  @override
  String get proxyUseServices => '선택한 서비스 전용';

  @override
  String get proxyUseServicesBody => '프록시는 예외와 “경로 용도”에서 지정한 트래픽만 전달해요.';

  @override
  String get proxyPlainHint =>
      '사용자 이름과 비밀번호가 암호화되지 않은 채 이 프록시로 전송돼요. HTTPS 프록시를 쓰면 보호돼요.';

  @override
  String get proxyAddressRequired => '프록시 주소를 입력하세요.';

  @override
  String get proxyPortInvalid => '포트는 1~65535 사이의 숫자예요.';

  @override
  String get proxyLoginRequired => '비밀번호에는 사용자 이름이 필요해요. 사용자 이름을 입력하세요.';

  @override
  String get proxyUseForAll => '모든 트래픽에 사용';

  @override
  String get proxyAddressInvalid =>
      '주소에는 포트, 공백, http:// 없이 서버 이름이나 IP 주소만 입력하세요. 포트는 옆 칸에 입력해요.';

  @override
  String get proxyPasswordAgain =>
      '유형, 주소 또는 포트가 바뀌었어요. 비밀번호를 다시 입력하세요. 저장된 비밀번호는 처음 입력한 서버에만 전송돼요.';

  @override
  String get proxyLoginColon =>
      'HTTP 또는 HTTPS 프록시의 사용자 이름에는 콜론을 쓸 수 없어요. 판매자가 그런 사용자 이름을 줬고 프록시가 SOCKS5를 지원한다면 SOCKS5를 선택하세요.';

  @override
  String proxyCredentialsTooLong(int max) {
    return '사용자 이름 또는 비밀번호가 너무 길어요. 각각 최대 $max바이트까지예요(영문자는 1바이트, 한글은 3바이트).';
  }

  @override
  String get proxyAlreadyAdded => '이 프록시는 이미 목록에 있어요.';

  @override
  String get proxyUsedForAll => '이제 이 프록시를 모든 트래픽에 사용해요.';

  @override
  String get proxiesUsedForAll => '이제 이 프록시들을 모든 트래픽에 사용해요.';

  @override
  String get routeTcpOnlyBadge => 'TCP 전용';

  @override
  String get routeTcpOnlyBody =>
      '이 경로는 TCP만 전달해요. 사용하는 동안 앱의 UDP(QUIC, 통화)는 바로 거부되고 TCP로 전환돼요.';

  @override
  String get routeTcpOnlySocks =>
      '프록시 서버가 UDP를 지원한다면 아래 버튼으로 주소를 확인하세요. Nearspan이 다시 확인해요.';

  @override
  String get errNotProxy => '이 경로는 프록시로 편집할 수 없어요. 삭제한 뒤 다시 추가하세요.';

  @override
  String get feedbackTitle => '피드백';

  @override
  String get feedbackMessage => '무슨 일이 있었는지, 무엇을 개선하면 좋을지';

  @override
  String get feedbackEmail => '회신 주소(선택 사항)';

  @override
  String get feedbackScreenshot => '스크린샷 첨부';

  @override
  String get feedbackLog => '디버그 로그 첨부';

  @override
  String get feedbackMeta => '메시지와 함께 버전, 시스템, 언어, 화면 이름이 전송됩니다.';

  @override
  String get feedbackSend => '보내기';

  @override
  String feedbackSent(String id) {
    return '메시지를 보냈습니다. 접수 번호: $id.';
  }

  @override
  String get feedbackFailed => '보내지 못했습니다. 텍스트는 저장되었으니 다시 시도해 주세요.';

  @override
  String get feedbackLogCleaned => '로그에서 컴퓨터 이름, 사용자 이름, 주소, 사용자 폴더를 먼저 지웁니다.';

  @override
  String get feedbackEmailInvalid => '메일 주소 형식이 아닙니다';

  @override
  String feedbackFallback(String email) {
    return '$email(으)로 스튜디오에 메일을 보내셔도 됩니다.';
  }

  @override
  String get notifyAskTitle => 'VPN이 켜져 있을 때 알림';

  @override
  String get notifyAskBody =>
      'VPN이 켜져 있는 동안 Android에 Nearspan 알림이 표시돼 보호가 작동 중임을 알 수 있어요. 알림이 없어도 VPN은 똑같이 작동해요.';

  @override
  String get notifyAskContinue => '계속';

  @override
  String get notifyAskSkip => '알림 없이';

  @override
  String get clipboardOfferTitle => '클립보드에서 추가할까요?';

  @override
  String clipboardOfferRoutes(String host) {
    return '클립보드에 $host 서버 링크가 있어요.';
  }

  @override
  String clipboardOfferSubscription(String host) {
    return '클립보드에 $host의 구독이 있어요.';
  }

  @override
  String clipboardOfferEnroll(String host) {
    return '클립보드에 릴레이 $host 연결 링크가 있어요.';
  }

  @override
  String get clipboardOfferDismiss => '나중에 하기';

  @override
  String get clipboardOfferOpen => '열기';

  @override
  String get scanQr => 'QR 코드 스캔';

  @override
  String get scanQrHint => '카메라를 QR 코드에 맞추세요';

  @override
  String get scanQrDenied => '코드를 읽으려면 Nearspan에 카메라 권한이 필요해요. 시스템 설정에서 허용하세요.';

  @override
  String get scanNotALink => '이 코드에는 서버 링크, 구독, 릴레이 링크가 없어요.';

  @override
  String get scanAlreadyAdded => '이미 추가돼 있어요.';

  @override
  String get speedTest => '경로 응답 시간 테스트';

  @override
  String get speedSortBySpeed => '응답 시간';

  @override
  String get speedSortByOrder => '우선순위';

  @override
  String speedUseFastest(String route) {
    return '가장 빠른 경로 고정: $route';
  }

  @override
  String speedPinned(String route) {
    return '$route 경로를 고정했어요. 자동 전환이 꺼졌어요';
  }

  @override
  String get speedNoAnswer => '응답 없음';

  @override
  String get speedNeedsVpn => 'VPN을 켜야 테스트 가능';

  @override
  String speedFailed(String error) {
    return '경로를 테스트하지 못했어요: $error';
  }

  @override
  String subscriptionUsedOf(String used, String total) {
    return '$total 중 $used 사용';
  }

  @override
  String subscriptionUsed(String used) {
    return '$used 사용';
  }

  @override
  String subscriptionExpires(String date) {
    return '$date에 만료';
  }

  @override
  String subscriptionExpired(String date) {
    return '$date에 만료됨';
  }

  @override
  String get modeTitle => 'VPN을 끌 때까지 적용할 모드';

  @override
  String modeShown(String mode) {
    return '모드: $mode';
  }

  @override
  String get modeRules => '규칙';

  @override
  String get modeRulesBody => '예외와 규칙 세트에 따라 VPN을 거칠 항목이 정해져요.';

  @override
  String get modeGlobal => '모두 VPN 경유';

  @override
  String get modeGlobalBody =>
      '예외와 규칙 세트는 VPN을 끌 때까지 쉬어요. 로컬 네트워크와 프라이빗 네트워크는 그대로 작동해요.';

  @override
  String get modeDirect => '모두 직접';

  @override
  String get modeDirectBody =>
      '프라이빗 네트워크를 뺀 모든 트래픽이 직접 연결돼요. 내 기기에는 계속 연결할 수 있어요.';

  @override
  String stateTrustedSub(String network) {
    return '신뢰하는 네트워크 $network: 다른 네트워크에서는 VPN이 자동으로 다시 켜져요. 연결을 누르면 네트워크가 바뀔 때까지 켜져요.';
  }

  @override
  String get trustedTitle => '신뢰하는 Wi-Fi 네트워크';

  @override
  String get trustedBody =>
      '이 네트워크에서는 VPN과 킬 스위치가 일시 중지돼 트래픽이 보호되지 않아요. 비밀번호가 있는 내 네트워크만 추가하세요 — 같은 이름의 개방형 네트워크는 절대 신뢰하지 않아요.';

  @override
  String get trustedHint => '예: Home';

  @override
  String trustedHere(String network) {
    return '$network · 현재 네트워크';
  }

  @override
  String trustedAddCurrent(String network) {
    return '현재 네트워크 추가: $network';
  }

  @override
  String get trustedLocationTitle => '위치 권한';

  @override
  String get trustedLocationBody =>
      'Android는 위치 권한이 있는 앱에만 Wi-Fi 네트워크 이름을 알려 줘요. Nearspan은 신뢰하는 네트워크를 알아보기 위해 네트워크 이름만 읽고, 내 위치는 알아내지 않아요. 앱이 닫혀 있을 때도 작동하게 하려면 \"항상 허용\"을 선택하세요.';

  @override
  String get trustedLocationDenied =>
      '위치 권한이 없으면 Android가 네트워크 이름을 알려 주지 않아 신뢰하는 네트워크가 작동하지 않아요. 시스템 설정에서 허용할 수 있어요.';

  @override
  String get trustedLocationForeground =>
      '위치 권한이 앱을 사용하는 동안에만 허용돼 있어요. 앱이 닫혀 있으면 네트워크 변경을 놓칠 수 있어요.';

  @override
  String trustedReadFailed(String error) {
    return 'Wi-Fi 네트워크 이름을 읽지 못했어요: $error';
  }

  @override
  String get trustedAddByName => '이름으로 네트워크 추가';

  @override
  String get trustedTooLong => 'Wi-Fi 이름은 최대 32바이트예요';

  @override
  String get stateDirect => '모두 직접';

  @override
  String get stateDirectSub => 'VPN이 보호하지 않아요: 프라이빗 네트워크를 뺀 모든 트래픽이 직접 연결돼요';

  @override
  String get stateRouteTaken => '트래픽이 VPN을 거치지 않아요';

  @override
  String stateRouteTakenSub(String adapter) {
    return '다른 어댑터 $adapter이(가) 트래픽을 전달하고 있어요. 다른 VPN일 가능성이 커요. 끄면 트래픽이 Nearspan을 거쳐요';
  }

  @override
  String trustedOpen(String network) {
    return '“$network”에는 비밀번호가 없어서 신뢰하지 않아요. VPN은 켜진 채로 유지돼요.';
  }

  @override
  String get trustedLockdown =>
      'Android의 “VPN 없는 연결 차단”이 켜져 있어요. VPN 없이는 휴대폰이 인터넷에 연결되지 않으므로 신뢰하는 네트워크에서도 VPN이 일시 중지되지 않아요. 사용하려면 시스템 VPN 설정에서 이 옵션을 끄세요.';

  @override
  String get groupsTitle => '경로 그룹';

  @override
  String get groupsEdit => '경로 그룹';

  @override
  String get groupsIntro =>
      '그룹은 하나의 선택지예요(예: 국가). VPN이나 규칙은 그 그룹을 유지하며 그룹 안의 경로를 순서대로 오가요. 어느 경로도 응답하지 않으면 설정에 따라 다음 그룹에 넘기거나 기다려요.';

  @override
  String get groupsByCountry => '국가별';

  @override
  String get groupsByCountryHint =>
      '경로 이름에서 찾은 국가마다 그룹을 만들어요. 직접 만든 그룹은 그대로 남아요.';

  @override
  String get groupsByCountrySaveFirst => '먼저 변경 사항을 저장하거나 닫으세요';

  @override
  String get groupAdd => '새 그룹';

  @override
  String groupNewName(int n) {
    return '그룹 $n';
  }

  @override
  String get groupName => '이름';

  @override
  String get groupNameRequired => '그룹 이름을 입력하세요';

  @override
  String groupNameTooLong(int max) {
    return '최대 $max자';
  }

  @override
  String get groupMoveUp => '위로';

  @override
  String get groupMoveDown => '아래로';

  @override
  String get groupRemove => '그룹 삭제(경로는 남아요)';

  @override
  String get groupWhenDownLabel => '그룹의 경로가 모두 응답하지 않을 때';

  @override
  String get groupWhenDownNext => '다음 그룹으로 이동';

  @override
  String get groupWhenDownWait => '이 그룹 기다리기';

  @override
  String get groupWhenDownNextHint =>
      '트래픽이 다음 그룹으로 순서대로 옮겨 갔다가, 그룹이 다시 작동하면 돌아와요.';

  @override
  String get groupWhenDownWaitHint =>
      '트래픽이 이 그룹의 경로를 기다려요. 킬 스위치가 켜져 있으면 인터넷도 기다려요.';

  @override
  String get groupEmpty => '아직 경로가 없어요. 경로 옆 메뉴에서 추가하세요.';

  @override
  String groupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '경로 $count개가 지금은 없어요. 자리는 그대로 유지돼요.',
    );
    return '$_temp0';
  }

  @override
  String get groupsUngrouped => '그룹 없음';

  @override
  String get groupsUngroupedHint => '그룹 다음에, 경로 카드 순서대로 사용돼요.';

  @override
  String get groupMoveRoute => '그룹으로 이동';

  @override
  String groupMoveTo(String name) {
    return '“$name”(으)로';
  }

  @override
  String get groupTakeOut => '그룹에서 빼기';

  @override
  String groupPickItem(String name) {
    return '그룹: $name';
  }

  @override
  String routesGroupHint(String name) {
    return '그룹: $name';
  }

  @override
  String get groupDownWaiting => '응답 없음: 경로를 기다리는 중';

  @override
  String groupDownElsewhere(String route) {
    return '응답 없음: 지금은 $route 경유';
  }

  @override
  String groupRouteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '경로 $count개',
    );
    return '$_temp0';
  }

  @override
  String get groupSelected => '선택됨';

  @override
  String get groupSelectHint => '트래픽이 이 그룹의 경로로만 가요';

  @override
  String get groupSelect => '이 그룹만 사용';

  @override
  String get groupUseAll => '모든 경로(자동)';

  @override
  String get groupOpen => '경로 보기';

  @override
  String get groupClose => '경로 숨기기';

  @override
  String get reportProblem => '문제 신고';

  @override
  String get toursSetting => '안내 둘러보기 표시';

  @override
  String get toursSettingBody => '첫 설정 후 화면마다 도움말을 보여 줘요.';

  @override
  String get stateMeshOnly => '프라이빗 네트워크 켜짐';

  @override
  String get stateMeshOnlySub => 'VPN 미설정 · 내 기기 간 RDP 사용 가능';

  @override
  String get cancel => '취소';

  @override
  String get networkOffTitle => '프라이빗 네트워크를 끌까요?';

  @override
  String get networkOffBody => '내 기기에서 이 PC에 연결할 수 없게 되고, 열려 있는 RDP 세션이 끊겨요.';

  @override
  String get networkOffBodyMobile =>
      '네트워크의 기기에 연결할 수 없게 되고, 열려 있는 RDP 세션이 끊겨요.';

  @override
  String get networkOffConfirm => '네트워크 끄기';

  @override
  String networkSwitchTitle(String network) {
    return '$network(으)로 전환할까요?';
  }

  @override
  String networkSwitchBody(String from) {
    return '이 기기가 $from에서 나가요. 그 네트워크의 기기에 연결할 수 없게 되고, 열려 있는 RDP 세션이 끊겨요.';
  }

  @override
  String networkSwitchTo(String network) {
    return '$network(으)로 전환';
  }

  @override
  String get networkCurrentMark => '현재';

  @override
  String networkStatusUp(String network) {
    return '현재: $network · 작동 중';
  }

  @override
  String networkStatusConnecting(String network) {
    return '현재: $network · 연결 중…';
  }

  @override
  String networkStatusSignIn(String network) {
    return '현재: $network · 로그인 필요';
  }

  @override
  String get networkStatusNone => '현재 프라이빗 네트워크 없음';

  @override
  String get rdpTurnOffTitle => '이 PC 접근을 끌까요?';

  @override
  String get rdpTurnOffBody =>
      '내 기기에서 더 이상 RDP로 이 PC에 연결할 수 없고, 열려 있는 세션이 끊길 수 있어요.';

  @override
  String rdpNotReadyTitle(String name) {
    return '$name에서 연결을 허용하지 않아요';
  }

  @override
  String get rdpNotReadyBody => '그 PC에서 Nearspan → 기기 → “이 PC로의 연결 허용”을 여세요.';

  @override
  String get rdpConnectAnyway => '그래도 연결';

  @override
  String get pathNoReply => '응답 없음';

  @override
  String get devicesEmpty =>
      '아직 다른 기기가 없어요. 다른 기기에 Nearspan을 설치하고 연결 키로 추가하세요.';

  @override
  String get devicesEmptyOwn =>
      '아직 다른 기기가 없어요. 다른 기기에 Nearspan이나 Tailscale을 설치하고 같은 네트워크에 로그인하세요.';

  @override
  String devicesNoMatch(String query) {
    return '“$query” 검색 결과 없음';
  }

  @override
  String get searchClear => '검색어 지우기';

  @override
  String get rdpOnIncomplete => '켜짐, 일부 설정 미완료';

  @override
  String rdpChecksPassed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '검사 $count개 모두 통과',
      one: '검사 통과',
    );
    return '$_temp0';
  }

  @override
  String get detailsShow => '자세히';

  @override
  String get detailsHide => '접기';

  @override
  String get meshAlwaysBodyMobile => 'VPN이 꺼져 있어도 네트워크의 기기에 연결할 수 있어요';

  @override
  String get meshStoppedMobile => '프라이빗 네트워크가 꺼져 있어요. 네트워크의 기기에 연결할 수 없어요.';

  @override
  String get meshTurnOn => '프라이빗 네트워크 켜기';

  @override
  String get connectVpn => 'VPN 연결';

  @override
  String get folderExists => '같은 이름의 폴더가 이미 있어요';

  @override
  String get folderEmpty => '비어 있음';

  @override
  String get folderActions => '폴더 작업';

  @override
  String get folderDeleted => '폴더를 삭제했어요';

  @override
  String get undo => '실행 취소';

  @override
  String get folderCreate => '폴더 만들기';

  @override
  String get rdpUnsupportedTitle => '이 PC로의 연결';

  @override
  String get copyAddress => '주소 복사';

  @override
  String get rdpAddressCopied => '주소를 복사했어요. Windows App에 추가하세요';

  @override
  String get rdpPhoneStepsShort =>
      '주소가 복사돼요. Windows App에서 “+” → “PC 추가”를 탭하고 붙여넣으세요. 한 번만 하면 돼요. 이후에는 PC가 목록에 남아요.';

  @override
  String get rdpPhoneInstall => 'Windows App을 설치한 다음 연결을 다시 탭하세요';

  @override
  String get stateUnknown => '상태 알 수 없음';

  @override
  String get stateUnknownSub => 'Nearspan 서비스와 연결되지 않음';

  @override
  String get stateBlocking => '인터넷 차단 중';

  @override
  String get stateHeld => '킬 스위치가 인터넷을 차단 중';

  @override
  String get stateTrustedPaused => '일시 중지됨';

  @override
  String get killSwitchNotOn => '킬 스위치가 켜지지 않았어요. VPN이 끊기면 트래픽이 직접 연결돼요';

  @override
  String get statTitle => '최근 24시간 트래픽';

  @override
  String statAsOf(String time) {
    return '$time 기준';
  }

  @override
  String get quickAddHintPhone => '도메인, 링크 또는 IP';

  @override
  String get groupUse => '사용';

  @override
  String get groupNotAnswering => '응답 없음';

  @override
  String get routesOrder => '정렬:';

  @override
  String get routesDragOff => '끌어서 이동 꺼짐';

  @override
  String speedTestedAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count분 전 테스트',
      zero: '방금 테스트함',
    );
    return '$_temp0';
  }

  @override
  String latencyTested(int ms) {
    return '테스트: $ms ms';
  }

  @override
  String get speedFailedGeneric => '경로를 테스트하지 못했어요. 서비스가 응답하지 않았어요';

  @override
  String updateBanner(String version) {
    return 'Nearspan $version 설치 준비 완료 · VPN이 몇 초간 끊겨요';
  }

  @override
  String get updateInstallButton => '업데이트 설치';

  @override
  String get groupsTitleShort => '그룹';

  @override
  String get routesActions => '경로 작업';

  @override
  String get routeMoveUp => '위로 이동';

  @override
  String get routeMoveDown => '아래로 이동';

  @override
  String get smartFieldHintAndroid => '링크, 도메인, IP 또는 앱 패키지(com.example.app)';

  @override
  String detectedNothingAndroid(String section) {
    return '사이트, IP, 앱이 아닌 것 같아요. 예: youtube.com, 10.0.0.0/8, com.example.app. 앱은 “$section” 목록에서 고르는 게 더 쉬워요';
  }

  @override
  String get smartFieldHintNoApps => '링크, 도메인 또는 IP';

  @override
  String get detectedNothingNoApps =>
      '사이트나 IP가 아닌 것 같아요. 예: youtube.com, 10.0.0.0/8';

  @override
  String get quickAddTitleNoApps => '사이트를 직접 연결로';

  @override
  String detectedSkippedNamed(int count, String list) {
    return '인식 안 됨: $count개($list)';
  }

  @override
  String ruleAddedWhere(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'direct': '직접',
      'proxy': 'VPN 경유',
      'block': '차단',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String ruleAddedWhereVia(String route) {
    return 'VPN 경유($route)';
  }

  @override
  String ruleAddedOne(String value, String where) {
    return '$value 추가됨 — $where';
  }

  @override
  String rulesAddedCount(int count, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '규칙 $count개 추가됨 — $where',
    );
    return '$_temp0';
  }

  @override
  String rulesLeftInField(String list) {
    return '인식되지 않아 입력란에 남김: $list';
  }

  @override
  String exceptionsModeOff(String mode) {
    return '“$mode” 모드라서 예외와 세트가 적용되지 않아요';
  }

  @override
  String exceptionsModeBack(String mode) {
    return '“$mode” 모드로 전환';
  }

  @override
  String get ruleRemoved => '규칙을 삭제했어요';

  @override
  String get ruleRemovedUndo => '실행 취소';

  @override
  String get ruleRouteGone => '경로 삭제됨';

  @override
  String get setsOrderNote => '내 규칙이 세트보다, 내 세트가 릴레이 세트보다 우선해요';

  @override
  String get setsMine => '내 세트';

  @override
  String get setsFromRelay => '릴레이에서';

  @override
  String get setCopyShort => '내 세트로 복사';

  @override
  String setExportDoneIn(int count, String folder) {
    return '저장한 파일: $count개. 폴더: $folder';
  }

  @override
  String setImportAddedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '세트 $count개를 가져왔어요.',
    );
    return '$_temp0';
  }

  @override
  String setImportReplacedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '세트 $count개를 바꿨어요.',
    );
    return '$_temp0';
  }

  @override
  String setImportSkippedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '파일 $count개를 건너뛰었어요.',
    );
    return '$_temp0';
  }

  @override
  String get setCreate => '세트 만들기';

  @override
  String setBadLinesAt(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$lines행: 도메인, IP 주소, 앱이 아니에요',
    );
    return '$_temp0';
  }

  @override
  String setBareWord(String line, String word, String zone) {
    return '$line행: “$word”은(는) 사이트나 앱이 아니에요. 프로그램: $word.exe, Android 앱: com.example.app, 전체 영역: .$zone';
  }

  @override
  String setGoToLine(String line) {
    return '$line행으로 이동';
  }

  @override
  String appBypassFromSet(String name) {
    return '“$name” 세트에서';
  }

  @override
  String appBypassReplaceTitle(String app) {
    return '$app의 규칙을 바꿀까요?';
  }

  @override
  String appBypassReplaceBody(String action) {
    return '지금은 “$action” 규칙이 적용돼 있어요. 앱이 VPN에서 빠지고 이 규칙은 바뀌어요.';
  }

  @override
  String get appBypassReplace => '바꾸기';

  @override
  String get trustedMore =>
      '비밀번호를 아는 사람은 누구나 똑같은 네트워크를 만들 수 있어요. 다른 네트워크에서는 VPN이 자동으로 다시 켜져요. 버튼을 직접 누르면 네트워크가 바뀔 때까지 유지돼요.';

  @override
  String trustedHerePaused(String network) {
    return '$network · VPN 일시 중지';
  }

  @override
  String get trustedDuplicate => '이미 목록에 있는 네트워크예요';

  @override
  String trustedRemove(String network) {
    return '$network 삭제';
  }

  @override
  String setBadLinesList(String several, String lines) {
    String _temp0 = intl.Intl.selectLogic(several, {
      'yes': '$lines행: 도메인, IP 주소, 앱이 아니에요',
      'other': '$lines행: 도메인, IP 주소, 앱이 아니에요',
    });
    return '$_temp0';
  }

  @override
  String get notifyAllow => '알림 허용';

  @override
  String get notifyNoThanks => '괜찮아요';

  @override
  String get notifyAskLater => '나중에 설정에서 켤 수 있어요.';

  @override
  String get notifySetting => 'VPN이 켜져 있는 동안 알림';

  @override
  String get notifySettingBody => '보호가 작동 중임을 보여 줘요. 알림이 없어도 VPN은 똑같이 작동해요.';

  @override
  String get tourDoneBodyConnected => 'VPN이 켜져 있어요. 같은 버튼으로 끌 수 있어요.';

  @override
  String get livePaused => '일시 중지: VPN 꺼짐';

  @override
  String get liveNoService => '일시 중지: 서비스가 응답하지 않음';

  @override
  String ruleNowDirect(String value) {
    return '$value: 이제 직접 연결돼요';
  }

  @override
  String ruleNowVpn(String value) {
    return '$value: 이제 VPN을 거쳐요';
  }

  @override
  String ruleExplain(String what, String way) {
    return '예외: $what → $way';
  }

  @override
  String ruleExplainSet(String what, String way) {
    return '규칙 세트 $what → $way';
  }

  @override
  String get ruleExplainMesh => '프라이빗 네트워크 주소 → 기기 간';

  @override
  String get ruleExplainLocal => '로컬 주소 → 직접';

  @override
  String get ruleWayDirect => '직접';

  @override
  String get ruleWayVpn => 'VPN 경유';

  @override
  String ruleWayRoute(String route) {
    return '$route 경유';
  }

  @override
  String get ruleWayBlock => '차단';

  @override
  String get whyRuleRaw => '일치한 규칙:';

  @override
  String get activityClosed => '종료됨';

  @override
  String routeRemoveTitle(String name) {
    return '“$name” 경로를 삭제할까요?';
  }

  @override
  String get routeRemoveBody => '링크와 비밀번호는 복구할 수 없어요. 다시 추가해야 해요.';

  @override
  String get routeRemove => '경로 삭제';

  @override
  String subscriptionRemoveTitle(String host) {
    return '$host 구독을 삭제할까요?';
  }

  @override
  String subscriptionRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '경로 $count개도 함께 삭제돼요.',
      zero: '지금은 경로가 없어요.',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionRemove => '구독 삭제';

  @override
  String get moreActions => '더보기';

  @override
  String get autoConnectBodyMobile =>
      '휴대폰을 다시 시작하거나 오류가 생긴 뒤 Nearspan이 자동으로 연결해요';

  @override
  String get killSwitchBodyMobile =>
      '모든 경로가 끊기면 VPN이 돌아올 때까지 인터넷을 막아요. 끄면 그동안 트래픽이 보호 없이 직접 연결돼요.';

  @override
  String get aboutPrivacy => '개인정보 보호';

  @override
  String get aboutLegal => '법률 정보';

  @override
  String get privacyPolicyLink => '개인정보 처리방침';

  @override
  String updateInstalledLine(String version) {
    return '현재 버전 $version';
  }

  @override
  String updateCheckedAt(String time) {
    return '$time에 확인함';
  }

  @override
  String updateCheckedOn(String date) {
    return '$date에 확인함';
  }

  @override
  String get updateNotesMore => '더 보기';

  @override
  String get updateNotesLess => '접기';

  @override
  String get agentsAccess => '에이전트 권한';

  @override
  String get agentsReadOnly => '에이전트는 보기만';

  @override
  String get agentsMayChange => '에이전트가 설정 변경 가능';

  @override
  String get agentsChoiceNote => '이미 연결된 에이전트는 기존 권한을 유지해요. 바꾸려면 다시 연결하세요.';

  @override
  String get agentsClient => '클라이언트';

  @override
  String get agentsAnyClient => '모든 클라이언트';

  @override
  String get agentsCommandHint => '모든 MCP 클라이언트는 이 명령으로 서버를 시작해요(stdio).';

  @override
  String get agentsJsonHint =>
      '또는 클라이언트의 MCP 설정에 이 내용을 붙여넣으세요. 대부분 이 형식을 지원해요.';

  @override
  String agentsCursorHint(String file) {
    return '$file에 이 내용을 붙여넣으세요.';
  }

  @override
  String agentsVsCodeHint(String file, String command) {
    return '프로젝트의 $file 또는 $command로 여는 사용자 설정에 이 내용을 붙여넣으세요.';
  }

  @override
  String get debugLogTitle => '디버그 로그';

  @override
  String get debugLogOpen => '디버그 로그 열기';

  @override
  String get debugLogBody =>
      '문제 해결을 위한 Nearspan 서비스의 상세 기록이에요. 주소, 경로, 기기 이름이 들어 있으니 믿을 수 있는 사람과만 공유하세요. 피드백으로 보낼 때는 이런 정보를 먼저 지워요.';

  @override
  String get logUnavailable =>
      'Nearspan 서비스가 응답하지 않아 로그를 볼 수 없어요. 앱이나 컴퓨터를 다시 시작하세요.';

  @override
  String get logUnavailableMobile =>
      'Nearspan 서비스가 응답하지 않아 로그를 볼 수 없어요. 앱이나 휴대폰을 다시 시작하세요.';

  @override
  String get refresh => '새로 고침';

  @override
  String get feedbackLogUnavailable => '로그를 사용할 수 없어요. Nearspan 서비스가 응답하지 않아요.';

  @override
  String get feedbackMessageLabel => '메시지';

  @override
  String get feedbackSendHint => '메시지를 입력하세요';

  @override
  String get customRoutesFormatsTitle => '무엇을 붙여넣을 수 있나요?';

  @override
  String get customRoutesFormats =>
      '• VLESS, Hysteria, Trojan, VMess, TUIC, SS 링크\n• Amnezia 키(vpn://)\n• WireGuard 또는 AmneziaWG 설정\n• sing-box, Hiddify, Xray 또는 Clash 설정\n• 구독 URL\n• 구매한 프록시: socks5:// 또는 http:// 링크, 호스트:포트:로그인:비밀번호 형식의 줄, 또는 “프록시 추가” 버튼';

  @override
  String get routeSetsTitle => '이 경로를 거치는 사이트 세트';

  @override
  String relayDeviceLine(String name, String server) {
    return '이 기기: $name · 릴레이 $server';
  }

  @override
  String relayDeviceId(String id) {
    return '기기 ID: $id';
  }

  @override
  String shareSubscriptionFailing(String error) {
    return '지금 구독이 업데이트되지 않아요($error). 링크가 더 이상 작동하지 않을 수 있어요.';
  }

  @override
  String get homeOpenDevices => '기기 열기';

  @override
  String get errAdminRequired =>
      '이 작업은 이 컴퓨터의 관리자만 할 수 있어요. 관리자 계정으로 로그인한 뒤 다시 시도하세요.';

  @override
  String deviceMovedTo(String device, String folder) {
    return '$device을(를) $folder 폴더로 옮겼어요';
  }

  @override
  String deviceMovedOut(String device) {
    return '$device은(는) 이제 폴더에 없어요';
  }

  @override
  String get folderDropOut => '여기에 놓으면 기기를 폴더에서 빼요';

  @override
  String crashTitle(String product) {
    return '오류로 인해 $product이(가) 종료되었습니다';
  }

  @override
  String get crashBody => '보고서는 오류를 고치는 데 도움이 됩니다. 보내기 전에 내용을 확인할 수 있습니다.';

  @override
  String get crashShow => '보고서 보기';

  @override
  String get crashSend => '보고서 보내기';

  @override
  String get crashSkip => '보내지 않기';

  @override
  String get crashReportsLabel => '충돌 보고서';

  @override
  String get crashAsk => '보내기 전에 묻기';

  @override
  String get crashAlways => '항상 보내기';

  @override
  String get crashNever => '보내지 않기';

  @override
  String crashReportSent(String id) {
    return '보고서를 보냈습니다. 번호: $id';
  }

  @override
  String get crashReportFailed =>
      '보고서를 보내지 못했습니다. 보고서는 보관되며 다음 실행 때 다시 보내기를 제안합니다.';

  @override
  String get crashReportsBody =>
      'Nearspan이 오류로 종료되면 다음 실행 때 앱이 보고서 보내기를 제안합니다. 로그에서 이름과 주소는 제거됩니다.';

  @override
  String get crashReportView => '충돌 보고서';

  @override
  String get dataTitle => '내 데이터';

  @override
  String get dataBody =>
      'Nearspan이 이 기기에 보관하는 모든 것의 사본을 JSON 파일로 저장해요: 링크가 포함된 경로, 구독, 규칙 세트, 설정, 충돌 보고서. 삭제하면 새로 설치한 것처럼 모두 지워져요.';

  @override
  String get dataExport => '사본 저장';

  @override
  String get dataErase => '내 데이터 삭제';

  @override
  String get dataEraseTitle => '데이터를 삭제할까요?';

  @override
  String get dataEraseBody =>
      'VPN이 꺼지고 이 기기는 릴레이에서 나가며, 경로, 구독, 규칙 세트, 폴더, 신뢰할 수 있는 네트워크, 설정, 로그, 충돌 보고서가 삭제돼요. 되돌릴 수 없어요. 사본이 필요할 수 있다면 먼저 저장하세요.';

  @override
  String get dataEraseConfirm => '삭제';

  @override
  String dataSaved(String path) {
    return '사본을 저장했어요: $path';
  }

  @override
  String get dataSavedHere => '사본을 저장했어요';

  @override
  String dataSaveFailed(String reason) {
    return '파일을 저장하지 못했어요: $reason';
  }

  @override
  String get dataErased => '데이터가 삭제되었어요';

  @override
  String get devicesSort => '정렬';

  @override
  String get devicesSortName => '이름순';

  @override
  String get devicesSortOnline => '온라인 먼저';

  @override
  String get devicesSortOs => '운영체제별';

  @override
  String get filterOnline => '온라인';

  @override
  String get devicesFavorites => '즐겨찾기';

  @override
  String get devicesAll => '모든 기기';

  @override
  String get favoriteAdd => '즐겨찾기에 추가';

  @override
  String get favoriteRemove => '즐겨찾기에서 제거';

  @override
  String get deviceActions => '기기 작업';

  @override
  String get deviceEdit => '이름과 메모';

  @override
  String deviceEditBody(String device) {
    return '이름과 메모는 이 기기에서만 보여요. 네트워크 이름: $device';
  }

  @override
  String get deviceLabel => '내가 붙인 이름';

  @override
  String get deviceNote => '메모';

  @override
  String get deviceGroups => '그룹';

  @override
  String deviceGroupsFor(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '기기 $count대의 그룹',
    );
    return '$_temp0';
  }

  @override
  String get deviceGroupNew => '새 그룹';

  @override
  String get deviceGroupExists => '같은 이름의 그룹이 이미 있어요';

  @override
  String get deviceGroupsManage => '그룹 편집';

  @override
  String get deviceGroupsCreate => '그룹 만들기';

  @override
  String get deviceGroupsTitle => '기기 그룹';

  @override
  String get deviceGroupsBody =>
      '그룹은 라벨이에요. 기기 하나가 여러 그룹에 속할 수 있어요. 목록 위에서 그룹을 고르면 그 그룹의 기기만 보여요.';

  @override
  String get deviceGroupsEmpty =>
      '아직 그룹이 없어요. 그룹은 라벨이라서 기기 하나가 \'사무실\'과 \'서버\'처럼 여러 그룹에 속할 수 있어요.';

  @override
  String get deviceGroupName => '그룹 이름';

  @override
  String get deviceGroupRename => '그룹 이름 바꾸기';

  @override
  String get deviceGroupDelete => '그룹 삭제';

  @override
  String deviceGroupDeleted(String group) {
    return '$group 그룹을 삭제했어요';
  }

  @override
  String deviceGroupSize(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '기기 $count대',
    );
    return '$_temp0';
  }

  @override
  String get copyName => '네트워크 이름 복사';

  @override
  String get nameCopied => '이름을 복사했어요';

  @override
  String get addressCopied => '주소를 복사했어요';

  @override
  String get deviceSelect => '선택';

  @override
  String get deviceUnselect => '선택 해제';

  @override
  String selectedCount(int count) {
    return '$count대 선택됨';
  }

  @override
  String get selectAll => '모두 선택';

  @override
  String get selectionClear => '선택 해제';

  @override
  String devicesMovedTo(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '기기 $count대를 $folder 폴더로 옮겼어요',
    );
    return '$_temp0';
  }

  @override
  String devicesMovedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '기기 $count대를 폴더에서 뺐어요',
    );
    return '$_temp0';
  }

  @override
  String get devicesNoFilterMatch => '이 필터에 맞는 기기가 없어요';

  @override
  String get filtersReset => '필터 초기화';

  @override
  String get folderEmptyHint => '기기를 여기로 끌어오거나 기기 메뉴에서 \'폴더로 이동\'을 고르세요';

  @override
  String moveDevicesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '기기 $count대 이동',
    );
    return '$_temp0';
  }

  @override
  String get statePinnedDown => '고정한 경로가 응답하지 않아요';

  @override
  String statePinnedDownSub(String route) {
    return '$route 경로가 고정되어 있어 VPN으로 아무것도 연결되지 않아요. 다른 경로를 쓰려면 자동으로 되돌리세요.';
  }

  @override
  String get vpnStartFailed => 'VPN이 시작되지 않았어요.';

  @override
  String get errCoreTimeout => 'Nearspan 서비스가 제시간에 응답하지 않았어요. 다시 시도하세요.';

  @override
  String get errCoreLost => 'Nearspan 서비스와의 연결이 끊겼어요. 다시 시도하세요.';

  @override
  String get errServerModeRequired => '서버용 키예요. 릴레이 패널에서 이 기기용 일반 연결 키를 만드세요.';

  @override
  String get errServerKeySpent =>
      '서버 키가 만료되었거나 취소되었거나 모두 사용되었어요. 릴레이 패널에서 새 키를 만드세요.';

  @override
  String get errMeshRulesExternal =>
      '이 릴레이는 아직 서버를 받지 않아요. 패널이 사설 네트워크의 접근 규칙을 관리하지 않아요.';

  @override
  String get errServerNameShared =>
      '릴레이의 다른 사용자가 사설 네트워크에서 같은 이름을 써요. 관리자가 둘 중 하나의 이름을 바꿔야 해요.';

  @override
  String get errServerMode =>
      '이 컴퓨터에서는 Nearspan이 서버 모드로 실행돼요. VPN과 경로는 사용되지 않아요.';

  @override
  String get errMachineCopied => '이 컴퓨터는 다른 컴퓨터의 복사본이에요. 별도의 키로 릴레이에 다시 추가하세요.';

  @override
  String get consentLater => '계속하고 나중에 묻기';

  @override
  String get enrollWaiting => '연결하는 중이에요. 최대 1분 30초가 걸릴 수 있어요.';

  @override
  String get reasonNoConnection => '서버에 연결할 수 없어요';

  @override
  String reasonServerCode(String code) {
    return '서버가 오류 $code을(를) 반환했어요';
  }

  @override
  String get retry => '다시 시도';

  @override
  String setSavedNoRoute(String error) {
    return '세트는 저장했지만 경로는 설정하지 못했어요. $error';
  }

  @override
  String get appsReadFailed => '앱 목록을 읽지 못했어요.';

  @override
  String get activityFilterEmpty => '이 필터에 해당하는 연결이 없어요.';

  @override
  String get activityShowAll => '모두 보기';

  @override
  String activityNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '새 기록 $count개',
    );
    return '$_temp0';
  }

  @override
  String activityCut(int count) {
    return '최근 $count개만 표시해요';
  }

  @override
  String activityAppsCut(int count) {
    return '트래픽이 가장 많은 앱 $count개만 표시해요';
  }

  @override
  String keyValidUntil(String time) {
    return '$time까지 유효해요';
  }

  @override
  String get keyExpired => '이 키는 만료되었어요. 창을 닫고 새 키를 만드세요.';

  @override
  String get ruleGroupGone => '그룹이 삭제됨';
}
