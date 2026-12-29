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
  String get stateOffSub => 'Mit Verbinden schalten Sie das VPN ein';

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
    return 'Gewechselt: $from → $to';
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
  String get coreNotAnsweringTitle => 'Der Nearspan-Dienst antwortet nicht';

  @override
  String get coreNotAnsweringBody =>
      'Der Dienst läuft, meldet aber seinen Zustand nicht. Was der Bildschirm zeigt, ist womöglich veraltet. Starten Sie den Nearspan-Dienst oder den Computer neu.';

  @override
  String get stateResetNotice =>
      'Ein Teil der gespeicherten Daten war beschädigt und ließ sich nicht lesen. Nearspan ist ohne ihn gestartet und hat eine Kopie für den Support behalten. Prüfen Sie Ihre Einstellungen und Routen.';

  @override
  String get exceptionsSubtitle =>
      'Was direkt geht, über das VPN geht oder blockiert wird. Alles andere geht über das VPN';

  @override
  String get smartFieldLabel => 'Ausnahme hinzufügen';

  @override
  String get smartFieldHint => 'Link, Domain, IP oder Programm (steam.exe)';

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
  String get detectedNothing =>
      'Das sieht nicht nach Website, IP oder App aus. Beispiele: youtube.com, 10.0.0.0/8, steam.exe';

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
      other: '$count Einträge',
      one: '$count Eintrag',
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
  String get setExport => 'Exportieren';

  @override
  String get fileTypeAll => 'Alle Dateien';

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
      'Seine Websites und Adressen nehmen wieder den üblichen Weg. Das lässt sich nicht rückgängig machen. Für eine Kopie nutzen Sie vorher Exportieren.';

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
  String get setImportReplace => 'Sets ersetzen';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return 'Hinzugefügt: $added. Aktualisiert: $updated. Übersprungen: $skipped.';
  }

  @override
  String get setImportNone => 'Keine Set-Dateien gefunden';

  @override
  String setExportDone(int count) {
    return 'Dateien gespeichert: $count';
  }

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
  String get live => 'Live';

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
      'Fallen alle Routen aus, bleibt das Internet gesperrt, bis das VPN zurück ist. Lokales Netzwerk und RDP funktionieren weiter. Wenn aus, läuft der Datenverkehr so lange direkt und ungeschützt.';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get welcomeTitle => 'Willkommen';

  @override
  String get welcomeBody =>
      'Wählen Sie eine Sprache. Sie können sie jederzeit in den Einstellungen ändern.';

  @override
  String get next => 'Weiter';

  @override
  String get back => 'Zurück';

  @override
  String get enrollTitle => 'Dieses Gerät zu Ihrem Relay hinzufügen';

  @override
  String get enrollBody =>
      'Geben Sie die Serveradresse Ihres Relays und einen Verbindungsschlüssel ein. Beides bekommen Sie im Panel des Relays oder auf jedem Ihrer Geräte mit Nearspan: Geräte → Gerät hinzufügen. Ein Link mit beidem füllt beide Felder auf einmal aus.';

  @override
  String get enrollButton => 'Zum Relay hinzufügen';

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
  String get meshStopped =>
      'Das private Netzwerk ist aus: Ihre Geräte erreichen diesen PC nicht.';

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
    return '$ms ms · über Relay ($relay)';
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
      'Dieser PC nimmt keine Verbindungen an. Dort: Nearspan → Geräte → „Verbindungen zu diesem PC erlauben“.';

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
  String get rdpCloseBuiltin => 'Nur meine Geräte erlauben';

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
  String get launchAtLogin => 'Bei der Anmeldung im Infobereich starten';

  @override
  String get launchAtLoginBody =>
      'Nearspan startet bei der Anmeldung am Computer minimiert als Symbol im Infobereich.';

  @override
  String get customRoutesTitle => 'Eigene Routen';

  @override
  String get customRoutesBody =>
      'Sind die Routen des Relays nicht erreichbar (etwa bei Whitelists), wechselt Nearspan zu Ihren. Fügen Sie einen Link, Schlüssel, eine Konfiguration oder Abo-URL ein.';

  @override
  String get customRoutesHint => 'vless://… oder https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return 'Routen hinzugefügt: $count';
  }

  @override
  String get customRoutesEmpty =>
      'Keine eigenen Routen – es werden nur die des Relays genutzt';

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
  String get refreshSubscriptions => 'Abos aktualisieren';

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
  String get rdpCheckNla => 'NLA ist aktiviert';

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
      'Ihre Geräte erreichen diesen PC auch bei ausgeschaltetem VPN';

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
      'Dieses Gerät wurde vom privaten Netzwerk abgemeldet: Geben Sie einen neuen Verbindungsschlüssel ein.';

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
      'Agenten sehen Zustand, Routen, Verbindungsprotokoll, Geräte und Ausnahmen des VPN; mit Änderungsrecht fixieren sie auch Routen und verwalten Ausnahmen und Regelsets. Ein Agent, der auf diesem Computer Programme ausführt, erreicht den Kern auch direkt: Verbinden Sie nur Agenten, denen Sie vertrauen.';

  @override
  String get agentsDesktopHint =>
      'Einstellungen → Entwickler → Konfiguration bearbeiten: Fügen Sie dies ein und starten Sie die App neu.';

  @override
  String get agentsCodeHint => 'Führen Sie dies in PowerShell aus.';

  @override
  String get agentsCopy => 'Kopieren';

  @override
  String stateBlockingSub(int seconds) {
    return 'Bis das VPN zurück ist · neuer Versuch in $seconds s';
  }

  @override
  String get stateHeldSub => 'Drücken Sie Trennen, um es freizugeben';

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
  String get stateStuck => 'Das VPN startet nicht';

  @override
  String get stateStuckSub => 'Netzwerkadapter belegt, Neustart nötig';

  @override
  String get adapterStuckTitle => 'Ein Neustart hilft';

  @override
  String get adapterStuckBody =>
      'Das System gibt den Netzwerkadapter einer früheren Verbindung nicht frei, deshalb startet das VPN nicht.';

  @override
  String get adapterStuckHeld =>
      'Bis zum Neustart hält der Kill Switch das Internet gesperrt.';

  @override
  String get notRecoveringTitle => 'Das VPN hat sich nicht von selbst erholt';

  @override
  String get notRecoveringBody =>
      'Der Server antwortet, aber durch das VPN geht nichts. Eine neue Verbindung hat nicht geholfen. Starten Sie den Computer neu.';

  @override
  String get updateRestartTitle =>
      'Starten Sie den Computer neu, um das Update abzuschließen';

  @override
  String get updateRestartBody =>
      'Die vorherige Version von Nearspan wurde nicht beendet. Die neue startet nach dem Neustart; bis dahin sind das VPN und das private Netzwerk aus.';

  @override
  String get restartComputer => 'Neu starten';

  @override
  String get openWithoutVpn => 'Internet ohne VPN freigeben';

  @override
  String get restartConfirmTitle => 'Computer neu starten?';

  @override
  String get restartConfirmBody =>
      'Speichern Sie zuerst Ihre Arbeit in offenen Programmen: Sie werden geschlossen.';

  @override
  String get restartFailed =>
      'Der Neustart hat nicht begonnen. Starten Sie den Computer über das Startmenü neu.';

  @override
  String get stateNoDns => 'Websites öffnen sich nicht';

  @override
  String stateNoDnsSub(String route) {
    return '$route antwortet, aber Namen von Websites werden nicht aufgelöst';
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
  String get updateOffline =>
      'Der Update-Server ist nicht erreichbar. Nearspan versucht es später erneut.';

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
  String get installIdLabel => 'Installationsnummer';

  @override
  String get installIdHint =>
      'Damit findet das Studio die Daten dieser Installation, wenn Sie um ihre Löschung bitten.';

  @override
  String get installIdOld => 'Bisherige Installationsnummer';

  @override
  String installIdOldHint(String email) {
    return 'Damit das Studio bereits Gesendetes löscht, senden Sie diese Nummer an $email. Später wird sie hier nicht mehr angezeigt.';
  }

  @override
  String get installIdCopied => 'Nummer kopiert';

  @override
  String get serverReports => 'Verbindungsstatus an den Server melden';

  @override
  String get serverReportsBody =>
      'Alle 15 Minuten meldet das Gerät dem Relay-Server, welche Routen antworten und wie schnell. Adressen von Websites, Datenmenge und die Adressen Ihrer eigenen Routen werden nicht gesendet.';

  @override
  String get consentTitle => 'Möchten Sie helfen, Nearspan zu verbessern?';

  @override
  String get consentBody =>
      'Nearspan kann anonyme Statistiken an das Studio senden: Version, System, Starts und Sitzungsdauer. Dateien, Namen und Adressen werden nie gesendet. Sie können das unter Einstellungen → Datenschutz ändern.';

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
      'Das Netzwerk verlangt eine erneute Anmeldung oder einen neuen Schlüssel.';

  @override
  String get devicesSearch => 'Geräte suchen';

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
  String get exitCheck => 'Prüfen, welche Adresse Websites sehen';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'Websites sehen die Adresse $ip ($country), Antwort in $ms ms';
  }

  @override
  String get exitVpnOff =>
      'Schalten Sie das VPN ein, um die Adresse zu prüfen.';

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
      'Hier legen Sie fest, was direkt geht oder blockiert wird. Alles andere geht über das VPN.';

  @override
  String get tourExceptionsPoints =>
      'Website, IP oder App einfügen: Der Typ wird automatisch erkannt\ndrei Aktionen: direkt, über das VPN oder blockieren\nRegelsets, eigene und die des Relays, lassen sich jeweils mit einem Schalter einschalten';

  @override
  String get tourActivityBody =>
      'Tippen Sie auf einen Eintrag, um zu sehen, warum er diesen Weg nahm, und ihn anders zu leiten. Einträge bleiben 24 Stunden auf diesem Gerät.';

  @override
  String get tourSettingsPoints =>
      'Sprache, Design und Palette\neigene Routen aus einem Link oder Abo, teilbar per QR-Code\nUpdates, das private Netzwerk und diese Tour noch einmal';

  @override
  String get tourDoneTitle => 'Startklar';

  @override
  String get tourDoneBody =>
      'Drücken Sie diesen Knopf, um das VPN einzuschalten.';

  @override
  String get tourDoneBodyNoRoutes =>
      'Um das VPN einzuschalten, fügen Sie in den Einstellungen einen Server hinzu.';

  @override
  String get tourDoneAndroid =>
      'Beim ersten Mal fragt Android nach der VPN-Erlaubnis und Nearspan nach der Benachrichtigung.';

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
  String get proxyLogin => 'Login (falls vorhanden)';

  @override
  String get proxyPassword => 'Passwort (falls vorhanden)';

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
      'Der Proxy trägt nur, was Sie ihm zuweisen: unter Ausnahmen und in „Wofür die Route ist“.';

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
      'Wenn der Server des Proxys UDP unterstützt, prüfen Sie die Adresse mit der Schaltfläche unten: Nearspan fragt ihn erneut.';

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
  String get feedbackLog => 'Debug-Protokoll anhängen';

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
      'Solange das VPN an ist, zeigt Android eine Nearspan-Benachrichtigung: So sehen Sie, dass der Schutz aktiv ist. Ohne sie funktioniert das VPN genauso.';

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
  String get speedTest => 'Latenz der Routen testen';

  @override
  String get speedSortBySpeed => 'Latenz';

  @override
  String get speedSortByOrder => 'Priorität';

  @override
  String speedUseFastest(String route) {
    return 'Schnellste fixieren: $route';
  }

  @override
  String speedPinned(String route) {
    return '$route ist fixiert. Automatischer Wechsel ist aus';
  }

  @override
  String get speedNoAnswer => 'keine Antwort';

  @override
  String get speedNeedsVpn => 'Test nur bei aktivem VPN';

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
  String get modeTitle => 'Modus bis zum Ausschalten des VPN';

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
    return 'Vertrauenswürdiges Netzwerk $network: In einem anderen Netzwerk kommt das VPN von selbst zurück. Verbinden schaltet es bis zum Netzwerkwechsel ein.';
  }

  @override
  String get trustedTitle => 'Vertrauenswürdige WLANs';

  @override
  String get trustedBody =>
      'In diesen Netzwerken pausieren VPN und Kill Switch: Der Datenverkehr läuft ungeschützt. Fügen Sie nur eigene Netzwerke mit Passwort hinzu – einem offenen Netzwerk mit gleichem Namen wird nie vertraut.';

  @override
  String get trustedHint => 'Zum Beispiel Home';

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
  String get stateRouteTaken => 'Datenverkehr läuft am VPN vorbei';

  @override
  String stateRouteTakenSub(String adapter) {
    return 'Ein anderer Adapter, $adapter, trägt den Datenverkehr, wahrscheinlich ein anderes VPN. Schalten Sie es aus, damit der Verkehr durch Nearspan geht';
  }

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
    return 'Gruppe: $name';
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
  String get groupSelectHint =>
      'Der Datenverkehr läuft nur über die Routen dieser Gruppe';

  @override
  String get groupSelect => 'Nur diese Gruppe nutzen';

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
      'Tipps zu jedem Bereich nach der ersten Einrichtung.';

  @override
  String get stateMeshOnly => 'Privates Netzwerk an';

  @override
  String get stateMeshOnlySub =>
      'Kein VPN eingerichtet · RDP zwischen Ihren Geräten funktioniert';

  @override
  String get cancel => 'Abbrechen';

  @override
  String get networkOffTitle => 'Privates Netzwerk ausschalten?';

  @override
  String get networkOffBody =>
      'Ihre Geräte erreichen diesen PC dann nicht mehr, offene RDP-Sitzungen brechen ab.';

  @override
  String get networkOffBodyMobile =>
      'Die Geräte Ihres Netzwerks sind dann nicht erreichbar, offene RDP-Sitzungen brechen ab.';

  @override
  String get networkOffConfirm => 'Netzwerk ausschalten';

  @override
  String networkSwitchTitle(String network) {
    return 'Zu $network wechseln?';
  }

  @override
  String networkSwitchBody(String from) {
    return 'Dieses Gerät verlässt $from: Die Geräte dort sind dann nicht erreichbar, offene RDP-Sitzungen brechen ab.';
  }

  @override
  String networkSwitchTo(String network) {
    return 'Zu $network wechseln';
  }

  @override
  String get networkCurrentMark => 'aktuell';

  @override
  String networkStatusUp(String network) {
    return 'Aktuell: $network · aktiv';
  }

  @override
  String networkStatusConnecting(String network) {
    return 'Aktuell: $network · verbindet…';
  }

  @override
  String networkStatusSignIn(String network) {
    return 'Aktuell: $network · Anmeldung nötig';
  }

  @override
  String get networkStatusNone => 'Derzeit kein privates Netzwerk';

  @override
  String get rdpTurnOffTitle => 'Zugriff auf diesen PC ausschalten?';

  @override
  String get rdpTurnOffBody =>
      'Ihre Geräte erreichen diesen PC dann nicht mehr über RDP, offene Sitzungen können abbrechen.';

  @override
  String rdpNotReadyTitle(String name) {
    return '$name nimmt keine Verbindungen an';
  }

  @override
  String get rdpNotReadyBody =>
      'Öffnen Sie auf jenem PC Nearspan → Geräte → „Verbindungen zu diesem PC erlauben“.';

  @override
  String get rdpConnectAnyway => 'Trotzdem verbinden';

  @override
  String get pathNoReply => 'Keine Antwort';

  @override
  String get devicesEmpty =>
      'Noch keine anderen Geräte. Installieren Sie Nearspan auf einem anderen Gerät und fügen Sie es mit einem Verbindungsschlüssel hinzu.';

  @override
  String get devicesEmptyOwn =>
      'Noch keine anderen Geräte. Installieren Sie Nearspan oder Tailscale auf einem anderen Gerät und melden Sie sich im selben Netzwerk an.';

  @override
  String devicesNoMatch(String query) {
    return 'Keine Treffer für „$query“';
  }

  @override
  String get searchClear => 'Suche leeren';

  @override
  String get rdpOnIncomplete => 'An, aber nicht ganz eingerichtet';

  @override
  String rdpChecksPassed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Alle $count Prüfungen bestanden',
      one: 'Prüfung bestanden',
    );
    return '$_temp0';
  }

  @override
  String get detailsShow => 'Details';

  @override
  String get detailsHide => 'Details ausblenden';

  @override
  String get meshAlwaysBodyMobile =>
      'Die Geräte Ihres Netzwerks bleiben auch bei ausgeschaltetem VPN erreichbar';

  @override
  String get meshStoppedMobile =>
      'Das private Netzwerk ist aus: Die Geräte Ihres Netzwerks sind nicht erreichbar.';

  @override
  String get meshTurnOn => 'Privates Netzwerk einschalten';

  @override
  String get connectVpn => 'VPN verbinden';

  @override
  String get folderExists => 'Ein Ordner mit diesem Namen existiert bereits';

  @override
  String get folderEmpty => 'Leer';

  @override
  String get folderActions => 'Ordneraktionen';

  @override
  String get folderDeleted => 'Ordner gelöscht';

  @override
  String get undo => 'Rückgängig';

  @override
  String get folderCreate => 'Ordner erstellen';

  @override
  String get rdpUnsupportedTitle => 'Verbindungen zu diesem PC';

  @override
  String get copyAddress => 'Adresse kopieren';

  @override
  String get rdpAddressCopied =>
      'Adresse kopiert: Fügen Sie sie in Windows App hinzu';

  @override
  String get rdpPhoneStepsShort =>
      'Die Adresse wird kopiert. Tippen Sie in Windows App auf „+“ → „PC hinzufügen“ und fügen Sie sie ein. Nur einmal nötig: Danach bleibt der PC in der Liste.';

  @override
  String get rdpPhoneInstall =>
      'Installieren Sie Windows App und tippen Sie erneut auf Verbinden';

  @override
  String get stateUnknown => 'Status unbekannt';

  @override
  String get stateUnknownSub => 'Keine Verbindung zum Nearspan-Dienst';

  @override
  String get stateBlocking => 'Internet gesperrt';

  @override
  String get stateHeld => 'Internet vom Kill Switch gesperrt';

  @override
  String get stateTrustedPaused => 'Pausiert';

  @override
  String get killSwitchNotOn =>
      'Der Kill Switch ist nicht aktiv: Fällt das VPN aus, läuft der Datenverkehr direkt';

  @override
  String get statTitle => 'Datenverkehr der letzten 24 Stunden';

  @override
  String statAsOf(String time) {
    return 'Stand $time';
  }

  @override
  String get quickAddHintPhone => 'Domain, Link oder IP';

  @override
  String get groupUse => 'Nutzen';

  @override
  String get groupNotAnswering => 'antwortet nicht';

  @override
  String get routesOrder => 'Reihenfolge:';

  @override
  String get routesDragOff => 'Ziehen ist aus';

  @override
  String speedTestedAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'vor $count Min. getestet',
      zero: 'gerade getestet',
    );
    return '$_temp0';
  }

  @override
  String latencyTested(int ms) {
    return 'Test: $ms ms';
  }

  @override
  String get speedFailedGeneric =>
      'Routen konnten nicht getestet werden: Der Dienst hat nicht geantwortet';

  @override
  String updateBanner(String version) {
    return 'Nearspan $version ist bereit zur Installation · das VPN wird für ein paar Sekunden unterbrochen';
  }

  @override
  String get updateInstallButton => 'Update installieren';

  @override
  String get groupsTitleShort => 'Gruppen';

  @override
  String get routesActions => 'Routenaktionen';

  @override
  String get routeMoveUp => 'Nach oben';

  @override
  String get routeMoveDown => 'Nach unten';

  @override
  String get smartFieldHintAndroid =>
      'Link, Domain, IP oder App-Paket (com.example.app)';

  @override
  String detectedNothingAndroid(String section) {
    return 'Das sieht nicht nach Website, IP oder App aus. Beispiele: youtube.com, 10.0.0.0/8, com.example.app. Eine App wählen Sie einfacher aus der Liste unter „$section“';
  }

  @override
  String get smartFieldHintNoApps => 'Link, Domain oder IP';

  @override
  String get detectedNothingNoApps =>
      'Das sieht nicht nach Website oder IP aus. Beispiele: youtube.com, 10.0.0.0/8';

  @override
  String get quickAddTitleNoApps => 'Website direkt leiten';

  @override
  String detectedSkippedNamed(int count, String list) {
    return 'nicht erkannt: $count ($list)';
  }

  @override
  String ruleAddedWhere(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'direct': 'direkt',
      'proxy': 'über VPN',
      'block': 'blockiert',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String ruleAddedWhereVia(String route) {
    return 'über VPN ($route)';
  }

  @override
  String ruleAddedOne(String value, String where) {
    return 'Hinzugefügt: $value – $where';
  }

  @override
  String rulesAddedCount(int count, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Regeln hinzugefügt – $where',
      one: '$count Regel hinzugefügt – $where',
    );
    return '$_temp0';
  }

  @override
  String rulesLeftInField(String list) {
    return 'Nicht erkannt, im Feld belassen: $list';
  }

  @override
  String exceptionsModeOff(String mode) {
    return 'Modus „$mode“: Ausnahmen und Sets wirken nicht';
  }

  @override
  String exceptionsModeBack(String mode) {
    return 'Zu „$mode“ wechseln';
  }

  @override
  String get ruleRemoved => 'Regel entfernt';

  @override
  String get ruleRemovedUndo => 'Rückgängig';

  @override
  String get ruleRouteGone => 'Route entfernt';

  @override
  String get setsOrderNote =>
      'Ihre Regeln gehen vor Sets, Ihre Sets vor denen des Relays';

  @override
  String get setsMine => 'Meine Sets';

  @override
  String get setsFromRelay => 'Vom Relay';

  @override
  String get setCopyShort => 'In meine kopieren';

  @override
  String setExportDoneIn(int count, String folder) {
    return 'Dateien gespeichert: $count. Ordner: $folder';
  }

  @override
  String setImportAddedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Sets importiert.',
      one: '$count Set importiert.',
    );
    return '$_temp0';
  }

  @override
  String setImportReplacedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Sets ersetzt.',
      one: '$count Set ersetzt.',
    );
    return '$_temp0';
  }

  @override
  String setImportSkippedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Dateien übersprungen.',
      one: '$count Datei übersprungen.',
    );
    return '$_temp0';
  }

  @override
  String get setCreate => 'Set erstellen';

  @override
  String setBadLinesAt(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Zeilen $lines: keine Domain, IP-Adresse oder App',
      one: 'Zeile $lines: keine Domain, IP-Adresse oder App',
    );
    return '$_temp0';
  }

  @override
  String setBareWord(String line, String word, String zone) {
    return 'Zeile $line: „$word“ ist keine Website und keine App. Programm: $word.exe; Android-App: com.example.app; ganze Zone: .$zone';
  }

  @override
  String setGoToLine(String line) {
    return 'Zu Zeile $line springen';
  }

  @override
  String appBypassFromSet(String name) {
    return 'aus dem Set „$name“';
  }

  @override
  String appBypassReplaceTitle(String app) {
    return 'Regel für $app ersetzen?';
  }

  @override
  String appBypassReplaceBody(String action) {
    return 'Für sie gilt jetzt die Regel „$action“. Die App verlässt das VPN, und diese Regel wird ersetzt.';
  }

  @override
  String get appBypassReplace => 'Ersetzen';

  @override
  String get trustedMore =>
      'Wer das Passwort kennt, kann eine Kopie des Netzwerks aufsetzen. In anderen Netzwerken kommt das VPN von selbst zurück. Ein Druck auf den Knopf gilt, bis das Netzwerk wechselt.';

  @override
  String trustedHerePaused(String network) {
    return '$network · VPN pausiert';
  }

  @override
  String get trustedDuplicate => 'Dieses Netzwerk ist schon in der Liste';

  @override
  String trustedRemove(String network) {
    return '$network entfernen';
  }

  @override
  String setBadLinesList(String several, String lines) {
    String _temp0 = intl.Intl.selectLogic(several, {
      'yes': 'Zeilen $lines: keine Domain, IP-Adresse oder App',
      'other': 'Zeile $lines: keine Domain, IP-Adresse oder App',
    });
    return '$_temp0';
  }

  @override
  String get notifyAllow => 'Benachrichtigungen erlauben';

  @override
  String get notifyNoThanks => 'Nein, danke';

  @override
  String get notifyAskLater =>
      'Sie können sie später in den Einstellungen einschalten.';

  @override
  String get notifySetting => 'Benachrichtigung bei aktivem VPN';

  @override
  String get notifySettingBody =>
      'Zeigt, dass der Schutz aktiv ist. Ohne sie funktioniert das VPN genauso.';

  @override
  String get tourDoneBodyConnected =>
      'Das VPN ist an: Derselbe Knopf schaltet es aus.';

  @override
  String get livePaused => 'Pausiert: VPN ist aus';

  @override
  String get liveNoService => 'Pausiert: Dienst antwortet nicht';

  @override
  String ruleNowDirect(String value) {
    return '$value geht jetzt direkt';
  }

  @override
  String ruleNowVpn(String value) {
    return '$value geht jetzt über das VPN';
  }

  @override
  String ruleExplain(String what, String way) {
    return 'Ausnahme: $what → $way';
  }

  @override
  String ruleExplainSet(String what, String way) {
    return 'Regelset $what → $way';
  }

  @override
  String get ruleExplainMesh =>
      'Adresse im privaten Netzwerk → zwischen Geräten';

  @override
  String get ruleExplainLocal => 'Lokale Adresse → direkt';

  @override
  String get ruleWayDirect => 'direkt';

  @override
  String get ruleWayVpn => 'über das VPN';

  @override
  String ruleWayRoute(String route) {
    return 'über $route';
  }

  @override
  String get ruleWayBlock => 'blockiert';

  @override
  String get whyRuleRaw => 'Zutreffende Regel:';

  @override
  String get activityClosed => 'beendet';

  @override
  String routeRemoveTitle(String name) {
    return 'Route „$name“ entfernen?';
  }

  @override
  String get routeRemoveBody =>
      'Link und Passwort lassen sich nicht wiederherstellen; Sie müssten die Route neu hinzufügen.';

  @override
  String get routeRemove => 'Route entfernen';

  @override
  String subscriptionRemoveTitle(String host) {
    return 'Abo $host entfernen?';
  }

  @override
  String subscriptionRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Seine $count Routen werden ebenfalls entfernt.',
      one: 'Seine Route wird ebenfalls entfernt.',
      zero: 'Es enthält derzeit keine Routen.',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionRemove => 'Abo entfernen';

  @override
  String get moreActions => 'Weitere Aktionen';

  @override
  String get autoConnectBodyMobile =>
      'Nearspan verbindet sich von selbst nach einem Neustart des Telefons und nach Störungen';

  @override
  String get killSwitchBodyMobile =>
      'Fallen alle Routen aus, bleibt das Internet gesperrt, bis das VPN zurück ist. Wenn aus, läuft der Datenverkehr so lange direkt und ungeschützt.';

  @override
  String get aboutPrivacy => 'Datenschutz';

  @override
  String get aboutLegal => 'Rechtliche Hinweise';

  @override
  String get privacyPolicyLink => 'Datenschutzerklärung';

  @override
  String updateInstalledLine(String version) {
    return 'Sie haben $version';
  }

  @override
  String updateCheckedAt(String time) {
    return 'geprüft um $time';
  }

  @override
  String updateCheckedOn(String date) {
    return 'geprüft am $date';
  }

  @override
  String get updateNotesMore => 'Mehr lesen';

  @override
  String get updateNotesLess => 'Weniger anzeigen';

  @override
  String get agentsAccess => 'Agentenzugriff';

  @override
  String get agentsReadOnly => 'Agenten sehen nur zu';

  @override
  String get agentsMayChange => 'Agenten dürfen Einstellungen ändern';

  @override
  String get agentsChoiceNote =>
      'Bereits verbundene Agenten behalten ihren Zugriff: Verbinden Sie sie neu, um ihn zu ändern.';

  @override
  String get agentsClient => 'Client';

  @override
  String get agentsAnyClient => 'Jeder Client';

  @override
  String get agentsCommandHint =>
      'Jeder MCP-Client startet den Server mit diesem Befehl (stdio).';

  @override
  String get agentsJsonHint =>
      'Oder fügen Sie dies in die MCP-Konfiguration des Clients ein: Die meisten verstehen dieses Format.';

  @override
  String agentsCursorHint(String file) {
    return 'Fügen Sie dies in $file ein.';
  }

  @override
  String agentsVsCodeHint(String file, String command) {
    return 'Fügen Sie dies in $file eines Projekts ein oder über $command in die Benutzerkonfiguration.';
  }

  @override
  String get debugLogTitle => 'Debug-Protokoll';

  @override
  String get debugLogOpen => 'Debug-Protokoll öffnen';

  @override
  String get debugLogBody =>
      'Ein ausführliches Protokoll des Nearspan-Dienstes zur Fehlersuche. Es enthält Adressen, Routen und Gerätenamen – teilen Sie es nur mit Personen, denen Sie vertrauen. Mit Feedback gesendet, wird es vorher bereinigt.';

  @override
  String get logUnavailable =>
      'Der Nearspan-Dienst antwortet nicht, daher ist das Protokoll nicht verfügbar. Starten Sie die App oder den Computer neu.';

  @override
  String get logUnavailableMobile =>
      'Der Nearspan-Dienst antwortet nicht, daher ist das Protokoll nicht verfügbar. Starten Sie die App oder das Telefon neu.';

  @override
  String get refresh => 'Aktualisieren';

  @override
  String get feedbackLogUnavailable =>
      'Protokoll nicht verfügbar: Der Nearspan-Dienst antwortet nicht.';

  @override
  String get feedbackMessageLabel => 'Nachricht';

  @override
  String get feedbackSendHint => 'Schreiben Sie eine Nachricht';

  @override
  String get customRoutesFormatsTitle => 'Was kann ich einfügen?';

  @override
  String get customRoutesFormats =>
      '• VLESS-, Hysteria-, Trojan-, VMess-, TUIC- und SS-Links\n• ein Amnezia-Schlüssel (vpn://)\n• eine WireGuard- oder AmneziaWG-Konfiguration\n• eine sing-box-, Hiddify-, Xray- oder Clash-Konfiguration\n• eine Abo-URL\n• ein gekaufter Proxy: ein socks5://- oder http://-Link, eine Zeile wie host:port:login:password oder die Schaltfläche „Proxy hinzufügen“';

  @override
  String get routeSetsTitle => 'Website-Sets über diese Route';

  @override
  String relayDeviceLine(String name, String server) {
    return 'Dieses Gerät: $name · Relay $server';
  }

  @override
  String relayDeviceId(String id) {
    return 'Geräte-ID: $id';
  }

  @override
  String shareSubscriptionFailing(String error) {
    return 'Das Abo wird derzeit nicht aktualisiert ($error). Möglicherweise funktioniert der Link nicht mehr.';
  }

  @override
  String get homeOpenDevices => 'Geräte öffnen';

  @override
  String get errAdminRequired =>
      'Das kann nur ein Administrator dieses Computers. Melden Sie sich als Administrator an und versuchen Sie es erneut.';

  @override
  String deviceMovedTo(String device, String folder) {
    return '$device in den Ordner $folder verschoben';
  }

  @override
  String deviceMovedOut(String device) {
    return '$device ist jetzt in keinem Ordner';
  }

  @override
  String get folderDropOut =>
      'Hier ablegen, um das Gerät aus dem Ordner zu nehmen';

  @override
  String crashTitle(String product) {
    return '$product wurde wegen eines Fehlers beendet';
  }

  @override
  String get crashBody =>
      'Ein Bericht hilft, ihn zu beheben. Vor dem Senden können Sie sehen, was er enthält.';

  @override
  String get crashShow => 'Bericht anzeigen';

  @override
  String get crashSend => 'Bericht senden';

  @override
  String get crashSkip => 'Nicht senden';

  @override
  String get crashReportsLabel => 'Absturzberichte';

  @override
  String get crashAsk => 'Vor dem Senden fragen';

  @override
  String get crashAlways => 'Immer senden';

  @override
  String get crashNever => 'Nie senden';

  @override
  String crashReportSent(String id) {
    return 'Bericht gesendet. Nummer: $id.';
  }

  @override
  String get crashReportFailed =>
      'Der Bericht konnte nicht gesendet werden. Er bleibt gespeichert: Die App bietet ihn beim nächsten Start erneut an.';

  @override
  String get crashReportsBody =>
      'Wenn Nearspan wegen eines Fehlers beendet wird, bietet die App beim nächsten Start an, einen Bericht zu senden. Namen und Adressen sind aus seinem Protokoll entfernt.';

  @override
  String get crashReportView => 'Absturzbericht';

  @override
  String get dataTitle => 'Ihre Daten';

  @override
  String get dataBody =>
      'Eine Kopie von allem, was Nearspan auf diesem Gerät speichert, als JSON-Datei: Routen mit ihren Links, Abos, Regelsets, Einstellungen und Absturzberichte. Löschen entfernt all das wie bei einer Neuinstallation.';

  @override
  String get dataExport => 'Kopie speichern';

  @override
  String get dataErase => 'Meine Daten löschen';

  @override
  String get dataEraseTitle => 'Ihre Daten löschen?';

  @override
  String get dataEraseBody =>
      'Das VPN wird ausgeschaltet, dieses Gerät verlässt das Relay, und Ihre Routen, Abos, Regelsets, Ordner, vertrauenswürdigen Netzwerke, Einstellungen, Protokolle und Absturzberichte werden gelöscht. Das lässt sich nicht rückgängig machen. Wenn Sie eine Kopie brauchen könnten, speichern Sie sie zuerst.';

  @override
  String get dataEraseConfirm => 'Löschen';

  @override
  String dataSaved(String path) {
    return 'Kopie gespeichert: $path';
  }

  @override
  String get dataSavedHere => 'Kopie gespeichert';

  @override
  String dataSaveFailed(String reason) {
    return 'Die Datei konnte nicht gespeichert werden: $reason';
  }

  @override
  String get dataErased => 'Ihre Daten wurden gelöscht';

  @override
  String get devicesSort => 'Sortieren';

  @override
  String get devicesSortName => 'Nach Name';

  @override
  String get devicesSortOnline => 'Online zuerst';

  @override
  String get devicesSortOs => 'Nach System';

  @override
  String get filterOnline => 'Online';

  @override
  String get devicesFavorites => 'Favoriten';

  @override
  String get devicesAll => 'Alle Geräte';

  @override
  String get favoriteAdd => 'Zu Favoriten hinzufügen';

  @override
  String get favoriteRemove => 'Aus Favoriten entfernen';

  @override
  String get deviceActions => 'Geräteaktionen';

  @override
  String get deviceEdit => 'Name und Notiz';

  @override
  String deviceEditBody(String device) {
    return 'Eigener Name und Notiz sind nur auf diesem Gerät zu sehen. Name im Netzwerk: $device.';
  }

  @override
  String get deviceLabel => 'Eigener Name';

  @override
  String get deviceNote => 'Notiz';

  @override
  String get deviceGroups => 'Gruppen';

  @override
  String deviceGroupsFor(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Gruppen für $count Geräte',
      one: 'Gruppen für $count Gerät',
    );
    return '$_temp0';
  }

  @override
  String get deviceGroupNew => 'Neue Gruppe';

  @override
  String get deviceGroupExists => 'Eine Gruppe mit diesem Namen gibt es schon';

  @override
  String get deviceGroupsManage => 'Gruppen bearbeiten';

  @override
  String get deviceGroupsCreate => 'Gruppe anlegen';

  @override
  String get deviceGroupsTitle => 'Gerätegruppen';

  @override
  String get deviceGroupsBody =>
      'Eine Gruppe ist eine Markierung: Ein Gerät kann in mehreren sein. Wählen Sie eine Gruppe über der Liste, um nur ihre Geräte zu sehen.';

  @override
  String get deviceGroupsEmpty =>
      'Noch keine Gruppen. Eine Gruppe ist eine Markierung: Ein Gerät kann in mehreren sein, etwa Büro und Server.';

  @override
  String get deviceGroupName => 'Gruppenname';

  @override
  String get deviceGroupRename => 'Gruppe umbenennen';

  @override
  String get deviceGroupDelete => 'Gruppe löschen';

  @override
  String deviceGroupDeleted(String group) {
    return 'Gruppe $group gelöscht';
  }

  @override
  String deviceGroupSize(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Geräte',
      one: '$count Gerät',
    );
    return '$_temp0';
  }

  @override
  String get copyName => 'Netzwerknamen kopieren';

  @override
  String get nameCopied => 'Name kopiert';

  @override
  String get addressCopied => 'Adresse kopiert';

  @override
  String get deviceSelect => 'Auswählen';

  @override
  String get deviceUnselect => 'Auswahl aufheben';

  @override
  String selectedCount(int count) {
    return '$count ausgewählt';
  }

  @override
  String get selectAll => 'Alle auswählen';

  @override
  String get selectionClear => 'Auswahl aufheben';

  @override
  String devicesMovedTo(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Geräte in den Ordner $folder verschoben',
      one: '$count Gerät in den Ordner $folder verschoben',
    );
    return '$_temp0';
  }

  @override
  String devicesMovedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Geräte sind jetzt in keinem Ordner',
      one: '$count Gerät ist jetzt in keinem Ordner',
    );
    return '$_temp0';
  }

  @override
  String get devicesNoFilterMatch => 'Kein Gerät passt zu diesen Filtern';

  @override
  String get filtersReset => 'Filter zurücksetzen';

  @override
  String get folderEmptyHint =>
      'Ziehen Sie ein Gerät hierher oder wählen Sie „In Ordner verschieben“ in seinem Menü';

  @override
  String moveDevicesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count Geräte verschieben',
      one: '$count Gerät verschieben',
    );
    return '$_temp0';
  }

  @override
  String get statePinnedDown => 'Fixierte Route antwortet nicht';

  @override
  String statePinnedDownSub(String route) {
    return '$route ist fixiert, deshalb geht nichts durch das VPN. Zurück zu Auto, um eine andere Route zu nutzen.';
  }

  @override
  String get vpnStartFailed => 'Das VPN wurde nicht gestartet.';

  @override
  String get errCoreTimeout =>
      'Der Nearspan-Dienst hat nicht rechtzeitig geantwortet. Versuchen Sie es noch einmal.';

  @override
  String get errCoreLost =>
      'Die Verbindung zum Nearspan-Dienst ist abgebrochen. Versuchen Sie es noch einmal.';

  @override
  String get errServerModeRequired =>
      'Dieser Schlüssel ist für Server. Erstellen Sie im Panel des Relays einen normalen Verbindungsschlüssel für dieses Gerät.';

  @override
  String get errServerKeySpent =>
      'Der Serverschlüssel ist abgelaufen, widerrufen oder aufgebraucht. Erstellen Sie im Panel des Relays einen neuen.';

  @override
  String get errMeshRulesExternal =>
      'Dieses Relay nimmt noch keine Server auf: Sein Panel verwaltet die Zugriffsregeln des privaten Netzes nicht.';

  @override
  String get errServerNameShared =>
      'Ein anderer Nutzer des Relays hat denselben Namen im privaten Netz. Die Administration muss einen der beiden umbenennen.';

  @override
  String get errServerMode =>
      'Nearspan läuft auf diesem Computer im Servermodus: Das VPN und seine Routen werden hier nicht verwendet.';

  @override
  String get errMachineCopied =>
      'Dieser Computer ist eine Kopie eines anderen. Fügen Sie ihn dem Relay mit einem eigenen Schlüssel neu hinzu.';

  @override
  String get consentLater => 'Weiter, später fragen';

  @override
  String get enrollWaiting =>
      'Verbindung wird hergestellt. Das kann bis zu anderthalb Minuten dauern.';

  @override
  String get reasonNoConnection => 'keine Verbindung zum Server';

  @override
  String reasonServerCode(String code) {
    return 'der Server antwortete mit Fehler $code';
  }

  @override
  String get retry => 'Erneut versuchen';

  @override
  String setSavedNoRoute(String error) {
    return 'Das Set ist gespeichert, aber seine Route wurde nicht gesetzt. $error';
  }

  @override
  String get appsReadFailed =>
      'Die Liste der Apps konnte nicht gelesen werden.';

  @override
  String get activityFilterEmpty => 'Keine Verbindungen für diesen Filter.';

  @override
  String get activityShowAll => 'Alle anzeigen';

  @override
  String activityNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count neue Einträge',
      one: '$count neuer Eintrag',
    );
    return '$_temp0';
  }

  @override
  String activityCut(int count) {
    return 'Angezeigt werden die letzten $count Einträge';
  }

  @override
  String activityAppsCut(int count) {
    return 'Angezeigt werden die $count Apps mit dem meisten Datenverkehr';
  }

  @override
  String keyValidUntil(String time) {
    return 'Gültig bis $time';
  }

  @override
  String get keyExpired =>
      'Dieser Schlüssel ist abgelaufen. Schließen Sie das Fenster und erstellen Sie einen neuen.';

  @override
  String get ruleGroupGone => 'Gruppe entfernt';
}
