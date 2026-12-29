// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Nearspan';

  @override
  String get navHome => 'Home';

  @override
  String get navDevices => 'Devices';

  @override
  String get navExceptions => 'Exceptions';

  @override
  String get navActivity => 'Activity';

  @override
  String get navSettings => 'Settings';

  @override
  String get stateProtected => 'Protected';

  @override
  String statePrimarySub(String route) {
    return 'Primary route · $route';
  }

  @override
  String get stateReserve => 'Protected · backup';

  @override
  String stateReserveSub(String route, int minutes) {
    return '$route · primary down for $minutes min — checking';
  }

  @override
  String get stateReconnecting => 'Reconnecting…';

  @override
  String stateReconnectingSub(int attempt, int seconds) {
    return 'Attempt $attempt · next in $seconds s';
  }

  @override
  String get stateStarting => 'Connecting…';

  @override
  String get stateStartingSub => 'Checking routes';

  @override
  String get stateStartingNow => 'Starting the VPN';

  @override
  String get statePinned => 'Protected · manual';

  @override
  String statePinnedSub(String route) {
    return 'Route $route is pinned';
  }

  @override
  String get stateOff => 'Disconnected';

  @override
  String get stateOffSub => 'Press Connect to turn the VPN on';

  @override
  String get connect => 'Connect';

  @override
  String get disconnect => 'Disconnect';

  @override
  String get routesTitle => 'Routes';

  @override
  String get routesAuto => 'Auto · by priority';

  @override
  String get routesPinnedHint => 'Pinned manually';

  @override
  String get routeActive => 'active';

  @override
  String get routeReady => 'ready';

  @override
  String get routeDown => 'down';

  @override
  String get routeChecking => 'checking';

  @override
  String get routeIdle => 'idle';

  @override
  String get routePin => 'Pin';

  @override
  String get routeUnpin => 'Back to auto';

  @override
  String get routeSwitchHint => 'Switch to this route';

  @override
  String latencyMs(int ms) {
    return '$ms ms';
  }

  @override
  String get statVpn => 'Via VPN';

  @override
  String get statDirect => 'Direct';

  @override
  String get statMesh => 'Between devices';

  @override
  String get statWindow => 'in the last 24 hours';

  @override
  String get quickAddTitle => 'Send a site or app direct';

  @override
  String get quickAddHint => 'Domain, link, IP or app (.exe)';

  @override
  String get add => 'Add';

  @override
  String ruleAdded(String value, String action) {
    return 'Done: $value → $action';
  }

  @override
  String get recentEvents => 'Recent events';

  @override
  String get openActivity => 'Open activity';

  @override
  String get noEvents => 'All quiet so far';

  @override
  String eventSwitched(String from, String to) {
    return 'Switched: $from → $to';
  }

  @override
  String get eventAllDown => 'No route answers — reconnecting';

  @override
  String get eventRefresh => 'Refreshing settings from the server';

  @override
  String get eventNetwork => 'Network changed — rechecking routes';

  @override
  String get coreNotRunningTitle => 'The Nearspan service is not running';

  @override
  String get coreNotRunningBody =>
      'The app cannot reach the client core. Start the Nearspan service and wait a few seconds.';

  @override
  String get coreNotAnsweringTitle => 'The Nearspan service does not answer';

  @override
  String get coreNotAnsweringBody =>
      'The service runs but does not report its state, so what the screen shows may be out of date. Restart the Nearspan service or the computer.';

  @override
  String get stateResetNotice =>
      'Some saved data was damaged and could not be read. Nearspan started without it and kept a copy for support. Check your settings and routes.';

  @override
  String get exceptionsSubtitle =>
      'What goes direct, through the VPN or is blocked. Everything else goes through the VPN';

  @override
  String get smartFieldLabel => 'Add an exception';

  @override
  String get smartFieldHint => 'A link, domain, IP or program (steam.exe)';

  @override
  String get detectedEmpty =>
      'The type is detected automatically: site, IP or app';

  @override
  String detectedSite(String value) {
    return 'Site $value and all its subdomains';
  }

  @override
  String detectedIp(String value) {
    return 'IP address or subnet $value';
  }

  @override
  String detectedApp(String value) {
    return 'App $value';
  }

  @override
  String get detectedNothing =>
      'This doesn\'t look like a site, IP or app. Examples: youtube.com, 10.0.0.0/8, steam.exe';

  @override
  String get actionDirect => 'Direct';

  @override
  String get actionProxy => 'Via VPN';

  @override
  String get actionBlock => 'Block';

  @override
  String get presetsTitle => 'Sets';

  @override
  String get appBypassTitle => 'Apps outside the VPN';

  @override
  String get appBypassBody =>
      'Some apps refuse to work when they see a VPN. The apps you choose here get the regular network and do not notice the VPN.';

  @override
  String get appBypassPick => 'Choose apps';

  @override
  String get appBypassSearch => 'Find an app';

  @override
  String presetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entries',
      one: '$count entry',
    );
    return '$_temp0';
  }

  @override
  String get setsEmpty =>
      'A set is a list of sites, addresses and apps with one action: direct, through the VPN or blocked. There are none yet: make one or import set files.';

  @override
  String get setNew => 'New set';

  @override
  String get setImport => 'Import';

  @override
  String get setExport => 'Export';

  @override
  String get fileTypeAll => 'All files';

  @override
  String get setFromRelay => 'From the relay';

  @override
  String get setMine => 'My set';

  @override
  String get setCopy => 'Copy to my sets';

  @override
  String get setEditTitle => 'Edit set';

  @override
  String get setDelete => 'Delete set';

  @override
  String setDeleteTitle(String name) {
    return 'Delete the set $name?';
  }

  @override
  String get setDeleteBody =>
      'Its sites and addresses go back to the usual route. This cannot be undone. To keep a copy, use Export first.';

  @override
  String get delete => 'Delete';

  @override
  String get setName => 'Name';

  @override
  String get setAction => 'Action';

  @override
  String get setEntries => 'Sites, addresses and apps';

  @override
  String get setEntriesHint => 'One domain, IP address or app per line';

  @override
  String setCount(int count) {
    return 'Entries: $count';
  }

  @override
  String setBadLines(String lines) {
    return 'Not a domain, IP address or app, lines: $lines';
  }

  @override
  String get setNameRequired => 'Enter a name';

  @override
  String setNameTooLong(int max) {
    return 'At most $max characters';
  }

  @override
  String get setEmptyEntries => 'Add at least one domain, IP address or app';

  @override
  String setTooMany(int max) {
    return 'A set holds at most $max entries';
  }

  @override
  String errSetLimit(int max) {
    return 'You already have the most sets there can be: $max';
  }

  @override
  String errSetTotal(int max) {
    return 'All sets together hold at most $max entries';
  }

  @override
  String errSetEntry(String entry) {
    return 'Not a domain, IP address or app: $entry';
  }

  @override
  String get errSetNotFound => 'This set no longer exists';

  @override
  String get errSetRelayGone => 'The relay no longer has this set';

  @override
  String get errSetSchema => 'Not a Nearspan set file';

  @override
  String get errSetId => 'The set id in the file is not valid';

  @override
  String get errSetDuplicate => 'Another file holds the same set';

  @override
  String get errSetAction => 'Unknown action';

  @override
  String get errSetName => 'The name must be 1 to 80 characters';

  @override
  String get errSetFileTooLarge => 'The file is larger than 2 MB';

  @override
  String get errSetFileUnreadable => 'The file cannot be read';

  @override
  String get errSetFileJson => 'The file is damaged or is not a set';

  @override
  String get setImportConfirmTitle => 'Replace sets?';

  @override
  String get setImportConfirmBody =>
      'These sets are already on this device. The files will replace them:';

  @override
  String get setImportReplace => 'Replace sets';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return 'Added: $added. Updated: $updated. Skipped: $skipped.';
  }

  @override
  String get setImportNone => 'No set files found';

  @override
  String setExportDone(int count) {
    return 'Files saved: $count';
  }

  @override
  String setCopied(String name) {
    return 'Copied to your sets: $name';
  }

  @override
  String get routeSetBody => 'Sites of this set leave through this route.';

  @override
  String get yourRules => 'Your rules';

  @override
  String get noRules => 'No rules of your own yet';

  @override
  String removeRule(String value) {
    return 'Remove rule $value';
  }

  @override
  String get kindSite => 'Site';

  @override
  String get kindIp => 'IP';

  @override
  String get kindApp => 'App';

  @override
  String get activitySubtitle => 'Which app goes where, by which path and why';

  @override
  String get live => 'Live';

  @override
  String get filterAll => 'All';

  @override
  String get viewConnections => 'Connections';

  @override
  String get viewApps => 'By app';

  @override
  String get pathDirect => 'Direct';

  @override
  String get pathMesh => 'Between devices';

  @override
  String pathVpn(String route) {
    return 'VPN · $route';
  }

  @override
  String get whyDefault =>
      'Default rule: everything not in exceptions goes through the VPN';

  @override
  String whyRule(String rule) {
    return 'Matched rule: $rule';
  }

  @override
  String get inProgress => 'ongoing';

  @override
  String get unknownApp => 'System';

  @override
  String get noConnections => 'No connections yet';

  @override
  String sendDirect(String dest) {
    return 'Send $dest direct';
  }

  @override
  String sendVpn(String dest) {
    return 'Send $dest via VPN';
  }

  @override
  String get privacyNote => 'The log stays on this device only, for 24 hours.';

  @override
  String get devicesSubtitle => 'Your private network';

  @override
  String thisDevice(String name) {
    return 'This computer · $name';
  }

  @override
  String get allowRdp => 'Allow connections to this PC';

  @override
  String get allowRdpBody =>
      'Over RDP, from your devices only. The port stays closed to the internet and the local network.';

  @override
  String get settingsLanguage => 'Language';

  @override
  String get languageSystem => 'System default';

  @override
  String get settingsAppearance => 'Appearance';

  @override
  String get themeModeLabel => 'Theme';

  @override
  String get themeSystem => 'Same as system';

  @override
  String get themeDark => 'Dark';

  @override
  String get themeLight => 'Light';

  @override
  String get paletteLabel => 'Palette';

  @override
  String get killSwitch => 'Kill switch';

  @override
  String get killSwitchBody =>
      'If every route is down, the internet stays closed until the VPN is back. The local network and RDP keep working. When off, traffic goes direct and unprotected meanwhile.';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get welcomeTitle => 'Welcome';

  @override
  String get welcomeBody =>
      'Choose a language. You can change it any time in Settings.';

  @override
  String get next => 'Next';

  @override
  String get back => 'Back';

  @override
  String get enrollTitle => 'Add this device to your relay';

  @override
  String get enrollBody =>
      'Enter your relay\'s server address and a connection key. Both come from the relay\'s panel or from any of your devices with Nearspan: Devices → Add device. A link with both fills in the two fields at once.';

  @override
  String get enrollButton => 'Add to relay';

  @override
  String get doneTitle => 'All set';

  @override
  String get doneBody =>
      'The device is added. Routes are configured automatically.';

  @override
  String get startUsing => 'Connect';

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
    return '$online of $total online';
  }

  @override
  String get meshStopped =>
      'The private network is off: your devices cannot reach this PC.';

  @override
  String get deviceOnline => 'online';

  @override
  String get deviceOffline => 'offline';

  @override
  String get deviceThis => 'this PC';

  @override
  String pathDirectMs(int ms) {
    return 'Direct · $ms ms';
  }

  @override
  String pathRelayMs(String relay, int ms) {
    return '$ms ms · relayed ($relay)';
  }

  @override
  String pathFailed(String error) {
    return 'No connection: $error';
  }

  @override
  String get checkPath => 'Check connection';

  @override
  String get connectRdp => 'Connect';

  @override
  String get rdpOn => 'On · the port is open to your devices only';

  @override
  String rdpPeerSignIn(String user) {
    return 'Sign in as $user with that Windows account\'s password (a PIN will not work)';
  }

  @override
  String get rdpPeerSignInUnknown =>
      'Sign in with that computer\'s Windows account and its password (a PIN will not work)';

  @override
  String get rdpPeerNotReady =>
      'This PC does not accept connections. On it: Nearspan → Devices → “Allow connections to this PC”.';

  @override
  String rdpPeerNoPassword(String user) {
    return 'The account $user has no password: Windows will not let it sign in remotely. Set a password on that computer.';
  }

  @override
  String get rdpNoPassword =>
      'Your Windows account has no password: it cannot sign in remotely. Set a password in Windows Settings.';

  @override
  String get rdpOff => 'Off · nobody can connect to this PC';

  @override
  String rdpUnsupported(String edition) {
    return 'Windows $edition cannot accept incoming RDP connections. You can still connect from this PC to others.';
  }

  @override
  String get rdpBuiltinOpen =>
      'Windows\' built-in rules let RDP in from any address, not just your devices.';

  @override
  String get rdpCloseBuiltin => 'Allow my devices only';

  @override
  String get rdpSignInHint =>
      'Sign in with your Windows account password: a PIN does not work for RDP.';

  @override
  String get enrollCodeLabel => 'Connection key';

  @override
  String get enrollServerLabel => 'Server address';

  @override
  String get enrollServerRequired => 'Enter the server address';

  @override
  String get enrollKeyRequired => 'Enter the connection key';

  @override
  String get errInvalidCode =>
      'The connection key is wrong or expired — ask for a new one';

  @override
  String errKeyNotOnServer(String server) {
    return 'The connection key did not work on $server: it is wrong, expired or issued by another server. Check the address and the key, or ask for a new key.';
  }

  @override
  String errServerUnreachable(String server) {
    return 'Cannot reach $server. Check the address and the internet connection, and try again.';
  }

  @override
  String get errInvalidServer =>
      'This is not a server address. Enter a domain name or an IP address, for example relay.example.com.';

  @override
  String get errInvalidLink =>
      'The link has an address that is not valid. Copy the link again, or type the server address and the key.';

  @override
  String get linkEnrolledTitle => 'This device is already added';

  @override
  String linkEnrolledBody(String server) {
    return 'It is connected to the relay $server, so the link was not used and nothing has changed. To move this device to another relay, first press “Leave the relay” in Settings, then open the link again.';
  }

  @override
  String get linkUnreadable =>
      'This link cannot be used to connect. Copy the link from the relay\'s panel again, or type the server address and the key.';

  @override
  String get errRateLimited => 'Too many attempts — wait 15 minutes';

  @override
  String get errInactive =>
      'The account is not active — contact your administrator';

  @override
  String get errDeviceLimit =>
      'Device limit reached — revoke an old device in the panel';

  @override
  String get errPanelUnavailable =>
      'The server is unreachable — check the internet and try again';

  @override
  String get errRevoked =>
      'This device was revoked. Enter a new connection key to connect it again.';

  @override
  String errGeneric(String error) {
    return 'That didn\'t work: $error';
  }

  @override
  String get addDevice => 'Add device';

  @override
  String get addDeviceTitle => 'Connection key for a new device';

  @override
  String get addDeviceBody =>
      'Install Nearspan on the new device and enter the server address and this key, or paste the link there. The key works once and expires in 10 minutes.';

  @override
  String get copyServer => 'Copy the server address';

  @override
  String get copyKey => 'Copy the key';

  @override
  String get close => 'Close';

  @override
  String get dialogUnsavedTitle => 'Close without saving?';

  @override
  String get dialogUnsavedBody =>
      'What you entered in this window will be lost.';

  @override
  String get dialogUnsavedKeep => 'Keep editing';

  @override
  String get dialogUnsavedDiscard => 'Close without saving';

  @override
  String get refreshConfig => 'Update settings from the server';

  @override
  String get configUpdated => 'Settings updated';

  @override
  String get configUnchanged => 'Settings are already up to date';

  @override
  String get enterNewCode => 'Enter a new connection key';

  @override
  String deviceIdentity(String id, String server) {
    return 'Device $id · $server';
  }

  @override
  String get stateRetrying => 'No connection';

  @override
  String stateRetryingSub(int seconds) {
    return 'Retrying in $seconds s';
  }

  @override
  String get autoConnect => 'Connect automatically';

  @override
  String get autoConnectBody =>
      'Nearspan connects on its own when the computer starts and after failures';

  @override
  String get launchAtLogin => 'Start in the tray when you sign in';

  @override
  String get launchAtLoginBody =>
      'Nearspan starts minimized to its tray icon when you sign in to the computer.';

  @override
  String get customRoutesTitle => 'Your own routes';

  @override
  String get customRoutesBody =>
      'If the relay\'s routes are unreachable (for example, behind allow-lists), Nearspan switches to yours. Paste a link, key, config or subscription URL.';

  @override
  String get customRoutesHint => 'vless://… or https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return 'Routes added: $count';
  }

  @override
  String get customRoutesEmpty =>
      'No routes of your own — only the relay\'s are used';

  @override
  String get routeCustomBadge => 'yours';

  @override
  String get subscriptionsTitle => 'Subscriptions';

  @override
  String subscriptionInfo(int count, String time) {
    return 'Routes: $count · updated $time';
  }

  @override
  String subscriptionError(String error) {
    return 'Could not update: $error';
  }

  @override
  String get refreshSubscriptions => 'Refresh subscriptions';

  @override
  String get remove => 'Remove';

  @override
  String detectedMany(int count) {
    return 'Recognised: $count';
  }

  @override
  String detectedSkipped(int count) {
    return 'not recognised: $count';
  }

  @override
  String rulesAdded(int count, String action) {
    return 'Done: $count → $action';
  }

  @override
  String get smartFieldBulkHint =>
      'You can paste a whole list — separated by commas, spaces or new lines';

  @override
  String get rdpSetup => 'Set up remote access';

  @override
  String get rdpSetupBody =>
      'One click: turns on Remote Desktop and NLA, starts the service, opens the firewall to your devices only and lets your account sign in.';

  @override
  String get rdpRepair => 'Fix setup';

  @override
  String get rdpTurnOff => 'Turn off access';

  @override
  String get rdpDone => 'Done — your devices can now connect to this PC';

  @override
  String get rdpCheckEnabled => 'Remote Desktop is on';

  @override
  String get rdpCheckNla => 'NLA is on';

  @override
  String get rdpCheckService => 'Remote Desktop service is running';

  @override
  String get rdpCheckFirewall => 'Firewall: RDP from your devices only';

  @override
  String get rdpCheckPing => 'Firewall: ping from your devices';

  @override
  String rdpCheckUser(String user) {
    return 'Account $user may sign in';
  }

  @override
  String get rdpCheckListening => 'Port 3389 accepts connections';

  @override
  String get errNeedsAdmin =>
      'Administrator rights are needed. Reinstall Nearspan and its service will do the setup.';

  @override
  String get meshAlways => 'Private network always on';

  @override
  String get meshAlwaysBody =>
      'Your devices can reach this PC even with the VPN off';

  @override
  String get stateOffMeshSub => 'VPN off · private network on, RDP available';

  @override
  String stateRetryingMeshSub(int seconds) {
    return 'Retrying in $seconds s · RDP available';
  }

  @override
  String get settingsConnection => 'Connection';

  @override
  String get settingsDevice => 'This device';

  @override
  String get meshNeedsLogin =>
      'This device was signed out of the private network: enter a new connection key.';

  @override
  String get backToApp => 'Back to the app';

  @override
  String get errVpnPermission =>
      'Android needs VPN permission to connect. Tap Connect again and allow it.';

  @override
  String rdpPhoneTitle(String name) {
    return 'Connect to $name';
  }

  @override
  String get rdpPhoneSteps =>
      'The address will be copied. In Windows App tap “+” → “Add PC”, paste it and sign in with your Windows account password (a PIN won\'t work). Only once: the PC then stays in the list.';

  @override
  String get rdpPhoneOpen => 'Copy the address and open Windows App';

  @override
  String get diagnostics => 'Diagnostics';

  @override
  String get diagnosticsBody =>
      'The core\'s log for troubleshooting. It has addresses and routes, but no passwords or keys.';

  @override
  String get showLog => 'Show the log';

  @override
  String get copyLog => 'Copy the log';

  @override
  String get copied => 'Copied';

  @override
  String get agentsTitle => 'AI agents';

  @override
  String get agentsBody =>
      'Agents see the VPN\'s state, routes, connection log, devices and exceptions; with changes allowed, they also pin routes and manage exceptions and rule sets. An agent that runs programs on this computer can reach the core directly, so connect only agents you trust.';

  @override
  String get agentsDesktopHint =>
      'Settings → Developer → Edit Config: paste this, then restart the app.';

  @override
  String get agentsCodeHint => 'Run this in PowerShell.';

  @override
  String get agentsCopy => 'Copy';

  @override
  String stateBlockingSub(int seconds) {
    return 'Until the VPN is back · retrying in $seconds s';
  }

  @override
  String get stateHeldSub => 'Press Disconnect to open it';

  @override
  String killSwitchFailed(String error) {
    return 'The kill switch could not be turned on: $error';
  }

  @override
  String get trayOpen => 'Open Nearspan';

  @override
  String get trayQuit => 'Quit the app (the VPN keeps running)';

  @override
  String stateFailOpenSub(int seconds) {
    return 'Traffic goes direct (kill switch off) · next check in $seconds s';
  }

  @override
  String get stateStuck => 'The VPN cannot start';

  @override
  String get stateStuckSub =>
      'The network adapter is busy, a restart is needed';

  @override
  String get adapterStuckTitle => 'A restart will help';

  @override
  String get adapterStuckBody =>
      'The system does not let go of the network adapter of an earlier connection, so the VPN cannot start.';

  @override
  String get adapterStuckHeld =>
      'Until the restart the kill switch keeps the internet closed.';

  @override
  String get notRecoveringTitle => 'The VPN did not recover on its own';

  @override
  String get notRecoveringBody =>
      'The server answers, but nothing goes through the VPN. Connecting again did not help. Try restarting the computer.';

  @override
  String get updateRestartTitle => 'Restart the computer to finish the update';

  @override
  String get updateRestartBody =>
      'The previous version of Nearspan did not shut down. The new one starts after the restart; until then the VPN and the private network are off.';

  @override
  String get restartComputer => 'Restart';

  @override
  String get openWithoutVpn => 'Open the internet without the VPN';

  @override
  String get restartConfirmTitle => 'Restart the computer?';

  @override
  String get restartConfirmBody =>
      'Save your work in open programs first: they will close.';

  @override
  String get restartFailed =>
      'The restart did not begin. Restart the computer from the Start menu.';

  @override
  String get stateNoDns => 'Sites do not open';

  @override
  String stateNoDnsSub(String route) {
    return '$route answers, but site names do not resolve';
  }

  @override
  String get updatesTitle => 'Updates';

  @override
  String get updateChecking => 'Checking for updates…';

  @override
  String updateDownloading(String version, int percent) {
    return 'Downloading version $version · $percent%';
  }

  @override
  String updateReady(String version) {
    return 'Version $version is ready';
  }

  @override
  String updateInstalling(String version) {
    return 'Installing $version: the app will restart';
  }

  @override
  String updateFailed(String error) {
    return 'Could not update: $error';
  }

  @override
  String get updateOffline =>
      'Could not reach the update server. Nearspan will try again later.';

  @override
  String get updateUpToDate => 'You have the latest version';

  @override
  String get updateDevBuild => 'A development build: updates are off';

  @override
  String get updateCheck => 'Check now';

  @override
  String get updateInstall => 'Install';

  @override
  String updateInstallVersion(String version) {
    return 'Install update $version';
  }

  @override
  String get updateBeta => 'Beta versions';

  @override
  String get updateBetaBody => 'Get new versions earlier, before everyone else';

  @override
  String get shareStats => 'Send usage statistics';

  @override
  String get shareStatsBody =>
      'Version, system, launches and session length. No files, names or addresses.';

  @override
  String get installIdLabel => 'Install number';

  @override
  String get installIdHint =>
      'The studio uses it to find this install\'s data if you ask for it to be deleted.';

  @override
  String get installIdOld => 'Previous install number';

  @override
  String installIdOldHint(String email) {
    return 'To have the data already sent deleted, email this number to $email. It will not be shown here again.';
  }

  @override
  String get installIdCopied => 'Number copied';

  @override
  String get serverReports => 'Send connection health to the server';

  @override
  String get serverReportsBody =>
      'Every 15 minutes the device tells the Relay server which routes answer and how fast. Site addresses, traffic volume and the addresses of your own routes are not sent.';

  @override
  String get consentTitle => 'Help improve Nearspan?';

  @override
  String get consentBody =>
      'Nearspan can send anonymous statistics to the studio: version, system, launches and session length. Files, names and addresses are never sent. You can change this in Settings → Privacy.';

  @override
  String get consentUpdates =>
      'Update checks work separately and send the version, the system and a random install number.';

  @override
  String get consentYes => 'Send statistics';

  @override
  String get consentNo => 'Do not send';

  @override
  String get settingsPrivacy => 'Privacy';

  @override
  String get errInstallPermission =>
      'Allow Nearspan to install apps (the screen is open), then tap Install again';

  @override
  String get save => 'Save';

  @override
  String get routesDragHint => 'Drag the number to change the priority';

  @override
  String routesDownGroup(int count) {
    return 'Not answering ($count): they return to their place once they answer';
  }

  @override
  String routesShowAll(int count) {
    return 'Show all routes ($count)';
  }

  @override
  String get routesShowFewer => 'Show fewer';

  @override
  String get networkTitle => 'Private network';

  @override
  String get networkBody =>
      'Devices in one network see each other: RDP works without port forwarding, even with the VPN off.';

  @override
  String get networkRelay => 'Nearspan Relay';

  @override
  String get networkHeadscale => 'Own Headscale';

  @override
  String get networkTailscale => 'Tailscale';

  @override
  String get networkNone => 'No private network';

  @override
  String get networkRelayBody =>
      'Your relay\'s network: every device added with a connection key is in it, with the folders from the panel.';

  @override
  String get networkHeadscaleBody =>
      'Your Headscale server: enter its address and a key (preauth key) for this device.';

  @override
  String get networkTailscaleBody =>
      'The official Tailscale: after Join, sign in to your account in the browser.';

  @override
  String get networkNoneBody =>
      'VPN only: other devices will not be able to reach this one over RDP.';

  @override
  String get headscaleUrl => 'Headscale address';

  @override
  String get headscaleKey => 'Device key (preauth key)';

  @override
  String get headscaleKeyHint =>
      'On the server: headscale preauthkeys create --user <name>';

  @override
  String get networkJoin => 'Join';

  @override
  String get networkJoined => 'Joined';

  @override
  String get tailscaleSignIn => 'Sign in to Tailscale';

  @override
  String get tailscaleSignInBody =>
      'Sign in in the browser and the device joins the network';

  @override
  String networkOnline(String name) {
    return 'Network $name is up';
  }

  @override
  String get networkUnnamed => 'The private network is up';

  @override
  String get networkConnecting => 'Joining the network…';

  @override
  String get meshNeedsSignIn =>
      'The network asks you to sign in again or enter a new key.';

  @override
  String get devicesSearch => 'Search devices';

  @override
  String get foldersRelay => 'Relay\'s folders';

  @override
  String get foldersLocal => 'My folders';

  @override
  String get folderNew => 'New folder';

  @override
  String get folderName => 'Folder name';

  @override
  String get folderRename => 'Rename';

  @override
  String get folderDelete => 'Delete folder';

  @override
  String get folderNone => 'No folder';

  @override
  String get moveToFolder => 'Move to folder';

  @override
  String get relayNotConnected =>
      'Nearspan Relay is not connected: the VPN uses your own servers.';

  @override
  String get relayConnect => 'Connect to a relay';

  @override
  String get chooseTitle => 'How do you connect?';

  @override
  String get chooseBody =>
      'Start with any of them; add the others later in Settings.';

  @override
  String get chooseRelay => 'Nearspan Relay server';

  @override
  String get chooseRelayBody =>
      'VPN, exceptions and the private network from the panel, with the server address and a one-time connection key';

  @override
  String get chooseServer => 'Own server';

  @override
  String get chooseServerBody =>
      'A link or a key: VLESS, Hysteria, Trojan, VMess, TUIC, WireGuard, AmneziaWG';

  @override
  String get chooseNetwork => 'Only a private network';

  @override
  String get chooseNetworkBody =>
      'Own Headscale or Tailscale: RDP between devices without a VPN';

  @override
  String get serverTitle => 'Add a server';

  @override
  String get serverBody =>
      'Paste a link (vless://, hy2://, trojan://, vmess://, tuic://, ss://…), an Amnezia key (vpn://), a WireGuard or AmneziaWG config, a sing-box, Hiddify, Xray or Clash config, or a subscription URL.';

  @override
  String get serverField => 'Link, key or config';

  @override
  String get serverAdd => 'Add';

  @override
  String get serverNothingFound => 'This text has no server Nearspan can use.';

  @override
  String get errNoRoutes =>
      'Add a server first: a relay with a connection key, or your own link.';

  @override
  String get noRoutesHint =>
      'To turn the VPN on, add a server: your own link or a relay with a connection key.';

  @override
  String get addServer => 'Add a server';

  @override
  String get routesEmpty =>
      'No routes yet. Add your own server or connect a Nearspan Relay with a connection key.';

  @override
  String get leaveRelay => 'Leave the relay';

  @override
  String get leaveRelayTitle => 'Leave Nearspan Relay?';

  @override
  String get leaveRelayBody =>
      'The relay\'s routes, rule sets and private network leave this device. Your own servers and network stay. A new connection key brings it back.';

  @override
  String get workWithoutRelay => 'Continue without the relay';

  @override
  String get networkTurnOff => 'Turn the private network off';

  @override
  String get networkIsOff => 'The private network is off';

  @override
  String get signInPage => 'Open the sign-in page';

  @override
  String get errRoutesUnrecognized =>
      'No routes found. These work: links (vless://, vmess://, trojan://, hy2://, ss://, tuic://…), a sing-box, Hiddify, Xray or Clash config, a WireGuard or AmneziaWG config, a subscription URL, and a proxy: socks5://, http://, https:// or a line like host:port:login:password.';

  @override
  String errRouteInvalid(String detail) {
    return 'The route was recognised but can\'t be used: $detail';
  }

  @override
  String get errRoutesLimit =>
      'You can have at most 32 routes of your own. Remove some and try again.';

  @override
  String get share => 'Share';

  @override
  String get shareRouteTitle => 'Share route';

  @override
  String get shareSubscriptionTitle => 'Share subscription';

  @override
  String get shareSecretWarning =>
      'The link holds the key to the server. Anyone who gets it can use the server at your expense. Send it only to people you trust.';

  @override
  String get shareQrHint =>
      'Scan the code with an app on another device, or copy the link and paste it there.';

  @override
  String get shareQrTooLong =>
      'The link is too long for a QR code — copy it instead.';

  @override
  String get shareQrLabel => 'QR code with the link';

  @override
  String get shareCopy => 'Copy link';

  @override
  String get routeBroken => 'invalid';

  @override
  String get routeServicesBadge => 'for chosen services only';

  @override
  String get routeViaVpn => 'through the VPN';

  @override
  String get routeDirectly => 'directly';

  @override
  String get routeUse => 'What the route is for';

  @override
  String get routeServicesOnly => 'For chosen services only';

  @override
  String get routeServicesOnlyBody =>
      'The route takes no part in automatic switching: it carries only what you send to it. A proxy you pay for will not end up carrying all your traffic.';

  @override
  String get routeThroughVpn => 'Connect to it through the VPN';

  @override
  String get routeThroughVpnBody =>
      'The connection to the proxy runs inside the VPN: your provider sees neither the proxy nor its password and cannot block it. Turn this off if the proxy accepts your home address only.';

  @override
  String get routeThroughVpnLocal =>
      'The proxy is on this device or the local network: the connection to it is always direct.';

  @override
  String get exitCheck => 'Check what address sites see';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'Sites see the address $ip ($country), answered in $ms ms';
  }

  @override
  String get exitVpnOff => 'Turn the VPN on to check the address.';

  @override
  String get exitFailed =>
      'The route does not answer. Check the address, user name and password.';

  @override
  String get proxyAddedForServices =>
      'The proxy was added as the exit for chosen services. Press the settings icon next to it to choose the services.';

  @override
  String get errLastRoute =>
      'This is the only route to connect through: it cannot be kept for chosen services only.';

  @override
  String get errBusy => 'Wait: the previous action has not finished yet.';

  @override
  String get ruleRouteAuto => 'The VPN\'s route (auto)';

  @override
  String get ruleRouteLabel => 'Through which route';

  @override
  String ruleVia(String route) {
    return 'through $route';
  }

  @override
  String get tourWelcomeTitle => 'Welcome to Nearspan';

  @override
  String get tourWelcomeBody =>
      'Nearspan joins your computers and phones into one private network and sends your internet through your own server. A couple of minutes, and you will know where everything is.';

  @override
  String get tourStart => 'Start';

  @override
  String get tourSkip => 'Skip';

  @override
  String get tourDone => 'Done';

  @override
  String get tourConnectTitle => 'Connection';

  @override
  String get tourConnectBody =>
      'One button turns protection on and off. The ring around it and the line under it say what is happening.';

  @override
  String get tourSettingsTitle => 'Settings';

  @override
  String get tourSettingsBody => 'Everything you change rarely.';

  @override
  String get tourConnectPoints =>
      'a green ring: protected, traffic takes the main route\nyellow: the main route is not answering, a reserve one works\nblue with a running arc: connecting';

  @override
  String get tourRoutesBody =>
      'Several paths lead to your server. Nearspan checks them and moves to the next one by itself when the current one stops answering.';

  @override
  String get tourRoutesPoints =>
      'tap a route to switch to it; \"Back to auto\" is in its menu\ndrag a number to change the order\nadd your own proxies and subscriptions in Settings';

  @override
  String get tourDevicesBody =>
      'Your computers and phones in one private network, wherever they are.';

  @override
  String get tourDevicesPoints =>
      'each has its own address and path: direct or through the server\nWindows remote desktop in one click\nfolders and search when there are many';

  @override
  String get tourExceptionsBody =>
      'Here you decide what goes direct or is blocked. Everything else goes through the VPN.';

  @override
  String get tourExceptionsPoints =>
      'paste a site, IP or app: the type is detected for you\nthree actions: direct, through the VPN, or block\nrule sets, your own and the relay\'s, each turn on with one switch';

  @override
  String get tourActivityBody =>
      'Tap an entry to see why it took that path and send it another way. Entries stay on this device for 24 hours.';

  @override
  String get tourSettingsPoints =>
      'language, theme and palette\nyour own routes from a link or a subscription, shared by a QR code\nupdates, the private network and this tour again';

  @override
  String get tourDoneTitle => 'Ready to go';

  @override
  String get tourDoneBody => 'Press this button to turn the VPN on.';

  @override
  String get tourDoneBodyNoRoutes =>
      'To turn the VPN on, add a server in Settings.';

  @override
  String get tourDoneAndroid =>
      'The first time, Android asks for VPN permission and Nearspan asks about the notification.';

  @override
  String get tourAgainTitle => 'Introduction';

  @override
  String get tourAgainBody =>
      'A walk through every section: connecting, routes, devices, exceptions, the activity log and settings. It takes a couple of minutes.';

  @override
  String get tourAgain => 'Show the introduction again';

  @override
  String get aboutTitle => 'About';

  @override
  String get aboutFree =>
      'Free software: you may study, change and share it under the GNU GPL, version 3 or later. It comes with no warranty.';

  @override
  String get aboutSite => 'Product website';

  @override
  String get aboutWhatsNew => 'What is new';

  @override
  String get aboutSource => 'Source code';

  @override
  String get aboutLicence => 'Licence';

  @override
  String get licenceCopy => 'Copy text';

  @override
  String get aboutLicences => 'Third-party licences';

  @override
  String get aboutCopy => 'Copy details';

  @override
  String get licencesCore => 'Network core';

  @override
  String get licencesApp => 'App';

  @override
  String get licencesVendored => 'a copy kept with Nearspan, with our changes';

  @override
  String get proxyAdd => 'Add proxy';

  @override
  String get proxyEdit => 'Edit proxy';

  @override
  String get proxyType => 'Type';

  @override
  String get proxyAddress => 'Address';

  @override
  String get proxyAddressHint =>
      'You can paste the seller\'s whole line or a link here: the other fields fill in by themselves.';

  @override
  String get proxyPort => 'Port';

  @override
  String get proxyLogin => 'Login (if any)';

  @override
  String get proxyPassword => 'Password (if any)';

  @override
  String get proxyPasswordKeep => 'Leave empty to keep the current password.';

  @override
  String get proxyPasswordShow => 'Show password';

  @override
  String get proxyPasswordHide => 'Hide password';

  @override
  String get proxyName => 'Name (optional)';

  @override
  String get proxyUseAll => 'For all traffic';

  @override
  String get proxyUseAllBody =>
      'The device goes online through this proxy, like through any route, and moves to another route if the proxy stops answering.';

  @override
  String get proxyUseServices => 'For chosen services only';

  @override
  String get proxyUseServicesBody =>
      'The proxy carries only what you send to it, in Exceptions and in “What the route is for”.';

  @override
  String get proxyPlainHint =>
      'The login and password go to this proxy unencrypted. An HTTPS proxy protects them.';

  @override
  String get proxyAddressRequired => 'Enter the proxy\'s address.';

  @override
  String get proxyPortInvalid => 'The port is a number from 1 to 65535.';

  @override
  String get proxyLoginRequired => 'A password needs a login: enter the login.';

  @override
  String get proxyUseForAll => 'Use for all traffic';

  @override
  String get proxyAddressInvalid =>
      'The address is a server name or an IP address, with no port, spaces or http://. The port goes in the field next to it.';

  @override
  String get proxyPasswordAgain =>
      'The type, the address or the port has changed: enter the password again. The saved one is only sent to the server it was given for.';

  @override
  String get proxyLoginColon =>
      'The login of an HTTP or HTTPS proxy can\'t contain a colon. If the seller gave you such a login and the proxy supports SOCKS5, choose SOCKS5.';

  @override
  String proxyCredentialsTooLong(int max) {
    return 'The login or the password is too long: each may take up to $max bytes (a Latin letter takes one byte, most other letters two or more).';
  }

  @override
  String get proxyAlreadyAdded => 'This proxy is already in the list.';

  @override
  String get proxyUsedForAll => 'The proxy is now used for all traffic.';

  @override
  String get proxiesUsedForAll => 'These proxies are now used for all traffic.';

  @override
  String get routeTcpOnlyBadge => 'TCP only';

  @override
  String get routeTcpOnlyBody =>
      'This route carries TCP only: while it is in use, apps get an immediate refusal for UDP (QUIC, calls) and switch to TCP.';

  @override
  String get routeTcpOnlySocks =>
      'If the proxy\'s server supports UDP, check the address with the button below: Nearspan asks it again.';

  @override
  String get errNotProxy =>
      'This route can\'t be edited as a proxy. Remove it and add it again.';

  @override
  String get feedbackTitle => 'Feedback';

  @override
  String get feedbackMessage => 'What happened or what could be better';

  @override
  String get feedbackEmail => 'Reply address, optional';

  @override
  String get feedbackScreenshot => 'Attach a screenshot';

  @override
  String get feedbackLog => 'Attach the debug log';

  @override
  String get feedbackMeta =>
      'The message is sent with the version, system, language and screen name.';

  @override
  String get feedbackSend => 'Send';

  @override
  String feedbackSent(String id) {
    return 'Message sent. Reference: $id.';
  }

  @override
  String get feedbackFailed => 'Could not send. Your text is saved, try again.';

  @override
  String get feedbackLogCleaned =>
      'Computer and user names, addresses and your user folder are removed from the log first.';

  @override
  String get feedbackEmailInvalid => 'This does not look like a mail address';

  @override
  String feedbackFallback(String email) {
    return 'You can also write to the studio at $email.';
  }

  @override
  String get notifyAskTitle => 'A notification while the VPN is on';

  @override
  String get notifyAskBody =>
      'While the VPN is on, Android shows a Nearspan notification so you can see protection is working. The VPN works the same without it.';

  @override
  String get notifyAskContinue => 'Continue';

  @override
  String get notifyAskSkip => 'No notification';

  @override
  String get clipboardOfferTitle => 'Add from the clipboard?';

  @override
  String clipboardOfferRoutes(String host) {
    return 'The clipboard holds a link to the server $host.';
  }

  @override
  String clipboardOfferSubscription(String host) {
    return 'The clipboard holds a subscription from $host.';
  }

  @override
  String clipboardOfferEnroll(String host) {
    return 'The clipboard holds a link to connect to the relay $host.';
  }

  @override
  String get clipboardOfferDismiss => 'Not now';

  @override
  String get clipboardOfferOpen => 'Open';

  @override
  String get scanQr => 'Scan a QR code';

  @override
  String get scanQrHint => 'Point the camera at the QR code';

  @override
  String get scanQrDenied =>
      'Nearspan needs the camera to read the code. Allow it in the system settings.';

  @override
  String get scanNotALink =>
      'This code holds no server link, subscription or relay link.';

  @override
  String get scanAlreadyAdded => 'This is added already.';

  @override
  String get speedTest => 'Test route latency';

  @override
  String get speedSortBySpeed => 'latency';

  @override
  String get speedSortByOrder => 'priority';

  @override
  String speedUseFastest(String route) {
    return 'Pin the quickest: $route';
  }

  @override
  String speedPinned(String route) {
    return '$route is pinned. Automatic switching is off';
  }

  @override
  String get speedNoAnswer => 'no answer';

  @override
  String get speedNeedsVpn => 'test needs the VPN on';

  @override
  String speedFailed(String error) {
    return 'Could not test the routes: $error';
  }

  @override
  String subscriptionUsedOf(String used, String total) {
    return '$used of $total used';
  }

  @override
  String subscriptionUsed(String used) {
    return '$used used';
  }

  @override
  String subscriptionExpires(String date) {
    return 'expires on $date';
  }

  @override
  String subscriptionExpired(String date) {
    return 'expired on $date';
  }

  @override
  String get modeTitle => 'Mode until the VPN is turned off';

  @override
  String modeShown(String mode) {
    return 'Mode: $mode';
  }

  @override
  String get modeRules => 'rules';

  @override
  String get modeRulesBody =>
      'Exceptions and rule sets decide what goes through the VPN.';

  @override
  String get modeGlobal => 'all through the VPN';

  @override
  String get modeGlobalBody =>
      'Exceptions and rule sets wait until the VPN is turned off. The local and the private network work as before.';

  @override
  String get modeDirect => 'all direct';

  @override
  String get modeDirectBody =>
      'All traffic goes direct except the private network: your devices stay reachable.';

  @override
  String stateTrustedSub(String network) {
    return 'Trusted network $network: the VPN comes back by itself on another network. Connect turns it on until the network changes.';
  }

  @override
  String get trustedTitle => 'Trusted Wi-Fi networks';

  @override
  String get trustedBody =>
      'On these networks the VPN and the kill switch pause: traffic goes unprotected. Add only your own networks with a password — an open network with the same name is never trusted.';

  @override
  String get trustedHint => 'For example, Home';

  @override
  String trustedHere(String network) {
    return '$network · you are here';
  }

  @override
  String trustedAddCurrent(String network) {
    return 'Add the current network: $network';
  }

  @override
  String get trustedLocationTitle => 'Location permission';

  @override
  String get trustedLocationBody =>
      'Android tells the name of the Wi-Fi network only to apps with the location permission. Nearspan reads only the network\'s name, to recognise a trusted one, and does not find out where you are. For this to work while the app is closed too, choose \"Allow all the time\".';

  @override
  String get trustedLocationDenied =>
      'Without the location permission Android does not tell the network\'s name, and trusted networks do not work. You can allow it in the system settings.';

  @override
  String get trustedLocationForeground =>
      'Location is allowed only while the app is open: when it is closed, a change of network may go unnoticed.';

  @override
  String trustedReadFailed(String error) {
    return 'Could not read the Wi-Fi network\'s name: $error';
  }

  @override
  String get trustedAddByName => 'Add a network by name';

  @override
  String get trustedTooLong => 'A Wi-Fi name is at most 32 bytes long';

  @override
  String get stateDirect => 'All direct';

  @override
  String get stateDirectSub =>
      'The VPN does not protect: all traffic goes direct, except the private network';

  @override
  String get stateRouteTaken => 'Traffic goes past the VPN';

  @override
  String stateRouteTakenSub(String adapter) {
    return 'Another adapter, $adapter, carries the traffic: most likely another VPN. Turn it off so traffic goes through Nearspan';
  }

  @override
  String trustedOpen(String network) {
    return '“$network” has no password: it is not trusted, and the VPN stays on.';
  }

  @override
  String get trustedLockdown =>
      'Android\'s “Block connections without VPN” is on: without the VPN the phone would have no internet, so the VPN does not pause on trusted networks. To use them, turn that setting off in the system\'s VPN settings.';

  @override
  String get groupsTitle => 'Groups of routes';

  @override
  String get groupsEdit => 'Groups of routes';

  @override
  String get groupsIntro =>
      'A group is one choice, a country say: the VPN or a rule keeps to it and moves between its routes in their order. When none of them answers, the group gives way to the next groups or waits, as you set.';

  @override
  String get groupsByCountry => 'By country';

  @override
  String get groupsByCountryHint =>
      'Makes a group for each country found in the route names; your own groups stay as they are.';

  @override
  String get groupsByCountrySaveFirst => 'Save or close your changes first';

  @override
  String get groupAdd => 'New group';

  @override
  String groupNewName(int n) {
    return 'Group $n';
  }

  @override
  String get groupName => 'Name';

  @override
  String get groupNameRequired => 'Give the group a name';

  @override
  String groupNameTooLong(int max) {
    return 'At most $max characters';
  }

  @override
  String get groupMoveUp => 'Up';

  @override
  String get groupMoveDown => 'Down';

  @override
  String get groupRemove => 'Delete the group (its routes stay)';

  @override
  String get groupWhenDownLabel => 'When none of its routes answers';

  @override
  String get groupWhenDownNext => 'Go to the next group';

  @override
  String get groupWhenDownWait => 'Wait for this group';

  @override
  String get groupWhenDownNextHint =>
      'The traffic moves to the next groups in their order and comes back once the group works again.';

  @override
  String get groupWhenDownWaitHint =>
      'The traffic waits for this group\'s routes; with the kill switch on, the internet waits too.';

  @override
  String get groupEmpty =>
      'No routes yet: add one with the menu next to a route.';

  @override
  String groupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count more routes are gone for now: they keep their places.',
      one: 'One more route is gone for now: it keeps its place.',
    );
    return '$_temp0';
  }

  @override
  String get groupsUngrouped => 'Not in a group';

  @override
  String get groupsUngroupedHint =>
      'They come after the groups, in the order of the routes card.';

  @override
  String get groupMoveRoute => 'Move to a group';

  @override
  String groupMoveTo(String name) {
    return 'To “$name”';
  }

  @override
  String get groupTakeOut => 'Take out of the group';

  @override
  String groupPickItem(String name) {
    return 'Group: $name';
  }

  @override
  String routesGroupHint(String name) {
    return 'Group: $name';
  }

  @override
  String get groupDownWaiting => 'Not answering: waiting for its routes';

  @override
  String groupDownElsewhere(String route) {
    return 'Not answering: through $route for now';
  }

  @override
  String groupRouteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count routes',
      one: '$count route',
    );
    return '$_temp0';
  }

  @override
  String get groupSelected => 'chosen';

  @override
  String get groupSelectHint =>
      'Traffic goes only through this group\'s routes';

  @override
  String get groupSelect => 'Use this group only';

  @override
  String get groupUseAll => 'All routes (auto)';

  @override
  String get groupOpen => 'Show the routes';

  @override
  String get groupClose => 'Hide the routes';

  @override
  String get reportProblem => 'Report a problem';

  @override
  String get toursSetting => 'Show guided tours';

  @override
  String get toursSettingBody => 'Tips for each section after the first setup.';

  @override
  String get stateMeshOnly => 'Private network on';

  @override
  String get stateMeshOnlySub =>
      'No VPN set up · RDP between your devices works';

  @override
  String get cancel => 'Cancel';

  @override
  String get networkOffTitle => 'Turn the private network off?';

  @override
  String get networkOffBody =>
      'Your devices will not reach this PC and open RDP sessions will drop.';

  @override
  String get networkOffBodyMobile =>
      'Your network\'s devices will be out of reach and open RDP sessions will drop.';

  @override
  String get networkOffConfirm => 'Turn network off';

  @override
  String networkSwitchTitle(String network) {
    return 'Switch to $network?';
  }

  @override
  String networkSwitchBody(String from) {
    return 'This device leaves $from: its devices will be out of reach and open RDP sessions will drop.';
  }

  @override
  String networkSwitchTo(String network) {
    return 'Switch to $network';
  }

  @override
  String get networkCurrentMark => 'current';

  @override
  String networkStatusUp(String network) {
    return 'Current: $network · up';
  }

  @override
  String networkStatusConnecting(String network) {
    return 'Current: $network · connecting…';
  }

  @override
  String networkStatusSignIn(String network) {
    return 'Current: $network · sign-in needed';
  }

  @override
  String get networkStatusNone => 'No private network now';

  @override
  String get rdpTurnOffTitle => 'Turn off access to this PC?';

  @override
  String get rdpTurnOffBody =>
      'Your devices will no longer reach this PC over RDP, and open sessions may drop.';

  @override
  String rdpNotReadyTitle(String name) {
    return '$name does not accept connections';
  }

  @override
  String get rdpNotReadyBody =>
      'On that PC open Nearspan → Devices → “Allow connections to this PC”.';

  @override
  String get rdpConnectAnyway => 'Connect anyway';

  @override
  String get pathNoReply => 'No reply';

  @override
  String get devicesEmpty =>
      'No other devices yet. Install Nearspan on another device and add it with a connection key.';

  @override
  String get devicesEmptyOwn =>
      'No other devices yet. Install Nearspan or Tailscale on another device and sign in to the same network.';

  @override
  String devicesNoMatch(String query) {
    return 'Nothing matches “$query”';
  }

  @override
  String get searchClear => 'Clear search';

  @override
  String get rdpOnIncomplete => 'On, but not fully set up';

  @override
  String rdpChecksPassed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'All $count checks passed',
      one: 'The check passed',
    );
    return '$_temp0';
  }

  @override
  String get detailsShow => 'Details';

  @override
  String get detailsHide => 'Hide details';

  @override
  String get meshAlwaysBodyMobile =>
      'Your network\'s devices stay reachable with the VPN off';

  @override
  String get meshStoppedMobile =>
      'The private network is off: your network\'s devices are out of reach.';

  @override
  String get meshTurnOn => 'Turn the private network on';

  @override
  String get connectVpn => 'Connect VPN';

  @override
  String get folderExists => 'A folder with this name already exists';

  @override
  String get folderEmpty => 'Empty';

  @override
  String get folderActions => 'Folder actions';

  @override
  String get folderDeleted => 'Folder deleted';

  @override
  String get undo => 'Undo';

  @override
  String get folderCreate => 'Create folder';

  @override
  String get rdpUnsupportedTitle => 'Connections to this PC';

  @override
  String get copyAddress => 'Copy address';

  @override
  String get rdpAddressCopied => 'Address copied: add it in Windows App';

  @override
  String get rdpPhoneStepsShort =>
      'The address will be copied. In Windows App tap “+” → “Add PC” and paste it. Only once: the PC then stays in the list.';

  @override
  String get rdpPhoneInstall => 'Install Windows App, then tap Connect again';

  @override
  String get stateUnknown => 'State unknown';

  @override
  String get stateUnknownSub => 'No contact with the Nearspan service';

  @override
  String get stateBlocking => 'Internet held';

  @override
  String get stateHeld => 'Internet held by the kill switch';

  @override
  String get stateTrustedPaused => 'Paused';

  @override
  String get killSwitchNotOn =>
      'The kill switch is not on: if the VPN drops, traffic goes direct';

  @override
  String get statTitle => 'Traffic in the last 24 hours';

  @override
  String statAsOf(String time) {
    return 'as of $time';
  }

  @override
  String get quickAddHintPhone => 'Domain, link or IP';

  @override
  String get groupUse => 'Use';

  @override
  String get groupNotAnswering => 'not answering';

  @override
  String get routesOrder => 'Order:';

  @override
  String get routesDragOff => 'drag is off';

  @override
  String speedTestedAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'tested $count min ago',
      zero: 'tested just now',
    );
    return '$_temp0';
  }

  @override
  String latencyTested(int ms) {
    return 'test: $ms ms';
  }

  @override
  String get speedFailedGeneric =>
      'Could not test the routes: the service did not answer';

  @override
  String updateBanner(String version) {
    return 'Nearspan $version is ready to install · the VPN drops for a few seconds';
  }

  @override
  String get updateInstallButton => 'Install update';

  @override
  String get groupsTitleShort => 'Groups';

  @override
  String get routesActions => 'Route actions';

  @override
  String get routeMoveUp => 'Move up';

  @override
  String get routeMoveDown => 'Move down';

  @override
  String get smartFieldHintAndroid =>
      'A link, domain, IP or app package (com.example.app)';

  @override
  String detectedNothingAndroid(String section) {
    return 'This doesn\'t look like a site, IP or app. Examples: youtube.com, 10.0.0.0/8, com.example.app. An app is easier to pick from the list in “$section”';
  }

  @override
  String get smartFieldHintNoApps => 'A link, domain or IP';

  @override
  String get detectedNothingNoApps =>
      'This doesn\'t look like a site or IP. Examples: youtube.com, 10.0.0.0/8';

  @override
  String get quickAddTitleNoApps => 'Send a site direct';

  @override
  String detectedSkippedNamed(int count, String list) {
    return 'not recognised: $count ($list)';
  }

  @override
  String ruleAddedWhere(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'direct': 'direct',
      'proxy': 'via VPN',
      'block': 'blocked',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String ruleAddedWhereVia(String route) {
    return 'via VPN ($route)';
  }

  @override
  String ruleAddedOne(String value, String where) {
    return 'Added $value — $where';
  }

  @override
  String rulesAddedCount(int count, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Added $count rules — $where',
      one: 'Added $count rule — $where',
    );
    return '$_temp0';
  }

  @override
  String rulesLeftInField(String list) {
    return 'Not recognised, left in the field: $list';
  }

  @override
  String exceptionsModeOff(String mode) {
    return 'Mode is “$mode”: exceptions and sets are not in effect';
  }

  @override
  String exceptionsModeBack(String mode) {
    return 'Switch to $mode';
  }

  @override
  String get ruleRemoved => 'Rule removed';

  @override
  String get ruleRemovedUndo => 'Undo';

  @override
  String get ruleRouteGone => 'route removed';

  @override
  String get setsOrderNote =>
      'Your rules win over sets; your sets win over the relay\'s';

  @override
  String get setsMine => 'My sets';

  @override
  String get setsFromRelay => 'From the relay';

  @override
  String get setCopyShort => 'Copy to mine';

  @override
  String setExportDoneIn(int count, String folder) {
    return 'Files saved: $count. Folder: $folder';
  }

  @override
  String setImportAddedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Imported $count sets.',
      one: 'Imported $count set.',
    );
    return '$_temp0';
  }

  @override
  String setImportReplacedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Replaced $count sets.',
      one: 'Replaced $count set.',
    );
    return '$_temp0';
  }

  @override
  String setImportSkippedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Skipped $count files.',
      one: 'Skipped $count file.',
    );
    return '$_temp0';
  }

  @override
  String get setCreate => 'Create set';

  @override
  String setBadLinesAt(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Lines $lines: not a domain, IP address or app',
      one: 'Line $lines: not a domain, IP address or app',
    );
    return '$_temp0';
  }

  @override
  String setBareWord(String line, String word, String zone) {
    return 'Line $line: “$word” is not a site or an app. A program: $word.exe; an Android app: com.example.app; a whole zone: .$zone';
  }

  @override
  String setGoToLine(String line) {
    return 'Go to line $line';
  }

  @override
  String appBypassFromSet(String name) {
    return 'from set “$name”';
  }

  @override
  String appBypassReplaceTitle(String app) {
    return 'Replace the rule for $app?';
  }

  @override
  String appBypassReplaceBody(String action) {
    return 'It now has the rule “$action”. The app will leave the VPN, and this rule will be replaced.';
  }

  @override
  String get appBypassReplace => 'Replace';

  @override
  String get trustedMore =>
      'Anyone who knows the password can set up a copy of the network. On other networks the VPN comes back by itself. A press of the button holds until the network changes.';

  @override
  String trustedHerePaused(String network) {
    return '$network · VPN paused';
  }

  @override
  String get trustedDuplicate => 'This network is already in the list';

  @override
  String trustedRemove(String network) {
    return 'Remove $network';
  }

  @override
  String setBadLinesList(String several, String lines) {
    String _temp0 = intl.Intl.selectLogic(several, {
      'yes': 'Lines $lines: not a domain, IP address or app',
      'other': 'Line $lines: not a domain, IP address or app',
    });
    return '$_temp0';
  }

  @override
  String get notifyAllow => 'Allow notifications';

  @override
  String get notifyNoThanks => 'No thanks';

  @override
  String get notifyAskLater => 'You can turn it on later in Settings.';

  @override
  String get notifySetting => 'Notification while the VPN is on';

  @override
  String get notifySettingBody =>
      'Shows that protection is working. The VPN works the same without it.';

  @override
  String get tourDoneBodyConnected =>
      'The VPN is on: the same button turns it off.';

  @override
  String get livePaused => 'Paused: VPN is off';

  @override
  String get liveNoService => 'Paused: the service is not answering';

  @override
  String ruleNowDirect(String value) {
    return '$value now goes direct';
  }

  @override
  String ruleNowVpn(String value) {
    return '$value now goes through the VPN';
  }

  @override
  String ruleExplain(String what, String way) {
    return 'Exception: $what → $way';
  }

  @override
  String ruleExplainSet(String what, String way) {
    return 'Rule set $what → $way';
  }

  @override
  String get ruleExplainMesh => 'Private network address → between devices';

  @override
  String get ruleExplainLocal => 'Local address → direct';

  @override
  String get ruleWayDirect => 'direct';

  @override
  String get ruleWayVpn => 'through the VPN';

  @override
  String ruleWayRoute(String route) {
    return 'through $route';
  }

  @override
  String get ruleWayBlock => 'blocked';

  @override
  String get whyRuleRaw => 'Matched rule:';

  @override
  String get activityClosed => 'closed';

  @override
  String routeRemoveTitle(String name) {
    return 'Remove the route “$name”?';
  }

  @override
  String get routeRemoveBody =>
      'Its link and password can\'t be recovered; you would have to add it again.';

  @override
  String get routeRemove => 'Remove route';

  @override
  String subscriptionRemoveTitle(String host) {
    return 'Remove the subscription $host?';
  }

  @override
  String subscriptionRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Its $count routes go too.',
      one: 'Its route goes too.',
      zero: 'It has no routes now.',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionRemove => 'Remove subscription';

  @override
  String get moreActions => 'More actions';

  @override
  String get autoConnectBodyMobile =>
      'Nearspan connects on its own after the phone restarts and after failures';

  @override
  String get killSwitchBodyMobile =>
      'If every route is down, the internet stays closed until the VPN is back. When off, traffic goes direct and unprotected meanwhile.';

  @override
  String get aboutPrivacy => 'Privacy';

  @override
  String get aboutLegal => 'Legal information';

  @override
  String get privacyPolicyLink => 'Privacy policy';

  @override
  String updateInstalledLine(String version) {
    return 'You have $version';
  }

  @override
  String updateCheckedAt(String time) {
    return 'checked at $time';
  }

  @override
  String updateCheckedOn(String date) {
    return 'checked on $date';
  }

  @override
  String get updateNotesMore => 'Read more';

  @override
  String get updateNotesLess => 'Show less';

  @override
  String get agentsAccess => 'Agent access';

  @override
  String get agentsReadOnly => 'Agents only look';

  @override
  String get agentsMayChange => 'Agents can change settings';

  @override
  String get agentsChoiceNote =>
      'Agents added earlier keep their access: add them again to change it.';

  @override
  String get agentsClient => 'Client';

  @override
  String get agentsAnyClient => 'Any client';

  @override
  String get agentsCommandHint =>
      'Every MCP client can start the server with this command (stdio).';

  @override
  String get agentsJsonHint =>
      'Or paste this into the client\'s MCP config: most accept this format.';

  @override
  String agentsCursorHint(String file) {
    return 'Paste this into $file.';
  }

  @override
  String agentsVsCodeHint(String file, String command) {
    return 'Paste this into a project\'s $file, or into the user config via $command.';
  }

  @override
  String get debugLogTitle => 'Debug log';

  @override
  String get debugLogOpen => 'Open the debug log';

  @override
  String get debugLogBody =>
      'A detailed record of the Nearspan service, for troubleshooting. It includes addresses, routes and device names, so share it only with people you trust. Sent with feedback, it is cleaned first.';

  @override
  String get logUnavailable =>
      'The Nearspan service isn\'t answering, so the log is unavailable. Restart the app or the computer.';

  @override
  String get logUnavailableMobile =>
      'The Nearspan service isn\'t answering, so the log is unavailable. Restart the app or the phone.';

  @override
  String get refresh => 'Refresh';

  @override
  String get feedbackLogUnavailable =>
      'The log is unavailable: the Nearspan service isn\'t answering.';

  @override
  String get feedbackMessageLabel => 'Message';

  @override
  String get feedbackSendHint => 'Write a message';

  @override
  String get customRoutesFormatsTitle => 'What can I paste?';

  @override
  String get customRoutesFormats =>
      '• VLESS, Hysteria, Trojan, VMess, TUIC and SS links\n• an Amnezia key (vpn://)\n• a WireGuard or AmneziaWG config\n• a sing-box, Hiddify, Xray or Clash config\n• a subscription URL\n• a proxy you bought: a socks5:// or http:// link, a line like host:port:login:password, or the “Add proxy” button';

  @override
  String get routeSetsTitle => 'Site sets through this route';

  @override
  String relayDeviceLine(String name, String server) {
    return 'This device: $name · relay $server';
  }

  @override
  String relayDeviceId(String id) {
    return 'Device ID: $id';
  }

  @override
  String shareSubscriptionFailing(String error) {
    return 'The subscription isn\'t updating right now ($error). The link may no longer work.';
  }

  @override
  String get homeOpenDevices => 'Open devices';

  @override
  String get errAdminRequired =>
      'Only an administrator of this computer can do this. Sign in as an administrator and try again.';

  @override
  String deviceMovedTo(String device, String folder) {
    return '$device moved to $folder';
  }

  @override
  String deviceMovedOut(String device) {
    return '$device is in no folder now';
  }

  @override
  String get folderDropOut => 'Drop here to take the device out of its folder';

  @override
  String crashTitle(String product) {
    return '$product closed because of an error';
  }

  @override
  String get crashBody =>
      'A report helps fix it. You can see what is in it before sending.';

  @override
  String get crashShow => 'Show the report';

  @override
  String get crashSend => 'Send the report';

  @override
  String get crashSkip => 'Do not send';

  @override
  String get crashReportsLabel => 'Crash reports';

  @override
  String get crashAsk => 'Ask before sending';

  @override
  String get crashAlways => 'Always send';

  @override
  String get crashNever => 'Never send';

  @override
  String crashReportSent(String id) {
    return 'Report sent. Number: $id.';
  }

  @override
  String get crashReportFailed =>
      'The report could not be sent. It is kept: the app offers it again at the next start.';

  @override
  String get crashReportsBody =>
      'If Nearspan closes because of an error, the app offers to send a report at the next start. Names and addresses are taken out of its log.';

  @override
  String get crashReportView => 'Crash report';

  @override
  String get dataTitle => 'Your data';

  @override
  String get dataBody =>
      'A copy of everything Nearspan keeps on this device, in a JSON file: routes with their links, subscriptions, rule sets, settings and crash reports. Deleting erases all of it, as on a fresh install.';

  @override
  String get dataExport => 'Save a copy';

  @override
  String get dataErase => 'Delete my data';

  @override
  String get dataEraseTitle => 'Delete your data?';

  @override
  String get dataEraseBody =>
      'The VPN turns off, this device leaves the relay, and your routes, subscriptions, rule sets, folders, trusted networks, settings, logs and crash reports are deleted. This cannot be undone. If you may need a copy, save it first.';

  @override
  String get dataEraseConfirm => 'Delete';

  @override
  String dataSaved(String path) {
    return 'Copy saved: $path';
  }

  @override
  String get dataSavedHere => 'Copy saved';

  @override
  String dataSaveFailed(String reason) {
    return 'The file could not be saved: $reason';
  }

  @override
  String get dataErased => 'Your data is deleted';

  @override
  String get devicesSort => 'Sort';

  @override
  String get devicesSortName => 'By name';

  @override
  String get devicesSortOnline => 'Online first';

  @override
  String get devicesSortOs => 'By system';

  @override
  String get filterOnline => 'Online';

  @override
  String get devicesFavorites => 'Favourites';

  @override
  String get devicesAll => 'All devices';

  @override
  String get favoriteAdd => 'Add to Favourites';

  @override
  String get favoriteRemove => 'Remove from Favourites';

  @override
  String get deviceActions => 'Device actions';

  @override
  String get deviceEdit => 'Name and note';

  @override
  String deviceEditBody(String device) {
    return 'Your name and note are seen on this device only. Network name: $device.';
  }

  @override
  String get deviceLabel => 'Your name for it';

  @override
  String get deviceNote => 'Note';

  @override
  String get deviceGroups => 'Groups';

  @override
  String deviceGroupsFor(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Groups of $count devices',
      one: 'Groups of $count device',
    );
    return '$_temp0';
  }

  @override
  String get deviceGroupNew => 'New group';

  @override
  String get deviceGroupExists => 'A group with this name already exists';

  @override
  String get deviceGroupsManage => 'Edit groups';

  @override
  String get deviceGroupsCreate => 'Create a group';

  @override
  String get deviceGroupsTitle => 'Device groups';

  @override
  String get deviceGroupsBody =>
      'A group is a label: one device may be in several. Choose a group above the list to see only its devices.';

  @override
  String get deviceGroupsEmpty =>
      'No groups yet. A group is a label: one device may be in several, such as Office and Servers.';

  @override
  String get deviceGroupName => 'Group name';

  @override
  String get deviceGroupRename => 'Rename group';

  @override
  String get deviceGroupDelete => 'Delete group';

  @override
  String deviceGroupDeleted(String group) {
    return 'Group $group deleted';
  }

  @override
  String deviceGroupSize(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count devices',
      one: '$count device',
    );
    return '$_temp0';
  }

  @override
  String get copyName => 'Copy network name';

  @override
  String get nameCopied => 'Name copied';

  @override
  String get addressCopied => 'Address copied';

  @override
  String get deviceSelect => 'Select';

  @override
  String get deviceUnselect => 'Deselect';

  @override
  String selectedCount(int count) {
    return '$count selected';
  }

  @override
  String get selectAll => 'Select all';

  @override
  String get selectionClear => 'Clear selection';

  @override
  String devicesMovedTo(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count devices moved to $folder',
      one: '$count device moved to $folder',
    );
    return '$_temp0';
  }

  @override
  String devicesMovedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count devices are in no folder now',
      one: '$count device is in no folder now',
    );
    return '$_temp0';
  }

  @override
  String get devicesNoFilterMatch => 'No device matches these filters';

  @override
  String get filtersReset => 'Reset filters';

  @override
  String get folderEmptyHint =>
      'Drag a device here, or choose “Move to folder” in its menu';

  @override
  String moveDevicesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Move $count devices',
      one: 'Move $count device',
    );
    return '$_temp0';
  }

  @override
  String get statePinnedDown => 'The pinned route does not answer';

  @override
  String statePinnedDownSub(String route) {
    return '$route is pinned, so nothing gets through the VPN. Go back to auto to use another route.';
  }

  @override
  String get vpnStartFailed => 'The VPN did not start.';

  @override
  String get errCoreTimeout =>
      'The Nearspan service did not answer in time. Try again.';

  @override
  String get errCoreLost =>
      'The connection to the Nearspan service was lost. Try again.';

  @override
  String get errServerModeRequired =>
      'This key is for servers. Make an ordinary connection key for this device in the relay\'s panel.';

  @override
  String get errServerKeySpent =>
      'The server key has expired, was revoked or is used up. Make a new one in the relay\'s panel.';

  @override
  String get errMeshRulesExternal =>
      'This relay takes no servers yet: its panel does not manage the access rules of the private network.';

  @override
  String get errServerNameShared =>
      'Another user of the relay has the same name in the private network. The administrator has to rename one of them.';

  @override
  String get errServerMode =>
      'Nearspan runs in server mode on this computer: the VPN and its routes are not used here.';

  @override
  String get errMachineCopied =>
      'This computer is a copy of another one. Add it to the relay again with a key of its own.';

  @override
  String get consentLater => 'Continue and ask me later';

  @override
  String get enrollWaiting =>
      'Connecting. This can take up to a minute and a half.';

  @override
  String get reasonNoConnection => 'no connection to the server';

  @override
  String reasonServerCode(String code) {
    return 'the server answered with error $code';
  }

  @override
  String get retry => 'Try again';

  @override
  String setSavedNoRoute(String error) {
    return 'The set is saved, but its route is not set. $error';
  }

  @override
  String get appsReadFailed => 'Could not read the list of apps.';

  @override
  String get activityFilterEmpty => 'No connections for this filter.';

  @override
  String get activityShowAll => 'Show all';

  @override
  String activityNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new entries',
      one: '$count new entry',
    );
    return '$_temp0';
  }

  @override
  String activityCut(int count) {
    return 'The latest $count entries are shown';
  }

  @override
  String activityAppsCut(int count) {
    return 'The $count apps with the most traffic are shown';
  }

  @override
  String keyValidUntil(String time) {
    return 'Valid until $time';
  }

  @override
  String get keyExpired =>
      'This key has expired. Close the window and make a new one.';

  @override
  String get ruleGroupGone => 'group removed';
}
