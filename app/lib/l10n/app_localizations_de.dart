// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for German (`de`).
class AppLocalizationsDe extends AppLocalizations {
  AppLocalizationsDe([String locale = 'de']) : super(locale);

  @override
  String get appTitle => 'Nearspan';

  @override
  String get navHome => 'Start';

  @override
  String get navDevices => 'Geräte';

  @override
  String get navExceptions => 'Ausnahmen';

  @override
  String get navActivity => 'Aktivität';

  @override
  String get navSettings => 'Einstellungen';

  @override
  String get stateProtected => 'Geschützt';

  @override
  String statePrimarySub(String route) {
    return 'Hauptroute · $route';
  }

  @override
  String get stateReserve => 'Geschützt · Reserve';

  @override
  String stateReserveSub(String route, int minutes) {
    return '$route · Hauptroute seit $minutes Min. gestört – Prüfung';
  }

  @override
  String get stateReconnecting => 'Neu verbinden…';

  @override
  String stateReconnectingSub(int attempt, int seconds) {
    return 'Versuch $attempt · nächster in $seconds s';
  }

  @override
  String get stateStarting => 'Verbindung wird hergestellt…';

  @override
  String get stateStartingSub => 'Routen werden geprüft';

  @override
  String get stateStartingNow => 'VPN wird gestartet';

  @override
  String get statePinned => 'Geschützt · manuell';

  @override
  String statePinnedSub(String route) {
    return 'Route $route ist fixiert';
  }

  @override
  String get stateOff => 'Getrennt';

  @override
  String get stateOffSub => 'Zum Verbinden tippen';

  @override
  String get connect => 'Verbinden';

  @override
  String get disconnect => 'Trennen';

  @override
  String get routesTitle => 'Routen';

  @override
  String get routesAuto => 'Auto · nach Priorität';

  @override
  String get routesPinnedHint => 'Manuell fixiert';

  @override
  String get routeActive => 'aktiv';

  @override
  String get routeReady => 'bereit';

  @override
  String get routeDown => 'ausgefallen';

  @override
  String get routeChecking => 'wird geprüft';

  @override
  String get routeIdle => 'inaktiv';

  @override
  String get routePin => 'Fixieren';

  @override
  String get routeUnpin => 'Zurück zu Auto';

  @override
  String get routeSwitchHint => 'Zu dieser Route wechseln';

  @override
  String latencyMs(int ms) {
    return '$ms ms';
  }

  @override
  String get statVpn => 'Über VPN';

  @override
  String get statDirect => 'Direkt';

  @override
  String get statMesh => 'Zwischen Geräten';

  @override
  String get statWindow => 'in den letzten 24 Stunden';

  @override
  String get quickAddTitle => 'Website oder App direkt leiten';

  @override
  String get quickAddHint => 'Domain, Link, IP oder App (.exe)';

  @override
  String get add => 'Hinzufügen';

  @override
  String ruleAdded(String value, String action) {
    return 'Erledigt: $value → $action';
  }

  @override
  String get recentEvents => 'Letzte Ereignisse';

  @override
  String get openActivity => 'Aktivität öffnen';

  @override
  String get noEvents => 'Bisher alles ruhig';

  @override
  String eventSwitched(String from, String to) {
    return '$from → $to';
  }

  @override
  String get eventAllDown => 'Keine Route antwortet – wird neu verbunden';

  @override
  String get eventRefresh => 'Einstellungen werden vom Server aktualisiert';

  @override
  String get eventNetwork => 'Netzwerk gewechselt – Routen werden neu geprüft';

  @override
  String get coreNotRunningTitle => 'Der Nearspan-Dienst läuft nicht';

  @override
  String get coreNotRunningBody =>
      'Die App erreicht den Client-Kern nicht. Starten Sie den Nearspan-Dienst und warten Sie ein paar Sekunden.';

  @override
  String get exceptionsSubtitle =>
      'Was am VPN vorbeigeht. Alles andere ist automatisch geschützt.';

  @override
  String get smartFieldLabel => 'Ausnahme hinzufügen';

  @override
  String get smartFieldHint => 'Link, Domain, IP oder App-Namen einfügen';

  @override
  String get detectedEmpty =>
      'Der Typ wird automatisch erkannt: Website, IP oder App';

  @override
  String detectedSite(String value) {
    return 'Website $value mit allen Subdomains';
  }

  @override
  String detectedIp(String value) {
    return 'IP-Adresse oder Subnetz $value';
  }

  @override
  String detectedApp(String value) {
    return 'App $value';
  }

  @override
  String get detectedNothing => 'Das sieht nicht nach Website, IP oder App aus';

  @override
  String get actionDirect => 'Direkt';

  @override
  String get actionProxy => 'Über VPN';

  @override
  String get actionBlock => 'Blockieren';

  @override
  String get presetsTitle => 'Sets';

  @override
  String get appBypassTitle => 'Apps außerhalb des VPN';

  @override
  String get appBypassBody =>
      'Manche Apps verweigern den Dienst, wenn sie ein VPN bemerken. Die Apps, die Sie hier wählen, nutzen das normale Netz und merken nichts vom VPN.';

  @override
  String get appBypassPick => 'Apps wählen';

  @override
  String get appBypassSearch => 'App suchen';

  @override
  String presetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Adressen',
      one: '$count Adresse',
    );
    return '$_temp0';
  }

  @override
  String get setsEmpty =>
      'Ein Set ist eine Liste von Websites, Adressen und Apps mit einer Aktion: direkt, über das VPN oder blockiert. Noch gibt es keine: Erstellen Sie eins oder importieren Sie Set-Dateien.';

  @override
  String get setNew => 'Neues Set';

  @override
  String get setImport => 'Importieren';

  @override
  String get setImportFiles => 'Dateien importieren';

  @override
  String get setExport => 'Exportieren';

  @override
  String get setFromRelay => 'Vom Relay';

  @override
  String get setMine => 'Mein Set';

  @override
  String get setCopy => 'In meine Sets kopieren';

  @override
  String get setEditTitle => 'Set bearbeiten';

  @override
  String get setDelete => 'Set löschen';

  @override
  String setDeleteTitle(String name) {
    return 'Set $name löschen?';
  }

  @override
  String get setDeleteBody =>
      'Seine Websites und Adressen nehmen wieder den üblichen Weg. Das lässt sich nicht rückgängig machen: Exportieren Sie das Set vorher, um eine Kopie zu behalten.';

  @override
  String get delete => 'Löschen';

  @override
  String get setName => 'Name';

  @override
  String get setAction => 'Aktion';

  @override
  String get setEntries => 'Websites, Adressen und Apps';

  @override
  String get setEntriesHint => 'Eine Domain, IP-Adresse oder App pro Zeile';

  @override
  String setCount(int count) {
    return 'Einträge: $count';
  }

  @override
  String setBadLines(String lines) {
    return 'Keine Domain, IP-Adresse oder App, Zeilen: $lines';
  }

  @override
  String get setNameRequired => 'Geben Sie einen Namen ein';

  @override
  String setNameTooLong(int max) {
    return 'Höchstens $max Zeichen';
  }

  @override
  String get setEmptyEntries =>
      'Fügen Sie mindestens eine Domain, IP-Adresse oder App hinzu';

  @override
  String setTooMany(int max) {
    return 'Ein Set fasst höchstens $max Einträge';
  }

  @override
  String errSetLimit(int max) {
    return 'Sie haben bereits die Höchstzahl an Sets: $max';
  }

  @override
  String errSetTotal(int max) {
    return 'Alle Sets zusammen fassen höchstens $max Einträge';
  }

  @override
  String errSetEntry(String entry) {
    return 'Keine Domain, IP-Adresse oder App: $entry';
  }

  @override
  String get errSetNotFound => 'Dieses Set gibt es nicht mehr';

  @override
  String get errSetRelayGone => 'Das Relay hat dieses Set nicht mehr';

  @override
  String get errSetSchema => 'Keine Nearspan-Set-Datei';

  @override
  String get errSetId => 'Die Set-ID in der Datei ist ungültig';

  @override
  String get errSetDuplicate => 'Eine andere Datei enthält dasselbe Set';

  @override
  String get errSetAction => 'Unbekannte Aktion';

  @override
  String get errSetName => 'Der Name muss 1 bis 80 Zeichen lang sein';

  @override
  String get errSetFileTooLarge => 'Die Datei ist größer als 2 MB';

  @override
  String get errSetFileUnreadable => 'Die Datei lässt sich nicht lesen';

  @override
  String get errSetFileJson => 'Die Datei ist beschädigt oder kein Set';

  @override
  String get setImportConfirmTitle => 'Sets ersetzen?';

  @override
  String get setImportConfirmBody =>
      'Diese Sets gibt es auf diesem Gerät schon. Die Dateien ersetzen sie:';

  @override
  String get setImportReplace => 'Ersetzen';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return 'Hinzugefügt: $added. Aktualisiert: $updated. Übersprungen: $skipped.';
  }

  @override
  String get setImportNone => 'Keine Set-Dateien gefunden';

  @override
  String setExportDone(int count) {
    return 'Dateien geschrieben: $count';
  }

  @override
  String get setExportUnavailable =>
      'Export ist auf diesem Gerät noch nicht verfügbar';

  @override
  String setCopied(String name) {
    return 'In Ihre Sets kopiert: $name';
  }

  @override
  String get routeSetBody => 'Websites dieses Sets laufen über diese Route.';

  @override
  String get yourRules => 'Ihre Regeln';

  @override
  String get noRules => 'Noch keine eigenen Regeln';

  @override
  String removeRule(String value) {
    return 'Regel $value entfernen';
  }

  @override
  String get kindSite => 'Website';

  @override
  String get kindIp => 'IP';

  @override
  String get kindApp => 'App';

  @override
  String get activitySubtitle =>
      'Welche App wohin geht, auf welchem Weg und warum';

  @override
  String get live => 'Live-Aktualisierung';

  @override
  String get filterAll => 'Alle';

  @override
  String get viewConnections => 'Verbindungen';

  @override
  String get viewApps => 'Nach App';

  @override
  String get pathDirect => 'Direkt';

  @override
  String get pathMesh => 'Zwischen Geräten';

  @override
  String pathVpn(String route) {
    return 'VPN · $route';
  }

  @override
  String get whyDefault =>
      'Standardregel: Alles, was nicht unter Ausnahmen steht, geht über das VPN';

  @override
  String whyRule(String rule) {
    return 'Passende Regel: $rule';
  }

  @override
  String get inProgress => 'läuft';

  @override
  String get unknownApp => 'System';

  @override
  String get noConnections => 'Noch keine Verbindungen';

  @override
  String sendDirect(String dest) {
    return '$dest direkt leiten';
  }

  @override
  String sendVpn(String dest) {
    return '$dest über VPN leiten';
  }

  @override
  String get privacyNote =>
      'Das Protokoll bleibt nur auf diesem Gerät, 24 Stunden lang.';

  @override
  String get devicesSubtitle => 'Ihr privates Netzwerk';

  @override
  String thisDevice(String name) {
    return 'Dieser Computer · $name';
  }

  @override
  String get allowRdp => 'Verbindungen zu diesem PC erlauben';

  @override
  String get allowRdpBody =>
      'Über RDP, nur von Ihren Geräten. Der Port bleibt für das Internet und das lokale Netzwerk geschlossen.';

  @override
  String get settingsLanguage => 'Sprache';

  @override
  String get languageSystem => 'Wie im System';

  @override
  String get settingsAppearance => 'Darstellung';

  @override
  String get themeModeLabel => 'Design';

  @override
  String get themeSystem => 'Wie im System';

  @override
  String get themeDark => 'Dunkel';

  @override
  String get themeLight => 'Hell';

  @override
  String get paletteLabel => 'Palette';

  @override
  String get killSwitch => 'Kill Switch';

  @override
  String get killSwitchBody =>
      'Fallen alle VPN-Routen aus, bleibt das Internet gesperrt, bis das VPN zurück ist. Aus – der Datenverkehr läuft so lange direkt. Lokales Netzwerk und RDP funktionieren immer';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get welcomeTitle => 'Willkommen';

  @override
  String get welcomeBody =>
      'Die Sprache folgt Ihrem System. Sie können sie jederzeit ändern.';

  @override
  String get next => 'Weiter';

  @override
  String get back => 'Zurück';

  @override
  String get enrollTitle => 'Dieses Gerät verbinden';

  @override
  String get enrollBody =>
      'Geben Sie die Serveradresse Ihres Relays und einen Verbindungsschlüssel ein. Beides bekommen Sie im Panel des Relays oder auf jedem Ihrer Geräte mit Nearspan: Geräte → Gerät hinzufügen. Ein Link mit beidem füllt beide Felder auf einmal aus.';

  @override
  String get enrollButton => 'Gerät verbinden';

  @override
  String get doneTitle => 'Alles bereit';

  @override
  String get doneBody =>
      'Das Gerät ist hinzugefügt. Routen werden automatisch eingerichtet.';

  @override
  String get startUsing => 'Verbinden';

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
    return '$online von $total online';
  }

  @override
  String get meshStopped => 'Verbinden Sie sich, um Ihre Geräte zu sehen';

  @override
  String get deviceOnline => 'online';

  @override
  String get deviceOffline => 'offline';

  @override
  String get deviceThis => 'dieser PC';

  @override
  String pathDirectMs(int ms) {
    return 'Direkt · $ms ms';
  }

  @override
  String pathRelayMs(String relay, int ms) {
    return 'Über Relay $relay · $ms ms';
  }

  @override
  String pathFailed(String error) {
    return 'Keine Verbindung: $error';
  }

  @override
  String get checkPath => 'Verbindung prüfen';

  @override
  String get connectRdp => 'Verbinden';

  @override
  String get rdpOn => 'An · der Port ist nur für Ihre Geräte offen';

  @override
  String rdpPeerSignIn(String user) {
    return 'Melden Sie sich als $user mit dem Passwort dieses Windows-Kontos an (eine PIN funktioniert nicht)';
  }

  @override
  String get rdpPeerSignInUnknown =>
      'Melden Sie sich mit dem Windows-Konto dieses Computers und seinem Passwort an (eine PIN funktioniert nicht)';

  @override
  String get rdpPeerNotReady =>
      'Dieser Computer nimmt keine Verbindungen an. Öffnen Sie dort Nearspan → Geräte → Verbindungen erlauben. Drücken Sie erneut auf Verbinden, um es trotzdem zu versuchen.';

  @override
  String rdpPeerNoPassword(String user) {
    return 'Das Konto $user hat kein Passwort: Windows lässt damit keine Remote-Anmeldung zu. Legen Sie auf diesem Computer ein Passwort fest.';
  }

  @override
  String get rdpNoPassword =>
      'Ihr Windows-Konto hat kein Passwort: Damit ist keine Remote-Anmeldung möglich. Legen Sie in den Windows-Einstellungen ein Passwort fest.';

  @override
  String get rdpOff => 'Aus · niemand kann sich mit diesem PC verbinden';

  @override
  String rdpUnsupported(String edition) {
    return 'Windows $edition kann keine eingehenden RDP-Verbindungen annehmen. Von diesem PC aus können Sie sich trotzdem mit anderen verbinden.';
  }

  @override
  String get rdpBuiltinOpen =>
      'Die integrierten Windows-Regeln lassen RDP von jeder Adresse zu, nicht nur von Ihren Geräten.';

  @override
  String get rdpCloseBuiltin => 'Nur Mesh erlauben';

  @override
  String get rdpSignInHint =>
      'Melden Sie sich mit dem Passwort Ihres Windows-Kontos an: Eine PIN funktioniert bei RDP nicht.';

  @override
  String get enrollCodeLabel => 'Verbindungsschlüssel';

  @override
  String get enrollServerLabel => 'Serveradresse';

  @override
  String get enrollServerRequired => 'Geben Sie die Serveradresse ein';

  @override
  String get enrollKeyRequired => 'Geben Sie den Verbindungsschlüssel ein';

  @override
  String get errInvalidCode =>
      'Der Verbindungsschlüssel ist falsch oder abgelaufen – fordern Sie einen neuen an';

  @override
  String errKeyNotOnServer(String server) {
    return 'Der Verbindungsschlüssel hat auf $server nicht funktioniert: Er ist falsch, abgelaufen oder von einem anderen Server ausgestellt. Prüfen Sie Adresse und Schlüssel oder fordern Sie einen neuen Schlüssel an.';
  }

  @override
  String errServerUnreachable(String server) {
    return '$server ist nicht erreichbar. Prüfen Sie die Adresse und die Internetverbindung und versuchen Sie es erneut.';
  }

  @override
  String get errInvalidServer =>
      'Das ist keine Serveradresse. Geben Sie einen Domainnamen oder eine IP-Adresse ein, zum Beispiel relay.example.com.';

  @override
  String get errInvalidLink =>
      'Der Link enthält eine ungültige Adresse. Kopieren Sie den Link erneut oder geben Sie Serveradresse und Schlüssel ein.';

  @override
  String get linkEnrolledTitle => 'Dieses Gerät ist bereits hinzugefügt';

  @override
  String linkEnrolledBody(String server) {
    return 'Es ist mit dem Relay $server verbunden, daher wurde der Link nicht verwendet und nichts geändert. Um dieses Gerät zu einem anderen Relay umzuziehen, drücken Sie zuerst in den Einstellungen auf „Relay verlassen“ und öffnen Sie dann den Link erneut.';
  }

  @override
  String get linkUnreadable =>
      'Mit diesem Link lässt sich keine Verbindung herstellen. Kopieren Sie den Link erneut aus dem Panel des Relays oder geben Sie Serveradresse und Schlüssel ein.';

  @override
  String get errRateLimited => 'Zu viele Versuche – warten Sie 15 Minuten';

  @override
  String get errInactive =>
      'Das Konto ist nicht aktiv – wenden Sie sich an Ihren Administrator';

  @override
  String get errDeviceLimit =>
      'Gerätelimit erreicht – widerrufen Sie ein altes Gerät im Panel';

  @override
  String get errPanelUnavailable =>
      'Der Server ist nicht erreichbar – prüfen Sie das Internet und versuchen Sie es erneut';

  @override
  String get errRevoked =>
      'Dieses Gerät wurde widerrufen. Geben Sie einen neuen Verbindungsschlüssel ein, um es wieder zu verbinden.';

  @override
  String errGeneric(String error) {
    return 'Das hat nicht geklappt: $error';
  }

  @override
  String get addDevice => 'Gerät hinzufügen';

  @override
  String get addDeviceTitle => 'Verbindungsschlüssel für ein neues Gerät';

  @override
  String get addDeviceBody =>
      'Installieren Sie Nearspan auf dem neuen Gerät und geben Sie dort die Serveradresse und diesen Schlüssel ein oder fügen Sie den Link ein. Der Schlüssel gilt einmal und läuft nach 10 Minuten ab.';

  @override
  String get copyServer => 'Serveradresse kopieren';

  @override
  String get copyKey => 'Schlüssel kopieren';

  @override
  String get close => 'Schließen';

  @override
  String get dialogUnsavedTitle => 'Ohne Speichern schließen?';

  @override
  String get dialogUnsavedBody =>
      'Ihre Eingaben in diesem Fenster gehen verloren.';

  @override
  String get dialogUnsavedKeep => 'Weiter bearbeiten';

  @override
  String get dialogUnsavedDiscard => 'Ohne Speichern schließen';

  @override
  String get refreshConfig => 'Einstellungen vom Server aktualisieren';

  @override
  String get configUpdated => 'Einstellungen aktualisiert';

  @override
  String get configUnchanged => 'Die Einstellungen sind schon aktuell';

  @override
  String get enterNewCode => 'Neuen Verbindungsschlüssel eingeben';

  @override
  String deviceIdentity(String id, String server) {
    return 'Gerät $id · $server';
  }

  @override
  String get stateRetrying => 'Keine Verbindung';

  @override
  String stateRetryingSub(int seconds) {
    return 'Neuer Versuch in $seconds s';
  }

  @override
  String get autoConnect => 'Automatisch verbinden';

  @override
  String get autoConnectBody =>
      'Nearspan verbindet sich von selbst, wenn der Computer startet und nach Störungen';

  @override
  String get launchAtLogin =>
      'Bei der Windows-Anmeldung im Infobereich starten';

  @override
  String get launchAtLoginBody =>
      'Das Symbol neben der Uhr zeigt das VPN: Punkt – an, Bogen – verbindet, Kreuz – Internet gesperrt, Ring – aus';

  @override
  String get customRoutesTitle => 'Eigene Routen';

  @override
  String get customRoutesBody =>
      'Sind unsere Routen nicht erreichbar (etwa bei Whitelists), wechselt Nearspan zu Ihren. Fügen Sie einen VLESS-, Hysteria-, Trojan-, VMess-, TUIC- oder SS-Link ein, einen Amnezia-Schlüssel (vpn://), eine WireGuard-/AmneziaWG-Konfiguration, eine sing-box-, Hiddify-, Xray- oder Clash-Konfiguration oder eine Abo-URL. Einen gekauften Proxy (SOCKS5, HTTP, HTTPS) fügen Sie mit der Schaltfläche „Proxy hinzufügen“ hinzu; ein socks5://- oder http://-Link oder eine Zeile wie host:port:login:password lässt sich auch hier einfügen.';

  @override
  String get customRoutesHint => 'vless://… oder https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return 'Routen hinzugefügt: $count';
  }

  @override
  String get customRoutesEmpty =>
      'Keine eigenen Routen – es werden nur unsere genutzt';

  @override
  String get routeCustomBadge => 'Ihre';

  @override
  String get subscriptionsTitle => 'Abos';

  @override
  String subscriptionInfo(int count, String time) {
    return 'Routen: $count · aktualisiert $time';
  }

  @override
  String subscriptionError(String error) {
    return 'Aktualisierung fehlgeschlagen: $error';
  }

  @override
  String get refreshSubscriptions => 'Aktualisieren';

  @override
  String get remove => 'Entfernen';

  @override
  String detectedMany(int count) {
    return 'Erkannt: $count';
  }

  @override
  String detectedSkipped(int count) {
    return 'nicht erkannt: $count';
  }

  @override
  String rulesAdded(int count, String action) {
    return 'Erledigt: $count → $action';
  }

  @override
  String get smartFieldBulkHint =>
      'Sie können eine ganze Liste einfügen – getrennt durch Kommas, Leerzeichen oder Zeilenumbrüche';

  @override
  String get rdpSetup => 'Fernzugriff einrichten';

  @override
  String get rdpSetupBody =>
      'Ein Klick: schaltet Remotedesktop und NLA ein, startet den Dienst, öffnet die Firewall nur für Ihre Geräte und erlaubt Ihrem Konto die Anmeldung.';

  @override
  String get rdpRepair => 'Reparieren';

  @override
  String get rdpTurnOff => 'Zugriff ausschalten';

  @override
  String get rdpDone =>
      'Fertig – Ihre Geräte können sich jetzt mit diesem PC verbinden';

  @override
  String get rdpCheckEnabled => 'Remotedesktop ist an';

  @override
  String get rdpCheckNla => 'Authentifizierung auf Netzwerkebene (NLA)';

  @override
  String get rdpCheckService => 'Remotedesktopdienst läuft';

  @override
  String get rdpCheckFirewall => 'Firewall: RDP nur von Ihren Geräten';

  @override
  String get rdpCheckPing => 'Firewall: Ping von Ihren Geräten';

  @override
  String rdpCheckUser(String user) {
    return 'Konto $user darf sich anmelden';
  }

  @override
  String get rdpCheckListening => 'Port 3389 nimmt Verbindungen an';

  @override
  String get errNeedsAdmin =>
      'Administratorrechte sind nötig. Installieren Sie Nearspan neu, dann übernimmt sein Dienst die Einrichtung.';

  @override
  String get meshAlways => 'Privates Netzwerk immer an';

  @override
  String get meshAlwaysBody =>
      'Ihre Geräte erreichen diesen PC über RDP auch bei ausgeschaltetem VPN';

  @override
  String get stateOffMeshSub => 'VPN aus · privates Netzwerk an, RDP verfügbar';

  @override
  String stateRetryingMeshSub(int seconds) {
    return 'Neuer Versuch in $seconds s · RDP verfügbar';
  }

  @override
  String get settingsConnection => 'Verbindung';

  @override
  String get settingsDevice => 'Dieses Gerät';

  @override
  String get meshNeedsLogin =>
      'Das private Netzwerk ist nicht angemeldet: Dieser PC braucht einen neuen Verbindungsschlüssel.';

  @override
  String get backToApp => 'Zurück zur App';

  @override
  String get errVpnPermission =>
      'Android braucht die VPN-Berechtigung zum Verbinden. Tippen Sie erneut auf Verbinden und erlauben Sie sie.';

  @override
  String rdpPhoneTitle(String name) {
    return 'Mit $name verbinden';
  }

  @override
  String get rdpPhoneSteps =>
      'Die Adresse wird kopiert. Tippen Sie in der Windows App auf „+“ → „PC hinzufügen“, fügen Sie sie ein und melden Sie sich mit dem Passwort Ihres Windows-Kontos an (eine PIN funktioniert nicht). Nur einmal: Danach bleibt der PC in der Liste.';

  @override
  String get rdpPhoneOpen => 'Adresse kopieren und Windows App öffnen';

  @override
  String get diagnostics => 'Diagnose';

  @override
  String get diagnosticsBody =>
      'Das Protokoll des Kerns zur Fehlersuche. Es enthält Adressen und Routen, aber keine Passwörter oder Schlüssel.';

  @override
  String get showLog => 'Protokoll anzeigen';

  @override
  String get copyLog => 'Protokoll kopieren';

  @override
  String get copied => 'Kopiert';

  @override
  String get agentsTitle => 'KI-Agenten';

  @override
  String get agentsBody =>
      'Claude Desktop, Claude Code und andere MCP-Clients können sich das VPN auf diesem Computer ansehen: seinen Zustand, Routen, das Verbindungsprotokoll, Geräte und Ausnahmen. Über diesen Server können sie das VPN nie ein- oder ausschalten und keine Geheimnisse von Routen sehen. Ein Agent, der auf diesem Computer Programme ausführt (wie Claude Code), kann den Kern trotzdem am Server vorbei erreichen: Verbinden Sie nur Agenten, denen Sie vertrauen.';

  @override
  String get agentsAllowChanges => 'Agenten dürfen Einstellungen ändern';

  @override
  String get agentsAllowChangesBody =>
      'Route fixieren, Ausnahmen hinzufügen und entfernen, Regelsets ein- und ausschalten. Aus: Agenten sehen nur zu.';

  @override
  String get agentsDesktopHint =>
      'Claude Desktop: Einstellungen → Entwickler → Konfiguration bearbeiten, dies hinzufügen und Claude Desktop neu starten.';

  @override
  String get agentsCodeHint =>
      'Claude Code: Führen Sie dies in PowerShell aus.';

  @override
  String get agentsCopy => 'Kopieren';

  @override
  String stateBlockingSub(int seconds) {
    return 'Internet gesperrt, bis das VPN zurück ist · neuer Versuch in $seconds s';
  }

  @override
  String get stateHeldSub =>
      'Internet vom Kill Switch gesperrt · Trennen drücken, um es freizugeben';

  @override
  String killSwitchFailed(String error) {
    return 'Der Kill Switch ließ sich nicht einschalten: $error';
  }

  @override
  String get trayOpen => 'Nearspan öffnen';

  @override
  String get trayQuit => 'App beenden (das VPN läuft weiter)';

  @override
  String stateFailOpenSub(int seconds) {
    return 'Datenverkehr läuft direkt (Kill Switch aus) · nächste Prüfung in $seconds s';
  }

  @override
  String get updatesTitle => 'Updates';

  @override
  String get updateChecking => 'Suche nach Updates…';

  @override
  String updateDownloading(String version, int percent) {
    return 'Version $version wird geladen · $percent %';
  }

  @override
  String updateReady(String version) {
    return 'Version $version ist bereit';
  }

  @override
  String updateInstalling(String version) {
    return '$version wird installiert: Die App startet neu';
  }

  @override
  String updateFailed(String error) {
    return 'Aktualisierung fehlgeschlagen: $error';
  }

  @override
  String get updateUpToDate => 'Sie haben die neueste Version';

  @override
  String get updateDevBuild => 'Entwicklungsversion: Updates sind aus';

  @override
  String get updateCheck => 'Jetzt prüfen';

  @override
  String get updateInstall => 'Installieren';

  @override
  String updateInstallVersion(String version) {
    return 'Update $version installieren';
  }

  @override
  String get updateBeta => 'Betaversionen';

  @override
  String get updateBetaBody =>
      'Neue Versionen früher bekommen, vor allen anderen';

  @override
  String get shareStats => 'Nutzungsstatistiken senden';

  @override
  String get shareStatsBody =>
      'Version, System, Starts und Sitzungsdauer. Keine Dateien, Namen oder Adressen.';

  @override
  String get serverReports => 'Verbindungsstatus an den Server melden';

  @override
  String get serverReportsBody =>
      'Alle 15 Minuten meldet das Gerät dem Relay-Server, welche Routen antworten und wie schnell. Adressen von Websites, Datenmenge und die Adressen Ihrer eigenen Routen werden nicht gesendet.';

  @override
  String get consentTitle => 'Möchten Sie helfen, Nearspan zu verbessern?';

  @override
  String get consentBody =>
      'Nearspan kann anonyme Statistiken an das Studio senden: Version, System, Starts und Sitzungsdauer. Dateien, Namen und Adressen werden nie gesendet. Sie können das in den Einstellungen ändern.';

  @override
  String get consentUpdates =>
      'Die Suche nach Updates läuft getrennt und sendet die Version, das System und eine zufällige Installationsnummer.';

  @override
  String get consentYes => 'Statistiken senden';

  @override
  String get consentNo => 'Nicht senden';

  @override
  String get settingsPrivacy => 'Datenschutz';

  @override
  String get errInstallPermission =>
      'Erlauben Sie Nearspan, Apps zu installieren (der Bildschirm ist geöffnet), und tippen Sie dann erneut auf Installieren';

  @override
  String get save => 'Speichern';

  @override
  String get routesDragHint =>
      'Ziehen Sie die Nummer, um die Priorität zu ändern';

  @override
  String routesDownGroup(int count) {
    return 'Ohne Antwort ($count): kommen an ihren Platz zurück, sobald sie antworten';
  }

  @override
  String routesShowAll(int count) {
    return 'Alle Routen anzeigen ($count)';
  }

  @override
  String get routesShowFewer => 'Weniger anzeigen';

  @override
  String get networkTitle => 'Privates Netzwerk';

  @override
  String get networkBody =>
      'Geräte in einem Netzwerk sehen einander: RDP funktioniert ohne Portweiterleitung, auch bei ausgeschaltetem VPN.';

  @override
  String get networkRelay => 'Nearspan Relay';

  @override
  String get networkHeadscale => 'Eigenes Headscale';

  @override
  String get networkTailscale => 'Tailscale';

  @override
  String get networkNone => 'Kein privates Netzwerk';

  @override
  String get networkRelayBody =>
      'Das Netzwerk Ihres Relays: Jedes mit einem Verbindungsschlüssel hinzugefügte Gerät ist darin, mit den Ordnern aus dem Panel.';

  @override
  String get networkHeadscaleBody =>
      'Ihr Headscale-Server: Geben Sie seine Adresse und einen Schlüssel (Preauth-Key) für dieses Gerät ein.';

  @override
  String get networkTailscaleBody =>
      'Das offizielle Tailscale: Melden Sie sich nach „Beitreten“ im Browser bei Ihrem Konto an.';

  @override
  String get networkNoneBody =>
      'Nur VPN: Andere Geräte können dieses Gerät nicht über RDP erreichen.';

  @override
  String get headscaleUrl => 'Headscale-Adresse';

  @override
  String get headscaleKey => 'Geräteschlüssel (Preauth-Key)';

  @override
  String get headscaleKeyHint =>
      'Auf dem Server: headscale preauthkeys create --user <name>';

  @override
  String get networkJoin => 'Beitreten';

  @override
  String get networkJoined => 'Beigetreten';

  @override
  String get tailscaleSignIn => 'Bei Tailscale anmelden';

  @override
  String get tailscaleSignInBody =>
      'Melden Sie sich im Browser an, dann tritt das Gerät dem Netzwerk bei';

  @override
  String networkOnline(String name) {
    return 'Netzwerk $name ist aktiv';
  }

  @override
  String get networkUnnamed => 'Das private Netzwerk ist aktiv';

  @override
  String get networkConnecting => 'Netzwerkbeitritt…';

  @override
  String get meshNeedsSignIn =>
      'Das Netzwerk verlangt eine Anmeldung oder einen neuen Schlüssel.';

  @override
  String get devicesSearch => 'Nach Name oder Adresse suchen';

  @override
  String get foldersRelay => 'Ordner des Relays';

  @override
  String get foldersLocal => 'Meine Ordner';

  @override
  String get folderNew => 'Neuer Ordner';

  @override
  String get folderName => 'Ordnername';

  @override
  String get folderRename => 'Umbenennen';

  @override
  String get folderDelete => 'Ordner löschen';

  @override
  String get folderNone => 'Kein Ordner';

  @override
  String get moveToFolder => 'In Ordner verschieben';

  @override
  String get relayNotConnected =>
      'Nearspan Relay ist nicht verbunden: Das VPN nutzt Ihre eigenen Server.';

  @override
  String get relayConnect => 'Mit einem Relay verbinden';

  @override
  String get chooseTitle => 'Wie verbinden Sie sich?';

  @override
  String get chooseBody =>
      'Fangen Sie mit einer Option an; die anderen können Sie später in den Einstellungen hinzufügen.';

  @override
  String get chooseRelay => 'Server mit Nearspan Relay';

  @override
  String get chooseRelayBody =>
      'VPN, Ausnahmen und privates Netzwerk aus dem Panel, mit der Serveradresse und einem einmaligen Verbindungsschlüssel';

  @override
  String get chooseServer => 'Eigener Server';

  @override
  String get chooseServerBody =>
      'Ein Link oder Schlüssel: VLESS, Hysteria, Trojan, VMess, TUIC, WireGuard, AmneziaWG';

  @override
  String get chooseNetwork => 'Nur privates Netzwerk';

  @override
  String get chooseNetworkBody =>
      'Eigenes Headscale oder Tailscale: RDP zwischen Geräten ohne VPN';

  @override
  String get serverTitle => 'Server hinzufügen';

  @override
  String get serverBody =>
      'Fügen Sie einen Link (vless://, hy2://, trojan://, vmess://, tuic://, ss://…), einen Amnezia-Schlüssel (vpn://), eine WireGuard- oder AmneziaWG-Konfiguration, eine sing-box-, Hiddify-, Xray- oder Clash-Konfiguration oder eine Abo-URL ein.';

  @override
  String get serverField => 'Link, Schlüssel oder Konfiguration';

  @override
  String get serverAdd => 'Hinzufügen';

  @override
  String get serverNothingFound => 'In diesem Text ist kein nutzbarer Server.';

  @override
  String get errNoRoutes =>
      'Fügen Sie zuerst einen Server hinzu: ein Relay mit Verbindungsschlüssel oder Ihren eigenen Link.';

  @override
  String get noRoutesHint =>
      'Um das VPN einzuschalten, fügen Sie einen Server hinzu: Ihren eigenen Link oder ein Relay mit Verbindungsschlüssel.';

  @override
  String get addServer => 'Server hinzufügen';

  @override
  String get routesEmpty =>
      'Noch keine Routen. Fügen Sie Ihren eigenen Server hinzu oder verbinden Sie ein Nearspan Relay mit einem Verbindungsschlüssel.';

  @override
  String get leaveRelay => 'Relay verlassen';

  @override
  String get leaveRelayTitle => 'Nearspan Relay verlassen?';

  @override
  String get leaveRelayBody =>
      'Routen, Regelsets und privates Netzwerk des Relays werden von diesem Gerät entfernt. Ihre eigenen Server und Ihr Netzwerk bleiben. Ein neuer Verbindungsschlüssel bringt alles zurück.';

  @override
  String get workWithoutRelay => 'Ohne Relay weitermachen';

  @override
  String get networkTurnOff => 'Privates Netzwerk ausschalten';

  @override
  String get networkIsOff => 'Das private Netzwerk ist aus';

  @override
  String get signInPage => 'Anmeldeseite öffnen';

  @override
  String get errRoutesUnrecognized =>
      'Keine Routen gefunden. Das funktioniert: Links (vless://, vmess://, trojan://, hy2://, ss://, tuic://…), eine sing-box-, Hiddify-, Xray- oder Clash-Konfiguration, eine WireGuard- oder AmneziaWG-Konfiguration, eine Abo-URL und ein Proxy: socks5://, http://, https:// oder eine Zeile wie host:port:login:password.';

  @override
  String errRouteInvalid(String detail) {
    return 'Die Route wurde erkannt, ist aber nicht nutzbar: $detail';
  }

  @override
  String get errRoutesLimit =>
      'Sie können höchstens 32 eigene Routen haben. Entfernen Sie einige und versuchen Sie es erneut.';

  @override
  String get share => 'Teilen';

  @override
  String get shareRouteTitle => 'Route teilen';

  @override
  String get shareSubscriptionTitle => 'Abo teilen';

  @override
  String get shareSecretWarning =>
      'Der Link enthält den Schlüssel zum Server. Wer ihn bekommt, kann den Server auf Ihre Kosten nutzen. Senden Sie ihn nur an Personen, denen Sie vertrauen.';

  @override
  String get shareQrHint =>
      'Scannen Sie den Code mit einer App auf einem anderen Gerät oder kopieren Sie den Link und fügen Sie ihn dort ein.';

  @override
  String get shareQrTooLong =>
      'Der Link ist zu lang für einen QR-Code – kopieren Sie ihn stattdessen.';

  @override
  String get shareQrLabel => 'QR-Code mit dem Link';

  @override
  String get shareCopy => 'Link kopieren';

  @override
  String get routeBroken => 'ungültig';

  @override
  String get routeServicesBadge => 'nur für gewählte Dienste';

  @override
  String get routeViaVpn => 'über das VPN';

  @override
  String get routeDirectly => 'direkt';

  @override
  String get routeUse => 'Wofür die Route ist';

  @override
  String get routeServicesOnly => 'Nur für gewählte Dienste';

  @override
  String get routeServicesOnlyBody =>
      'Die Route nimmt nicht am automatischen Wechsel teil: Sie trägt nur, was Sie ihr zuweisen. So landet nicht Ihr ganzer Datenverkehr auf einem bezahlten Proxy.';

  @override
  String get routeThroughVpn => 'Über das VPN verbinden';

  @override
  String get routeThroughVpnBody =>
      'Die Verbindung zum Proxy läuft im VPN: Ihr Anbieter sieht weder den Proxy noch sein Passwort und kann ihn nicht sperren. Schalten Sie das aus, wenn der Proxy nur Ihre Heimadresse akzeptiert.';

  @override
  String get routeThroughVpnLocal =>
      'Der Proxy ist auf diesem Gerät oder im lokalen Netzwerk: Die Verbindung zu ihm läuft immer direkt.';

  @override
  String get exitCheck => 'Ausgang prüfen';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'Websites sehen die Adresse $ip ($country), Antwort in $ms ms';
  }

  @override
  String get exitVpnOff =>
      'Schalten Sie das VPN ein, um den Ausgang zu prüfen.';

  @override
  String get exitFailed =>
      'Die Route antwortet nicht. Prüfen Sie Adresse, Benutzernamen und Passwort.';

  @override
  String get proxyAddedForServices =>
      'Der Proxy wurde als Ausgang für gewählte Dienste hinzugefügt. Drücken Sie auf das Einstellungssymbol daneben, um die Dienste zu wählen.';

  @override
  String get errLastRoute =>
      'Dies ist die einzige Route zum Verbinden: Sie kann nicht nur für gewählte Dienste reserviert werden.';

  @override
  String get errBusy =>
      'Bitte warten: Die vorherige Aktion ist noch nicht abgeschlossen.';

  @override
  String get ruleRouteAuto => 'Route des VPN (auto)';

  @override
  String get ruleRouteLabel => 'Über welche Route';

  @override
  String ruleVia(String route) {
    return 'über $route';
  }

  @override
  String get tourWelcomeTitle => 'Willkommen bei Nearspan';

  @override
  String get tourWelcomeBody =>
      'Nearspan verbindet Ihre Computer und Handys zu einem privaten Netzwerk und leitet Ihr Internet über Ihren eigenen Server. Ein paar Minuten, und Sie wissen, wo alles ist.';

  @override
  String get tourStart => 'Starten';

  @override
  String get tourSkip => 'Überspringen';

  @override
  String get tourDone => 'Fertig';

  @override
  String get tourConnectTitle => 'Verbindung';

  @override
  String get tourConnectBody =>
      'Ein Knopf schaltet den Schutz ein und aus. Der Ring darum und die Zeile darunter zeigen, was gerade passiert.';

  @override
  String get tourSettingsTitle => 'Einstellungen';

  @override
  String get tourSettingsBody => 'Alles, was Sie selten ändern.';

  @override
  String get tourConnectPoints =>
      'grüner Ring: geschützt, der Datenverkehr nimmt die Hauptroute\ngelb: Die Hauptroute antwortet nicht, eine Reserveroute funktioniert\nblau mit laufendem Bogen: verbindet';

  @override
  String get tourRoutesBody =>
      'Mehrere Wege führen zu Ihrem Server. Nearspan prüft sie und wechselt von selbst zum nächsten, wenn der aktuelle nicht mehr antwortet.';

  @override
  String get tourRoutesPoints =>
      'Route antippen, um zu ihr zu wechseln; „Zurück zu Auto“ steht in ihrem Menü\nNummer ziehen, um die Reihenfolge zu ändern\neigene Proxys und Abos in den Einstellungen hinzufügen';

  @override
  String get tourDevicesBody =>
      'Ihre Computer und Handys in einem privaten Netzwerk, wo auch immer sie sind.';

  @override
  String get tourDevicesPoints =>
      'jedes hat seine eigene Adresse und seinen Weg: direkt oder über den Server\nWindows-Remotedesktop mit einem Klick\nOrdner und Suche, wenn es viele sind';

  @override
  String get tourExceptionsBody =>
      'Hier legen Sie fest, was am VPN vorbeigeht. Alles andere ist von selbst geschützt.';

  @override
  String get tourExceptionsPoints =>
      'Website, IP oder App einfügen: Der Typ wird automatisch erkannt\ndrei Aktionen: direkt, über das VPN oder blockieren\nRegelsets, eigene und die des Servers, lassen sich jeweils mit einem Schalter einschalten';

  @override
  String get tourActivityBody =>
      'Welche App wohin geht, auf welchem Weg und warum. Einträge werden 24 Stunden lang und nur auf diesem Gerät gespeichert.';

  @override
  String get tourSettingsPoints =>
      'Sprache, Design und Palette\neigene Routen aus einem Link oder Abo, teilbar per QR-Code\nUpdates, das private Netzwerk und diese Tour noch einmal';

  @override
  String get tourDoneTitle => 'Startklar';

  @override
  String get tourDoneBody =>
      'Drücken Sie den Knopf auf dem Startbildschirm, um das VPN einzuschalten.';

  @override
  String get tourDoneBodyNoRoutes =>
      'Um das VPN einzuschalten, fügen Sie in den Einstellungen einen Server hinzu.';

  @override
  String get tourDoneAndroid =>
      'Android fragt einmal nach der Erlaubnis, ein VPN einzurichten.';

  @override
  String get tourAgainTitle => 'Einführung';

  @override
  String get tourAgainBody =>
      'Ein Rundgang durch alle Bereiche: Verbinden, Routen, Geräte, Ausnahmen, Aktivitätsprotokoll und Einstellungen. Er dauert ein paar Minuten.';

  @override
  String get tourAgain => 'Einführung erneut zeigen';

  @override
  String get aboutTitle => 'Über';

  @override
  String get aboutFree =>
      'Freie Software: Sie dürfen sie unter der GNU GPL, Version 3 oder später, untersuchen, ändern und weitergeben. Sie kommt ohne jede Garantie.';

  @override
  String get aboutSite => 'Website des Produkts';

  @override
  String get aboutWhatsNew => 'Neuigkeiten';

  @override
  String get aboutSource => 'Quellcode';

  @override
  String get aboutLicence => 'Lizenz';

  @override
  String get licenceCopy => 'Text kopieren';

  @override
  String get aboutLicences => 'Lizenzen von Drittanbietern';

  @override
  String get aboutCopy => 'Angaben kopieren';

  @override
  String get licencesCore => 'Netzwerkkern';

  @override
  String get licencesApp => 'App';

  @override
  String get licencesVendored =>
      'eine mit Nearspan mitgelieferte Kopie, mit unseren Änderungen';

  @override
  String get proxyAdd => 'Proxy hinzufügen';

  @override
  String get proxyEdit => 'Proxy bearbeiten';

  @override
  String get proxyType => 'Typ';

  @override
  String get proxyAddress => 'Adresse';

  @override
  String get proxyAddressHint =>
      'Sie können hier die ganze Zeile des Verkäufers oder einen Link einfügen: Die anderen Felder füllen sich von selbst.';

  @override
  String get proxyPort => 'Port';

  @override
  String get proxyLogin => 'Login';

  @override
  String get proxyPassword => 'Passwort';

  @override
  String get proxyPasswordKeep =>
      'Leer lassen, um das aktuelle Passwort zu behalten.';

  @override
  String get proxyPasswordShow => 'Passwort anzeigen';

  @override
  String get proxyPasswordHide => 'Passwort verbergen';

  @override
  String get proxyName => 'Name (optional)';

  @override
  String get proxyUseAll => 'Für den gesamten Datenverkehr';

  @override
  String get proxyUseAllBody =>
      'Das Gerät geht über diesen Proxy online, wie über jede Route, und wechselt zu einer anderen Route, wenn der Proxy nicht mehr antwortet.';

  @override
  String get proxyUseServices => 'Nur für gewählte Dienste';

  @override
  String get proxyUseServicesBody =>
      'Der Proxy trägt nur, was Sie ihm zuweisen: Regeln und die Dienste von Google.';

  @override
  String get proxyPlainHint =>
      'Login und Passwort gehen unverschlüsselt an diesen Proxy. Ein HTTPS-Proxy schützt sie.';

  @override
  String get proxyAddressRequired => 'Geben Sie die Adresse des Proxys ein.';

  @override
  String get proxyPortInvalid => 'Der Port ist eine Zahl von 1 bis 65535.';

  @override
  String get proxyLoginRequired =>
      'Ein Passwort braucht einen Login: Geben Sie den Login ein.';

  @override
  String get proxyUseForAll => 'Für gesamten Datenverkehr nutzen';

  @override
  String get proxyAddressInvalid =>
      'Die Adresse ist ein Servername oder eine IP-Adresse, ohne Port, Leerzeichen oder http://. Der Port gehört in das Feld daneben.';

  @override
  String get proxyPasswordAgain =>
      'Typ, Adresse oder Port haben sich geändert: Geben Sie das Passwort erneut ein. Das gespeicherte wird nur an den Server gesendet, für den es angegeben wurde.';

  @override
  String get proxyLoginColon =>
      'Der Login eines HTTP- oder HTTPS-Proxys darf keinen Doppelpunkt enthalten. Wenn der Verkäufer Ihnen so einen Login gegeben hat und der Proxy SOCKS5 unterstützt, wählen Sie SOCKS5.';

  @override
  String proxyCredentialsTooLong(int max) {
    return 'Login oder Passwort ist zu lang: Jedes darf höchstens $max Bytes haben (ein lateinischer Buchstabe braucht ein Byte, die meisten anderen Buchstaben zwei oder mehr).';
  }

  @override
  String get proxyAlreadyAdded => 'Dieser Proxy ist schon in der Liste.';

  @override
  String get proxyUsedForAll =>
      'Der Proxy wird jetzt für den gesamten Datenverkehr genutzt.';

  @override
  String get proxiesUsedForAll =>
      'Diese Proxys werden jetzt für den gesamten Datenverkehr genutzt.';

  @override
  String get routeTcpOnlyBadge => 'Nur TCP';

  @override
  String get routeTcpOnlyBody =>
      'Diese Route trägt nur TCP: Solange sie genutzt wird, bekommen Apps für UDP (QUIC, Anrufe) sofort eine Absage und wechseln zu TCP.';

  @override
  String get routeTcpOnlySocks =>
      'Wenn der Server des Proxys UDP unterstützt, drücken Sie „Ausgang prüfen“: Nearspan fragt ihn erneut.';

  @override
  String get errNotProxy =>
      'Diese Route lässt sich nicht als Proxy bearbeiten. Entfernen Sie sie und fügen Sie sie erneut hinzu.';

  @override
  String get feedbackTitle => 'Feedback';

  @override
  String get feedbackMessage =>
      'Was ist passiert oder was ließe sich verbessern';

  @override
  String get feedbackEmail => 'Antwortadresse, optional';

  @override
  String get feedbackScreenshot => 'Bildschirmfoto anhängen';

  @override
  String get feedbackLog => 'Protokoll anhängen';

  @override
  String get feedbackMeta =>
      'Mit der Nachricht werden Version, System, Sprache und Name des Bildschirms gesendet.';

  @override
  String get feedbackSend => 'Senden';

  @override
  String feedbackSent(String id) {
    return 'Nachricht gesendet. Vorgangsnummer: $id.';
  }

  @override
  String get feedbackFailed =>
      'Senden fehlgeschlagen. Ihr Text ist gespeichert, versuchen Sie es erneut.';

  @override
  String get feedbackLogCleaned =>
      'Computer- und Benutzernamen, Adressen und Ihr Benutzerordner werden vorher aus dem Protokoll entfernt.';

  @override
  String get feedbackEmailInvalid =>
      'Das sieht nicht nach einer E-Mail-Adresse aus';

  @override
  String feedbackFallback(String email) {
    return 'Sie können dem Studio auch an $email schreiben.';
  }

  @override
  String get notifyAskTitle => 'Eine Benachrichtigung, solange das VPN an ist';

  @override
  String get notifyAskBody =>
      'Solange Nearspan die Verbindung schützt, zeigt Android seine Benachrichtigung: Sie sagt Ihnen, dass das VPN an ist, und öffnet die App. Ohne Erlaubnis funktioniert alles genauso, nur ohne Benachrichtigung. Nearspan fragt danach nur einmal.';

  @override
  String get notifyAskContinue => 'Weiter';

  @override
  String get notifyAskSkip => 'Ohne Benachrichtigung';

  @override
  String get clipboardOfferTitle => 'Aus der Zwischenablage hinzufügen?';

  @override
  String clipboardOfferRoutes(String host) {
    return 'In der Zwischenablage ist ein Link zum Server $host.';
  }

  @override
  String clipboardOfferSubscription(String host) {
    return 'In der Zwischenablage ist ein Abo von $host.';
  }

  @override
  String clipboardOfferEnroll(String host) {
    return 'In der Zwischenablage ist ein Link zum Verbinden mit dem Relay $host.';
  }

  @override
  String get clipboardOfferDismiss => 'Nicht jetzt';

  @override
  String get clipboardOfferOpen => 'Öffnen';

  @override
  String get scanQr => 'QR-Code scannen';

  @override
  String get scanQrHint => 'Richten Sie die Kamera auf den QR-Code';

  @override
  String get scanQrDenied =>
      'Nearspan braucht die Kamera, um den Code zu lesen. Erlauben Sie sie in den Systemeinstellungen.';

  @override
  String get scanNotALink =>
      'Dieser Code enthält keinen Server-Link, kein Abo und keinen Relay-Link.';

  @override
  String get scanAlreadyAdded => 'Das ist schon hinzugefügt.';

  @override
  String get speedTest => 'Geschwindigkeit der Routen testen';

  @override
  String get speedSortBySpeed => 'Schnellste zuerst';

  @override
  String get speedSortByOrder => 'Nach Priorität';

  @override
  String speedUseFastest(String route) {
    return 'Schnellste nutzen: $route';
  }

  @override
  String speedPinned(String route) {
    return '$route ist fixiert';
  }

  @override
  String get speedNoAnswer => 'keine Antwort';

  @override
  String get speedNeedsVpn => 'gemessen bei eingeschaltetem VPN';

  @override
  String speedFailed(String error) {
    return 'Routen konnten nicht getestet werden: $error';
  }

  @override
  String subscriptionUsedOf(String used, String total) {
    return '$used von $total verbraucht';
  }

  @override
  String subscriptionUsed(String used) {
    return '$used verbraucht';
  }

  @override
  String subscriptionExpires(String date) {
    return 'läuft am $date ab';
  }

  @override
  String subscriptionExpired(String date) {
    return 'am $date abgelaufen';
  }

  @override
  String get modeTitle => 'Modus für diese Sitzung';

  @override
  String modeShown(String mode) {
    return 'Modus: $mode';
  }

  @override
  String get modeRules => 'Regeln';

  @override
  String get modeRulesBody =>
      'Ausnahmen und Regelsets entscheiden, was über das VPN geht.';

  @override
  String get modeGlobal => 'alles über VPN';

  @override
  String get modeGlobalBody =>
      'Ausnahmen und Regelsets ruhen, bis das VPN ausgeschaltet wird. Lokales und privates Netzwerk funktionieren wie zuvor.';

  @override
  String get modeDirect => 'alles direkt';

  @override
  String get modeDirectBody =>
      'Der gesamte Datenverkehr läuft direkt, außer dem privaten Netzwerk: Ihre Geräte bleiben erreichbar.';

  @override
  String stateTrustedSub(String network) {
    return 'Vertrauenswürdiges Netzwerk: $network · das VPN pausiert und kommt in einem anderen Netzwerk von selbst zurück';
  }

  @override
  String get trustedTitle => 'Vertrauenswürdige WLANs';

  @override
  String get trustedBody =>
      'In diesen Netzwerken pausiert das VPN von selbst und mit ihm der Kill Switch: Der Datenverkehr läuft ungeschützt, wie ohne Nearspan. Fügen Sie nur Netzwerke hinzu, die Sie kontrollieren. Vertraut wird nur einem Netzwerk mit Passwort, nie einem offenen mit gleichem Namen, aber wer das Passwort kennt, kann eine Kopie aufsetzen. In anderen Netzwerken kommt das VPN von selbst zurück. Ein Druck auf den Knopf gilt, bis das Netzwerk wechselt.';

  @override
  String get trustedHint => 'Netzwerkname, etwa Zuhause';

  @override
  String trustedHere(String network) {
    return '$network · Sie sind hier';
  }

  @override
  String trustedAddCurrent(String network) {
    return 'Aktuelles Netzwerk hinzufügen: $network';
  }

  @override
  String get trustedLocationTitle => 'Standortberechtigung';

  @override
  String get trustedLocationBody =>
      'Android verrät den Namen des WLANs nur Apps mit Standortberechtigung. Nearspan liest nur den Namen des Netzwerks, um ein vertrauenswürdiges zu erkennen, und erfährt nicht, wo Sie sind. Damit das auch bei geschlossener App funktioniert, wählen Sie „Immer zulassen“.';

  @override
  String get trustedLocationDenied =>
      'Ohne Standortberechtigung verrät Android den Netzwerknamen nicht, und vertrauenswürdige Netzwerke funktionieren nicht. Sie können sie in den Systemeinstellungen erlauben.';

  @override
  String get trustedLocationForeground =>
      'Der Standort ist nur bei geöffneter App erlaubt: Ist sie geschlossen, bleibt ein Netzwerkwechsel eventuell unbemerkt.';

  @override
  String trustedReadFailed(String error) {
    return 'Der Name des WLANs ließ sich nicht lesen: $error';
  }

  @override
  String get trustedAddByName => 'Netzwerk per Name hinzufügen';

  @override
  String get trustedTooLong => 'Ein WLAN-Name ist höchstens 32 Bytes lang';

  @override
  String get stateDirect => 'Alles direkt';

  @override
  String get stateDirectSub =>
      'Das VPN schützt nicht: Der gesamte Datenverkehr läuft direkt, außer dem privaten Netzwerk';

  @override
  String trustedOpen(String network) {
    return '„$network“ hat kein Passwort: Es ist nicht vertrauenswürdig, und das VPN bleibt an.';
  }

  @override
  String get trustedLockdown =>
      'Unter Android ist „Verbindungen ohne VPN blockieren“ aktiv: Ohne VPN hätte das Handy kein Internet, daher pausiert das VPN in vertrauenswürdigen Netzwerken nicht. Um sie zu nutzen, schalten Sie diese Einstellung in den VPN-Einstellungen des Systems aus.';

  @override
  String get groupsTitle => 'Routengruppen';

  @override
  String get groupsEdit => 'Routengruppen';

  @override
  String get groupsIntro =>
      'Eine Gruppe ist eine Auswahl, etwa ein Land: Das VPN oder eine Regel bleibt bei ihr und wechselt zwischen ihren Routen in deren Reihenfolge. Antwortet keine davon, lässt die Gruppe den nächsten Gruppen den Vortritt oder wartet, je nach Einstellung.';

  @override
  String get groupsByCountry => 'Nach Land';

  @override
  String get groupsByCountryHint =>
      'Erstellt eine Gruppe für jedes Land in den Routennamen; Ihre eigenen Gruppen bleiben, wie sie sind.';

  @override
  String get groupsByCountrySaveFirst =>
      'Speichern oder schließen Sie erst Ihre Änderungen';

  @override
  String get groupAdd => 'Neue Gruppe';

  @override
  String groupNewName(int n) {
    return 'Gruppe $n';
  }

  @override
  String get groupName => 'Name';

  @override
  String get groupNameRequired => 'Geben Sie der Gruppe einen Namen';

  @override
  String groupNameTooLong(int max) {
    return 'Höchstens $max Zeichen';
  }

  @override
  String get groupMoveUp => 'Nach oben';

  @override
  String get groupMoveDown => 'Nach unten';

  @override
  String get groupRemove => 'Gruppe löschen (ihre Routen bleiben)';

  @override
  String get groupWhenDownLabel => 'Wenn keine ihrer Routen antwortet';

  @override
  String get groupWhenDownNext => 'Zur nächsten Gruppe wechseln';

  @override
  String get groupWhenDownWait => 'Auf diese Gruppe warten';

  @override
  String get groupWhenDownNextHint =>
      'Der Datenverkehr wechselt zu den nächsten Gruppen in ihrer Reihenfolge und kehrt zurück, sobald die Gruppe wieder funktioniert.';

  @override
  String get groupWhenDownWaitHint =>
      'Der Datenverkehr wartet auf die Routen dieser Gruppe; bei eingeschaltetem Kill Switch wartet auch das Internet.';

  @override
  String get groupEmpty =>
      'Noch keine Routen: Fügen Sie eine über das Menü neben einer Route hinzu.';

  @override
  String groupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count weitere Routen fehlen gerade: Sie behalten ihre Plätze.',
      one: 'Eine weitere Route fehlt gerade: Sie behält ihren Platz.',
    );
    return '$_temp0';
  }

  @override
  String get groupsUngrouped => 'Ohne Gruppe';

  @override
  String get groupsUngroupedHint =>
      'Sie kommen nach den Gruppen, in der Reihenfolge der Routenkarte.';

  @override
  String get groupMoveRoute => 'In eine Gruppe verschieben';

  @override
  String groupMoveTo(String name) {
    return 'Nach „$name“';
  }

  @override
  String get groupTakeOut => 'Aus der Gruppe nehmen';

  @override
  String groupPickItem(String name) {
    return 'Gruppe: $name';
  }

  @override
  String routesGroupHint(String name) {
    return 'bleibt bei $name';
  }

  @override
  String get groupDownWaiting => 'Antwortet nicht: wartet auf ihre Routen';

  @override
  String groupDownElsewhere(String route) {
    return 'Antwortet nicht: vorerst über $route';
  }

  @override
  String groupRouteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Routen',
      one: '$count Route',
    );
    return '$_temp0';
  }

  @override
  String get groupSelected => 'gewählt';

  @override
  String get groupSelectHint => 'das VPN bei dieser Gruppe halten';

  @override
  String get groupSelect => 'Bei dieser Gruppe bleiben';

  @override
  String get groupUseAll => 'Alle Routen (auto)';

  @override
  String get groupOpen => 'Routen anzeigen';

  @override
  String get groupClose => 'Routen ausblenden';

  @override
  String get reportProblem => 'Problem melden';

  @override
  String get toursSetting => 'Geführte Touren anzeigen';

  @override
  String get toursSettingBody =>
      'Die Einführung in die Bereiche öffnet sich nach der ersten Einrichtung von selbst. Unter „Einführung“ weiter unten können Sie sie jederzeit ansehen.';
}
