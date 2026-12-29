// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for French (`fr`).
class AppLocalizationsFr extends AppLocalizations {
  AppLocalizationsFr([String locale = 'fr']) : super(locale);

  @override
  String get appTitle => 'Nearspan';

  @override
  String get navHome => 'Accueil';

  @override
  String get navDevices => 'Appareils';

  @override
  String get navExceptions => 'Exceptions';

  @override
  String get navActivity => 'Activité';

  @override
  String get navSettings => 'Paramètres';

  @override
  String get stateProtected => 'Protégé';

  @override
  String statePrimarySub(String route) {
    return 'Route principale · $route';
  }

  @override
  String get stateReserve => 'Protégé · secours';

  @override
  String stateReserveSub(String route, int minutes) {
    return '$route · principale coupée depuis $minutes min — on vérifie';
  }

  @override
  String get stateReconnecting => 'Reconnexion…';

  @override
  String stateReconnectingSub(int attempt, int seconds) {
    return 'Tentative $attempt · suivante dans $seconds s';
  }

  @override
  String get stateStarting => 'Connexion…';

  @override
  String get stateStartingSub => 'Vérification des routes';

  @override
  String get stateStartingNow => 'Démarrage du VPN';

  @override
  String get statePinned => 'Protégé · manuel';

  @override
  String statePinnedSub(String route) {
    return 'Route $route épinglée';
  }

  @override
  String get stateOff => 'Déconnecté';

  @override
  String get stateOffSub => 'Appuyez sur Se connecter pour activer le VPN';

  @override
  String get connect => 'Se connecter';

  @override
  String get disconnect => 'Se déconnecter';

  @override
  String get routesTitle => 'Routes';

  @override
  String get routesAuto => 'Auto · par priorité';

  @override
  String get routesPinnedHint => 'Épinglée manuellement';

  @override
  String get routeActive => 'active';

  @override
  String get routeReady => 'prête';

  @override
  String get routeDown => 'en panne';

  @override
  String get routeChecking => 'vérification';

  @override
  String get routeIdle => 'inutilisée';

  @override
  String get routePin => 'Épingler';

  @override
  String get routeUnpin => 'Revenir en auto';

  @override
  String get routeSwitchHint => 'Passer à cette route';

  @override
  String latencyMs(int ms) {
    return '$ms ms';
  }

  @override
  String get statVpn => 'Via le VPN';

  @override
  String get statDirect => 'Direct';

  @override
  String get statMesh => 'Entre appareils';

  @override
  String get statWindow => 'sur les dernières 24 heures';

  @override
  String get quickAddTitle => 'Envoyer un site ou une app en direct';

  @override
  String get quickAddHint => 'Domaine, lien, IP ou app (.exe)';

  @override
  String get add => 'Ajouter';

  @override
  String ruleAdded(String value, String action) {
    return 'C’est fait : $value → $action';
  }

  @override
  String get recentEvents => 'Événements récents';

  @override
  String get openActivity => 'Ouvrir l’activité';

  @override
  String get noEvents => 'Tout est calme pour l’instant';

  @override
  String eventSwitched(String from, String to) {
    return 'Basculé : $from → $to';
  }

  @override
  String get eventAllDown => 'Aucune route ne répond — reconnexion';

  @override
  String get eventRefresh => 'Mise à jour des paramètres depuis le serveur';

  @override
  String get eventNetwork => 'Réseau changé — revérification des routes';

  @override
  String get coreNotRunningTitle => 'Le service Nearspan n’est pas lancé';

  @override
  String get coreNotRunningBody =>
      'L’app ne peut pas joindre le cœur du client. Lancez le service Nearspan et patientez quelques secondes.';

  @override
  String get coreNotAnsweringTitle => 'Le service Nearspan ne répond pas';

  @override
  String get coreNotAnsweringBody =>
      'Le service tourne mais ne donne pas son état : ce que l’écran affiche peut être dépassé. Redémarrez le service Nearspan ou l’ordinateur.';

  @override
  String get stateResetNotice =>
      'Une partie des données enregistrées était endommagée et n’a pas pu être lue. Nearspan a démarré sans elle et en a gardé une copie pour le support. Vérifiez vos paramètres et vos routes.';

  @override
  String get exceptionsSubtitle =>
      'Ce qui passe en direct, via le VPN ou est bloqué. Tout le reste passe par le VPN';

  @override
  String get smartFieldLabel => 'Ajouter une exception';

  @override
  String get smartFieldHint => 'Lien, domaine, IP ou programme (steam.exe)';

  @override
  String get detectedEmpty =>
      'Le type est détecté automatiquement : site, IP ou app';

  @override
  String detectedSite(String value) {
    return 'Site $value et tous ses sous-domaines';
  }

  @override
  String detectedIp(String value) {
    return 'Adresse IP ou sous-réseau $value';
  }

  @override
  String detectedApp(String value) {
    return 'App $value';
  }

  @override
  String get detectedNothing =>
      'Ceci ne ressemble ni à un site, ni à une IP, ni à une app. Exemples : youtube.com, 10.0.0.0/8, steam.exe';

  @override
  String get actionDirect => 'Direct';

  @override
  String get actionProxy => 'Via le VPN';

  @override
  String get actionBlock => 'Bloquer';

  @override
  String get presetsTitle => 'Ensembles';

  @override
  String get appBypassTitle => 'Apps hors du VPN';

  @override
  String get appBypassBody =>
      'Certaines apps refusent de fonctionner quand elles voient un VPN. Les apps choisies ici utilisent le réseau habituel et ne remarquent pas le VPN.';

  @override
  String get appBypassPick => 'Choisir des apps';

  @override
  String get appBypassSearch => 'Trouver une app';

  @override
  String presetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entrées',
      one: '$count entrée',
    );
    return '$_temp0';
  }

  @override
  String get setsEmpty =>
      'Un ensemble est une liste de sites, d’adresses et d’apps avec une seule action : en direct, via le VPN ou bloqué. Il n’y en a pas encore : créez-en un ou importez des fichiers d’ensembles.';

  @override
  String get setNew => 'Nouvel ensemble';

  @override
  String get setImport => 'Importer';

  @override
  String get setExport => 'Exporter';

  @override
  String get fileTypeAll => 'Tous les fichiers';

  @override
  String get setFromRelay => 'Du relais';

  @override
  String get setMine => 'Mon ensemble';

  @override
  String get setCopy => 'Copier dans mes ensembles';

  @override
  String get setEditTitle => 'Modifier l’ensemble';

  @override
  String get setDelete => 'Supprimer l’ensemble';

  @override
  String setDeleteTitle(String name) {
    return 'Supprimer l’ensemble $name ?';
  }

  @override
  String get setDeleteBody =>
      'Ses sites et adresses reprennent la route habituelle. C’est irréversible. Pour en garder une copie, utilisez d’abord Exporter.';

  @override
  String get delete => 'Supprimer';

  @override
  String get setName => 'Nom';

  @override
  String get setAction => 'Action';

  @override
  String get setEntries => 'Sites, adresses et apps';

  @override
  String get setEntriesHint =>
      'Un domaine, une adresse IP ou une app par ligne';

  @override
  String setCount(int count) {
    return 'Entrées : $count';
  }

  @override
  String setBadLines(String lines) {
    return 'Ni domaine, ni adresse IP, ni app, lignes : $lines';
  }

  @override
  String get setNameRequired => 'Saisissez un nom';

  @override
  String setNameTooLong(int max) {
    return '$max caractères au maximum';
  }

  @override
  String get setEmptyEntries =>
      'Ajoutez au moins un domaine, une adresse IP ou une app';

  @override
  String setTooMany(int max) {
    return 'Un ensemble contient au plus $max entrées';
  }

  @override
  String errSetLimit(int max) {
    return 'Vous avez déjà le nombre maximal d’ensembles : $max';
  }

  @override
  String errSetTotal(int max) {
    return 'Tous les ensembles réunis contiennent au plus $max entrées';
  }

  @override
  String errSetEntry(String entry) {
    return 'Ni domaine, ni adresse IP, ni app : $entry';
  }

  @override
  String get errSetNotFound => 'Cet ensemble n’existe plus';

  @override
  String get errSetRelayGone => 'Le relais n’a plus cet ensemble';

  @override
  String get errSetSchema => 'Ce n’est pas un fichier d’ensemble Nearspan';

  @override
  String get errSetId =>
      'L’identifiant de l’ensemble dans le fichier n’est pas valide';

  @override
  String get errSetDuplicate => 'Un autre fichier contient le même ensemble';

  @override
  String get errSetAction => 'Action inconnue';

  @override
  String get errSetName => 'Le nom doit compter de 1 à 80 caractères';

  @override
  String get errSetFileTooLarge => 'Le fichier dépasse 2 Mo';

  @override
  String get errSetFileUnreadable => 'Impossible de lire le fichier';

  @override
  String get errSetFileJson =>
      'Le fichier est endommagé ou n’est pas un ensemble';

  @override
  String get setImportConfirmTitle => 'Remplacer les ensembles ?';

  @override
  String get setImportConfirmBody =>
      'Ces ensembles sont déjà sur cet appareil. Les fichiers vont les remplacer :';

  @override
  String get setImportReplace => 'Remplacer';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return 'Ajoutés : $added. Mis à jour : $updated. Ignorés : $skipped.';
  }

  @override
  String get setImportNone => 'Aucun fichier d’ensemble trouvé';

  @override
  String setExportDone(int count) {
    return 'Fichiers enregistrés : $count';
  }

  @override
  String setCopied(String name) {
    return 'Copié dans vos ensembles : $name';
  }

  @override
  String get routeSetBody =>
      'Les sites de cet ensemble sortent par cette route.';

  @override
  String get yourRules => 'Vos règles';

  @override
  String get noRules => 'Pas encore de règles à vous';

  @override
  String removeRule(String value) {
    return 'Supprimer la règle $value';
  }

  @override
  String get kindSite => 'Site';

  @override
  String get kindIp => 'IP';

  @override
  String get kindApp => 'App';

  @override
  String get activitySubtitle =>
      'Quelle app va où, par quel chemin et pourquoi';

  @override
  String get live => 'En direct';

  @override
  String get filterAll => 'Tout';

  @override
  String get viewConnections => 'Connexions';

  @override
  String get viewApps => 'Par app';

  @override
  String get pathDirect => 'Direct';

  @override
  String get pathMesh => 'Entre appareils';

  @override
  String pathVpn(String route) {
    return 'VPN · $route';
  }

  @override
  String get whyDefault =>
      'Règle par défaut : tout ce qui n’est pas en exception passe par le VPN';

  @override
  String whyRule(String rule) {
    return 'Règle appliquée : $rule';
  }

  @override
  String get inProgress => 'en cours';

  @override
  String get unknownApp => 'Système';

  @override
  String get noConnections => 'Pas encore de connexions';

  @override
  String sendDirect(String dest) {
    return 'Envoyer $dest en direct';
  }

  @override
  String sendVpn(String dest) {
    return 'Envoyer $dest via le VPN';
  }

  @override
  String get privacyNote =>
      'Le journal reste uniquement sur cet appareil, pendant 24 heures.';

  @override
  String get devicesSubtitle => 'Votre réseau privé';

  @override
  String thisDevice(String name) {
    return 'Cet ordinateur · $name';
  }

  @override
  String get allowRdp => 'Autoriser les connexions à ce PC';

  @override
  String get allowRdpBody =>
      'Par RDP, depuis vos appareils uniquement. Le port reste fermé à Internet et au réseau local.';

  @override
  String get settingsLanguage => 'Langue';

  @override
  String get languageSystem => 'Comme le système';

  @override
  String get settingsAppearance => 'Apparence';

  @override
  String get themeModeLabel => 'Thème';

  @override
  String get themeSystem => 'Comme le système';

  @override
  String get themeDark => 'Sombre';

  @override
  String get themeLight => 'Clair';

  @override
  String get paletteLabel => 'Palette';

  @override
  String get killSwitch => 'Kill switch';

  @override
  String get killSwitchBody =>
      'Si toutes les routes tombent, Internet reste coupé jusqu’au retour du VPN. Le réseau local et RDP continuent de fonctionner. Désactivé, le trafic passe entre-temps en direct, sans protection.';

  @override
  String version(String version) {
    return 'Version $version';
  }

  @override
  String get welcomeTitle => 'Bienvenue';

  @override
  String get welcomeBody =>
      'Choisissez une langue. Vous pouvez la changer à tout moment dans les Paramètres.';

  @override
  String get next => 'Suivant';

  @override
  String get back => 'Retour';

  @override
  String get enrollTitle => 'Ajoutez cet appareil à votre relais';

  @override
  String get enrollBody =>
      'Saisissez l’adresse du serveur de votre relais et une clé de connexion. Les deux viennent du panneau du relais ou de n’importe lequel de vos appareils avec Nearspan : Appareils → Ajouter un appareil. Un lien qui contient les deux remplit les deux champs d’un coup.';

  @override
  String get enrollButton => 'Ajouter au relais';

  @override
  String get doneTitle => 'Tout est prêt';

  @override
  String get doneBody =>
      'L’appareil est ajouté. Les routes sont configurées automatiquement.';

  @override
  String get startUsing => 'Se connecter';

  @override
  String unitB(String n) {
    return '$n o';
  }

  @override
  String unitKB(String n) {
    return '$n Ko';
  }

  @override
  String unitMB(String n) {
    return '$n Mo';
  }

  @override
  String unitGB(String n) {
    return '$n Go';
  }

  @override
  String devicesCount(int online, int total) {
    return '$online sur $total en ligne';
  }

  @override
  String get meshStopped =>
      'Le réseau privé est désactivé : vos appareils ne peuvent pas joindre ce PC.';

  @override
  String get deviceOnline => 'en ligne';

  @override
  String get deviceOffline => 'hors ligne';

  @override
  String get deviceThis => 'ce PC';

  @override
  String pathDirectMs(int ms) {
    return 'Direct · $ms ms';
  }

  @override
  String pathRelayMs(String relay, int ms) {
    return '$ms ms · via relais ($relay)';
  }

  @override
  String pathFailed(String error) {
    return 'Pas de connexion : $error';
  }

  @override
  String get checkPath => 'Vérifier la connexion';

  @override
  String get connectRdp => 'Se connecter';

  @override
  String get rdpOn => 'Activé · le port est ouvert à vos appareils uniquement';

  @override
  String rdpPeerSignIn(String user) {
    return 'Connectez-vous en tant que $user avec le mot de passe de ce compte Windows (un code PIN ne marchera pas)';
  }

  @override
  String get rdpPeerSignInUnknown =>
      'Connectez-vous avec le compte Windows de cet ordinateur et son mot de passe (un code PIN ne marchera pas)';

  @override
  String get rdpPeerNotReady =>
      'Ce PC n’accepte pas les connexions. Sur celui-ci : Nearspan → Appareils → « Autoriser les connexions à ce PC ».';

  @override
  String rdpPeerNoPassword(String user) {
    return 'Le compte $user n’a pas de mot de passe : Windows ne le laissera pas se connecter à distance. Définissez un mot de passe sur cet ordinateur.';
  }

  @override
  String get rdpNoPassword =>
      'Votre compte Windows n’a pas de mot de passe : il ne peut pas se connecter à distance. Définissez un mot de passe dans les Paramètres Windows.';

  @override
  String get rdpOff => 'Désactivé · personne ne peut se connecter à ce PC';

  @override
  String rdpUnsupported(String edition) {
    return 'Windows $edition ne peut pas accepter de connexions RDP entrantes. Vous pouvez toujours vous connecter depuis ce PC à d’autres.';
  }

  @override
  String get rdpBuiltinOpen =>
      'Les règles intégrées de Windows laissent entrer RDP depuis n’importe quelle adresse, pas seulement depuis vos appareils.';

  @override
  String get rdpCloseBuiltin => 'N’autoriser que mes appareils';

  @override
  String get rdpSignInHint =>
      'Connectez-vous avec le mot de passe de votre compte Windows : un code PIN ne marche pas pour RDP.';

  @override
  String get enrollCodeLabel => 'Clé de connexion';

  @override
  String get enrollServerLabel => 'Adresse du serveur';

  @override
  String get enrollServerRequired => 'Saisissez l’adresse du serveur';

  @override
  String get enrollKeyRequired => 'Saisissez la clé de connexion';

  @override
  String get errInvalidCode =>
      'La clé de connexion est erronée ou expirée — demandez-en une nouvelle';

  @override
  String errKeyNotOnServer(String server) {
    return 'La clé de connexion n’a pas fonctionné sur $server : elle est erronée, expirée ou émise par un autre serveur. Vérifiez l’adresse et la clé, ou demandez une nouvelle clé.';
  }

  @override
  String errServerUnreachable(String server) {
    return 'Impossible de joindre $server. Vérifiez l’adresse et la connexion Internet, puis réessayez.';
  }

  @override
  String get errInvalidServer =>
      'Ce n’est pas une adresse de serveur. Saisissez un nom de domaine ou une adresse IP, par exemple relay.example.com.';

  @override
  String get errInvalidLink =>
      'Le lien contient une adresse non valide. Copiez à nouveau le lien, ou saisissez l’adresse du serveur et la clé.';

  @override
  String get linkEnrolledTitle => 'Cet appareil est déjà ajouté';

  @override
  String linkEnrolledBody(String server) {
    return 'Il est connecté au relais $server : le lien n’a donc pas été utilisé et rien n’a changé. Pour déplacer cet appareil vers un autre relais, appuyez d’abord sur « Quitter le relais » dans les Paramètres, puis rouvrez le lien.';
  }

  @override
  String get linkUnreadable =>
      'Ce lien ne permet pas de se connecter. Copiez à nouveau le lien depuis le panneau du relais, ou saisissez l’adresse du serveur et la clé.';

  @override
  String get errRateLimited => 'Trop de tentatives — patientez 15 minutes';

  @override
  String get errInactive =>
      'Le compte n’est pas actif — contactez votre administrateur';

  @override
  String get errDeviceLimit =>
      'Limite d’appareils atteinte — révoquez un ancien appareil dans le panneau';

  @override
  String get errPanelUnavailable =>
      'Le serveur est injoignable — vérifiez Internet et réessayez';

  @override
  String get errRevoked =>
      'Cet appareil a été révoqué. Saisissez une nouvelle clé de connexion pour le reconnecter.';

  @override
  String errGeneric(String error) {
    return 'Ça n’a pas marché : $error';
  }

  @override
  String get addDevice => 'Ajouter un appareil';

  @override
  String get addDeviceTitle => 'Clé de connexion pour un nouvel appareil';

  @override
  String get addDeviceBody =>
      'Installez Nearspan sur le nouvel appareil et saisissez-y l’adresse du serveur et cette clé, ou collez-y le lien. La clé ne sert qu’une fois et expire dans 10 minutes.';

  @override
  String get copyServer => 'Copier l’adresse du serveur';

  @override
  String get copyKey => 'Copier la clé';

  @override
  String get close => 'Fermer';

  @override
  String get dialogUnsavedTitle => 'Fermer sans enregistrer ?';

  @override
  String get dialogUnsavedBody =>
      'Ce que vous avez saisi dans cette fenêtre sera perdu.';

  @override
  String get dialogUnsavedKeep => 'Continuer la saisie';

  @override
  String get dialogUnsavedDiscard => 'Fermer sans enregistrer';

  @override
  String get refreshConfig => 'Mettre à jour les paramètres depuis le serveur';

  @override
  String get configUpdated => 'Paramètres mis à jour';

  @override
  String get configUnchanged => 'Les paramètres sont déjà à jour';

  @override
  String get enterNewCode => 'Saisir une nouvelle clé de connexion';

  @override
  String deviceIdentity(String id, String server) {
    return 'Appareil $id · $server';
  }

  @override
  String get stateRetrying => 'Pas de connexion';

  @override
  String stateRetryingSub(int seconds) {
    return 'Nouvel essai dans $seconds s';
  }

  @override
  String get autoConnect => 'Se connecter automatiquement';

  @override
  String get autoConnectBody =>
      'Nearspan se connecte tout seul au démarrage de l’ordinateur et après une panne';

  @override
  String get launchAtLogin =>
      'Démarrer dans la zone de notification à l’ouverture de session';

  @override
  String get launchAtLoginBody =>
      'Nearspan démarre réduit dans son icône de la zone de notification à l’ouverture de session.';

  @override
  String get customRoutesTitle => 'Vos propres routes';

  @override
  String get customRoutesBody =>
      'Si les routes du relais sont injoignables (par exemple, avec des listes blanches), Nearspan passe aux vôtres. Collez un lien, une clé, une config ou une URL d’abonnement.';

  @override
  String get customRoutesHint => 'vless://… ou https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return 'Routes ajoutées : $count';
  }

  @override
  String get customRoutesEmpty =>
      'Aucune route à vous — seules celles du relais sont utilisées';

  @override
  String get routeCustomBadge => 'à vous';

  @override
  String get subscriptionsTitle => 'Abonnements';

  @override
  String subscriptionInfo(int count, String time) {
    return 'Routes : $count · mis à jour $time';
  }

  @override
  String subscriptionError(String error) {
    return 'Échec de la mise à jour : $error';
  }

  @override
  String get refreshSubscriptions => 'Actualiser les abonnements';

  @override
  String get remove => 'Retirer';

  @override
  String detectedMany(int count) {
    return 'Reconnus : $count';
  }

  @override
  String detectedSkipped(int count) {
    return 'non reconnus : $count';
  }

  @override
  String rulesAdded(int count, String action) {
    return 'C’est fait : $count → $action';
  }

  @override
  String get smartFieldBulkHint =>
      'Vous pouvez coller toute une liste — séparée par des virgules, des espaces ou des retours à la ligne';

  @override
  String get rdpSetup => 'Configurer l’accès à distance';

  @override
  String get rdpSetupBody =>
      'En un clic : active le Bureau à distance et NLA, démarre le service, ouvre le pare-feu à vos appareils uniquement et autorise votre compte à se connecter.';

  @override
  String get rdpRepair => 'Réparer';

  @override
  String get rdpTurnOff => 'Désactiver l’accès';

  @override
  String get rdpDone =>
      'C’est fait — vos appareils peuvent maintenant se connecter à ce PC';

  @override
  String get rdpCheckEnabled => 'Le Bureau à distance est activé';

  @override
  String get rdpCheckNla => 'NLA activée';

  @override
  String get rdpCheckService => 'Le service Bureau à distance est lancé';

  @override
  String get rdpCheckFirewall =>
      'Pare-feu : RDP depuis vos appareils uniquement';

  @override
  String get rdpCheckPing => 'Pare-feu : ping depuis vos appareils';

  @override
  String rdpCheckUser(String user) {
    return 'Le compte $user peut se connecter';
  }

  @override
  String get rdpCheckListening => 'Le port 3389 accepte les connexions';

  @override
  String get errNeedsAdmin =>
      'Des droits d’administrateur sont nécessaires. Réinstallez Nearspan : son service fera la configuration.';

  @override
  String get meshAlways => 'Réseau privé toujours actif';

  @override
  String get meshAlwaysBody =>
      'Vos appareils peuvent joindre ce PC même avec le VPN désactivé';

  @override
  String get stateOffMeshSub =>
      'VPN désactivé · réseau privé actif, RDP disponible';

  @override
  String stateRetryingMeshSub(int seconds) {
    return 'Nouvel essai dans $seconds s · RDP disponible';
  }

  @override
  String get settingsConnection => 'Connexion';

  @override
  String get settingsDevice => 'Cet appareil';

  @override
  String get meshNeedsLogin =>
      'Cet appareil a été déconnecté du réseau privé : saisissez une nouvelle clé de connexion.';

  @override
  String get backToApp => 'Retour à l’app';

  @override
  String get errVpnPermission =>
      'Android a besoin de l’autorisation VPN pour se connecter. Touchez de nouveau Se connecter et autorisez-la.';

  @override
  String rdpPhoneTitle(String name) {
    return 'Se connecter à $name';
  }

  @override
  String get rdpPhoneSteps =>
      'L’adresse sera copiée. Dans Windows App, touchez « + » → « Ajouter un PC », collez-la et connectez-vous avec le mot de passe de votre compte Windows (un code PIN ne marchera pas). Une seule fois : le PC reste ensuite dans la liste.';

  @override
  String get rdpPhoneOpen => 'Copier l’adresse et ouvrir Windows App';

  @override
  String get diagnostics => 'Diagnostic';

  @override
  String get diagnosticsBody =>
      'Le journal du cœur, pour le dépannage. Il contient des adresses et des routes, mais ni mots de passe ni clés.';

  @override
  String get showLog => 'Afficher le journal';

  @override
  String get copyLog => 'Copier le journal';

  @override
  String get copied => 'Copié';

  @override
  String get agentsTitle => 'Agents IA';

  @override
  String get agentsBody =>
      'Les agents voient l’état du VPN, les routes, le journal des connexions, les appareils et les exceptions ; avec l’autorisation, ils épinglent aussi des routes et gèrent les exceptions et les ensembles de règles. Un agent qui lance des programmes sur cet ordinateur peut joindre le cœur directement : ne connectez que des agents de confiance.';

  @override
  String get agentsDesktopHint =>
      'Paramètres → Développeur → Modifier la configuration : collez ceci, puis redémarrez l’application.';

  @override
  String get agentsCodeHint => 'Exécutez ceci dans PowerShell.';

  @override
  String get agentsCopy => 'Copier';

  @override
  String stateBlockingSub(int seconds) {
    return 'Jusqu’au retour du VPN · nouvel essai dans $seconds s';
  }

  @override
  String get stateHeldSub => 'Appuyez sur Se déconnecter pour le rouvrir';

  @override
  String killSwitchFailed(String error) {
    return 'Impossible d’activer le kill switch : $error';
  }

  @override
  String get trayOpen => 'Ouvrir Nearspan';

  @override
  String get trayQuit => 'Quitter l’app (le VPN continue de fonctionner)';

  @override
  String stateFailOpenSub(int seconds) {
    return 'Le trafic passe en direct (kill switch désactivé) · prochaine vérification dans $seconds s';
  }

  @override
  String get stateStuck => 'Le VPN ne démarre pas';

  @override
  String get stateStuckSub =>
      'Adaptateur réseau occupé, redémarrage nécessaire';

  @override
  String get adapterStuckTitle => 'Un redémarrage résoudra le problème';

  @override
  String get adapterStuckBody =>
      'Le système ne libère pas l’adaptateur réseau d’une connexion précédente : le VPN ne peut pas démarrer.';

  @override
  String get adapterStuckHeld =>
      'Jusqu’au redémarrage, le kill switch garde Internet bloqué.';

  @override
  String get notRecoveringTitle => 'Le VPN ne s’est pas rétabli tout seul';

  @override
  String get notRecoveringBody =>
      'Le serveur répond, mais rien ne passe par le VPN. Une nouvelle connexion n’a rien changé. Essayez de redémarrer l’ordinateur.';

  @override
  String get updateRestartTitle =>
      'Redémarrez l’ordinateur pour terminer la mise à jour';

  @override
  String get updateRestartBody =>
      'La version précédente de Nearspan ne s’est pas arrêtée. La nouvelle démarrera après le redémarrage ; d’ici là, le VPN et le réseau privé sont désactivés.';

  @override
  String get restartComputer => 'Redémarrer';

  @override
  String get openWithoutVpn => 'Ouvrir Internet sans le VPN';

  @override
  String get restartConfirmTitle => 'Redémarrer l’ordinateur ?';

  @override
  String get restartConfirmBody =>
      'Enregistrez d’abord votre travail dans les programmes ouverts : ils vont se fermer.';

  @override
  String get restartFailed =>
      'Le redémarrage n’a pas commencé. Redémarrez l’ordinateur depuis le menu Démarrer.';

  @override
  String get stateNoDns => 'Les sites ne s’ouvrent pas';

  @override
  String stateNoDnsSub(String route) {
    return '$route répond, mais les noms des sites ne sont pas résolus';
  }

  @override
  String get updatesTitle => 'Mises à jour';

  @override
  String get updateChecking => 'Recherche de mises à jour…';

  @override
  String updateDownloading(String version, int percent) {
    return 'Téléchargement de la version $version · $percent %';
  }

  @override
  String updateReady(String version) {
    return 'La version $version est prête';
  }

  @override
  String updateInstalling(String version) {
    return 'Installation de $version : l’app va redémarrer';
  }

  @override
  String updateFailed(String error) {
    return 'Échec de la mise à jour : $error';
  }

  @override
  String get updateOffline =>
      'Impossible de joindre le serveur de mises à jour. Nearspan réessaiera plus tard.';

  @override
  String get updateUpToDate => 'Vous avez la dernière version';

  @override
  String get updateDevBuild =>
      'Version de développement : mises à jour désactivées';

  @override
  String get updateCheck => 'Vérifier';

  @override
  String get updateInstall => 'Installer';

  @override
  String updateInstallVersion(String version) {
    return 'Installer la mise à jour $version';
  }

  @override
  String get updateBeta => 'Versions bêta';

  @override
  String get updateBetaBody =>
      'Recevoir les nouvelles versions plus tôt, avant tout le monde';

  @override
  String get shareStats => 'Envoyer les statistiques d’utilisation';

  @override
  String get shareStatsBody =>
      'Version, système, lancements et durée des sessions. Ni fichiers, ni noms, ni adresses.';

  @override
  String get installIdLabel => 'Numéro d’installation';

  @override
  String get installIdHint =>
      'Il permet au studio de retrouver les données de cette installation si vous demandez leur suppression.';

  @override
  String get installIdOld => 'Ancien numéro d’installation';

  @override
  String installIdOldHint(String email) {
    return 'Pour faire supprimer ce qui a déjà été envoyé, envoyez ce numéro à $email. Il ne sera plus affiché ici par la suite.';
  }

  @override
  String get installIdCopied => 'Numéro copié';

  @override
  String get serverReports => 'Signaler l’état de la connexion au serveur';

  @override
  String get serverReportsBody =>
      'Toutes les 15 minutes, l’appareil indique au serveur Relay quelles routes répondent et à quelle vitesse. Les adresses des sites, le volume de trafic et les adresses de vos propres routes ne sont pas envoyés.';

  @override
  String get consentTitle => 'Aider à améliorer Nearspan ?';

  @override
  String get consentBody =>
      'Nearspan peut envoyer des statistiques anonymes au studio : version, système, lancements et durée des sessions. Les fichiers, noms et adresses ne sont jamais envoyés. Vous pouvez modifier ce choix dans Paramètres → Confidentialité.';

  @override
  String get consentUpdates =>
      'La recherche de mises à jour fonctionne à part et envoie la version, le système et un numéro d’installation aléatoire.';

  @override
  String get consentYes => 'Envoyer les statistiques';

  @override
  String get consentNo => 'Ne pas envoyer';

  @override
  String get settingsPrivacy => 'Confidentialité';

  @override
  String get errInstallPermission =>
      'Autorisez Nearspan à installer des apps (l’écran est ouvert), puis touchez de nouveau Installer';

  @override
  String get save => 'Enregistrer';

  @override
  String get routesDragHint =>
      'Faites glisser le numéro pour changer la priorité';

  @override
  String routesDownGroup(int count) {
    return 'Sans réponse ($count) : elles reprennent leur place dès qu’elles répondent';
  }

  @override
  String routesShowAll(int count) {
    return 'Afficher toutes les routes ($count)';
  }

  @override
  String get routesShowFewer => 'Afficher moins';

  @override
  String get networkTitle => 'Réseau privé';

  @override
  String get networkBody =>
      'Les appareils d’un même réseau se voient : RDP fonctionne sans redirection de port, même avec le VPN désactivé.';

  @override
  String get networkRelay => 'Nearspan Relay';

  @override
  String get networkHeadscale => 'Votre Headscale';

  @override
  String get networkTailscale => 'Tailscale';

  @override
  String get networkNone => 'Pas de réseau privé';

  @override
  String get networkRelayBody =>
      'Le réseau de votre relais : chaque appareil ajouté avec une clé de connexion en fait partie, avec les dossiers du panneau.';

  @override
  String get networkHeadscaleBody =>
      'Votre serveur Headscale : saisissez son adresse et une clé (preauth key) pour cet appareil.';

  @override
  String get networkTailscaleBody =>
      'Le Tailscale officiel : après Rejoindre, connectez-vous à votre compte dans le navigateur.';

  @override
  String get networkNoneBody =>
      'VPN uniquement : les autres appareils ne pourront pas joindre celui-ci par RDP.';

  @override
  String get headscaleUrl => 'Adresse Headscale';

  @override
  String get headscaleKey => 'Clé de l’appareil (preauth key)';

  @override
  String get headscaleKeyHint =>
      'Sur le serveur : headscale preauthkeys create --user <name>';

  @override
  String get networkJoin => 'Rejoindre';

  @override
  String get networkJoined => 'Rejoint';

  @override
  String get tailscaleSignIn => 'Se connecter à Tailscale';

  @override
  String get tailscaleSignInBody =>
      'Connectez-vous dans le navigateur et l’appareil rejoint le réseau';

  @override
  String networkOnline(String name) {
    return 'Le réseau $name est actif';
  }

  @override
  String get networkUnnamed => 'Le réseau privé est actif';

  @override
  String get networkConnecting => 'Connexion au réseau…';

  @override
  String get meshNeedsSignIn =>
      'Le réseau vous demande de vous reconnecter ou de saisir une nouvelle clé.';

  @override
  String get devicesSearch => 'Rechercher des appareils';

  @override
  String get foldersRelay => 'Dossiers du relais';

  @override
  String get foldersLocal => 'Mes dossiers';

  @override
  String get folderNew => 'Nouveau dossier';

  @override
  String get folderName => 'Nom du dossier';

  @override
  String get folderRename => 'Renommer';

  @override
  String get folderDelete => 'Supprimer le dossier';

  @override
  String get folderNone => 'Aucun dossier';

  @override
  String get moveToFolder => 'Déplacer vers un dossier';

  @override
  String get relayNotConnected =>
      'Nearspan Relay n’est pas connecté : le VPN utilise vos propres serveurs.';

  @override
  String get relayConnect => 'Se connecter à un relais';

  @override
  String get chooseTitle => 'Comment vous connectez-vous ?';

  @override
  String get chooseBody =>
      'Commencez par n’importe lequel ; ajoutez les autres plus tard dans les Paramètres.';

  @override
  String get chooseRelay => 'Serveur Nearspan Relay';

  @override
  String get chooseRelayBody =>
      'VPN, exceptions et réseau privé depuis le panneau, avec l’adresse du serveur et une clé de connexion à usage unique';

  @override
  String get chooseServer => 'Votre serveur';

  @override
  String get chooseServerBody =>
      'Un lien ou une clé : VLESS, Hysteria, Trojan, VMess, TUIC, WireGuard, AmneziaWG';

  @override
  String get chooseNetwork => 'Réseau privé seul';

  @override
  String get chooseNetworkBody =>
      'Votre Headscale ou Tailscale : RDP entre appareils sans VPN';

  @override
  String get serverTitle => 'Ajouter un serveur';

  @override
  String get serverBody =>
      'Collez un lien (vless://, hy2://, trojan://, vmess://, tuic://, ss://…), une clé Amnezia (vpn://), une config WireGuard ou AmneziaWG, une config sing-box, Hiddify, Xray ou Clash, ou une URL d’abonnement.';

  @override
  String get serverField => 'Lien, clé ou config';

  @override
  String get serverAdd => 'Ajouter';

  @override
  String get serverNothingFound =>
      'Ce texte ne contient aucun serveur utilisable.';

  @override
  String get errNoRoutes =>
      'Ajoutez d’abord un serveur : un relais avec une clé de connexion, ou votre propre lien.';

  @override
  String get noRoutesHint =>
      'Pour activer le VPN, ajoutez un serveur : votre propre lien ou un relais avec une clé de connexion.';

  @override
  String get addServer => 'Ajouter un serveur';

  @override
  String get routesEmpty =>
      'Pas encore de routes. Ajoutez votre propre serveur ou connectez un Nearspan Relay avec une clé de connexion.';

  @override
  String get leaveRelay => 'Quitter le relais';

  @override
  String get leaveRelayTitle => 'Quitter Nearspan Relay ?';

  @override
  String get leaveRelayBody =>
      'Les routes, les ensembles de règles et le réseau privé du relais quittent cet appareil. Vos propres serveurs et votre réseau restent. Une nouvelle clé de connexion les ramène.';

  @override
  String get workWithoutRelay => 'Continuer sans le relais';

  @override
  String get networkTurnOff => 'Désactiver le réseau privé';

  @override
  String get networkIsOff => 'Le réseau privé est désactivé';

  @override
  String get signInPage => 'Ouvrir la page de connexion';

  @override
  String get errRoutesUnrecognized =>
      'Aucune route trouvée. Ceci fonctionne : des liens (vless://, vmess://, trojan://, hy2://, ss://, tuic://…), une config sing-box, Hiddify, Xray ou Clash, une config WireGuard ou AmneziaWG, une URL d’abonnement et un proxy : socks5://, http://, https:// ou une ligne du type host:port:login:password.';

  @override
  String errRouteInvalid(String detail) {
    return 'La route a été reconnue mais est inutilisable : $detail';
  }

  @override
  String get errRoutesLimit =>
      'Vous pouvez avoir au plus 32 routes à vous. Retirez-en et réessayez.';

  @override
  String get share => 'Partager';

  @override
  String get shareRouteTitle => 'Partager la route';

  @override
  String get shareSubscriptionTitle => 'Partager l’abonnement';

  @override
  String get shareSecretWarning =>
      'Le lien contient la clé du serveur. Quiconque l’obtient peut utiliser le serveur à vos frais. Ne l’envoyez qu’à des personnes de confiance.';

  @override
  String get shareQrHint =>
      'Scannez le code avec une app sur un autre appareil, ou copiez le lien et collez-le là-bas.';

  @override
  String get shareQrTooLong =>
      'Le lien est trop long pour un QR code — copiez-le plutôt.';

  @override
  String get shareQrLabel => 'QR code contenant le lien';

  @override
  String get shareCopy => 'Copier le lien';

  @override
  String get routeBroken => 'invalide';

  @override
  String get routeServicesBadge => 'services choisis uniquement';

  @override
  String get routeViaVpn => 'via le VPN';

  @override
  String get routeDirectly => 'en direct';

  @override
  String get routeUse => 'À quoi sert la route';

  @override
  String get routeServicesOnly => 'Pour les services choisis uniquement';

  @override
  String get routeServicesOnlyBody =>
      'La route ne participe pas à la bascule automatique : elle ne transporte que ce que vous lui envoyez. Un proxy payant ne finira pas par transporter tout votre trafic.';

  @override
  String get routeThroughVpn => 'S’y connecter via le VPN';

  @override
  String get routeThroughVpnBody =>
      'La connexion au proxy passe dans le VPN : votre fournisseur d’accès ne voit ni le proxy ni son mot de passe et ne peut pas le bloquer. Désactivez ceci si le proxy n’accepte que votre adresse personnelle.';

  @override
  String get routeThroughVpnLocal =>
      'Le proxy est sur cet appareil ou sur le réseau local : la connexion à celui-ci est toujours directe.';

  @override
  String get exitCheck => 'Vérifier l’adresse que voient les sites';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'Les sites voient l’adresse $ip ($country), réponse en $ms ms';
  }

  @override
  String get exitVpnOff => 'Activez le VPN pour vérifier l’adresse.';

  @override
  String get exitFailed =>
      'La route ne répond pas. Vérifiez l’adresse, le nom d’utilisateur et le mot de passe.';

  @override
  String get proxyAddedForServices =>
      'Le proxy a été ajouté comme sortie pour les services choisis. Appuyez sur l’icône des paramètres à côté pour choisir les services.';

  @override
  String get errLastRoute =>
      'C’est la seule route de connexion : elle ne peut pas être réservée aux services choisis.';

  @override
  String get errBusy =>
      'Patientez : l’action précédente n’est pas encore terminée.';

  @override
  String get ruleRouteAuto => 'La route du VPN (auto)';

  @override
  String get ruleRouteLabel => 'Par quelle route';

  @override
  String ruleVia(String route) {
    return 'via $route';
  }

  @override
  String get tourWelcomeTitle => 'Bienvenue dans Nearspan';

  @override
  String get tourWelcomeBody =>
      'Nearspan réunit vos ordinateurs et téléphones en un seul réseau privé et fait passer votre Internet par votre propre serveur. En quelques minutes, vous saurez où tout se trouve.';

  @override
  String get tourStart => 'Commencer';

  @override
  String get tourSkip => 'Passer';

  @override
  String get tourDone => 'Terminé';

  @override
  String get tourConnectTitle => 'Connexion';

  @override
  String get tourConnectBody =>
      'Un seul bouton active et désactive la protection. L’anneau qui l’entoure et la ligne en dessous indiquent ce qui se passe.';

  @override
  String get tourSettingsTitle => 'Paramètres';

  @override
  String get tourSettingsBody => 'Tout ce que vous changez rarement.';

  @override
  String get tourConnectPoints =>
      'anneau vert : protégé, le trafic suit la route principale\njaune : la route principale ne répond pas, une route de secours fonctionne\nbleu avec un arc qui tourne : connexion en cours';

  @override
  String get tourRoutesBody =>
      'Plusieurs chemins mènent à votre serveur. Nearspan les vérifie et passe tout seul au suivant quand le chemin actuel ne répond plus.';

  @override
  String get tourRoutesPoints =>
      'touchez une route pour y passer ; « Revenir en auto » est dans son menu\nfaites glisser un numéro pour changer l’ordre\najoutez vos propres proxys et abonnements dans les Paramètres';

  @override
  String get tourDevicesBody =>
      'Vos ordinateurs et téléphones dans un seul réseau privé, où qu’ils soient.';

  @override
  String get tourDevicesPoints =>
      'chacun a sa propre adresse et son chemin : direct ou via le serveur\nle Bureau à distance Windows en un clic\ndes dossiers et une recherche quand il y en a beaucoup';

  @override
  String get tourExceptionsBody =>
      'Ici, vous décidez de ce qui passe en direct ou est bloqué. Tout le reste passe par le VPN.';

  @override
  String get tourExceptionsPoints =>
      'collez un site, une IP ou une app : le type est détecté pour vous\ntrois actions : en direct, via le VPN ou bloquer\nles ensembles de règles, les vôtres et ceux du relais, s’activent chacun d’un seul interrupteur';

  @override
  String get tourActivityBody =>
      'Touchez une entrée pour voir pourquoi elle a pris ce chemin et l’envoyer autrement. Les entrées restent 24 heures sur cet appareil.';

  @override
  String get tourSettingsPoints =>
      'langue, thème et palette\nvos propres routes depuis un lien ou un abonnement, partagées par QR code\nmises à jour, réseau privé et cette visite à nouveau';

  @override
  String get tourDoneTitle => 'C’est parti';

  @override
  String get tourDoneBody => 'Appuyez sur ce bouton pour activer le VPN.';

  @override
  String get tourDoneBodyNoRoutes =>
      'Pour activer le VPN, ajoutez un serveur dans les Paramètres.';

  @override
  String get tourDoneAndroid =>
      'La première fois, Android demande l’autorisation VPN et Nearspan vous interroge sur la notification.';

  @override
  String get tourAgainTitle => 'Présentation';

  @override
  String get tourAgainBody =>
      'Un tour de toutes les sections : connexion, routes, appareils, exceptions, journal d’activité et paramètres. Cela prend quelques minutes.';

  @override
  String get tourAgain => 'Revoir la présentation';

  @override
  String get aboutTitle => 'À propos';

  @override
  String get aboutFree =>
      'Logiciel libre : vous pouvez l’étudier, le modifier et le partager selon les termes de la GNU GPL, version 3 ou ultérieure. Il est fourni sans aucune garantie.';

  @override
  String get aboutSite => 'Site du produit';

  @override
  String get aboutWhatsNew => 'Nouveautés';

  @override
  String get aboutSource => 'Code source';

  @override
  String get aboutLicence => 'Licence';

  @override
  String get licenceCopy => 'Copier le texte';

  @override
  String get aboutLicences => 'Licences tierces';

  @override
  String get aboutCopy => 'Copier les informations';

  @override
  String get licencesCore => 'Cœur réseau';

  @override
  String get licencesApp => 'App';

  @override
  String get licencesVendored =>
      'une copie fournie avec Nearspan, avec nos modifications';

  @override
  String get proxyAdd => 'Ajouter un proxy';

  @override
  String get proxyEdit => 'Modifier le proxy';

  @override
  String get proxyType => 'Type';

  @override
  String get proxyAddress => 'Adresse';

  @override
  String get proxyAddressHint =>
      'Vous pouvez coller ici la ligne complète du vendeur ou un lien : les autres champs se remplissent tout seuls.';

  @override
  String get proxyPort => 'Port';

  @override
  String get proxyLogin => 'Identifiant (facultatif)';

  @override
  String get proxyPassword => 'Mot de passe (facultatif)';

  @override
  String get proxyPasswordKeep =>
      'Laissez vide pour garder le mot de passe actuel.';

  @override
  String get proxyPasswordShow => 'Afficher le mot de passe';

  @override
  String get proxyPasswordHide => 'Masquer le mot de passe';

  @override
  String get proxyName => 'Nom (facultatif)';

  @override
  String get proxyUseAll => 'Pour tout le trafic';

  @override
  String get proxyUseAllBody =>
      'L’appareil se connecte à Internet par ce proxy, comme par n’importe quelle route, et passe à une autre route si le proxy ne répond plus.';

  @override
  String get proxyUseServices => 'Pour les services choisis uniquement';

  @override
  String get proxyUseServicesBody =>
      'Le proxy ne transporte que ce que vous lui envoyez, dans Exceptions et dans « À quoi sert la route ».';

  @override
  String get proxyPlainHint =>
      'L’identifiant et le mot de passe sont envoyés à ce proxy sans chiffrement. Un proxy HTTPS les protège.';

  @override
  String get proxyAddressRequired => 'Saisissez l’adresse du proxy.';

  @override
  String get proxyPortInvalid => 'Le port est un nombre de 1 à 65535.';

  @override
  String get proxyLoginRequired =>
      'Un mot de passe exige un identifiant : saisissez l’identifiant.';

  @override
  String get proxyUseForAll => 'Utiliser pour tout le trafic';

  @override
  String get proxyAddressInvalid =>
      'L’adresse est un nom de serveur ou une adresse IP, sans port, sans espaces ni http://. Le port va dans le champ voisin.';

  @override
  String get proxyPasswordAgain =>
      'Le type, l’adresse ou le port a changé : saisissez à nouveau le mot de passe. Celui enregistré n’est envoyé qu’au serveur pour lequel il a été donné.';

  @override
  String get proxyLoginColon =>
      'L’identifiant d’un proxy HTTP ou HTTPS ne peut pas contenir de deux-points. Si le vendeur vous a donné un tel identifiant et que le proxy prend en charge SOCKS5, choisissez SOCKS5.';

  @override
  String proxyCredentialsTooLong(int max) {
    return 'L’identifiant ou le mot de passe est trop long : chacun peut faire jusqu’à $max octets (une lettre latine prend un octet, la plupart des autres lettres deux ou plus).';
  }

  @override
  String get proxyAlreadyAdded => 'Ce proxy est déjà dans la liste.';

  @override
  String get proxyUsedForAll =>
      'Le proxy est maintenant utilisé pour tout le trafic.';

  @override
  String get proxiesUsedForAll =>
      'Ces proxys sont maintenant utilisés pour tout le trafic.';

  @override
  String get routeTcpOnlyBadge => 'TCP uniquement';

  @override
  String get routeTcpOnlyBody =>
      'Cette route ne transporte que du TCP : tant qu’elle est utilisée, les apps reçoivent un refus immédiat pour l’UDP (QUIC, appels) et passent au TCP.';

  @override
  String get routeTcpOnlySocks =>
      'Si le serveur du proxy prend en charge l’UDP, vérifiez l’adresse avec le bouton ci-dessous : Nearspan le lui redemandera.';

  @override
  String get errNotProxy =>
      'Cette route ne peut pas être modifiée comme un proxy. Retirez-la et ajoutez-la à nouveau.';

  @override
  String get feedbackTitle => 'Commentaires';

  @override
  String get feedbackMessage =>
      'Ce qui s’est passé ou ce qui pourrait être amélioré';

  @override
  String get feedbackEmail => 'Adresse de réponse, facultatif';

  @override
  String get feedbackScreenshot => 'Joindre une capture d’écran';

  @override
  String get feedbackLog => 'Joindre le journal de débogage';

  @override
  String get feedbackMeta =>
      'Le message est envoyé avec la version, le système, la langue et le nom de l’écran.';

  @override
  String get feedbackSend => 'Envoyer';

  @override
  String feedbackSent(String id) {
    return 'Message envoyé. Référence : $id.';
  }

  @override
  String get feedbackFailed =>
      'Échec de l’envoi. Votre texte est enregistré, veuillez réessayer.';

  @override
  String get feedbackLogCleaned =>
      'Les noms de l’ordinateur et de l’utilisateur, les adresses et votre dossier utilisateur sont d’abord retirés du journal.';

  @override
  String get feedbackEmailInvalid =>
      'Ceci ne ressemble pas à une adresse e-mail';

  @override
  String feedbackFallback(String email) {
    return 'Vous pouvez aussi écrire au studio à $email.';
  }

  @override
  String get notifyAskTitle => 'Une notification quand le VPN est actif';

  @override
  String get notifyAskBody =>
      'Tant que le VPN est actif, Android affiche une notification Nearspan pour montrer que la protection fonctionne. Sans elle, le VPN fonctionne de la même façon.';

  @override
  String get notifyAskContinue => 'Continuer';

  @override
  String get notifyAskSkip => 'Sans notification';

  @override
  String get clipboardOfferTitle => 'Ajouter depuis le presse-papiers ?';

  @override
  String clipboardOfferRoutes(String host) {
    return 'Le presse-papiers contient un lien vers le serveur $host.';
  }

  @override
  String clipboardOfferSubscription(String host) {
    return 'Le presse-papiers contient un abonnement de $host.';
  }

  @override
  String clipboardOfferEnroll(String host) {
    return 'Le presse-papiers contient un lien de connexion au relais $host.';
  }

  @override
  String get clipboardOfferDismiss => 'Pas maintenant';

  @override
  String get clipboardOfferOpen => 'Ouvrir';

  @override
  String get scanQr => 'Scanner un QR code';

  @override
  String get scanQrHint => 'Pointez la caméra vers le QR code';

  @override
  String get scanQrDenied =>
      'Nearspan a besoin de la caméra pour lire le code. Autorisez-la dans les paramètres du système.';

  @override
  String get scanNotALink =>
      'Ce code ne contient ni lien de serveur, ni abonnement, ni lien de relais.';

  @override
  String get scanAlreadyAdded => 'C’est déjà ajouté.';

  @override
  String get speedTest => 'Tester la latence des routes';

  @override
  String get speedSortBySpeed => 'latence';

  @override
  String get speedSortByOrder => 'priorité';

  @override
  String speedUseFastest(String route) {
    return 'Épingler la plus rapide : $route';
  }

  @override
  String speedPinned(String route) {
    return '$route est épinglée. Le basculement automatique est désactivé';
  }

  @override
  String get speedNoAnswer => 'pas de réponse';

  @override
  String get speedNeedsVpn => 'test seulement avec le VPN activé';

  @override
  String speedFailed(String error) {
    return 'Impossible de tester les routes : $error';
  }

  @override
  String subscriptionUsedOf(String used, String total) {
    return '$used utilisés sur $total';
  }

  @override
  String subscriptionUsed(String used) {
    return '$used utilisés';
  }

  @override
  String subscriptionExpires(String date) {
    return 'expire le $date';
  }

  @override
  String subscriptionExpired(String date) {
    return 'a expiré le $date';
  }

  @override
  String get modeTitle => 'Mode jusqu’à la désactivation du VPN';

  @override
  String modeShown(String mode) {
    return 'Mode : $mode';
  }

  @override
  String get modeRules => 'règles';

  @override
  String get modeRulesBody =>
      'Les exceptions et les ensembles de règles décident de ce qui passe par le VPN.';

  @override
  String get modeGlobal => 'tout via le VPN';

  @override
  String get modeGlobalBody =>
      'Les exceptions et les ensembles de règles attendent que le VPN soit désactivé. Le réseau local et le réseau privé fonctionnent comme avant.';

  @override
  String get modeDirect => 'tout en direct';

  @override
  String get modeDirectBody =>
      'Tout le trafic passe en direct sauf le réseau privé : vos appareils restent joignables.';

  @override
  String stateTrustedSub(String network) {
    return 'Réseau de confiance $network : le VPN revient tout seul sur un autre réseau. Se connecter l’active jusqu’au changement de réseau.';
  }

  @override
  String get trustedTitle => 'Réseaux Wi-Fi de confiance';

  @override
  String get trustedBody =>
      'Sur ces réseaux, le VPN et le kill switch se mettent en pause : le trafic n’est pas protégé. N’ajoutez que vos propres réseaux avec mot de passe — un réseau ouvert du même nom n’est jamais de confiance.';

  @override
  String get trustedHint => 'Par exemple, Home';

  @override
  String trustedHere(String network) {
    return '$network · vous êtes ici';
  }

  @override
  String trustedAddCurrent(String network) {
    return 'Ajouter le réseau actuel : $network';
  }

  @override
  String get trustedLocationTitle => 'Autorisation de localisation';

  @override
  String get trustedLocationBody =>
      'Android ne donne le nom du réseau Wi-Fi qu’aux apps qui ont l’autorisation de localisation. Nearspan ne lit que le nom du réseau, pour reconnaître un réseau de confiance, et ne sait pas où vous êtes. Pour que cela marche aussi quand l’app est fermée, choisissez « Toujours autoriser ».';

  @override
  String get trustedLocationDenied =>
      'Sans l’autorisation de localisation, Android ne donne pas le nom du réseau et les réseaux de confiance ne fonctionnent pas. Vous pouvez l’autoriser dans les paramètres du système.';

  @override
  String get trustedLocationForeground =>
      'La localisation n’est autorisée que lorsque l’app est ouverte : quand elle est fermée, un changement de réseau peut passer inaperçu.';

  @override
  String trustedReadFailed(String error) {
    return 'Impossible de lire le nom du réseau Wi-Fi : $error';
  }

  @override
  String get trustedAddByName => 'Ajouter un réseau par son nom';

  @override
  String get trustedTooLong => 'Un nom de Wi-Fi fait au plus 32 octets';

  @override
  String get stateDirect => 'Tout en direct';

  @override
  String get stateDirectSub =>
      'Le VPN ne protège pas : tout le trafic passe en direct, sauf le réseau privé';

  @override
  String get stateRouteTaken => 'Le trafic passe hors du VPN';

  @override
  String stateRouteTakenSub(String adapter) {
    return 'Un autre adaptateur, $adapter, porte le trafic : sans doute un autre VPN. Désactivez-le pour que le trafic passe par Nearspan';
  }

  @override
  String trustedOpen(String network) {
    return '« $network » n’a pas de mot de passe : il n’est pas de confiance et le VPN reste actif.';
  }

  @override
  String get trustedLockdown =>
      'L’option Android « Bloquer les connexions sans VPN » est activée : sans le VPN, le téléphone n’aurait pas Internet, donc le VPN ne se met pas en pause sur les réseaux de confiance. Pour les utiliser, désactivez cette option dans les paramètres VPN du système.';

  @override
  String get groupsTitle => 'Groupes de routes';

  @override
  String get groupsEdit => 'Groupes de routes';

  @override
  String get groupsIntro =>
      'Un groupe est un seul choix, un pays par exemple : le VPN ou une règle s’y tient et passe d’une de ses routes à l’autre dans leur ordre. Quand aucune ne répond, le groupe cède la place aux groupes suivants ou attend, selon votre réglage.';

  @override
  String get groupsByCountry => 'Par pays';

  @override
  String get groupsByCountryHint =>
      'Crée un groupe pour chaque pays trouvé dans les noms des routes ; vos propres groupes restent tels quels.';

  @override
  String get groupsByCountrySaveFirst =>
      'Enregistrez ou fermez d’abord vos modifications';

  @override
  String get groupAdd => 'Nouveau groupe';

  @override
  String groupNewName(int n) {
    return 'Groupe $n';
  }

  @override
  String get groupName => 'Nom';

  @override
  String get groupNameRequired => 'Donnez un nom au groupe';

  @override
  String groupNameTooLong(int max) {
    return '$max caractères au maximum';
  }

  @override
  String get groupMoveUp => 'Monter';

  @override
  String get groupMoveDown => 'Descendre';

  @override
  String get groupRemove => 'Supprimer le groupe (ses routes restent)';

  @override
  String get groupWhenDownLabel => 'Quand aucune de ses routes ne répond';

  @override
  String get groupWhenDownNext => 'Passer au groupe suivant';

  @override
  String get groupWhenDownWait => 'Attendre ce groupe';

  @override
  String get groupWhenDownNextHint =>
      'Le trafic passe aux groupes suivants dans leur ordre et revient dès que le groupe refonctionne.';

  @override
  String get groupWhenDownWaitHint =>
      'Le trafic attend les routes de ce groupe ; avec le kill switch activé, Internet attend aussi.';

  @override
  String get groupEmpty =>
      'Pas encore de routes : ajoutez-en une avec le menu à côté d’une route.';

  @override
  String groupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count autres routes ont disparu pour l’instant : elles gardent leur place.',
      many:
          '$count autres routes ont disparu pour l’instant : elles gardent leur place.',
      one: '$count autre route a disparu pour l’instant : elle garde sa place.',
    );
    return '$_temp0';
  }

  @override
  String get groupsUngrouped => 'Hors groupe';

  @override
  String get groupsUngroupedHint =>
      'Elles viennent après les groupes, dans l’ordre de la carte des routes.';

  @override
  String get groupMoveRoute => 'Déplacer vers un groupe';

  @override
  String groupMoveTo(String name) {
    return 'Vers « $name »';
  }

  @override
  String get groupTakeOut => 'Retirer du groupe';

  @override
  String groupPickItem(String name) {
    return 'Groupe : $name';
  }

  @override
  String routesGroupHint(String name) {
    return 'Groupe : $name';
  }

  @override
  String get groupDownWaiting => 'Sans réponse : attend ses routes';

  @override
  String groupDownElsewhere(String route) {
    return 'Sans réponse : via $route pour l’instant';
  }

  @override
  String groupRouteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count routes',
      many: '$count routes',
      one: '$count route',
    );
    return '$_temp0';
  }

  @override
  String get groupSelected => 'choisi';

  @override
  String get groupSelectHint =>
      'Le trafic passe uniquement par les routes de ce groupe';

  @override
  String get groupSelect => 'N’utiliser que ce groupe';

  @override
  String get groupUseAll => 'Toutes les routes (auto)';

  @override
  String get groupOpen => 'Afficher les routes';

  @override
  String get groupClose => 'Masquer les routes';

  @override
  String get reportProblem => 'Signaler un problème';

  @override
  String get toursSetting => 'Afficher les visites guidées';

  @override
  String get toursSettingBody =>
      'Des conseils pour chaque section après la première configuration.';

  @override
  String get stateMeshOnly => 'Réseau privé actif';

  @override
  String get stateMeshOnlySub =>
      'Aucun VPN configuré · RDP entre vos appareils fonctionne';

  @override
  String get cancel => 'Annuler';

  @override
  String get networkOffTitle => 'Désactiver le réseau privé ?';

  @override
  String get networkOffBody =>
      'Vos appareils ne pourront plus joindre ce PC et les sessions RDP ouvertes seront coupées.';

  @override
  String get networkOffBodyMobile =>
      'Les appareils de votre réseau seront injoignables et les sessions RDP ouvertes seront coupées.';

  @override
  String get networkOffConfirm => 'Désactiver le réseau';

  @override
  String networkSwitchTitle(String network) {
    return 'Passer à $network ?';
  }

  @override
  String networkSwitchBody(String from) {
    return 'Cet appareil quitte $from : les appareils de ce réseau seront injoignables et les sessions RDP ouvertes seront coupées.';
  }

  @override
  String networkSwitchTo(String network) {
    return 'Passer à $network';
  }

  @override
  String get networkCurrentMark => 'actuel';

  @override
  String networkStatusUp(String network) {
    return 'Actuel : $network · actif';
  }

  @override
  String networkStatusConnecting(String network) {
    return 'Actuel : $network · connexion…';
  }

  @override
  String networkStatusSignIn(String network) {
    return 'Actuel : $network · connexion requise';
  }

  @override
  String get networkStatusNone => 'Aucun réseau privé pour l’instant';

  @override
  String get rdpTurnOffTitle => 'Désactiver l’accès à ce PC ?';

  @override
  String get rdpTurnOffBody =>
      'Vos appareils ne pourront plus joindre ce PC par RDP, et les sessions ouvertes peuvent être coupées.';

  @override
  String rdpNotReadyTitle(String name) {
    return '$name n’accepte pas les connexions';
  }

  @override
  String get rdpNotReadyBody =>
      'Sur ce PC-là, ouvrez Nearspan → Appareils → « Autoriser les connexions à ce PC ».';

  @override
  String get rdpConnectAnyway => 'Connecter quand même';

  @override
  String get pathNoReply => 'Pas de réponse';

  @override
  String get devicesEmpty =>
      'Pas encore d’autres appareils. Installez Nearspan sur un autre appareil et ajoutez-le avec une clé de connexion.';

  @override
  String get devicesEmptyOwn =>
      'Pas encore d’autres appareils. Installez Nearspan ou Tailscale sur un autre appareil et connectez-vous au même réseau.';

  @override
  String devicesNoMatch(String query) {
    return 'Aucun résultat pour « $query »';
  }

  @override
  String get searchClear => 'Effacer la recherche';

  @override
  String get rdpOnIncomplete => 'Activé, mais pas entièrement configuré';

  @override
  String rdpChecksPassed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Les $count vérifications sont réussies',
      one: 'Vérification réussie',
    );
    return '$_temp0';
  }

  @override
  String get detailsShow => 'Détails';

  @override
  String get detailsHide => 'Masquer les détails';

  @override
  String get meshAlwaysBodyMobile =>
      'Les appareils de votre réseau restent joignables avec le VPN désactivé';

  @override
  String get meshStoppedMobile =>
      'Le réseau privé est désactivé : les appareils de votre réseau sont injoignables.';

  @override
  String get meshTurnOn => 'Activer le réseau privé';

  @override
  String get connectVpn => 'Connecter le VPN';

  @override
  String get folderExists => 'Un dossier portant ce nom existe déjà';

  @override
  String get folderEmpty => 'Vide';

  @override
  String get folderActions => 'Actions du dossier';

  @override
  String get folderDeleted => 'Dossier supprimé';

  @override
  String get undo => 'Annuler';

  @override
  String get folderCreate => 'Créer le dossier';

  @override
  String get rdpUnsupportedTitle => 'Connexions à ce PC';

  @override
  String get copyAddress => 'Copier l’adresse';

  @override
  String get rdpAddressCopied => 'Adresse copiée : ajoutez-la dans Windows App';

  @override
  String get rdpPhoneStepsShort =>
      'L’adresse sera copiée. Dans Windows App, touchez « + » → « Ajouter un PC » et collez-la. Une seule fois : le PC reste ensuite dans la liste.';

  @override
  String get rdpPhoneInstall =>
      'Installez Windows App, puis touchez de nouveau Se connecter';

  @override
  String get stateUnknown => 'État inconnu';

  @override
  String get stateUnknownSub => 'Pas de contact avec le service Nearspan';

  @override
  String get stateBlocking => 'Internet bloqué';

  @override
  String get stateHeld => 'Internet bloqué par le kill switch';

  @override
  String get stateTrustedPaused => 'En pause';

  @override
  String get killSwitchNotOn =>
      'Le kill switch n’est pas activé : si le VPN tombe, le trafic passe en direct';

  @override
  String get statTitle => 'Trafic des dernières 24 heures';

  @override
  String statAsOf(String time) {
    return 'données de $time';
  }

  @override
  String get quickAddHintPhone => 'Domaine, lien ou IP';

  @override
  String get groupUse => 'Utiliser';

  @override
  String get groupNotAnswering => 'ne répond pas';

  @override
  String get routesOrder => 'Ordre :';

  @override
  String get routesDragOff => 'glisser désactivé';

  @override
  String speedTestedAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'testé il y a $count min',
      zero: 'testé à l’instant',
    );
    return '$_temp0';
  }

  @override
  String latencyTested(int ms) {
    return 'test : $ms ms';
  }

  @override
  String get speedFailedGeneric =>
      'Impossible de tester les routes : le service n’a pas répondu';

  @override
  String updateBanner(String version) {
    return 'Nearspan $version est prêt à installer · le VPN se coupe quelques secondes';
  }

  @override
  String get updateInstallButton => 'Mettre à jour';

  @override
  String get groupsTitleShort => 'Groupes';

  @override
  String get routesActions => 'Actions sur les routes';

  @override
  String get routeMoveUp => 'Monter';

  @override
  String get routeMoveDown => 'Descendre';

  @override
  String get smartFieldHintAndroid =>
      'Lien, domaine, IP ou paquet d’app (com.example.app)';

  @override
  String detectedNothingAndroid(String section) {
    return 'Ceci ne ressemble ni à un site, ni à une IP, ni à une app. Exemples : youtube.com, 10.0.0.0/8, com.example.app. Une app se choisit plus facilement dans la liste de « $section »';
  }

  @override
  String get smartFieldHintNoApps => 'Lien, domaine ou IP';

  @override
  String get detectedNothingNoApps =>
      'Ceci ne ressemble ni à un site, ni à une IP. Exemples : youtube.com, 10.0.0.0/8';

  @override
  String get quickAddTitleNoApps => 'Envoyer un site en direct';

  @override
  String detectedSkippedNamed(int count, String list) {
    return 'non reconnus : $count ($list)';
  }

  @override
  String ruleAddedWhere(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'direct': 'en direct',
      'proxy': 'via le VPN',
      'block': 'bloqué',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String ruleAddedWhereVia(String route) {
    return 'via le VPN ($route)';
  }

  @override
  String ruleAddedOne(String value, String where) {
    return 'Ajouté : $value — $where';
  }

  @override
  String rulesAddedCount(int count, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count règles ajoutées — $where',
      one: '$count règle ajoutée — $where',
    );
    return '$_temp0';
  }

  @override
  String rulesLeftInField(String list) {
    return 'Non reconnus, laissés dans le champ : $list';
  }

  @override
  String exceptionsModeOff(String mode) {
    return 'Mode « $mode » : les exceptions et les ensembles ne s’appliquent pas';
  }

  @override
  String exceptionsModeBack(String mode) {
    return 'Passer à « $mode »';
  }

  @override
  String get ruleRemoved => 'Règle supprimée';

  @override
  String get ruleRemovedUndo => 'Annuler';

  @override
  String get ruleRouteGone => 'route supprimée';

  @override
  String get setsOrderNote =>
      'Vos règles l’emportent sur les ensembles, vos ensembles sur ceux du relais';

  @override
  String get setsMine => 'Mes ensembles';

  @override
  String get setsFromRelay => 'Du relais';

  @override
  String get setCopyShort => 'Copier pour moi';

  @override
  String setExportDoneIn(int count, String folder) {
    return 'Fichiers enregistrés : $count. Dossier : $folder';
  }

  @override
  String setImportAddedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ensembles importés.',
      one: '$count ensemble importé.',
    );
    return '$_temp0';
  }

  @override
  String setImportReplacedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ensembles remplacés.',
      one: '$count ensemble remplacé.',
    );
    return '$_temp0';
  }

  @override
  String setImportSkippedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count fichiers ignorés.',
      one: '$count fichier ignoré.',
    );
    return '$_temp0';
  }

  @override
  String get setCreate => 'Créer l’ensemble';

  @override
  String setBadLinesAt(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Lignes $lines : ni domaine, ni adresse IP, ni app',
      one: 'Ligne $lines : ni domaine, ni adresse IP, ni app',
    );
    return '$_temp0';
  }

  @override
  String setBareWord(String line, String word, String zone) {
    return 'Ligne $line : « $word » n’est ni un site ni une app. Programme : $word.exe ; app Android : com.example.app ; zone entière : .$zone';
  }

  @override
  String setGoToLine(String line) {
    return 'Aller à la ligne $line';
  }

  @override
  String appBypassFromSet(String name) {
    return 'de l’ensemble « $name »';
  }

  @override
  String appBypassReplaceTitle(String app) {
    return 'Remplacer la règle de $app ?';
  }

  @override
  String appBypassReplaceBody(String action) {
    return 'Elle a actuellement la règle « $action ». L’app quittera le VPN et cette règle sera remplacée.';
  }

  @override
  String get appBypassReplace => 'Remplacer';

  @override
  String get trustedMore =>
      'Quiconque connaît le mot de passe peut créer une copie du réseau. Sur les autres réseaux, le VPN revient tout seul. Un appui sur le bouton vaut jusqu’au changement de réseau.';

  @override
  String trustedHerePaused(String network) {
    return '$network · VPN en pause';
  }

  @override
  String get trustedDuplicate => 'Ce réseau est déjà dans la liste';

  @override
  String trustedRemove(String network) {
    return 'Retirer $network';
  }

  @override
  String setBadLinesList(String several, String lines) {
    String _temp0 = intl.Intl.selectLogic(several, {
      'yes': 'Lignes $lines : ni domaine, ni adresse IP, ni app',
      'other': 'Ligne $lines : ni domaine, ni adresse IP, ni app',
    });
    return '$_temp0';
  }

  @override
  String get notifyAllow => 'Autoriser les notifications';

  @override
  String get notifyNoThanks => 'Non merci';

  @override
  String get notifyAskLater =>
      'Vous pourrez l’activer plus tard dans les Paramètres.';

  @override
  String get notifySetting => 'Notification quand le VPN est actif';

  @override
  String get notifySettingBody =>
      'Montre que la protection fonctionne. Sans elle, le VPN fonctionne de la même façon.';

  @override
  String get tourDoneBodyConnected =>
      'Le VPN est actif : le même bouton le désactive.';

  @override
  String get livePaused => 'En pause : VPN désactivé';

  @override
  String get liveNoService => 'En pause : le service ne répond pas';

  @override
  String ruleNowDirect(String value) {
    return '$value passe maintenant en direct';
  }

  @override
  String ruleNowVpn(String value) {
    return '$value passe maintenant par le VPN';
  }

  @override
  String ruleExplain(String what, String way) {
    return 'Exception : $what → $way';
  }

  @override
  String ruleExplainSet(String what, String way) {
    return 'Ensemble de règles $what → $way';
  }

  @override
  String get ruleExplainMesh => 'Adresse du réseau privé → entre appareils';

  @override
  String get ruleExplainLocal => 'Adresse locale → en direct';

  @override
  String get ruleWayDirect => 'en direct';

  @override
  String get ruleWayVpn => 'via le VPN';

  @override
  String ruleWayRoute(String route) {
    return 'via $route';
  }

  @override
  String get ruleWayBlock => 'bloqué';

  @override
  String get whyRuleRaw => 'Règle appliquée :';

  @override
  String get activityClosed => 'terminée';

  @override
  String routeRemoveTitle(String name) {
    return 'Supprimer la route « $name » ?';
  }

  @override
  String get routeRemoveBody =>
      'Son lien et son mot de passe ne pourront pas être récupérés ; il faudrait l’ajouter à nouveau.';

  @override
  String get routeRemove => 'Supprimer la route';

  @override
  String subscriptionRemoveTitle(String host) {
    return 'Supprimer l’abonnement $host ?';
  }

  @override
  String subscriptionRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ses $count routes seront aussi supprimées.',
      one: 'Sa route sera aussi supprimée.',
      zero: 'Il ne contient aucune route pour l’instant.',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionRemove => 'Supprimer l’abonnement';

  @override
  String get moreActions => 'Plus d’actions';

  @override
  String get autoConnectBodyMobile =>
      'Nearspan se connecte tout seul après un redémarrage du téléphone et après une panne';

  @override
  String get killSwitchBodyMobile =>
      'Si toutes les routes tombent, Internet reste coupé jusqu’au retour du VPN. Désactivé, le trafic passe entre-temps en direct, sans protection.';

  @override
  String get aboutPrivacy => 'Confidentialité';

  @override
  String get aboutLegal => 'Informations légales';

  @override
  String get privacyPolicyLink => 'Politique de confidentialité';

  @override
  String updateInstalledLine(String version) {
    return 'Vous avez $version';
  }

  @override
  String updateCheckedAt(String time) {
    return 'vérifié à $time';
  }

  @override
  String updateCheckedOn(String date) {
    return 'vérifié le $date';
  }

  @override
  String get updateNotesMore => 'Lire la suite';

  @override
  String get updateNotesLess => 'Afficher moins';

  @override
  String get agentsAccess => 'Accès des agents';

  @override
  String get agentsReadOnly => 'Les agents ne font que regarder';

  @override
  String get agentsMayChange => 'Les agents peuvent modifier les paramètres';

  @override
  String get agentsChoiceNote =>
      'Les agents déjà connectés gardent leur accès : reconnectez-les pour le changer.';

  @override
  String get agentsClient => 'Client';

  @override
  String get agentsAnyClient => 'Tout client';

  @override
  String get agentsCommandHint =>
      'Tout client MCP lance le serveur avec cette commande (stdio).';

  @override
  String get agentsJsonHint =>
      'Ou collez ceci dans la configuration MCP du client : la plupart acceptent ce format.';

  @override
  String agentsCursorHint(String file) {
    return 'Collez ceci dans $file.';
  }

  @override
  String agentsVsCodeHint(String file, String command) {
    return 'Collez ceci dans $file d’un projet, ou dans la configuration utilisateur via $command.';
  }

  @override
  String get debugLogTitle => 'Journal de débogage';

  @override
  String get debugLogOpen => 'Ouvrir le journal de débogage';

  @override
  String get debugLogBody =>
      'Un enregistrement détaillé du service Nearspan, pour le dépannage. Il contient des adresses, des routes et des noms d’appareils : ne le partagez qu’avec des personnes de confiance. Envoyé avec un commentaire, il est d’abord nettoyé.';

  @override
  String get logUnavailable =>
      'Le service Nearspan ne répond pas, le journal est donc indisponible. Redémarrez l’app ou l’ordinateur.';

  @override
  String get logUnavailableMobile =>
      'Le service Nearspan ne répond pas, le journal est donc indisponible. Redémarrez l’app ou le téléphone.';

  @override
  String get refresh => 'Actualiser';

  @override
  String get feedbackLogUnavailable =>
      'Journal indisponible : le service Nearspan ne répond pas.';

  @override
  String get feedbackMessageLabel => 'Message';

  @override
  String get feedbackSendHint => 'Écrivez un message';

  @override
  String get customRoutesFormatsTitle => 'Que puis-je coller ?';

  @override
  String get customRoutesFormats =>
      '• liens VLESS, Hysteria, Trojan, VMess, TUIC et SS\n• une clé Amnezia (vpn://)\n• une config WireGuard ou AmneziaWG\n• une config sing-box, Hiddify, Xray ou Clash\n• une URL d’abonnement\n• un proxy acheté : un lien socks5:// ou http://, une ligne du type host:port:login:password, ou le bouton « Ajouter un proxy »';

  @override
  String get routeSetsTitle => 'Ensembles de sites via cette route';

  @override
  String relayDeviceLine(String name, String server) {
    return 'Cet appareil : $name · relais $server';
  }

  @override
  String relayDeviceId(String id) {
    return 'ID de l’appareil : $id';
  }

  @override
  String shareSubscriptionFailing(String error) {
    return 'L’abonnement ne se met pas à jour en ce moment ($error). Le lien ne fonctionne peut-être plus.';
  }

  @override
  String get homeOpenDevices => 'Ouvrir les appareils';

  @override
  String get errAdminRequired =>
      'Seul un administrateur de cet ordinateur peut le faire. Connectez-vous en tant qu’administrateur et réessayez.';

  @override
  String deviceMovedTo(String device, String folder) {
    return '$device déplacé dans le dossier $folder';
  }

  @override
  String deviceMovedOut(String device) {
    return '$device n’est plus dans un dossier';
  }

  @override
  String get folderDropOut =>
      'Déposez ici pour sortir l’appareil de son dossier';

  @override
  String crashTitle(String product) {
    return '$product s’est fermé à cause d’une erreur';
  }

  @override
  String get crashBody =>
      'Un rapport aide à la corriger. Vous pouvez voir son contenu avant l’envoi.';

  @override
  String get crashShow => 'Afficher le rapport';

  @override
  String get crashSend => 'Envoyer le rapport';

  @override
  String get crashSkip => 'Ne pas envoyer';

  @override
  String get crashReportsLabel => 'Rapports de plantage';

  @override
  String get crashAsk => 'Demander avant l’envoi';

  @override
  String get crashAlways => 'Toujours envoyer';

  @override
  String get crashNever => 'Ne jamais envoyer';

  @override
  String crashReportSent(String id) {
    return 'Rapport envoyé. Numéro : $id.';
  }

  @override
  String get crashReportFailed =>
      'Le rapport n’a pas pu être envoyé. Il est conservé : l’application le proposera de nouveau au prochain démarrage.';

  @override
  String get crashReportsBody =>
      'Si Nearspan se ferme à cause d’une erreur, l’application propose d’envoyer un rapport au démarrage suivant. Les noms et les adresses sont retirés de son journal.';

  @override
  String get crashReportView => 'Rapport de plantage';

  @override
  String get dataTitle => 'Vos données';

  @override
  String get dataBody =>
      'Une copie de tout ce que Nearspan garde sur cet appareil, dans un fichier JSON : routes avec leurs liens, abonnements, ensembles de règles, paramètres et rapports de plantage. La suppression efface tout cela, comme après une nouvelle installation.';

  @override
  String get dataExport => 'Enregistrer une copie';

  @override
  String get dataErase => 'Supprimer mes données';

  @override
  String get dataEraseTitle => 'Supprimer vos données ?';

  @override
  String get dataEraseBody =>
      'Le VPN s’éteint, cet appareil quitte le relais, et vos routes, abonnements, ensembles de règles, dossiers, réseaux de confiance, paramètres, journaux et rapports de plantage sont supprimés. C’est irréversible. Si vous risquez d’avoir besoin d’une copie, enregistrez-la d’abord.';

  @override
  String get dataEraseConfirm => 'Supprimer';

  @override
  String dataSaved(String path) {
    return 'Copie enregistrée : $path';
  }

  @override
  String get dataSavedHere => 'Copie enregistrée';

  @override
  String dataSaveFailed(String reason) {
    return 'Impossible d’enregistrer le fichier : $reason';
  }

  @override
  String get dataErased => 'Vos données sont supprimées';

  @override
  String get devicesSort => 'Trier';

  @override
  String get devicesSortName => 'Par nom';

  @override
  String get devicesSortOnline => 'En ligne d’abord';

  @override
  String get devicesSortOs => 'Par système';

  @override
  String get filterOnline => 'En ligne';

  @override
  String get devicesFavorites => 'Favoris';

  @override
  String get devicesAll => 'Tous les appareils';

  @override
  String get favoriteAdd => 'Ajouter aux favoris';

  @override
  String get favoriteRemove => 'Retirer des favoris';

  @override
  String get deviceActions => 'Actions de l’appareil';

  @override
  String get deviceEdit => 'Nom et note';

  @override
  String deviceEditBody(String device) {
    return 'Votre nom et votre note ne sont visibles que sur cet appareil. Nom sur le réseau : $device.';
  }

  @override
  String get deviceLabel => 'Votre nom pour l’appareil';

  @override
  String get deviceNote => 'Note';

  @override
  String get deviceGroups => 'Groupes';

  @override
  String deviceGroupsFor(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Groupes de $count appareils',
      one: 'Groupes de $count appareil',
    );
    return '$_temp0';
  }

  @override
  String get deviceGroupNew => 'Nouveau groupe';

  @override
  String get deviceGroupExists => 'Un groupe porte déjà ce nom';

  @override
  String get deviceGroupsManage => 'Modifier les groupes';

  @override
  String get deviceGroupsCreate => 'Créer un groupe';

  @override
  String get deviceGroupsTitle => 'Groupes d’appareils';

  @override
  String get deviceGroupsBody =>
      'Un groupe est une étiquette : un appareil peut être dans plusieurs. Choisissez un groupe au-dessus de la liste pour ne voir que ses appareils.';

  @override
  String get deviceGroupsEmpty =>
      'Aucun groupe pour l’instant. Un groupe est une étiquette : un appareil peut être dans plusieurs, par exemple Bureau et Serveurs.';

  @override
  String get deviceGroupName => 'Nom du groupe';

  @override
  String get deviceGroupRename => 'Renommer le groupe';

  @override
  String get deviceGroupDelete => 'Supprimer le groupe';

  @override
  String deviceGroupDeleted(String group) {
    return 'Groupe $group supprimé';
  }

  @override
  String deviceGroupSize(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count appareils',
      one: '$count appareil',
    );
    return '$_temp0';
  }

  @override
  String get copyName => 'Copier le nom réseau';

  @override
  String get nameCopied => 'Nom copié';

  @override
  String get addressCopied => 'Adresse copiée';

  @override
  String get deviceSelect => 'Sélectionner';

  @override
  String get deviceUnselect => 'Désélectionner';

  @override
  String selectedCount(int count) {
    return 'Sélection : $count';
  }

  @override
  String get selectAll => 'Tout sélectionner';

  @override
  String get selectionClear => 'Effacer la sélection';

  @override
  String devicesMovedTo(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count appareils déplacés vers $folder',
      one: '$count appareil déplacé vers $folder',
    );
    return '$_temp0';
  }

  @override
  String devicesMovedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count appareils ne sont plus dans un dossier',
      one: '$count appareil n’est plus dans un dossier',
    );
    return '$_temp0';
  }

  @override
  String get devicesNoFilterMatch =>
      'Aucun appareil ne correspond à ces filtres';

  @override
  String get filtersReset => 'Réinitialiser les filtres';

  @override
  String get folderEmptyHint =>
      'Faites glisser un appareil ici, ou choisissez « Déplacer vers un dossier » dans son menu';

  @override
  String moveDevicesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Déplacer $count appareils',
      one: 'Déplacer $count appareil',
    );
    return '$_temp0';
  }

  @override
  String get statePinnedDown => 'La route épinglée ne répond pas';

  @override
  String statePinnedDownSub(String route) {
    return '$route est épinglée : rien ne passe par le VPN. Revenez en auto pour utiliser une autre route.';
  }

  @override
  String get vpnStartFailed => 'Le VPN n’a pas démarré.';

  @override
  String get errCoreTimeout =>
      'Le service Nearspan n’a pas répondu à temps. Réessayez.';

  @override
  String get errCoreLost =>
      'La connexion au service Nearspan a été interrompue. Réessayez.';

  @override
  String get errServerModeRequired =>
      'Cette clé est réservée aux serveurs. Créez une clé de connexion ordinaire pour cet appareil dans le panneau du relais.';

  @override
  String get errServerKeySpent =>
      'La clé de serveur a expiré, a été révoquée ou est épuisée. Créez-en une nouvelle dans le panneau du relais.';

  @override
  String get errMeshRulesExternal =>
      'Ce relais n’accepte pas encore de serveurs : son panneau ne gère pas les règles d’accès du réseau privé.';

  @override
  String get errServerNameShared =>
      'Un autre utilisateur du relais porte le même nom dans le réseau privé. L’administrateur doit renommer l’un des deux.';

  @override
  String get errServerMode =>
      'Nearspan fonctionne en mode serveur sur cet ordinateur : le VPN et ses routes n’y sont pas utilisés.';

  @override
  String get errMachineCopied =>
      'Cet ordinateur est une copie d’un autre. Ajoutez-le à nouveau au relais avec sa propre clé.';

  @override
  String get consentLater => 'Continuer, me demander plus tard';

  @override
  String get enrollWaiting =>
      'Connexion en cours. Cela peut prendre jusqu’à une minute et demie.';

  @override
  String get reasonNoConnection => 'pas de connexion au serveur';

  @override
  String reasonServerCode(String code) {
    return 'le serveur a répondu avec l’erreur $code';
  }

  @override
  String get retry => 'Réessayer';

  @override
  String setSavedNoRoute(String error) {
    return 'L’ensemble est enregistré, mais pas sa route. $error';
  }

  @override
  String get appsReadFailed => 'Impossible de lire la liste des applications.';

  @override
  String get activityFilterEmpty => 'Aucune connexion pour ce filtre.';

  @override
  String get activityShowAll => 'Tout afficher';

  @override
  String activityNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count nouvelles entrées',
      one: '$count nouvelle entrée',
    );
    return '$_temp0';
  }

  @override
  String activityCut(int count) {
    return 'Les $count dernières entrées sont affichées';
  }

  @override
  String activityAppsCut(int count) {
    return 'Les $count applications avec le plus de trafic sont affichées';
  }

  @override
  String keyValidUntil(String time) {
    return 'Valable jusqu’à $time';
  }

  @override
  String get keyExpired =>
      'Cette clé a expiré. Fermez la fenêtre et créez-en une nouvelle.';

  @override
  String get ruleGroupGone => 'groupe supprimé';
}
