// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Spanish Castilian (`es`).
class AppLocalizationsEs extends AppLocalizations {
  AppLocalizationsEs([String locale = 'es']) : super(locale);

  @override
  String get appTitle => 'Nearspan';

  @override
  String get navHome => 'Inicio';

  @override
  String get navDevices => 'Dispositivos';

  @override
  String get navExceptions => 'Excepciones';

  @override
  String get navActivity => 'Registro';

  @override
  String get navSettings => 'Ajustes';

  @override
  String get stateProtected => 'Protegido';

  @override
  String statePrimarySub(String route) {
    return 'Ruta principal · $route';
  }

  @override
  String get stateReserve => 'Protegido · respaldo';

  @override
  String stateReserveSub(String route, int minutes) {
    return '$route · principal caída hace $minutes min — comprobando';
  }

  @override
  String get stateReconnecting => 'Reconectando…';

  @override
  String stateReconnectingSub(int attempt, int seconds) {
    return 'Intento $attempt · siguiente en $seconds s';
  }

  @override
  String get stateStarting => 'Conectando…';

  @override
  String get stateStartingSub => 'Comprobando rutas';

  @override
  String get stateStartingNow => 'Iniciando la VPN';

  @override
  String get statePinned => 'Protegido · manual';

  @override
  String statePinnedSub(String route) {
    return 'Ruta $route fijada';
  }

  @override
  String get stateOff => 'Desconectado';

  @override
  String get stateOffSub => 'Pulsa «Conectar» para activar la VPN';

  @override
  String get connect => 'Conectar';

  @override
  String get disconnect => 'Desconectar';

  @override
  String get routesTitle => 'Rutas';

  @override
  String get routesAuto => 'Auto · por prioridad';

  @override
  String get routesPinnedHint => 'Fijada a mano';

  @override
  String get routeActive => 'activa';

  @override
  String get routeReady => 'lista';

  @override
  String get routeDown => 'caída';

  @override
  String get routeChecking => 'comprobando';

  @override
  String get routeIdle => 'inactiva';

  @override
  String get routePin => 'Fijar';

  @override
  String get routeUnpin => 'Volver a auto';

  @override
  String get routeSwitchHint => 'Cambiar a esta ruta';

  @override
  String latencyMs(int ms) {
    return '$ms ms';
  }

  @override
  String get statVpn => 'Por VPN';

  @override
  String get statDirect => 'Directo';

  @override
  String get statMesh => 'Entre dispositivos';

  @override
  String get statWindow => 'en las últimas 24 horas';

  @override
  String get quickAddTitle => 'Enviar un sitio o app directo';

  @override
  String get quickAddHint => 'Dominio, enlace, IP o app (.exe)';

  @override
  String get add => 'Añadir';

  @override
  String ruleAdded(String value, String action) {
    return 'Listo: $value → $action';
  }

  @override
  String get recentEvents => 'Eventos recientes';

  @override
  String get openActivity => 'Abrir registro';

  @override
  String get noEvents => 'Todo en calma por ahora';

  @override
  String eventSwitched(String from, String to) {
    return 'Cambio: $from → $to';
  }

  @override
  String get eventAllDown => 'Ninguna ruta responde — reconectando';

  @override
  String get eventRefresh => 'Actualizando ajustes desde el servidor';

  @override
  String get eventNetwork => 'La red cambió — comprobando rutas de nuevo';

  @override
  String get coreNotRunningTitle => 'El servicio Nearspan no está en marcha';

  @override
  String get coreNotRunningBody =>
      'La app no encuentra el núcleo del cliente. Inicia el servicio Nearspan y espera unos segundos.';

  @override
  String get coreNotAnsweringTitle => 'El servicio Nearspan no responde';

  @override
  String get coreNotAnsweringBody =>
      'El servicio está en marcha pero no informa de su estado, así que lo que ves puede estar desactualizado. Reinicia el servicio Nearspan o el equipo.';

  @override
  String get stateResetNotice =>
      'Parte de los datos guardados estaba dañada y no se pudo leer. Nearspan se inició sin ella y guardó una copia para soporte. Revisa tus ajustes y rutas.';

  @override
  String get exceptionsSubtitle =>
      'Qué va directo, por la VPN o se bloquea. Todo lo demás va por la VPN';

  @override
  String get smartFieldLabel => 'Añadir una excepción';

  @override
  String get smartFieldHint => 'Un enlace, dominio, IP o programa (steam.exe)';

  @override
  String get detectedEmpty => 'El tipo se detecta solo: sitio, IP o app';

  @override
  String detectedSite(String value) {
    return 'Sitio $value y todos sus subdominios';
  }

  @override
  String detectedIp(String value) {
    return 'Dirección IP o subred $value';
  }

  @override
  String detectedApp(String value) {
    return 'App $value';
  }

  @override
  String get detectedNothing =>
      'No parece un sitio, una IP ni una app. Ejemplos: youtube.com, 10.0.0.0/8, steam.exe';

  @override
  String get actionDirect => 'Directo';

  @override
  String get actionProxy => 'Por VPN';

  @override
  String get actionBlock => 'Bloquear';

  @override
  String get presetsTitle => 'Conjuntos';

  @override
  String get appBypassTitle => 'Apps fuera de la VPN';

  @override
  String get appBypassBody =>
      'Algunas apps se niegan a funcionar cuando ven una VPN. Las apps que elijas aquí usan la red normal y no notan la VPN.';

  @override
  String get appBypassPick => 'Elegir apps';

  @override
  String get appBypassSearch => 'Buscar una app';

  @override
  String presetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entradas',
      one: '$count entrada',
    );
    return '$_temp0';
  }

  @override
  String get setsEmpty =>
      'Un conjunto es una lista de sitios, direcciones y apps con una sola acción: directo, a través de la VPN o bloqueado. Todavía no hay ninguno: crea uno o importa archivos de conjuntos.';

  @override
  String get setNew => 'Nuevo conjunto';

  @override
  String get setImport => 'Importar';

  @override
  String get setExport => 'Exportar';

  @override
  String get fileTypeAll => 'Todos los archivos';

  @override
  String get setFromRelay => 'Del relay';

  @override
  String get setMine => 'Mi conjunto';

  @override
  String get setCopy => 'Copiar a mis conjuntos';

  @override
  String get setEditTitle => 'Editar conjunto';

  @override
  String get setDelete => 'Eliminar conjunto';

  @override
  String setDeleteTitle(String name) {
    return '¿Eliminar el conjunto $name?';
  }

  @override
  String get setDeleteBody =>
      'Sus sitios y direcciones vuelven a la ruta habitual. No se puede deshacer. Para guardar una copia, usa antes «Exportar».';

  @override
  String get delete => 'Eliminar';

  @override
  String get setName => 'Nombre';

  @override
  String get setAction => 'Acción';

  @override
  String get setEntries => 'Sitios, direcciones y apps';

  @override
  String get setEntriesHint =>
      'Un dominio, una dirección IP o una app por línea';

  @override
  String setCount(int count) {
    return 'Entradas: $count';
  }

  @override
  String setBadLines(String lines) {
    return 'No es un dominio, una dirección IP ni una app, líneas: $lines';
  }

  @override
  String get setNameRequired => 'Escribe un nombre';

  @override
  String setNameTooLong(int max) {
    return 'Como máximo $max caracteres';
  }

  @override
  String get setEmptyEntries =>
      'Añade al menos un dominio, una dirección IP o una app';

  @override
  String setTooMany(int max) {
    return 'Un conjunto admite como máximo $max entradas';
  }

  @override
  String errSetLimit(int max) {
    return 'Ya tienes el máximo de conjuntos: $max';
  }

  @override
  String errSetTotal(int max) {
    return 'Todos los conjuntos juntos admiten como máximo $max entradas';
  }

  @override
  String errSetEntry(String entry) {
    return 'No es un dominio, una dirección IP ni una app: $entry';
  }

  @override
  String get errSetNotFound => 'Este conjunto ya no existe';

  @override
  String get errSetRelayGone => 'El relay ya no tiene este conjunto';

  @override
  String get errSetSchema => 'No es un archivo de conjunto de Nearspan';

  @override
  String get errSetId =>
      'El identificador del conjunto en el archivo no es válido';

  @override
  String get errSetDuplicate => 'Otro archivo contiene el mismo conjunto';

  @override
  String get errSetAction => 'Acción desconocida';

  @override
  String get errSetName => 'El nombre debe tener de 1 a 80 caracteres';

  @override
  String get errSetFileTooLarge => 'El archivo pesa más de 2 MB';

  @override
  String get errSetFileUnreadable => 'No se puede leer el archivo';

  @override
  String get errSetFileJson => 'El archivo está dañado o no es un conjunto';

  @override
  String get setImportConfirmTitle => '¿Reemplazar conjuntos?';

  @override
  String get setImportConfirmBody =>
      'Estos conjuntos ya están en este dispositivo. Los archivos los reemplazarán:';

  @override
  String get setImportReplace => 'Reemplazar conjuntos';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return 'Añadidos: $added. Actualizados: $updated. Omitidos: $skipped.';
  }

  @override
  String get setImportNone => 'No se encontraron archivos de conjuntos';

  @override
  String setExportDone(int count) {
    return 'Archivos guardados: $count';
  }

  @override
  String setCopied(String name) {
    return 'Copiado a tus conjuntos: $name';
  }

  @override
  String get routeSetBody => 'Los sitios de este conjunto salen por esta ruta.';

  @override
  String get yourRules => 'Tus reglas';

  @override
  String get noRules => 'Aún no tienes reglas propias';

  @override
  String removeRule(String value) {
    return 'Eliminar regla $value';
  }

  @override
  String get kindSite => 'Sitio';

  @override
  String get kindIp => 'IP';

  @override
  String get kindApp => 'App';

  @override
  String get activitySubtitle => 'Qué app va a dónde, por qué ruta y por qué';

  @override
  String get live => 'En vivo';

  @override
  String get filterAll => 'Todo';

  @override
  String get viewConnections => 'Conexiones';

  @override
  String get viewApps => 'Por app';

  @override
  String get pathDirect => 'Directo';

  @override
  String get pathMesh => 'Entre dispositivos';

  @override
  String pathVpn(String route) {
    return 'VPN · $route';
  }

  @override
  String get whyDefault =>
      'Regla por defecto: todo lo que no está en excepciones va por la VPN';

  @override
  String whyRule(String rule) {
    return 'Regla aplicada: $rule';
  }

  @override
  String get inProgress => 'en curso';

  @override
  String get unknownApp => 'Sistema';

  @override
  String get noConnections => 'Aún no hay conexiones';

  @override
  String sendDirect(String dest) {
    return 'Enviar $dest directo';
  }

  @override
  String sendVpn(String dest) {
    return 'Enviar $dest por VPN';
  }

  @override
  String get privacyNote =>
      'El registro se guarda solo en este dispositivo, durante 24 horas.';

  @override
  String get devicesSubtitle => 'Tu red privada';

  @override
  String thisDevice(String name) {
    return 'Este equipo · $name';
  }

  @override
  String get allowRdp => 'Permitir conexiones a este PC';

  @override
  String get allowRdpBody =>
      'Por RDP, solo desde tus dispositivos. El puerto sigue cerrado a internet y a la red local.';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get languageSystem => 'Como el sistema';

  @override
  String get settingsAppearance => 'Apariencia';

  @override
  String get themeModeLabel => 'Tema';

  @override
  String get themeSystem => 'Igual que el sistema';

  @override
  String get themeDark => 'Oscuro';

  @override
  String get themeLight => 'Claro';

  @override
  String get paletteLabel => 'Paleta';

  @override
  String get killSwitch => 'Kill switch';

  @override
  String get killSwitchBody =>
      'Si todas las rutas caen, internet queda bloqueado hasta que vuelva la VPN. La red local y RDP siguen funcionando. Apagado: mientras tanto el tráfico va directo, sin protección.';

  @override
  String version(String version) {
    return 'Versión $version';
  }

  @override
  String get welcomeTitle => 'Bienvenido';

  @override
  String get welcomeBody =>
      'Elige un idioma. Puedes cambiarlo cuando quieras en Ajustes.';

  @override
  String get next => 'Siguiente';

  @override
  String get back => 'Atrás';

  @override
  String get enrollTitle => 'Añade este dispositivo a tu relay';

  @override
  String get enrollBody =>
      'Escribe la dirección del servidor de tu relay y una clave de conexión. Las obtienes en el panel del relay o en cualquiera de tus dispositivos con Nearspan: Dispositivos → Añadir dispositivo. Un enlace con ambas rellena los dos campos a la vez.';

  @override
  String get enrollButton => 'Añadir al relay';

  @override
  String get doneTitle => 'Todo listo';

  @override
  String get doneBody =>
      'El dispositivo está añadido. Las rutas se configuran solas.';

  @override
  String get startUsing => 'Conectar';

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
    return '$online de $total en línea';
  }

  @override
  String get meshStopped =>
      'La red privada está apagada: tus dispositivos no ven este PC.';

  @override
  String get deviceOnline => 'en línea';

  @override
  String get deviceOffline => 'sin conexión';

  @override
  String get deviceThis => 'este PC';

  @override
  String pathDirectMs(int ms) {
    return 'Directo · $ms ms';
  }

  @override
  String pathRelayMs(String relay, int ms) {
    return '$ms ms · vía relay ($relay)';
  }

  @override
  String pathFailed(String error) {
    return 'Sin conexión: $error';
  }

  @override
  String get checkPath => 'Comprobar conexión';

  @override
  String get connectRdp => 'Conectar';

  @override
  String get rdpOn =>
      'Activado · el puerto solo está abierto para tus dispositivos';

  @override
  String rdpPeerSignIn(String user) {
    return 'Inicia sesión como $user con la contraseña de esa cuenta de Windows (el PIN no sirve)';
  }

  @override
  String get rdpPeerSignInUnknown =>
      'Inicia sesión con la cuenta de Windows de ese equipo y su contraseña (el PIN no sirve)';

  @override
  String get rdpPeerNotReady =>
      'Este PC no acepta conexiones. En él: Nearspan → Dispositivos → «Permitir conexiones a este PC».';

  @override
  String rdpPeerNoPassword(String user) {
    return 'La cuenta $user no tiene contraseña: Windows no la dejará entrar de forma remota. Ponle una contraseña en ese equipo.';
  }

  @override
  String get rdpNoPassword =>
      'Tu cuenta de Windows no tiene contraseña: no puede iniciar sesión de forma remota. Pon una contraseña en la Configuración de Windows.';

  @override
  String get rdpOff => 'Desactivado · nadie puede conectarse a este PC';

  @override
  String rdpUnsupported(String edition) {
    return 'Windows $edition no acepta conexiones RDP entrantes. Desde este PC puedes conectarte a otros.';
  }

  @override
  String get rdpBuiltinOpen =>
      'Las reglas integradas de Windows permiten RDP desde cualquier dirección, no solo desde tus dispositivos.';

  @override
  String get rdpCloseBuiltin => 'Permitir solo mis dispositivos';

  @override
  String get rdpSignInHint =>
      'Inicia sesión con la contraseña de tu cuenta de Windows: el PIN no sirve para RDP.';

  @override
  String get enrollCodeLabel => 'Clave de conexión';

  @override
  String get enrollServerLabel => 'Dirección del servidor';

  @override
  String get enrollServerRequired => 'Escribe la dirección del servidor';

  @override
  String get enrollKeyRequired => 'Escribe la clave de conexión';

  @override
  String get errInvalidCode =>
      'La clave de conexión no es válida o caducó: pide una nueva';

  @override
  String errKeyNotOnServer(String server) {
    return 'La clave de conexión no sirvió en $server: no es válida, caducó o la emitió otro servidor. Revisa la dirección y la clave, o pide una clave nueva.';
  }

  @override
  String errServerUnreachable(String server) {
    return 'No se puede conectar con $server. Revisa la dirección y la conexión a internet, e inténtalo de nuevo.';
  }

  @override
  String get errInvalidServer =>
      'Esto no es una dirección de servidor. Escribe un dominio o una dirección IP, por ejemplo relay.example.com.';

  @override
  String get errInvalidLink =>
      'El enlace tiene una dirección no válida. Copia el enlace de nuevo o escribe la dirección del servidor y la clave.';

  @override
  String get linkEnrolledTitle => 'Este dispositivo ya está añadido';

  @override
  String linkEnrolledBody(String server) {
    return 'Está conectado al relay $server, así que el enlace no se usó y nada ha cambiado. Para pasar este dispositivo a otro relay, primero pulsa «Desconectar el relay» en Ajustes y luego abre el enlace otra vez.';
  }

  @override
  String get linkUnreadable =>
      'Este enlace no sirve para conectarse. Copia el enlace del panel del relay otra vez o escribe la dirección del servidor y la clave.';

  @override
  String get errRateLimited => 'Demasiados intentos: espera 15 minutos';

  @override
  String get errInactive =>
      'La cuenta no está activa: contacta con el administrador';

  @override
  String get errDeviceLimit =>
      'Límite de dispositivos alcanzado: revoca uno antiguo en el panel';

  @override
  String get errPanelUnavailable =>
      'El servidor no responde: revisa la conexión e inténtalo de nuevo';

  @override
  String get errRevoked =>
      'Este dispositivo fue revocado. Introduce una clave de conexión nueva para volver a conectarlo.';

  @override
  String errGeneric(String error) {
    return 'No funcionó: $error';
  }

  @override
  String get addDevice => 'Añadir dispositivo';

  @override
  String get addDeviceTitle => 'Clave de conexión para un dispositivo nuevo';

  @override
  String get addDeviceBody =>
      'Instala Nearspan en el dispositivo nuevo y escribe la dirección del servidor y esta clave, o pega allí el enlace. La clave sirve una vez y caduca en 10 minutos.';

  @override
  String get copyServer => 'Copiar la dirección del servidor';

  @override
  String get copyKey => 'Copiar la clave';

  @override
  String get close => 'Cerrar';

  @override
  String get dialogUnsavedTitle => '¿Cerrar sin guardar?';

  @override
  String get dialogUnsavedBody =>
      'Lo que ha escrito en esta ventana se perderá.';

  @override
  String get dialogUnsavedKeep => 'Seguir editando';

  @override
  String get dialogUnsavedDiscard => 'Cerrar sin guardar';

  @override
  String get refreshConfig => 'Actualizar ajustes desde el servidor';

  @override
  String get configUpdated => 'Ajustes actualizados';

  @override
  String get configUnchanged => 'Los ajustes ya están al día';

  @override
  String get enterNewCode => 'Introducir una clave de conexión nueva';

  @override
  String deviceIdentity(String id, String server) {
    return 'Dispositivo $id · $server';
  }

  @override
  String get stateRetrying => 'Sin conexión';

  @override
  String stateRetryingSub(int seconds) {
    return 'Reintentando en $seconds s';
  }

  @override
  String get autoConnect => 'Conectar automáticamente';

  @override
  String get autoConnectBody =>
      'Nearspan se conecta solo al encender el equipo y tras los fallos';

  @override
  String get launchAtLogin => 'Iniciar en la bandeja al iniciar sesión';

  @override
  String get launchAtLoginBody =>
      'Nearspan se inicia minimizado en su icono de la bandeja al iniciar sesión en el equipo.';

  @override
  String get customRoutesTitle => 'Tus propias rutas';

  @override
  String get customRoutesBody =>
      'Si las rutas del relay no están disponibles (por ejemplo, con listas blancas), Nearspan cambia a las tuyas. Pega un enlace, una clave, una configuración o una URL de suscripción.';

  @override
  String get customRoutesHint => 'vless://… o https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return 'Rutas añadidas: $count';
  }

  @override
  String get customRoutesEmpty =>
      'No tienes rutas propias: solo se usan las del relay';

  @override
  String get routeCustomBadge => 'tuya';

  @override
  String get subscriptionsTitle => 'Suscripciones';

  @override
  String subscriptionInfo(int count, String time) {
    return 'Rutas: $count · actualizada $time';
  }

  @override
  String subscriptionError(String error) {
    return 'No se pudo actualizar: $error';
  }

  @override
  String get refreshSubscriptions => 'Actualizar suscripciones';

  @override
  String get remove => 'Eliminar';

  @override
  String detectedMany(int count) {
    return 'Reconocidas: $count';
  }

  @override
  String detectedSkipped(int count) {
    return 'sin reconocer: $count';
  }

  @override
  String rulesAdded(int count, String action) {
    return 'Hecho: $count → $action';
  }

  @override
  String get smartFieldBulkHint =>
      'Puedes pegar una lista entera, separada por comas, espacios o saltos de línea';

  @override
  String get rdpSetup => 'Configurar el acceso remoto';

  @override
  String get rdpSetupBody =>
      'Con un clic: activa el Escritorio remoto y NLA, inicia el servicio, abre el firewall solo a tus dispositivos y permite que tu cuenta inicie sesión.';

  @override
  String get rdpRepair => 'Corregir la configuración';

  @override
  String get rdpTurnOff => 'Desactivar el acceso';

  @override
  String get rdpDone =>
      'Listo: tus dispositivos ya pueden conectarse a este PC';

  @override
  String get rdpCheckEnabled => 'Escritorio remoto activado';

  @override
  String get rdpCheckNla => 'NLA activada';

  @override
  String get rdpCheckService => 'El servicio de Escritorio remoto está activo';

  @override
  String get rdpCheckFirewall => 'Firewall: RDP solo desde tus dispositivos';

  @override
  String get rdpCheckPing => 'Firewall: ping desde tus dispositivos';

  @override
  String rdpCheckUser(String user) {
    return 'La cuenta $user puede iniciar sesión';
  }

  @override
  String get rdpCheckListening => 'El puerto 3389 acepta conexiones';

  @override
  String get errNeedsAdmin =>
      'Se necesitan derechos de administrador. Reinstala Nearspan y su servicio hará la configuración.';

  @override
  String get meshAlways => 'Red privada siempre activa';

  @override
  String get meshAlwaysBody =>
      'Tus dispositivos pueden conectarse a este PC incluso con la VPN desactivada';

  @override
  String get stateOffMeshSub =>
      'VPN desactivada · red privada activa, RDP disponible';

  @override
  String stateRetryingMeshSub(int seconds) {
    return 'Reintentando en $seconds s · RDP disponible';
  }

  @override
  String get settingsConnection => 'Conexión';

  @override
  String get settingsDevice => 'Este dispositivo';

  @override
  String get meshNeedsLogin =>
      'Este dispositivo salió de la red privada: introduce una clave de conexión nueva.';

  @override
  String get backToApp => 'Volver a la aplicación';

  @override
  String get errVpnPermission =>
      'Android necesita permiso de VPN para conectarse. Toca Conectar de nuevo y permítelo.';

  @override
  String rdpPhoneTitle(String name) {
    return 'Conectar a $name';
  }

  @override
  String get rdpPhoneSteps =>
      'La dirección se copiará. En Windows App toca «+» → «Agregar PC», pégala e inicia sesión con la contraseña de tu cuenta de Windows (el PIN no sirve). Solo una vez: luego el PC queda en la lista.';

  @override
  String get rdpPhoneOpen => 'Copiar la dirección y abrir Windows App';

  @override
  String get diagnostics => 'Diagnóstico';

  @override
  String get diagnosticsBody =>
      'El registro del núcleo para resolver problemas. Contiene direcciones y rutas, pero no contraseñas ni claves.';

  @override
  String get showLog => 'Mostrar el registro';

  @override
  String get copyLog => 'Copiar el registro';

  @override
  String get copied => 'Copiado';

  @override
  String get agentsTitle => 'Agentes de IA';

  @override
  String get agentsBody =>
      'Los agentes ven el estado de la VPN, las rutas, el registro de conexiones, los dispositivos y las excepciones; con permiso, también fijan rutas y gestionan excepciones y conjuntos de reglas. Un agente que ejecuta programas en este equipo puede llegar al núcleo directamente: conecta solo agentes de confianza.';

  @override
  String get agentsDesktopHint =>
      'Settings → Developer → Edit Config: pega esto y reinicia la aplicación.';

  @override
  String get agentsCodeHint => 'Ejecuta esto en PowerShell.';

  @override
  String get agentsCopy => 'Copiar';

  @override
  String stateBlockingSub(int seconds) {
    return 'Hasta que vuelva la VPN · reintento en $seconds s';
  }

  @override
  String get stateHeldSub => 'Pulsa «Desconectar» para abrirlo';

  @override
  String killSwitchFailed(String error) {
    return 'No se pudo activar el kill switch: $error';
  }

  @override
  String get trayOpen => 'Abrir Nearspan';

  @override
  String get trayQuit => 'Salir de la app (la VPN sigue funcionando)';

  @override
  String stateFailOpenSub(int seconds) {
    return 'El tráfico va directo (kill switch apagado) · próxima prueba en $seconds s';
  }

  @override
  String get stateStuck => 'La VPN no arranca';

  @override
  String get stateStuckSub => 'Adaptador de red ocupado, hay que reiniciar';

  @override
  String get adapterStuckTitle => 'Reiniciar lo resolverá';

  @override
  String get adapterStuckBody =>
      'El sistema no libera el adaptador de red de una conexión anterior, por eso la VPN no arranca.';

  @override
  String get adapterStuckHeld =>
      'Hasta el reinicio, el kill switch mantiene Internet bloqueado.';

  @override
  String get notRecoveringTitle => 'La VPN no se recuperó sola';

  @override
  String get notRecoveringBody =>
      'El servidor responde, pero nada pasa por la VPN. Conectar de nuevo no ayudó. Prueba a reiniciar el equipo.';

  @override
  String get updateRestartTitle =>
      'Reinicia el equipo para terminar la actualización';

  @override
  String get updateRestartBody =>
      'La versión anterior de Nearspan no se cerró. La nueva arrancará tras el reinicio; hasta entonces la VPN y la red privada están apagadas.';

  @override
  String get restartComputer => 'Reiniciar';

  @override
  String get openWithoutVpn => 'Abrir Internet sin la VPN';

  @override
  String get restartConfirmTitle => '¿Reiniciar el equipo?';

  @override
  String get restartConfirmBody =>
      'Guarda antes tu trabajo en los programas abiertos: se cerrarán.';

  @override
  String get restartFailed =>
      'El reinicio no empezó. Reinicia el equipo desde el menú Inicio.';

  @override
  String get stateNoDns => 'Los sitios no se abren';

  @override
  String stateNoDnsSub(String route) {
    return '$route responde, pero los nombres de los sitios no se resuelven';
  }

  @override
  String get updatesTitle => 'Actualizaciones';

  @override
  String get updateChecking => 'Buscando actualizaciones…';

  @override
  String updateDownloading(String version, int percent) {
    return 'Descargando la versión $version · $percent %';
  }

  @override
  String updateReady(String version) {
    return 'La versión $version está lista';
  }

  @override
  String updateInstalling(String version) {
    return 'Instalando $version: la app se reiniciará';
  }

  @override
  String updateFailed(String error) {
    return 'No se pudo actualizar: $error';
  }

  @override
  String get updateOffline =>
      'No se pudo conectar con el servidor de actualizaciones. Nearspan lo intentará de nuevo más tarde.';

  @override
  String get updateUpToDate => 'Tienes la última versión';

  @override
  String get updateDevBuild =>
      'Compilación de desarrollo: actualizaciones desactivadas';

  @override
  String get updateCheck => 'Buscar';

  @override
  String get updateInstall => 'Instalar';

  @override
  String updateInstallVersion(String version) {
    return 'Instalar la actualización $version';
  }

  @override
  String get updateBeta => 'Versiones beta';

  @override
  String get updateBetaBody =>
      'Recibir las versiones nuevas antes que los demás';

  @override
  String get shareStats => 'Enviar estadísticas de uso';

  @override
  String get shareStatsBody =>
      'Versión, sistema, inicios y duración de las sesiones. Sin archivos, nombres ni direcciones.';

  @override
  String get installIdLabel => 'Número de instalación';

  @override
  String get installIdHint =>
      'Con él, el estudio encuentra los datos de esta instalación si usted pide que se eliminen.';

  @override
  String get installIdOld => 'Número de instalación anterior';

  @override
  String installIdOldHint(String email) {
    return 'Para que el estudio elimine lo que ya se envió, mande este número a $email. Después no volverá a mostrarse aquí.';
  }

  @override
  String get installIdCopied => 'Número copiado';

  @override
  String get serverReports => 'Enviar al servidor el estado de la conexión';

  @override
  String get serverReportsBody =>
      'Cada 15 minutos el dispositivo informa al servidor Relay de qué rutas responden y con qué rapidez. No se envían las direcciones de los sitios, el volumen de tráfico ni las direcciones de tus propias rutas.';

  @override
  String get consentTitle => '¿Quieres ayudar a mejorar Nearspan?';

  @override
  String get consentBody =>
      'Nearspan puede enviar estadísticas anónimas al estudio: versión, sistema, inicios y duración de las sesiones. Nunca se envían archivos, nombres ni direcciones. Puedes cambiarlo en Ajustes → Privacidad.';

  @override
  String get consentUpdates =>
      'La búsqueda de actualizaciones funciona por separado y envía la versión, el sistema y un número de instalación aleatorio.';

  @override
  String get consentYes => 'Enviar estadísticas';

  @override
  String get consentNo => 'No enviar';

  @override
  String get settingsPrivacy => 'Privacidad';

  @override
  String get errInstallPermission =>
      'Permite que Nearspan instale apps (la pantalla ya está abierta) y vuelve a tocar Instalar';

  @override
  String get save => 'Guardar';

  @override
  String get routesDragHint => 'Arrastra el número para cambiar la prioridad';

  @override
  String routesDownGroup(int count) {
    return 'Sin respuesta ($count): vuelven a su lugar en cuanto respondan';
  }

  @override
  String routesShowAll(int count) {
    return 'Mostrar todas las rutas ($count)';
  }

  @override
  String get routesShowFewer => 'Mostrar menos';

  @override
  String get networkTitle => 'Red privada';

  @override
  String get networkBody =>
      'Los dispositivos de una red se ven entre sí: RDP funciona sin abrir puertos, incluso con la VPN apagada.';

  @override
  String get networkRelay => 'Nearspan Relay';

  @override
  String get networkHeadscale => 'Headscale propio';

  @override
  String get networkTailscale => 'Tailscale';

  @override
  String get networkNone => 'Sin red privada';

  @override
  String get networkRelayBody =>
      'La red de tu relay: incluye todos los dispositivos añadidos con una clave de conexión y las carpetas del panel.';

  @override
  String get networkHeadscaleBody =>
      'Tu servidor Headscale: indica su dirección y una clave (preauth key) para este dispositivo.';

  @override
  String get networkTailscaleBody =>
      'Tailscale oficial: tras «Unirse», inicia sesión en tu cuenta en el navegador.';

  @override
  String get networkNoneBody =>
      'Solo VPN: otros dispositivos no podrán conectarse a este por RDP.';

  @override
  String get headscaleUrl => 'Dirección de Headscale';

  @override
  String get headscaleKey => 'Clave del dispositivo (preauth key)';

  @override
  String get headscaleKeyHint =>
      'En el servidor: headscale preauthkeys create --user <nombre>';

  @override
  String get networkJoin => 'Unirse';

  @override
  String get networkJoined => 'Conectado';

  @override
  String get tailscaleSignIn => 'Iniciar sesión en Tailscale';

  @override
  String get tailscaleSignInBody =>
      'Inicia sesión en el navegador y el dispositivo se unirá a la red';

  @override
  String networkOnline(String name) {
    return 'La red $name funciona';
  }

  @override
  String get networkUnnamed => 'La red privada funciona';

  @override
  String get networkConnecting => 'Uniéndose a la red…';

  @override
  String get meshNeedsSignIn =>
      'La red pide iniciar sesión de nuevo o introducir una clave nueva.';

  @override
  String get devicesSearch => 'Buscar dispositivos';

  @override
  String get foldersRelay => 'Carpetas del relay';

  @override
  String get foldersLocal => 'Mis carpetas';

  @override
  String get folderNew => 'Nueva carpeta';

  @override
  String get folderName => 'Nombre de la carpeta';

  @override
  String get folderRename => 'Cambiar nombre';

  @override
  String get folderDelete => 'Eliminar carpeta';

  @override
  String get folderNone => 'Sin carpeta';

  @override
  String get moveToFolder => 'Mover a carpeta';

  @override
  String get relayNotConnected =>
      'Nearspan Relay no está conectado: la VPN usa tus propios servidores.';

  @override
  String get relayConnect => 'Conectar con un relay';

  @override
  String get chooseTitle => '¿Cómo te conectas?';

  @override
  String get chooseBody =>
      'Empieza con cualquiera; añade los demás después en Ajustes.';

  @override
  String get chooseRelay => 'Servidor de Nearspan Relay';

  @override
  String get chooseRelayBody =>
      'VPN, excepciones y red privada del panel, con la dirección del servidor y una clave de conexión de un solo uso';

  @override
  String get chooseServer => 'Servidor propio';

  @override
  String get chooseServerBody =>
      'Un enlace o una clave: VLESS, Hysteria, Trojan, VMess, TUIC, WireGuard, AmneziaWG';

  @override
  String get chooseNetwork => 'Solo una red privada';

  @override
  String get chooseNetworkBody =>
      'Headscale propio o Tailscale: RDP entre dispositivos sin VPN';

  @override
  String get serverTitle => 'Añade un servidor';

  @override
  String get serverBody =>
      'Pega un enlace (vless://, hy2://, trojan://, vmess://, tuic://, ss://…), una clave de Amnezia (vpn://), una configuración de WireGuard o AmneziaWG, una configuración de sing-box, Hiddify, Xray o Clash, o una URL de suscripción.';

  @override
  String get serverField => 'Enlace, clave o configuración';

  @override
  String get serverAdd => 'Añadir';

  @override
  String get serverNothingFound =>
      'No hay ningún servidor utilizable en este texto.';

  @override
  String get errNoRoutes =>
      'Primero añade un servidor: un relay con una clave de conexión o tu propio enlace.';

  @override
  String get noRoutesHint =>
      'Para activar la VPN, añade un servidor: tu enlace o un relay con una clave de conexión.';

  @override
  String get addServer => 'Añadir servidor';

  @override
  String get routesEmpty =>
      'Aún no hay rutas. Añade tu servidor o conecta un Nearspan Relay con una clave de conexión.';

  @override
  String get leaveRelay => 'Desconectar el relay';

  @override
  String get leaveRelayTitle => '¿Desconectar Nearspan Relay?';

  @override
  String get leaveRelayBody =>
      'Las rutas, los conjuntos de reglas y la red privada del relay se quitarán de este dispositivo. Tus servidores y tu red se quedan. Una clave de conexión nueva lo vuelve a conectar.';

  @override
  String get workWithoutRelay => 'Seguir sin el relay';

  @override
  String get networkTurnOff => 'Apagar la red privada';

  @override
  String get networkIsOff => 'La red privada está apagada';

  @override
  String get signInPage => 'Abrir la página de inicio de sesión';

  @override
  String get errRoutesUnrecognized =>
      'No se encontró ninguna ruta. Sirven: enlaces (vless://, vmess://, trojan://, hy2://, ss://, tuic://…), una configuración de sing-box, Hiddify, Xray o Clash, una configuración de WireGuard o AmneziaWG, una URL de suscripción y un proxy: socks5://, http://, https:// o una línea como host:puerto:usuario:contraseña.';

  @override
  String errRouteInvalid(String detail) {
    return 'La ruta se reconoció, pero no se puede usar: $detail';
  }

  @override
  String get errRoutesLimit =>
      'Puedes tener como máximo 32 rutas propias. Elimina algunas e inténtalo de nuevo.';

  @override
  String get share => 'Compartir';

  @override
  String get shareRouteTitle => 'Compartir ruta';

  @override
  String get shareSubscriptionTitle => 'Compartir suscripción';

  @override
  String get shareSecretWarning =>
      'El enlace contiene la clave de acceso al servidor. Quien lo reciba podrá usar el servidor a tu costa. Envíalo solo a personas de confianza.';

  @override
  String get shareQrHint =>
      'Escanea el código con una app en otro dispositivo, o copia el enlace y pégalo allí.';

  @override
  String get shareQrTooLong =>
      'El enlace es demasiado largo para un código QR: cópialo.';

  @override
  String get shareQrLabel => 'Código QR con el enlace';

  @override
  String get shareCopy => 'Copiar enlace';

  @override
  String get routeBroken => 'con error';

  @override
  String get routeServicesBadge => 'solo para los servicios elegidos';

  @override
  String get routeViaVpn => 'a través de la VPN';

  @override
  String get routeDirectly => 'directamente';

  @override
  String get routeUse => 'Para qué sirve la ruta';

  @override
  String get routeServicesOnly => 'Solo para los servicios elegidos';

  @override
  String get routeServicesOnlyBody =>
      'La ruta no participa en el cambio automático: por ella pasa solo lo que le asignes. Así un proxy de pago no acabará llevando todo tu tráfico.';

  @override
  String get routeThroughVpn => 'Conectarse a ella a través de la VPN';

  @override
  String get routeThroughVpnBody =>
      'La conexión con el proxy va dentro de la VPN: tu proveedor no ve ni el proxy ni su contraseña y no puede bloquearlo. Desactívalo si el proxy solo acepta tu dirección de casa.';

  @override
  String get routeThroughVpnLocal =>
      'El proxy está en este dispositivo o en la red local: la conexión con él siempre es directa.';

  @override
  String get exitCheck => 'Comprobar qué dirección ven los sitios';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'Los sitios ven la dirección $ip ($country), respuesta en $ms ms';
  }

  @override
  String get exitVpnOff => 'Activa la VPN para comprobar la dirección.';

  @override
  String get exitFailed =>
      'La ruta no responde. Comprueba la dirección, el usuario y la contraseña.';

  @override
  String get proxyAddedForServices =>
      'El proxy se añadió como salida para los servicios elegidos. Pulsa el icono de ajustes junto a él para elegir los servicios.';

  @override
  String get errLastRoute =>
      'Es la única ruta para conectarse: no puede quedar solo para los servicios elegidos.';

  @override
  String get errBusy => 'Espera: la acción anterior aún no ha terminado.';

  @override
  String get ruleRouteAuto => 'Ruta de la VPN (auto)';

  @override
  String get ruleRouteLabel => 'Por qué ruta';

  @override
  String ruleVia(String route) {
    return 'por $route';
  }

  @override
  String get tourWelcomeTitle => 'Te damos la bienvenida a Nearspan';

  @override
  String get tourWelcomeBody =>
      'Nearspan une tus ordenadores y teléfonos en una red privada y envía tu conexión a internet a través de tu propio servidor. En un par de minutos sabrás dónde está cada cosa.';

  @override
  String get tourStart => 'Empezar';

  @override
  String get tourSkip => 'Omitir';

  @override
  String get tourDone => 'Listo';

  @override
  String get tourConnectTitle => 'Conexión';

  @override
  String get tourConnectBody =>
      'Un solo botón activa y desactiva la protección. El anillo que lo rodea y el texto de debajo indican qué ocurre.';

  @override
  String get tourSettingsTitle => 'Ajustes';

  @override
  String get tourSettingsBody => 'Todo lo que cambias pocas veces.';

  @override
  String get tourConnectPoints =>
      'anillo verde: protegido, el tráfico va por la ruta principal\namarillo: la ruta principal no responde, funciona una de reserva\nazul con un arco en movimiento: conectando';

  @override
  String get tourRoutesBody =>
      'Varios caminos llevan a tu servidor. Nearspan los comprueba y pasa al siguiente por sí solo cuando el actual deja de responder.';

  @override
  String get tourRoutesPoints =>
      'toca una ruta para cambiar a ella; «Volver a auto» está en su menú\narrastra un número para cambiar el orden\nañade tus propios proxies y suscripciones en Ajustes';

  @override
  String get tourDevicesBody =>
      'Tus ordenadores y teléfonos en una sola red privada, estén donde estén.';

  @override
  String get tourDevicesPoints =>
      'cada uno con su dirección y su camino: directo o a través del servidor\nescritorio remoto de Windows con un clic\ncarpetas y búsqueda cuando hay muchos';

  @override
  String get tourExceptionsBody =>
      'Aquí decides qué va directo o se bloquea. Todo lo demás va por la VPN.';

  @override
  String get tourExceptionsPoints =>
      'pega un sitio, una IP o una app: el tipo se detecta solo\ntres acciones: directo, por la VPN o bloquear\nlos conjuntos de reglas, tuyos y del relay, se activan con un interruptor';

  @override
  String get tourActivityBody =>
      'Toca una entrada para ver por qué tomó ese camino y enviarla por otro. Las entradas se guardan 24 horas y solo en este dispositivo.';

  @override
  String get tourSettingsPoints =>
      'idioma, tema y paleta\ntus propias rutas desde un enlace o una suscripción, que puedes compartir con un código QR\nactualizaciones, la red privada y este recorrido de nuevo';

  @override
  String get tourDoneTitle => 'Todo listo para empezar';

  @override
  String get tourDoneBody => 'Pulsa este botón para activar la VPN.';

  @override
  String get tourDoneBodyNoRoutes =>
      'Para activar la VPN, añade un servidor en Ajustes.';

  @override
  String get tourDoneAndroid =>
      'La primera vez, Android pide permiso para la VPN y Nearspan pregunta por la notificación.';

  @override
  String get tourAgainTitle => 'Introducción';

  @override
  String get tourAgainBody =>
      'Un recorrido por todas las secciones: conexión, rutas, dispositivos, excepciones, registro y ajustes. Lleva un par de minutos.';

  @override
  String get tourAgain => 'Ver la introducción otra vez';

  @override
  String get aboutTitle => 'Acerca de';

  @override
  String get aboutFree =>
      'Software libre: puedes estudiarlo, modificarlo y compartirlo según la GNU GPL, versión 3 o posterior. Se ofrece sin garantía.';

  @override
  String get aboutSite => 'Sitio del producto';

  @override
  String get aboutWhatsNew => 'Novedades';

  @override
  String get aboutSource => 'Código fuente';

  @override
  String get aboutLicence => 'Licencia';

  @override
  String get licenceCopy => 'Copiar texto';

  @override
  String get aboutLicences => 'Licencias de terceros';

  @override
  String get aboutCopy => 'Copiar detalles';

  @override
  String get licencesCore => 'Núcleo de red';

  @override
  String get licencesApp => 'Aplicación';

  @override
  String get licencesVendored =>
      'copia incluida en Nearspan, con nuestros cambios';

  @override
  String get proxyAdd => 'Añadir proxy';

  @override
  String get proxyEdit => 'Editar proxy';

  @override
  String get proxyType => 'Tipo';

  @override
  String get proxyAddress => 'Dirección';

  @override
  String get proxyAddressHint =>
      'Puedes pegar aquí la línea completa del vendedor o un enlace: los demás campos se rellenan solos.';

  @override
  String get proxyPort => 'Puerto';

  @override
  String get proxyLogin => 'Usuario (si lo hay)';

  @override
  String get proxyPassword => 'Contraseña (si la hay)';

  @override
  String get proxyPasswordKeep =>
      'Déjalo vacío para conservar la contraseña actual.';

  @override
  String get proxyPasswordShow => 'Mostrar la contraseña';

  @override
  String get proxyPasswordHide => 'Ocultar la contraseña';

  @override
  String get proxyName => 'Nombre (opcional)';

  @override
  String get proxyUseAll => 'Para todo el tráfico';

  @override
  String get proxyUseAllBody =>
      'El dispositivo sale a internet por este proxy, como por cualquier ruta, y pasa a otra ruta si el proxy deja de responder.';

  @override
  String get proxyUseServices => 'Solo para los servicios elegidos';

  @override
  String get proxyUseServicesBody =>
      'Por el proxy va solo lo que le asignes: en Excepciones y en la ventana «Para qué sirve la ruta».';

  @override
  String get proxyPlainHint =>
      'El usuario y la contraseña se envían a este proxy sin cifrar. Un proxy HTTPS los protege.';

  @override
  String get proxyAddressRequired => 'Indica la dirección del proxy.';

  @override
  String get proxyPortInvalid => 'El puerto es un número del 1 al 65535.';

  @override
  String get proxyLoginRequired =>
      'Una contraseña necesita un usuario: indica el usuario.';

  @override
  String get proxyUseForAll => 'Usar para todo el tráfico';

  @override
  String get proxyAddressInvalid =>
      'La dirección es un nombre de servidor o una dirección IP, sin puerto, espacios ni http://. El puerto va en el campo de al lado.';

  @override
  String get proxyPasswordAgain =>
      'El tipo, la dirección o el puerto han cambiado: vuelve a escribir la contraseña. La guardada solo se envía al servidor para el que la escribiste.';

  @override
  String get proxyLoginColon =>
      'El usuario de un proxy HTTP o HTTPS no puede contener dos puntos. Si el vendedor te dio un usuario así y el proxy admite SOCKS5, elige SOCKS5.';

  @override
  String proxyCredentialsTooLong(int max) {
    return 'El usuario o la contraseña son demasiado largos: cada uno puede ocupar hasta $max bytes (una letra latina ocupa un byte; la mayoría de las demás, dos o más).';
  }

  @override
  String get proxyAlreadyAdded => 'Este proxy ya está en la lista.';

  @override
  String get proxyUsedForAll => 'El proxy ahora se usa para todo el tráfico.';

  @override
  String get proxiesUsedForAll =>
      'Estos proxies ahora se usan para todo el tráfico.';

  @override
  String get routeTcpOnlyBadge => 'solo TCP';

  @override
  String get routeTcpOnlyBody =>
      'Esta ruta solo transporta TCP: mientras está en uso, las aplicaciones reciben al instante un rechazo de UDP (QUIC, llamadas) y pasan a TCP.';

  @override
  String get routeTcpOnlySocks =>
      'Si el servidor del proxy admite UDP, comprueba la dirección con el botón de abajo: Nearspan se lo preguntará de nuevo.';

  @override
  String get errNotProxy =>
      'Esta ruta no se puede editar como proxy. Elimínala y añádela de nuevo.';

  @override
  String get feedbackTitle => 'Comentarios';

  @override
  String get feedbackMessage => 'Qué ocurrió o qué se podría mejorar';

  @override
  String get feedbackEmail => 'Dirección para responder, opcional';

  @override
  String get feedbackScreenshot => 'Adjuntar una captura de pantalla';

  @override
  String get feedbackLog => 'Adjuntar el registro técnico';

  @override
  String get feedbackMeta =>
      'El mensaje se envía con la versión, el sistema, el idioma y el nombre de la pantalla.';

  @override
  String get feedbackSend => 'Enviar';

  @override
  String feedbackSent(String id) {
    return 'Mensaje enviado. Referencia: $id.';
  }

  @override
  String get feedbackFailed =>
      'No se pudo enviar. Su texto se ha guardado, inténtelo de nuevo.';

  @override
  String get feedbackLogCleaned =>
      'Antes se quitan del registro los nombres del equipo y del usuario, las direcciones y tu carpeta de usuario.';

  @override
  String get feedbackEmailInvalid => 'Esto no parece una dirección de correo';

  @override
  String feedbackFallback(String email) {
    return 'También puedes escribir al estudio a $email.';
  }

  @override
  String get notifyAskTitle => 'Una notificación mientras la VPN está activa';

  @override
  String get notifyAskBody =>
      'Mientras la VPN está activa, Android muestra una notificación de Nearspan: así ves que la protección funciona. Sin ella, la VPN funciona igual.';

  @override
  String get notifyAskContinue => 'Continuar';

  @override
  String get notifyAskSkip => 'Sin notificación';

  @override
  String get clipboardOfferTitle => '¿Añadir desde el portapapeles?';

  @override
  String clipboardOfferRoutes(String host) {
    return 'El portapapeles contiene un enlace al servidor $host.';
  }

  @override
  String clipboardOfferSubscription(String host) {
    return 'El portapapeles contiene una suscripción de $host.';
  }

  @override
  String clipboardOfferEnroll(String host) {
    return 'El portapapeles contiene un enlace para conectarse al relay $host.';
  }

  @override
  String get clipboardOfferDismiss => 'Ahora no';

  @override
  String get clipboardOfferOpen => 'Abrir';

  @override
  String get scanQr => 'Escanear un código QR';

  @override
  String get scanQrHint => 'Apunta la cámara al código QR';

  @override
  String get scanQrDenied =>
      'Nearspan necesita la cámara para leer el código. Permítela en los ajustes del sistema.';

  @override
  String get scanNotALink =>
      'Este código no contiene un enlace de servidor, una suscripción ni un enlace de relay.';

  @override
  String get scanAlreadyAdded => 'Esto ya está añadido.';

  @override
  String get speedTest => 'Medir la latencia de las rutas';

  @override
  String get speedSortBySpeed => 'latencia';

  @override
  String get speedSortByOrder => 'prioridad';

  @override
  String speedUseFastest(String route) {
    return 'Fijar la más rápida: $route';
  }

  @override
  String speedPinned(String route) {
    return 'Ruta $route fijada. Cambio automático desactivado';
  }

  @override
  String get speedNoAnswer => 'sin respuesta';

  @override
  String get speedNeedsVpn => 'se mide con la VPN activada';

  @override
  String speedFailed(String error) {
    return 'No se pudieron probar las rutas: $error';
  }

  @override
  String subscriptionUsedOf(String used, String total) {
    return '$used de $total usados';
  }

  @override
  String subscriptionUsed(String used) {
    return '$used usados';
  }

  @override
  String subscriptionExpires(String date) {
    return 'vence el $date';
  }

  @override
  String subscriptionExpired(String date) {
    return 'venció el $date';
  }

  @override
  String get modeTitle => 'Modo hasta apagar la VPN';

  @override
  String modeShown(String mode) {
    return 'Modo: $mode';
  }

  @override
  String get modeRules => 'reglas';

  @override
  String get modeRulesBody =>
      'Las excepciones y los conjuntos de reglas deciden qué pasa por la VPN.';

  @override
  String get modeGlobal => 'todo por la VPN';

  @override
  String get modeGlobalBody =>
      'Las excepciones y los conjuntos esperan hasta que se apague la VPN. La red local y la privada funcionan como antes.';

  @override
  String get modeDirect => 'todo directo';

  @override
  String get modeDirectBody =>
      'Todo el tráfico va directo excepto la red privada: tus dispositivos siguen accesibles.';

  @override
  String stateTrustedSub(String network) {
    return 'Red de confianza $network: en otra red la VPN vuelve sola. «Conectar» la activa hasta que cambie la red.';
  }

  @override
  String get trustedTitle => 'Redes Wi-Fi de confianza';

  @override
  String get trustedBody =>
      'En estas redes la VPN y el kill switch se pausan: el tráfico va sin protección. Añade solo tus propias redes con contraseña: una red abierta con el mismo nombre nunca se considera de confianza.';

  @override
  String get trustedHint => 'Por ejemplo, Home';

  @override
  String trustedHere(String network) {
    return '$network · estás aquí';
  }

  @override
  String trustedAddCurrent(String network) {
    return 'Añadir la red actual: $network';
  }

  @override
  String get trustedLocationTitle => 'Permiso de ubicación';

  @override
  String get trustedLocationBody =>
      'Android solo da el nombre de la red Wi-Fi a las apps con permiso de ubicación. Nearspan solo lee el nombre de la red para reconocer una de confianza y no averigua dónde estás. Para que funcione también con la app cerrada, elige «Permitir todo el tiempo».';

  @override
  String get trustedLocationDenied =>
      'Sin el permiso de ubicación Android no da el nombre de la red y las redes de confianza no funcionan. Puedes permitirlo en los ajustes del sistema.';

  @override
  String get trustedLocationForeground =>
      'La ubicación solo está permitida con la app abierta: cuando está cerrada, un cambio de red puede pasar desapercibido.';

  @override
  String trustedReadFailed(String error) {
    return 'No se pudo leer el nombre de la red Wi-Fi: $error';
  }

  @override
  String get trustedAddByName => 'Añadir una red por nombre';

  @override
  String get trustedTooLong => 'Un nombre de Wi-Fi tiene como máximo 32 bytes';

  @override
  String get stateDirect => 'Todo directo';

  @override
  String get stateDirectSub =>
      'La VPN no protege: todo el tráfico va directo, salvo la red privada';

  @override
  String get stateRouteTaken => 'El tráfico no pasa por la VPN';

  @override
  String stateRouteTakenSub(String adapter) {
    return 'Otro adaptador, $adapter, lleva el tráfico: seguramente otra VPN. Desactívala para que el tráfico pase por Nearspan';
  }

  @override
  String trustedOpen(String network) {
    return '«$network» no tiene contraseña: no se considera de confianza y la VPN sigue activa.';
  }

  @override
  String get trustedLockdown =>
      'En Android está activado «Bloquear conexiones sin VPN»: sin la VPN el teléfono se quedaría sin internet, así que la VPN no se pausa en las redes de confianza. Para usarlas, desactiva esa opción en los ajustes de VPN del sistema.';

  @override
  String get groupsTitle => 'Grupos de rutas';

  @override
  String get groupsEdit => 'Grupos de rutas';

  @override
  String get groupsIntro =>
      'Un grupo es una sola elección, por ejemplo un país: la VPN o una regla se queda en él y pasa entre sus rutas en su orden. Si ninguna responde, el grupo cede a los siguientes grupos o espera, según lo configures.';

  @override
  String get groupsByCountry => 'Por país';

  @override
  String get groupsByCountryHint =>
      'Crea un grupo por cada país que aparece en los nombres de las rutas; tus propios grupos se quedan como están.';

  @override
  String get groupsByCountrySaveFirst => 'Primero guarda o cierra tus cambios';

  @override
  String get groupAdd => 'Nuevo grupo';

  @override
  String groupNewName(int n) {
    return 'Grupo $n';
  }

  @override
  String get groupName => 'Nombre';

  @override
  String get groupNameRequired => 'Ponle un nombre al grupo';

  @override
  String groupNameTooLong(int max) {
    return 'Como máximo $max caracteres';
  }

  @override
  String get groupMoveUp => 'Subir';

  @override
  String get groupMoveDown => 'Bajar';

  @override
  String get groupRemove => 'Eliminar el grupo (sus rutas se quedan)';

  @override
  String get groupWhenDownLabel => 'Si ninguna de sus rutas responde';

  @override
  String get groupWhenDownNext => 'Pasar al siguiente grupo';

  @override
  String get groupWhenDownWait => 'Esperar a este grupo';

  @override
  String get groupWhenDownNextHint =>
      'El tráfico pasa a los siguientes grupos en su orden y vuelve cuando el grupo funciona de nuevo.';

  @override
  String get groupWhenDownWaitHint =>
      'El tráfico espera a las rutas de este grupo; con el kill switch activado, internet también espera.';

  @override
  String get groupEmpty =>
      'Aún no hay rutas: añade una con el menú junto a una ruta.';

  @override
  String groupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Otras $count rutas no están por ahora: conservan sus lugares.',
      one: 'Otra ruta no está por ahora: conserva su lugar.',
    );
    return '$_temp0';
  }

  @override
  String get groupsUngrouped => 'Sin grupo';

  @override
  String get groupsUngroupedHint =>
      'Van después de los grupos, en el orden de la tarjeta de rutas.';

  @override
  String get groupMoveRoute => 'Mover a un grupo';

  @override
  String groupMoveTo(String name) {
    return 'A «$name»';
  }

  @override
  String get groupTakeOut => 'Sacar del grupo';

  @override
  String groupPickItem(String name) {
    return 'Grupo: $name';
  }

  @override
  String routesGroupHint(String name) {
    return 'Grupo: $name';
  }

  @override
  String get groupDownWaiting => 'No responde: esperando a sus rutas';

  @override
  String groupDownElsewhere(String route) {
    return 'No responde: por ahora a través de $route';
  }

  @override
  String groupRouteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rutas',
      one: '$count ruta',
    );
    return '$_temp0';
  }

  @override
  String get groupSelected => 'elegido';

  @override
  String get groupSelectHint =>
      'El tráfico solo pasa por las rutas de este grupo';

  @override
  String get groupSelect => 'Usar solo este grupo';

  @override
  String get groupUseAll => 'Todas las rutas (auto)';

  @override
  String get groupOpen => 'Mostrar las rutas';

  @override
  String get groupClose => 'Ocultar las rutas';

  @override
  String get reportProblem => 'Informar de un problema';

  @override
  String get toursSetting => 'Mostrar recorridos guiados';

  @override
  String get toursSettingBody =>
      'Consejos para cada sección tras la primera configuración.';

  @override
  String get stateMeshOnly => 'Red privada activa';

  @override
  String get stateMeshOnlySub =>
      'VPN sin configurar · RDP entre tus dispositivos disponible';

  @override
  String get cancel => 'Cancelar';

  @override
  String get networkOffTitle => '¿Apagar la red privada?';

  @override
  String get networkOffBody =>
      'Tus dispositivos no podrán conectarse a este PC y las sesiones RDP abiertas se cortarán.';

  @override
  String get networkOffBodyMobile =>
      'Los dispositivos de la red dejarán de estar accesibles y las sesiones RDP abiertas se cortarán.';

  @override
  String get networkOffConfirm => 'Apagar la red';

  @override
  String networkSwitchTitle(String network) {
    return '¿Cambiar a «$network»?';
  }

  @override
  String networkSwitchBody(String from) {
    return 'Este dispositivo saldrá de «$from»: sus dispositivos dejarán de estar accesibles y las sesiones RDP abiertas se cortarán.';
  }

  @override
  String networkSwitchTo(String network) {
    return 'Cambiar a «$network»';
  }

  @override
  String get networkCurrentMark => 'actual';

  @override
  String networkStatusUp(String network) {
    return 'Ahora: $network · activa';
  }

  @override
  String networkStatusConnecting(String network) {
    return 'Ahora: $network · conectando…';
  }

  @override
  String networkStatusSignIn(String network) {
    return 'Ahora: $network · hay que iniciar sesión';
  }

  @override
  String get networkStatusNone => 'Ahora no hay red privada';

  @override
  String get rdpTurnOffTitle => '¿Desactivar el acceso a este PC?';

  @override
  String get rdpTurnOffBody =>
      'Tus dispositivos ya no podrán conectarse a este PC por RDP y las sesiones abiertas pueden cortarse.';

  @override
  String rdpNotReadyTitle(String name) {
    return '$name no acepta conexiones';
  }

  @override
  String get rdpNotReadyBody =>
      'En ese PC abre Nearspan → Dispositivos → «Permitir conexiones a este PC».';

  @override
  String get rdpConnectAnyway => 'Conectar igualmente';

  @override
  String get pathNoReply => 'Sin respuesta';

  @override
  String get devicesEmpty =>
      'Aún no hay otros dispositivos. Instala Nearspan en otro dispositivo y añádelo con una clave de conexión.';

  @override
  String get devicesEmptyOwn =>
      'Aún no hay otros dispositivos. Instala Nearspan o Tailscale en otro dispositivo e inicia sesión en la misma red.';

  @override
  String devicesNoMatch(String query) {
    return 'Nada coincide con «$query»';
  }

  @override
  String get searchClear => 'Borrar la búsqueda';

  @override
  String get rdpOnIncomplete => 'Activado, pero sin configurar del todo';

  @override
  String rdpChecksPassed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Superadas las $count comprobaciones',
      one: 'Comprobación superada',
    );
    return '$_temp0';
  }

  @override
  String get detailsShow => 'Detalles';

  @override
  String get detailsHide => 'Ocultar detalles';

  @override
  String get meshAlwaysBodyMobile =>
      'Los dispositivos de la red siguen accesibles con la VPN desactivada';

  @override
  String get meshStoppedMobile =>
      'La red privada está apagada: los dispositivos de la red no están accesibles.';

  @override
  String get meshTurnOn => 'Activar la red privada';

  @override
  String get connectVpn => 'Conectar la VPN';

  @override
  String get folderExists => 'Ya hay una carpeta con este nombre';

  @override
  String get folderEmpty => 'Vacía';

  @override
  String get folderActions => 'Acciones de la carpeta';

  @override
  String get folderDeleted => 'Carpeta eliminada';

  @override
  String get undo => 'Deshacer';

  @override
  String get folderCreate => 'Crear carpeta';

  @override
  String get rdpUnsupportedTitle => 'Conexiones a este PC';

  @override
  String get copyAddress => 'Copiar la dirección';

  @override
  String get rdpAddressCopied => 'Dirección copiada: añádela en Windows App';

  @override
  String get rdpPhoneStepsShort =>
      'La dirección se copiará. En Windows App toca «+» → «Agregar PC» y pégala. Solo una vez: luego el PC queda en la lista.';

  @override
  String get rdpPhoneInstall =>
      'Instala Windows App y vuelve a tocar «Conectar»';

  @override
  String get stateUnknown => 'Estado desconocido';

  @override
  String get stateUnknownSub => 'Sin contacto con el servicio Nearspan';

  @override
  String get stateBlocking => 'Internet bloqueado';

  @override
  String get stateHeld => 'Internet bloqueado por el kill switch';

  @override
  String get stateTrustedPaused => 'En pausa';

  @override
  String get killSwitchNotOn =>
      'El kill switch no se activó: si la VPN se cae, el tráfico irá directo';

  @override
  String get statTitle => 'Tráfico en las últimas 24 horas';

  @override
  String statAsOf(String time) {
    return 'datos de las $time';
  }

  @override
  String get quickAddHintPhone => 'Dominio, enlace o IP';

  @override
  String get groupUse => 'Usar';

  @override
  String get groupNotAnswering => 'no responde';

  @override
  String get routesOrder => 'Orden:';

  @override
  String get routesDragOff => 'arrastre desactivado';

  @override
  String speedTestedAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'probado hace $count min',
      one: 'probado hace $count min',
      zero: 'probado ahora mismo',
    );
    return '$_temp0';
  }

  @override
  String latencyTested(int ms) {
    return 'prueba: $ms ms';
  }

  @override
  String get speedFailedGeneric =>
      'No se pudieron probar las rutas: el servicio no respondió';

  @override
  String updateBanner(String version) {
    return 'Nearspan $version está listo para instalar · la VPN se cortará unos segundos';
  }

  @override
  String get updateInstallButton => 'Instalar la actualización';

  @override
  String get groupsTitleShort => 'Grupos';

  @override
  String get routesActions => 'Acciones de rutas';

  @override
  String get routeMoveUp => 'Subir';

  @override
  String get routeMoveDown => 'Bajar';

  @override
  String get smartFieldHintAndroid =>
      'Un enlace, dominio, IP o paquete de app (com.example.app)';

  @override
  String detectedNothingAndroid(String section) {
    return 'No parece un sitio, una IP ni una app. Ejemplos: youtube.com, 10.0.0.0/8, com.example.app. Es más fácil elegir una app en la lista de «$section»';
  }

  @override
  String get smartFieldHintNoApps => 'Un enlace, dominio o IP';

  @override
  String get detectedNothingNoApps =>
      'No parece un sitio ni una IP. Ejemplos: youtube.com, 10.0.0.0/8';

  @override
  String get quickAddTitleNoApps => 'Enviar un sitio directo';

  @override
  String detectedSkippedNamed(int count, String list) {
    return 'sin reconocer: $count ($list)';
  }

  @override
  String ruleAddedWhere(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'direct': 'directo',
      'proxy': 'por VPN',
      'block': 'bloqueado',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String ruleAddedWhereVia(String route) {
    return 'por VPN ($route)';
  }

  @override
  String ruleAddedOne(String value, String where) {
    return 'Añadido $value — $where';
  }

  @override
  String rulesAddedCount(int count, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Añadidas $count reglas — $where',
      one: 'Añadida $count regla — $where',
    );
    return '$_temp0';
  }

  @override
  String rulesLeftInField(String list) {
    return 'Sin reconocer, se quedan en el campo: $list';
  }

  @override
  String exceptionsModeOff(String mode) {
    return 'Modo «$mode»: las excepciones y los conjuntos no se aplican';
  }

  @override
  String exceptionsModeBack(String mode) {
    return 'Cambiar a «$mode»';
  }

  @override
  String get ruleRemoved => 'Regla eliminada';

  @override
  String get ruleRemovedUndo => 'Deshacer';

  @override
  String get ruleRouteGone => 'ruta eliminada';

  @override
  String get setsOrderNote =>
      'Tus reglas pesan más que los conjuntos; tus conjuntos, más que los del relay';

  @override
  String get setsMine => 'Mis conjuntos';

  @override
  String get setsFromRelay => 'Del relay';

  @override
  String get setCopyShort => 'Copiar a los míos';

  @override
  String setExportDoneIn(int count, String folder) {
    return 'Archivos guardados: $count. Carpeta: $folder';
  }

  @override
  String setImportAddedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Importados $count conjuntos.',
      one: 'Importado $count conjunto.',
    );
    return '$_temp0';
  }

  @override
  String setImportReplacedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Reemplazados $count conjuntos.',
      one: 'Reemplazado $count conjunto.',
    );
    return '$_temp0';
  }

  @override
  String setImportSkippedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Omitidos $count archivos.',
      one: 'Omitido $count archivo.',
    );
    return '$_temp0';
  }

  @override
  String get setCreate => 'Crear conjunto';

  @override
  String setBadLinesAt(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Líneas $lines: no son dominios, direcciones IP ni apps',
      one: 'Línea $lines: no es un dominio, una dirección IP ni una app',
    );
    return '$_temp0';
  }

  @override
  String setBareWord(String line, String word, String zone) {
    return 'Línea $line: «$word» no es un sitio ni una app. Un programa: $word.exe; una app de Android: com.example.app; una zona entera: .$zone';
  }

  @override
  String setGoToLine(String line) {
    return 'Ir a la línea $line';
  }

  @override
  String appBypassFromSet(String name) {
    return 'del conjunto «$name»';
  }

  @override
  String appBypassReplaceTitle(String app) {
    return '¿Reemplazar la regla de $app?';
  }

  @override
  String appBypassReplaceBody(String action) {
    return 'Ahora tiene la regla «$action». La app saldrá de la VPN y esta regla se reemplazará.';
  }

  @override
  String get appBypassReplace => 'Reemplazar';

  @override
  String get trustedMore =>
      'Cualquiera que conozca la contraseña puede crear una copia de la red. En otras redes la VPN vuelve sola. Pulsar el botón vale hasta el siguiente cambio de red.';

  @override
  String trustedHerePaused(String network) {
    return '$network · VPN en pausa';
  }

  @override
  String get trustedDuplicate => 'Esta red ya está en la lista';

  @override
  String trustedRemove(String network) {
    return 'Eliminar $network';
  }

  @override
  String setBadLinesList(String several, String lines) {
    String _temp0 = intl.Intl.selectLogic(several, {
      'yes': 'Líneas $lines: no son dominios, direcciones IP ni apps',
      'other': 'Línea $lines: no es un dominio, una dirección IP ni una app',
    });
    return '$_temp0';
  }

  @override
  String get notifyAllow => 'Permitir notificaciones';

  @override
  String get notifyNoThanks => 'No, gracias';

  @override
  String get notifyAskLater => 'Puedes activarla más tarde en Ajustes.';

  @override
  String get notifySetting => 'Notificación mientras la VPN está activa';

  @override
  String get notifySettingBody =>
      'Muestra que la protección funciona. Sin ella, la VPN funciona igual.';

  @override
  String get tourDoneBodyConnected =>
      'La VPN ya está activa: el mismo botón la desactiva.';

  @override
  String get livePaused => 'En pausa: VPN desactivada';

  @override
  String get liveNoService => 'En pausa: el servicio no responde';

  @override
  String ruleNowDirect(String value) {
    return '$value ahora va directo';
  }

  @override
  String ruleNowVpn(String value) {
    return '$value ahora va por la VPN';
  }

  @override
  String ruleExplain(String what, String way) {
    return 'Excepción: $what → $way';
  }

  @override
  String ruleExplainSet(String what, String way) {
    return 'Conjunto de reglas $what → $way';
  }

  @override
  String get ruleExplainMesh =>
      'Dirección de la red privada → entre dispositivos';

  @override
  String get ruleExplainLocal => 'Dirección local → directo';

  @override
  String get ruleWayDirect => 'directo';

  @override
  String get ruleWayVpn => 'por la VPN';

  @override
  String ruleWayRoute(String route) {
    return 'por $route';
  }

  @override
  String get ruleWayBlock => 'bloqueado';

  @override
  String get whyRuleRaw => 'Regla aplicada:';

  @override
  String get activityClosed => 'cerrada';

  @override
  String routeRemoveTitle(String name) {
    return '¿Eliminar la ruta «$name»?';
  }

  @override
  String get routeRemoveBody =>
      'El enlace y la contraseña no se pueden recuperar: tendrías que volver a añadir la ruta.';

  @override
  String get routeRemove => 'Eliminar ruta';

  @override
  String subscriptionRemoveTitle(String host) {
    return '¿Eliminar la suscripción $host?';
  }

  @override
  String subscriptionRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'También se eliminarán sus $count rutas.',
      one: 'También se eliminará su ruta.',
      zero: 'Ahora no tiene rutas.',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionRemove => 'Eliminar suscripción';

  @override
  String get moreActions => 'Más acciones';

  @override
  String get autoConnectBodyMobile =>
      'Nearspan se conecta solo tras reiniciar el teléfono y tras los fallos';

  @override
  String get killSwitchBodyMobile =>
      'Si todas las rutas caen, internet queda bloqueado hasta que vuelva la VPN. Apagado: mientras tanto el tráfico va directo, sin protección.';

  @override
  String get aboutPrivacy => 'Privacidad';

  @override
  String get aboutLegal => 'Información legal';

  @override
  String get privacyPolicyLink => 'Política de privacidad';

  @override
  String updateInstalledLine(String version) {
    return 'Tienes la $version';
  }

  @override
  String updateCheckedAt(String time) {
    return 'comprobado a las $time';
  }

  @override
  String updateCheckedOn(String date) {
    return 'comprobado el $date';
  }

  @override
  String get updateNotesMore => 'Leer más';

  @override
  String get updateNotesLess => 'Mostrar menos';

  @override
  String get agentsAccess => 'Acceso de los agentes';

  @override
  String get agentsReadOnly => 'Los agentes solo miran';

  @override
  String get agentsMayChange => 'Los agentes pueden cambiar ajustes';

  @override
  String get agentsChoiceNote =>
      'Los agentes ya conectados mantienen su acceso: vuelve a conectarlos para cambiarlo.';

  @override
  String get agentsClient => 'Cliente';

  @override
  String get agentsAnyClient => 'Cualquier cliente';

  @override
  String get agentsCommandHint =>
      'Cualquier cliente MCP inicia el servidor con este comando (stdio).';

  @override
  String get agentsJsonHint =>
      'O pega esto en la configuración MCP del cliente: la mayoría acepta este formato.';

  @override
  String agentsCursorHint(String file) {
    return 'Pega esto en $file.';
  }

  @override
  String agentsVsCodeHint(String file, String command) {
    return 'Pega esto en $file de un proyecto o en la configuración de usuario con $command.';
  }

  @override
  String get debugLogTitle => 'Registro técnico';

  @override
  String get debugLogOpen => 'Abrir el registro técnico';

  @override
  String get debugLogBody =>
      'Un registro detallado del servicio Nearspan para resolver problemas. Contiene direcciones, rutas y nombres de dispositivos, así que compártelo solo con personas de confianza. Con los comentarios se envía limpio.';

  @override
  String get logUnavailable =>
      'El servicio Nearspan no responde, así que el registro no está disponible. Reinicia la app o el equipo.';

  @override
  String get logUnavailableMobile =>
      'El servicio Nearspan no responde, así que el registro no está disponible. Reinicia la app o el teléfono.';

  @override
  String get refresh => 'Actualizar';

  @override
  String get feedbackLogUnavailable =>
      'El registro no está disponible: el servicio Nearspan no responde.';

  @override
  String get feedbackMessageLabel => 'Mensaje';

  @override
  String get feedbackSendHint => 'Escribe un mensaje';

  @override
  String get customRoutesFormatsTitle => '¿Qué puedo pegar?';

  @override
  String get customRoutesFormats =>
      '• enlaces VLESS, Hysteria, Trojan, VMess, TUIC y SS\n• una clave de Amnezia (vpn://)\n• una configuración de WireGuard o AmneziaWG\n• una configuración de sing-box, Hiddify, Xray o Clash\n• una URL de suscripción\n• un proxy comprado: un enlace socks5:// o http://, una línea como host:puerto:usuario:contraseña o el botón «Añadir proxy»';

  @override
  String get routeSetsTitle => 'Conjuntos de sitios por esta ruta';

  @override
  String relayDeviceLine(String name, String server) {
    return 'Este dispositivo: $name · relay $server';
  }

  @override
  String relayDeviceId(String id) {
    return 'ID del dispositivo: $id';
  }

  @override
  String shareSubscriptionFailing(String error) {
    return 'La suscripción no se está actualizando ($error). Puede que el enlace ya no funcione.';
  }

  @override
  String get homeOpenDevices => 'Abrir dispositivos';

  @override
  String get errAdminRequired =>
      'Solo un administrador de este equipo puede hacerlo. Inicia sesión como administrador y vuelve a intentarlo.';

  @override
  String deviceMovedTo(String device, String folder) {
    return '$device se movió a la carpeta $folder';
  }

  @override
  String deviceMovedOut(String device) {
    return '$device ya no está en ninguna carpeta';
  }

  @override
  String get folderDropOut =>
      'Suelta aquí para sacar el dispositivo de su carpeta';

  @override
  String crashTitle(String product) {
    return '$product se cerró por un error';
  }

  @override
  String get crashBody =>
      'Un informe ayuda a corregirlo. Antes de enviarlo puede ver lo que contiene.';

  @override
  String get crashShow => 'Ver el informe';

  @override
  String get crashSend => 'Enviar el informe';

  @override
  String get crashSkip => 'No enviar';

  @override
  String get crashReportsLabel => 'Informes de errores';

  @override
  String get crashAsk => 'Preguntar antes de enviar';

  @override
  String get crashAlways => 'Enviar siempre';

  @override
  String get crashNever => 'No enviar nunca';

  @override
  String crashReportSent(String id) {
    return 'Informe enviado. Número: $id.';
  }

  @override
  String get crashReportFailed =>
      'No se pudo enviar el informe. Se conserva: la aplicación lo ofrecerá de nuevo en el próximo inicio.';

  @override
  String get crashReportsBody =>
      'Si Nearspan se cierra por un error, la aplicación ofrece enviar un informe en el siguiente inicio. Los nombres y las direcciones se quitan de su registro.';

  @override
  String get crashReportView => 'Informe de error';

  @override
  String get dataTitle => 'Tus datos';

  @override
  String get dataBody =>
      'Una copia de todo lo que Nearspan guarda en este dispositivo, en un archivo JSON: rutas con sus enlaces, suscripciones, conjuntos de reglas, ajustes e informes de fallos. Al eliminar se borra todo, como en una instalación nueva.';

  @override
  String get dataExport => 'Guardar una copia';

  @override
  String get dataErase => 'Eliminar mis datos';

  @override
  String get dataEraseTitle => '¿Eliminar tus datos?';

  @override
  String get dataEraseBody =>
      'La VPN se apaga, este dispositivo sale del relay y se eliminan tus rutas, suscripciones, conjuntos de reglas, carpetas, redes de confianza, ajustes, registros e informes de fallos. No se puede deshacer. Si puedes necesitar una copia, guárdala antes.';

  @override
  String get dataEraseConfirm => 'Eliminar';

  @override
  String dataSaved(String path) {
    return 'Copia guardada: $path';
  }

  @override
  String get dataSavedHere => 'Copia guardada';

  @override
  String dataSaveFailed(String reason) {
    return 'No se pudo guardar el archivo: $reason';
  }

  @override
  String get dataErased => 'Tus datos se han eliminado';

  @override
  String get devicesSort => 'Ordenar';

  @override
  String get devicesSortName => 'Por nombre';

  @override
  String get devicesSortOnline => 'En línea primero';

  @override
  String get devicesSortOs => 'Por sistema';

  @override
  String get filterOnline => 'En línea';

  @override
  String get devicesFavorites => 'Favoritos';

  @override
  String get devicesAll => 'Todos los dispositivos';

  @override
  String get favoriteAdd => 'Añadir a favoritos';

  @override
  String get favoriteRemove => 'Quitar de favoritos';

  @override
  String get deviceActions => 'Acciones del dispositivo';

  @override
  String get deviceEdit => 'Nombre y nota';

  @override
  String deviceEditBody(String device) {
    return 'Tu nombre y tu nota solo se ven en este dispositivo. Nombre en la red: $device.';
  }

  @override
  String get deviceLabel => 'Tu nombre para él';

  @override
  String get deviceNote => 'Nota';

  @override
  String get deviceGroups => 'Grupos';

  @override
  String deviceGroupsFor(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Grupos de $count dispositivos',
      one: 'Grupos de $count dispositivo',
    );
    return '$_temp0';
  }

  @override
  String get deviceGroupNew => 'Nuevo grupo';

  @override
  String get deviceGroupExists => 'Ya existe un grupo con este nombre';

  @override
  String get deviceGroupsManage => 'Editar grupos';

  @override
  String get deviceGroupsCreate => 'Crear un grupo';

  @override
  String get deviceGroupsTitle => 'Grupos de dispositivos';

  @override
  String get deviceGroupsBody =>
      'Un grupo es una etiqueta: un dispositivo puede estar en varios. Elige un grupo encima de la lista para ver solo sus dispositivos.';

  @override
  String get deviceGroupsEmpty =>
      'Aún no hay grupos. Un grupo es una etiqueta: un dispositivo puede estar en varios, como Oficina y Servidores.';

  @override
  String get deviceGroupName => 'Nombre del grupo';

  @override
  String get deviceGroupRename => 'Cambiar nombre del grupo';

  @override
  String get deviceGroupDelete => 'Eliminar grupo';

  @override
  String deviceGroupDeleted(String group) {
    return 'Grupo $group eliminado';
  }

  @override
  String deviceGroupSize(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dispositivos',
      one: '$count dispositivo',
    );
    return '$_temp0';
  }

  @override
  String get copyName => 'Copiar el nombre de red';

  @override
  String get nameCopied => 'Nombre copiado';

  @override
  String get addressCopied => 'Dirección copiada';

  @override
  String get deviceSelect => 'Seleccionar';

  @override
  String get deviceUnselect => 'Quitar selección';

  @override
  String selectedCount(int count) {
    return 'Seleccionados: $count';
  }

  @override
  String get selectAll => 'Seleccionar todo';

  @override
  String get selectionClear => 'Borrar la selección';

  @override
  String devicesMovedTo(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dispositivos movidos a $folder',
      one: '$count dispositivo movido a $folder',
    );
    return '$_temp0';
  }

  @override
  String devicesMovedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dispositivos ya no están en ninguna carpeta',
      one: '$count dispositivo ya no está en ninguna carpeta',
    );
    return '$_temp0';
  }

  @override
  String get devicesNoFilterMatch =>
      'Ningún dispositivo coincide con estos filtros';

  @override
  String get filtersReset => 'Restablecer filtros';

  @override
  String get folderEmptyHint =>
      'Arrastra un dispositivo aquí o elige «Mover a carpeta» en su menú';

  @override
  String moveDevicesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mover $count dispositivos',
      one: 'Mover $count dispositivo',
    );
    return '$_temp0';
  }

  @override
  String get statePinnedDown => 'La ruta fijada no responde';

  @override
  String statePinnedDownSub(String route) {
    return '$route está fijada, así que nada pasa por la VPN. Vuelve a auto para usar otra ruta.';
  }

  @override
  String get vpnStartFailed => 'La VPN no se inició.';

  @override
  String get errCoreTimeout =>
      'El servicio Nearspan no respondió a tiempo. Inténtalo de nuevo.';

  @override
  String get errCoreLost =>
      'Se perdió la conexión con el servicio Nearspan. Inténtalo de nuevo.';

  @override
  String get errServerModeRequired =>
      'Esta clave es para servidores. Crea en el panel del relay una clave de conexión normal para este dispositivo.';

  @override
  String get errServerKeySpent =>
      'La clave de servidor ha caducado, se ha revocado o ya está agotada. Crea otra en el panel del relay.';

  @override
  String get errMeshRulesExternal =>
      'Este relay aún no admite servidores: su panel no gestiona las reglas de acceso de la red privada.';

  @override
  String get errServerNameShared =>
      'Otro usuario del relay tiene el mismo nombre en la red privada. El administrador debe cambiar el nombre de uno de ellos.';

  @override
  String get errServerMode =>
      'Nearspan funciona en modo servidor en este equipo: aquí no se usan la VPN ni sus rutas.';

  @override
  String get errMachineCopied =>
      'Este equipo es una copia de otro. Añádelo de nuevo al relay con una clave propia.';

  @override
  String get consentLater => 'Continuar y preguntar más tarde';

  @override
  String get enrollWaiting =>
      'Conectando. Puede tardar hasta un minuto y medio.';

  @override
  String get reasonNoConnection => 'no hay conexión con el servidor';

  @override
  String reasonServerCode(String code) {
    return 'el servidor respondió con el error $code';
  }

  @override
  String get retry => 'Reintentar';

  @override
  String setSavedNoRoute(String error) {
    return 'El conjunto se guardó, pero no su ruta. $error';
  }

  @override
  String get appsReadFailed => 'No se pudo leer la lista de aplicaciones.';

  @override
  String get activityFilterEmpty => 'No hay conexiones con este filtro.';

  @override
  String get activityShowAll => 'Mostrar todas';

  @override
  String activityNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entradas nuevas',
      one: '$count entrada nueva',
    );
    return '$_temp0';
  }

  @override
  String activityCut(int count) {
    return 'Se muestran las últimas $count entradas';
  }

  @override
  String activityAppsCut(int count) {
    return 'Se muestran las $count aplicaciones con más tráfico';
  }

  @override
  String keyValidUntil(String time) {
    return 'Válida hasta las $time';
  }

  @override
  String get keyExpired =>
      'Esta clave ha caducado. Cierra la ventana y crea otra.';

  @override
  String get ruleGroupGone => 'grupo eliminado';
}
