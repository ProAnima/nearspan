// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'Nearspan';

  @override
  String get navHome => 'Главная';

  @override
  String get navDevices => 'Устройства';

  @override
  String get navExceptions => 'Исключения';

  @override
  String get navActivity => 'Журнал';

  @override
  String get navSettings => 'Настройки';

  @override
  String get stateProtected => 'Защищено';

  @override
  String statePrimarySub(String route) {
    return 'Основной маршрут · $route';
  }

  @override
  String get stateReserve => 'Защищено · резерв';

  @override
  String stateReserveSub(String route, int minutes) {
    return '$route · основной недоступен $minutes мин — проверяем';
  }

  @override
  String get stateReconnecting => 'Переподключение…';

  @override
  String stateReconnectingSub(int attempt, int seconds) {
    return 'Попытка $attempt · следующая через $seconds с';
  }

  @override
  String get stateStarting => 'Подключаемся…';

  @override
  String get stateStartingSub => 'Проверяем маршруты';

  @override
  String get stateStartingNow => 'Запускаем VPN';

  @override
  String get statePinned => 'Защищено · вручную';

  @override
  String statePinnedSub(String route) {
    return 'Закреплён маршрут $route';
  }

  @override
  String get stateOff => 'Отключено';

  @override
  String get stateOffSub => 'Нажмите, чтобы подключиться';

  @override
  String get connect => 'Подключить';

  @override
  String get disconnect => 'Отключить';

  @override
  String get routesTitle => 'Маршруты';

  @override
  String get routesAuto => 'Авто · по приоритету';

  @override
  String get routesPinnedHint => 'Закреплён вручную';

  @override
  String get routeActive => 'активен';

  @override
  String get routeReady => 'готов';

  @override
  String get routeDown => 'недоступен';

  @override
  String get routeChecking => 'проверка';

  @override
  String get routeIdle => 'не используется';

  @override
  String get routePin => 'Закрепить';

  @override
  String get routeUnpin => 'Вернуть авто';

  @override
  String get routeSwitchHint => 'Переключиться на этот маршрут';

  @override
  String latencyMs(int ms) {
    return '$ms мс';
  }

  @override
  String get statVpn => 'Через VPN';

  @override
  String get statDirect => 'Напрямую';

  @override
  String get statMesh => 'Между устройствами';

  @override
  String get statWindow => 'за последние 24 часа';

  @override
  String get quickAddTitle => 'Пустить сайт или приложение напрямую';

  @override
  String get quickAddHint => 'Домен, ссылка, IP или приложение (.exe)';

  @override
  String get add => 'Добавить';

  @override
  String ruleAdded(String value, String action) {
    return 'Готово: $value → $action';
  }

  @override
  String get recentEvents => 'Последние события';

  @override
  String get openActivity => 'Открыть журнал';

  @override
  String get noEvents => 'Пока всё спокойно';

  @override
  String eventSwitched(String from, String to) {
    return 'Переключились: $from → $to';
  }

  @override
  String get eventAllDown => 'Ни один маршрут не отвечает — переподключаемся';

  @override
  String get eventRefresh => 'Обновляем настройки с сервера';

  @override
  String get eventNetwork => 'Сеть изменилась — проверяем маршруты заново';

  @override
  String get coreNotRunningTitle => 'Служба Nearspan не запущена';

  @override
  String get coreNotRunningBody =>
      'Интерфейс не видит ядро клиента. Запустите службу Nearspan и подождите несколько секунд.';

  @override
  String get coreNotAnsweringTitle => 'Служба Nearspan не отвечает';

  @override
  String get coreNotAnsweringBody =>
      'Служба запущена, но не сообщает своё состояние. То, что показано на экране, может быть устаревшим. Перезапустите службу Nearspan или компьютер.';

  @override
  String get stateResetNotice =>
      'Часть сохранённых данных была повреждена и не прочиталась. Nearspan запустился без неё; копия сохранена для поддержки. Проверьте настройки и маршруты.';

  @override
  String get exceptionsSubtitle =>
      'Что идёт напрямую, через VPN или блокируется. Остальное идёт через VPN';

  @override
  String get smartFieldLabel => 'Добавить исключение';

  @override
  String get smartFieldHint => 'Ссылка, домен, IP или программа (steam.exe)';

  @override
  String get detectedEmpty => 'Тип определится сам: сайт, IP или приложение';

  @override
  String detectedSite(String value) {
    return 'Сайт $value и все его поддомены';
  }

  @override
  String detectedIp(String value) {
    return 'IP-адрес или подсеть $value';
  }

  @override
  String detectedApp(String value) {
    return 'Приложение $value';
  }

  @override
  String get detectedNothing =>
      'Не похоже на сайт, IP или приложение. Примеры: youtube.com, 10.0.0.0/8, steam.exe';

  @override
  String get actionDirect => 'Напрямую';

  @override
  String get actionProxy => 'Через VPN';

  @override
  String get actionBlock => 'Блокировать';

  @override
  String get presetsTitle => 'Наборы';

  @override
  String get appBypassTitle => 'Приложения мимо VPN';

  @override
  String get appBypassBody =>
      'Некоторые приложения отказываются работать, когда видят VPN. Приложения, которые вы выберете здесь, получают обычную сеть и VPN не замечают.';

  @override
  String get appBypassPick => 'Выбрать приложения';

  @override
  String get appBypassSearch => 'Поиск приложения';

  @override
  String presetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count записи',
      many: '$count записей',
      few: '$count записи',
      one: '$count запись',
    );
    return '$_temp0';
  }

  @override
  String get setsEmpty =>
      'Набор — это список сайтов, адресов и приложений с одним действием: напрямую, через VPN или блокировать. Наборов пока нет: создайте свой или импортируйте файлы наборов.';

  @override
  String get setNew => 'Новый набор';

  @override
  String get setImport => 'Импорт';

  @override
  String get setExport => 'Экспорт';

  @override
  String get fileTypeAll => 'Все файлы';

  @override
  String get setFromRelay => 'От релея';

  @override
  String get setMine => 'Мой набор';

  @override
  String get setCopy => 'Скопировать в мои наборы';

  @override
  String get setEditTitle => 'Изменить набор';

  @override
  String get setDelete => 'Удалить набор';

  @override
  String setDeleteTitle(String name) {
    return 'Удалить набор $name?';
  }

  @override
  String get setDeleteBody =>
      'Его сайты и адреса пойдут обычным маршрутом. Отменить это нельзя. Чтобы сохранить копию, сначала нажмите «Экспорт».';

  @override
  String get delete => 'Удалить';

  @override
  String get setName => 'Название';

  @override
  String get setAction => 'Действие';

  @override
  String get setEntries => 'Сайты, адреса и приложения';

  @override
  String get setEntriesHint => 'Один домен, IP-адрес или приложение в строке';

  @override
  String setCount(int count) {
    return 'Записей: $count';
  }

  @override
  String setBadLines(String lines) {
    return 'Не домен, не IP-адрес и не приложение, строки: $lines';
  }

  @override
  String get setNameRequired => 'Введите название';

  @override
  String setNameTooLong(int max) {
    return 'Не больше $max символов';
  }

  @override
  String get setEmptyEntries =>
      'Добавьте хотя бы один домен, IP-адрес или приложение';

  @override
  String setTooMany(int max) {
    return 'В наборе может быть не больше $max записей';
  }

  @override
  String errSetLimit(int max) {
    return 'Наборов уже столько, сколько можно: $max';
  }

  @override
  String errSetTotal(int max) {
    return 'Во всех наборах вместе может быть не больше $max записей';
  }

  @override
  String errSetEntry(String entry) {
    return 'Не домен, не IP-адрес и не приложение: $entry';
  }

  @override
  String get errSetNotFound => 'Этого набора больше нет';

  @override
  String get errSetRelayGone => 'На релее больше нет этого набора';

  @override
  String get errSetSchema => 'Это не файл набора Nearspan';

  @override
  String get errSetId => 'В файле неверный идентификатор набора';

  @override
  String get errSetDuplicate => 'Тот же набор есть в другом файле';

  @override
  String get errSetAction => 'Неизвестное действие';

  @override
  String get errSetName => 'Название должно быть от 1 до 80 символов';

  @override
  String get errSetFileTooLarge => 'Файл больше 2 МБ';

  @override
  String get errSetFileUnreadable => 'Файл не читается';

  @override
  String get errSetFileJson => 'Файл повреждён или это не набор';

  @override
  String get setImportConfirmTitle => 'Заменить наборы?';

  @override
  String get setImportConfirmBody =>
      'Эти наборы уже есть на устройстве. Файлы заменят их:';

  @override
  String get setImportReplace => 'Заменить наборы';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return 'Добавлено: $added. Обновлено: $updated. Пропущено: $skipped.';
  }

  @override
  String get setImportNone => 'Файлов наборов не нашлось';

  @override
  String setExportDone(int count) {
    return 'Сохранено файлов: $count';
  }

  @override
  String setCopied(String name) {
    return 'Скопировано в ваши наборы: $name';
  }

  @override
  String get routeSetBody => 'Сайты этого набора идут через этот маршрут.';

  @override
  String get yourRules => 'Ваши правила';

  @override
  String get noRules => 'Своих правил пока нет';

  @override
  String removeRule(String value) {
    return 'Удалить правило $value';
  }

  @override
  String get kindSite => 'Сайт';

  @override
  String get kindIp => 'IP';

  @override
  String get kindApp => 'Приложение';

  @override
  String get activitySubtitle =>
      'Какое приложение куда ходит, каким путём и почему';

  @override
  String get live => 'В реальном времени';

  @override
  String get filterAll => 'Все';

  @override
  String get viewConnections => 'Соединения';

  @override
  String get viewApps => 'По приложениям';

  @override
  String get pathDirect => 'Напрямую';

  @override
  String get pathMesh => 'Между устройствами';

  @override
  String pathVpn(String route) {
    return 'VPN · $route';
  }

  @override
  String get whyDefault =>
      'Правило по умолчанию: всё, что не в исключениях, идёт через VPN';

  @override
  String whyRule(String rule) {
    return 'Сработало правило: $rule';
  }

  @override
  String get inProgress => 'идёт';

  @override
  String get unknownApp => 'Система';

  @override
  String get noConnections => 'Соединений пока нет';

  @override
  String sendDirect(String dest) {
    return 'Пускать $dest напрямую';
  }

  @override
  String sendVpn(String dest) {
    return 'Пускать $dest через VPN';
  }

  @override
  String get privacyNote =>
      'Журнал хранится только на этом устройстве, 24 часа.';

  @override
  String get devicesSubtitle => 'Ваша частная сеть';

  @override
  String thisDevice(String name) {
    return 'Этот компьютер · $name';
  }

  @override
  String get allowRdp => 'Разрешить подключаться к этому ПК';

  @override
  String get allowRdpBody =>
      'По RDP, только с ваших устройств. Порт закрыт для интернета и локальной сети.';

  @override
  String get settingsLanguage => 'Язык';

  @override
  String get languageSystem => 'Как в системе';

  @override
  String get settingsAppearance => 'Внешний вид';

  @override
  String get themeModeLabel => 'Тема';

  @override
  String get themeSystem => 'Как в системе';

  @override
  String get themeDark => 'Тёмная';

  @override
  String get themeLight => 'Светлая';

  @override
  String get paletteLabel => 'Палитра';

  @override
  String get killSwitch => 'Kill switch';

  @override
  String get killSwitchBody =>
      'Если все маршруты недоступны, интернет закрывается, пока VPN не вернётся. Локальная сеть и RDP работают. Если выключить — на это время трафик идёт напрямую, без защиты.';

  @override
  String version(String version) {
    return 'Версия $version';
  }

  @override
  String get welcomeTitle => 'Добро пожаловать';

  @override
  String get welcomeBody =>
      'Выберите язык. Сменить его можно в любой момент в настройках.';

  @override
  String get next => 'Дальше';

  @override
  String get back => 'Назад';

  @override
  String get enrollTitle => 'Добавьте это устройство в релей';

  @override
  String get enrollBody =>
      'Введите адрес сервера релея и ключ подключения. Их выдаёт панель релея или любое ваше устройство с Nearspan: «Устройства → Добавить устройство». Ссылка с ними заполнит оба поля сразу.';

  @override
  String get enrollButton => 'Добавить в релей';

  @override
  String get doneTitle => 'Всё готово';

  @override
  String get doneBody =>
      'Устройство добавлено. Маршруты настроены автоматически.';

  @override
  String get startUsing => 'Подключиться';

  @override
  String unitB(String n) {
    return '$n Б';
  }

  @override
  String unitKB(String n) {
    return '$n КБ';
  }

  @override
  String unitMB(String n) {
    return '$n МБ';
  }

  @override
  String unitGB(String n) {
    return '$n ГБ';
  }

  @override
  String devicesCount(int online, int total) {
    return '$online из $total в сети';
  }

  @override
  String get meshStopped =>
      'Частная сеть выключена: устройства не видят этот ПК.';

  @override
  String get deviceOnline => 'в сети';

  @override
  String get deviceOffline => 'не в сети';

  @override
  String get deviceThis => 'этот ПК';

  @override
  String pathDirectMs(int ms) {
    return 'Напрямую · $ms мс';
  }

  @override
  String pathRelayMs(String relay, int ms) {
    return '$ms мс · через релей ($relay)';
  }

  @override
  String pathFailed(String error) {
    return 'Нет связи: $error';
  }

  @override
  String get checkPath => 'Проверить связь';

  @override
  String get connectRdp => 'Подключиться';

  @override
  String get rdpOn => 'Включено · порт открыт только для ваших устройств';

  @override
  String rdpPeerSignIn(String user) {
    return 'Вход: $user и пароль этой учётной записи Windows (PIN не подойдёт)';
  }

  @override
  String get rdpPeerSignInUnknown =>
      'Вход: учётная запись Windows того компьютера и её пароль (PIN не подойдёт)';

  @override
  String get rdpPeerNotReady =>
      'Этот ПК не принимает подключения. На нём: Nearspan → «Устройства» → «Разрешить подключаться к этому ПК».';

  @override
  String rdpPeerNoPassword(String user) {
    return 'У учётной записи $user нет пароля: Windows не пустит с ней удалённо. Задайте пароль на том компьютере.';
  }

  @override
  String get rdpNoPassword =>
      'У вашей учётной записи Windows нет пароля: войти с ней удалённо нельзя. Задайте пароль в параметрах Windows.';

  @override
  String get rdpOff => 'Выключено · к этому ПК нельзя подключиться';

  @override
  String rdpUnsupported(String edition) {
    return 'Windows $edition не принимает входящие подключения RDP. С этого ПК можно подключаться к другим.';
  }

  @override
  String get rdpBuiltinOpen =>
      'Встроенные правила Windows пускают RDP с любого адреса, а не только с ваших устройств.';

  @override
  String get rdpCloseBuiltin => 'Пускать только мои устройства';

  @override
  String get rdpSignInHint =>
      'Входите под своей учётной записью Windows с паролем: вход по PIN для RDP не подходит.';

  @override
  String get enrollCodeLabel => 'Ключ подключения';

  @override
  String get enrollServerLabel => 'Адрес сервера';

  @override
  String get enrollServerRequired => 'Введите адрес сервера';

  @override
  String get enrollKeyRequired => 'Введите ключ подключения';

  @override
  String get errInvalidCode =>
      'Ключ подключения не подошёл или истёк — попросите новый';

  @override
  String errKeyNotOnServer(String server) {
    return 'Ключ подключения не подошёл к $server: он неверный, истёк или выдан другим сервером. Проверьте адрес и ключ или попросите новый ключ.';
  }

  @override
  String errServerUnreachable(String server) {
    return 'Не удаётся связаться с $server. Проверьте адрес и интернет и попробуйте ещё раз.';
  }

  @override
  String get errInvalidServer =>
      'Это не адрес сервера. Введите домен или IP-адрес, например relay.example.com.';

  @override
  String get errInvalidLink =>
      'В ссылке неверный адрес. Скопируйте ссылку ещё раз или введите адрес сервера и ключ.';

  @override
  String get linkEnrolledTitle => 'Это устройство уже добавлено';

  @override
  String linkEnrolledBody(String server) {
    return 'Оно подключено к релею $server, поэтому ссылка не использована и ничего не изменилось. Чтобы перенести устройство на другой релей, сначала нажмите «Отключить релей» в настройках, затем откройте ссылку снова.';
  }

  @override
  String get linkUnreadable =>
      'Эта ссылка не подходит для подключения. Скопируйте ссылку в панели релея ещё раз или введите адрес сервера и ключ.';

  @override
  String get errRateLimited => 'Слишком много попыток — подождите 15 минут';

  @override
  String get errInactive => 'Аккаунт неактивен — обратитесь к администратору';

  @override
  String get errDeviceLimit =>
      'Достигнут предел устройств — отзовите старое в панели';

  @override
  String get errPanelUnavailable =>
      'Сервер недоступен — проверьте интернет и попробуйте ещё раз';

  @override
  String get errRevoked =>
      'Это устройство отозвано. Введите новый ключ подключения, чтобы подключить его снова.';

  @override
  String errGeneric(String error) {
    return 'Не получилось: $error';
  }

  @override
  String get addDevice => 'Добавить устройство';

  @override
  String get addDeviceTitle => 'Ключ подключения для нового устройства';

  @override
  String get addDeviceBody =>
      'Установите Nearspan на новом устройстве и введите адрес сервера и этот ключ или вставьте туда ссылку. Ключ одноразовый и действует 10 минут.';

  @override
  String get copyServer => 'Скопировать адрес сервера';

  @override
  String get copyKey => 'Скопировать ключ';

  @override
  String get close => 'Закрыть';

  @override
  String get dialogUnsavedTitle => 'Закрыть без сохранения?';

  @override
  String get dialogUnsavedBody => 'То, что вы ввели в этом окне, пропадёт.';

  @override
  String get dialogUnsavedKeep => 'Продолжить ввод';

  @override
  String get dialogUnsavedDiscard => 'Закрыть без сохранения';

  @override
  String get refreshConfig => 'Обновить настройки с сервера';

  @override
  String get configUpdated => 'Настройки обновлены';

  @override
  String get configUnchanged => 'Настройки уже актуальные';

  @override
  String get enterNewCode => 'Ввести новый ключ подключения';

  @override
  String deviceIdentity(String id, String server) {
    return 'Устройство $id · $server';
  }

  @override
  String get stateRetrying => 'Нет связи';

  @override
  String stateRetryingSub(int seconds) {
    return 'Повтор через $seconds с';
  }

  @override
  String get autoConnect => 'Подключаться автоматически';

  @override
  String get autoConnectBody =>
      'При включении компьютера и после сбоев Nearspan подключится автоматически';

  @override
  String get launchAtLogin => 'Запускать в трее при входе в систему';

  @override
  String get launchAtLoginBody =>
      'Nearspan запустится свёрнутым в значок в трее, когда вы входите в систему.';

  @override
  String get customRoutesTitle => 'Свои маршруты';

  @override
  String get customRoutesBody =>
      'Если маршруты релея недоступны (например, при «белых списках»), Nearspan перейдёт на ваши. Вставьте ссылку, ключ, конфиг или адрес подписки.';

  @override
  String get customRoutesHint => 'vless://… или https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return 'Добавлено маршрутов: $count';
  }

  @override
  String get customRoutesEmpty =>
      'Своих маршрутов нет — используются только маршруты релея';

  @override
  String get routeCustomBadge => 'свой';

  @override
  String get subscriptionsTitle => 'Подписки';

  @override
  String subscriptionInfo(int count, String time) {
    return 'Маршрутов: $count · обновлено $time';
  }

  @override
  String subscriptionError(String error) {
    return 'Не удалось обновить: $error';
  }

  @override
  String get refreshSubscriptions => 'Обновить подписки';

  @override
  String get remove => 'Удалить';

  @override
  String detectedMany(int count) {
    return 'Распознано: $count';
  }

  @override
  String detectedSkipped(int count) {
    return 'не распознано: $count';
  }

  @override
  String rulesAdded(int count, String action) {
    return 'Готово: $count → $action';
  }

  @override
  String get smartFieldBulkHint =>
      'Можно вставить сразу список — через запятую, пробел или с новой строки';

  @override
  String get rdpSetup => 'Настроить удалённый доступ';

  @override
  String get rdpSetupBody =>
      'Одной кнопкой: включит удалённый рабочий стол и NLA, запустит службу, откроет брандмауэр только для ваших устройств и разрешит вход вашей учётной записи.';

  @override
  String get rdpRepair => 'Исправить настройку';

  @override
  String get rdpTurnOff => 'Отключить доступ';

  @override
  String get rdpDone =>
      'Готово — к этому ПК можно подключаться с ваших устройств';

  @override
  String get rdpCheckEnabled => 'Удалённый рабочий стол включён';

  @override
  String get rdpCheckNla => 'NLA включена';

  @override
  String get rdpCheckService => 'Служба удалённых рабочих столов запущена';

  @override
  String get rdpCheckFirewall => 'Брандмауэр: RDP только с ваших устройств';

  @override
  String get rdpCheckPing => 'Брандмауэр: ping с ваших устройств';

  @override
  String rdpCheckUser(String user) {
    return 'Учётной записи $user разрешён вход';
  }

  @override
  String get rdpCheckListening => 'Порт 3389 принимает подключения';

  @override
  String get errNeedsAdmin =>
      'Нужны права администратора. Переустановите Nearspan — служба выполнит настройку сама.';

  @override
  String get meshAlways => 'Частная сеть всегда включена';

  @override
  String get meshAlwaysBody =>
      'Устройства могут подключаться к этому ПК, даже когда VPN выключен';

  @override
  String get stateOffMeshSub =>
      'VPN выключен · частная сеть работает, RDP доступен';

  @override
  String stateRetryingMeshSub(int seconds) {
    return 'Повтор через $seconds с · RDP доступен';
  }

  @override
  String get settingsConnection => 'Подключение';

  @override
  String get settingsDevice => 'Это устройство';

  @override
  String get meshNeedsLogin =>
      'Это устройство вышло из частной сети: введите новый ключ подключения.';

  @override
  String get backToApp => 'Вернуться в приложение';

  @override
  String get errVpnPermission =>
      'Без разрешения на VPN Android не даст подключиться. Нажмите «Подключить» ещё раз и разрешите.';

  @override
  String rdpPhoneTitle(String name) {
    return 'Подключение к $name';
  }

  @override
  String get rdpPhoneSteps =>
      'Адрес скопируется. В Windows App нажмите «+» → «Добавить ПК», вставьте адрес и войдите под учётной записью Windows с паролем (PIN не подходит). Это нужно один раз, дальше ПК будет в списке.';

  @override
  String get rdpPhoneOpen => 'Скопировать адрес и открыть Windows App';

  @override
  String get diagnostics => 'Диагностика';

  @override
  String get diagnosticsBody =>
      'Журнал ядра для разбора проблем. В нём адреса и маршруты, но нет паролей и ключей.';

  @override
  String get showLog => 'Показать журнал';

  @override
  String get copyLog => 'Скопировать журнал';

  @override
  String get copied => 'Скопировано';

  @override
  String get agentsTitle => 'ИИ-агенты';

  @override
  String get agentsBody =>
      'Агенты видят состояние VPN, маршруты, журнал соединений, устройства и исключения, а с разрешением закрепляют маршруты и управляют исключениями и наборами правил. Агент, который запускает программы на этом компьютере, может обратиться к ядру напрямую, поэтому подключайте только тех, кому доверяете.';

  @override
  String get agentsDesktopHint =>
      'Settings → Developer → Edit Config: вставьте это и перезапустите приложение.';

  @override
  String get agentsCodeHint => 'Выполните это в PowerShell.';

  @override
  String get agentsCopy => 'Скопировать';

  @override
  String stateBlockingSub(int seconds) {
    return 'До подключения VPN · повтор через $seconds с';
  }

  @override
  String get stateHeldSub => 'Нажмите «Отключить», чтобы открыть его';

  @override
  String killSwitchFailed(String error) {
    return 'Kill switch не включился: $error';
  }

  @override
  String get trayOpen => 'Открыть Nearspan';

  @override
  String get trayQuit => 'Закрыть окно и значок (VPN продолжит работать)';

  @override
  String stateFailOpenSub(int seconds) {
    return 'Трафик идёт напрямую (kill switch выключен) · проверка через $seconds с';
  }

  @override
  String get stateStuck => 'VPN не запускается';

  @override
  String get stateStuckSub => 'Сетевой адаптер занят, нужна перезагрузка';

  @override
  String get adapterStuckTitle => 'Поможет перезагрузка';

  @override
  String get adapterStuckBody =>
      'Система не освобождает сетевой адаптер прошлого подключения, поэтому VPN не запускается.';

  @override
  String get adapterStuckHeld =>
      'До перезагрузки защита от утечек держит интернет закрытым.';

  @override
  String get notRecoveringTitle => 'VPN не восстановился сам';

  @override
  String get notRecoveringBody =>
      'Сервер отвечает, но через VPN ничего не проходит. Новое подключение не помогло. Попробуйте перезагрузить компьютер.';

  @override
  String get updateRestartTitle =>
      'Перезагрузите компьютер, чтобы закончить обновление';

  @override
  String get updateRestartBody =>
      'Прежняя версия Nearspan не завершилась. Новая запустится после перезагрузки, а до неё VPN и частная сеть выключены.';

  @override
  String get restartComputer => 'Перезагрузить';

  @override
  String get openWithoutVpn => 'Открыть интернет без VPN';

  @override
  String get restartConfirmTitle => 'Перезагрузить компьютер?';

  @override
  String get restartConfirmBody =>
      'Сначала сохраните работу в открытых программах: они закроются.';

  @override
  String get restartFailed =>
      'Перезагрузка не началась. Перезагрузите компьютер через меню «Пуск».';

  @override
  String get stateNoDns => 'Сайты не открываются';

  @override
  String stateNoDnsSub(String route) {
    return '$route отвечает, но имена сайтов не находятся';
  }

  @override
  String get updatesTitle => 'Обновления';

  @override
  String get updateChecking => 'Проверка обновлений…';

  @override
  String updateDownloading(String version, int percent) {
    return 'Загрузка версии $version · $percent%';
  }

  @override
  String updateReady(String version) {
    return 'Доступна версия $version';
  }

  @override
  String updateInstalling(String version) {
    return 'Устанавливаю $version — приложение перезапустится';
  }

  @override
  String updateFailed(String error) {
    return 'Не удалось обновиться: $error';
  }

  @override
  String get updateOffline =>
      'Не удалось связаться с сервером обновлений. Nearspan попробует ещё раз позже.';

  @override
  String get updateUpToDate => 'Установлена последняя версия';

  @override
  String get updateDevBuild => 'Сборка для разработки: обновления выключены';

  @override
  String get updateCheck => 'Проверить';

  @override
  String get updateInstall => 'Установить';

  @override
  String updateInstallVersion(String version) {
    return 'Установить обновление $version';
  }

  @override
  String get updateBeta => 'Бета-версии';

  @override
  String get updateBetaBody =>
      'Получать новые версии раньше, до общего выпуска';

  @override
  String get shareStats => 'Отправлять статистику использования';

  @override
  String get shareStatsBody =>
      'Версия, система, запуски и длительность сеансов. Без файлов, имён и адресов.';

  @override
  String get installIdLabel => 'Номер установки';

  @override
  String get installIdHint =>
      'По нему студия найдёт данные этой установки, если вы попросите их удалить.';

  @override
  String get installIdOld => 'Прежний номер установки';

  @override
  String installIdOldHint(String email) {
    return 'Чтобы студия удалила уже отправленное, пришлите этот номер на $email. Позже он здесь не появится.';
  }

  @override
  String get installIdCopied => 'Номер скопирован';

  @override
  String get serverReports => 'Сообщать серверу о работе подключения';

  @override
  String get serverReportsBody =>
      'Раз в 15 минут устройство сообщает серверу Relay, какие маршруты отвечают и как быстро. Адреса сайтов, объём трафика и адреса ваших собственных маршрутов не передаются.';

  @override
  String get consentTitle => 'Помочь улучшить Nearspan?';

  @override
  String get consentBody =>
      'Nearspan может отправлять в студию обезличенную статистику: версию, систему, запуски и длительность сеансов. Файлы, имена и адреса не отправляются. Решение можно изменить в Настройках → Конфиденциальность.';

  @override
  String get consentUpdates =>
      'Проверка обновлений работает отдельно и передаёт версию, систему и случайный номер установки.';

  @override
  String get consentYes => 'Отправлять статистику';

  @override
  String get consentNo => 'Не отправлять';

  @override
  String get settingsPrivacy => 'Конфиденциальность';

  @override
  String get errInstallPermission =>
      'Разрешите Nearspan устанавливать приложения (экран уже открыт), затем нажмите «Установить» ещё раз';

  @override
  String get save => 'Сохранить';

  @override
  String get routesDragHint => 'Перетащите номер, чтобы изменить приоритет';

  @override
  String routesDownGroup(int count) {
    return 'Не отвечают ($count) — вернутся на своё место, как только оживут';
  }

  @override
  String routesShowAll(int count) {
    return 'Показать все маршруты ($count)';
  }

  @override
  String get routesShowFewer => 'Свернуть';

  @override
  String get networkTitle => 'Частная сеть';

  @override
  String get networkBody =>
      'Устройства одной сети видят друг друга: RDP работает без проброса портов и даже с выключенным VPN.';

  @override
  String get networkRelay => 'Nearspan Relay';

  @override
  String get networkHeadscale => 'Свой Headscale';

  @override
  String get networkTailscale => 'Tailscale';

  @override
  String get networkNone => 'Без частной сети';

  @override
  String get networkRelayBody =>
      'Сеть вашего релея: в неё попадают все устройства, подключённые по ключу подключения, с папками из панели.';

  @override
  String get networkHeadscaleBody =>
      'Ваш сервер Headscale: укажите его адрес и ключ (preauth key) для этого устройства.';

  @override
  String get networkTailscaleBody =>
      'Официальный Tailscale: после «Присоединиться» войдите в свой аккаунт в браузере.';

  @override
  String get networkNoneBody =>
      'Только VPN: другие устройства не смогут подключиться к этому по RDP.';

  @override
  String get headscaleUrl => 'Адрес Headscale';

  @override
  String get headscaleKey => 'Ключ устройства (preauth key)';

  @override
  String get headscaleKeyHint =>
      'На сервере: headscale preauthkeys create --user <имя>';

  @override
  String get networkJoin => 'Присоединиться';

  @override
  String get networkJoined => 'Подключено';

  @override
  String get tailscaleSignIn => 'Войти в Tailscale';

  @override
  String get tailscaleSignInBody =>
      'Войдите в браузере — устройство появится в сети';

  @override
  String networkOnline(String name) {
    return 'Сеть $name работает';
  }

  @override
  String get networkUnnamed => 'Частная сеть работает';

  @override
  String get networkConnecting => 'Подключение к сети…';

  @override
  String get meshNeedsSignIn =>
      'Сеть просит войти заново или ввести новый ключ.';

  @override
  String get devicesSearch => 'Поиск устройств';

  @override
  String get foldersRelay => 'Папки релея';

  @override
  String get foldersLocal => 'Свои папки';

  @override
  String get folderNew => 'Новая папка';

  @override
  String get folderName => 'Название папки';

  @override
  String get folderRename => 'Переименовать';

  @override
  String get folderDelete => 'Удалить папку';

  @override
  String get folderNone => 'Без папки';

  @override
  String get moveToFolder => 'Переместить в папку';

  @override
  String get relayNotConnected =>
      'Nearspan Relay не подключён: VPN работает через ваши серверы.';

  @override
  String get relayConnect => 'Подключиться к релею';

  @override
  String get chooseTitle => 'Как подключаться?';

  @override
  String get chooseBody =>
      'Начните с любого способа — остальные добавите потом в настройках.';

  @override
  String get chooseRelay => 'Сервер Nearspan Relay';

  @override
  String get chooseRelayBody =>
      'VPN, исключения и частная сеть из панели — по адресу сервера и одноразовому ключу подключения';

  @override
  String get chooseServer => 'Свой сервер';

  @override
  String get chooseServerBody =>
      'Ссылка или ключ: VLESS, Hysteria, Trojan, VMess, TUIC, WireGuard, AmneziaWG';

  @override
  String get chooseNetwork => 'Только частная сеть';

  @override
  String get chooseNetworkBody =>
      'Свой Headscale или Tailscale: RDP между устройствами без VPN';

  @override
  String get serverTitle => 'Добавьте сервер';

  @override
  String get serverBody =>
      'Вставьте ссылку (vless://, hy2://, trojan://, vmess://, tuic://, ss://…), ключ Amnezia (vpn://), конфиг WireGuard или AmneziaWG, конфиг sing-box, Hiddify, Xray или Clash, или адрес подписки.';

  @override
  String get serverField => 'Ссылка, ключ или конфиг';

  @override
  String get serverAdd => 'Добавить';

  @override
  String get serverNothingFound =>
      'В этом тексте нет сервера, который можно использовать.';

  @override
  String get errNoRoutes =>
      'Сначала добавьте сервер: релей по ключу подключения или свою ссылку.';

  @override
  String get noRoutesHint =>
      'Чтобы включить VPN, добавьте сервер: свою ссылку или релей по ключу подключения.';

  @override
  String get addServer => 'Добавить сервер';

  @override
  String get routesEmpty =>
      'Пока нет ни одного маршрута. Добавьте свой сервер или подключите Nearspan Relay по ключу подключения.';

  @override
  String get leaveRelay => 'Отключить релей';

  @override
  String get leaveRelayTitle => 'Отключить Nearspan Relay?';

  @override
  String get leaveRelayBody =>
      'Маршруты, наборы правил и частная сеть релея пропадут с этого устройства. Ваши серверы и своя частная сеть останутся. Вернуться можно по новому ключу подключения.';

  @override
  String get workWithoutRelay => 'Работать без релея';

  @override
  String get networkTurnOff => 'Выключить частную сеть';

  @override
  String get networkIsOff => 'Частная сеть выключена';

  @override
  String get signInPage => 'Открыть страницу входа';

  @override
  String get errRoutesUnrecognized =>
      'Не нашлось ни одного маршрута. Подойдут ссылки (vless://, vmess://, trojan://, hy2://, ss://, tuic://…), конфиг sing-box, Hiddify, Xray или Clash, конфиг WireGuard или AmneziaWG, адрес подписки и прокси: socks5://, http://, https:// или строка вида хост:порт:логин:пароль.';

  @override
  String errRouteInvalid(String detail) {
    return 'Маршрут распознан, но использовать его нельзя: $detail';
  }

  @override
  String get errRoutesLimit =>
      'Своих маршрутов может быть не больше 32. Удалите лишние и попробуйте снова.';

  @override
  String get share => 'Поделиться';

  @override
  String get shareRouteTitle => 'Поделиться маршрутом';

  @override
  String get shareSubscriptionTitle => 'Поделиться подпиской';

  @override
  String get shareSecretWarning =>
      'В ссылке — ключ доступа к серверу. Любой, кто её получит, сможет пользоваться сервером за ваш счёт. Отправляйте только тем, кому доверяете.';

  @override
  String get shareQrHint =>
      'Отсканируйте код приложением на другом устройстве или скопируйте ссылку и вставьте её там.';

  @override
  String get shareQrTooLong =>
      'Ссылка слишком длинная для QR-кода — скопируйте её.';

  @override
  String get shareQrLabel => 'QR-код со ссылкой';

  @override
  String get shareCopy => 'Скопировать ссылку';

  @override
  String get routeBroken => 'с ошибкой';

  @override
  String get routeServicesBadge => 'только для выбранных сервисов';

  @override
  String get routeViaVpn => 'через VPN';

  @override
  String get routeDirectly => 'напрямую';

  @override
  String get routeUse => 'Для чего маршрут';

  @override
  String get routeServicesOnly => 'Только для выбранных сервисов';

  @override
  String get routeServicesOnlyBody =>
      'Маршрут не участвует в общем переключении: через него идёт только то, что вы ему назначили. Так купленный прокси не начнёт тратиться на весь трафик.';

  @override
  String get routeThroughVpn => 'Подключаться к нему через VPN';

  @override
  String get routeThroughVpnBody =>
      'Соединение с прокси идёт внутри VPN: провайдер не видит ни сам прокси, ни пароль от него и не может его заблокировать. Выключите, если прокси принимает только ваш домашний адрес.';

  @override
  String get routeThroughVpnLocal =>
      'Прокси на этом устройстве или в локальной сети: соединение с ним всегда прямое.';

  @override
  String get exitCheck => 'Проверить, какой адрес видят сайты';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'Сайты видят адрес $ip ($country), ответ за $ms мс';
  }

  @override
  String get exitVpnOff => 'Включите VPN, чтобы проверить адрес.';

  @override
  String get exitFailed =>
      'Маршрут не отвечает. Проверьте адрес, логин и пароль.';

  @override
  String get proxyAddedForServices =>
      'Прокси добавлен как выход для выбранных сервисов. Нажмите на значок настройки рядом с ним, чтобы выбрать сервисы.';

  @override
  String get errLastRoute =>
      'Это единственный маршрут для подключения: его нельзя оставить только для выбранных сервисов.';

  @override
  String get errBusy => 'Подождите: предыдущее действие ещё не закончилось.';

  @override
  String get ruleRouteAuto => 'Маршрут VPN (авто)';

  @override
  String get ruleRouteLabel => 'Через какой маршрут';

  @override
  String ruleVia(String route) {
    return 'через $route';
  }

  @override
  String get tourWelcomeTitle => 'Добро пожаловать в Nearspan';

  @override
  String get tourWelcomeBody =>
      'Nearspan объединяет ваши компьютеры и телефоны в частную сеть и пускает интернет через ваш сервер. Пара минут, и вы будете знать, где что.';

  @override
  String get tourStart => 'Начать';

  @override
  String get tourSkip => 'Пропустить';

  @override
  String get tourDone => 'Готово';

  @override
  String get tourConnectTitle => 'Подключение';

  @override
  String get tourConnectBody =>
      'Одна кнопка включает и выключает защиту. Кольцо вокруг неё и строка под ней говорят, что происходит.';

  @override
  String get tourSettingsTitle => 'Настройки';

  @override
  String get tourSettingsBody => 'Всё, что меняется редко.';

  @override
  String get tourConnectPoints =>
      'зелёное кольцо: защищено, трафик идёт основным маршрутом\nжёлтое: основной не отвечает, работает запасной\nголубое с бегущей дугой: идёт подключение';

  @override
  String get tourRoutesBody =>
      'До сервера ведут несколько путей. Nearspan проверяет их и сам переходит на следующий, если текущий перестал отвечать.';

  @override
  String get tourRoutesPoints =>
      'нажмите на маршрут, чтобы переключиться на него; «Вернуть авто» — в его меню\nперетащите номер, чтобы поменять порядок\nсвои прокси и подписки добавляются в настройках';

  @override
  String get tourDevicesBody =>
      'Ваши компьютеры и телефоны в одной частной сети, где бы они ни были.';

  @override
  String get tourDevicesPoints =>
      'у каждого свой адрес и путь: напрямую или через сервер\nудалённый рабочий стол Windows в один клик\nпапки и поиск, когда устройств много';

  @override
  String get tourExceptionsBody =>
      'Здесь решается, что идёт напрямую или блокируется. Всё остальное — через VPN.';

  @override
  String get tourExceptionsPoints =>
      'вставьте сайт, IP или приложение, тип определится сам\nтри действия: напрямую, через VPN или блокировать\nнаборы правил, свои и от релея, включаются одним переключателем';

  @override
  String get tourActivityBody =>
      'Нажмите на запись — увидите, почему она пошла этим путём, и сможете пустить её иначе. Записи хранятся сутки и только на этом устройстве.';

  @override
  String get tourSettingsPoints =>
      'язык, тема и палитра оформления\nсвои маршруты по ссылке или подписке; поделиться ими можно QR-кодом\nобновления, частная сеть и это знакомство заново';

  @override
  String get tourDoneTitle => 'Можно начинать';

  @override
  String get tourDoneBody => 'Нажмите эту кнопку, чтобы включить VPN.';

  @override
  String get tourDoneBodyNoRoutes =>
      'Чтобы включить VPN, добавьте сервер в настройках.';

  @override
  String get tourDoneAndroid =>
      'При первом включении Android спросит разрешение на VPN, а Nearspan — про уведомление.';

  @override
  String get tourAgainTitle => 'Знакомство с приложением';

  @override
  String get tourAgainBody =>
      'Показ всех разделов: подключение, маршруты, устройства, исключения, журнал и настройки. Занимает пару минут.';

  @override
  String get tourAgain => 'Пройти знакомство снова';

  @override
  String get aboutTitle => 'О программе';

  @override
  String get aboutFree =>
      'Свободная программа: её можно изучать, менять и распространять на условиях GNU GPL версии 3 или новее. Гарантий нет.';

  @override
  String get aboutSite => 'Сайт продукта';

  @override
  String get aboutWhatsNew => 'Что нового';

  @override
  String get aboutSource => 'Исходный код';

  @override
  String get aboutLicence => 'Лицензия';

  @override
  String get licenceCopy => 'Скопировать текст';

  @override
  String get aboutLicences => 'Лицензии третьих сторон';

  @override
  String get aboutCopy => 'Скопировать сведения';

  @override
  String get licencesCore => 'Сетевое ядро';

  @override
  String get licencesApp => 'Приложение';

  @override
  String get licencesVendored => 'копия в составе Nearspan, с нашими правками';

  @override
  String get proxyAdd => 'Добавить прокси';

  @override
  String get proxyEdit => 'Изменить прокси';

  @override
  String get proxyType => 'Тип';

  @override
  String get proxyAddress => 'Адрес';

  @override
  String get proxyAddressHint =>
      'Сюда можно вставить строку от продавца или ссылку целиком: остальные поля заполнятся сами.';

  @override
  String get proxyPort => 'Порт';

  @override
  String get proxyLogin => 'Логин (если есть)';

  @override
  String get proxyPassword => 'Пароль (если есть)';

  @override
  String get proxyPasswordKeep => 'Оставьте пустым, чтобы не менять пароль.';

  @override
  String get proxyPasswordShow => 'Показать пароль';

  @override
  String get proxyPasswordHide => 'Скрыть пароль';

  @override
  String get proxyName => 'Название (необязательно)';

  @override
  String get proxyUseAll => 'Для всего трафика';

  @override
  String get proxyUseAllBody =>
      'Устройство выходит в интернет через этот прокси, как через любой маршрут, и переходит на другой маршрут, если прокси перестанет отвечать.';

  @override
  String get proxyUseServices => 'Только для выбранных сервисов';

  @override
  String get proxyUseServicesBody =>
      'Через прокси идёт только то, что вы ему назначите: в «Исключениях» и в окне «Для чего маршрут».';

  @override
  String get proxyPlainHint =>
      'Логин и пароль передаются этому прокси без шифрования. Прокси типа HTTPS их защищает.';

  @override
  String get proxyAddressRequired => 'Укажите адрес прокси.';

  @override
  String get proxyPortInvalid => 'Порт — число от 1 до 65535.';

  @override
  String get proxyLoginRequired =>
      'Пароль без логина не подойдёт: укажите логин.';

  @override
  String get proxyUseForAll => 'Использовать для всего трафика';

  @override
  String get proxyAddressInvalid =>
      'Адрес — это имя сервера или IP-адрес, без порта, пробелов и http://. Порт указывается в соседнем поле.';

  @override
  String get proxyPasswordAgain =>
      'Тип, адрес или порт изменились: введите пароль ещё раз. Сохранённый пароль уходит только тому серверу, для которого его ввели.';

  @override
  String get proxyLoginColon =>
      'В логине HTTP- и HTTPS-прокси не может быть двоеточия. Если продавец дал такой логин и прокси поддерживает SOCKS5, выберите SOCKS5.';

  @override
  String proxyCredentialsTooLong(int max) {
    return 'Логин или пароль слишком длинный: каждый может занимать не больше $max байт (латинская буква — один байт, русская — два).';
  }

  @override
  String get proxyAlreadyAdded => 'Этот прокси уже есть в списке.';

  @override
  String get proxyUsedForAll => 'Прокси теперь используется для всего трафика.';

  @override
  String get proxiesUsedForAll =>
      'Эти прокси теперь используются для всего трафика.';

  @override
  String get routeTcpOnlyBadge => 'только TCP';

  @override
  String get routeTcpOnlyBody =>
      'Этот маршрут передаёт только TCP: пока он в работе, приложения сразу получают отказ по UDP (QUIC, звонки) и переходят на TCP.';

  @override
  String get routeTcpOnlySocks =>
      'Если сервер прокси поддерживает UDP, проверьте адрес кнопкой ниже: Nearspan спросит его ещё раз.';

  @override
  String get errNotProxy =>
      'Этот маршрут нельзя изменить как прокси. Удалите его и добавьте заново.';

  @override
  String get feedbackTitle => 'Обратная связь';

  @override
  String get feedbackMessage => 'Что случилось или что стоит улучшить';

  @override
  String get feedbackEmail => 'Адрес для ответа, необязательно';

  @override
  String get feedbackScreenshot => 'Приложить снимок экрана';

  @override
  String get feedbackLog => 'Приложить технический журнал';

  @override
  String get feedbackMeta =>
      'Вместе с сообщением уйдут версия, система, язык и название экрана.';

  @override
  String get feedbackSend => 'Отправить';

  @override
  String feedbackSent(String id) {
    return 'Сообщение отправлено. Номер обращения: $id.';
  }

  @override
  String get feedbackFailed =>
      'Не удалось отправить. Текст сохранён, попробуйте ещё раз.';

  @override
  String get feedbackLogCleaned =>
      'Из журнала заранее убраны имя компьютера и пользователя, адреса и папка пользователя.';

  @override
  String get feedbackEmailInvalid => 'Это не похоже на адрес почты';

  @override
  String feedbackFallback(String email) {
    return 'Можно также написать студии на $email.';
  }

  @override
  String get notifyAskTitle => 'Уведомление, пока VPN включён';

  @override
  String get notifyAskBody =>
      'Пока VPN включён, Android показывает уведомление Nearspan: по нему видно, что защита работает. Без него VPN работает так же.';

  @override
  String get notifyAskContinue => 'Продолжить';

  @override
  String get notifyAskSkip => 'Без уведомления';

  @override
  String get clipboardOfferTitle => 'Добавить из буфера обмена?';

  @override
  String clipboardOfferRoutes(String host) {
    return 'В буфере обмена ссылка на сервер $host.';
  }

  @override
  String clipboardOfferSubscription(String host) {
    return 'В буфере обмена подписка $host.';
  }

  @override
  String clipboardOfferEnroll(String host) {
    return 'В буфере обмена ссылка для подключения к релею $host.';
  }

  @override
  String get clipboardOfferDismiss => 'Не сейчас';

  @override
  String get clipboardOfferOpen => 'Открыть';

  @override
  String get scanQr => 'Сканировать QR-код';

  @override
  String get scanQrHint => 'Наведите камеру на QR-код';

  @override
  String get scanQrDenied =>
      'Чтобы прочитать код, Nearspan нужна камера. Разрешите её в настройках системы.';

  @override
  String get scanNotALink =>
      'В этом коде нет ссылки на сервер, подписки или ссылки на релей.';

  @override
  String get scanAlreadyAdded => 'Это уже добавлено.';

  @override
  String get speedTest => 'Проверить отклик маршрутов';

  @override
  String get speedSortBySpeed => 'по отклику';

  @override
  String get speedSortByOrder => 'по приоритету';

  @override
  String speedUseFastest(String route) {
    return 'Закрепить самый быстрый: $route';
  }

  @override
  String speedPinned(String route) {
    return 'Закреплён маршрут $route. Автопереключение выключено';
  }

  @override
  String get speedNoAnswer => 'не отвечает';

  @override
  String get speedNeedsVpn => 'проверка — только с включённым VPN';

  @override
  String speedFailed(String error) {
    return 'Не удалось проверить маршруты: $error';
  }

  @override
  String subscriptionUsedOf(String used, String total) {
    return 'Израсходовано $used из $total';
  }

  @override
  String subscriptionUsed(String used) {
    return 'Израсходовано $used';
  }

  @override
  String subscriptionExpires(String date) {
    return 'действует до $date';
  }

  @override
  String subscriptionExpired(String date) {
    return 'закончилась $date';
  }

  @override
  String get modeTitle => 'Режим до выключения VPN';

  @override
  String modeShown(String mode) {
    return 'Режим: $mode';
  }

  @override
  String get modeRules => 'по правилам';

  @override
  String get modeRulesBody =>
      'Исключения и наборы правил решают, что идёт через VPN.';

  @override
  String get modeGlobal => 'всё через VPN';

  @override
  String get modeGlobalBody =>
      'Исключения и наборы отложены до выключения VPN. Локальная и частная сеть работают как прежде.';

  @override
  String get modeDirect => 'всё напрямую';

  @override
  String get modeDirectBody =>
      'Весь трафик идёт напрямую, кроме частной сети: устройства остаются на связи.';

  @override
  String stateTrustedSub(String network) {
    return 'Доверенная сеть $network: в другой сети VPN включится сам. «Подключить» включит его до смены сети.';
  }

  @override
  String get trustedTitle => 'Доверенные сети Wi-Fi';

  @override
  String get trustedBody =>
      'В этих сетях VPN и kill switch встают на паузу: трафик идёт без защиты. Добавляйте только свои сети с паролем — открытая сеть с тем же именем доверенной не считается.';

  @override
  String get trustedHint => 'Например, Home';

  @override
  String trustedHere(String network) {
    return '$network · вы здесь';
  }

  @override
  String trustedAddCurrent(String network) {
    return 'Добавить текущую сеть: $network';
  }

  @override
  String get trustedLocationTitle => 'Разрешение на геопозицию';

  @override
  String get trustedLocationBody =>
      'Android сообщает имя сети Wi-Fi только приложениям с разрешением на геопозицию. Nearspan читает лишь имя сети, чтобы узнать доверенную, и не определяет, где вы находитесь. Чтобы это работало и при закрытом приложении, выберите «Разрешить в любом режиме».';

  @override
  String get trustedLocationDenied =>
      'Без разрешения на геопозицию Android не сообщает имя сети, и доверенные сети не работают. Разрешение можно дать в настройках системы.';

  @override
  String get trustedLocationForeground =>
      'Геопозиция разрешена только при открытом приложении: когда оно закрыто, смена сети может остаться незамеченной.';

  @override
  String trustedReadFailed(String error) {
    return 'Не удалось узнать имя сети Wi-Fi: $error';
  }

  @override
  String get trustedAddByName => 'Добавить сеть по имени';

  @override
  String get trustedTooLong => 'Имя сети Wi-Fi не длиннее 32 байт';

  @override
  String get stateDirect => 'Всё напрямую';

  @override
  String get stateDirectSub =>
      'VPN не защищает: весь трафик идёт напрямую, кроме частной сети';

  @override
  String get stateRouteTaken => 'Трафик идёт мимо VPN';

  @override
  String stateRouteTakenSub(String adapter) {
    return 'Трафик забрал другой адаптер, $adapter, скорее всего другой VPN. Выключите его, чтобы трафик шёл через Nearspan';
  }

  @override
  String trustedOpen(String network) {
    return 'У сети «$network» нет пароля: она не считается доверенной, и VPN остаётся включённым.';
  }

  @override
  String get trustedLockdown =>
      'В Android включено «Блокировать соединения без VPN»: без VPN телефон остался бы без интернета, поэтому в доверенных сетях VPN не встаёт на паузу. Чтобы они работали, выключите этот параметр в настройках VPN системы.';

  @override
  String get groupsTitle => 'Группы маршрутов';

  @override
  String get groupsEdit => 'Группы маршрутов';

  @override
  String get groupsIntro =>
      'Группа — это один выбор, например страна: VPN или правило держится её и переходит между её маршрутами по порядку. Если ни один не отвечает, группа уступает следующим группам или ждёт — как настроите.';

  @override
  String get groupsByCountry => 'По странам';

  @override
  String get groupsByCountryHint =>
      'Соберёт по группе на каждую страну из названий маршрутов; ваши группы останутся как есть.';

  @override
  String get groupsByCountrySaveFirst =>
      'Сначала сохраните или закройте изменения';

  @override
  String get groupAdd => 'Новая группа';

  @override
  String groupNewName(int n) {
    return 'Группа $n';
  }

  @override
  String get groupName => 'Название';

  @override
  String get groupNameRequired => 'Дайте группе название';

  @override
  String groupNameTooLong(int max) {
    return 'Не длиннее $max символов';
  }

  @override
  String get groupMoveUp => 'Выше';

  @override
  String get groupMoveDown => 'Ниже';

  @override
  String get groupRemove => 'Удалить группу (маршруты останутся)';

  @override
  String get groupWhenDownLabel => 'Если ни один её маршрут не отвечает';

  @override
  String get groupWhenDownNext => 'Перейти к следующей группе';

  @override
  String get groupWhenDownWait => 'Ждать эту группу';

  @override
  String get groupWhenDownNextHint =>
      'Трафик уйдёт в следующие группы по порядку и вернётся, когда группа снова заработает.';

  @override
  String get groupWhenDownWaitHint =>
      'Трафик ждёт маршруты этой группы; с включённым kill switch интернет тоже ждёт.';

  @override
  String get groupEmpty =>
      'Маршрутов пока нет: добавьте через меню рядом с маршрутом.';

  @override
  String groupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Ещё $count маршрута сейчас пропали: их места сохранены.',
      many: 'Ещё $count маршрутов сейчас пропали: их места сохранены.',
      few: 'Ещё $count маршрута сейчас пропали: их места сохранены.',
      one: 'Ещё $count маршрут сейчас пропал: его место сохранено.',
    );
    return '$_temp0';
  }

  @override
  String get groupsUngrouped => 'Без группы';

  @override
  String get groupsUngroupedHint =>
      'Идут после групп, в порядке карточки маршрутов.';

  @override
  String get groupMoveRoute => 'Переместить в группу';

  @override
  String groupMoveTo(String name) {
    return 'В «$name»';
  }

  @override
  String get groupTakeOut => 'Убрать из группы';

  @override
  String groupPickItem(String name) {
    return 'Группа: $name';
  }

  @override
  String routesGroupHint(String name) {
    return 'Группа: $name';
  }

  @override
  String get groupDownWaiting => 'Не отвечает — ждём её маршруты';

  @override
  String groupDownElsewhere(String route) {
    return 'Не отвечает — пока через $route';
  }

  @override
  String groupRouteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count маршрута',
      many: '$count маршрутов',
      few: '$count маршрута',
      one: '$count маршрут',
    );
    return '$_temp0';
  }

  @override
  String get groupSelected => 'выбрана';

  @override
  String get groupSelectHint =>
      'Трафик пойдёт только через маршруты этой группы';

  @override
  String get groupSelect => 'Использовать только эту группу';

  @override
  String get groupUseAll => 'Все маршруты (авто)';

  @override
  String get groupOpen => 'Показать маршруты';

  @override
  String get groupClose => 'Скрыть маршруты';

  @override
  String get reportProblem => 'Сообщить о проблеме';

  @override
  String get toursSetting => 'Показывать туры знакомства';

  @override
  String get toursSettingBody =>
      'Подсказки по разделам после первой настройки.';

  @override
  String get stateMeshOnly => 'Частная сеть работает';

  @override
  String get stateMeshOnlySub =>
      'VPN не настроен · RDP между устройствами доступен';

  @override
  String get cancel => 'Отмена';

  @override
  String get networkOffTitle => 'Выключить частную сеть?';

  @override
  String get networkOffBody =>
      'Устройства не смогут подключаться к этому ПК, открытые сеансы RDP оборвутся.';

  @override
  String get networkOffBodyMobile =>
      'Устройства сети станут недоступны, открытые сеансы RDP оборвутся.';

  @override
  String get networkOffConfirm => 'Выключить сеть';

  @override
  String networkSwitchTitle(String network) {
    return 'Перейти на «$network»?';
  }

  @override
  String networkSwitchBody(String from) {
    return 'Это устройство выйдет из сети «$from»: её устройства станут недоступны, открытые сеансы RDP оборвутся.';
  }

  @override
  String networkSwitchTo(String network) {
    return 'Перейти на «$network»';
  }

  @override
  String get networkCurrentMark => 'сейчас';

  @override
  String networkStatusUp(String network) {
    return 'Сейчас: $network · работает';
  }

  @override
  String networkStatusConnecting(String network) {
    return 'Сейчас: $network · подключается…';
  }

  @override
  String networkStatusSignIn(String network) {
    return 'Сейчас: $network · нужен вход';
  }

  @override
  String get networkStatusNone => 'Сейчас частной сети нет';

  @override
  String get rdpTurnOffTitle => 'Отключить доступ к этому ПК?';

  @override
  String get rdpTurnOffBody =>
      'С ваших устройств больше нельзя будет подключиться к этому ПК по RDP, открытые сеансы могут оборваться.';

  @override
  String rdpNotReadyTitle(String name) {
    return '$name не принимает подключения';
  }

  @override
  String get rdpNotReadyBody =>
      'Откройте Nearspan на том ПК → «Устройства» → «Разрешить подключаться к этому ПК».';

  @override
  String get rdpConnectAnyway => 'Подключиться всё равно';

  @override
  String get pathNoReply => 'Не отвечает';

  @override
  String get devicesEmpty =>
      'Других устройств пока нет. Установите Nearspan на другом устройстве и добавьте его ключом подключения.';

  @override
  String get devicesEmptyOwn =>
      'Других устройств пока нет. Установите Nearspan или Tailscale на другом устройстве и войдите в ту же сеть.';

  @override
  String devicesNoMatch(String query) {
    return 'По запросу «$query» ничего не найдено';
  }

  @override
  String get searchClear => 'Очистить поиск';

  @override
  String get rdpOnIncomplete => 'Включено, но не всё настроено';

  @override
  String rdpChecksPassed(int count) {
    return 'Все проверки пройдены ($count)';
  }

  @override
  String get detailsShow => 'Подробнее';

  @override
  String get detailsHide => 'Свернуть';

  @override
  String get meshAlwaysBodyMobile =>
      'Устройства сети доступны, даже когда VPN выключен';

  @override
  String get meshStoppedMobile =>
      'Частная сеть выключена: устройства сети недоступны.';

  @override
  String get meshTurnOn => 'Включить частную сеть';

  @override
  String get connectVpn => 'Подключить VPN';

  @override
  String get folderExists => 'Папка с таким названием уже есть';

  @override
  String get folderEmpty => 'Пусто';

  @override
  String get folderActions => 'Действия с папкой';

  @override
  String get folderDeleted => 'Папка удалена';

  @override
  String get undo => 'Вернуть';

  @override
  String get folderCreate => 'Создать папку';

  @override
  String get rdpUnsupportedTitle => 'Подключения к этому ПК';

  @override
  String get copyAddress => 'Скопировать адрес';

  @override
  String get rdpAddressCopied => 'Адрес скопирован: добавьте его в Windows App';

  @override
  String get rdpPhoneStepsShort =>
      'Адрес скопируется. В Windows App нажмите «+» → «Добавить ПК» и вставьте его. Это нужно один раз, дальше ПК будет в списке.';

  @override
  String get rdpPhoneInstall =>
      'Установите Windows App и нажмите «Подключиться» ещё раз';

  @override
  String get stateUnknown => 'Состояние неизвестно';

  @override
  String get stateUnknownSub => 'Нет связи со службой Nearspan';

  @override
  String get stateBlocking => 'Интернет закрыт';

  @override
  String get stateHeld => 'Интернет закрыт защитой';

  @override
  String get stateTrustedPaused => 'На паузе';

  @override
  String get killSwitchNotOn =>
      'Защита от утечек не включилась: если VPN оборвётся, трафик пойдёт напрямую';

  @override
  String get statTitle => 'Трафик за 24 часа';

  @override
  String statAsOf(String time) {
    return 'данные на $time';
  }

  @override
  String get quickAddHintPhone => 'Домен, ссылка или IP';

  @override
  String get groupUse => 'Выбрать';

  @override
  String get groupNotAnswering => 'не отвечает';

  @override
  String get routesOrder => 'Порядок:';

  @override
  String get routesDragOff => 'перетаскивание выключено';

  @override
  String speedTestedAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'проверено $count мин назад',
      zero: 'проверено только что',
    );
    return '$_temp0';
  }

  @override
  String latencyTested(int ms) {
    return 'тест: $ms мс';
  }

  @override
  String get speedFailedGeneric =>
      'Не удалось проверить маршруты: служба не ответила';

  @override
  String updateBanner(String version) {
    return 'Nearspan $version готов к установке · VPN прервётся на несколько секунд';
  }

  @override
  String get updateInstallButton => 'Установить обновление';

  @override
  String get groupsTitleShort => 'Группы';

  @override
  String get routesActions => 'Действия с маршрутами';

  @override
  String get routeMoveUp => 'Поднять выше';

  @override
  String get routeMoveDown => 'Опустить ниже';

  @override
  String get smartFieldHintAndroid =>
      'Ссылка, домен, IP или пакет приложения (com.example.app)';

  @override
  String detectedNothingAndroid(String section) {
    return 'Не похоже на сайт, IP или приложение. Примеры: youtube.com, 10.0.0.0/8, com.example.app. Приложение проще выбрать из списка в разделе «$section»';
  }

  @override
  String get smartFieldHintNoApps => 'Ссылка, домен или IP';

  @override
  String get detectedNothingNoApps =>
      'Не похоже на сайт или IP. Примеры: youtube.com, 10.0.0.0/8';

  @override
  String get quickAddTitleNoApps => 'Пустить сайт напрямую';

  @override
  String detectedSkippedNamed(int count, String list) {
    return 'не распознано: $count ($list)';
  }

  @override
  String ruleAddedWhere(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'direct': 'напрямую',
      'proxy': 'через VPN',
      'block': 'блокируется',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String ruleAddedWhereVia(String route) {
    return 'через VPN ($route)';
  }

  @override
  String ruleAddedOne(String value, String where) {
    return 'Добавлено: $value — $where';
  }

  @override
  String rulesAddedCount(int count, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Добавлено $count правила — $where',
      many: 'Добавлено $count правил — $where',
      few: 'Добавлено $count правила — $where',
      one: 'Добавлено $count правило — $where',
    );
    return '$_temp0';
  }

  @override
  String rulesLeftInField(String list) {
    return 'Не распознаны и остались в поле: $list';
  }

  @override
  String exceptionsModeOff(String mode) {
    return 'Сейчас режим «$mode»: исключения и наборы не действуют';
  }

  @override
  String exceptionsModeBack(String mode) {
    return 'Включить режим «$mode»';
  }

  @override
  String get ruleRemoved => 'Правило удалено';

  @override
  String get ruleRemovedUndo => 'Вернуть';

  @override
  String get ruleRouteGone => 'маршрут удалён';

  @override
  String get setsOrderNote =>
      'Правила важнее наборов, ваши наборы — важнее наборов релея';

  @override
  String get setsMine => 'Мои наборы';

  @override
  String get setsFromRelay => 'От релея';

  @override
  String get setCopyShort => 'Копировать в мои';

  @override
  String setExportDoneIn(int count, String folder) {
    return 'Сохранено файлов: $count. Папка: $folder';
  }

  @override
  String setImportAddedPart(int count) {
    return 'Импортировано наборов: $count.';
  }

  @override
  String setImportReplacedPart(int count) {
    return 'Заменено наборов: $count.';
  }

  @override
  String setImportSkippedPart(int count) {
    return 'Пропущено файлов: $count.';
  }

  @override
  String get setCreate => 'Создать набор';

  @override
  String setBadLinesAt(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Строки $lines: не домен, не IP-адрес и не приложение',
      one: 'Строка $lines: не домен, не IP-адрес и не приложение',
    );
    return '$_temp0';
  }

  @override
  String setBareWord(String line, String word, String zone) {
    return 'Строка $line: «$word» — это не сайт и не приложение. Программа: $word.exe, приложение Android: com.example.app, вся зона: .$zone';
  }

  @override
  String setGoToLine(String line) {
    return 'Перейти к строке $line';
  }

  @override
  String appBypassFromSet(String name) {
    return 'из набора «$name»';
  }

  @override
  String appBypassReplaceTitle(String app) {
    return 'Заменить правило для $app?';
  }

  @override
  String appBypassReplaceBody(String action) {
    return 'Сейчас для него действует правило «$action». Приложение выйдет из VPN, а это правило заменится.';
  }

  @override
  String get appBypassReplace => 'Заменить';

  @override
  String get trustedMore =>
      'Копию сети может поднять любой, кто знает её пароль. В других сетях VPN вернётся сам. Ваше нажатие кнопки действует до следующей смены сети.';

  @override
  String trustedHerePaused(String network) {
    return '$network · VPN на паузе';
  }

  @override
  String get trustedDuplicate => 'Эта сеть уже в списке';

  @override
  String trustedRemove(String network) {
    return 'Удалить $network';
  }

  @override
  String setBadLinesList(String several, String lines) {
    String _temp0 = intl.Intl.selectLogic(several, {
      'yes': 'Строки $lines: не домен, не IP-адрес и не приложение',
      'other': 'Строка $lines: не домен, не IP-адрес и не приложение',
    });
    return '$_temp0';
  }

  @override
  String get notifyAllow => 'Разрешить уведомления';

  @override
  String get notifyNoThanks => 'Не нужно';

  @override
  String get notifyAskLater => 'Включить его можно потом в настройках.';

  @override
  String get notifySetting => 'Уведомление, пока VPN включён';

  @override
  String get notifySettingBody =>
      'По нему видно, что защита работает. Без него VPN работает так же.';

  @override
  String get tourDoneBodyConnected =>
      'VPN уже включён: эта же кнопка его выключает.';

  @override
  String get livePaused => 'Пауза: VPN выключен';

  @override
  String get liveNoService => 'Пауза: служба не отвечает';

  @override
  String ruleNowDirect(String value) {
    return '$value теперь идёт напрямую';
  }

  @override
  String ruleNowVpn(String value) {
    return '$value теперь идёт через VPN';
  }

  @override
  String ruleExplain(String what, String way) {
    return 'Исключение: $what → $way';
  }

  @override
  String ruleExplainSet(String what, String way) {
    return 'Набор правил $what → $way';
  }

  @override
  String get ruleExplainMesh => 'Адрес в частной сети → между устройствами';

  @override
  String get ruleExplainLocal => 'Локальный адрес → напрямую';

  @override
  String get ruleWayDirect => 'напрямую';

  @override
  String get ruleWayVpn => 'через VPN';

  @override
  String ruleWayRoute(String route) {
    return 'через $route';
  }

  @override
  String get ruleWayBlock => 'блокируется';

  @override
  String get whyRuleRaw => 'Сработало правило:';

  @override
  String get activityClosed => 'завершено';

  @override
  String routeRemoveTitle(String name) {
    return 'Удалить маршрут «$name»?';
  }

  @override
  String get routeRemoveBody =>
      'Ссылку и пароль не вернуть — маршрут придётся добавить заново.';

  @override
  String get routeRemove => 'Удалить маршрут';

  @override
  String subscriptionRemoveTitle(String host) {
    return 'Удалить подписку $host?';
  }

  @override
  String subscriptionRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count маршрута из неё тоже пропадут.',
      many: '$count маршрутов из неё тоже пропадут.',
      few: '$count маршрута из неё тоже пропадут.',
      one: '$count маршрут из неё тоже пропадёт.',
      zero: 'В ней сейчас нет маршрутов.',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionRemove => 'Удалить подписку';

  @override
  String get moreActions => 'Ещё действия';

  @override
  String get autoConnectBodyMobile =>
      'Nearspan подключится сам после перезагрузки телефона и после сбоев';

  @override
  String get killSwitchBodyMobile =>
      'Если все маршруты недоступны, интернет закрывается, пока VPN не вернётся. Если выключить — на это время трафик идёт напрямую, без защиты.';

  @override
  String get aboutPrivacy => 'Конфиденциальность';

  @override
  String get aboutLegal => 'Правовая информация';

  @override
  String get privacyPolicyLink => 'Политика конфиденциальности';

  @override
  String updateInstalledLine(String version) {
    return 'У вас $version';
  }

  @override
  String updateCheckedAt(String time) {
    return 'проверено в $time';
  }

  @override
  String updateCheckedOn(String date) {
    return 'проверено $date';
  }

  @override
  String get updateNotesMore => 'Подробнее';

  @override
  String get updateNotesLess => 'Свернуть';

  @override
  String get agentsAccess => 'Доступ агентов';

  @override
  String get agentsReadOnly => 'Агенты только смотрят';

  @override
  String get agentsMayChange => 'Агенты могут менять настройки';

  @override
  String get agentsChoiceNote =>
      'Уже подключённых агентов это не меняет: подключите их заново.';

  @override
  String get agentsClient => 'Клиент';

  @override
  String get agentsAnyClient => 'Любой клиент';

  @override
  String get agentsCommandHint =>
      'Любой MCP-клиент запускает сервер этой командой (stdio).';

  @override
  String get agentsJsonHint =>
      'Или вставьте это в настройки MCP клиента: такой формат понимает большинство.';

  @override
  String agentsCursorHint(String file) {
    return 'Вставьте это в $file.';
  }

  @override
  String agentsVsCodeHint(String file, String command) {
    return 'Вставьте это в $file проекта или в общий конфиг через команду $command.';
  }

  @override
  String get debugLogTitle => 'Технический журнал';

  @override
  String get debugLogOpen => 'Открыть технический журнал';

  @override
  String get debugLogBody =>
      'Подробная запись работы службы Nearspan для разбора проблем. В ней есть адреса, маршруты и имена устройств, поэтому делитесь ею только с теми, кому доверяете. В обратную связь журнал уходит очищенным.';

  @override
  String get logUnavailable =>
      'Служба Nearspan не отвечает, поэтому журнал недоступен. Перезапустите приложение или компьютер.';

  @override
  String get logUnavailableMobile =>
      'Служба Nearspan не отвечает, поэтому журнал недоступен. Перезапустите приложение или телефон.';

  @override
  String get refresh => 'Обновить';

  @override
  String get feedbackLogUnavailable =>
      'Журнал недоступен: служба Nearspan не отвечает.';

  @override
  String get feedbackMessageLabel => 'Сообщение';

  @override
  String get feedbackSendHint => 'Напишите сообщение';

  @override
  String get customRoutesFormatsTitle => 'Что можно вставить?';

  @override
  String get customRoutesFormats =>
      '• ссылки VLESS, Hysteria, Trojan, VMess, TUIC и SS\n• ключ Amnezia (vpn://)\n• конфиг WireGuard или AmneziaWG\n• конфиг sing-box, Hiddify, Xray или Clash\n• адрес подписки\n• купленный прокси: ссылка socks5:// или http://, строка вида хост:порт:логин:пароль или кнопка «Добавить прокси»';

  @override
  String get routeSetsTitle => 'Наборы сайтов через этот маршрут';

  @override
  String relayDeviceLine(String name, String server) {
    return 'Это устройство: $name · релей $server';
  }

  @override
  String relayDeviceId(String id) {
    return 'ID устройства: $id';
  }

  @override
  String shareSubscriptionFailing(String error) {
    return 'Подписка сейчас не обновляется ($error). Возможно, ссылка уже не работает.';
  }

  @override
  String get homeOpenDevices => 'Открыть устройства';

  @override
  String get errAdminRequired =>
      'Это может сделать только администратор этого компьютера. Войдите под учётной записью администратора и повторите.';

  @override
  String deviceMovedTo(String device, String folder) {
    return 'Устройство $device перенесено в папку $folder';
  }

  @override
  String deviceMovedOut(String device) {
    return 'Устройство $device больше не в папке';
  }

  @override
  String get folderDropOut =>
      'Отпустите здесь, чтобы убрать устройство из папки';

  @override
  String crashTitle(String product) {
    return 'Приложение $product закрылось из-за ошибки';
  }

  @override
  String get crashBody =>
      'Отчёт поможет её исправить. Перед отправкой можно посмотреть, что в нём.';

  @override
  String get crashShow => 'Показать отчёт';

  @override
  String get crashSend => 'Отправить отчёт';

  @override
  String get crashSkip => 'Не отправлять';

  @override
  String get crashReportsLabel => 'Отчёты об ошибках';

  @override
  String get crashAsk => 'Спрашивать перед отправкой';

  @override
  String get crashAlways => 'Отправлять всегда';

  @override
  String get crashNever => 'Не отправлять';

  @override
  String crashReportSent(String id) {
    return 'Отчёт отправлен. Номер: $id.';
  }

  @override
  String get crashReportFailed =>
      'Не удалось отправить отчёт. Он сохранён: приложение предложит его снова при следующем запуске.';

  @override
  String get crashReportsBody =>
      'Если Nearspan закроется из-за ошибки, при следующем запуске приложение предложит отправить отчёт. Имена и адреса из его журнала убраны.';

  @override
  String get crashReportView => 'Отчёт об ошибке';

  @override
  String get dataTitle => 'Ваши данные';

  @override
  String get dataBody =>
      'Копия всего, что Nearspan хранит на этом устройстве, в файле JSON: маршруты со ссылками, подписки, наборы правил, настройки и отчёты об ошибках. Удаление стирает всё это, как после новой установки.';

  @override
  String get dataExport => 'Сохранить копию';

  @override
  String get dataErase => 'Удалить мои данные';

  @override
  String get dataEraseTitle => 'Удалить ваши данные?';

  @override
  String get dataEraseBody =>
      'VPN выключится, устройство отключится от релея, а ваши маршруты, подписки, наборы правил, папки, доверенные сети, настройки, журналы и отчёты об ошибках будут удалены. Отменить это нельзя. Если копия может понадобиться, сначала сохраните её.';

  @override
  String get dataEraseConfirm => 'Удалить';

  @override
  String dataSaved(String path) {
    return 'Копия сохранена: $path';
  }

  @override
  String get dataSavedHere => 'Копия сохранена';

  @override
  String dataSaveFailed(String reason) {
    return 'Не удалось сохранить файл: $reason';
  }

  @override
  String get dataErased => 'Ваши данные удалены';

  @override
  String get devicesSort => 'Порядок';

  @override
  String get devicesSortName => 'По имени';

  @override
  String get devicesSortOnline => 'Сначала в сети';

  @override
  String get devicesSortOs => 'По системе';

  @override
  String get filterOnline => 'В сети';

  @override
  String get devicesFavorites => 'Избранное';

  @override
  String get devicesAll => 'Все устройства';

  @override
  String get favoriteAdd => 'В избранное';

  @override
  String get favoriteRemove => 'Убрать из избранного';

  @override
  String get deviceActions => 'Действия с устройством';

  @override
  String get deviceEdit => 'Имя и заметка';

  @override
  String deviceEditBody(String device) {
    return 'Своё имя и заметка видны только на этом устройстве. Имя в сети: $device.';
  }

  @override
  String get deviceLabel => 'Ваше имя для устройства';

  @override
  String get deviceNote => 'Заметка';

  @override
  String get deviceGroups => 'Группы';

  @override
  String deviceGroupsFor(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Группы $count устройства',
      many: 'Группы $count устройств',
      few: 'Группы $count устройств',
      one: 'Группы $count устройства',
    );
    return '$_temp0';
  }

  @override
  String get deviceGroupNew => 'Новая группа';

  @override
  String get deviceGroupExists => 'Группа с таким названием уже есть';

  @override
  String get deviceGroupsManage => 'Изменить группы';

  @override
  String get deviceGroupsCreate => 'Создать группу';

  @override
  String get deviceGroupsTitle => 'Группы устройств';

  @override
  String get deviceGroupsBody =>
      'Группа — это метка: одно устройство может быть в нескольких группах. Выберите группу над списком, чтобы показать только её устройства.';

  @override
  String get deviceGroupsEmpty =>
      'Групп пока нет. Группа — это метка: одно устройство может быть сразу в нескольких, например «Офис» и «Серверы».';

  @override
  String get deviceGroupName => 'Название группы';

  @override
  String get deviceGroupRename => 'Переименовать группу';

  @override
  String get deviceGroupDelete => 'Удалить группу';

  @override
  String deviceGroupDeleted(String group) {
    return 'Группа $group удалена';
  }

  @override
  String deviceGroupSize(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count устройства',
      many: '$count устройств',
      few: '$count устройства',
      one: '$count устройство',
    );
    return '$_temp0';
  }

  @override
  String get copyName => 'Скопировать имя в сети';

  @override
  String get nameCopied => 'Имя скопировано';

  @override
  String get addressCopied => 'Адрес скопирован';

  @override
  String get deviceSelect => 'Выбрать';

  @override
  String get deviceUnselect => 'Убрать из выбранных';

  @override
  String selectedCount(int count) {
    return 'Выбрано: $count';
  }

  @override
  String get selectAll => 'Выбрать все';

  @override
  String get selectionClear => 'Снять выбор';

  @override
  String devicesMovedTo(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count устройства перенесены в папку $folder',
      many: '$count устройств перенесено в папку $folder',
      few: '$count устройства перенесены в папку $folder',
      one: '$count устройство перенесено в папку $folder',
    );
    return '$_temp0';
  }

  @override
  String devicesMovedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count устройства больше не в папках',
      many: '$count устройств больше не в папках',
      few: '$count устройства больше не в папках',
      one: '$count устройство больше не в папке',
    );
    return '$_temp0';
  }

  @override
  String get devicesNoFilterMatch => 'Под эти фильтры ничего не подходит';

  @override
  String get filtersReset => 'Сбросить фильтры';

  @override
  String get folderEmptyHint =>
      'Перетащите сюда устройство или выберите «Переместить в папку» в его меню';

  @override
  String moveDevicesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Переместить $count устройства',
      many: 'Переместить $count устройств',
      few: 'Переместить $count устройства',
      one: 'Переместить $count устройство',
    );
    return '$_temp0';
  }

  @override
  String get statePinnedDown => 'Закреплённый маршрут не отвечает';

  @override
  String statePinnedDownSub(String route) {
    return 'Закреплён маршрут $route, поэтому интернет через VPN не работает. Верните авто, чтобы перейти на другой.';
  }

  @override
  String get vpnStartFailed => 'VPN не запустился.';

  @override
  String get errCoreTimeout =>
      'Служба Nearspan не ответила вовремя. Попробуйте ещё раз.';

  @override
  String get errCoreLost =>
      'Связь со службой Nearspan прервалась. Попробуйте ещё раз.';

  @override
  String get errServerModeRequired =>
      'Это ключ для серверов. Для этого устройства создайте в панели релея обычный ключ подключения.';

  @override
  String get errServerKeySpent =>
      'Ключ для серверов истёк, отозван или уже использован. Создайте новый в панели релея.';

  @override
  String get errMeshRulesExternal =>
      'Этот релей пока не принимает серверы: его панель не управляет правилами доступа частной сети.';

  @override
  String get errServerNameShared =>
      'У другого пользователя релея такое же имя в частной сети. Администратору нужно переименовать одного из них.';

  @override
  String get errServerMode =>
      'На этом компьютере Nearspan работает в серверном режиме: VPN и маршруты здесь не используются.';

  @override
  String get errMachineCopied =>
      'Этот компьютер — копия другого. Подключите его к релею заново отдельным ключом.';

  @override
  String get consentLater => 'Продолжить, спросить позже';

  @override
  String get enrollWaiting =>
      'Подключаемся. Это может занять до полутора минут.';

  @override
  String get reasonNoConnection => 'нет связи с сервером';

  @override
  String reasonServerCode(String code) {
    return 'сервер ответил ошибкой $code';
  }

  @override
  String get retry => 'Повторить';

  @override
  String setSavedNoRoute(String error) {
    return 'Набор сохранён, но маршрут для него не задан. $error';
  }

  @override
  String get appsReadFailed => 'Не удалось прочитать список приложений.';

  @override
  String get activityFilterEmpty => 'По этому фильтру соединений нет.';

  @override
  String get activityShowAll => 'Показать все';

  @override
  String activityNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count новых записи',
      many: '$count новых записей',
      few: '$count новые записи',
      one: '$count новая запись',
    );
    return '$_temp0';
  }

  @override
  String activityCut(int count) {
    return 'Показаны последние записи: $count';
  }

  @override
  String activityAppsCut(int count) {
    return 'Показаны приложения с наибольшим трафиком: $count';
  }

  @override
  String keyValidUntil(String time) {
    return 'Действует до $time';
  }

  @override
  String get keyExpired => 'Срок ключа истёк. Закройте окно и создайте новый.';

  @override
  String get ruleGroupGone => 'группа удалена';
}
