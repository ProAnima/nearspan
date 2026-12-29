// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Portuguese (`pt`).
class AppLocalizationsPt extends AppLocalizations {
  AppLocalizationsPt([String locale = 'pt']) : super(locale);

  @override
  String get appTitle => 'Nearspan';

  @override
  String get navHome => 'Início';

  @override
  String get navDevices => 'Dispositivos';

  @override
  String get navExceptions => 'Exceções';

  @override
  String get navActivity => 'Atividade';

  @override
  String get navSettings => 'Configurações';

  @override
  String get stateProtected => 'Protegido';

  @override
  String statePrimarySub(String route) {
    return 'Rota principal · $route';
  }

  @override
  String get stateReserve => 'Protegido · reserva';

  @override
  String stateReserveSub(String route, int minutes) {
    return '$route · principal fora há $minutes min — verificando';
  }

  @override
  String get stateReconnecting => 'Reconectando…';

  @override
  String stateReconnectingSub(int attempt, int seconds) {
    return 'Tentativa $attempt · próxima em $seconds s';
  }

  @override
  String get stateStarting => 'Conectando…';

  @override
  String get stateStartingSub => 'Verificando rotas';

  @override
  String get stateStartingNow => 'Iniciando a VPN';

  @override
  String get statePinned => 'Protegido · manual';

  @override
  String statePinnedSub(String route) {
    return 'A rota $route está fixada';
  }

  @override
  String get stateOff => 'Desconectado';

  @override
  String get stateOffSub => 'Pressione Conectar para ligar a VPN';

  @override
  String get connect => 'Conectar';

  @override
  String get disconnect => 'Desconectar';

  @override
  String get routesTitle => 'Rotas';

  @override
  String get routesAuto => 'Auto · por prioridade';

  @override
  String get routesPinnedHint => 'Fixada manualmente';

  @override
  String get routeActive => 'ativa';

  @override
  String get routeReady => 'pronta';

  @override
  String get routeDown => 'fora do ar';

  @override
  String get routeChecking => 'verificando';

  @override
  String get routeIdle => 'ociosa';

  @override
  String get routePin => 'Fixar';

  @override
  String get routeUnpin => 'Voltar ao auto';

  @override
  String get routeSwitchHint => 'Mudar para esta rota';

  @override
  String latencyMs(int ms) {
    return '$ms ms';
  }

  @override
  String get statVpn => 'Pela VPN';

  @override
  String get statDirect => 'Direto';

  @override
  String get statMesh => 'Entre dispositivos';

  @override
  String get statWindow => 'nas últimas 24 horas';

  @override
  String get quickAddTitle => 'Enviar um site ou app direto';

  @override
  String get quickAddHint => 'Domínio, link, IP ou app (.exe)';

  @override
  String get add => 'Adicionar';

  @override
  String ruleAdded(String value, String action) {
    return 'Feito: $value → $action';
  }

  @override
  String get recentEvents => 'Eventos recentes';

  @override
  String get openActivity => 'Abrir atividade';

  @override
  String get noEvents => 'Tudo tranquilo até agora';

  @override
  String eventSwitched(String from, String to) {
    return 'Troca: $from → $to';
  }

  @override
  String get eventAllDown => 'Nenhuma rota responde — reconectando';

  @override
  String get eventRefresh => 'Atualizando as configurações do servidor';

  @override
  String get eventNetwork => 'A rede mudou — verificando as rotas de novo';

  @override
  String get coreNotRunningTitle => 'O serviço Nearspan não está em execução';

  @override
  String get coreNotRunningBody =>
      'O aplicativo não consegue acessar o núcleo do cliente. Inicie o serviço Nearspan e aguarde alguns segundos.';

  @override
  String get coreNotAnsweringTitle => 'O serviço Nearspan não responde';

  @override
  String get coreNotAnsweringBody =>
      'O serviço está em execução, mas não informa o estado; o que a tela mostra pode estar desatualizado. Reinicie o serviço Nearspan ou o computador.';

  @override
  String get stateResetNotice =>
      'Parte dos dados salvos estava danificada e não pôde ser lida. O Nearspan iniciou sem ela e guardou uma cópia para o suporte. Confira suas configurações e rotas.';

  @override
  String get exceptionsSubtitle =>
      'O que vai direto, pela VPN ou é bloqueado. Todo o resto passa pela VPN';

  @override
  String get smartFieldLabel => 'Adicionar uma exceção';

  @override
  String get smartFieldHint => 'Link, domínio, IP ou programa (steam.exe)';

  @override
  String get detectedEmpty =>
      'O tipo é detectado automaticamente: site, IP ou app';

  @override
  String detectedSite(String value) {
    return 'Site $value e todos os seus subdomínios';
  }

  @override
  String detectedIp(String value) {
    return 'Endereço IP ou sub-rede $value';
  }

  @override
  String detectedApp(String value) {
    return 'App $value';
  }

  @override
  String get detectedNothing =>
      'Isto não parece um site, IP ou app. Exemplos: youtube.com, 10.0.0.0/8, steam.exe';

  @override
  String get actionDirect => 'Direto';

  @override
  String get actionProxy => 'Pela VPN';

  @override
  String get actionBlock => 'Bloquear';

  @override
  String get presetsTitle => 'Conjuntos';

  @override
  String get appBypassTitle => 'Apps fora da VPN';

  @override
  String get appBypassBody =>
      'Alguns apps se recusam a funcionar quando detectam uma VPN. Os apps escolhidos aqui usam a rede comum e não percebem a VPN.';

  @override
  String get appBypassPick => 'Escolher apps';

  @override
  String get appBypassSearch => 'Buscar um app';

  @override
  String presetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count itens',
      one: '$count item',
    );
    return '$_temp0';
  }

  @override
  String get setsEmpty =>
      'Um conjunto é uma lista de sites, endereços e apps com uma só ação: direto, pela VPN ou bloqueado. Ainda não há nenhum: crie um ou importe arquivos de conjuntos.';

  @override
  String get setNew => 'Novo conjunto';

  @override
  String get setImport => 'Importar';

  @override
  String get setExport => 'Exportar';

  @override
  String get fileTypeAll => 'Todos os arquivos';

  @override
  String get setFromRelay => 'Do relay';

  @override
  String get setMine => 'Meu conjunto';

  @override
  String get setCopy => 'Copiar para meus conjuntos';

  @override
  String get setEditTitle => 'Editar conjunto';

  @override
  String get setDelete => 'Excluir conjunto';

  @override
  String setDeleteTitle(String name) {
    return 'Excluir o conjunto $name?';
  }

  @override
  String get setDeleteBody =>
      'Os sites e endereços dele voltam para a rota de sempre. Não dá para desfazer. Para guardar uma cópia, use Exportar antes.';

  @override
  String get delete => 'Excluir';

  @override
  String get setName => 'Nome';

  @override
  String get setAction => 'Ação';

  @override
  String get setEntries => 'Sites, endereços e apps';

  @override
  String get setEntriesHint => 'Um domínio, endereço IP ou app por linha';

  @override
  String setCount(int count) {
    return 'Itens: $count';
  }

  @override
  String setBadLines(String lines) {
    return 'Não é domínio, endereço IP nem app, linhas: $lines';
  }

  @override
  String get setNameRequired => 'Digite um nome';

  @override
  String setNameTooLong(int max) {
    return 'No máximo $max caracteres';
  }

  @override
  String get setEmptyEntries =>
      'Adicione pelo menos um domínio, endereço IP ou app';

  @override
  String setTooMany(int max) {
    return 'Um conjunto comporta no máximo $max itens';
  }

  @override
  String errSetLimit(int max) {
    return 'Você já tem o número máximo de conjuntos: $max';
  }

  @override
  String errSetTotal(int max) {
    return 'Todos os conjuntos juntos comportam no máximo $max itens';
  }

  @override
  String errSetEntry(String entry) {
    return 'Não é domínio, endereço IP nem app: $entry';
  }

  @override
  String get errSetNotFound => 'Este conjunto não existe mais';

  @override
  String get errSetRelayGone => 'O relay não tem mais este conjunto';

  @override
  String get errSetSchema => 'Não é um arquivo de conjunto do Nearspan';

  @override
  String get errSetId => 'O id do conjunto no arquivo não é válido';

  @override
  String get errSetDuplicate => 'Outro arquivo contém o mesmo conjunto';

  @override
  String get errSetAction => 'Ação desconhecida';

  @override
  String get errSetName => 'O nome deve ter de 1 a 80 caracteres';

  @override
  String get errSetFileTooLarge => 'O arquivo tem mais de 2 MB';

  @override
  String get errSetFileUnreadable => 'Não foi possível ler o arquivo';

  @override
  String get errSetFileJson => 'O arquivo está danificado ou não é um conjunto';

  @override
  String get setImportConfirmTitle => 'Substituir conjuntos?';

  @override
  String get setImportConfirmBody =>
      'Estes conjuntos já estão neste dispositivo. Os arquivos vão substituí-los:';

  @override
  String get setImportReplace => 'Substituir';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return 'Adicionados: $added. Atualizados: $updated. Ignorados: $skipped.';
  }

  @override
  String get setImportNone => 'Nenhum arquivo de conjunto encontrado';

  @override
  String setExportDone(int count) {
    return 'Arquivos salvos: $count';
  }

  @override
  String setCopied(String name) {
    return 'Copiado para seus conjuntos: $name';
  }

  @override
  String get routeSetBody => 'Os sites deste conjunto saem por esta rota.';

  @override
  String get yourRules => 'Suas regras';

  @override
  String get noRules => 'Nenhuma regra sua ainda';

  @override
  String removeRule(String value) {
    return 'Remover regra $value';
  }

  @override
  String get kindSite => 'Site';

  @override
  String get kindIp => 'IP';

  @override
  String get kindApp => 'App';

  @override
  String get activitySubtitle =>
      'Qual app vai para onde, por qual caminho e por quê';

  @override
  String get live => 'Ao vivo';

  @override
  String get filterAll => 'Todos';

  @override
  String get viewConnections => 'Conexões';

  @override
  String get viewApps => 'Por app';

  @override
  String get pathDirect => 'Direto';

  @override
  String get pathMesh => 'Entre dispositivos';

  @override
  String pathVpn(String route) {
    return 'VPN · $route';
  }

  @override
  String get whyDefault =>
      'Regra padrão: tudo o que não está nas exceções passa pela VPN';

  @override
  String whyRule(String rule) {
    return 'Regra aplicada: $rule';
  }

  @override
  String get inProgress => 'em andamento';

  @override
  String get unknownApp => 'Sistema';

  @override
  String get noConnections => 'Nenhuma conexão ainda';

  @override
  String sendDirect(String dest) {
    return 'Enviar $dest direto';
  }

  @override
  String sendVpn(String dest) {
    return 'Enviar $dest pela VPN';
  }

  @override
  String get privacyNote =>
      'O histórico fica só neste dispositivo, por 24 horas.';

  @override
  String get devicesSubtitle => 'Sua rede privada';

  @override
  String thisDevice(String name) {
    return 'Este computador · $name';
  }

  @override
  String get allowRdp => 'Permitir conexões a este PC';

  @override
  String get allowRdpBody =>
      'Por RDP, só dos seus dispositivos. A porta fica fechada para a internet e para a rede local.';

  @override
  String get settingsLanguage => 'Idioma';

  @override
  String get languageSystem => 'Igual ao sistema';

  @override
  String get settingsAppearance => 'Aparência';

  @override
  String get themeModeLabel => 'Tema';

  @override
  String get themeSystem => 'Igual ao sistema';

  @override
  String get themeDark => 'Escuro';

  @override
  String get themeLight => 'Claro';

  @override
  String get paletteLabel => 'Paleta';

  @override
  String get killSwitch => 'Kill switch';

  @override
  String get killSwitchBody =>
      'Se todas as rotas caírem, a internet fica bloqueada até a VPN voltar. A rede local e o RDP continuam funcionando. Desligado, o tráfego vai direto e sem proteção enquanto isso.';

  @override
  String version(String version) {
    return 'Versão $version';
  }

  @override
  String get welcomeTitle => 'Boas-vindas';

  @override
  String get welcomeBody =>
      'Escolha um idioma. Você pode mudá-lo a qualquer momento nas Configurações.';

  @override
  String get next => 'Próximo';

  @override
  String get back => 'Voltar';

  @override
  String get enrollTitle => 'Adicione este dispositivo ao seu relay';

  @override
  String get enrollBody =>
      'Digite o endereço do servidor do seu relay e uma chave de conexão. Os dois vêm do painel do relay ou de qualquer dispositivo seu com o Nearspan: Dispositivos → Adicionar dispositivo. Um link com os dois preenche os campos de uma vez.';

  @override
  String get enrollButton => 'Adicionar ao relay';

  @override
  String get doneTitle => 'Tudo pronto';

  @override
  String get doneBody =>
      'O dispositivo foi adicionado. As rotas são configuradas automaticamente.';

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
    return '$online de $total online';
  }

  @override
  String get meshStopped =>
      'A rede privada está desligada: seus dispositivos não conseguem acessar este PC.';

  @override
  String get deviceOnline => 'online';

  @override
  String get deviceOffline => 'offline';

  @override
  String get deviceThis => 'este PC';

  @override
  String pathDirectMs(int ms) {
    return 'Direto · $ms ms';
  }

  @override
  String pathRelayMs(String relay, int ms) {
    return '$ms ms · via relay ($relay)';
  }

  @override
  String pathFailed(String error) {
    return 'Sem conexão: $error';
  }

  @override
  String get checkPath => 'Verificar conexão';

  @override
  String get connectRdp => 'Conectar';

  @override
  String get rdpOn => 'Ligado · a porta está aberta só para seus dispositivos';

  @override
  String rdpPeerSignIn(String user) {
    return 'Entre como $user com a senha dessa conta do Windows (PIN não funciona)';
  }

  @override
  String get rdpPeerSignInUnknown =>
      'Entre com a conta do Windows daquele computador e a senha dela (PIN não funciona)';

  @override
  String get rdpPeerNotReady =>
      'Este PC não aceita conexões. Nele: Nearspan → Dispositivos → “Permitir conexões a este PC”.';

  @override
  String rdpPeerNoPassword(String user) {
    return 'A conta $user não tem senha: o Windows não permite que ela entre remotamente. Defina uma senha naquele computador.';
  }

  @override
  String get rdpNoPassword =>
      'Sua conta do Windows não tem senha: ela não pode entrar remotamente. Defina uma senha nas Configurações do Windows.';

  @override
  String get rdpOff => 'Desligado · ninguém pode se conectar a este PC';

  @override
  String rdpUnsupported(String edition) {
    return 'O Windows $edition não aceita conexões RDP de entrada. Você ainda pode se conectar deste PC a outros.';
  }

  @override
  String get rdpBuiltinOpen =>
      'As regras internas do Windows deixam o RDP entrar de qualquer endereço, não só dos seus dispositivos.';

  @override
  String get rdpCloseBuiltin => 'Permitir só meus dispositivos';

  @override
  String get rdpSignInHint =>
      'Entre com a senha da sua conta do Windows: PIN não funciona no RDP.';

  @override
  String get enrollCodeLabel => 'Chave de conexão';

  @override
  String get enrollServerLabel => 'Endereço do servidor';

  @override
  String get enrollServerRequired => 'Digite o endereço do servidor';

  @override
  String get enrollKeyRequired => 'Digite a chave de conexão';

  @override
  String get errInvalidCode =>
      'A chave de conexão está errada ou expirou — peça uma nova';

  @override
  String errKeyNotOnServer(String server) {
    return 'A chave de conexão não funcionou em $server: está errada, expirou ou foi emitida por outro servidor. Confira o endereço e a chave, ou peça uma chave nova.';
  }

  @override
  String errServerUnreachable(String server) {
    return 'Não foi possível acessar $server. Confira o endereço e a conexão com a internet e tente de novo.';
  }

  @override
  String get errInvalidServer =>
      'Isto não é um endereço de servidor. Digite um nome de domínio ou um endereço IP, por exemplo relay.example.com.';

  @override
  String get errInvalidLink =>
      'O link tem um endereço inválido. Copie o link de novo ou digite o endereço do servidor e a chave.';

  @override
  String get linkEnrolledTitle => 'Este dispositivo já foi adicionado';

  @override
  String linkEnrolledBody(String server) {
    return 'Ele está conectado ao relay $server, então o link não foi usado e nada mudou. Para mover este dispositivo para outro relay, primeiro pressione “Sair do relay” nas Configurações e depois abra o link de novo.';
  }

  @override
  String get linkUnreadable =>
      'Este link não pode ser usado para conectar. Copie o link do painel do relay de novo ou digite o endereço do servidor e a chave.';

  @override
  String get errRateLimited => 'Tentativas demais — aguarde 15 minutos';

  @override
  String get errInactive => 'A conta não está ativa — fale com o administrador';

  @override
  String get errDeviceLimit =>
      'Limite de dispositivos atingido — revogue um dispositivo antigo no painel';

  @override
  String get errPanelUnavailable =>
      'O servidor está inacessível — verifique a internet e tente de novo';

  @override
  String get errRevoked =>
      'Este dispositivo foi revogado. Digite uma nova chave de conexão para conectá-lo de novo.';

  @override
  String errGeneric(String error) {
    return 'Não deu certo: $error';
  }

  @override
  String get addDevice => 'Adicionar dispositivo';

  @override
  String get addDeviceTitle => 'Chave de conexão para um novo dispositivo';

  @override
  String get addDeviceBody =>
      'Instale o Nearspan no novo dispositivo e digite lá o endereço do servidor e esta chave, ou cole o link. A chave funciona uma vez e expira em 10 minutos.';

  @override
  String get copyServer => 'Copiar o endereço do servidor';

  @override
  String get copyKey => 'Copiar a chave';

  @override
  String get close => 'Fechar';

  @override
  String get dialogUnsavedTitle => 'Fechar sem salvar?';

  @override
  String get dialogUnsavedBody =>
      'O que você digitou nesta janela será perdido.';

  @override
  String get dialogUnsavedKeep => 'Continuar editando';

  @override
  String get dialogUnsavedDiscard => 'Fechar sem salvar';

  @override
  String get refreshConfig => 'Atualizar configurações do servidor';

  @override
  String get configUpdated => 'Configurações atualizadas';

  @override
  String get configUnchanged => 'As configurações já estão atualizadas';

  @override
  String get enterNewCode => 'Digite uma nova chave de conexão';

  @override
  String deviceIdentity(String id, String server) {
    return 'Dispositivo $id · $server';
  }

  @override
  String get stateRetrying => 'Sem conexão';

  @override
  String stateRetryingSub(int seconds) {
    return 'Nova tentativa em $seconds s';
  }

  @override
  String get autoConnect => 'Conectar automaticamente';

  @override
  String get autoConnectBody =>
      'O Nearspan se conecta sozinho quando o computador liga e após falhas';

  @override
  String get launchAtLogin => 'Iniciar na bandeja ao entrar na sessão';

  @override
  String get launchAtLoginBody =>
      'O Nearspan inicia minimizado no ícone da bandeja quando você entra na sessão do computador.';

  @override
  String get customRoutesTitle => 'Suas próprias rotas';

  @override
  String get customRoutesBody =>
      'Se as rotas do relay estiverem inacessíveis (por exemplo, sob listas de permissão), o Nearspan muda para as suas. Cole um link, chave, configuração ou URL de assinatura.';

  @override
  String get customRoutesHint => 'vless://… ou https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return 'Rotas adicionadas: $count';
  }

  @override
  String get customRoutesEmpty =>
      'Nenhuma rota sua — só as do relay são usadas';

  @override
  String get routeCustomBadge => 'sua';

  @override
  String get subscriptionsTitle => 'Assinaturas';

  @override
  String subscriptionInfo(int count, String time) {
    return 'Rotas: $count · atualizada $time';
  }

  @override
  String subscriptionError(String error) {
    return 'Não foi possível atualizar: $error';
  }

  @override
  String get refreshSubscriptions => 'Atualizar assinaturas';

  @override
  String get remove => 'Remover';

  @override
  String detectedMany(int count) {
    return 'Reconhecidos: $count';
  }

  @override
  String detectedSkipped(int count) {
    return 'não reconhecidos: $count';
  }

  @override
  String rulesAdded(int count, String action) {
    return 'Feito: $count → $action';
  }

  @override
  String get smartFieldBulkHint =>
      'Você pode colar uma lista inteira — separada por vírgulas, espaços ou quebras de linha';

  @override
  String get rdpSetup => 'Configurar acesso remoto';

  @override
  String get rdpSetupBody =>
      'Um clique: liga a Área de Trabalho Remota e o NLA, inicia o serviço, abre o firewall só para seus dispositivos e permite que sua conta entre.';

  @override
  String get rdpRepair => 'Corrigir';

  @override
  String get rdpTurnOff => 'Desligar acesso';

  @override
  String get rdpDone =>
      'Pronto — seus dispositivos já podem se conectar a este PC';

  @override
  String get rdpCheckEnabled => 'A Área de Trabalho Remota está ligada';

  @override
  String get rdpCheckNla => 'NLA ligada';

  @override
  String get rdpCheckService =>
      'O serviço de Área de Trabalho Remota está em execução';

  @override
  String get rdpCheckFirewall => 'Firewall: RDP só dos seus dispositivos';

  @override
  String get rdpCheckPing => 'Firewall: ping dos seus dispositivos';

  @override
  String rdpCheckUser(String user) {
    return 'A conta $user pode entrar';
  }

  @override
  String get rdpCheckListening => 'A porta 3389 aceita conexões';

  @override
  String get errNeedsAdmin =>
      'São necessários direitos de administrador. Reinstale o Nearspan e o serviço dele fará a configuração.';

  @override
  String get meshAlways => 'Rede privada sempre ligada';

  @override
  String get meshAlwaysBody =>
      'Seus dispositivos podem acessar este PC mesmo com a VPN desligada';

  @override
  String get stateOffMeshSub =>
      'VPN desligada · rede privada ligada, RDP disponível';

  @override
  String stateRetryingMeshSub(int seconds) {
    return 'Nova tentativa em $seconds s · RDP disponível';
  }

  @override
  String get settingsConnection => 'Conexão';

  @override
  String get settingsDevice => 'Este dispositivo';

  @override
  String get meshNeedsLogin =>
      'Este dispositivo foi desconectado da rede privada: digite uma nova chave de conexão.';

  @override
  String get backToApp => 'Voltar ao aplicativo';

  @override
  String get errVpnPermission =>
      'O Android precisa da permissão de VPN para conectar. Toque em Conectar de novo e permita.';

  @override
  String rdpPhoneTitle(String name) {
    return 'Conectar a $name';
  }

  @override
  String get rdpPhoneSteps =>
      'O endereço será copiado. No Windows App, toque em “+” → “Adicionar PC”, cole-o e entre com a senha da sua conta do Windows (PIN não funciona). Só uma vez: depois o PC fica na lista.';

  @override
  String get rdpPhoneOpen => 'Copiar o endereço e abrir o Windows App';

  @override
  String get diagnostics => 'Diagnóstico';

  @override
  String get diagnosticsBody =>
      'O log do núcleo para solução de problemas. Tem endereços e rotas, mas nenhuma senha ou chave.';

  @override
  String get showLog => 'Mostrar o log';

  @override
  String get copyLog => 'Copiar o log';

  @override
  String get copied => 'Copiado';

  @override
  String get agentsTitle => 'Agentes de IA';

  @override
  String get agentsBody =>
      'Os agentes veem o estado da VPN, as rotas, o log de conexões, os dispositivos e as exceções; com permissão, também fixam rotas e gerenciam exceções e conjuntos de regras. Um agente que executa programas neste computador pode acessar o núcleo diretamente: conecte só agentes em que você confia.';

  @override
  String get agentsDesktopHint =>
      'Settings → Developer → Edit Config: cole isto e reinicie o app.';

  @override
  String get agentsCodeHint => 'Execute isto no PowerShell.';

  @override
  String get agentsCopy => 'Copiar';

  @override
  String stateBlockingSub(int seconds) {
    return 'Até a VPN voltar · nova tentativa em $seconds s';
  }

  @override
  String get stateHeldSub => 'Pressione Desconectar para liberá-la';

  @override
  String killSwitchFailed(String error) {
    return 'Não foi possível ligar o kill switch: $error';
  }

  @override
  String get trayOpen => 'Abrir o Nearspan';

  @override
  String get trayQuit => 'Sair do aplicativo (a VPN continua funcionando)';

  @override
  String stateFailOpenSub(int seconds) {
    return 'O tráfego vai direto (kill switch desligado) · próxima verificação em $seconds s';
  }

  @override
  String get stateStuck => 'A VPN não inicia';

  @override
  String get stateStuckSub => 'Adaptador de rede ocupado, é preciso reiniciar';

  @override
  String get adapterStuckTitle => 'Reiniciar vai resolver';

  @override
  String get adapterStuckBody =>
      'O sistema não libera o adaptador de rede de uma conexão anterior, por isso a VPN não inicia.';

  @override
  String get adapterStuckHeld =>
      'Até o reinício, o kill switch mantém a Internet bloqueada.';

  @override
  String get notRecoveringTitle => 'A VPN não se recuperou sozinha';

  @override
  String get notRecoveringBody =>
      'O servidor responde, mas nada passa pela VPN. Conectar de novo não ajudou. Tente reiniciar o computador.';

  @override
  String get updateRestartTitle =>
      'Reinicie o computador para concluir a atualização';

  @override
  String get updateRestartBody =>
      'A versão anterior do Nearspan não foi encerrada. A nova inicia depois do reinício; até lá, a VPN e a rede privada ficam desligadas.';

  @override
  String get restartComputer => 'Reiniciar';

  @override
  String get openWithoutVpn => 'Abrir a Internet sem a VPN';

  @override
  String get restartConfirmTitle => 'Reiniciar o computador?';

  @override
  String get restartConfirmBody =>
      'Salve antes seu trabalho nos programas abertos: eles serão fechados.';

  @override
  String get restartFailed =>
      'O reinício não começou. Reinicie o computador pelo menu Iniciar.';

  @override
  String get stateNoDns => 'Os sites não abrem';

  @override
  String stateNoDnsSub(String route) {
    return '$route responde, mas os nomes dos sites não são resolvidos';
  }

  @override
  String get updatesTitle => 'Atualizações';

  @override
  String get updateChecking => 'Verificando atualizações…';

  @override
  String updateDownloading(String version, int percent) {
    return 'Baixando a versão $version · $percent%';
  }

  @override
  String updateReady(String version) {
    return 'A versão $version está pronta';
  }

  @override
  String updateInstalling(String version) {
    return 'Instalando $version: o aplicativo vai reiniciar';
  }

  @override
  String updateFailed(String error) {
    return 'Não foi possível atualizar: $error';
  }

  @override
  String get updateOffline =>
      'Não foi possível acessar o servidor de atualizações. O Nearspan tentará novamente mais tarde.';

  @override
  String get updateUpToDate => 'Você tem a versão mais recente';

  @override
  String get updateDevBuild =>
      'Build de desenvolvimento: atualizações desligadas';

  @override
  String get updateCheck => 'Verificar';

  @override
  String get updateInstall => 'Instalar';

  @override
  String updateInstallVersion(String version) {
    return 'Instalar a atualização $version';
  }

  @override
  String get updateBeta => 'Versões beta';

  @override
  String get updateBetaBody => 'Receba as novas versões antes de todo mundo';

  @override
  String get shareStats => 'Enviar estatísticas de uso';

  @override
  String get shareStatsBody =>
      'Versão, sistema, inicializações e duração das sessões. Sem arquivos, nomes ou endereços.';

  @override
  String get installIdLabel => 'Número de instalação';

  @override
  String get installIdHint =>
      'Com ele, o estúdio encontra os dados desta instalação se você pedir que sejam excluídos.';

  @override
  String get installIdOld => 'Número de instalação anterior';

  @override
  String installIdOldHint(String email) {
    return 'Para que o estúdio exclua o que já foi enviado, mande este número para $email. Depois ele não aparecerá mais aqui.';
  }

  @override
  String get installIdCopied => 'Número copiado';

  @override
  String get serverReports => 'Informar o servidor sobre o estado da conexão';

  @override
  String get serverReportsBody =>
      'A cada 15 minutos, o dispositivo informa ao servidor Relay quais rotas respondem e com que rapidez. Endereços de sites, volume de tráfego e os endereços das suas próprias rotas não são enviados.';

  @override
  String get consentTitle => 'Quer ajudar a melhorar o Nearspan?';

  @override
  String get consentBody =>
      'O Nearspan pode enviar estatísticas anônimas ao estúdio: versão, sistema, inicializações e duração das sessões. Arquivos, nomes e endereços nunca são enviados. Você pode mudar isso em Configurações → Privacidade.';

  @override
  String get consentUpdates =>
      'A verificação de atualizações funciona separadamente e envia a versão, o sistema e um número de instalação aleatório.';

  @override
  String get consentYes => 'Enviar estatísticas';

  @override
  String get consentNo => 'Não enviar';

  @override
  String get settingsPrivacy => 'Privacidade';

  @override
  String get errInstallPermission =>
      'Permita que o Nearspan instale aplicativos (a tela está aberta) e toque em Instalar de novo';

  @override
  String get save => 'Salvar';

  @override
  String get routesDragHint => 'Arraste o número para mudar a prioridade';

  @override
  String routesDownGroup(int count) {
    return 'Sem resposta ($count): voltam ao seu lugar quando responderem';
  }

  @override
  String routesShowAll(int count) {
    return 'Mostrar todas as rotas ($count)';
  }

  @override
  String get routesShowFewer => 'Mostrar menos';

  @override
  String get networkTitle => 'Rede privada';

  @override
  String get networkBody =>
      'Dispositivos na mesma rede se veem: o RDP funciona sem redirecionamento de portas, mesmo com a VPN desligada.';

  @override
  String get networkRelay => 'Nearspan Relay';

  @override
  String get networkHeadscale => 'Headscale próprio';

  @override
  String get networkTailscale => 'Tailscale';

  @override
  String get networkNone => 'Sem rede privada';

  @override
  String get networkRelayBody =>
      'A rede do seu relay: todo dispositivo adicionado com uma chave de conexão está nela, com as pastas do painel.';

  @override
  String get networkHeadscaleBody =>
      'Seu servidor Headscale: digite o endereço dele e uma chave (preauth key) para este dispositivo.';

  @override
  String get networkTailscaleBody =>
      'O Tailscale oficial: depois de “Entrar na rede”, faça login na sua conta pelo navegador.';

  @override
  String get networkNoneBody =>
      'Só VPN: outros dispositivos não poderão acessar este por RDP.';

  @override
  String get headscaleUrl => 'Endereço do Headscale';

  @override
  String get headscaleKey => 'Chave do dispositivo (preauth key)';

  @override
  String get headscaleKeyHint =>
      'No servidor: headscale preauthkeys create --user <name>';

  @override
  String get networkJoin => 'Entrar na rede';

  @override
  String get networkJoined => 'Conectado';

  @override
  String get tailscaleSignIn => 'Entrar no Tailscale';

  @override
  String get tailscaleSignInBody =>
      'Faça login no navegador e o dispositivo entra na rede';

  @override
  String networkOnline(String name) {
    return 'Rede $name ativa';
  }

  @override
  String get networkUnnamed => 'A rede privada está ativa';

  @override
  String get networkConnecting => 'Entrando na rede…';

  @override
  String get meshNeedsSignIn =>
      'A rede pede que você entre de novo ou digite uma nova chave.';

  @override
  String get devicesSearch => 'Buscar dispositivos';

  @override
  String get foldersRelay => 'Pastas do relay';

  @override
  String get foldersLocal => 'Minhas pastas';

  @override
  String get folderNew => 'Nova pasta';

  @override
  String get folderName => 'Nome da pasta';

  @override
  String get folderRename => 'Renomear';

  @override
  String get folderDelete => 'Excluir pasta';

  @override
  String get folderNone => 'Sem pasta';

  @override
  String get moveToFolder => 'Mover para pasta';

  @override
  String get relayNotConnected =>
      'O Nearspan Relay não está conectado: a VPN usa seus próprios servidores.';

  @override
  String get relayConnect => 'Conectar a um relay';

  @override
  String get chooseTitle => 'Como você se conecta?';

  @override
  String get chooseBody =>
      'Comece com qualquer um; adicione os outros depois nas Configurações.';

  @override
  String get chooseRelay => 'Servidor Nearspan Relay';

  @override
  String get chooseRelayBody =>
      'VPN, exceções e rede privada pelo painel, com o endereço do servidor e uma chave de conexão de uso único';

  @override
  String get chooseServer => 'Servidor próprio';

  @override
  String get chooseServerBody =>
      'Um link ou uma chave: VLESS, Hysteria, Trojan, VMess, TUIC, WireGuard, AmneziaWG';

  @override
  String get chooseNetwork => 'Só uma rede privada';

  @override
  String get chooseNetworkBody =>
      'Headscale próprio ou Tailscale: RDP entre dispositivos sem VPN';

  @override
  String get serverTitle => 'Adicionar um servidor';

  @override
  String get serverBody =>
      'Cole um link (vless://, hy2://, trojan://, vmess://, tuic://, ss://…), uma chave Amnezia (vpn://), uma configuração WireGuard ou AmneziaWG, uma configuração sing-box, Hiddify, Xray ou Clash, ou uma URL de assinatura.';

  @override
  String get serverField => 'Link, chave ou configuração';

  @override
  String get serverAdd => 'Adicionar';

  @override
  String get serverNothingFound =>
      'Este texto não contém nenhum servidor que o Nearspan possa usar.';

  @override
  String get errNoRoutes =>
      'Adicione um servidor primeiro: um relay com chave de conexão ou seu próprio link.';

  @override
  String get noRoutesHint =>
      'Para ligar a VPN, adicione um servidor: seu próprio link ou um relay com chave de conexão.';

  @override
  String get addServer => 'Adicionar um servidor';

  @override
  String get routesEmpty =>
      'Nenhuma rota ainda. Adicione seu próprio servidor ou conecte um Nearspan Relay com uma chave de conexão.';

  @override
  String get leaveRelay => 'Sair do relay';

  @override
  String get leaveRelayTitle => 'Sair do Nearspan Relay?';

  @override
  String get leaveRelayBody =>
      'As rotas, os conjuntos de regras e a rede privada do relay saem deste dispositivo. Seus próprios servidores e sua rede ficam. Uma nova chave de conexão traz tudo de volta.';

  @override
  String get workWithoutRelay => 'Continuar sem o relay';

  @override
  String get networkTurnOff => 'Desligar a rede privada';

  @override
  String get networkIsOff => 'A rede privada está desligada';

  @override
  String get signInPage => 'Abrir a página de login';

  @override
  String get errRoutesUnrecognized =>
      'Nenhuma rota encontrada. Funcionam: links (vless://, vmess://, trojan://, hy2://, ss://, tuic://…), configuração sing-box, Hiddify, Xray ou Clash, configuração WireGuard ou AmneziaWG, URL de assinatura e proxy: socks5://, http://, https:// ou uma linha como host:port:login:password.';

  @override
  String errRouteInvalid(String detail) {
    return 'A rota foi reconhecida, mas não pode ser usada: $detail';
  }

  @override
  String get errRoutesLimit =>
      'Você pode ter no máximo 32 rotas próprias. Remova algumas e tente de novo.';

  @override
  String get share => 'Compartilhar';

  @override
  String get shareRouteTitle => 'Compartilhar rota';

  @override
  String get shareSubscriptionTitle => 'Compartilhar assinatura';

  @override
  String get shareSecretWarning =>
      'O link contém a chave do servidor. Quem o receber pode usar o servidor por sua conta. Envie só para pessoas em quem você confia.';

  @override
  String get shareQrHint =>
      'Escaneie o código com um app em outro dispositivo, ou copie o link e cole lá.';

  @override
  String get shareQrTooLong =>
      'O link é longo demais para um QR code — copie-o.';

  @override
  String get shareQrLabel => 'QR code com o link';

  @override
  String get shareCopy => 'Copiar link';

  @override
  String get routeBroken => 'inválida';

  @override
  String get routeServicesBadge => 'só para serviços escolhidos';

  @override
  String get routeViaVpn => 'pela VPN';

  @override
  String get routeDirectly => 'direto';

  @override
  String get routeUse => 'Para que serve a rota';

  @override
  String get routeServicesOnly => 'Só para serviços escolhidos';

  @override
  String get routeServicesOnlyBody =>
      'A rota não participa da troca automática: leva só o que você mandar para ela. Um proxy pago não vai acabar levando todo o seu tráfego.';

  @override
  String get routeThroughVpn => 'Conectar a ela pela VPN';

  @override
  String get routeThroughVpnBody =>
      'A conexão com o proxy passa dentro da VPN: seu provedor não vê nem o proxy nem a senha dele e não pode bloqueá-lo. Desligue isto se o proxy só aceita o endereço da sua casa.';

  @override
  String get routeThroughVpnLocal =>
      'O proxy está neste dispositivo ou na rede local: a conexão com ele é sempre direta.';

  @override
  String get exitCheck => 'Verificar o endereço que os sites veem';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'Os sites veem o endereço $ip ($country), resposta em $ms ms';
  }

  @override
  String get exitVpnOff => 'Ligue a VPN para verificar o endereço.';

  @override
  String get exitFailed =>
      'A rota não responde. Confira o endereço, o nome de usuário e a senha.';

  @override
  String get proxyAddedForServices =>
      'O proxy foi adicionado como saída para serviços escolhidos. Pressione o ícone de configurações ao lado dele para escolher os serviços.';

  @override
  String get errLastRoute =>
      'Esta é a única rota para conectar: ela não pode ficar só para serviços escolhidos.';

  @override
  String get errBusy => 'Aguarde: a ação anterior ainda não terminou.';

  @override
  String get ruleRouteAuto => 'A rota da VPN (auto)';

  @override
  String get ruleRouteLabel => 'Por qual rota';

  @override
  String ruleVia(String route) {
    return 'por $route';
  }

  @override
  String get tourWelcomeTitle => 'Boas-vindas ao Nearspan';

  @override
  String get tourWelcomeBody =>
      'O Nearspan une seus computadores e celulares em uma rede privada e envia sua internet pelo seu próprio servidor. Em poucos minutos, você vai saber onde fica cada coisa.';

  @override
  String get tourStart => 'Começar';

  @override
  String get tourSkip => 'Pular';

  @override
  String get tourDone => 'Concluir';

  @override
  String get tourConnectTitle => 'Conexão';

  @override
  String get tourConnectBody =>
      'Um botão liga e desliga a proteção. O anel em volta dele e a linha abaixo dizem o que está acontecendo.';

  @override
  String get tourSettingsTitle => 'Configurações';

  @override
  String get tourSettingsBody => 'Tudo o que você muda raramente.';

  @override
  String get tourConnectPoints =>
      'anel verde: protegido, o tráfego segue pela rota principal\namarelo: a rota principal não responde, uma de reserva funciona\nazul com um arco girando: conectando';

  @override
  String get tourRoutesBody =>
      'Vários caminhos levam ao seu servidor. O Nearspan verifica todos e passa sozinho para o próximo quando o atual para de responder.';

  @override
  String get tourRoutesPoints =>
      'toque em uma rota para mudar para ela; “Voltar ao auto” fica no menu dela\narraste um número para mudar a ordem\nadicione seus próprios proxies e assinaturas nas Configurações';

  @override
  String get tourDevicesBody =>
      'Seus computadores e celulares em uma rede privada, onde quer que estejam.';

  @override
  String get tourDevicesPoints =>
      'cada um tem seu endereço e caminho: direto ou pelo servidor\nárea de trabalho remota do Windows em um clique\npastas e busca quando há muitos';

  @override
  String get tourExceptionsBody =>
      'Aqui você decide o que vai direto ou é bloqueado. Todo o resto passa pela VPN.';

  @override
  String get tourExceptionsPoints =>
      'cole um site, IP ou app: o tipo é detectado para você\ntrês ações: direto, pela VPN ou bloquear\nconjuntos de regras, seus e do relay, cada um liga com um interruptor';

  @override
  String get tourActivityBody =>
      'Toque em um registro para ver por que ele seguiu esse caminho e mandá-lo por outro. Os registros ficam neste dispositivo por 24 horas.';

  @override
  String get tourSettingsPoints =>
      'idioma, tema e paleta\nsuas próprias rotas por link ou assinatura, compartilhadas por QR code\natualizações, a rede privada e este tour de novo';

  @override
  String get tourDoneTitle => 'Pronto para começar';

  @override
  String get tourDoneBody => 'Pressione este botão para ligar a VPN.';

  @override
  String get tourDoneBodyNoRoutes =>
      'Para ligar a VPN, adicione um servidor nas Configurações.';

  @override
  String get tourDoneAndroid =>
      'Na primeira vez, o Android pede permissão de VPN e o Nearspan pergunta sobre a notificação.';

  @override
  String get tourAgainTitle => 'Introdução';

  @override
  String get tourAgainBody =>
      'Um passeio por todas as seções: conexão, rotas, dispositivos, exceções, o histórico de atividade e as configurações. Leva poucos minutos.';

  @override
  String get tourAgain => 'Mostrar a introdução de novo';

  @override
  String get aboutTitle => 'Sobre';

  @override
  String get aboutFree =>
      'Software livre: você pode estudá-lo, modificá-lo e compartilhá-lo sob a GNU GPL, versão 3 ou posterior. Ele vem sem nenhuma garantia.';

  @override
  String get aboutSite => 'Site do produto';

  @override
  String get aboutWhatsNew => 'Novidades';

  @override
  String get aboutSource => 'Código-fonte';

  @override
  String get aboutLicence => 'Licença';

  @override
  String get licenceCopy => 'Copiar texto';

  @override
  String get aboutLicences => 'Licenças de terceiros';

  @override
  String get aboutCopy => 'Copiar informações';

  @override
  String get licencesCore => 'Núcleo de rede';

  @override
  String get licencesApp => 'Aplicativo';

  @override
  String get licencesVendored =>
      'uma cópia mantida junto ao Nearspan, com nossas alterações';

  @override
  String get proxyAdd => 'Adicionar proxy';

  @override
  String get proxyEdit => 'Editar proxy';

  @override
  String get proxyType => 'Tipo';

  @override
  String get proxyAddress => 'Endereço';

  @override
  String get proxyAddressHint =>
      'Você pode colar aqui a linha inteira do vendedor ou um link: os outros campos se preenchem sozinhos.';

  @override
  String get proxyPort => 'Porta';

  @override
  String get proxyLogin => 'Login (se houver)';

  @override
  String get proxyPassword => 'Senha (se houver)';

  @override
  String get proxyPasswordKeep => 'Deixe vazio para manter a senha atual.';

  @override
  String get proxyPasswordShow => 'Mostrar senha';

  @override
  String get proxyPasswordHide => 'Ocultar senha';

  @override
  String get proxyName => 'Nome (opcional)';

  @override
  String get proxyUseAll => 'Para todo o tráfego';

  @override
  String get proxyUseAllBody =>
      'O dispositivo acessa a internet por este proxy, como por qualquer rota, e passa para outra rota se o proxy parar de responder.';

  @override
  String get proxyUseServices => 'Só para serviços escolhidos';

  @override
  String get proxyUseServicesBody =>
      'O proxy leva só o que você mandar para ele, em Exceções e em “Para que serve a rota”.';

  @override
  String get proxyPlainHint =>
      'O login e a senha vão para este proxy sem criptografia. Um proxy HTTPS os protege.';

  @override
  String get proxyAddressRequired => 'Digite o endereço do proxy.';

  @override
  String get proxyPortInvalid => 'A porta é um número de 1 a 65535.';

  @override
  String get proxyLoginRequired =>
      'Uma senha precisa de login: digite o login.';

  @override
  String get proxyUseForAll => 'Usar para todo o tráfego';

  @override
  String get proxyAddressInvalid =>
      'O endereço é um nome de servidor ou um endereço IP, sem porta, espaços ou http://. A porta vai no campo ao lado.';

  @override
  String get proxyPasswordAgain =>
      'O tipo, o endereço ou a porta mudou: digite a senha de novo. A senha salva só é enviada ao servidor para o qual foi informada.';

  @override
  String get proxyLoginColon =>
      'O login de um proxy HTTP ou HTTPS não pode conter dois-pontos. Se o vendedor deu um login assim e o proxy aceita SOCKS5, escolha SOCKS5.';

  @override
  String proxyCredentialsTooLong(int max) {
    return 'O login ou a senha é longo demais: cada um pode ter até $max bytes (uma letra latina sem acento ocupa um byte; a maioria das outras, dois ou mais).';
  }

  @override
  String get proxyAlreadyAdded => 'Este proxy já está na lista.';

  @override
  String get proxyUsedForAll => 'Agora o proxy é usado para todo o tráfego.';

  @override
  String get proxiesUsedForAll =>
      'Agora estes proxies são usados para todo o tráfego.';

  @override
  String get routeTcpOnlyBadge => 'Só TCP';

  @override
  String get routeTcpOnlyBody =>
      'Esta rota leva só TCP: enquanto ela está em uso, os apps recebem uma recusa imediata para UDP (QUIC, chamadas) e passam para TCP.';

  @override
  String get routeTcpOnlySocks =>
      'Se o servidor do proxy aceita UDP, verifique o endereço com o botão abaixo: o Nearspan vai perguntar de novo.';

  @override
  String get errNotProxy =>
      'Esta rota não pode ser editada como proxy. Remova-a e adicione de novo.';

  @override
  String get feedbackTitle => 'Feedback';

  @override
  String get feedbackMessage => 'O que aconteceu ou o que poderia melhorar';

  @override
  String get feedbackEmail => 'Endereço para resposta, opcional';

  @override
  String get feedbackScreenshot => 'Anexar captura de tela';

  @override
  String get feedbackLog => 'Anexar o log de depuração';

  @override
  String get feedbackMeta =>
      'A mensagem é enviada com a versão, o sistema, o idioma e o nome da tela.';

  @override
  String get feedbackSend => 'Enviar';

  @override
  String feedbackSent(String id) {
    return 'Mensagem enviada. Protocolo: $id.';
  }

  @override
  String get feedbackFailed =>
      'Não foi possível enviar. Seu texto foi salvo, tente novamente.';

  @override
  String get feedbackLogCleaned =>
      'Antes, nomes de computador e de usuário, endereços e sua pasta de usuário são removidos do log.';

  @override
  String get feedbackEmailInvalid => 'Isto não parece um endereço de e-mail';

  @override
  String feedbackFallback(String email) {
    return 'Você também pode escrever para o estúdio em $email.';
  }

  @override
  String get notifyAskTitle => 'Uma notificação enquanto a VPN está ligada';

  @override
  String get notifyAskBody =>
      'Enquanto a VPN está ligada, o Android mostra uma notificação do Nearspan para você ver que a proteção está funcionando. Sem ela, a VPN funciona igual.';

  @override
  String get notifyAskContinue => 'Continuar';

  @override
  String get notifyAskSkip => 'Sem notificação';

  @override
  String get clipboardOfferTitle => 'Adicionar da área de transferência?';

  @override
  String clipboardOfferRoutes(String host) {
    return 'A área de transferência contém um link para o servidor $host.';
  }

  @override
  String clipboardOfferSubscription(String host) {
    return 'A área de transferência contém uma assinatura de $host.';
  }

  @override
  String clipboardOfferEnroll(String host) {
    return 'A área de transferência contém um link para conectar ao relay $host.';
  }

  @override
  String get clipboardOfferDismiss => 'Agora não';

  @override
  String get clipboardOfferOpen => 'Abrir';

  @override
  String get scanQr => 'Escanear um QR code';

  @override
  String get scanQrHint => 'Aponte a câmera para o QR code';

  @override
  String get scanQrDenied =>
      'O Nearspan precisa da câmera para ler o código. Permita nas configurações do sistema.';

  @override
  String get scanNotALink =>
      'Este código não contém link de servidor, assinatura nem link de relay.';

  @override
  String get scanAlreadyAdded => 'Isto já foi adicionado.';

  @override
  String get speedTest => 'Testar a latência das rotas';

  @override
  String get speedSortBySpeed => 'latência';

  @override
  String get speedSortByOrder => 'prioridade';

  @override
  String speedUseFastest(String route) {
    return 'Fixar a mais rápida: $route';
  }

  @override
  String speedPinned(String route) {
    return '$route está fixada. A troca automática está desligada';
  }

  @override
  String get speedNoAnswer => 'sem resposta';

  @override
  String get speedNeedsVpn => 'teste só com a VPN ligada';

  @override
  String speedFailed(String error) {
    return 'Não foi possível testar as rotas: $error';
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
    return 'expira em $date';
  }

  @override
  String subscriptionExpired(String date) {
    return 'expirou em $date';
  }

  @override
  String get modeTitle => 'Modo até desligar a VPN';

  @override
  String modeShown(String mode) {
    return 'Modo: $mode';
  }

  @override
  String get modeRules => 'por regras';

  @override
  String get modeRulesBody =>
      'As exceções e os conjuntos de regras decidem o que passa pela VPN.';

  @override
  String get modeGlobal => 'tudo pela VPN';

  @override
  String get modeGlobalBody =>
      'As exceções e os conjuntos de regras ficam em espera até a VPN ser desligada. A rede local e a rede privada funcionam como antes.';

  @override
  String get modeDirect => 'tudo direto';

  @override
  String get modeDirectBody =>
      'Todo o tráfego vai direto, exceto a rede privada: seus dispositivos continuam acessíveis.';

  @override
  String stateTrustedSub(String network) {
    return 'Rede confiável $network: em outra rede, a VPN volta sozinha. Conectar a liga até a rede mudar.';
  }

  @override
  String get trustedTitle => 'Redes Wi-Fi confiáveis';

  @override
  String get trustedBody =>
      'Nestas redes, a VPN e o kill switch pausam: o tráfego segue sem proteção. Adicione só suas próprias redes com senha — uma rede aberta com o mesmo nome nunca é confiável.';

  @override
  String get trustedHint => 'Por exemplo, Home';

  @override
  String trustedHere(String network) {
    return '$network · você está aqui';
  }

  @override
  String trustedAddCurrent(String network) {
    return 'Adicionar a rede atual: $network';
  }

  @override
  String get trustedLocationTitle => 'Permissão de localização';

  @override
  String get trustedLocationBody =>
      'O Android informa o nome da rede Wi-Fi só para apps com permissão de localização. O Nearspan lê só o nome da rede, para reconhecer uma confiável, e não descobre onde você está. Para isso funcionar também com o aplicativo fechado, escolha “Permitir o tempo todo”.';

  @override
  String get trustedLocationDenied =>
      'Sem a permissão de localização, o Android não informa o nome da rede, e as redes confiáveis não funcionam. Você pode permitir nas configurações do sistema.';

  @override
  String get trustedLocationForeground =>
      'A localização só é permitida com o aplicativo aberto: quando ele está fechado, uma troca de rede pode passar despercebida.';

  @override
  String trustedReadFailed(String error) {
    return 'Não foi possível ler o nome da rede Wi-Fi: $error';
  }

  @override
  String get trustedAddByName => 'Adicionar uma rede pelo nome';

  @override
  String get trustedTooLong =>
      'O nome de uma rede Wi-Fi tem no máximo 32 bytes';

  @override
  String get stateDirect => 'Tudo direto';

  @override
  String get stateDirectSub =>
      'A VPN não protege: todo o tráfego vai direto, exceto a rede privada';

  @override
  String get stateRouteTaken => 'O tráfego não passa pela VPN';

  @override
  String stateRouteTakenSub(String adapter) {
    return 'Outro adaptador, $adapter, leva o tráfego: provavelmente outra VPN. Desative-a para o tráfego passar pelo Nearspan';
  }

  @override
  String trustedOpen(String network) {
    return '“$network” não tem senha: não é confiável, e a VPN continua ligada.';
  }

  @override
  String get trustedLockdown =>
      'A opção “Bloquear conexões sem VPN” do Android está ligada: sem a VPN, o celular ficaria sem internet, então a VPN não pausa em redes confiáveis. Para usá-las, desligue essa opção nas configurações de VPN do sistema.';

  @override
  String get groupsTitle => 'Grupos de rotas';

  @override
  String get groupsEdit => 'Grupos de rotas';

  @override
  String get groupsIntro =>
      'Um grupo é uma escolha, um país por exemplo: a VPN ou uma regra se mantém nele e passa entre suas rotas na ordem delas. Quando nenhuma responde, o grupo cede a vez aos próximos grupos ou espera, como você definir.';

  @override
  String get groupsByCountry => 'Por país';

  @override
  String get groupsByCountryHint =>
      'Cria um grupo para cada país encontrado nos nomes das rotas; seus próprios grupos ficam como estão.';

  @override
  String get groupsByCountrySaveFirst =>
      'Salve ou feche suas alterações primeiro';

  @override
  String get groupAdd => 'Novo grupo';

  @override
  String groupNewName(int n) {
    return 'Grupo $n';
  }

  @override
  String get groupName => 'Nome';

  @override
  String get groupNameRequired => 'Dê um nome ao grupo';

  @override
  String groupNameTooLong(int max) {
    return 'No máximo $max caracteres';
  }

  @override
  String get groupMoveUp => 'Subir';

  @override
  String get groupMoveDown => 'Descer';

  @override
  String get groupRemove => 'Excluir o grupo (as rotas ficam)';

  @override
  String get groupWhenDownLabel => 'Quando nenhuma rota dele responde';

  @override
  String get groupWhenDownNext => 'Ir para o próximo grupo';

  @override
  String get groupWhenDownWait => 'Esperar por este grupo';

  @override
  String get groupWhenDownNextHint =>
      'O tráfego passa para os próximos grupos na ordem deles e volta quando o grupo funcionar de novo.';

  @override
  String get groupWhenDownWaitHint =>
      'O tráfego espera pelas rotas deste grupo; com o kill switch ligado, a internet espera também.';

  @override
  String get groupEmpty =>
      'Nenhuma rota ainda: adicione uma pelo menu ao lado de uma rota.';

  @override
  String groupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Mais $count rotas sumiram por enquanto: elas mantêm os lugares.',
      many: 'Mais $count rotas sumiram por enquanto: elas mantêm os lugares.',
      one: 'Mais uma rota sumiu por enquanto: ela mantém o lugar.',
    );
    return '$_temp0';
  }

  @override
  String get groupsUngrouped => 'Fora de grupos';

  @override
  String get groupsUngroupedHint =>
      'Vêm depois dos grupos, na ordem do cartão de rotas.';

  @override
  String get groupMoveRoute => 'Mover para um grupo';

  @override
  String groupMoveTo(String name) {
    return 'Para “$name”';
  }

  @override
  String get groupTakeOut => 'Tirar do grupo';

  @override
  String groupPickItem(String name) {
    return 'Grupo: $name';
  }

  @override
  String routesGroupHint(String name) {
    return 'Grupo: $name';
  }

  @override
  String get groupDownWaiting => 'Sem resposta: esperando pelas rotas';

  @override
  String groupDownElsewhere(String route) {
    return 'Sem resposta: via $route por enquanto';
  }

  @override
  String groupRouteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count rotas',
      many: '$count rotas',
      one: '$count rota',
    );
    return '$_temp0';
  }

  @override
  String get groupSelected => 'escolhido';

  @override
  String get groupSelectHint => 'O tráfego passa só pelas rotas deste grupo';

  @override
  String get groupSelect => 'Usar só este grupo';

  @override
  String get groupUseAll => 'Todas as rotas (auto)';

  @override
  String get groupOpen => 'Mostrar as rotas';

  @override
  String get groupClose => 'Ocultar as rotas';

  @override
  String get reportProblem => 'Relatar um problema';

  @override
  String get toursSetting => 'Mostrar tours guiados';

  @override
  String get toursSettingBody =>
      'Dicas para cada seção após a primeira configuração.';

  @override
  String get stateMeshOnly => 'Rede privada ligada';

  @override
  String get stateMeshOnlySub =>
      'Nenhuma VPN configurada · RDP entre seus dispositivos funciona';

  @override
  String get cancel => 'Cancelar';

  @override
  String get networkOffTitle => 'Desligar a rede privada?';

  @override
  String get networkOffBody =>
      'Seus dispositivos não vão conseguir acessar este PC e as sessões RDP abertas vão cair.';

  @override
  String get networkOffBodyMobile =>
      'Os dispositivos da sua rede ficarão inacessíveis e as sessões RDP abertas vão cair.';

  @override
  String get networkOffConfirm => 'Desligar a rede';

  @override
  String networkSwitchTitle(String network) {
    return 'Mudar para $network?';
  }

  @override
  String networkSwitchBody(String from) {
    return 'Este dispositivo sai de $from: os dispositivos dessa rede ficarão inacessíveis e as sessões RDP abertas vão cair.';
  }

  @override
  String networkSwitchTo(String network) {
    return 'Mudar para $network';
  }

  @override
  String get networkCurrentMark => 'atual';

  @override
  String networkStatusUp(String network) {
    return 'Atual: $network · ativa';
  }

  @override
  String networkStatusConnecting(String network) {
    return 'Atual: $network · conectando…';
  }

  @override
  String networkStatusSignIn(String network) {
    return 'Atual: $network · login necessário';
  }

  @override
  String get networkStatusNone => 'Nenhuma rede privada no momento';

  @override
  String get rdpTurnOffTitle => 'Desligar o acesso a este PC?';

  @override
  String get rdpTurnOffBody =>
      'Seus dispositivos não vão mais acessar este PC por RDP, e as sessões abertas podem cair.';

  @override
  String rdpNotReadyTitle(String name) {
    return '$name não aceita conexões';
  }

  @override
  String get rdpNotReadyBody =>
      'Naquele PC, abra o Nearspan → Dispositivos → “Permitir conexões a este PC”.';

  @override
  String get rdpConnectAnyway => 'Conectar mesmo assim';

  @override
  String get pathNoReply => 'Sem resposta';

  @override
  String get devicesEmpty =>
      'Nenhum outro dispositivo ainda. Instale o Nearspan em outro dispositivo e adicione-o com uma chave de conexão.';

  @override
  String get devicesEmptyOwn =>
      'Nenhum outro dispositivo ainda. Instale o Nearspan ou o Tailscale em outro dispositivo e entre na mesma rede.';

  @override
  String devicesNoMatch(String query) {
    return 'Nada encontrado para “$query”';
  }

  @override
  String get searchClear => 'Limpar busca';

  @override
  String get rdpOnIncomplete => 'Ligado, mas não totalmente configurado';

  @override
  String rdpChecksPassed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Todas as $count verificações passaram',
      one: 'A verificação passou',
    );
    return '$_temp0';
  }

  @override
  String get detailsShow => 'Detalhes';

  @override
  String get detailsHide => 'Ocultar detalhes';

  @override
  String get meshAlwaysBodyMobile =>
      'Os dispositivos da sua rede continuam acessíveis com a VPN desligada';

  @override
  String get meshStoppedMobile =>
      'A rede privada está desligada: os dispositivos da sua rede estão inacessíveis.';

  @override
  String get meshTurnOn => 'Ligar a rede privada';

  @override
  String get connectVpn => 'Conectar a VPN';

  @override
  String get folderExists => 'Já existe uma pasta com este nome';

  @override
  String get folderEmpty => 'Vazia';

  @override
  String get folderActions => 'Ações da pasta';

  @override
  String get folderDeleted => 'Pasta excluída';

  @override
  String get undo => 'Desfazer';

  @override
  String get folderCreate => 'Criar pasta';

  @override
  String get rdpUnsupportedTitle => 'Conexões a este PC';

  @override
  String get copyAddress => 'Copiar endereço';

  @override
  String get rdpAddressCopied => 'Endereço copiado: adicione-o no Windows App';

  @override
  String get rdpPhoneStepsShort =>
      'O endereço será copiado. No Windows App, toque em “+” → “Adicionar PC” e cole-o. Só uma vez: depois o PC fica na lista.';

  @override
  String get rdpPhoneInstall =>
      'Instale o Windows App e toque em Conectar de novo';

  @override
  String get stateUnknown => 'Estado desconhecido';

  @override
  String get stateUnknownSub => 'Sem contato com o serviço Nearspan';

  @override
  String get stateBlocking => 'Internet bloqueada';

  @override
  String get stateHeld => 'Internet bloqueada pelo kill switch';

  @override
  String get stateTrustedPaused => 'Em pausa';

  @override
  String get killSwitchNotOn =>
      'O kill switch não está ligado: se a VPN cair, o tráfego vai direto';

  @override
  String get statTitle => 'Tráfego nas últimas 24 horas';

  @override
  String statAsOf(String time) {
    return 'dados de $time';
  }

  @override
  String get quickAddHintPhone => 'Domínio, link ou IP';

  @override
  String get groupUse => 'Usar';

  @override
  String get groupNotAnswering => 'não responde';

  @override
  String get routesOrder => 'Ordem:';

  @override
  String get routesDragOff => 'arrastar desligado';

  @override
  String speedTestedAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'testado há $count min',
      zero: 'testado agora',
    );
    return '$_temp0';
  }

  @override
  String latencyTested(int ms) {
    return 'teste: $ms ms';
  }

  @override
  String get speedFailedGeneric =>
      'Não foi possível testar as rotas: o serviço não respondeu';

  @override
  String updateBanner(String version) {
    return 'O Nearspan $version está pronto para instalar · a VPN cai por alguns segundos';
  }

  @override
  String get updateInstallButton => 'Atualizar';

  @override
  String get groupsTitleShort => 'Grupos';

  @override
  String get routesActions => 'Ações das rotas';

  @override
  String get routeMoveUp => 'Subir';

  @override
  String get routeMoveDown => 'Descer';

  @override
  String get smartFieldHintAndroid =>
      'Link, domínio, IP ou pacote do app (com.example.app)';

  @override
  String detectedNothingAndroid(String section) {
    return 'Isto não parece um site, IP ou app. Exemplos: youtube.com, 10.0.0.0/8, com.example.app. É mais fácil escolher um app na lista em “$section”';
  }

  @override
  String get smartFieldHintNoApps => 'Link, domínio ou IP';

  @override
  String get detectedNothingNoApps =>
      'Isto não parece um site ou IP. Exemplos: youtube.com, 10.0.0.0/8';

  @override
  String get quickAddTitleNoApps => 'Enviar um site direto';

  @override
  String detectedSkippedNamed(int count, String list) {
    return 'não reconhecidos: $count ($list)';
  }

  @override
  String ruleAddedWhere(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'direct': 'direto',
      'proxy': 'pela VPN',
      'block': 'bloqueado',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String ruleAddedWhereVia(String route) {
    return 'pela VPN ($route)';
  }

  @override
  String ruleAddedOne(String value, String where) {
    return 'Adicionado: $value — $where';
  }

  @override
  String rulesAddedCount(int count, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count regras adicionadas — $where',
      one: '$count regra adicionada — $where',
    );
    return '$_temp0';
  }

  @override
  String rulesLeftInField(String list) {
    return 'Não reconhecidos, ficaram no campo: $list';
  }

  @override
  String exceptionsModeOff(String mode) {
    return 'Modo “$mode”: exceções e conjuntos não estão em vigor';
  }

  @override
  String exceptionsModeBack(String mode) {
    return 'Mudar para “$mode”';
  }

  @override
  String get ruleRemoved => 'Regra removida';

  @override
  String get ruleRemovedUndo => 'Desfazer';

  @override
  String get ruleRouteGone => 'rota removida';

  @override
  String get setsOrderNote =>
      'Suas regras valem mais que os conjuntos; seus conjuntos, mais que os do relay';

  @override
  String get setsMine => 'Meus conjuntos';

  @override
  String get setsFromRelay => 'Do relay';

  @override
  String get setCopyShort => 'Copiar para mim';

  @override
  String setExportDoneIn(int count, String folder) {
    return 'Arquivos salvos: $count. Pasta: $folder';
  }

  @override
  String setImportAddedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count conjuntos importados.',
      one: '$count conjunto importado.',
    );
    return '$_temp0';
  }

  @override
  String setImportReplacedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count conjuntos substituídos.',
      one: '$count conjunto substituído.',
    );
    return '$_temp0';
  }

  @override
  String setImportSkippedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count arquivos ignorados.',
      one: '$count arquivo ignorado.',
    );
    return '$_temp0';
  }

  @override
  String get setCreate => 'Criar conjunto';

  @override
  String setBadLinesAt(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Linhas $lines: não são domínio, endereço IP nem app',
      one: 'Linha $lines: não é domínio, endereço IP nem app',
    );
    return '$_temp0';
  }

  @override
  String setBareWord(String line, String word, String zone) {
    return 'Linha $line: “$word” não é site nem app. Programa: $word.exe; app Android: com.example.app; zona inteira: .$zone';
  }

  @override
  String setGoToLine(String line) {
    return 'Ir para a linha $line';
  }

  @override
  String appBypassFromSet(String name) {
    return 'do conjunto “$name”';
  }

  @override
  String appBypassReplaceTitle(String app) {
    return 'Substituir a regra de $app?';
  }

  @override
  String appBypassReplaceBody(String action) {
    return 'Ele tem agora a regra “$action”. O app vai sair da VPN e essa regra será substituída.';
  }

  @override
  String get appBypassReplace => 'Substituir';

  @override
  String get trustedMore =>
      'Quem sabe a senha pode criar uma cópia da rede. Em outras redes, a VPN volta sozinha. Um toque no botão vale até a rede mudar.';

  @override
  String trustedHerePaused(String network) {
    return '$network · VPN pausada';
  }

  @override
  String get trustedDuplicate => 'Esta rede já está na lista';

  @override
  String trustedRemove(String network) {
    return 'Remover $network';
  }

  @override
  String setBadLinesList(String several, String lines) {
    String _temp0 = intl.Intl.selectLogic(several, {
      'yes': 'Linhas $lines: não são domínio, endereço IP nem app',
      'other': 'Linha $lines: não é domínio, endereço IP nem app',
    });
    return '$_temp0';
  }

  @override
  String get notifyAllow => 'Permitir notificações';

  @override
  String get notifyNoThanks => 'Não, obrigado';

  @override
  String get notifyAskLater => 'Você pode ligá-la depois nas Configurações.';

  @override
  String get notifySetting => 'Notificação enquanto a VPN está ligada';

  @override
  String get notifySettingBody =>
      'Mostra que a proteção está funcionando. Sem ela, a VPN funciona igual.';

  @override
  String get tourDoneBodyConnected =>
      'A VPN está ligada: o mesmo botão a desliga.';

  @override
  String get livePaused => 'Pausado: VPN desligada';

  @override
  String get liveNoService => 'Pausado: o serviço não responde';

  @override
  String ruleNowDirect(String value) {
    return '$value agora vai direto';
  }

  @override
  String ruleNowVpn(String value) {
    return '$value agora passa pela VPN';
  }

  @override
  String ruleExplain(String what, String way) {
    return 'Exceção: $what → $way';
  }

  @override
  String ruleExplainSet(String what, String way) {
    return 'Conjunto de regras $what → $way';
  }

  @override
  String get ruleExplainMesh => 'Endereço da rede privada → entre dispositivos';

  @override
  String get ruleExplainLocal => 'Endereço local → direto';

  @override
  String get ruleWayDirect => 'direto';

  @override
  String get ruleWayVpn => 'pela VPN';

  @override
  String ruleWayRoute(String route) {
    return 'por $route';
  }

  @override
  String get ruleWayBlock => 'bloqueado';

  @override
  String get whyRuleRaw => 'Regra aplicada:';

  @override
  String get activityClosed => 'encerrada';

  @override
  String routeRemoveTitle(String name) {
    return 'Remover a rota “$name”?';
  }

  @override
  String get routeRemoveBody =>
      'O link e a senha não podem ser recuperados; seria preciso adicioná-la de novo.';

  @override
  String get routeRemove => 'Remover rota';

  @override
  String subscriptionRemoveTitle(String host) {
    return 'Remover a assinatura $host?';
  }

  @override
  String subscriptionRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'As $count rotas dela também serão removidas.',
      one: 'A rota dela também será removida.',
      zero: 'Ela não tem rotas agora.',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionRemove => 'Remover assinatura';

  @override
  String get moreActions => 'Mais ações';

  @override
  String get autoConnectBodyMobile =>
      'O Nearspan se conecta sozinho depois que o celular reinicia e após falhas';

  @override
  String get killSwitchBodyMobile =>
      'Se todas as rotas caírem, a internet fica bloqueada até a VPN voltar. Desligado, o tráfego vai direto e sem proteção enquanto isso.';

  @override
  String get aboutPrivacy => 'Privacidade';

  @override
  String get aboutLegal => 'Informações legais';

  @override
  String get privacyPolicyLink => 'Política de privacidade';

  @override
  String updateInstalledLine(String version) {
    return 'Você tem a $version';
  }

  @override
  String updateCheckedAt(String time) {
    return 'verificado às $time';
  }

  @override
  String updateCheckedOn(String date) {
    return 'verificado em $date';
  }

  @override
  String get updateNotesMore => 'Ler mais';

  @override
  String get updateNotesLess => 'Mostrar menos';

  @override
  String get agentsAccess => 'Acesso dos agentes';

  @override
  String get agentsReadOnly => 'Agentes só olham';

  @override
  String get agentsMayChange => 'Agentes podem mudar configurações';

  @override
  String get agentsChoiceNote =>
      'Agentes já conectados mantêm o acesso: conecte-os de novo para mudá-lo.';

  @override
  String get agentsClient => 'Cliente';

  @override
  String get agentsAnyClient => 'Qualquer cliente';

  @override
  String get agentsCommandHint =>
      'Qualquer cliente MCP inicia o servidor com este comando (stdio).';

  @override
  String get agentsJsonHint =>
      'Ou cole isto na configuração MCP do cliente: a maioria aceita este formato.';

  @override
  String agentsCursorHint(String file) {
    return 'Cole isto em $file.';
  }

  @override
  String agentsVsCodeHint(String file, String command) {
    return 'Cole isto em $file de um projeto ou na configuração do usuário com $command.';
  }

  @override
  String get debugLogTitle => 'Log de depuração';

  @override
  String get debugLogOpen => 'Abrir o log de depuração';

  @override
  String get debugLogBody =>
      'Um registro detalhado do serviço Nearspan, para solução de problemas. Ele inclui endereços, rotas e nomes de dispositivos, então compartilhe só com pessoas de confiança. Enviado com o feedback, ele é limpo antes.';

  @override
  String get logUnavailable =>
      'O serviço Nearspan não está respondendo, então o log está indisponível. Reinicie o aplicativo ou o computador.';

  @override
  String get logUnavailableMobile =>
      'O serviço Nearspan não está respondendo, então o log está indisponível. Reinicie o aplicativo ou o celular.';

  @override
  String get refresh => 'Atualizar';

  @override
  String get feedbackLogUnavailable =>
      'Log indisponível: o serviço Nearspan não está respondendo.';

  @override
  String get feedbackMessageLabel => 'Mensagem';

  @override
  String get feedbackSendHint => 'Escreva uma mensagem';

  @override
  String get customRoutesFormatsTitle => 'O que posso colar?';

  @override
  String get customRoutesFormats =>
      '• links VLESS, Hysteria, Trojan, VMess, TUIC e SS\n• uma chave Amnezia (vpn://)\n• uma configuração WireGuard ou AmneziaWG\n• uma configuração sing-box, Hiddify, Xray ou Clash\n• uma URL de assinatura\n• um proxy que você comprou: um link socks5:// ou http://, uma linha como host:porta:login:senha, ou o botão “Adicionar proxy”';

  @override
  String get routeSetsTitle => 'Conjuntos de sites por esta rota';

  @override
  String relayDeviceLine(String name, String server) {
    return 'Este dispositivo: $name · relay $server';
  }

  @override
  String relayDeviceId(String id) {
    return 'ID do dispositivo: $id';
  }

  @override
  String shareSubscriptionFailing(String error) {
    return 'A assinatura não está atualizando agora ($error). Talvez o link não funcione mais.';
  }

  @override
  String get homeOpenDevices => 'Abrir dispositivos';

  @override
  String get errAdminRequired =>
      'Só um administrador deste computador pode fazer isso. Entre como administrador e tente novamente.';

  @override
  String deviceMovedTo(String device, String folder) {
    return '$device foi movido para a pasta $folder';
  }

  @override
  String deviceMovedOut(String device) {
    return '$device não está mais em nenhuma pasta';
  }

  @override
  String get folderDropOut => 'Solte aqui para tirar o dispositivo da pasta';

  @override
  String crashTitle(String product) {
    return 'O $product foi fechado por causa de um erro';
  }

  @override
  String get crashBody =>
      'Um relatório ajuda a corrigi-lo. Antes de enviar, você pode ver o que há nele.';

  @override
  String get crashShow => 'Mostrar o relatório';

  @override
  String get crashSend => 'Enviar o relatório';

  @override
  String get crashSkip => 'Não enviar';

  @override
  String get crashReportsLabel => 'Relatórios de erros';

  @override
  String get crashAsk => 'Perguntar antes de enviar';

  @override
  String get crashAlways => 'Sempre enviar';

  @override
  String get crashNever => 'Nunca enviar';

  @override
  String crashReportSent(String id) {
    return 'Relatório enviado. Número: $id.';
  }

  @override
  String get crashReportFailed =>
      'Não foi possível enviar o relatório. Ele foi guardado: o app vai oferecê-lo de novo na próxima vez que abrir.';

  @override
  String get crashReportsBody =>
      'Se o Nearspan fechar por causa de um erro, o app oferece enviar um relatório na próxima vez que abrir. Nomes e endereços são retirados do registro.';

  @override
  String get crashReportView => 'Relatório de erro';

  @override
  String get dataTitle => 'Seus dados';

  @override
  String get dataBody =>
      'Uma cópia de tudo o que o Nearspan guarda neste dispositivo, em um arquivo JSON: rotas com seus links, assinaturas, conjuntos de regras, configurações e relatórios de falha. Excluir apaga tudo isso, como numa instalação nova.';

  @override
  String get dataExport => 'Salvar uma cópia';

  @override
  String get dataErase => 'Excluir meus dados';

  @override
  String get dataEraseTitle => 'Excluir seus dados?';

  @override
  String get dataEraseBody =>
      'A VPN é desligada, este dispositivo sai do relay e suas rotas, assinaturas, conjuntos de regras, pastas, redes confiáveis, configurações, registros e relatórios de falha são excluídos. Isso não pode ser desfeito. Se você puder precisar de uma cópia, salve-a antes.';

  @override
  String get dataEraseConfirm => 'Excluir';

  @override
  String dataSaved(String path) {
    return 'Cópia salva: $path';
  }

  @override
  String get dataSavedHere => 'Cópia salva';

  @override
  String dataSaveFailed(String reason) {
    return 'Não foi possível salvar o arquivo: $reason';
  }

  @override
  String get dataErased => 'Seus dados foram excluídos';

  @override
  String get devicesSort => 'Ordenar';

  @override
  String get devicesSortName => 'Por nome';

  @override
  String get devicesSortOnline => 'Online primeiro';

  @override
  String get devicesSortOs => 'Por sistema';

  @override
  String get filterOnline => 'Online';

  @override
  String get devicesFavorites => 'Favoritos';

  @override
  String get devicesAll => 'Todos os dispositivos';

  @override
  String get favoriteAdd => 'Adicionar aos favoritos';

  @override
  String get favoriteRemove => 'Remover dos favoritos';

  @override
  String get deviceActions => 'Ações do dispositivo';

  @override
  String get deviceEdit => 'Nome e nota';

  @override
  String deviceEditBody(String device) {
    return 'Seu nome e sua nota aparecem só neste dispositivo. Nome na rede: $device.';
  }

  @override
  String get deviceLabel => 'Seu nome para ele';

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
  String get deviceGroupNew => 'Novo grupo';

  @override
  String get deviceGroupExists => 'Já existe um grupo com este nome';

  @override
  String get deviceGroupsManage => 'Editar grupos';

  @override
  String get deviceGroupsCreate => 'Criar um grupo';

  @override
  String get deviceGroupsTitle => 'Grupos de dispositivos';

  @override
  String get deviceGroupsBody =>
      'Um grupo é uma etiqueta: um dispositivo pode estar em vários. Escolha um grupo acima da lista para ver só os dispositivos dele.';

  @override
  String get deviceGroupsEmpty =>
      'Ainda não há grupos. Um grupo é uma etiqueta: um dispositivo pode estar em vários, como Escritório e Servidores.';

  @override
  String get deviceGroupName => 'Nome do grupo';

  @override
  String get deviceGroupRename => 'Renomear grupo';

  @override
  String get deviceGroupDelete => 'Excluir grupo';

  @override
  String deviceGroupDeleted(String group) {
    return 'Grupo $group excluído';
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
  String get copyName => 'Copiar nome na rede';

  @override
  String get nameCopied => 'Nome copiado';

  @override
  String get addressCopied => 'Endereço copiado';

  @override
  String get deviceSelect => 'Selecionar';

  @override
  String get deviceUnselect => 'Desmarcar';

  @override
  String selectedCount(int count) {
    return 'Selecionados: $count';
  }

  @override
  String get selectAll => 'Selecionar tudo';

  @override
  String get selectionClear => 'Limpar seleção';

  @override
  String devicesMovedTo(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dispositivos movidos para $folder',
      one: '$count dispositivo movido para $folder',
    );
    return '$_temp0';
  }

  @override
  String devicesMovedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count dispositivos não estão mais em nenhuma pasta',
      one: '$count dispositivo não está mais em nenhuma pasta',
    );
    return '$_temp0';
  }

  @override
  String get devicesNoFilterMatch =>
      'Nenhum dispositivo corresponde a estes filtros';

  @override
  String get filtersReset => 'Limpar filtros';

  @override
  String get folderEmptyHint =>
      'Arraste um dispositivo para cá ou escolha “Mover para pasta” no menu dele';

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
  String get statePinnedDown => 'A rota fixada não responde';

  @override
  String statePinnedDownSub(String route) {
    return '$route está fixada, por isso nada passa pela VPN. Volte ao auto para usar outra rota.';
  }

  @override
  String get vpnStartFailed => 'A VPN não iniciou.';

  @override
  String get errCoreTimeout =>
      'O serviço Nearspan não respondeu a tempo. Tente novamente.';

  @override
  String get errCoreLost =>
      'A conexão com o serviço Nearspan foi perdida. Tente novamente.';

  @override
  String get errServerModeRequired =>
      'Esta chave é para servidores. Crie no painel do relay uma chave de conexão comum para este dispositivo.';

  @override
  String get errServerKeySpent =>
      'A chave de servidor expirou, foi revogada ou já se esgotou. Crie outra no painel do relay.';

  @override
  String get errMeshRulesExternal =>
      'Este relay ainda não aceita servidores: o painel dele não gerencia as regras de acesso da rede privada.';

  @override
  String get errServerNameShared =>
      'Outro usuário do relay tem o mesmo nome na rede privada. O administrador precisa renomear um deles.';

  @override
  String get errServerMode =>
      'O Nearspan funciona em modo servidor neste computador: a VPN e as rotas dela não são usadas aqui.';

  @override
  String get errMachineCopied =>
      'Este computador é uma cópia de outro. Adicione-o de novo ao relay com uma chave própria.';

  @override
  String get consentLater => 'Continuar e perguntar mais tarde';

  @override
  String get enrollWaiting =>
      'Conectando. Isso pode levar até um minuto e meio.';

  @override
  String get reasonNoConnection => 'sem conexão com o servidor';

  @override
  String reasonServerCode(String code) {
    return 'o servidor respondeu com o erro $code';
  }

  @override
  String get retry => 'Tentar de novo';

  @override
  String setSavedNoRoute(String error) {
    return 'O conjunto foi salvo, mas a rota dele não. $error';
  }

  @override
  String get appsReadFailed => 'Não foi possível ler a lista de apps.';

  @override
  String get activityFilterEmpty => 'Nenhuma conexão com este filtro.';

  @override
  String get activityShowAll => 'Mostrar todas';

  @override
  String activityNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count entradas novas',
      one: '$count entrada nova',
    );
    return '$_temp0';
  }

  @override
  String activityCut(int count) {
    return 'São mostradas as últimas $count entradas';
  }

  @override
  String activityAppsCut(int count) {
    return 'São mostrados os $count apps com mais tráfego';
  }

  @override
  String keyValidUntil(String time) {
    return 'Válida até $time';
  }

  @override
  String get keyExpired => 'Esta chave expirou. Feche a janela e crie outra.';

  @override
  String get ruleGroupGone => 'grupo removido';
}
