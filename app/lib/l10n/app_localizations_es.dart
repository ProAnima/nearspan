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
  String get stateOffSub => 'Toca para conectar';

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
    return '$from → $to';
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
  String get exceptionsSubtitle =>
      'Lo que no pasa por la VPN. Todo lo demás se protege automáticamente.';

  @override
  String get smartFieldLabel => 'Añadir una excepción';

  @override
  String get smartFieldHint => 'Pega un enlace, dominio, IP o nombre de app';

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
  String get detectedNothing => 'No parece un sitio, una IP ni una app';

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
      other: '$count direcciones',
      one: '$count dirección',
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
  String get setImportFiles => 'Importar archivos';

  @override
  String get setExport => 'Exportar';

  @override
  String get setFromRelay => 'Del servidor';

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
      'Sus sitios y direcciones vuelven a la ruta habitual. No se puede deshacer: para guardar una copia, exporta primero el conjunto.';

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
  String get errSetRelayGone => 'El servidor ya no tiene este conjunto';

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
  String get setImportReplace => 'Reemplazar';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return 'Añadidos: $added. Actualizados: $updated. Omitidos: $skipped.';
  }

  @override
  String get setImportNone => 'No se encontraron archivos de conjuntos';

  @override
  String setExportDone(int count) {
    return 'Archivos escritos: $count';
  }

  @override
  String get setExportUnavailable =>
      'La exportación aún no está disponible en este dispositivo';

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
  String get live => 'Actualizando en vivo';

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
      'Si todas las rutas de la VPN caen, internet queda bloqueado hasta que vuelva. Apagado: mientras tanto el tráfico va directo. La red local y RDP siempre funcionan';

  @override
  String version(String version) {
    return 'Versión $version';
  }

  @override
  String get welcomeTitle => 'Bienvenido';

  @override
  String get welcomeBody =>
      'El idioma sigue al del sistema. Puedes cambiarlo cuando quieras.';

  @override
  String get next => 'Siguiente';

  @override
  String get back => 'Atrás';

  @override
  String get enrollTitle => 'Conecta este dispositivo';

  @override
  String get enrollBody =>
      'Escribe la dirección del servidor de tu relay y una clave de conexión. Las obtienes en el panel del relay o en cualquiera de tus dispositivos con Nearspan: Dispositivos → Añadir dispositivo. Un enlace con ambas rellena los dos campos a la vez.';

  @override
  String get enrollButton => 'Conectar dispositivo';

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
  String get meshStopped => 'Conéctate para ver tus dispositivos';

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
    return 'Vía relé $relay · $ms ms';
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
      'Este equipo no acepta conexiones. Abre allí Nearspan → Dispositivos → Permitir conexiones. Pulsa Conectar otra vez para intentarlo igualmente.';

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
  String get rdpCloseBuiltin => 'Permitir solo la red mesh';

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
  String get launchAtLogin =>
      'Iniciar en la bandeja al iniciar sesión en Windows';

  @override
  String get launchAtLoginBody =>
      'El icono junto al reloj muestra la VPN: punto — activa, arco — conectando, cruz — internet bloqueado, anillo — apagada';

  @override
  String get customRoutesTitle => 'Tus propias rutas';

  @override
  String get customRoutesBody =>
      'Si nuestras rutas no están disponibles (por ejemplo, con listas blancas), Nearspan usa las tuyas. Pega un enlace VLESS, Hysteria, Trojan, VMess, TUIC o SS, una clave de Amnezia (vpn://), una configuración WireGuard/AmneziaWG, una configuración de sing-box, Hiddify, Xray o Clash, o una URL de suscripción. Un proxy comprado (SOCKS5, HTTP, HTTPS) se añade con el botón «Añadir proxy»; un enlace socks5:// o http:// o una línea como host:puerto:usuario:contraseña también se pueden pegar aquí.';

  @override
  String get customRoutesHint => 'vless://… o https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return 'Rutas añadidas: $count';
  }

  @override
  String get customRoutesEmpty =>
      'No tienes rutas propias: solo se usan las nuestras';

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
  String get refreshSubscriptions => 'Actualizar';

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
  String get rdpRepair => 'Corregir';

  @override
  String get rdpTurnOff => 'Desactivar el acceso';

  @override
  String get rdpDone =>
      'Listo: tus dispositivos ya pueden conectarse a este PC';

  @override
  String get rdpCheckEnabled => 'Escritorio remoto activado';

  @override
  String get rdpCheckNla => 'Autenticación a nivel de red (NLA)';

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
      'Tus dispositivos pueden conectarse a este PC por RDP incluso con la VPN desactivada';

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
      'La red privada no ha iniciado sesión: este PC necesita una clave de conexión nueva.';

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
      'Claude Desktop, Claude Code y otros clientes MCP pueden ver la VPN de este equipo: su estado, las rutas, el registro de conexiones, los dispositivos y las excepciones. A través de este servidor nunca pueden activar ni desactivar la VPN ni ver los secretos de las rutas. Pero un agente que ejecuta programas en este equipo (como Claude Code) puede llegar al núcleo sin pasar por el servidor: conecta solo agentes de confianza.';

  @override
  String get agentsAllowChanges => 'Permitir que los agentes cambien ajustes';

  @override
  String get agentsAllowChangesBody =>
      'Fijar una ruta, añadir y quitar excepciones, activar y desactivar conjuntos de reglas. Desactivado: los agentes solo miran.';

  @override
  String get agentsDesktopHint =>
      'Claude Desktop: Settings → Developer → Edit Config, añade esto y reinicia Claude Desktop.';

  @override
  String get agentsCodeHint => 'Claude Code: ejecuta esto en PowerShell.';

  @override
  String get agentsCopy => 'Copiar';

  @override
  String stateBlockingSub(int seconds) {
    return 'Internet bloqueado hasta que vuelva la VPN · reintento en $seconds s';
  }

  @override
  String get stateHeldSub =>
      'Internet bloqueado por el kill switch · pulse Desconectar para abrirlo';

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
  String get serverReports => 'Enviar al servidor el estado de la conexión';

  @override
  String get serverReportsBody =>
      'Cada 15 minutos el dispositivo informa al servidor Relay de qué rutas responden y con qué rapidez. No se envían las direcciones de los sitios, el volumen de tráfico ni las direcciones de tus propias rutas.';

  @override
  String get consentTitle => '¿Quiere ayudar a mejorar Nearspan?';

  @override
  String get consentBody =>
      'Nearspan puede enviar estadísticas anónimas al estudio: versión, sistema, inicios y duración de las sesiones. Nunca se envían archivos, nombres ni direcciones. Puede cambiarlo en la configuración.';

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
      'La red pide iniciar sesión de nuevo o una clave nueva.';

  @override
  String get devicesSearch => 'Buscar por nombre o dirección';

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
      'Las rutas, listas y red privada del relay se quitarán de este dispositivo. Tus servidores y tu red se quedan. Una clave de conexión nueva lo vuelve a conectar.';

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
  String get exitCheck => 'Comprobar la salida';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'Los sitios ven la dirección $ip ($country), respuesta en $ms ms';
  }

  @override
  String get exitVpnOff => 'Activa la VPN para comprobar la salida.';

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
  String get errBusy => 'Espere: la acción anterior aún no ha terminado.';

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
      'Aquí decides qué pasa por fuera de la VPN. Todo lo demás queda protegido solo.';

  @override
  String get tourExceptionsPoints =>
      'pega un sitio, una IP o una aplicación: el tipo se detecta solo\ntres acciones: directo, por la VPN o bloquear\nconjuntos de reglas, tuyos y del servidor, se activan con un interruptor';

  @override
  String get tourActivityBody =>
      'Qué aplicación se conecta a dónde, por qué camino y por qué. Las entradas se guardan 24 horas y solo en este dispositivo.';

  @override
  String get tourSettingsPoints =>
      'idioma, tema y paleta\ntus propias rutas desde un enlace o una suscripción, que puedes compartir con un código QR\nactualizaciones, la red privada y este recorrido de nuevo';

  @override
  String get tourDoneTitle => 'Todo listo para empezar';

  @override
  String get tourDoneBody =>
      'Pulsa el botón de la pantalla de inicio para activar la VPN.';

  @override
  String get tourDoneBodyNoRoutes =>
      'Para activar la VPN, añade un servidor en Ajustes.';

  @override
  String get tourDoneAndroid =>
      'Android pedirá una vez permiso para crear la VPN.';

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
  String get proxyLogin => 'Usuario';

  @override
  String get proxyPassword => 'Contraseña';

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
      'Por el proxy va solo lo que le asignes: reglas y los servicios de Google.';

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
      'Si el servidor del proxy admite UDP, pulsa «Comprobar la salida»: Nearspan se lo preguntará de nuevo.';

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
  String get feedbackLog => 'Adjuntar el registro';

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
      'Antes se quitan del registro los nombres del equipo y del usuario, las direcciones y su carpeta de usuario.';

  @override
  String get feedbackEmailInvalid => 'Esto no parece una dirección de correo';

  @override
  String feedbackFallback(String email) {
    return 'También puede escribir al estudio a $email.';
  }

  @override
  String get notifyAskTitle => 'Una notificación mientras la VPN está activa';

  @override
  String get notifyAskBody =>
      'Mientras Nearspan protege la conexión, Android muestra su notificación: indica que la VPN está activa y abre la aplicación. Sin el permiso todo funciona igual, solo que sin notificación. Nearspan lo pregunta una sola vez.';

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
    return 'El portapapeles contiene un enlace para conectarse al relé $host.';
  }

  @override
  String get clipboardOfferDismiss => 'Ahora no';

  @override
  String get clipboardOfferOpen => 'Abrir';

  @override
  String get scanQr => 'Escanear un código QR';

  @override
  String get scanQrHint => 'Apunte la cámara al código QR';

  @override
  String get scanQrDenied =>
      'Nearspan necesita la cámara para leer el código. Permítala en los ajustes del sistema.';

  @override
  String get scanNotALink =>
      'Este código no contiene un enlace de servidor, una suscripción ni un enlace de relé.';

  @override
  String get scanAlreadyAdded => 'Esto ya está añadido.';

  @override
  String get speedTest => 'Probar la velocidad de las rutas';

  @override
  String get speedSortBySpeed => 'Las más rápidas primero';

  @override
  String get speedSortByOrder => 'Por prioridad';

  @override
  String speedUseFastest(String route) {
    return 'Usar la más rápida: $route';
  }

  @override
  String speedPinned(String route) {
    return '$route queda fijada';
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
  String get modeTitle => 'Modo para esta sesión';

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
      'Todo el tráfico va directo excepto la red privada: sus dispositivos siguen accesibles.';

  @override
  String stateTrustedSub(String network) {
    return 'Red de confianza: $network · la VPN está en pausa y vuelve sola en otra red';
  }

  @override
  String get trustedTitle => 'Redes Wi-Fi de confianza';

  @override
  String get trustedBody =>
      'En estas redes la VPN se pausa sola, y con ella el kill switch: el tráfico va sin protección, como sin Nearspan. Añade solo redes que controles tú. Solo se confía en una red con contraseña, nunca en una abierta con el mismo nombre, pero cualquiera que conozca la contraseña puede crear una copia. En otras redes la VPN vuelve sola. Pulsar el botón vale hasta el siguiente cambio de red.';

  @override
  String get trustedHint => 'Nombre de la red, por ejemplo Home';

  @override
  String trustedHere(String network) {
    return '$network · está aquí';
  }

  @override
  String trustedAddCurrent(String network) {
    return 'Añadir la red actual: $network';
  }

  @override
  String get trustedLocationTitle => 'Permiso de ubicación';

  @override
  String get trustedLocationBody =>
      'Android solo da el nombre de la red Wi-Fi a las apps con permiso de ubicación. Nearspan solo lee el nombre de la red para reconocer una de confianza y no averigua dónde está. Para que funcione también con la app cerrada, elija «Permitir todo el tiempo».';

  @override
  String get trustedLocationDenied =>
      'Sin el permiso de ubicación Android no da el nombre de la red y las redes de confianza no funcionan. Puede permitirlo en los ajustes del sistema.';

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
    return 'se queda en $name';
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
  String get groupSelectHint => 'mantener la VPN en este grupo';

  @override
  String get groupSelect => 'Quedarse en este grupo';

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
      'La introducción a cada sección se abre sola tras la primera configuración. Puedes verla cuando quieras en «Introducción», más abajo.';
}
