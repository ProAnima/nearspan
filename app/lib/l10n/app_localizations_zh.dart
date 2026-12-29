// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'Nearspan';

  @override
  String get navHome => '首页';

  @override
  String get navDevices => '设备';

  @override
  String get navExceptions => '例外';

  @override
  String get navActivity => '日志';

  @override
  String get navSettings => '设置';

  @override
  String get stateProtected => '已保护';

  @override
  String statePrimarySub(String route) {
    return '主线路 · $route';
  }

  @override
  String get stateReserve => '已保护 · 备用';

  @override
  String stateReserveSub(String route, int minutes) {
    return '$route · 主线路已中断 $minutes 分钟 — 正在检测';
  }

  @override
  String get stateReconnecting => '正在重新连接…';

  @override
  String stateReconnectingSub(int attempt, int seconds) {
    return '第 $attempt 次尝试 · $seconds 秒后重试';
  }

  @override
  String get stateStarting => '正在连接…';

  @override
  String get stateStartingSub => '正在检测线路';

  @override
  String get stateStartingNow => '正在启动 VPN';

  @override
  String get statePinned => '已保护 · 手动';

  @override
  String statePinnedSub(String route) {
    return '已固定线路 $route';
  }

  @override
  String get stateOff => '未连接';

  @override
  String get stateOffSub => '点击“连接”开启 VPN';

  @override
  String get connect => '连接';

  @override
  String get disconnect => '断开';

  @override
  String get routesTitle => '线路';

  @override
  String get routesAuto => '自动 · 按优先级';

  @override
  String get routesPinnedHint => '已手动固定';

  @override
  String get routeActive => '使用中';

  @override
  String get routeReady => '就绪';

  @override
  String get routeDown => '不可用';

  @override
  String get routeChecking => '检测中';

  @override
  String get routeIdle => '空闲';

  @override
  String get routePin => '固定';

  @override
  String get routeUnpin => '恢复自动';

  @override
  String get routeSwitchHint => '切换到此线路';

  @override
  String latencyMs(int ms) {
    return '$ms 毫秒';
  }

  @override
  String get statVpn => '经 VPN';

  @override
  String get statDirect => '直连';

  @override
  String get statMesh => '设备之间';

  @override
  String get statWindow => '最近 24 小时';

  @override
  String get quickAddTitle => '让网站或应用直连';

  @override
  String get quickAddHint => '域名、链接、IP 或应用 (.exe)';

  @override
  String get add => '添加';

  @override
  String ruleAdded(String value, String action) {
    return '完成：$value → $action';
  }

  @override
  String get recentEvents => '最近事件';

  @override
  String get openActivity => '打开日志';

  @override
  String get noEvents => '目前一切正常';

  @override
  String eventSwitched(String from, String to) {
    return '已切换：$from → $to';
  }

  @override
  String get eventAllDown => '所有线路均无响应 — 正在重新连接';

  @override
  String get eventRefresh => '正在从服务器更新设置';

  @override
  String get eventNetwork => '网络已变化 — 重新检测线路';

  @override
  String get coreNotRunningTitle => 'Nearspan 服务未运行';

  @override
  String get coreNotRunningBody => '应用无法连接到客户端核心。请启动 Nearspan 服务并稍等几秒。';

  @override
  String get coreNotAnsweringTitle => 'Nearspan 服务没有响应';

  @override
  String get coreNotAnsweringBody =>
      '服务正在运行，但没有报告其状态，屏幕上显示的内容可能已过时。请重启 Nearspan 服务或电脑。';

  @override
  String get stateResetNotice =>
      '部分已保存的数据已损坏，无法读取。Nearspan 在没有这些数据的情况下启动，并保留了一份副本供支持人员查看。请检查你的设置和线路。';

  @override
  String get exceptionsSubtitle => '哪些流量直连、经 VPN 或被阻止。其余流量都走 VPN';

  @override
  String get smartFieldLabel => '添加例外';

  @override
  String get smartFieldHint => '链接、域名、IP 或程序（steam.exe）';

  @override
  String get detectedEmpty => '类型会自动识别：网站、IP 或应用';

  @override
  String detectedSite(String value) {
    return '网站 $value 及其所有子域名';
  }

  @override
  String detectedIp(String value) {
    return 'IP 地址或子网 $value';
  }

  @override
  String detectedApp(String value) {
    return '应用 $value';
  }

  @override
  String get detectedNothing =>
      '看起来不是网站、IP 或应用。示例：youtube.com、10.0.0.0/8、steam.exe';

  @override
  String get actionDirect => '直连';

  @override
  String get actionProxy => '经 VPN';

  @override
  String get actionBlock => '阻止';

  @override
  String get presetsTitle => '规则集';

  @override
  String get appBypassTitle => '不走 VPN 的应用';

  @override
  String get appBypassBody => '有些应用发现 VPN 后会拒绝工作。在这里选择的应用使用普通网络，不会察觉 VPN。';

  @override
  String get appBypassPick => '选择应用';

  @override
  String get appBypassSearch => '搜索应用';

  @override
  String presetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个条目',
    );
    return '$_temp0';
  }

  @override
  String get setsEmpty =>
      '规则集是一组网站、地址和应用，统一采用一种操作：直连、通过 VPN 或阻止。目前还没有规则集：新建一个，或导入规则集文件。';

  @override
  String get setNew => '新建规则集';

  @override
  String get setImport => '导入';

  @override
  String get setExport => '导出';

  @override
  String get fileTypeAll => '所有文件';

  @override
  String get setFromRelay => '来自中继';

  @override
  String get setMine => '我的规则集';

  @override
  String get setCopy => '复制到我的规则集';

  @override
  String get setEditTitle => '编辑规则集';

  @override
  String get setDelete => '删除规则集';

  @override
  String setDeleteTitle(String name) {
    return '删除规则集 $name？';
  }

  @override
  String get setDeleteBody => '其中的网站和地址将恢复走常规线路。此操作无法撤销。如需保留副本，请先点击“导出”。';

  @override
  String get delete => '删除';

  @override
  String get setName => '名称';

  @override
  String get setAction => '操作';

  @override
  String get setEntries => '网站、地址和应用';

  @override
  String get setEntriesHint => '每行一个域名、IP 地址或应用';

  @override
  String setCount(int count) {
    return '条目：$count';
  }

  @override
  String setBadLines(String lines) {
    return '不是域名、IP 地址或应用的行：$lines';
  }

  @override
  String get setNameRequired => '请输入名称';

  @override
  String setNameTooLong(int max) {
    return '最多 $max 个字符';
  }

  @override
  String get setEmptyEntries => '请至少添加一个域名、IP 地址或应用';

  @override
  String setTooMany(int max) {
    return '一个规则集最多 $max 个条目';
  }

  @override
  String errSetLimit(int max) {
    return '规则集数量已达上限：$max';
  }

  @override
  String errSetTotal(int max) {
    return '所有规则集合计最多 $max 个条目';
  }

  @override
  String errSetEntry(String entry) {
    return '不是域名、IP 地址或应用：$entry';
  }

  @override
  String get errSetNotFound => '该规则集已不存在';

  @override
  String get errSetRelayGone => '中继上已没有该规则集';

  @override
  String get errSetSchema => '不是 Nearspan 规则集文件';

  @override
  String get errSetId => '文件中的规则集 ID 无效';

  @override
  String get errSetDuplicate => '另一个文件包含相同的规则集';

  @override
  String get errSetAction => '未知操作';

  @override
  String get errSetName => '名称须为 1 到 80 个字符';

  @override
  String get errSetFileTooLarge => '文件大于 2 MB';

  @override
  String get errSetFileUnreadable => '无法读取文件';

  @override
  String get errSetFileJson => '文件已损坏或不是规则集';

  @override
  String get setImportConfirmTitle => '替换规则集？';

  @override
  String get setImportConfirmBody => '以下规则集已在此设备上，文件将替换它们：';

  @override
  String get setImportReplace => '替换规则集';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return '已添加：$added。已更新：$updated。已跳过：$skipped。';
  }

  @override
  String get setImportNone => '未找到规则集文件';

  @override
  String setExportDone(int count) {
    return '已保存文件：$count';
  }

  @override
  String setCopied(String name) {
    return '已复制到我的规则集：$name';
  }

  @override
  String get routeSetBody => '该规则集中的网站通过此路线访问。';

  @override
  String get yourRules => '你的规则';

  @override
  String get noRules => '还没有自定义规则';

  @override
  String removeRule(String value) {
    return '删除规则 $value';
  }

  @override
  String get kindSite => '网站';

  @override
  String get kindIp => 'IP';

  @override
  String get kindApp => '应用';

  @override
  String get activitySubtitle => '哪个应用访问了哪里、走哪条线路、为什么';

  @override
  String get live => '实时';

  @override
  String get filterAll => '全部';

  @override
  String get viewConnections => '连接';

  @override
  String get viewApps => '按应用';

  @override
  String get pathDirect => '直连';

  @override
  String get pathMesh => '设备之间';

  @override
  String pathVpn(String route) {
    return 'VPN · $route';
  }

  @override
  String get whyDefault => '默认规则：不在例外中的流量都走 VPN';

  @override
  String whyRule(String rule) {
    return '匹配规则：$rule';
  }

  @override
  String get inProgress => '进行中';

  @override
  String get unknownApp => '系统';

  @override
  String get noConnections => '暂无连接';

  @override
  String sendDirect(String dest) {
    return '让 $dest 直连';
  }

  @override
  String sendVpn(String dest) {
    return '让 $dest 走 VPN';
  }

  @override
  String get privacyNote => '日志仅保存在本设备上，保留 24 小时。';

  @override
  String get devicesSubtitle => '你的私有网络';

  @override
  String thisDevice(String name) {
    return '本机 · $name';
  }

  @override
  String get allowRdp => '允许连接到这台电脑';

  @override
  String get allowRdpBody => '通过 RDP，仅限你的设备。该端口对互联网和局域网保持关闭。';

  @override
  String get settingsLanguage => '语言';

  @override
  String get languageSystem => '跟随系统';

  @override
  String get settingsAppearance => '外观';

  @override
  String get themeModeLabel => '主题';

  @override
  String get themeSystem => '跟随系统';

  @override
  String get themeDark => '深色';

  @override
  String get themeLight => '浅色';

  @override
  String get paletteLabel => '调色板';

  @override
  String get killSwitch => '断网保护';

  @override
  String get killSwitchBody =>
      '所有线路都不可用时，在 VPN 恢复前阻止上网。本地网络和 RDP 照常可用。关闭时，期间流量直连，不受保护。';

  @override
  String version(String version) {
    return '版本 $version';
  }

  @override
  String get welcomeTitle => '欢迎';

  @override
  String get welcomeBody => '选择语言。可以随时在设置中更改。';

  @override
  String get next => '下一步';

  @override
  String get back => '返回';

  @override
  String get enrollTitle => '将此设备添加到你的中继';

  @override
  String get enrollBody =>
      '输入中继服务器地址和连接密钥。可在中继的管理面板或任意已安装 Nearspan 的设备上获取：设备 → 添加设备。粘贴包含两者的链接可一次填好两个字段。';

  @override
  String get enrollButton => '添加到中继';

  @override
  String get doneTitle => '全部就绪';

  @override
  String get doneBody => '设备已添加，线路已自动配置。';

  @override
  String get startUsing => '连接';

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
    return '$total 台中 $online 台在线';
  }

  @override
  String get meshStopped => '私有网络已关闭：你的设备看不到这台电脑。';

  @override
  String get deviceOnline => '在线';

  @override
  String get deviceOffline => '离线';

  @override
  String get deviceThis => '本机';

  @override
  String pathDirectMs(int ms) {
    return '直连 · $ms 毫秒';
  }

  @override
  String pathRelayMs(String relay, int ms) {
    return '$ms 毫秒 · 经中继（$relay）';
  }

  @override
  String pathFailed(String error) {
    return '无法连接：$error';
  }

  @override
  String get checkPath => '检查连接';

  @override
  String get connectRdp => '连接';

  @override
  String get rdpOn => '已开启 · 端口仅对你的设备开放';

  @override
  String rdpPeerSignIn(String user) {
    return '登录：$user 和该 Windows 账户的密码（PIN 不可用）';
  }

  @override
  String get rdpPeerSignInUnknown => '登录：那台电脑的 Windows 账户及其密码（PIN 不可用）';

  @override
  String get rdpPeerNotReady => '这台电脑不接受连接。请在那台电脑上：Nearspan →“设备”→“允许连接到这台电脑”。';

  @override
  String rdpPeerNoPassword(String user) {
    return '账户 $user 没有密码：Windows 不允许它远程登录。请在那台电脑上设置密码。';
  }

  @override
  String get rdpNoPassword => '你的 Windows 账户没有密码：无法用它远程登录。请在 Windows 设置中设置密码。';

  @override
  String get rdpOff => '已关闭 · 无法连接到这台电脑';

  @override
  String rdpUnsupported(String edition) {
    return 'Windows $edition 不支持传入的 RDP 连接。你仍可从这台电脑连接到其他电脑。';
  }

  @override
  String get rdpBuiltinOpen => 'Windows 内置规则允许来自任何地址的 RDP，而不仅是你的设备。';

  @override
  String get rdpCloseBuiltin => '仅允许我的设备';

  @override
  String get rdpSignInHint => '请使用 Windows 账户密码登录：RDP 不支持 PIN 登录。';

  @override
  String get enrollCodeLabel => '连接密钥';

  @override
  String get enrollServerLabel => '服务器地址';

  @override
  String get enrollServerRequired => '请输入服务器地址';

  @override
  String get enrollKeyRequired => '请输入连接密钥';

  @override
  String get errInvalidCode => '连接密钥错误或已过期，请获取新的密钥';

  @override
  String errKeyNotOnServer(String server) {
    return '连接密钥在 $server 上无效：密钥错误、已过期，或由其他服务器签发。请检查地址和密钥，或获取新的密钥。';
  }

  @override
  String errServerUnreachable(String server) {
    return '无法连接 $server。请检查地址和网络后重试。';
  }

  @override
  String get errInvalidServer => '这不是服务器地址。请输入域名或 IP 地址，例如 relay.example.com。';

  @override
  String get errInvalidLink => '链接中有无效的地址。请重新复制链接，或手动输入服务器地址和密钥。';

  @override
  String get linkEnrolledTitle => '此设备已添加';

  @override
  String linkEnrolledBody(String server) {
    return '它已连接到中继 $server，因此未使用该链接，也没有做任何更改。要将此设备转到其他中继，请先在设置中点击“断开中继”，然后再次打开链接。';
  }

  @override
  String get linkUnreadable => '此链接无法用于连接。请从中继面板重新复制链接，或手动输入服务器地址和密钥。';

  @override
  String get errRateLimited => '尝试次数过多，请等待 15 分钟';

  @override
  String get errInactive => '账户未激活，请联系管理员';

  @override
  String get errDeviceLimit => '设备数量已达上限，请在面板中移除旧设备';

  @override
  String get errPanelUnavailable => '无法连接服务器，请检查网络后重试';

  @override
  String get errRevoked => '此设备已被移除。请输入新的连接密钥以重新连接。';

  @override
  String errGeneric(String error) {
    return '操作失败：$error';
  }

  @override
  String get addDevice => '添加设备';

  @override
  String get addDeviceTitle => '新设备的连接密钥';

  @override
  String get addDeviceBody =>
      '在新设备上安装 Nearspan，输入服务器地址和此密钥，或在那里粘贴链接。密钥仅可使用一次，10 分钟内有效。';

  @override
  String get copyServer => '复制服务器地址';

  @override
  String get copyKey => '复制密钥';

  @override
  String get close => '关闭';

  @override
  String get dialogUnsavedTitle => '不保存就关闭吗？';

  @override
  String get dialogUnsavedBody => '您在此窗口中输入的内容将会丢失。';

  @override
  String get dialogUnsavedKeep => '继续编辑';

  @override
  String get dialogUnsavedDiscard => '不保存并关闭';

  @override
  String get refreshConfig => '从服务器更新设置';

  @override
  String get configUpdated => '设置已更新';

  @override
  String get configUnchanged => '设置已是最新';

  @override
  String get enterNewCode => '输入新的连接密钥';

  @override
  String deviceIdentity(String id, String server) {
    return '设备 $id · $server';
  }

  @override
  String get stateRetrying => '无法连接';

  @override
  String stateRetryingSub(int seconds) {
    return '$seconds 秒后重试';
  }

  @override
  String get autoConnect => '自动连接';

  @override
  String get autoConnectBody => '开机时和出现故障后，Nearspan 会自动连接';

  @override
  String get launchAtLogin => '登录时在托盘中启动';

  @override
  String get launchAtLoginBody => '登录电脑时，Nearspan 会最小化到托盘图标中启动。';

  @override
  String get customRoutesTitle => '自定义线路';

  @override
  String get customRoutesBody =>
      '如果中继的线路不可用（例如在白名单限制下），Nearspan 会切换到你的线路。粘贴链接、密钥、配置或订阅地址。';

  @override
  String get customRoutesHint => 'vless://… 或 https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return '已添加线路：$count';
  }

  @override
  String get customRoutesEmpty => '没有自定义线路——仅使用中继的线路';

  @override
  String get routeCustomBadge => '自定义';

  @override
  String get subscriptionsTitle => '订阅';

  @override
  String subscriptionInfo(int count, String time) {
    return '线路：$count · 更新于 $time';
  }

  @override
  String subscriptionError(String error) {
    return '更新失败：$error';
  }

  @override
  String get refreshSubscriptions => '更新订阅';

  @override
  String get remove => '删除';

  @override
  String detectedMany(int count) {
    return '已识别：$count';
  }

  @override
  String detectedSkipped(int count) {
    return '未识别：$count';
  }

  @override
  String rulesAdded(int count, String action) {
    return '完成：$count → $action';
  }

  @override
  String get smartFieldBulkHint => '可以一次粘贴整个列表——用逗号、空格或换行分隔';

  @override
  String get rdpSetup => '设置远程访问';

  @override
  String get rdpSetupBody => '一键完成：开启远程桌面和 NLA，启动服务，仅对你的设备开放防火墙，并允许你的账户登录。';

  @override
  String get rdpRepair => '修复设置';

  @override
  String get rdpTurnOff => '关闭访问';

  @override
  String get rdpDone => '完成——你的设备现在可以连接到这台电脑';

  @override
  String get rdpCheckEnabled => '远程桌面已开启';

  @override
  String get rdpCheckNla => 'NLA 已开启';

  @override
  String get rdpCheckService => '远程桌面服务正在运行';

  @override
  String get rdpCheckFirewall => '防火墙：仅允许你的设备使用 RDP';

  @override
  String get rdpCheckPing => '防火墙：允许你的设备 ping';

  @override
  String rdpCheckUser(String user) {
    return '账户 $user 可以登录';
  }

  @override
  String get rdpCheckListening => '端口 3389 正在接受连接';

  @override
  String get errNeedsAdmin => '需要管理员权限。请重新安装 Nearspan，其服务会自动完成设置。';

  @override
  String get meshAlways => '私有网络始终开启';

  @override
  String get meshAlwaysBody => '即使关闭 VPN，你的设备也能连接到这台电脑';

  @override
  String get stateOffMeshSub => 'VPN 已关闭 · 私有网络运行中，可使用 RDP';

  @override
  String stateRetryingMeshSub(int seconds) {
    return '$seconds 秒后重试 · 可使用 RDP';
  }

  @override
  String get settingsConnection => '连接';

  @override
  String get settingsDevice => '此设备';

  @override
  String get meshNeedsLogin => '此设备已退出私有网络：请输入新的连接密钥。';

  @override
  String get backToApp => '返回应用';

  @override
  String get errVpnPermission => 'Android 需要 VPN 权限才能连接。请再次点击“连接”并允许。';

  @override
  String rdpPhoneTitle(String name) {
    return '连接到 $name';
  }

  @override
  String get rdpPhoneSteps =>
      '地址将被复制。在 Windows App 中点击“+”→“添加电脑”，粘贴地址并用 Windows 账户密码登录（PIN 不可用）。只需一次，之后电脑会留在列表中。';

  @override
  String get rdpPhoneOpen => '复制地址并打开 Windows App';

  @override
  String get diagnostics => '诊断';

  @override
  String get diagnosticsBody => '用于排查问题的核心日志。包含地址和线路，但不含密码和密钥。';

  @override
  String get showLog => '查看日志';

  @override
  String get copyLog => '复制日志';

  @override
  String get copied => '已复制';

  @override
  String get agentsTitle => 'AI 智能体';

  @override
  String get agentsBody =>
      '智能体可以查看 VPN 的状态、线路、连接日志、设备和例外；允许更改后，还能固定线路、管理例外和规则集。能在这台电脑上运行程序的智能体可以直接访问核心，所以只连接你信任的智能体。';

  @override
  String get agentsDesktopHint =>
      'Settings → Developer → Edit Config：粘贴以下内容，然后重启应用。';

  @override
  String get agentsCodeHint => '在 PowerShell 中运行以下命令。';

  @override
  String get agentsCopy => '复制';

  @override
  String stateBlockingSub(int seconds) {
    return '直到 VPN 恢复 · $seconds 秒后重试';
  }

  @override
  String get stateHeldSub => '点击“断开”即可恢复上网';

  @override
  String killSwitchFailed(String error) {
    return '无法启用 断网保护：$error';
  }

  @override
  String get trayOpen => '打开 Nearspan';

  @override
  String get trayQuit => '退出应用（VPN 继续运行）';

  @override
  String stateFailOpenSub(int seconds) {
    return '流量直连（断网保护已关闭）· $seconds 秒后再检查';
  }

  @override
  String get stateStuck => 'VPN 无法启动';

  @override
  String get stateStuckSub => '网络适配器被占用，需要重启';

  @override
  String get adapterStuckTitle => '重启即可解决';

  @override
  String get adapterStuckBody => '系统没有释放之前连接的网络适配器，因此 VPN 无法启动。';

  @override
  String get adapterStuckHeld => '重启之前，断网保护会继续阻止上网。';

  @override
  String get notRecoveringTitle => 'VPN 未能自行恢复';

  @override
  String get notRecoveringBody => '服务器有响应，但没有任何流量通过 VPN。重新连接也没有用。请尝试重启电脑。';

  @override
  String get updateRestartTitle => '请重启电脑以完成更新';

  @override
  String get updateRestartBody =>
      '旧版 Nearspan 没有退出。新版会在重启后运行，在此之前 VPN 和私有网络处于关闭状态。';

  @override
  String get restartComputer => '重启';

  @override
  String get openWithoutVpn => '不使用 VPN 上网';

  @override
  String get restartConfirmTitle => '要重启电脑吗？';

  @override
  String get restartConfirmBody => '请先保存已打开程序中的工作，它们将会关闭。';

  @override
  String get restartFailed => '重启没有开始。请从“开始”菜单重启电脑。';

  @override
  String get stateNoDns => '网站无法打开';

  @override
  String stateNoDnsSub(String route) {
    return '$route 有响应，但无法解析网站名称';
  }

  @override
  String get updatesTitle => '更新';

  @override
  String get updateChecking => '正在检查更新…';

  @override
  String updateDownloading(String version, int percent) {
    return '正在下载 $version 版本 · $percent%';
  }

  @override
  String updateReady(String version) {
    return '$version 版本已就绪';
  }

  @override
  String updateInstalling(String version) {
    return '正在安装 $version：应用将重新启动';
  }

  @override
  String updateFailed(String error) {
    return '更新失败：$error';
  }

  @override
  String get updateOffline => '无法连接更新服务器。Nearspan 稍后会再试。';

  @override
  String get updateUpToDate => '已是最新版本';

  @override
  String get updateDevBuild => '开发版本：更新已关闭';

  @override
  String get updateCheck => '检查';

  @override
  String get updateInstall => '安装';

  @override
  String updateInstallVersion(String version) {
    return '安装更新 $version';
  }

  @override
  String get updateBeta => '测试版';

  @override
  String get updateBetaBody => '比其他人更早获得新版本';

  @override
  String get shareStats => '发送使用统计';

  @override
  String get shareStatsBody => '版本、系统、启动次数和会话时长。不含文件、姓名和地址。';

  @override
  String get installIdLabel => '安装编号';

  @override
  String get installIdHint => '如果您要求删除数据，工作室会凭此编号找到本次安装的数据。';

  @override
  String get installIdOld => '之前的安装编号';

  @override
  String installIdOldHint(String email) {
    return '如需工作室删除已发送的数据，请将此编号发送至 $email。此编号之后不会再显示。';
  }

  @override
  String get installIdCopied => '编号已复制';

  @override
  String get serverReports => '向服务器报告连接状况';

  @override
  String get serverReportsBody =>
      '设备每 15 分钟向 Relay 服务器报告哪些线路有响应、速度如何。不会发送网站地址、流量大小以及你自己线路的地址。';

  @override
  String get consentTitle => '帮助改进 Nearspan？';

  @override
  String get consentBody =>
      'Nearspan 可以向工作室发送匿名统计：版本、系统、启动次数和会话时长。绝不发送文件、姓名和地址。你可以在“设置”→“隐私”中更改此选项。';

  @override
  String get consentUpdates => '更新检查独立运行，会发送版本、系统和一个随机安装编号。';

  @override
  String get consentYes => '发送统计';

  @override
  String get consentNo => '不发送';

  @override
  String get settingsPrivacy => '隐私';

  @override
  String get errInstallPermission => '请允许 Nearspan 安装应用（设置页面已打开），然后再次点击“安装”';

  @override
  String get save => '保存';

  @override
  String get routesDragHint => '拖动序号以更改优先级';

  @override
  String routesDownGroup(int count) {
    return '无响应（$count）：恢复后回到原位';
  }

  @override
  String routesShowAll(int count) {
    return '显示全部线路（$count）';
  }

  @override
  String get routesShowFewer => '收起';

  @override
  String get networkTitle => '私有网络';

  @override
  String get networkBody => '同一网络中的设备互相可见：无需端口转发即可使用 RDP，即使 VPN 关闭。';

  @override
  String get networkRelay => 'Nearspan Relay';

  @override
  String get networkHeadscale => '自建 Headscale';

  @override
  String get networkTailscale => 'Tailscale';

  @override
  String get networkNone => '不使用私有网络';

  @override
  String get networkRelayBody => '你的中继网络：所有通过连接密钥添加的设备都在其中，并带有面板中的文件夹。';

  @override
  String get networkHeadscaleBody =>
      '你的 Headscale 服务器：输入其地址和此设备的密钥（preauth key）。';

  @override
  String get networkTailscaleBody => '官方 Tailscale：点击“加入”后在浏览器中登录你的账户。';

  @override
  String get networkNoneBody => '仅 VPN：其他设备将无法通过 RDP 连接到此设备。';

  @override
  String get headscaleUrl => 'Headscale 地址';

  @override
  String get headscaleKey => '设备密钥（preauth key）';

  @override
  String get headscaleKeyHint =>
      '在服务器上：headscale preauthkeys create --user <名称>';

  @override
  String get networkJoin => '加入';

  @override
  String get networkJoined => '已加入';

  @override
  String get tailscaleSignIn => '登录 Tailscale';

  @override
  String get tailscaleSignInBody => '在浏览器中登录，设备即会加入网络';

  @override
  String networkOnline(String name) {
    return '网络 $name 正常';
  }

  @override
  String get networkUnnamed => '私有网络正常';

  @override
  String get networkConnecting => '正在加入网络…';

  @override
  String get meshNeedsSignIn => '网络要求重新登录或输入新密钥。';

  @override
  String get devicesSearch => '搜索设备';

  @override
  String get foldersRelay => '中继的文件夹';

  @override
  String get foldersLocal => '我的文件夹';

  @override
  String get folderNew => '新建文件夹';

  @override
  String get folderName => '文件夹名称';

  @override
  String get folderRename => '重命名';

  @override
  String get folderDelete => '删除文件夹';

  @override
  String get folderNone => '无文件夹';

  @override
  String get moveToFolder => '移动到文件夹';

  @override
  String get relayNotConnected => '未连接 Nearspan Relay：VPN 使用你自己的服务器。';

  @override
  String get relayConnect => '连接到中继';

  @override
  String get chooseTitle => '如何连接？';

  @override
  String get chooseBody => '从任一方式开始，其余的以后可在设置中添加。';

  @override
  String get chooseRelay => 'Nearspan Relay 服务器';

  @override
  String get chooseRelayBody => '通过服务器地址和一次性连接密钥获取面板中的 VPN、例外和私有网络';

  @override
  String get chooseServer => '自己的服务器';

  @override
  String get chooseServerBody =>
      '链接或密钥：VLESS、Hysteria、Trojan、VMess、TUIC、WireGuard、AmneziaWG';

  @override
  String get chooseNetwork => '仅私有网络';

  @override
  String get chooseNetworkBody => '自建 Headscale 或 Tailscale：设备间 RDP，无需 VPN';

  @override
  String get serverTitle => '添加服务器';

  @override
  String get serverBody =>
      '粘贴链接（vless://、hy2://、trojan://、vmess://、tuic://、ss://…）、Amnezia 密钥（vpn://）、WireGuard 或 AmneziaWG 配置、sing-box、Hiddify、Xray 或 Clash 配置，或订阅地址。';

  @override
  String get serverField => '链接、密钥或配置';

  @override
  String get serverAdd => '添加';

  @override
  String get serverNothingFound => '此文本中没有可用的服务器。';

  @override
  String get errNoRoutes => '请先添加服务器：使用连接密钥的中继或你自己的链接。';

  @override
  String get noRoutesHint => '要开启 VPN，请添加服务器：你的链接或使用连接密钥的中继。';

  @override
  String get addServer => '添加服务器';

  @override
  String get routesEmpty => '还没有线路。添加你自己的服务器，或使用连接密钥连接 Nearspan Relay。';

  @override
  String get leaveRelay => '断开中继';

  @override
  String get leaveRelayTitle => '断开 Nearspan Relay？';

  @override
  String get leaveRelayBody =>
      '中继的线路、规则集和私有网络将从此设备移除。你自己的服务器和网络会保留。使用新的连接密钥可重新连接。';

  @override
  String get workWithoutRelay => '不使用中继继续';

  @override
  String get networkTurnOff => '关闭私有网络';

  @override
  String get networkIsOff => '私有网络已关闭';

  @override
  String get signInPage => '打开登录页面';

  @override
  String get errRoutesUnrecognized =>
      '没有找到任何线路。支持：链接（vless://、vmess://、trojan://、hy2://、ss://、tuic://…）、sing-box、Hiddify、Xray 或 Clash 配置、WireGuard 或 AmneziaWG 配置、订阅地址，以及代理：socks5://、http://、https:// 或形如 主机:端口:用户名:密码 的一行。';

  @override
  String errRouteInvalid(String detail) {
    return '线路已识别，但无法使用：$detail';
  }

  @override
  String get errRoutesLimit => '自己的线路最多 32 条。请删除一些后重试。';

  @override
  String get share => '分享';

  @override
  String get shareRouteTitle => '分享线路';

  @override
  String get shareSubscriptionTitle => '分享订阅';

  @override
  String get shareSecretWarning =>
      '链接中包含服务器的访问密钥。任何拿到它的人都能使用这台服务器，费用由你承担。只发给你信任的人。';

  @override
  String get shareQrHint => '用另一台设备上的应用扫描二维码，或复制链接后粘贴到那里。';

  @override
  String get shareQrTooLong => '链接太长，无法生成二维码，请直接复制。';

  @override
  String get shareQrLabel => '包含链接的二维码';

  @override
  String get shareCopy => '复制链接';

  @override
  String get routeBroken => '配置有误';

  @override
  String get routeServicesBadge => '仅用于所选服务';

  @override
  String get routeViaVpn => '通过 VPN';

  @override
  String get routeDirectly => '直连';

  @override
  String get routeUse => '线路用途';

  @override
  String get routeServicesOnly => '仅用于所选服务';

  @override
  String get routeServicesOnlyBody =>
      '该线路不参与自动切换：只有你指定的流量才会走它。这样付费代理不会被全部流量占用。';

  @override
  String get routeThroughVpn => '通过 VPN 连接它';

  @override
  String get routeThroughVpnBody =>
      '与代理的连接在 VPN 内进行：运营商看不到代理及其密码，也无法封锁它。如果代理只接受你的家庭地址，请关闭此项。';

  @override
  String get routeThroughVpnLocal => '代理位于本设备或局域网内：与它的连接始终是直连。';

  @override
  String get exitCheck => '检查网站看到的地址';

  @override
  String exitResult(String ip, String country, int ms) {
    return '网站看到的地址是 $ip（$country），响应 $ms 毫秒';
  }

  @override
  String get exitVpnOff => '请先开启 VPN 再检查地址。';

  @override
  String get exitFailed => '线路没有响应。请检查地址、用户名和密码。';

  @override
  String get proxyAddedForServices => '代理已添加为所选服务的出口。点击它旁边的设置图标来选择服务。';

  @override
  String get errLastRoute => '这是唯一可用的连接线路：不能只留给所选服务。';

  @override
  String get errBusy => '请稍候：上一个操作尚未完成。';

  @override
  String get ruleRouteAuto => 'VPN 线路（自动）';

  @override
  String get ruleRouteLabel => '走哪条线路';

  @override
  String ruleVia(String route) {
    return '经 $route';
  }

  @override
  String get tourWelcomeTitle => '欢迎使用 Nearspan';

  @override
  String get tourWelcomeBody =>
      'Nearspan 把你的电脑和手机连成一个私有网络，并让上网流量经过你自己的服务器。花几分钟，了解各功能的位置。';

  @override
  String get tourStart => '开始';

  @override
  String get tourSkip => '跳过';

  @override
  String get tourDone => '完成';

  @override
  String get tourConnectTitle => '连接';

  @override
  String get tourConnectBody => '一个按钮开启和关闭保护。按钮周围的圆环和下方的文字说明当前状态。';

  @override
  String get tourSettingsTitle => '设置';

  @override
  String get tourSettingsBody => '不常更改的一切。';

  @override
  String get tourConnectPoints =>
      '绿色圆环：已保护，流量走主线路\n黄色：主线路无响应，正在使用备用线路\n蓝色并有转动的弧线：正在连接';

  @override
  String get tourRoutesBody => '通往服务器的线路有好几条。Nearspan 会检查它们，当前线路无响应时自动切换到下一条。';

  @override
  String get tourRoutesPoints =>
      '点按一条线路即可切换到它；“恢复自动”在其菜单中\n拖动编号即可调整顺序\n自己的代理和订阅在设置中添加';

  @override
  String get tourDevicesBody => '你的电脑和手机同处一个私有网络，无论身在何处。';

  @override
  String get tourDevicesPoints =>
      '每台设备都有自己的地址和路径：直连或经服务器\n一键使用 Windows 远程桌面\n设备多时可用文件夹和搜索';

  @override
  String get tourExceptionsBody => '在这里决定哪些流量直连或被阻止。其余一切都走 VPN。';

  @override
  String get tourExceptionsPoints =>
      '粘贴网站、IP 或应用，类型会自动识别\n三种操作：直连、经 VPN 或阻止\n规则集（自己的和中继的）一个开关即可启用';

  @override
  String get tourActivityBody =>
      '点按一条记录，即可查看它为何走这条路径，并改走其他路径。记录只保留 24 小时，且仅存于本设备。';

  @override
  String get tourSettingsPoints =>
      '语言、主题和配色\n通过链接或订阅添加自己的线路，并可用二维码分享\n更新、私有网络，以及再次查看本介绍';

  @override
  String get tourDoneTitle => '可以开始了';

  @override
  String get tourDoneBody => '按下此按钮开启 VPN。';

  @override
  String get tourDoneBodyNoRoutes => '要开启 VPN，请先在设置中添加服务器。';

  @override
  String get tourDoneAndroid => '首次开启时，Android 会请求 VPN 权限，Nearspan 会询问是否显示通知。';

  @override
  String get tourAgainTitle => '应用介绍';

  @override
  String get tourAgainBody => '逐一介绍所有部分：连接、线路、设备、例外、日志和设置。只需几分钟。';

  @override
  String get tourAgain => '再次查看介绍';

  @override
  String get aboutTitle => '关于';

  @override
  String get aboutFree => '自由软件：你可以依据 GNU GPL 第 3 版或更高版本研究、修改和分发它。不提供任何担保。';

  @override
  String get aboutSite => '产品网站';

  @override
  String get aboutWhatsNew => '更新内容';

  @override
  String get aboutSource => '源代码';

  @override
  String get aboutLicence => '许可';

  @override
  String get licenceCopy => '复制文本';

  @override
  String get aboutLicences => '第三方许可';

  @override
  String get aboutCopy => '复制详细信息';

  @override
  String get licencesCore => '网络核心';

  @override
  String get licencesApp => '应用';

  @override
  String get licencesVendored => '随 Nearspan 提供的副本，含我们的修改';

  @override
  String get proxyAdd => '添加代理';

  @override
  String get proxyEdit => '修改代理';

  @override
  String get proxyType => '类型';

  @override
  String get proxyAddress => '地址';

  @override
  String get proxyAddressHint => '可以把卖家给的整行或链接粘贴到这里，其余字段会自动填好。';

  @override
  String get proxyPort => '端口';

  @override
  String get proxyLogin => '用户名（如有）';

  @override
  String get proxyPassword => '密码（如有）';

  @override
  String get proxyPasswordKeep => '留空则保留当前密码。';

  @override
  String get proxyPasswordShow => '显示密码';

  @override
  String get proxyPasswordHide => '隐藏密码';

  @override
  String get proxyName => '名称（可选）';

  @override
  String get proxyUseAll => '用于全部流量';

  @override
  String get proxyUseAllBody => '设备像使用其他线路一样通过这个代理上网；代理无响应时会切换到其他线路。';

  @override
  String get proxyUseServices => '仅用于所选服务';

  @override
  String get proxyUseServicesBody => '只有你指定给它的内容才走这个代理：在“例外”和“线路用途”窗口中指定。';

  @override
  String get proxyPlainHint => '用户名和密码会以未加密的方式发送给这个代理。HTTPS 类型的代理会保护它们。';

  @override
  String get proxyAddressRequired => '请填写代理地址。';

  @override
  String get proxyPortInvalid => '端口是 1 到 65535 之间的数字。';

  @override
  String get proxyLoginRequired => '有密码就需要用户名：请填写用户名。';

  @override
  String get proxyUseForAll => '用于全部流量';

  @override
  String get proxyAddressInvalid =>
      '地址只能是服务器名称或 IP 地址，不含端口、空格或 http://。端口填在旁边的字段里。';

  @override
  String get proxyPasswordAgain => '类型、地址或端口已更改：请重新输入密码。已保存的密码只会发送给当初为其输入的服务器。';

  @override
  String get proxyLoginColon =>
      'HTTP 或 HTTPS 代理的用户名不能包含冒号。如果卖家给的用户名就是这样，并且代理支持 SOCKS5，请选择 SOCKS5。';

  @override
  String proxyCredentialsTooLong(int max) {
    return '用户名或密码太长：每项最多 $max 个字节（一个拉丁字母占一个字节，一个汉字占三个）。';
  }

  @override
  String get proxyAlreadyAdded => '这个代理已经在列表中。';

  @override
  String get proxyUsedForAll => '代理现在用于全部流量。';

  @override
  String get proxiesUsedForAll => '这些代理现在用于全部流量。';

  @override
  String get routeTcpOnlyBadge => '仅 TCP';

  @override
  String get routeTcpOnlyBody =>
      '这条线路只传输 TCP：使用它时，应用的 UDP（QUIC、通话）会立即被拒绝，并改用 TCP。';

  @override
  String get routeTcpOnlySocks => '如果代理服务器支持 UDP，请用下方按钮检查地址：Nearspan 会再询问一次。';

  @override
  String get errNotProxy => '这条线路不能作为代理修改。请删除后重新添加。';

  @override
  String get feedbackTitle => '反馈';

  @override
  String get feedbackMessage => '发生了什么，或有哪些可以改进';

  @override
  String get feedbackEmail => '回复地址（可选）';

  @override
  String get feedbackScreenshot => '附加屏幕截图';

  @override
  String get feedbackLog => '附加技术日志';

  @override
  String get feedbackMeta => '消息会附带版本、系统、语言和界面名称。';

  @override
  String get feedbackSend => '发送';

  @override
  String feedbackSent(String id) {
    return '消息已发送。编号：$id。';
  }

  @override
  String get feedbackFailed => '发送失败。文本已保存，请重试。';

  @override
  String get feedbackLogCleaned => '日志中的计算机名、用户名、地址和用户文件夹会事先移除。';

  @override
  String get feedbackEmailInvalid => '这看起来不像邮箱地址';

  @override
  String feedbackFallback(String email) {
    return '也可以发邮件给工作室：$email。';
  }

  @override
  String get notifyAskTitle => 'VPN 开启时的通知';

  @override
  String get notifyAskBody =>
      'VPN 开启期间，Android 会显示 Nearspan 的通知，让你看到保护正在运行。没有通知，VPN 也照常工作。';

  @override
  String get notifyAskContinue => '继续';

  @override
  String get notifyAskSkip => '不要通知';

  @override
  String get clipboardOfferTitle => '从剪贴板添加？';

  @override
  String clipboardOfferRoutes(String host) {
    return '剪贴板中有服务器 $host 的链接。';
  }

  @override
  String clipboardOfferSubscription(String host) {
    return '剪贴板中有来自 $host 的订阅。';
  }

  @override
  String clipboardOfferEnroll(String host) {
    return '剪贴板中有连接中继 $host 的链接。';
  }

  @override
  String get clipboardOfferDismiss => '暂不';

  @override
  String get clipboardOfferOpen => '打开';

  @override
  String get scanQr => '扫描二维码';

  @override
  String get scanQrHint => '将相机对准二维码';

  @override
  String get scanQrDenied => 'Nearspan 需要相机来读取二维码。请在系统设置中允许。';

  @override
  String get scanNotALink => '此二维码中没有服务器链接、订阅或中继链接。';

  @override
  String get scanAlreadyAdded => '已经添加过了。';

  @override
  String get speedTest => '测试线路延迟';

  @override
  String get speedSortBySpeed => '延迟';

  @override
  String get speedSortByOrder => '优先级';

  @override
  String speedUseFastest(String route) {
    return '固定最快的：$route';
  }

  @override
  String speedPinned(String route) {
    return '已固定线路 $route。自动切换已关闭';
  }

  @override
  String get speedNoAnswer => '无响应';

  @override
  String get speedNeedsVpn => '需开启 VPN 才能测试';

  @override
  String speedFailed(String error) {
    return '无法测试线路：$error';
  }

  @override
  String subscriptionUsedOf(String used, String total) {
    return '已用 $used，共 $total';
  }

  @override
  String subscriptionUsed(String used) {
    return '已用 $used';
  }

  @override
  String subscriptionExpires(String date) {
    return '$date 到期';
  }

  @override
  String subscriptionExpired(String date) {
    return '已于 $date 到期';
  }

  @override
  String get modeTitle => '关闭 VPN 前的模式';

  @override
  String modeShown(String mode) {
    return '模式：$mode';
  }

  @override
  String get modeRules => '按规则';

  @override
  String get modeRulesBody => '由例外和规则集决定哪些流量走 VPN。';

  @override
  String get modeGlobal => '全部走 VPN';

  @override
  String get modeGlobalBody => '例外和规则集暂停，直到关闭 VPN。本地网络和私有网络照常工作。';

  @override
  String get modeDirect => '全部直连';

  @override
  String get modeDirectBody => '除私有网络外，所有流量直连：你的设备仍可互相访问。';

  @override
  String stateTrustedSub(String network) {
    return '受信任的网络 $network：在其他网络中 VPN 会自动恢复。点击“连接”可开启，直到网络切换。';
  }

  @override
  String get trustedTitle => '受信任的 Wi-Fi 网络';

  @override
  String get trustedBody =>
      '在这些网络中，VPN 和断网保护会暂停：流量不受保护。只添加你自己的有密码的网络——同名的开放网络永远不算受信任。';

  @override
  String get trustedHint => '例如 Home';

  @override
  String trustedHere(String network) {
    return '$network · 当前所在';
  }

  @override
  String trustedAddCurrent(String network) {
    return '添加当前网络：$network';
  }

  @override
  String get trustedLocationTitle => '位置信息权限';

  @override
  String get trustedLocationBody =>
      'Android 只向拥有位置信息权限的应用提供 Wi-Fi 网络名称。Nearspan 只读取网络名称来识别受信任的网络，不会获取你的位置。要在应用关闭时也能使用，请选择“始终允许”。';

  @override
  String get trustedLocationDenied =>
      '没有位置信息权限，Android 不会提供网络名称，受信任的网络将无法使用。你可以在系统设置中允许。';

  @override
  String get trustedLocationForeground => '仅在应用打开时允许使用位置信息：应用关闭时，网络切换可能不会被察觉。';

  @override
  String trustedReadFailed(String error) {
    return '无法读取 Wi-Fi 网络名称：$error';
  }

  @override
  String get trustedAddByName => '按名称添加网络';

  @override
  String get trustedTooLong => 'Wi-Fi 名称最长 32 字节';

  @override
  String get stateDirect => '全部直连';

  @override
  String get stateDirectSub => 'VPN 不提供保护：除私有网络外，所有流量都直连';

  @override
  String get stateRouteTaken => '流量未经过 VPN';

  @override
  String stateRouteTakenSub(String adapter) {
    return '另一个适配器 $adapter 正在承载流量，可能是另一个 VPN。关闭它，流量才会经过 Nearspan';
  }

  @override
  String trustedOpen(String network) {
    return '“$network” 没有密码：它不算受信任的网络，VPN 保持开启。';
  }

  @override
  String get trustedLockdown =>
      'Android 已开启“屏蔽未使用 VPN 的连接”：没有 VPN 手机将无法上网，因此在受信任的网络中 VPN 不会暂停。若要使用受信任的网络，请在系统的 VPN 设置中关闭该选项。';

  @override
  String get groupsTitle => '线路分组';

  @override
  String get groupsEdit => '线路分组';

  @override
  String get groupsIntro =>
      '一个分组就是一个选择，例如一个国家：VPN 或规则固定使用它，并按顺序在其线路之间切换。如果没有一条线路响应，分组会让给后面的分组，或者等待，取决于你的设置。';

  @override
  String get groupsByCountry => '按国家';

  @override
  String get groupsByCountryHint => '根据线路名称中的国家，为每个国家建一个分组；你自己的分组保持不变。';

  @override
  String get groupsByCountrySaveFirst => '请先保存或关闭你的修改';

  @override
  String get groupAdd => '新建分组';

  @override
  String groupNewName(int n) {
    return '分组 $n';
  }

  @override
  String get groupName => '名称';

  @override
  String get groupNameRequired => '请为分组命名';

  @override
  String groupNameTooLong(int max) {
    return '最多 $max 个字符';
  }

  @override
  String get groupMoveUp => '上移';

  @override
  String get groupMoveDown => '下移';

  @override
  String get groupRemove => '删除分组（线路保留）';

  @override
  String get groupWhenDownLabel => '当它的线路都没有响应时';

  @override
  String get groupWhenDownNext => '转到下一个分组';

  @override
  String get groupWhenDownWait => '等待此分组';

  @override
  String get groupWhenDownNextHint => '流量按顺序转到后面的分组，分组恢复后再回来。';

  @override
  String get groupWhenDownWaitHint => '流量等待此分组的线路；开启 断网保护 时，网络也会等待。';

  @override
  String get groupEmpty => '还没有线路：用线路旁边的菜单把它加进来。';

  @override
  String groupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '另有 $count 条线路暂时不在：保留其位置。',
    );
    return '$_temp0';
  }

  @override
  String get groupsUngrouped => '未分组';

  @override
  String get groupsUngroupedHint => '排在分组之后，按线路卡片中的顺序。';

  @override
  String get groupMoveRoute => '移到分组';

  @override
  String groupMoveTo(String name) {
    return '移到「$name」';
  }

  @override
  String get groupTakeOut => '移出分组';

  @override
  String groupPickItem(String name) {
    return '分组：$name';
  }

  @override
  String routesGroupHint(String name) {
    return '分组：$name';
  }

  @override
  String get groupDownWaiting => '无响应：正在等待其线路';

  @override
  String groupDownElsewhere(String route) {
    return '无响应：暂时经由 $route';
  }

  @override
  String groupRouteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条线路',
    );
    return '$_temp0';
  }

  @override
  String get groupSelected => '已选';

  @override
  String get groupSelectHint => '流量只经过此分组的线路';

  @override
  String get groupSelect => '仅使用此分组';

  @override
  String get groupUseAll => '全部线路（自动）';

  @override
  String get groupOpen => '显示线路';

  @override
  String get groupClose => '隐藏线路';

  @override
  String get reportProblem => '报告问题';

  @override
  String get toursSetting => '显示引导导览';

  @override
  String get toursSettingBody => '首次设置后，显示各部分的提示。';

  @override
  String get stateMeshOnly => '私有网络运行中';

  @override
  String get stateMeshOnlySub => '未设置 VPN · 设备之间可使用 RDP';

  @override
  String get cancel => '取消';

  @override
  String get networkOffTitle => '关闭私有网络？';

  @override
  String get networkOffBody => '你的设备将无法连接到这台电脑，已打开的 RDP 会话会断开。';

  @override
  String get networkOffBodyMobile => '网络中的设备将无法访问，已打开的 RDP 会话会断开。';

  @override
  String get networkOffConfirm => '关闭网络';

  @override
  String networkSwitchTitle(String network) {
    return '切换到“$network”？';
  }

  @override
  String networkSwitchBody(String from) {
    return '此设备将退出“$from”：其中的设备将无法访问，已打开的 RDP 会话会断开。';
  }

  @override
  String networkSwitchTo(String network) {
    return '切换到“$network”';
  }

  @override
  String get networkCurrentMark => '当前';

  @override
  String networkStatusUp(String network) {
    return '当前：$network · 运行中';
  }

  @override
  String networkStatusConnecting(String network) {
    return '当前：$network · 正在连接…';
  }

  @override
  String networkStatusSignIn(String network) {
    return '当前：$network · 需要登录';
  }

  @override
  String get networkStatusNone => '当前未使用私有网络';

  @override
  String get rdpTurnOffTitle => '关闭对这台电脑的访问？';

  @override
  String get rdpTurnOffBody => '你的设备将无法再通过 RDP 连接到这台电脑，已打开的会话可能会断开。';

  @override
  String rdpNotReadyTitle(String name) {
    return '$name 不接受连接';
  }

  @override
  String get rdpNotReadyBody => '在那台电脑上打开 Nearspan →“设备”→“允许连接到这台电脑”。';

  @override
  String get rdpConnectAnyway => '仍然连接';

  @override
  String get pathNoReply => '无响应';

  @override
  String get devicesEmpty => '还没有其他设备。在另一台设备上安装 Nearspan，并用连接密钥添加它。';

  @override
  String get devicesEmptyOwn =>
      '还没有其他设备。在另一台设备上安装 Nearspan 或 Tailscale，并登录同一网络。';

  @override
  String devicesNoMatch(String query) {
    return '没有与“$query”匹配的结果';
  }

  @override
  String get searchClear => '清除搜索';

  @override
  String get rdpOnIncomplete => '已开启，但未完全设置';

  @override
  String rdpChecksPassed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '全部 $count 项检查已通过',
    );
    return '$_temp0';
  }

  @override
  String get detailsShow => '详情';

  @override
  String get detailsHide => '收起详情';

  @override
  String get meshAlwaysBodyMobile => '即使关闭 VPN，网络中的设备也可访问';

  @override
  String get meshStoppedMobile => '私有网络已关闭：网络中的设备无法访问。';

  @override
  String get meshTurnOn => '开启私有网络';

  @override
  String get connectVpn => '连接 VPN';

  @override
  String get folderExists => '已有同名文件夹';

  @override
  String get folderEmpty => '空';

  @override
  String get folderActions => '文件夹操作';

  @override
  String get folderDeleted => '文件夹已删除';

  @override
  String get undo => '撤销';

  @override
  String get folderCreate => '创建文件夹';

  @override
  String get rdpUnsupportedTitle => '连接到这台电脑';

  @override
  String get copyAddress => '复制地址';

  @override
  String get rdpAddressCopied => '地址已复制：请在 Windows App 中添加';

  @override
  String get rdpPhoneStepsShort =>
      '地址将被复制。在 Windows App 中点击“+”→“添加电脑”并粘贴。只需一次，之后电脑会留在列表中。';

  @override
  String get rdpPhoneInstall => '请安装 Windows App，然后再次点击“连接”';

  @override
  String get stateUnknown => '状态未知';

  @override
  String get stateUnknownSub => '无法联系 Nearspan 服务';

  @override
  String get stateBlocking => '已阻止上网';

  @override
  String get stateHeld => '断网保护已阻止上网';

  @override
  String get stateTrustedPaused => '已暂停';

  @override
  String get killSwitchNotOn => '断网保护未开启：如果 VPN 中断，流量将直连';

  @override
  String get statTitle => '最近 24 小时流量';

  @override
  String statAsOf(String time) {
    return '数据截至 $time';
  }

  @override
  String get quickAddHintPhone => '域名、链接或 IP';

  @override
  String get groupUse => '使用';

  @override
  String get groupNotAnswering => '无响应';

  @override
  String get routesOrder => '排序：';

  @override
  String get routesDragOff => '无法拖动';

  @override
  String speedTestedAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分钟前测试',
      zero: '刚刚测试',
    );
    return '$_temp0';
  }

  @override
  String latencyTested(int ms) {
    return '测试：$ms 毫秒';
  }

  @override
  String get speedFailedGeneric => '无法测试线路：服务没有响应';

  @override
  String updateBanner(String version) {
    return 'Nearspan $version 可以安装了 · VPN 会中断几秒';
  }

  @override
  String get updateInstallButton => '安装更新';

  @override
  String get groupsTitleShort => '分组';

  @override
  String get routesActions => '线路操作';

  @override
  String get routeMoveUp => '上移';

  @override
  String get routeMoveDown => '下移';

  @override
  String get smartFieldHintAndroid => '链接、域名、IP 或应用包名（com.example.app）';

  @override
  String detectedNothingAndroid(String section) {
    return '看起来不是网站、IP 或应用。示例：youtube.com、10.0.0.0/8、com.example.app。应用更容易在“$section”的列表中选择';
  }

  @override
  String get smartFieldHintNoApps => '链接、域名或 IP';

  @override
  String get detectedNothingNoApps => '看起来不是网站或 IP。示例：youtube.com、10.0.0.0/8';

  @override
  String get quickAddTitleNoApps => '让网站直连';

  @override
  String detectedSkippedNamed(int count, String list) {
    return '未识别：$count（$list）';
  }

  @override
  String ruleAddedWhere(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'direct': '直连',
      'proxy': '经 VPN',
      'block': '阻止',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String ruleAddedWhereVia(String route) {
    return '经 VPN（$route）';
  }

  @override
  String ruleAddedOne(String value, String where) {
    return '已添加：$value — $where';
  }

  @override
  String rulesAddedCount(int count, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已添加 $count 条规则 — $where',
    );
    return '$_temp0';
  }

  @override
  String rulesLeftInField(String list) {
    return '未识别，保留在输入框中：$list';
  }

  @override
  String exceptionsModeOff(String mode) {
    return '当前为“$mode”模式：例外和规则集不生效';
  }

  @override
  String exceptionsModeBack(String mode) {
    return '切换到“$mode”';
  }

  @override
  String get ruleRemoved => '规则已删除';

  @override
  String get ruleRemovedUndo => '撤销';

  @override
  String get ruleRouteGone => '线路已删除';

  @override
  String get setsOrderNote => '你的规则优先于规则集，你的规则集优先于中继的规则集';

  @override
  String get setsMine => '我的规则集';

  @override
  String get setsFromRelay => '来自中继';

  @override
  String get setCopyShort => '复制到我的';

  @override
  String setExportDoneIn(int count, String folder) {
    return '已保存文件：$count。文件夹：$folder';
  }

  @override
  String setImportAddedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已导入 $count 个规则集。',
    );
    return '$_temp0';
  }

  @override
  String setImportReplacedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已替换 $count 个规则集。',
    );
    return '$_temp0';
  }

  @override
  String setImportSkippedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已跳过 $count 个文件。',
    );
    return '$_temp0';
  }

  @override
  String get setCreate => '创建规则集';

  @override
  String setBadLinesAt(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '第 $lines 行：不是域名、IP 地址或应用',
    );
    return '$_temp0';
  }

  @override
  String setBareWord(String line, String word, String zone) {
    return '第 $line 行：“$word”不是网站或应用。程序：$word.exe；Android 应用：com.example.app；整个域：.$zone';
  }

  @override
  String setGoToLine(String line) {
    return '转到第 $line 行';
  }

  @override
  String appBypassFromSet(String name) {
    return '来自规则集“$name”';
  }

  @override
  String appBypassReplaceTitle(String app) {
    return '替换 $app 的规则？';
  }

  @override
  String appBypassReplaceBody(String action) {
    return '它目前适用规则“$action”。该应用将不走 VPN，此规则会被替换。';
  }

  @override
  String get appBypassReplace => '替换';

  @override
  String get trustedMore =>
      '任何知道密码的人都能搭建该网络的副本。在其他网络中 VPN 会自动恢复。手动按下按钮的选择会保持到下一次网络切换。';

  @override
  String trustedHerePaused(String network) {
    return '$network · VPN 已暂停';
  }

  @override
  String get trustedDuplicate => '该网络已在列表中';

  @override
  String trustedRemove(String network) {
    return '删除 $network';
  }

  @override
  String setBadLinesList(String several, String lines) {
    String _temp0 = intl.Intl.selectLogic(several, {
      'yes': '第 $lines 行：不是域名、IP 地址或应用',
      'other': '第 $lines 行：不是域名、IP 地址或应用',
    });
    return '$_temp0';
  }

  @override
  String get notifyAllow => '允许通知';

  @override
  String get notifyNoThanks => '不用了';

  @override
  String get notifyAskLater => '之后可以在设置中开启。';

  @override
  String get notifySetting => 'VPN 开启时显示通知';

  @override
  String get notifySettingBody => '显示保护正在运行。没有通知，VPN 也照常工作。';

  @override
  String get tourDoneBodyConnected => 'VPN 已开启：同一个按钮可将其关闭。';

  @override
  String get livePaused => '已暂停：VPN 已关闭';

  @override
  String get liveNoService => '已暂停：服务无响应';

  @override
  String ruleNowDirect(String value) {
    return '$value 现在直连';
  }

  @override
  String ruleNowVpn(String value) {
    return '$value 现在走 VPN';
  }

  @override
  String ruleExplain(String what, String way) {
    return '例外：$what → $way';
  }

  @override
  String ruleExplainSet(String what, String way) {
    return '规则集 $what → $way';
  }

  @override
  String get ruleExplainMesh => '私有网络地址 → 设备之间';

  @override
  String get ruleExplainLocal => '本地地址 → 直连';

  @override
  String get ruleWayDirect => '直连';

  @override
  String get ruleWayVpn => '经 VPN';

  @override
  String ruleWayRoute(String route) {
    return '经 $route';
  }

  @override
  String get ruleWayBlock => '阻止';

  @override
  String get whyRuleRaw => '匹配规则：';

  @override
  String get activityClosed => '已结束';

  @override
  String routeRemoveTitle(String name) {
    return '删除线路“$name”？';
  }

  @override
  String get routeRemoveBody => '链接和密码无法找回——需要重新添加该线路。';

  @override
  String get routeRemove => '删除线路';

  @override
  String subscriptionRemoveTitle(String host) {
    return '删除订阅 $host？';
  }

  @override
  String subscriptionRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '其中的 $count 条线路也会一并删除。',
      zero: '其中目前没有线路。',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionRemove => '删除订阅';

  @override
  String get moreActions => '更多操作';

  @override
  String get autoConnectBodyMobile => '手机重启后和出现故障后，Nearspan 会自动连接';

  @override
  String get killSwitchBodyMobile => '所有线路都不可用时，在 VPN 恢复前阻止上网。关闭时，期间流量直连，不受保护。';

  @override
  String get aboutPrivacy => '隐私';

  @override
  String get aboutLegal => '法律信息';

  @override
  String get privacyPolicyLink => '隐私政策';

  @override
  String updateInstalledLine(String version) {
    return '已安装 $version';
  }

  @override
  String updateCheckedAt(String time) {
    return '检查于 $time';
  }

  @override
  String updateCheckedOn(String date) {
    return '检查于 $date';
  }

  @override
  String get updateNotesMore => '查看更多';

  @override
  String get updateNotesLess => '收起';

  @override
  String get agentsAccess => '智能体权限';

  @override
  String get agentsReadOnly => '智能体只能查看';

  @override
  String get agentsMayChange => '智能体可以更改设置';

  @override
  String get agentsChoiceNote => '已连接的智能体保留原有权限；要更改，请重新连接。';

  @override
  String get agentsClient => '客户端';

  @override
  String get agentsAnyClient => '任意客户端';

  @override
  String get agentsCommandHint => '任何 MCP 客户端都用这条命令启动服务器（stdio）。';

  @override
  String get agentsJsonHint => '或者把以下内容粘贴到客户端的 MCP 配置中：大多数客户端都支持这种格式。';

  @override
  String agentsCursorHint(String file) {
    return '把以下内容粘贴到 $file。';
  }

  @override
  String agentsVsCodeHint(String file, String command) {
    return '把以下内容粘贴到项目的 $file，或通过 $command 粘贴到用户配置。';
  }

  @override
  String get debugLogTitle => '技术日志';

  @override
  String get debugLogOpen => '打开技术日志';

  @override
  String get debugLogBody =>
      'Nearspan 服务的详细运行记录，用于排查问题。其中包含地址、线路和设备名称，请只分享给你信任的人。随反馈发送时，日志会先经过清理。';

  @override
  String get logUnavailable => 'Nearspan 服务没有响应，因此无法查看日志。请重新启动应用或电脑。';

  @override
  String get logUnavailableMobile => 'Nearspan 服务没有响应，因此无法查看日志。请重新启动应用或手机。';

  @override
  String get refresh => '刷新';

  @override
  String get feedbackLogUnavailable => '日志不可用：Nearspan 服务没有响应。';

  @override
  String get feedbackMessageLabel => '消息';

  @override
  String get feedbackSendHint => '请输入消息';

  @override
  String get customRoutesFormatsTitle => '可以粘贴什么？';

  @override
  String get customRoutesFormats =>
      '• VLESS、Hysteria、Trojan、VMess、TUIC 和 SS 链接\n• Amnezia 密钥（vpn://）\n• WireGuard 或 AmneziaWG 配置\n• sing-box、Hiddify、Xray 或 Clash 配置\n• 订阅地址\n• 购买的代理：socks5:// 或 http:// 链接、形如 主机:端口:用户名:密码 的一行，或“添加代理”按钮';

  @override
  String get routeSetsTitle => '经此线路的网站规则集';

  @override
  String relayDeviceLine(String name, String server) {
    return '此设备：$name · 中继 $server';
  }

  @override
  String relayDeviceId(String id) {
    return '设备 ID：$id';
  }

  @override
  String shareSubscriptionFailing(String error) {
    return '订阅目前无法更新（$error）。链接可能已失效。';
  }

  @override
  String get homeOpenDevices => '打开设备';

  @override
  String get errAdminRequired => '只有这台电脑的管理员可以执行此操作。请以管理员身份登录后重试。';

  @override
  String deviceMovedTo(String device, String folder) {
    return '$device 已移到文件夹 $folder';
  }

  @override
  String deviceMovedOut(String device) {
    return '$device 已不在任何文件夹中';
  }

  @override
  String get folderDropOut => '拖放到这里，将设备移出文件夹';

  @override
  String crashTitle(String product) {
    return '$product 因错误而关闭';
  }

  @override
  String get crashBody => '报告有助于修复此错误。发送前您可以查看其中的内容。';

  @override
  String get crashShow => '查看报告';

  @override
  String get crashSend => '发送报告';

  @override
  String get crashSkip => '不发送';

  @override
  String get crashReportsLabel => '崩溃报告';

  @override
  String get crashAsk => '发送前询问';

  @override
  String get crashAlways => '始终发送';

  @override
  String get crashNever => '从不发送';

  @override
  String crashReportSent(String id) {
    return '报告已发送。编号：$id。';
  }

  @override
  String get crashReportFailed => '报告未能发送。它已保留，下次启动时应用会再次提出发送。';

  @override
  String get crashReportsBody =>
      '如果 Nearspan 因错误而关闭，应用会在下次启动时提出发送报告。报告日志中的名称和地址已被移除。';

  @override
  String get crashReportView => '崩溃报告';

  @override
  String get dataTitle => '你的数据';

  @override
  String get dataBody =>
      'Nearspan 在此设备上保存的所有内容的副本，保存为 JSON 文件：线路及其链接、订阅、规则集、设置和崩溃报告。删除会清除这一切，如同全新安装。';

  @override
  String get dataExport => '保存副本';

  @override
  String get dataErase => '删除我的数据';

  @override
  String get dataEraseTitle => '删除你的数据？';

  @override
  String get dataEraseBody =>
      'VPN 将关闭，此设备将退出中继，你的线路、订阅、规则集、文件夹、受信任网络、设置、日志和崩溃报告都将被删除。此操作无法撤销。如果你可能需要副本，请先保存。';

  @override
  String get dataEraseConfirm => '删除';

  @override
  String dataSaved(String path) {
    return '副本已保存：$path';
  }

  @override
  String get dataSavedHere => '副本已保存';

  @override
  String dataSaveFailed(String reason) {
    return '无法保存文件：$reason';
  }

  @override
  String get dataErased => '你的数据已删除';

  @override
  String get devicesSort => '排序';

  @override
  String get devicesSortName => '按名称';

  @override
  String get devicesSortOnline => '在线优先';

  @override
  String get devicesSortOs => '按系统';

  @override
  String get filterOnline => '在线';

  @override
  String get devicesFavorites => '收藏';

  @override
  String get devicesAll => '所有设备';

  @override
  String get favoriteAdd => '加入收藏';

  @override
  String get favoriteRemove => '取消收藏';

  @override
  String get deviceActions => '设备操作';

  @override
  String get deviceEdit => '名称和备注';

  @override
  String deviceEditBody(String device) {
    return '自定义名称和备注只显示在这台设备上。网络中的名称：$device。';
  }

  @override
  String get deviceLabel => '自定义名称';

  @override
  String get deviceNote => '备注';

  @override
  String get deviceGroups => '分组';

  @override
  String deviceGroupsFor(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台设备的分组',
    );
    return '$_temp0';
  }

  @override
  String get deviceGroupNew => '新建分组';

  @override
  String get deviceGroupExists => '已有同名分组';

  @override
  String get deviceGroupsManage => '编辑分组';

  @override
  String get deviceGroupsCreate => '创建分组';

  @override
  String get deviceGroupsTitle => '设备分组';

  @override
  String get deviceGroupsBody => '分组就是标签：一台设备可以属于多个分组。在列表上方选择一个分组，只显示其中的设备。';

  @override
  String get deviceGroupsEmpty => '还没有分组。分组就是标签：一台设备可以同时属于多个分组，例如“办公室”和“服务器”。';

  @override
  String get deviceGroupName => '分组名称';

  @override
  String get deviceGroupRename => '重命名分组';

  @override
  String get deviceGroupDelete => '删除分组';

  @override
  String deviceGroupDeleted(String group) {
    return '分组 $group 已删除';
  }

  @override
  String deviceGroupSize(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台设备',
    );
    return '$_temp0';
  }

  @override
  String get copyName => '复制网络名称';

  @override
  String get nameCopied => '名称已复制';

  @override
  String get addressCopied => '地址已复制';

  @override
  String get deviceSelect => '选择';

  @override
  String get deviceUnselect => '取消选择';

  @override
  String selectedCount(int count) {
    return '已选 $count 台';
  }

  @override
  String get selectAll => '全选';

  @override
  String get selectionClear => '清除选择';

  @override
  String devicesMovedTo(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '已将 $count 台设备移动到文件夹 $folder',
    );
    return '$_temp0';
  }

  @override
  String devicesMovedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台设备已不在任何文件夹中',
    );
    return '$_temp0';
  }

  @override
  String get devicesNoFilterMatch => '没有符合这些筛选条件的设备';

  @override
  String get filtersReset => '重置筛选';

  @override
  String get folderEmptyHint => '把设备拖到这里，或在设备菜单中选择“移动到文件夹”';

  @override
  String moveDevicesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '移动 $count 台设备',
    );
    return '$_temp0';
  }

  @override
  String get statePinnedDown => '固定的线路没有响应';

  @override
  String statePinnedDownSub(String route) {
    return '已固定 $route，因此 VPN 无法联网。恢复自动即可改用其他线路。';
  }

  @override
  String get vpnStartFailed => 'VPN 未能启动。';

  @override
  String get errCoreTimeout => 'Nearspan 服务没有及时响应。请重试。';

  @override
  String get errCoreLost => '与 Nearspan 服务的连接已中断。请重试。';

  @override
  String get errServerModeRequired => '这是服务器专用的密钥。请在中继面板中为此设备创建普通连接密钥。';

  @override
  String get errServerKeySpent => '服务器密钥已过期、被撤销或已用完。请在中继面板中创建新的密钥。';

  @override
  String get errMeshRulesExternal => '此中继 暂不接受服务器：其面板未管理专用网络的访问规则。';

  @override
  String get errServerNameShared => '中继的另一位用户在专用网络中使用了相同的名称。需要管理员为其中一位改名。';

  @override
  String get errServerMode => '此电脑上的 Nearspan 以服务器模式运行：不使用 VPN 及其线路。';

  @override
  String get errMachineCopied => '此电脑是另一台电脑的副本。请使用单独的密钥将其重新添加到中继。';

  @override
  String get consentLater => '继续，稍后再问';

  @override
  String get enrollWaiting => '正在连接，最多可能需要一分半钟。';

  @override
  String get reasonNoConnection => '无法连接服务器';

  @override
  String reasonServerCode(String code) {
    return '服务器返回错误 $code';
  }

  @override
  String get retry => '重试';

  @override
  String setSavedNoRoute(String error) {
    return '规则集已保存，但未能设置其线路。$error';
  }

  @override
  String get appsReadFailed => '无法读取应用列表。';

  @override
  String get activityFilterEmpty => '没有符合此筛选条件的连接。';

  @override
  String get activityShowAll => '显示全部';

  @override
  String activityNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 条新记录',
    );
    return '$_temp0';
  }

  @override
  String activityCut(int count) {
    return '仅显示最近 $count 条记录';
  }

  @override
  String activityAppsCut(int count) {
    return '仅显示流量最多的 $count 个应用';
  }

  @override
  String keyValidUntil(String time) {
    return '有效期至 $time';
  }

  @override
  String get keyExpired => '此密钥已过期。请关闭窗口并创建新的密钥。';

  @override
  String get ruleGroupGone => '分组已删除';
}
