// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Japanese (`ja`).
class AppLocalizationsJa extends AppLocalizations {
  AppLocalizationsJa([String locale = 'ja']) : super(locale);

  @override
  String get appTitle => 'Nearspan';

  @override
  String get navHome => 'ホーム';

  @override
  String get navDevices => 'デバイス';

  @override
  String get navExceptions => '例外';

  @override
  String get navActivity => 'ログ';

  @override
  String get navSettings => '設定';

  @override
  String get stateProtected => '保護されています';

  @override
  String statePrimarySub(String route) {
    return 'メインルート · $route';
  }

  @override
  String get stateReserve => '保護中 · 予備';

  @override
  String stateReserveSub(String route, int minutes) {
    return '$route · メインが$minutes分間停止中 — 確認中';
  }

  @override
  String get stateReconnecting => '再接続中…';

  @override
  String stateReconnectingSub(int attempt, int seconds) {
    return '試行 $attempt · $seconds 秒後に再試行';
  }

  @override
  String get stateStarting => '接続中…';

  @override
  String get stateStartingSub => 'ルートを確認しています';

  @override
  String get stateStartingNow => 'VPN を起動しています';

  @override
  String get statePinned => '保護中 · 手動';

  @override
  String statePinnedSub(String route) {
    return 'ルート $route を固定中';
  }

  @override
  String get stateOff => '未接続';

  @override
  String get stateOffSub => '「接続」を押すと VPN がオンになります';

  @override
  String get connect => '接続';

  @override
  String get disconnect => '切断';

  @override
  String get routesTitle => 'ルート';

  @override
  String get routesAuto => '自動 · 優先順';

  @override
  String get routesPinnedHint => '手動で固定';

  @override
  String get routeActive => '使用中';

  @override
  String get routeReady => '準備完了';

  @override
  String get routeDown => '停止';

  @override
  String get routeChecking => '確認中';

  @override
  String get routeIdle => '未使用';

  @override
  String get routePin => '固定';

  @override
  String get routeUnpin => '自動に戻す';

  @override
  String get routeSwitchHint => 'このルートに切り替える';

  @override
  String latencyMs(int ms) {
    return '$ms ミリ秒';
  }

  @override
  String get statVpn => 'VPN経由';

  @override
  String get statDirect => '直接';

  @override
  String get statMesh => 'デバイス間';

  @override
  String get statWindow => '過去24時間';

  @override
  String get quickAddTitle => 'サイトやアプリを直接接続に';

  @override
  String get quickAddHint => 'ドメイン、リンク、IP、アプリ (.exe)';

  @override
  String get add => '追加';

  @override
  String ruleAdded(String value, String action) {
    return '完了：$value → $action';
  }

  @override
  String get recentEvents => '最近のイベント';

  @override
  String get openActivity => 'ログを開く';

  @override
  String get noEvents => '今のところ問題ありません';

  @override
  String eventSwitched(String from, String to) {
    return '切り替え：$from → $to';
  }

  @override
  String get eventAllDown => '応答するルートがありません — 再接続中';

  @override
  String get eventRefresh => 'サーバーから設定を更新しています';

  @override
  String get eventNetwork => 'ネットワークが変わりました — ルートを再確認中';

  @override
  String get coreNotRunningTitle => 'Nearspan サービスが起動していません';

  @override
  String get coreNotRunningBody =>
      'アプリがクライアントのコアに接続できません。Nearspan サービスを起動して数秒お待ちください。';

  @override
  String get coreNotAnsweringTitle => 'Nearspan サービスが応答しません';

  @override
  String get coreNotAnsweringBody =>
      'サービスは動作していますが状態を報告しません。画面の表示は古い可能性があります。Nearspan サービスかコンピューターを再起動してください。';

  @override
  String get stateResetNotice =>
      '保存されたデータの一部が破損していて読み込めませんでした。Nearspan はそれを使わずに起動し、サポート用にコピーを残しました。設定とルートを確認してください。';

  @override
  String get exceptionsSubtitle => '直接・VPN 経由・ブロックするもの。それ以外はすべて VPN を通ります';

  @override
  String get smartFieldLabel => '例外を追加';

  @override
  String get smartFieldHint => 'リンク、ドメイン、IP、プログラム（steam.exe）';

  @override
  String get detectedEmpty => '種類は自動で判定されます：サイト、IP、アプリ';

  @override
  String detectedSite(String value) {
    return 'サイト $value とそのすべてのサブドメイン';
  }

  @override
  String detectedIp(String value) {
    return 'IP アドレスまたはサブネット $value';
  }

  @override
  String detectedApp(String value) {
    return 'アプリ $value';
  }

  @override
  String get detectedNothing =>
      'サイト、IP、アプリのいずれでもないようです。例：youtube.com、10.0.0.0/8、steam.exe';

  @override
  String get actionDirect => '直接';

  @override
  String get actionProxy => 'VPN経由';

  @override
  String get actionBlock => 'ブロック';

  @override
  String get presetsTitle => 'セット';

  @override
  String get appBypassTitle => 'VPN を通さないアプリ';

  @override
  String get appBypassBody =>
      '一部のアプリは VPN を検出すると動作しません。ここで選んだアプリは通常のネットワークを使い、VPN に気づきません。';

  @override
  String get appBypassPick => 'アプリを選ぶ';

  @override
  String get appBypassSearch => 'アプリを検索';

  @override
  String presetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 項目',
    );
    return '$_temp0';
  }

  @override
  String get setsEmpty =>
      'セットは、1 つの動作（直接、VPN 経由、ブロック）を適用するサイト、アドレス、アプリの一覧です。まだありません。新しく作成するか、セットのファイルをインポートしてください。';

  @override
  String get setNew => '新しいセット';

  @override
  String get setImport => 'インポート';

  @override
  String get setExport => 'エクスポート';

  @override
  String get fileTypeAll => 'すべてのファイル';

  @override
  String get setFromRelay => 'リレーから';

  @override
  String get setMine => 'マイセット';

  @override
  String get setCopy => '自分のセットにコピー';

  @override
  String get setEditTitle => 'セットを編集';

  @override
  String get setDelete => 'セットを削除';

  @override
  String setDeleteTitle(String name) {
    return 'セット $name を削除しますか？';
  }

  @override
  String get setDeleteBody =>
      'サイトとアドレスは通常のルートに戻ります。元に戻せません。コピーを残すには、先に「エクスポート」を押してください。';

  @override
  String get delete => '削除';

  @override
  String get setName => '名前';

  @override
  String get setAction => '動作';

  @override
  String get setEntries => 'サイト、アドレス、アプリ';

  @override
  String get setEntriesHint => '1 行に 1 つのドメイン、IP アドレス、またはアプリ';

  @override
  String setCount(int count) {
    return '項目数：$count';
  }

  @override
  String setBadLines(String lines) {
    return 'ドメイン、IP アドレス、アプリのいずれでもない行：$lines';
  }

  @override
  String get setNameRequired => '名前を入力してください';

  @override
  String setNameTooLong(int max) {
    return '$max 文字以内';
  }

  @override
  String get setEmptyEntries => 'ドメイン、IP アドレス、またはアプリを 1 つ以上追加してください';

  @override
  String setTooMany(int max) {
    return '1 つのセットに入れられるのは $max 項目までです';
  }

  @override
  String errSetLimit(int max) {
    return 'セットはすでに上限の $max 個あります';
  }

  @override
  String errSetTotal(int max) {
    return 'すべてのセットを合わせて $max 項目までです';
  }

  @override
  String errSetEntry(String entry) {
    return 'ドメイン、IP アドレス、アプリのいずれでもありません：$entry';
  }

  @override
  String get errSetNotFound => 'このセットはもうありません';

  @override
  String get errSetRelayGone => 'リレーにはもうこのセットがありません';

  @override
  String get errSetSchema => 'Nearspan のセットファイルではありません';

  @override
  String get errSetId => 'ファイル内のセット ID が正しくありません';

  @override
  String get errSetDuplicate => '別のファイルに同じセットがあります';

  @override
  String get errSetAction => '不明な動作です';

  @override
  String get errSetName => '名前は 1～80 文字にしてください';

  @override
  String get errSetFileTooLarge => 'ファイルが 2 MB を超えています';

  @override
  String get errSetFileUnreadable => 'ファイルを読み込めません';

  @override
  String get errSetFileJson => 'ファイルが壊れているか、セットではありません';

  @override
  String get setImportConfirmTitle => 'セットを置き換えますか？';

  @override
  String get setImportConfirmBody => '次のセットはすでにこのデバイスにあります。ファイルの内容で置き換えます：';

  @override
  String get setImportReplace => 'セットを置き換える';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return '追加：$added。更新：$updated。スキップ：$skipped。';
  }

  @override
  String get setImportNone => 'セットのファイルが見つかりません';

  @override
  String setExportDone(int count) {
    return '保存したファイル：$count';
  }

  @override
  String setCopied(String name) {
    return '自分のセットにコピーしました：$name';
  }

  @override
  String get routeSetBody => 'このセットのサイトはこのルートを通ります。';

  @override
  String get yourRules => '自分のルール';

  @override
  String get noRules => '自分のルールはまだありません';

  @override
  String removeRule(String value) {
    return 'ルール $value を削除';
  }

  @override
  String get kindSite => 'サイト';

  @override
  String get kindIp => 'IP';

  @override
  String get kindApp => 'アプリ';

  @override
  String get activitySubtitle => 'どのアプリが、どこへ、どの経路で、なぜ通信したか';

  @override
  String get live => 'リアルタイム';

  @override
  String get filterAll => 'すべて';

  @override
  String get viewConnections => '接続';

  @override
  String get viewApps => 'アプリ別';

  @override
  String get pathDirect => '直接';

  @override
  String get pathMesh => 'デバイス間';

  @override
  String pathVpn(String route) {
    return 'VPN · $route';
  }

  @override
  String get whyDefault => '既定のルール：例外以外はすべて VPN を通ります';

  @override
  String whyRule(String rule) {
    return '一致したルール：$rule';
  }

  @override
  String get inProgress => '通信中';

  @override
  String get unknownApp => 'システム';

  @override
  String get noConnections => 'まだ接続はありません';

  @override
  String sendDirect(String dest) {
    return '$dest を直接接続にする';
  }

  @override
  String sendVpn(String dest) {
    return '$dest を VPN 経由にする';
  }

  @override
  String get privacyNote => 'ログはこのデバイスにのみ 24 時間保存されます。';

  @override
  String get devicesSubtitle => 'あなたのプライベートネットワーク';

  @override
  String thisDevice(String name) {
    return 'このコンピューター · $name';
  }

  @override
  String get allowRdp => 'この PC への接続を許可';

  @override
  String get allowRdpBody =>
      'RDP で、あなたのデバイスからのみ。ポートはインターネットとローカルネットワークに対して閉じたままです。';

  @override
  String get settingsLanguage => '言語';

  @override
  String get languageSystem => 'システムに合わせる';

  @override
  String get settingsAppearance => '外観';

  @override
  String get themeModeLabel => 'テーマ';

  @override
  String get themeSystem => 'システムと同じ';

  @override
  String get themeDark => 'ダーク';

  @override
  String get themeLight => 'ライト';

  @override
  String get paletteLabel => 'パレット';

  @override
  String get killSwitch => 'キルスイッチ';

  @override
  String get killSwitchBody =>
      'すべてのルートが使えないとき、VPN が戻るまでインターネットを遮断します。ローカル ネットワークと RDP は使えます。オフにすると、その間の通信は保護なしで直接送られます。';

  @override
  String version(String version) {
    return 'バージョン $version';
  }

  @override
  String get welcomeTitle => 'ようこそ';

  @override
  String get welcomeBody => '言語を選んでください。設定でいつでも変更できます。';

  @override
  String get next => '次へ';

  @override
  String get back => '戻る';

  @override
  String get enrollTitle => 'このデバイスをリレーに追加';

  @override
  String get enrollBody =>
      'リレーのサーバー アドレスと接続キーを入力してください。どちらもリレーの管理パネル、または Nearspan を入れた自分のデバイスで発行できます：デバイス → デバイスを追加。両方を含むリンクを貼り付けると、2 つの欄が一度に入力されます。';

  @override
  String get enrollButton => 'リレーに追加';

  @override
  String get doneTitle => '準備完了';

  @override
  String get doneBody => 'デバイスを追加しました。ルートは自動で設定されています。';

  @override
  String get startUsing => '接続';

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
    return '$total 台中 $online 台がオンライン';
  }

  @override
  String get meshStopped => 'プライベート ネットワークはオフです。デバイスからこの PC は見えません。';

  @override
  String get deviceOnline => 'オンライン';

  @override
  String get deviceOffline => 'オフライン';

  @override
  String get deviceThis => 'この PC';

  @override
  String pathDirectMs(int ms) {
    return '直接 · $ms ミリ秒';
  }

  @override
  String pathRelayMs(String relay, int ms) {
    return '$ms ミリ秒 · リレー経由（$relay）';
  }

  @override
  String pathFailed(String error) {
    return '接続できません：$error';
  }

  @override
  String get checkPath => '接続を確認';

  @override
  String get connectRdp => '接続';

  @override
  String get rdpOn => 'オン · ポートはあなたのデバイスにのみ開いています';

  @override
  String rdpPeerSignIn(String user) {
    return 'サインイン：$user とその Windows アカウントのパスワード（PIN は使えません）';
  }

  @override
  String get rdpPeerSignInUnknown =>
      'サインイン：その PC の Windows アカウントとパスワード（PIN は使えません）';

  @override
  String get rdpPeerNotReady =>
      'この PC は接続を受け付けていません。その PC で：Nearspan →「デバイス」→「この PC への接続を許可」。';

  @override
  String rdpPeerNoPassword(String user) {
    return 'アカウント $user にはパスワードがありません。Windows はリモートでのサインインを拒否します。その PC でパスワードを設定してください。';
  }

  @override
  String get rdpNoPassword =>
      'お使いの Windows アカウントにはパスワードがなく、リモートでサインインできません。Windows の設定でパスワードを設定してください。';

  @override
  String get rdpOff => 'オフ · この PC には接続できません';

  @override
  String rdpUnsupported(String edition) {
    return 'Windows $edition は RDP の着信接続を受け付けません。この PC から他の PC には接続できます。';
  }

  @override
  String get rdpBuiltinOpen =>
      'Windows の組み込みルールは、あなたのデバイスだけでなく任意のアドレスからの RDP を許可しています。';

  @override
  String get rdpCloseBuiltin => '自分のデバイスのみ許可';

  @override
  String get rdpSignInHint =>
      'Windows アカウントのパスワードでサインインしてください。RDP では PIN は使えません。';

  @override
  String get enrollCodeLabel => '接続キー';

  @override
  String get enrollServerLabel => 'サーバー アドレス';

  @override
  String get enrollServerRequired => 'サーバー アドレスを入力してください';

  @override
  String get enrollKeyRequired => '接続キーを入力してください';

  @override
  String get errInvalidCode => '接続キーが正しくないか期限切れです。新しいキーを発行してください';

  @override
  String errKeyNotOnServer(String server) {
    return '接続キーは $server では使えませんでした。キーが正しくないか、期限切れか、別のサーバーが発行したものです。アドレスとキーを確認するか、新しいキーを発行してください。';
  }

  @override
  String errServerUnreachable(String server) {
    return '$server に接続できません。アドレスとインターネット接続を確認して再試行してください。';
  }

  @override
  String get errInvalidServer =>
      'サーバー アドレスではありません。ドメイン名または IP アドレスを入力してください（例：relay.example.com）。';

  @override
  String get errInvalidLink =>
      'リンクに無効なアドレスが含まれています。リンクをコピーし直すか、サーバー アドレスとキーを入力してください。';

  @override
  String get linkEnrolledTitle => 'このデバイスは追加済みです';

  @override
  String linkEnrolledBody(String server) {
    return 'このデバイスはリレー $server に接続されているため、リンクは使われず、何も変更されていません。別のリレーに移すには、まず設定で「リレーから切断」を押してから、もう一度リンクを開いてください。';
  }

  @override
  String get linkUnreadable =>
      'このリンクでは接続できません。リレーのパネルからリンクをコピーし直すか、サーバー アドレスとキーを入力してください。';

  @override
  String get errRateLimited => '試行回数が多すぎます。15 分待ってください';

  @override
  String get errInactive => 'アカウントが無効です。管理者に連絡してください';

  @override
  String get errDeviceLimit => 'デバイス数の上限に達しました。パネルで古いデバイスを取り消してください';

  @override
  String get errPanelUnavailable => 'サーバーに接続できません。インターネット接続を確認して再試行してください';

  @override
  String get errRevoked => 'このデバイスは取り消されました。新しい接続キーを入力すると再接続できます。';

  @override
  String errGeneric(String error) {
    return 'うまくいきませんでした：$error';
  }

  @override
  String get addDevice => 'デバイスを追加';

  @override
  String get addDeviceTitle => '新しいデバイス用の接続キー';

  @override
  String get addDeviceBody =>
      '新しいデバイスに Nearspan をインストールし、サーバー アドレスとこのキーを入力するか、リンクを貼り付けてください。キーは 1 回限りで、10 分間有効です。';

  @override
  String get copyServer => 'サーバー アドレスをコピー';

  @override
  String get copyKey => 'キーをコピー';

  @override
  String get close => '閉じる';

  @override
  String get dialogUnsavedTitle => '保存せずに閉じますか？';

  @override
  String get dialogUnsavedBody => 'このウィンドウに入力した内容は失われます。';

  @override
  String get dialogUnsavedKeep => '編集を続ける';

  @override
  String get dialogUnsavedDiscard => '保存せずに閉じる';

  @override
  String get refreshConfig => 'サーバーから設定を更新';

  @override
  String get configUpdated => '設定を更新しました';

  @override
  String get configUnchanged => '設定はすでに最新です';

  @override
  String get enterNewCode => '新しい接続キーを入力';

  @override
  String deviceIdentity(String id, String server) {
    return 'デバイス $id · $server';
  }

  @override
  String get stateRetrying => '接続できません';

  @override
  String stateRetryingSub(int seconds) {
    return '$seconds 秒後に再試行します';
  }

  @override
  String get autoConnect => '自動的に接続';

  @override
  String get autoConnectBody => 'コンピューターの起動時や障害の後に Nearspan が自動で接続します';

  @override
  String get launchAtLogin => 'サインイン時にトレイで起動';

  @override
  String get launchAtLoginBody =>
      'コンピューターにサインインすると、Nearspan はトレイのアイコンに最小化された状態で起動します。';

  @override
  String get customRoutesTitle => '自分のルート';

  @override
  String get customRoutesBody =>
      'リレーのルートが使えない場合（ホワイトリスト規制など）、Nearspan はあなたのルートに切り替えます。リンク、キー、設定、またはサブスクリプション URL を貼り付けてください。';

  @override
  String get customRoutesHint => 'vless://… または https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return '追加したルート: $count';
  }

  @override
  String get customRoutesEmpty => '自分のルートはありません。リレーのルートのみ使用します';

  @override
  String get routeCustomBadge => '自分';

  @override
  String get subscriptionsTitle => 'サブスクリプション';

  @override
  String subscriptionInfo(int count, String time) {
    return 'ルート: $count · 更新 $time';
  }

  @override
  String subscriptionError(String error) {
    return '更新できませんでした: $error';
  }

  @override
  String get refreshSubscriptions => 'サブスクリプションを更新';

  @override
  String get remove => '削除';

  @override
  String detectedMany(int count) {
    return '認識: $count';
  }

  @override
  String detectedSkipped(int count) {
    return '認識できない: $count';
  }

  @override
  String rulesAdded(int count, String action) {
    return '完了: $count → $action';
  }

  @override
  String get smartFieldBulkHint => 'リストをまとめて貼り付けられます（カンマ・空白・改行区切り）';

  @override
  String get rdpSetup => 'リモートアクセスを設定';

  @override
  String get rdpSetupBody =>
      'ワンクリックで、リモートデスクトップと NLA を有効にし、サービスを起動し、ファイアウォールを自分のデバイスにだけ開き、あなたのアカウントのサインインを許可します。';

  @override
  String get rdpRepair => '設定を修正';

  @override
  String get rdpTurnOff => 'アクセスをオフにする';

  @override
  String get rdpDone => '完了 — 自分のデバイスからこの PC に接続できます';

  @override
  String get rdpCheckEnabled => 'リモートデスクトップが有効';

  @override
  String get rdpCheckNla => 'NLA が有効';

  @override
  String get rdpCheckService => 'リモート デスクトップ サービスが実行中';

  @override
  String get rdpCheckFirewall => 'ファイアウォール: 自分のデバイスからの RDP のみ';

  @override
  String get rdpCheckPing => 'ファイアウォール: 自分のデバイスからの ping';

  @override
  String rdpCheckUser(String user) {
    return 'アカウント $user のサインインを許可';
  }

  @override
  String get rdpCheckListening => 'ポート 3389 が接続を受け付けている';

  @override
  String get errNeedsAdmin => '管理者権限が必要です。Nearspan を再インストールすると、サービスが設定を行います。';

  @override
  String get meshAlways => 'プライベート ネットワークを常にオン';

  @override
  String get meshAlwaysBody => 'VPN がオフでも、デバイスからこの PC に接続できます';

  @override
  String get stateOffMeshSub => 'VPN オフ · プライベート ネットワークは動作中、RDP 利用可';

  @override
  String stateRetryingMeshSub(int seconds) {
    return '$seconds 秒後に再試行 · RDP 利用可';
  }

  @override
  String get settingsConnection => '接続';

  @override
  String get settingsDevice => 'このデバイス';

  @override
  String get meshNeedsLogin =>
      'このデバイスはプライベート ネットワークからサインアウトされました。新しい接続キーを入力してください。';

  @override
  String get backToApp => 'アプリに戻る';

  @override
  String get errVpnPermission => '接続には VPN の許可が必要です。もう一度「接続」をタップして許可してください。';

  @override
  String rdpPhoneTitle(String name) {
    return '$name に接続';
  }

  @override
  String get rdpPhoneSteps =>
      'アドレスがコピーされます。Windows App で「+」→「PC の追加」をタップし、貼り付けて Windows アカウントのパスワードでサインインしてください（PIN は使えません）。初回のみで、その後は一覧に残ります。';

  @override
  String get rdpPhoneOpen => 'アドレスをコピーして Windows App を開く';

  @override
  String get diagnostics => '診断';

  @override
  String get diagnosticsBody => '問題の調査用のコアのログです。アドレスとルートは含みますが、パスワードや鍵は含みません。';

  @override
  String get showLog => 'ログを表示';

  @override
  String get copyLog => 'ログをコピー';

  @override
  String get copied => 'コピーしました';

  @override
  String get agentsTitle => 'AI エージェント';

  @override
  String get agentsBody =>
      'エージェントは VPN の状態、ルート、接続ログ、デバイス、例外を見ることができ、変更を許可するとルートの固定や例外・ルールセットの管理もできます。このコンピューターでプログラムを実行できるエージェントはコアに直接アクセスできるため、信頼できるエージェントだけを接続してください。';

  @override
  String get agentsDesktopHint =>
      'Settings → Developer → Edit Config：これを貼り付けて、アプリを再起動します。';

  @override
  String get agentsCodeHint => 'PowerShell で次を実行します。';

  @override
  String get agentsCopy => 'コピー';

  @override
  String stateBlockingSub(int seconds) {
    return 'VPN が戻るまで · $seconds 秒後に再試行';
  }

  @override
  String get stateHeldSub => '「切断」を押すと解除されます';

  @override
  String killSwitchFailed(String error) {
    return 'キルスイッチを有効にできません: $error';
  }

  @override
  String get trayOpen => 'Nearspan を開く';

  @override
  String get trayQuit => 'アプリを終了（VPN は動作し続けます）';

  @override
  String stateFailOpenSub(int seconds) {
    return '通信は直接接続中（キルスイッチ オフ）· $seconds 秒後に再確認';
  }

  @override
  String get stateStuck => 'VPN を開始できません';

  @override
  String get stateStuckSub => 'ネットワークアダプターが使用中のため再起動が必要です';

  @override
  String get adapterStuckTitle => '再起動で解決します';

  @override
  String get adapterStuckBody => '以前の接続のネットワークアダプターをシステムが解放しないため、VPN を開始できません。';

  @override
  String get adapterStuckHeld => '再起動するまで、キルスイッチがインターネットを遮断します。';

  @override
  String get notRecoveringTitle => 'VPN は自動で復旧しませんでした';

  @override
  String get notRecoveringBody =>
      'サーバーは応答していますが、VPN を通る通信がありません。再接続しても直りませんでした。コンピューターを再起動してみてください。';

  @override
  String get updateRestartTitle => '更新を完了するにはコンピューターを再起動してください';

  @override
  String get updateRestartBody =>
      '以前のバージョンの Nearspan が終了しませんでした。新しいバージョンは再起動後に動作します。それまで VPN とプライベートネットワークはオフです。';

  @override
  String get restartComputer => '再起動';

  @override
  String get openWithoutVpn => 'VPN なしでインターネットを使う';

  @override
  String get restartConfirmTitle => 'コンピューターを再起動しますか？';

  @override
  String get restartConfirmBody => '開いているプログラムは閉じられます。先に作業内容を保存してください。';

  @override
  String get restartFailed => '再起動が始まりませんでした。スタートメニューからコンピューターを再起動してください。';

  @override
  String get stateNoDns => 'サイトが開きません';

  @override
  String stateNoDnsSub(String route) {
    return '$route は応答していますが、サイト名を解決できません';
  }

  @override
  String get updatesTitle => 'アップデート';

  @override
  String get updateChecking => 'アップデートを確認中…';

  @override
  String updateDownloading(String version, int percent) {
    return 'バージョン $version をダウンロード中 · $percent%';
  }

  @override
  String updateReady(String version) {
    return 'バージョン $version の準備ができました';
  }

  @override
  String updateInstalling(String version) {
    return '$version をインストール中：アプリが再起動します';
  }

  @override
  String updateFailed(String error) {
    return 'アップデートできませんでした: $error';
  }

  @override
  String get updateOffline => 'アップデートサーバーに接続できませんでした。Nearspan は後でもう一度試します。';

  @override
  String get updateUpToDate => '最新バージョンです';

  @override
  String get updateDevBuild => '開発ビルド：アップデートはオフです';

  @override
  String get updateCheck => '確認';

  @override
  String get updateInstall => 'インストール';

  @override
  String updateInstallVersion(String version) {
    return 'アップデート $version をインストール';
  }

  @override
  String get updateBeta => 'ベータ版';

  @override
  String get updateBetaBody => '一般公開より前に新しいバージョンを受け取る';

  @override
  String get shareStats => '使用統計を送信';

  @override
  String get shareStatsBody => 'バージョン、システム、起動回数、セッションの長さ。ファイル、名前、アドレスは含みません。';

  @override
  String get installIdLabel => 'インストール番号';

  @override
  String get installIdHint => 'データの削除をご依頼いただいた場合、スタジオはこの番号でこのインストールのデータを探します。';

  @override
  String get installIdOld => '以前のインストール番号';

  @override
  String installIdOldHint(String email) {
    return '送信済みのデータの削除をご希望の場合は、この番号を $email までお送りください。この番号は後からここに表示されません。';
  }

  @override
  String get installIdCopied => '番号をコピーしました';

  @override
  String get serverReports => '接続状況をサーバーに送信';

  @override
  String get serverReportsBody =>
      '15 分ごとに、どのルートが応答しているか、どれくらい速いかを Relay サーバーに知らせます。サイトのアドレス、通信量、ご自身のルートのアドレスは送信されません。';

  @override
  String get consentTitle => 'Nearspan の改善にご協力いただけますか？';

  @override
  String get consentBody =>
      'Nearspan は匿名の統計をスタジオに送信できます。内容はバージョン、システム、起動回数、セッションの長さです。ファイル、名前、アドレスは送信されません。この設定はあとから「設定」→「プライバシー」で変更できます。';

  @override
  String get consentUpdates =>
      'アップデートの確認は別に動作し、バージョン、システム、ランダムなインストール番号を送信します。';

  @override
  String get consentYes => '統計を送信する';

  @override
  String get consentNo => '送信しない';

  @override
  String get settingsPrivacy => 'プライバシー';

  @override
  String get errInstallPermission =>
      'Nearspan にアプリのインストールを許可して（画面は開いています）、もう一度「インストール」をタップしてください';

  @override
  String get save => '保存';

  @override
  String get routesDragHint => '番号をドラッグして優先度を変更';

  @override
  String routesDownGroup(int count) {
    return '応答なし（$count）：応答すれば元の位置に戻ります';
  }

  @override
  String routesShowAll(int count) {
    return 'すべてのルートを表示（$count）';
  }

  @override
  String get routesShowFewer => '折りたたむ';

  @override
  String get networkTitle => 'プライベート ネットワーク';

  @override
  String get networkBody =>
      '同じネットワークのデバイスは互いに見えます。ポート開放なしで、VPN オフでも RDP が使えます。';

  @override
  String get networkRelay => 'Nearspan Relay';

  @override
  String get networkHeadscale => '自前の Headscale';

  @override
  String get networkTailscale => 'Tailscale';

  @override
  String get networkNone => 'プライベート ネットワークなし';

  @override
  String get networkRelayBody =>
      'リレーのネットワーク：接続キーで追加したすべてのデバイスと、パネルのフォルダーが含まれます。';

  @override
  String get networkHeadscaleBody =>
      '自前の Headscale サーバー：アドレスとこのデバイス用のキー（preauth key）を入力してください。';

  @override
  String get networkTailscaleBody =>
      '公式の Tailscale：「参加」の後、ブラウザーでアカウントにサインインします。';

  @override
  String get networkNoneBody => 'VPN のみ：他のデバイスからこのデバイスに RDP で接続できません。';

  @override
  String get headscaleUrl => 'Headscale のアドレス';

  @override
  String get headscaleKey => 'デバイス キー（preauth key）';

  @override
  String get headscaleKeyHint =>
      'サーバーで：headscale preauthkeys create --user <名前>';

  @override
  String get networkJoin => '参加';

  @override
  String get networkJoined => '参加済み';

  @override
  String get tailscaleSignIn => 'Tailscale にサインイン';

  @override
  String get tailscaleSignInBody => 'ブラウザーでサインインするとデバイスがネットワークに参加します';

  @override
  String networkOnline(String name) {
    return 'ネットワーク $name に接続中';
  }

  @override
  String get networkUnnamed => 'プライベート ネットワークに接続中';

  @override
  String get networkConnecting => 'ネットワークに参加中…';

  @override
  String get meshNeedsSignIn => 'ネットワークが再サインインまたは新しいキーの入力を求めています。';

  @override
  String get devicesSearch => 'デバイスを検索';

  @override
  String get foldersRelay => 'リレーのフォルダー';

  @override
  String get foldersLocal => '自分のフォルダー';

  @override
  String get folderNew => '新しいフォルダー';

  @override
  String get folderName => 'フォルダー名';

  @override
  String get folderRename => '名前を変更';

  @override
  String get folderDelete => 'フォルダーを削除';

  @override
  String get folderNone => 'フォルダーなし';

  @override
  String get moveToFolder => 'フォルダーへ移動';

  @override
  String get relayNotConnected => 'Nearspan Relay に未接続：VPN は自分のサーバーを使います。';

  @override
  String get relayConnect => 'リレーに接続';

  @override
  String get chooseTitle => '接続方法を選択';

  @override
  String get chooseBody => 'どれから始めても構いません。ほかは後で設定から追加できます。';

  @override
  String get chooseRelay => 'Nearspan Relay サーバー';

  @override
  String get chooseRelayBody =>
      'サーバー アドレスとワンタイムの接続キーで、パネルの VPN、例外、プライベート ネットワークを使用';

  @override
  String get chooseServer => '自分のサーバー';

  @override
  String get chooseServerBody =>
      'リンクまたはキー：VLESS、Hysteria、Trojan、VMess、TUIC、WireGuard、AmneziaWG';

  @override
  String get chooseNetwork => 'プライベート ネットワークのみ';

  @override
  String get chooseNetworkBody =>
      '自前の Headscale または Tailscale：VPN なしでデバイス間 RDP';

  @override
  String get serverTitle => 'サーバーを追加';

  @override
  String get serverBody =>
      'リンク（vless://、hy2://、trojan://、vmess://、tuic://、ss://…）、Amnezia のキー（vpn://）、WireGuard または AmneziaWG の設定、sing-box・Hiddify・Xray・Clash の設定、またはサブスクリプション URL を貼り付けてください。';

  @override
  String get serverField => 'リンク、キー、または設定';

  @override
  String get serverAdd => '追加';

  @override
  String get serverNothingFound => 'このテキストには使えるサーバーがありません。';

  @override
  String get errNoRoutes => 'まずサーバーを追加してください：接続キーでリレー、または自分のリンク。';

  @override
  String get noRoutesHint => 'VPN をオンにするにはサーバーを追加してください：自分のリンク、または接続キーでリレー。';

  @override
  String get addServer => 'サーバーを追加';

  @override
  String get routesEmpty =>
      'まだルートがありません。自分のサーバーを追加するか、接続キーで Nearspan Relay に接続してください。';

  @override
  String get leaveRelay => 'リレーから切断';

  @override
  String get leaveRelayTitle => 'Nearspan Relay から切断しますか？';

  @override
  String get leaveRelayBody =>
      'リレーのルート、ルールセット、プライベート ネットワークはこのデバイスから外れます。自分のサーバーとネットワークは残ります。新しい接続キーで戻せます。';

  @override
  String get workWithoutRelay => 'リレーなしで続ける';

  @override
  String get networkTurnOff => 'プライベート ネットワークをオフ';

  @override
  String get networkIsOff => 'プライベート ネットワークはオフです';

  @override
  String get signInPage => 'サインイン ページを開く';

  @override
  String get errRoutesUnrecognized =>
      'ルートが見つかりませんでした。使えるもの：リンク（vless://、vmess://、trojan://、hy2://、ss://、tuic://…）、sing-box・Hiddify・Xray・Clash の設定、WireGuard または AmneziaWG の設定、サブスクリプション URL、プロキシ（socks5://、http://、https://、または ホスト:ポート:ユーザー名:パスワード の形式）。';

  @override
  String errRouteInvalid(String detail) {
    return 'ルートは認識されましたが、使用できません：$detail';
  }

  @override
  String get errRoutesLimit => '自分のルートは 32 個までです。いくつか削除してからもう一度お試しください。';

  @override
  String get share => '共有';

  @override
  String get shareRouteTitle => 'ルートを共有';

  @override
  String get shareSubscriptionTitle => 'サブスクリプションを共有';

  @override
  String get shareSecretWarning =>
      'リンクにはサーバーへのアクセスキーが含まれています。受け取った人は誰でも、あなたの負担でサーバーを使えます。信頼できる相手にだけ送ってください。';

  @override
  String get shareQrHint => '別のデバイスのアプリでコードを読み取るか、リンクをコピーしてそちらに貼り付けてください。';

  @override
  String get shareQrTooLong => 'リンクが長すぎて QR コードにできません。コピーしてください。';

  @override
  String get shareQrLabel => 'リンクの QR コード';

  @override
  String get shareCopy => 'リンクをコピー';

  @override
  String get routeBroken => '設定エラー';

  @override
  String get routeServicesBadge => '選んだサービス専用';

  @override
  String get routeViaVpn => 'VPN 経由';

  @override
  String get routeDirectly => '直接';

  @override
  String get routeUse => 'ルートの用途';

  @override
  String get routeServicesOnly => '選んだサービス専用';

  @override
  String get routeServicesOnlyBody =>
      'このルートは自動切り替えに参加しません。割り当てた通信だけが通ります。有料プロキシがすべての通信に使われることはありません。';

  @override
  String get routeThroughVpn => 'VPN 経由で接続する';

  @override
  String get routeThroughVpnBody =>
      'プロキシへの接続は VPN の中を通ります。プロバイダーにはプロキシもそのパスワードも見えず、遮断もできません。プロキシが自宅のアドレスしか受け付けない場合はオフにしてください。';

  @override
  String get routeThroughVpnLocal => 'プロキシはこの端末またはローカルネットワーク上にあるため、接続は常に直接です。';

  @override
  String get exitCheck => 'サイトから見えるアドレスを確認';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'サイトから見えるアドレスは $ip（$country）、応答 $ms ms';
  }

  @override
  String get exitVpnOff => 'アドレスを確認するには VPN をオンにしてください。';

  @override
  String get exitFailed => 'ルートが応答しません。アドレス、ユーザー名、パスワードを確認してください。';

  @override
  String get proxyAddedForServices =>
      'プロキシを、選んだサービス用の出口として追加しました。横の設定アイコンを押してサービスを選んでください。';

  @override
  String get errLastRoute => '接続に使える唯一のルートです。選んだサービス専用にはできません。';

  @override
  String get errBusy => 'お待ちください。前の操作がまだ終わっていません。';

  @override
  String get ruleRouteAuto => 'VPN のルート（自動）';

  @override
  String get ruleRouteLabel => 'どのルートを通すか';

  @override
  String ruleVia(String route) {
    return '$route 経由';
  }

  @override
  String get tourWelcomeTitle => 'Nearspan へようこそ';

  @override
  String get tourWelcomeBody =>
      'Nearspan は、パソコンとスマートフォンを 1 つのプライベート ネットワークにまとめ、インターネットの通信を自分のサーバー経由にします。数分で、どこに何があるかをご案内します。';

  @override
  String get tourStart => 'はじめる';

  @override
  String get tourSkip => 'スキップ';

  @override
  String get tourDone => '完了';

  @override
  String get tourConnectTitle => '接続';

  @override
  String get tourConnectBody => '1 つのボタンで保護をオン・オフします。周りのリングと下の表示で、いまの状態がわかります。';

  @override
  String get tourSettingsTitle => '設定';

  @override
  String get tourSettingsBody => 'たまに変える項目はすべてここにあります。';

  @override
  String get tourConnectPoints =>
      '緑のリング：保護中、通信はメインのルートを通っています\n黄色：メインのルートが応答せず、予備のルートで接続中\n青で円弧が回っている：接続中';

  @override
  String get tourRoutesBody =>
      'サーバーへの経路は複数あります。Nearspan は経路を確認し、使用中の経路が応答しなくなると自動で次に切り替えます。';

  @override
  String get tourRoutesPoints =>
      'ルートをタップするとそのルートに切り替わります。「自動に戻す」はメニューにあります\n番号をドラッグして順番を変更\n自分のプロキシやサブスクリプションは設定で追加';

  @override
  String get tourDevicesBody => 'パソコンとスマートフォンが、どこにあっても 1 つのプライベート ネットワークに入ります。';

  @override
  String get tourDevicesPoints =>
      'それぞれにアドレスと経路があります：直接またはサーバー経由\nWindows のリモート デスクトップをワンクリックで\nデバイスが多いときはフォルダーと検索';

  @override
  String get tourExceptionsBody =>
      'ここで直接接続するものやブロックするものを決めます。それ以外はすべて VPN を通ります。';

  @override
  String get tourExceptionsPoints =>
      'サイト、IP、アプリを貼り付けると種類は自動で判別\n3 つの動作：直接、VPN 経由、ブロック\nルールセットは自分のものもリレーのものもスイッチ 1 つでオン';

  @override
  String get tourActivityBody =>
      '記録をタップすると、その経路になった理由がわかり、別の経路に変えられます。記録は 24 時間、この端末にだけ保存されます。';

  @override
  String get tourSettingsPoints =>
      '言語、テーマ、パレット\nリンクやサブスクリプションから自分のルートを追加し、QR コードで共有\n更新、プライベート ネットワーク、この案内をもう一度';

  @override
  String get tourDoneTitle => '準備ができました';

  @override
  String get tourDoneBody => 'このボタンを押すと VPN がオンになります。';

  @override
  String get tourDoneBodyNoRoutes => 'VPN をオンにするには、設定でサーバーを追加してください。';

  @override
  String get tourDoneAndroid =>
      '初回は Android が VPN の許可を求め、Nearspan が通知について確認します。';

  @override
  String get tourAgainTitle => 'アプリの案内';

  @override
  String get tourAgainBody => '接続、ルート、デバイス、例外、ログ、設定のすべてをご案内します。数分で終わります。';

  @override
  String get tourAgain => '案内をもう一度見る';

  @override
  String get aboutTitle => 'このアプリについて';

  @override
  String get aboutFree =>
      'フリーソフトウェアです。GNU GPL バージョン 3 以降の条件で、調査、変更、再配布ができます。保証はありません。';

  @override
  String get aboutSite => '製品サイト';

  @override
  String get aboutWhatsNew => '新着情報';

  @override
  String get aboutSource => 'ソースコード';

  @override
  String get aboutLicence => 'ライセンス';

  @override
  String get licenceCopy => 'テキストをコピー';

  @override
  String get aboutLicences => 'サードパーティのライセンス';

  @override
  String get aboutCopy => '詳細をコピー';

  @override
  String get licencesCore => 'ネットワークコア';

  @override
  String get licencesApp => 'アプリ';

  @override
  String get licencesVendored => 'Nearspan に同梱のコピー（当方の変更を含む）';

  @override
  String get proxyAdd => 'プロキシを追加';

  @override
  String get proxyEdit => 'プロキシを編集';

  @override
  String get proxyType => '種類';

  @override
  String get proxyAddress => 'アドレス';

  @override
  String get proxyAddressHint => '販売元から届いた行やリンクをそのまま貼り付けられます。ほかの欄は自動で埋まります。';

  @override
  String get proxyPort => 'ポート';

  @override
  String get proxyLogin => 'ユーザー名（ある場合）';

  @override
  String get proxyPassword => 'パスワード（ある場合）';

  @override
  String get proxyPasswordKeep => '空のままにすると、今のパスワードを使い続けます。';

  @override
  String get proxyPasswordShow => 'パスワードを表示';

  @override
  String get proxyPasswordHide => 'パスワードを隠す';

  @override
  String get proxyName => '名前（任意）';

  @override
  String get proxyUseAll => 'すべての通信に使う';

  @override
  String get proxyUseAllBody =>
      'ほかのルートと同じように、端末はこのプロキシ経由でインターネットに出ます。応答しなくなると別のルートに切り替わります。';

  @override
  String get proxyUseServices => '選んだサービス専用';

  @override
  String get proxyUseServicesBody =>
      'このプロキシを通るのは割り当てたものだけです：「例外」と「ルートの用途」の画面で指定します。';

  @override
  String get proxyPlainHint =>
      'ユーザー名とパスワードは暗号化されずにこのプロキシへ送られます。HTTPS プロキシなら保護されます。';

  @override
  String get proxyAddressRequired => 'プロキシのアドレスを入力してください。';

  @override
  String get proxyPortInvalid => 'ポートは 1 から 65535 までの数字です。';

  @override
  String get proxyLoginRequired => 'パスワードにはユーザー名が必要です。ユーザー名を入力してください。';

  @override
  String get proxyUseForAll => 'すべての通信に使う';

  @override
  String get proxyAddressInvalid =>
      'アドレスにはサーバー名か IP アドレスだけを入力してください。ポート、スペース、http:// は含めません。ポートは隣の欄に入力します。';

  @override
  String get proxyPasswordAgain =>
      '種類、アドレス、またはポートが変わりました。パスワードをもう一度入力してください。保存済みのパスワードは、入力したときのサーバーにだけ送られます。';

  @override
  String get proxyLoginColon =>
      'HTTP / HTTPS プロキシのユーザー名にはコロンを使えません。販売元からそのようなユーザー名を受け取っていて、プロキシが SOCKS5 に対応している場合は SOCKS5 を選んでください。';

  @override
  String proxyCredentialsTooLong(int max) {
    return 'ユーザー名またはパスワードが長すぎます。それぞれ $max バイトまでです（半角英字は 1 バイト、日本語の文字は 3 バイト）。';
  }

  @override
  String get proxyAlreadyAdded => 'このプロキシはすでに一覧にあります。';

  @override
  String get proxyUsedForAll => 'プロキシをすべての通信に使うようにしました。';

  @override
  String get proxiesUsedForAll => 'これらのプロキシをすべての通信に使うようにしました。';

  @override
  String get routeTcpOnlyBadge => 'TCP のみ';

  @override
  String get routeTcpOnlyBody =>
      'このルートは TCP だけを運びます。使用中は、アプリの UDP（QUIC、通話）はすぐに拒否され、TCP に切り替わります。';

  @override
  String get routeTcpOnlySocks =>
      'プロキシのサーバーが UDP に対応している場合は、下のボタンでアドレスを確認してください。Nearspan がもう一度確かめます。';

  @override
  String get errNotProxy => 'このルートはプロキシとして編集できません。削除して追加し直してください。';

  @override
  String get feedbackTitle => 'フィードバック';

  @override
  String get feedbackMessage => '起きたこと、または改善できること';

  @override
  String get feedbackEmail => '返信先アドレス（任意）';

  @override
  String get feedbackScreenshot => 'スクリーンショットを添付';

  @override
  String get feedbackLog => '技術ログを添付';

  @override
  String get feedbackMeta => 'メッセージと一緒に、バージョン、システム、言語、画面名が送信されます。';

  @override
  String get feedbackSend => '送信';

  @override
  String feedbackSent(String id) {
    return 'メッセージを送信しました。受付番号：$id。';
  }

  @override
  String get feedbackFailed => '送信できませんでした。テキストは保存されています。もう一度お試しください。';

  @override
  String get feedbackLogCleaned =>
      'ログからは、コンピューター名とユーザー名、アドレス、ユーザーフォルダーを事前に取り除きます。';

  @override
  String get feedbackEmailInvalid => 'メールアドレスの形式ではありません';

  @override
  String feedbackFallback(String email) {
    return '$email 宛てにスタジオへ直接ご連絡いただくこともできます。';
  }

  @override
  String get notifyAskTitle => 'VPN 接続中の通知';

  @override
  String get notifyAskBody =>
      'VPN がオンの間、Android に Nearspan の通知が表示され、保護が動作していることがわかります。通知がなくても VPN は同じように動作します。';

  @override
  String get notifyAskContinue => '続ける';

  @override
  String get notifyAskSkip => '通知なしで続ける';

  @override
  String get clipboardOfferTitle => 'クリップボードから追加しますか？';

  @override
  String clipboardOfferRoutes(String host) {
    return 'クリップボードにサーバー $host へのリンクがあります。';
  }

  @override
  String clipboardOfferSubscription(String host) {
    return 'クリップボードに $host のサブスクリプションがあります。';
  }

  @override
  String clipboardOfferEnroll(String host) {
    return 'クリップボードにリレー $host への接続リンクがあります。';
  }

  @override
  String get clipboardOfferDismiss => '今はしない';

  @override
  String get clipboardOfferOpen => '開く';

  @override
  String get scanQr => 'QR コードを読み取る';

  @override
  String get scanQrHint => 'カメラを QR コードに向けてください';

  @override
  String get scanQrDenied => 'コードを読み取るには Nearspan にカメラが必要です。システム設定で許可してください。';

  @override
  String get scanNotALink => 'このコードにはサーバーのリンク、サブスクリプション、リレーのリンクがありません。';

  @override
  String get scanAlreadyAdded => 'これは追加済みです。';

  @override
  String get speedTest => 'ルートの応答時間をテスト';

  @override
  String get speedSortBySpeed => '応答時間';

  @override
  String get speedSortByOrder => '優先度';

  @override
  String speedUseFastest(String route) {
    return '最速を固定：$route';
  }

  @override
  String speedPinned(String route) {
    return 'ルート $route を固定しました。自動切り替えはオフです';
  }

  @override
  String get speedNoAnswer => '応答なし';

  @override
  String get speedNeedsVpn => 'テストには VPN オンが必要';

  @override
  String speedFailed(String error) {
    return '経路をテストできませんでした：$error';
  }

  @override
  String subscriptionUsedOf(String used, String total) {
    return '$total 中 $used 使用';
  }

  @override
  String subscriptionUsed(String used) {
    return '$used 使用';
  }

  @override
  String subscriptionExpires(String date) {
    return '$date に期限切れ';
  }

  @override
  String subscriptionExpired(String date) {
    return '$date に期限切れになりました';
  }

  @override
  String get modeTitle => 'VPN をオフにするまでのモード';

  @override
  String modeShown(String mode) {
    return 'モード：$mode';
  }

  @override
  String get modeRules => 'ルール';

  @override
  String get modeRulesBody => '例外とルールセットで VPN を通すものを決めます。';

  @override
  String get modeGlobal => 'すべて VPN 経由';

  @override
  String get modeGlobalBody =>
      '例外とルールセットは VPN をオフにするまで保留されます。ローカルネットワークとプライベートネットワークはそのまま使えます。';

  @override
  String get modeDirect => 'すべて直接';

  @override
  String get modeDirectBody => 'プライベートネットワーク以外はすべて直接接続します。デバイスには引き続きつながります。';

  @override
  String stateTrustedSub(String network) {
    return '信頼済みネットワーク $network：別のネットワークでは VPN が自動で戻ります。「接続」を押すと、ネットワークが変わるまでオンになります。';
  }

  @override
  String get trustedTitle => '信頼済み Wi-Fi ネットワーク';

  @override
  String get trustedBody =>
      'これらのネットワークでは VPN とキルスイッチが一時停止し、通信は保護されません。パスワードのある自分のネットワークだけを追加してください。同じ名前のオープンなネットワークは信頼されません。';

  @override
  String get trustedHint => '例：Home';

  @override
  String trustedHere(String network) {
    return '$network · 接続中';
  }

  @override
  String trustedAddCurrent(String network) {
    return '現在のネットワークを追加：$network';
  }

  @override
  String get trustedLocationTitle => '位置情報の許可';

  @override
  String get trustedLocationBody =>
      'Android は位置情報の許可を持つアプリにだけ Wi-Fi ネットワーク名を伝えます。Nearspan は信頼済みネットワークを見分けるためにネットワーク名だけを読み取り、現在地は調べません。アプリを閉じていても動作させるには「常に許可」を選んでください。';

  @override
  String get trustedLocationDenied =>
      '位置情報の許可がないと Android はネットワーク名を伝えないため、信頼済みネットワークは機能しません。システム設定で許可できます。';

  @override
  String get trustedLocationForeground =>
      '位置情報はアプリを開いている間だけ許可されています。閉じているとネットワークの切り替えに気づけないことがあります。';

  @override
  String trustedReadFailed(String error) {
    return 'Wi-Fi ネットワーク名を読み取れませんでした：$error';
  }

  @override
  String get trustedAddByName => '名前でネットワークを追加';

  @override
  String get trustedTooLong => 'Wi-Fi 名は 32 バイトまでです';

  @override
  String get stateDirect => 'すべて直接';

  @override
  String get stateDirectSub => 'VPN は保護していません。プライベートネットワーク以外の通信はすべて直接送られます';

  @override
  String get stateRouteTaken => '通信が VPN を通っていません';

  @override
  String stateRouteTakenSub(String adapter) {
    return '別のアダプター $adapter が通信を運んでいます。別の VPN の可能性があります。オフにすると Nearspan を通るようになります';
  }

  @override
  String trustedOpen(String network) {
    return '「$network」にはパスワードがありません。信頼済みとは見なされず、VPN はオンのままです。';
  }

  @override
  String get trustedLockdown =>
      'Android の「VPN なしの接続をブロック」がオンです。VPN がないとスマートフォンはインターネットに接続できないため、信頼済みネットワークでも VPN は一時停止しません。使うには、システムの VPN 設定でこのオプションをオフにしてください。';

  @override
  String get groupsTitle => 'ルートのグループ';

  @override
  String get groupsEdit => 'ルートのグループ';

  @override
  String get groupsIntro =>
      'グループはひとつの選択肢です（たとえば国）。VPN やルールはそのグループを使い、そのルートの間を順番に切り替えます。どのルートも応答しないときは、設定に従って次のグループに譲るか待ちます。';

  @override
  String get groupsByCountry => '国ごと';

  @override
  String get groupsByCountryHint => 'ルート名に含まれる国ごとにグループを作ります。自分で作ったグループはそのままです。';

  @override
  String get groupsByCountrySaveFirst => '先に変更を保存するか閉じてください';

  @override
  String get groupAdd => '新しいグループ';

  @override
  String groupNewName(int n) {
    return 'グループ $n';
  }

  @override
  String get groupName => '名前';

  @override
  String get groupNameRequired => 'グループに名前を付けてください';

  @override
  String groupNameTooLong(int max) {
    return '$max 文字以内';
  }

  @override
  String get groupMoveUp => '上へ';

  @override
  String get groupMoveDown => '下へ';

  @override
  String get groupRemove => 'グループを削除（ルートは残ります）';

  @override
  String get groupWhenDownLabel => 'どのルートも応答しないとき';

  @override
  String get groupWhenDownNext => '次のグループへ';

  @override
  String get groupWhenDownWait => 'このグループを待つ';

  @override
  String get groupWhenDownNextHint => '通信は順番に次のグループへ移り、グループが再び動くと戻ります。';

  @override
  String get groupWhenDownWaitHint =>
      '通信はこのグループのルートを待ちます。キルスイッチ がオンのときはインターネットも待ちます。';

  @override
  String get groupEmpty => 'ルートはまだありません。ルートの横のメニューから追加してください。';

  @override
  String groupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ほかに $count 本のルートが今はありません。場所は残してあります。',
    );
    return '$_temp0';
  }

  @override
  String get groupsUngrouped => 'グループなし';

  @override
  String get groupsUngroupedHint => 'グループの後に、ルートカードの順で使われます。';

  @override
  String get groupMoveRoute => 'グループへ移動';

  @override
  String groupMoveTo(String name) {
    return '「$name」へ';
  }

  @override
  String get groupTakeOut => 'グループから外す';

  @override
  String groupPickItem(String name) {
    return 'グループ: $name';
  }

  @override
  String routesGroupHint(String name) {
    return 'グループ：$name';
  }

  @override
  String get groupDownWaiting => '応答なし: ルートを待っています';

  @override
  String groupDownElsewhere(String route) {
    return '応答なし: 今は $route を経由';
  }

  @override
  String groupRouteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 本のルート',
    );
    return '$_temp0';
  }

  @override
  String get groupSelected => '選択中';

  @override
  String get groupSelectHint => '通信はこのグループのルートだけを通ります';

  @override
  String get groupSelect => 'このグループだけを使う';

  @override
  String get groupUseAll => 'すべてのルート（自動）';

  @override
  String get groupOpen => 'ルートを表示';

  @override
  String get groupClose => 'ルートを隠す';

  @override
  String get reportProblem => '問題を報告';

  @override
  String get toursSetting => 'ガイドツアーを表示';

  @override
  String get toursSettingBody => '最初の設定のあと、各画面のヒントを表示します。';

  @override
  String get stateMeshOnly => 'プライベート ネットワーク動作中';

  @override
  String get stateMeshOnlySub => 'VPN 未設定 · デバイス間の RDP は利用可';

  @override
  String get cancel => 'キャンセル';

  @override
  String get networkOffTitle => 'プライベート ネットワークをオフにしますか？';

  @override
  String get networkOffBody => 'デバイスからこの PC に接続できなくなり、開いている RDP セッションは切断されます。';

  @override
  String get networkOffBodyMobile =>
      'ネットワークのデバイスに接続できなくなり、開いている RDP セッションは切断されます。';

  @override
  String get networkOffConfirm => 'ネットワークをオフ';

  @override
  String networkSwitchTitle(String network) {
    return '「$network」に切り替えますか？';
  }

  @override
  String networkSwitchBody(String from) {
    return 'このデバイスは「$from」から抜けます。そのデバイスには接続できなくなり、開いている RDP セッションは切断されます。';
  }

  @override
  String networkSwitchTo(String network) {
    return '「$network」に切り替え';
  }

  @override
  String get networkCurrentMark => '使用中';

  @override
  String networkStatusUp(String network) {
    return '現在：$network · 動作中';
  }

  @override
  String networkStatusConnecting(String network) {
    return '現在：$network · 接続中…';
  }

  @override
  String networkStatusSignIn(String network) {
    return '現在：$network · サインインが必要';
  }

  @override
  String get networkStatusNone => '現在プライベート ネットワークはありません';

  @override
  String get rdpTurnOffTitle => 'この PC へのアクセスをオフにしますか？';

  @override
  String get rdpTurnOffBody =>
      'デバイスからこの PC に RDP で接続できなくなります。開いているセッションは切断されることがあります。';

  @override
  String rdpNotReadyTitle(String name) {
    return '$name は接続を受け付けていません';
  }

  @override
  String get rdpNotReadyBody =>
      'その PC で Nearspan →「デバイス」→「この PC への接続を許可」を開いてください。';

  @override
  String get rdpConnectAnyway => 'それでも接続';

  @override
  String get pathNoReply => '応答なし';

  @override
  String get devicesEmpty =>
      'ほかのデバイスはまだありません。別のデバイスに Nearspan をインストールし、接続キーで追加してください。';

  @override
  String get devicesEmptyOwn =>
      'ほかのデバイスはまだありません。別のデバイスに Nearspan または Tailscale をインストールし、同じネットワークにサインインしてください。';

  @override
  String devicesNoMatch(String query) {
    return '「$query」に一致するものはありません';
  }

  @override
  String get searchClear => '検索をクリア';

  @override
  String get rdpOnIncomplete => 'オンですが、設定が完了していません';

  @override
  String rdpChecksPassed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件のチェックをすべて通過',
    );
    return '$_temp0';
  }

  @override
  String get detailsShow => '詳細';

  @override
  String get detailsHide => '詳細を隠す';

  @override
  String get meshAlwaysBodyMobile => 'VPN がオフでも、ネットワークのデバイスに接続できます';

  @override
  String get meshStoppedMobile => 'プライベート ネットワークはオフです。ネットワークのデバイスに接続できません。';

  @override
  String get meshTurnOn => 'プライベート ネットワークをオン';

  @override
  String get connectVpn => 'VPN に接続';

  @override
  String get folderExists => '同じ名前のフォルダーがすでにあります';

  @override
  String get folderEmpty => '空';

  @override
  String get folderActions => 'フォルダーの操作';

  @override
  String get folderDeleted => 'フォルダーを削除しました';

  @override
  String get undo => '元に戻す';

  @override
  String get folderCreate => 'フォルダーを作成';

  @override
  String get rdpUnsupportedTitle => 'この PC への接続';

  @override
  String get copyAddress => 'アドレスをコピー';

  @override
  String get rdpAddressCopied => 'アドレスをコピーしました。Windows App で追加してください';

  @override
  String get rdpPhoneStepsShort =>
      'アドレスがコピーされます。Windows App で「+」→「PC の追加」をタップして貼り付けてください。初回のみで、その後は一覧に残ります。';

  @override
  String get rdpPhoneInstall => 'Windows App をインストールして、もう一度「接続」をタップしてください';

  @override
  String get stateUnknown => '状態不明';

  @override
  String get stateUnknownSub => 'Nearspan サービスに接続できません';

  @override
  String get stateBlocking => 'インターネット遮断中';

  @override
  String get stateHeld => 'キルスイッチがインターネットを遮断中';

  @override
  String get stateTrustedPaused => '一時停止中';

  @override
  String get killSwitchNotOn => 'キルスイッチがオンになっていません。VPN が切れると通信は直接送られます';

  @override
  String get statTitle => '過去 24 時間の通信量';

  @override
  String statAsOf(String time) {
    return '$time 時点';
  }

  @override
  String get quickAddHintPhone => 'ドメイン、リンク、IP';

  @override
  String get groupUse => '使う';

  @override
  String get groupNotAnswering => '応答なし';

  @override
  String get routesOrder => '並び順：';

  @override
  String get routesDragOff => 'ドラッグ不可';

  @override
  String speedTestedAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分前にテスト',
      zero: 'たった今テスト',
    );
    return '$_temp0';
  }

  @override
  String latencyTested(int ms) {
    return 'テスト：$ms ミリ秒';
  }

  @override
  String get speedFailedGeneric => 'ルートをテストできませんでした。サービスが応答しません';

  @override
  String updateBanner(String version) {
    return 'Nearspan $version をインストールできます · VPN が数秒間切断されます';
  }

  @override
  String get updateInstallButton => 'アップデートをインストール';

  @override
  String get groupsTitleShort => 'グループ';

  @override
  String get routesActions => 'ルートの操作';

  @override
  String get routeMoveUp => '上へ移動';

  @override
  String get routeMoveDown => '下へ移動';

  @override
  String get smartFieldHintAndroid => 'リンク、ドメイン、IP、アプリのパッケージ名（com.example.app）';

  @override
  String detectedNothingAndroid(String section) {
    return 'サイト、IP、アプリのいずれでもないようです。例：youtube.com、10.0.0.0/8、com.example.app。アプリは「$section」の一覧から選ぶほうが簡単です';
  }

  @override
  String get smartFieldHintNoApps => 'リンク、ドメイン、IP';

  @override
  String get detectedNothingNoApps =>
      'サイトでもIPでもないようです。例：youtube.com、10.0.0.0/8';

  @override
  String get quickAddTitleNoApps => 'サイトを直接接続に';

  @override
  String detectedSkippedNamed(int count, String list) {
    return '認識できない: $count（$list）';
  }

  @override
  String ruleAddedWhere(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'direct': '直接',
      'proxy': 'VPN 経由',
      'block': 'ブロック',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String ruleAddedWhereVia(String route) {
    return 'VPN 経由（$route）';
  }

  @override
  String ruleAddedOne(String value, String where) {
    return '追加しました：$value — $where';
  }

  @override
  String rulesAddedCount(int count, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 件のルールを追加しました — $where',
    );
    return '$_temp0';
  }

  @override
  String rulesLeftInField(String list) {
    return '認識できず、欄に残しました：$list';
  }

  @override
  String exceptionsModeOff(String mode) {
    return '現在のモードは「$mode」：例外とセットは適用されません';
  }

  @override
  String exceptionsModeBack(String mode) {
    return '「$mode」に切り替え';
  }

  @override
  String get ruleRemoved => 'ルールを削除しました';

  @override
  String get ruleRemovedUndo => '元に戻す';

  @override
  String get ruleRouteGone => 'ルート削除済み';

  @override
  String get setsOrderNote => '自分のルールはセットより、自分のセットはリレーのセットより優先されます';

  @override
  String get setsMine => '自分のセット';

  @override
  String get setsFromRelay => 'リレーから';

  @override
  String get setCopyShort => '自分用にコピー';

  @override
  String setExportDoneIn(int count, String folder) {
    return '保存したファイル：$count。フォルダー：$folder';
  }

  @override
  String setImportAddedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個のセットをインポートしました。',
    );
    return '$_temp0';
  }

  @override
  String setImportReplacedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個のセットを置き換えました。',
    );
    return '$_temp0';
  }

  @override
  String setImportSkippedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 個のファイルをスキップしました。',
    );
    return '$_temp0';
  }

  @override
  String get setCreate => 'セットを作成';

  @override
  String setBadLinesAt(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$lines 行目：ドメイン、IP アドレス、アプリのいずれでもありません',
    );
    return '$_temp0';
  }

  @override
  String setBareWord(String line, String word, String zone) {
    return '$line 行目：「$word」はサイトでもアプリでもありません。プログラム：$word.exe、Android アプリ：com.example.app、ゾーン全体：.$zone';
  }

  @override
  String setGoToLine(String line) {
    return '$line 行目へ移動';
  }

  @override
  String appBypassFromSet(String name) {
    return 'セット「$name」から';
  }

  @override
  String appBypassReplaceTitle(String app) {
    return '$app のルールを置き換えますか？';
  }

  @override
  String appBypassReplaceBody(String action) {
    return '現在は「$action」のルールが適用されています。アプリは VPN の外に出て、このルールは置き換えられます。';
  }

  @override
  String get appBypassReplace => '置き換える';

  @override
  String get trustedMore =>
      'パスワードを知っている人なら誰でも同じネットワークを作れます。ほかのネットワークでは VPN が自動で戻ります。ボタンを押した操作は次にネットワークが変わるまで有効です。';

  @override
  String trustedHerePaused(String network) {
    return '$network · VPN 一時停止中';
  }

  @override
  String get trustedDuplicate => 'このネットワークはすでに一覧にあります';

  @override
  String trustedRemove(String network) {
    return '$network を削除';
  }

  @override
  String setBadLinesList(String several, String lines) {
    String _temp0 = intl.Intl.selectLogic(several, {
      'yes': '$lines 行目：ドメイン、IP アドレス、アプリのいずれでもありません',
      'other': '$lines 行目：ドメイン、IP アドレス、アプリのいずれでもありません',
    });
    return '$_temp0';
  }

  @override
  String get notifyAllow => '通知を許可';

  @override
  String get notifyNoThanks => '許可しない';

  @override
  String get notifyAskLater => 'あとから設定でオンにできます。';

  @override
  String get notifySetting => 'VPN 接続中の通知';

  @override
  String get notifySettingBody => '保護が動作していることを示します。通知がなくても VPN は同じように動作します。';

  @override
  String get tourDoneBodyConnected => 'VPN はオンです。同じボタンでオフにできます。';

  @override
  String get livePaused => '一時停止：VPN オフ';

  @override
  String get liveNoService => '一時停止：サービスが応答しません';

  @override
  String ruleNowDirect(String value) {
    return '$value は直接接続になりました';
  }

  @override
  String ruleNowVpn(String value) {
    return '$value は VPN 経由になりました';
  }

  @override
  String ruleExplain(String what, String way) {
    return '例外：$what → $way';
  }

  @override
  String ruleExplainSet(String what, String way) {
    return 'ルールセット $what → $way';
  }

  @override
  String get ruleExplainMesh => 'プライベート ネットワークのアドレス → デバイス間';

  @override
  String get ruleExplainLocal => 'ローカル アドレス → 直接';

  @override
  String get ruleWayDirect => '直接';

  @override
  String get ruleWayVpn => 'VPN 経由';

  @override
  String ruleWayRoute(String route) {
    return '$route 経由';
  }

  @override
  String get ruleWayBlock => 'ブロック';

  @override
  String get whyRuleRaw => '一致したルール：';

  @override
  String get activityClosed => '終了';

  @override
  String routeRemoveTitle(String name) {
    return 'ルート「$name」を削除しますか？';
  }

  @override
  String get routeRemoveBody => 'リンクとパスワードは元に戻せません。ルートを追加し直す必要があります。';

  @override
  String get routeRemove => 'ルートを削除';

  @override
  String subscriptionRemoveTitle(String host) {
    return 'サブスクリプション $host を削除しますか？';
  }

  @override
  String subscriptionRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '含まれる $count 本のルートも削除されます。',
      zero: '現在ルートはありません。',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionRemove => 'サブスクリプションを削除';

  @override
  String get moreActions => 'その他の操作';

  @override
  String get autoConnectBodyMobile => 'スマートフォンの再起動後や障害の後に Nearspan が自動で接続します';

  @override
  String get killSwitchBodyMobile =>
      'すべてのルートが使えないとき、VPN が戻るまでインターネットを遮断します。オフにすると、その間の通信は保護なしで直接送られます。';

  @override
  String get aboutPrivacy => 'プライバシー';

  @override
  String get aboutLegal => '法的情報';

  @override
  String get privacyPolicyLink => 'プライバシーポリシー';

  @override
  String updateInstalledLine(String version) {
    return 'インストール済み：$version';
  }

  @override
  String updateCheckedAt(String time) {
    return '$time に確認';
  }

  @override
  String updateCheckedOn(String date) {
    return '$date に確認';
  }

  @override
  String get updateNotesMore => '続きを読む';

  @override
  String get updateNotesLess => '折りたたむ';

  @override
  String get agentsAccess => 'エージェントの権限';

  @override
  String get agentsReadOnly => 'エージェントは見るだけ';

  @override
  String get agentsMayChange => 'エージェントが設定を変更できる';

  @override
  String get agentsChoiceNote => '接続済みのエージェントの権限は変わりません。変えるには接続し直してください。';

  @override
  String get agentsClient => 'クライアント';

  @override
  String get agentsAnyClient => '任意のクライアント';

  @override
  String get agentsCommandHint => 'どの MCP クライアントも、このコマンドでサーバーを起動します（stdio）。';

  @override
  String get agentsJsonHint =>
      'または、クライアントの MCP 設定にこれを貼り付けます。ほとんどのクライアントがこの形式に対応しています。';

  @override
  String agentsCursorHint(String file) {
    return 'これを $file に貼り付けます。';
  }

  @override
  String agentsVsCodeHint(String file, String command) {
    return 'これをプロジェクトの $file に貼り付けるか、$command でユーザー設定に貼り付けます。';
  }

  @override
  String get debugLogTitle => '技術ログ';

  @override
  String get debugLogOpen => '技術ログを開く';

  @override
  String get debugLogBody =>
      '問題の調査用の、Nearspan サービスの詳細な記録です。アドレス、ルート、デバイス名が含まれるため、信頼できる相手にだけ共有してください。フィードバックで送る場合は、事前にこれらの情報が取り除かれます。';

  @override
  String get logUnavailable =>
      'Nearspan サービスが応答しないため、ログを表示できません。アプリまたはコンピューターを再起動してください。';

  @override
  String get logUnavailableMobile =>
      'Nearspan サービスが応答しないため、ログを表示できません。アプリまたはスマートフォンを再起動してください。';

  @override
  String get refresh => '更新';

  @override
  String get feedbackLogUnavailable => 'ログを利用できません。Nearspan サービスが応答しません。';

  @override
  String get feedbackMessageLabel => 'メッセージ';

  @override
  String get feedbackSendHint => 'メッセージを入力してください';

  @override
  String get customRoutesFormatsTitle => '貼り付けられるもの';

  @override
  String get customRoutesFormats =>
      '• VLESS、Hysteria、Trojan、VMess、TUIC、SS のリンク\n• Amnezia のキー（vpn://）\n• WireGuard または AmneziaWG の設定\n• sing-box、Hiddify、Xray、Clash の設定\n• サブスクリプション URL\n• 購入したプロキシ：socks5:// や http:// のリンク、ホスト:ポート:ユーザー名:パスワード の形式の行、または「プロキシを追加」ボタン';

  @override
  String get routeSetsTitle => 'このルートを通るサイトのセット';

  @override
  String relayDeviceLine(String name, String server) {
    return 'このデバイス：$name · リレー $server';
  }

  @override
  String relayDeviceId(String id) {
    return 'デバイス ID：$id';
  }

  @override
  String shareSubscriptionFailing(String error) {
    return 'サブスクリプションは現在更新できていません（$error）。リンクがもう使えない可能性があります。';
  }

  @override
  String get homeOpenDevices => 'デバイスを開く';

  @override
  String get errAdminRequired =>
      'この操作はこのコンピューターの管理者のみが行えます。管理者としてサインインしてから、もう一度お試しください。';

  @override
  String deviceMovedTo(String device, String folder) {
    return '$device をフォルダー $folder に移動しました';
  }

  @override
  String deviceMovedOut(String device) {
    return '$device はどのフォルダーにも入っていません';
  }

  @override
  String get folderDropOut => 'ここにドロップすると、デバイスをフォルダーから出します';

  @override
  String crashTitle(String product) {
    return 'エラーのため $product が終了しました';
  }

  @override
  String get crashBody => 'レポートはエラーの修正に役立ちます。送信前に内容を確認できます。';

  @override
  String get crashShow => 'レポートを表示';

  @override
  String get crashSend => 'レポートを送信';

  @override
  String get crashSkip => '送信しない';

  @override
  String get crashReportsLabel => 'クラッシュレポート';

  @override
  String get crashAsk => '送信前に確認する';

  @override
  String get crashAlways => '常に送信する';

  @override
  String get crashNever => '送信しない';

  @override
  String crashReportSent(String id) {
    return 'レポートを送信しました。番号: $id';
  }

  @override
  String get crashReportFailed =>
      'レポートを送信できませんでした。レポートは保存されており、次回の起動時にもう一度送信を提案します。';

  @override
  String get crashReportsBody =>
      'Nearspan がエラーで終了した場合、次回の起動時にレポートの送信を提案します。ログから名前とアドレスは取り除かれます。';

  @override
  String get crashReportView => 'クラッシュレポート';

  @override
  String get dataTitle => 'あなたのデータ';

  @override
  String get dataBody =>
      'Nearspan がこのデバイスに保存しているすべての内容のコピーを JSON ファイルで保存します：リンク付きのルート、サブスクリプション、ルールセット、設定、クラッシュレポート。削除すると、新規インストール時と同じようにすべて消去されます。';

  @override
  String get dataExport => 'コピーを保存';

  @override
  String get dataErase => 'データを削除';

  @override
  String get dataEraseTitle => 'データを削除しますか？';

  @override
  String get dataEraseBody =>
      'VPN がオフになり、このデバイスはリレーから外れ、ルート、サブスクリプション、ルールセット、フォルダー、信頼済みネットワーク、設定、ログ、クラッシュレポートが削除されます。元に戻すことはできません。コピーが必要になりそうなら、先に保存してください。';

  @override
  String get dataEraseConfirm => '削除';

  @override
  String dataSaved(String path) {
    return 'コピーを保存しました：$path';
  }

  @override
  String get dataSavedHere => 'コピーを保存しました';

  @override
  String dataSaveFailed(String reason) {
    return 'ファイルを保存できませんでした：$reason';
  }

  @override
  String get dataErased => 'データを削除しました';

  @override
  String get devicesSort => '並べ替え';

  @override
  String get devicesSortName => '名前順';

  @override
  String get devicesSortOnline => 'オンラインを先に';

  @override
  String get devicesSortOs => 'OS 順';

  @override
  String get filterOnline => 'オンライン';

  @override
  String get devicesFavorites => 'お気に入り';

  @override
  String get devicesAll => 'すべてのデバイス';

  @override
  String get favoriteAdd => 'お気に入りに追加';

  @override
  String get favoriteRemove => 'お気に入りから外す';

  @override
  String get deviceActions => 'デバイスの操作';

  @override
  String get deviceEdit => '名前とメモ';

  @override
  String deviceEditBody(String device) {
    return '名前とメモはこのデバイスでだけ表示されます。ネットワーク上の名前: $device';
  }

  @override
  String get deviceLabel => '自分用の名前';

  @override
  String get deviceNote => 'メモ';

  @override
  String get deviceGroups => 'グループ';

  @override
  String deviceGroupsFor(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台のデバイスのグループ',
    );
    return '$_temp0';
  }

  @override
  String get deviceGroupNew => '新しいグループ';

  @override
  String get deviceGroupExists => '同じ名前のグループがあります';

  @override
  String get deviceGroupsManage => 'グループを編集';

  @override
  String get deviceGroupsCreate => 'グループを作成';

  @override
  String get deviceGroupsTitle => 'デバイスのグループ';

  @override
  String get deviceGroupsBody =>
      'グループはラベルです。1 台のデバイスを複数のグループに入れられます。一覧の上でグループを選ぶと、そのデバイスだけを表示します。';

  @override
  String get deviceGroupsEmpty =>
      'グループはまだありません。グループはラベルで、1 台のデバイスを「オフィス」と「サーバー」のように複数に入れられます。';

  @override
  String get deviceGroupName => 'グループ名';

  @override
  String get deviceGroupRename => 'グループ名を変更';

  @override
  String get deviceGroupDelete => 'グループを削除';

  @override
  String deviceGroupDeleted(String group) {
    return 'グループ $group を削除しました';
  }

  @override
  String deviceGroupSize(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台',
    );
    return '$_temp0';
  }

  @override
  String get copyName => 'ネットワーク名をコピー';

  @override
  String get nameCopied => '名前をコピーしました';

  @override
  String get addressCopied => 'アドレスをコピーしました';

  @override
  String get deviceSelect => '選択';

  @override
  String get deviceUnselect => '選択を解除';

  @override
  String selectedCount(int count) {
    return '$count 台を選択中';
  }

  @override
  String get selectAll => 'すべて選択';

  @override
  String get selectionClear => '選択を解除';

  @override
  String devicesMovedTo(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台のデバイスをフォルダー $folder に移動しました',
    );
    return '$_temp0';
  }

  @override
  String devicesMovedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台のデバイスをフォルダーから出しました',
    );
    return '$_temp0';
  }

  @override
  String get devicesNoFilterMatch => 'この絞り込みに合うデバイスはありません';

  @override
  String get filtersReset => '絞り込みを解除';

  @override
  String get folderEmptyHint => 'ここにデバイスをドラッグするか、デバイスのメニューで「フォルダーへ移動」を選びます';

  @override
  String moveDevicesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 台のデバイスを移動',
    );
    return '$_temp0';
  }

  @override
  String get statePinnedDown => '固定したルートが応答しません';

  @override
  String statePinnedDownSub(String route) {
    return '$route を固定しているため、VPN の通信が通りません。別のルートを使うには自動に戻してください。';
  }

  @override
  String get vpnStartFailed => 'VPN を開始できませんでした。';

  @override
  String get errCoreTimeout => 'Nearspan サービスが時間内に応答しませんでした。もう一度お試しください。';

  @override
  String get errCoreLost => 'Nearspan サービスとの接続が切れました。もう一度お試しください。';

  @override
  String get errServerModeRequired =>
      'これはサーバー用のキーです。リレーのパネルで、このデバイス用に通常の接続キーを作成してください。';

  @override
  String get errServerKeySpent =>
      'サーバー用のキーは期限切れ、取り消し済み、または使用済みです。リレーのパネルで新しいキーを作成してください。';

  @override
  String get errMeshRulesExternal =>
      'このリレーはまだサーバーを受け付けていません。パネルがプライベートネットワークのアクセス規則を管理していないためです。';

  @override
  String get errServerNameShared =>
      'リレーの別のユーザーが、プライベートネットワークで同じ名前を使っています。管理者がどちらかの名前を変更する必要があります。';

  @override
  String get errServerMode =>
      'このコンピューターでは Nearspan がサーバーモードで動作しています。VPN とルートは使用されません。';

  @override
  String get errMachineCopied =>
      'このコンピューターは別のコンピューターのコピーです。専用のキーで リレーに追加し直してください。';

  @override
  String get consentLater => '続行してあとで確認する';

  @override
  String get enrollWaiting => '接続しています。最大で 1 分半ほどかかることがあります。';

  @override
  String get reasonNoConnection => 'サーバーに接続できません';

  @override
  String reasonServerCode(String code) {
    return 'サーバーがエラー $code を返しました';
  }

  @override
  String get retry => '再試行';

  @override
  String setSavedNoRoute(String error) {
    return 'セットは保存しましたが、ルートは設定できませんでした。$error';
  }

  @override
  String get appsReadFailed => 'アプリの一覧を読み取れませんでした。';

  @override
  String get activityFilterEmpty => 'このフィルターに該当する接続はありません。';

  @override
  String get activityShowAll => 'すべて表示';

  @override
  String activityNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '新しい記録 $count 件',
    );
    return '$_temp0';
  }

  @override
  String activityCut(int count) {
    return '最新の $count 件を表示しています';
  }

  @override
  String activityAppsCut(int count) {
    return '通信量の多い $count 個のアプリを表示しています';
  }

  @override
  String keyValidUntil(String time) {
    return '$time まで有効';
  }

  @override
  String get keyExpired => 'このキーは期限切れです。ウィンドウを閉じて新しいキーを作成してください。';

  @override
  String get ruleGroupGone => 'グループは削除済み';
}
