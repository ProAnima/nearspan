import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_ar.dart';
import 'app_localizations_de.dart';
import 'app_localizations_en.dart';
import 'app_localizations_es.dart';
import 'app_localizations_fr.dart';
import 'app_localizations_hi.dart';
import 'app_localizations_ja.dart';
import 'app_localizations_ko.dart';
import 'app_localizations_pt.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('ar'),
    Locale('de'),
    Locale('en'),
    Locale('es'),
    Locale('fr'),
    Locale('hi'),
    Locale('ja'),
    Locale('ko'),
    Locale('pt'),
    Locale('ru'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In ru, this message translates to:
  /// **'Nearspan'**
  String get appTitle;

  /// No description provided for @navHome.
  ///
  /// In ru, this message translates to:
  /// **'Главная'**
  String get navHome;

  /// No description provided for @navDevices.
  ///
  /// In ru, this message translates to:
  /// **'Устройства'**
  String get navDevices;

  /// No description provided for @navExceptions.
  ///
  /// In ru, this message translates to:
  /// **'Исключения'**
  String get navExceptions;

  /// No description provided for @navActivity.
  ///
  /// In ru, this message translates to:
  /// **'Журнал'**
  String get navActivity;

  /// No description provided for @navSettings.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get navSettings;

  /// No description provided for @stateProtected.
  ///
  /// In ru, this message translates to:
  /// **'Защищено'**
  String get stateProtected;

  /// No description provided for @statePrimarySub.
  ///
  /// In ru, this message translates to:
  /// **'Основной маршрут · {route}'**
  String statePrimarySub(String route);

  /// No description provided for @stateReserve.
  ///
  /// In ru, this message translates to:
  /// **'Защищено · резерв'**
  String get stateReserve;

  /// No description provided for @stateReserveSub.
  ///
  /// In ru, this message translates to:
  /// **'{route} · основной недоступен {minutes} мин — проверяем'**
  String stateReserveSub(String route, int minutes);

  /// No description provided for @stateReconnecting.
  ///
  /// In ru, this message translates to:
  /// **'Переподключение…'**
  String get stateReconnecting;

  /// No description provided for @stateReconnectingSub.
  ///
  /// In ru, this message translates to:
  /// **'Попытка {attempt} · следующая через {seconds} с'**
  String stateReconnectingSub(int attempt, int seconds);

  /// No description provided for @stateStarting.
  ///
  /// In ru, this message translates to:
  /// **'Подключаемся…'**
  String get stateStarting;

  /// No description provided for @stateStartingSub.
  ///
  /// In ru, this message translates to:
  /// **'Проверяем маршруты'**
  String get stateStartingSub;

  /// No description provided for @stateStartingNow.
  ///
  /// In ru, this message translates to:
  /// **'Запускаем VPN'**
  String get stateStartingNow;

  /// No description provided for @statePinned.
  ///
  /// In ru, this message translates to:
  /// **'Защищено · вручную'**
  String get statePinned;

  /// No description provided for @statePinnedSub.
  ///
  /// In ru, this message translates to:
  /// **'Закреплён маршрут {route}'**
  String statePinnedSub(String route);

  /// No description provided for @stateOff.
  ///
  /// In ru, this message translates to:
  /// **'Отключено'**
  String get stateOff;

  /// No description provided for @stateOffSub.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите, чтобы подключиться'**
  String get stateOffSub;

  /// No description provided for @connect.
  ///
  /// In ru, this message translates to:
  /// **'Подключить'**
  String get connect;

  /// No description provided for @disconnect.
  ///
  /// In ru, this message translates to:
  /// **'Отключить'**
  String get disconnect;

  /// No description provided for @routesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Маршруты'**
  String get routesTitle;

  /// No description provided for @routesAuto.
  ///
  /// In ru, this message translates to:
  /// **'Авто · по приоритету'**
  String get routesAuto;

  /// No description provided for @routesPinnedHint.
  ///
  /// In ru, this message translates to:
  /// **'Закреплён вручную'**
  String get routesPinnedHint;

  /// No description provided for @routeActive.
  ///
  /// In ru, this message translates to:
  /// **'активен'**
  String get routeActive;

  /// No description provided for @routeReady.
  ///
  /// In ru, this message translates to:
  /// **'готов'**
  String get routeReady;

  /// No description provided for @routeDown.
  ///
  /// In ru, this message translates to:
  /// **'недоступен'**
  String get routeDown;

  /// No description provided for @routeChecking.
  ///
  /// In ru, this message translates to:
  /// **'проверка'**
  String get routeChecking;

  /// No description provided for @routeIdle.
  ///
  /// In ru, this message translates to:
  /// **'не используется'**
  String get routeIdle;

  /// No description provided for @routePin.
  ///
  /// In ru, this message translates to:
  /// **'Закрепить'**
  String get routePin;

  /// No description provided for @routeUnpin.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть авто'**
  String get routeUnpin;

  /// No description provided for @routeSwitchHint.
  ///
  /// In ru, this message translates to:
  /// **'Переключиться на этот маршрут'**
  String get routeSwitchHint;

  /// No description provided for @latencyMs.
  ///
  /// In ru, this message translates to:
  /// **'{ms} мс'**
  String latencyMs(int ms);

  /// No description provided for @statVpn.
  ///
  /// In ru, this message translates to:
  /// **'Через VPN'**
  String get statVpn;

  /// No description provided for @statDirect.
  ///
  /// In ru, this message translates to:
  /// **'Напрямую'**
  String get statDirect;

  /// No description provided for @statMesh.
  ///
  /// In ru, this message translates to:
  /// **'Между устройствами'**
  String get statMesh;

  /// No description provided for @statWindow.
  ///
  /// In ru, this message translates to:
  /// **'за последние 24 часа'**
  String get statWindow;

  /// No description provided for @quickAddTitle.
  ///
  /// In ru, this message translates to:
  /// **'Пустить сайт или приложение напрямую'**
  String get quickAddTitle;

  /// No description provided for @quickAddHint.
  ///
  /// In ru, this message translates to:
  /// **'Домен, ссылка, IP или приложение (.exe)'**
  String get quickAddHint;

  /// No description provided for @add.
  ///
  /// In ru, this message translates to:
  /// **'Добавить'**
  String get add;

  /// No description provided for @ruleAdded.
  ///
  /// In ru, this message translates to:
  /// **'Готово: {value} → {action}'**
  String ruleAdded(String value, String action);

  /// No description provided for @recentEvents.
  ///
  /// In ru, this message translates to:
  /// **'Последние события'**
  String get recentEvents;

  /// No description provided for @openActivity.
  ///
  /// In ru, this message translates to:
  /// **'Открыть журнал'**
  String get openActivity;

  /// No description provided for @noEvents.
  ///
  /// In ru, this message translates to:
  /// **'Пока всё спокойно'**
  String get noEvents;

  /// No description provided for @eventSwitched.
  ///
  /// In ru, this message translates to:
  /// **'Переключились: {from} → {to}'**
  String eventSwitched(String from, String to);

  /// No description provided for @eventAllDown.
  ///
  /// In ru, this message translates to:
  /// **'Ни один маршрут не отвечает — переподключаемся'**
  String get eventAllDown;

  /// No description provided for @eventRefresh.
  ///
  /// In ru, this message translates to:
  /// **'Обновляем настройки с сервера'**
  String get eventRefresh;

  /// No description provided for @eventNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Сеть изменилась — проверяем маршруты заново'**
  String get eventNetwork;

  /// No description provided for @coreNotRunningTitle.
  ///
  /// In ru, this message translates to:
  /// **'Служба Nearspan не запущена'**
  String get coreNotRunningTitle;

  /// No description provided for @coreNotRunningBody.
  ///
  /// In ru, this message translates to:
  /// **'Интерфейс не видит ядро клиента. Запустите службу Nearspan и подождите несколько секунд.'**
  String get coreNotRunningBody;

  /// The core service runs but its state request timed out or the connection keeps dropping
  ///
  /// In ru, this message translates to:
  /// **'Служба Nearspan не отвечает'**
  String get coreNotAnsweringTitle;

  /// No description provided for @coreNotAnsweringBody.
  ///
  /// In ru, this message translates to:
  /// **'Служба запущена, но не сообщает своё состояние. То, что показано на экране, может быть устаревшим. Перезапустите службу Nearspan или компьютер.'**
  String get coreNotAnsweringBody;

  /// Home notice: the core found a damaged saved file at start, set it aside and started without it
  ///
  /// In ru, this message translates to:
  /// **'Часть сохранённых данных была повреждена и не прочиталась. Nearspan запустился без неё; копия сохранена для поддержки. Проверьте настройки и маршруты.'**
  String get stateResetNotice;

  /// No description provided for @exceptionsSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Что идёт напрямую, через VPN или блокируется. Остальное идёт через VPN'**
  String get exceptionsSubtitle;

  /// No description provided for @smartFieldLabel.
  ///
  /// In ru, this message translates to:
  /// **'Добавить исключение'**
  String get smartFieldLabel;

  /// No description provided for @smartFieldHint.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка, домен, IP или программа (steam.exe)'**
  String get smartFieldHint;

  /// No description provided for @detectedEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Тип определится сам: сайт, IP или приложение'**
  String get detectedEmpty;

  /// No description provided for @detectedSite.
  ///
  /// In ru, this message translates to:
  /// **'Сайт {value} и все его поддомены'**
  String detectedSite(String value);

  /// No description provided for @detectedIp.
  ///
  /// In ru, this message translates to:
  /// **'IP-адрес или подсеть {value}'**
  String detectedIp(String value);

  /// No description provided for @detectedApp.
  ///
  /// In ru, this message translates to:
  /// **'Приложение {value}'**
  String detectedApp(String value);

  /// No description provided for @detectedNothing.
  ///
  /// In ru, this message translates to:
  /// **'Не похоже на сайт, IP или приложение. Примеры: youtube.com, 10.0.0.0/8, steam.exe'**
  String get detectedNothing;

  /// No description provided for @actionDirect.
  ///
  /// In ru, this message translates to:
  /// **'Напрямую'**
  String get actionDirect;

  /// No description provided for @actionProxy.
  ///
  /// In ru, this message translates to:
  /// **'Через VPN'**
  String get actionProxy;

  /// No description provided for @actionBlock.
  ///
  /// In ru, this message translates to:
  /// **'Блокировать'**
  String get actionBlock;

  /// No description provided for @presetsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Наборы'**
  String get presetsTitle;

  /// No description provided for @appBypassTitle.
  ///
  /// In ru, this message translates to:
  /// **'Приложения мимо VPN'**
  String get appBypassTitle;

  /// No description provided for @appBypassBody.
  ///
  /// In ru, this message translates to:
  /// **'Некоторые приложения отказываются работать, когда видят VPN. Приложения, которые вы выберете здесь, получают обычную сеть и VPN не замечают.'**
  String get appBypassBody;

  /// No description provided for @appBypassPick.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать приложения'**
  String get appBypassPick;

  /// No description provided for @appBypassSearch.
  ///
  /// In ru, this message translates to:
  /// **'Поиск приложения'**
  String get appBypassSearch;

  /// No description provided for @presetCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} запись} few{{count} записи} many{{count} записей} other{{count} записи}}'**
  String presetCount(int count);

  /// No description provided for @setsEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Набор — это список сайтов, адресов и приложений с одним действием: напрямую, через VPN или блокировать. Наборов пока нет: создайте свой или импортируйте файлы наборов.'**
  String get setsEmpty;

  /// No description provided for @setNew.
  ///
  /// In ru, this message translates to:
  /// **'Новый набор'**
  String get setNew;

  /// No description provided for @setImport.
  ///
  /// In ru, this message translates to:
  /// **'Импорт'**
  String get setImport;

  /// No description provided for @setExport.
  ///
  /// In ru, this message translates to:
  /// **'Экспорт'**
  String get setExport;

  /// The filter of the system's file dialog (Windows, Linux) that shows every file, next to JSON
  ///
  /// In ru, this message translates to:
  /// **'Все файлы'**
  String get fileTypeAll;

  /// No description provided for @setFromRelay.
  ///
  /// In ru, this message translates to:
  /// **'От релея'**
  String get setFromRelay;

  /// No description provided for @setMine.
  ///
  /// In ru, this message translates to:
  /// **'Мой набор'**
  String get setMine;

  /// No description provided for @setCopy.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать в мои наборы'**
  String get setCopy;

  /// No description provided for @setEditTitle.
  ///
  /// In ru, this message translates to:
  /// **'Изменить набор'**
  String get setEditTitle;

  /// No description provided for @setDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить набор'**
  String get setDelete;

  /// No description provided for @setDeleteTitle.
  ///
  /// In ru, this message translates to:
  /// **'Удалить набор {name}?'**
  String setDeleteTitle(String name);

  /// No description provided for @setDeleteBody.
  ///
  /// In ru, this message translates to:
  /// **'Его сайты и адреса пойдут обычным маршрутом. Отменить это нельзя. Чтобы сохранить копию, сначала нажмите «Экспорт».'**
  String get setDeleteBody;

  /// No description provided for @delete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get delete;

  /// No description provided for @setName.
  ///
  /// In ru, this message translates to:
  /// **'Название'**
  String get setName;

  /// No description provided for @setAction.
  ///
  /// In ru, this message translates to:
  /// **'Действие'**
  String get setAction;

  /// No description provided for @setEntries.
  ///
  /// In ru, this message translates to:
  /// **'Сайты, адреса и приложения'**
  String get setEntries;

  /// No description provided for @setEntriesHint.
  ///
  /// In ru, this message translates to:
  /// **'Один домен, IP-адрес или приложение в строке'**
  String get setEntriesHint;

  /// No description provided for @setCount.
  ///
  /// In ru, this message translates to:
  /// **'Записей: {count}'**
  String setCount(int count);

  /// No description provided for @setBadLines.
  ///
  /// In ru, this message translates to:
  /// **'Не домен, не IP-адрес и не приложение, строки: {lines}'**
  String setBadLines(String lines);

  /// No description provided for @setNameRequired.
  ///
  /// In ru, this message translates to:
  /// **'Введите название'**
  String get setNameRequired;

  /// No description provided for @setNameTooLong.
  ///
  /// In ru, this message translates to:
  /// **'Не больше {max} символов'**
  String setNameTooLong(int max);

  /// No description provided for @setEmptyEntries.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте хотя бы один домен, IP-адрес или приложение'**
  String get setEmptyEntries;

  /// No description provided for @setTooMany.
  ///
  /// In ru, this message translates to:
  /// **'В наборе может быть не больше {max} записей'**
  String setTooMany(int max);

  /// No description provided for @errSetLimit.
  ///
  /// In ru, this message translates to:
  /// **'Наборов уже столько, сколько можно: {max}'**
  String errSetLimit(int max);

  /// No description provided for @errSetTotal.
  ///
  /// In ru, this message translates to:
  /// **'Во всех наборах вместе может быть не больше {max} записей'**
  String errSetTotal(int max);

  /// No description provided for @errSetEntry.
  ///
  /// In ru, this message translates to:
  /// **'Не домен, не IP-адрес и не приложение: {entry}'**
  String errSetEntry(String entry);

  /// No description provided for @errSetNotFound.
  ///
  /// In ru, this message translates to:
  /// **'Этого набора больше нет'**
  String get errSetNotFound;

  /// No description provided for @errSetRelayGone.
  ///
  /// In ru, this message translates to:
  /// **'На релее больше нет этого набора'**
  String get errSetRelayGone;

  /// No description provided for @errSetSchema.
  ///
  /// In ru, this message translates to:
  /// **'Это не файл набора Nearspan'**
  String get errSetSchema;

  /// No description provided for @errSetId.
  ///
  /// In ru, this message translates to:
  /// **'В файле неверный идентификатор набора'**
  String get errSetId;

  /// No description provided for @errSetDuplicate.
  ///
  /// In ru, this message translates to:
  /// **'Тот же набор есть в другом файле'**
  String get errSetDuplicate;

  /// No description provided for @errSetAction.
  ///
  /// In ru, this message translates to:
  /// **'Неизвестное действие'**
  String get errSetAction;

  /// No description provided for @errSetName.
  ///
  /// In ru, this message translates to:
  /// **'Название должно быть от 1 до 80 символов'**
  String get errSetName;

  /// No description provided for @errSetFileTooLarge.
  ///
  /// In ru, this message translates to:
  /// **'Файл больше 2 МБ'**
  String get errSetFileTooLarge;

  /// No description provided for @errSetFileUnreadable.
  ///
  /// In ru, this message translates to:
  /// **'Файл не читается'**
  String get errSetFileUnreadable;

  /// No description provided for @errSetFileJson.
  ///
  /// In ru, this message translates to:
  /// **'Файл повреждён или это не набор'**
  String get errSetFileJson;

  /// No description provided for @setImportConfirmTitle.
  ///
  /// In ru, this message translates to:
  /// **'Заменить наборы?'**
  String get setImportConfirmTitle;

  /// No description provided for @setImportConfirmBody.
  ///
  /// In ru, this message translates to:
  /// **'Эти наборы уже есть на устройстве. Файлы заменят их:'**
  String get setImportConfirmBody;

  /// No description provided for @setImportReplace.
  ///
  /// In ru, this message translates to:
  /// **'Заменить наборы'**
  String get setImportReplace;

  /// No description provided for @setImportSummary.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено: {added}. Обновлено: {updated}. Пропущено: {skipped}.'**
  String setImportSummary(int added, int updated, int skipped);

  /// No description provided for @setImportNone.
  ///
  /// In ru, this message translates to:
  /// **'Файлов наборов не нашлось'**
  String get setImportNone;

  /// No description provided for @setExportDone.
  ///
  /// In ru, this message translates to:
  /// **'Сохранено файлов: {count}'**
  String setExportDone(int count);

  /// No description provided for @setCopied.
  ///
  /// In ru, this message translates to:
  /// **'Скопировано в ваши наборы: {name}'**
  String setCopied(String name);

  /// No description provided for @routeSetBody.
  ///
  /// In ru, this message translates to:
  /// **'Сайты этого набора идут через этот маршрут.'**
  String get routeSetBody;

  /// No description provided for @yourRules.
  ///
  /// In ru, this message translates to:
  /// **'Ваши правила'**
  String get yourRules;

  /// No description provided for @noRules.
  ///
  /// In ru, this message translates to:
  /// **'Своих правил пока нет'**
  String get noRules;

  /// No description provided for @removeRule.
  ///
  /// In ru, this message translates to:
  /// **'Удалить правило {value}'**
  String removeRule(String value);

  /// No description provided for @kindSite.
  ///
  /// In ru, this message translates to:
  /// **'Сайт'**
  String get kindSite;

  /// No description provided for @kindIp.
  ///
  /// In ru, this message translates to:
  /// **'IP'**
  String get kindIp;

  /// No description provided for @kindApp.
  ///
  /// In ru, this message translates to:
  /// **'Приложение'**
  String get kindApp;

  /// No description provided for @activitySubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Какое приложение куда ходит, каким путём и почему'**
  String get activitySubtitle;

  /// No description provided for @live.
  ///
  /// In ru, this message translates to:
  /// **'В реальном времени'**
  String get live;

  /// No description provided for @filterAll.
  ///
  /// In ru, this message translates to:
  /// **'Все'**
  String get filterAll;

  /// No description provided for @viewConnections.
  ///
  /// In ru, this message translates to:
  /// **'Соединения'**
  String get viewConnections;

  /// No description provided for @viewApps.
  ///
  /// In ru, this message translates to:
  /// **'По приложениям'**
  String get viewApps;

  /// No description provided for @pathDirect.
  ///
  /// In ru, this message translates to:
  /// **'Напрямую'**
  String get pathDirect;

  /// No description provided for @pathMesh.
  ///
  /// In ru, this message translates to:
  /// **'Между устройствами'**
  String get pathMesh;

  /// No description provided for @pathVpn.
  ///
  /// In ru, this message translates to:
  /// **'VPN · {route}'**
  String pathVpn(String route);

  /// No description provided for @whyDefault.
  ///
  /// In ru, this message translates to:
  /// **'Правило по умолчанию: всё, что не в исключениях, идёт через VPN'**
  String get whyDefault;

  /// No description provided for @whyRule.
  ///
  /// In ru, this message translates to:
  /// **'Сработало правило: {rule}'**
  String whyRule(String rule);

  /// No description provided for @inProgress.
  ///
  /// In ru, this message translates to:
  /// **'идёт'**
  String get inProgress;

  /// No description provided for @unknownApp.
  ///
  /// In ru, this message translates to:
  /// **'Система'**
  String get unknownApp;

  /// No description provided for @noConnections.
  ///
  /// In ru, this message translates to:
  /// **'Соединений пока нет'**
  String get noConnections;

  /// No description provided for @sendDirect.
  ///
  /// In ru, this message translates to:
  /// **'Пускать {dest} напрямую'**
  String sendDirect(String dest);

  /// No description provided for @sendVpn.
  ///
  /// In ru, this message translates to:
  /// **'Пускать {dest} через VPN'**
  String sendVpn(String dest);

  /// No description provided for @privacyNote.
  ///
  /// In ru, this message translates to:
  /// **'Журнал хранится только на этом устройстве, 24 часа.'**
  String get privacyNote;

  /// No description provided for @devicesSubtitle.
  ///
  /// In ru, this message translates to:
  /// **'Ваша частная сеть'**
  String get devicesSubtitle;

  /// No description provided for @thisDevice.
  ///
  /// In ru, this message translates to:
  /// **'Этот компьютер · {name}'**
  String thisDevice(String name);

  /// No description provided for @allowRdp.
  ///
  /// In ru, this message translates to:
  /// **'Разрешить подключаться к этому ПК'**
  String get allowRdp;

  /// No description provided for @allowRdpBody.
  ///
  /// In ru, this message translates to:
  /// **'По RDP, только с ваших устройств. Порт закрыт для интернета и локальной сети.'**
  String get allowRdpBody;

  /// No description provided for @settingsLanguage.
  ///
  /// In ru, this message translates to:
  /// **'Язык'**
  String get settingsLanguage;

  /// No description provided for @languageSystem.
  ///
  /// In ru, this message translates to:
  /// **'Как в системе'**
  String get languageSystem;

  /// No description provided for @settingsAppearance.
  ///
  /// In ru, this message translates to:
  /// **'Внешний вид'**
  String get settingsAppearance;

  /// No description provided for @themeModeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Тема'**
  String get themeModeLabel;

  /// No description provided for @themeSystem.
  ///
  /// In ru, this message translates to:
  /// **'Как в системе'**
  String get themeSystem;

  /// No description provided for @themeDark.
  ///
  /// In ru, this message translates to:
  /// **'Тёмная'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In ru, this message translates to:
  /// **'Светлая'**
  String get themeLight;

  /// No description provided for @paletteLabel.
  ///
  /// In ru, this message translates to:
  /// **'Палитра'**
  String get paletteLabel;

  /// No description provided for @killSwitch.
  ///
  /// In ru, this message translates to:
  /// **'Kill switch'**
  String get killSwitch;

  /// No description provided for @killSwitchBody.
  ///
  /// In ru, this message translates to:
  /// **'Если все маршруты недоступны, интернет закрывается, пока VPN не вернётся. Локальная сеть и RDP работают. Если выключить — на это время трафик идёт напрямую, без защиты.'**
  String get killSwitchBody;

  /// No description provided for @version.
  ///
  /// In ru, this message translates to:
  /// **'Версия {version}'**
  String version(String version);

  /// No description provided for @welcomeTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добро пожаловать'**
  String get welcomeTitle;

  /// No description provided for @welcomeBody.
  ///
  /// In ru, this message translates to:
  /// **'Выберите язык. Сменить его можно в любой момент в настройках.'**
  String get welcomeBody;

  /// No description provided for @next.
  ///
  /// In ru, this message translates to:
  /// **'Дальше'**
  String get next;

  /// No description provided for @back.
  ///
  /// In ru, this message translates to:
  /// **'Назад'**
  String get back;

  /// No description provided for @enrollTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте это устройство в релей'**
  String get enrollTitle;

  /// No description provided for @enrollBody.
  ///
  /// In ru, this message translates to:
  /// **'Введите адрес сервера релея и ключ подключения. Их выдаёт панель релея или любое ваше устройство с Nearspan: «Устройства → Добавить устройство». Ссылка с ними заполнит оба поля сразу.'**
  String get enrollBody;

  /// No description provided for @enrollButton.
  ///
  /// In ru, this message translates to:
  /// **'Добавить в релей'**
  String get enrollButton;

  /// No description provided for @doneTitle.
  ///
  /// In ru, this message translates to:
  /// **'Всё готово'**
  String get doneTitle;

  /// No description provided for @doneBody.
  ///
  /// In ru, this message translates to:
  /// **'Устройство добавлено. Маршруты настроены автоматически.'**
  String get doneBody;

  /// No description provided for @startUsing.
  ///
  /// In ru, this message translates to:
  /// **'Подключиться'**
  String get startUsing;

  /// No description provided for @unitB.
  ///
  /// In ru, this message translates to:
  /// **'{n} Б'**
  String unitB(String n);

  /// No description provided for @unitKB.
  ///
  /// In ru, this message translates to:
  /// **'{n} КБ'**
  String unitKB(String n);

  /// No description provided for @unitMB.
  ///
  /// In ru, this message translates to:
  /// **'{n} МБ'**
  String unitMB(String n);

  /// No description provided for @unitGB.
  ///
  /// In ru, this message translates to:
  /// **'{n} ГБ'**
  String unitGB(String n);

  /// No description provided for @devicesCount.
  ///
  /// In ru, this message translates to:
  /// **'{online} из {total} в сети'**
  String devicesCount(int online, int total);

  /// No description provided for @meshStopped.
  ///
  /// In ru, this message translates to:
  /// **'Частная сеть выключена: устройства не видят этот ПК.'**
  String get meshStopped;

  /// No description provided for @deviceOnline.
  ///
  /// In ru, this message translates to:
  /// **'в сети'**
  String get deviceOnline;

  /// No description provided for @deviceOffline.
  ///
  /// In ru, this message translates to:
  /// **'не в сети'**
  String get deviceOffline;

  /// No description provided for @deviceThis.
  ///
  /// In ru, this message translates to:
  /// **'этот ПК'**
  String get deviceThis;

  /// No description provided for @pathDirectMs.
  ///
  /// In ru, this message translates to:
  /// **'Напрямую · {ms} мс'**
  String pathDirectMs(int ms);

  /// No description provided for @pathRelayMs.
  ///
  /// In ru, this message translates to:
  /// **'{ms} мс · через релей ({relay})'**
  String pathRelayMs(String relay, int ms);

  /// No description provided for @pathFailed.
  ///
  /// In ru, this message translates to:
  /// **'Нет связи: {error}'**
  String pathFailed(String error);

  /// No description provided for @checkPath.
  ///
  /// In ru, this message translates to:
  /// **'Проверить связь'**
  String get checkPath;

  /// No description provided for @connectRdp.
  ///
  /// In ru, this message translates to:
  /// **'Подключиться'**
  String get connectRdp;

  /// No description provided for @rdpOn.
  ///
  /// In ru, this message translates to:
  /// **'Включено · порт открыт только для ваших устройств'**
  String get rdpOn;

  /// No description provided for @rdpPeerSignIn.
  ///
  /// In ru, this message translates to:
  /// **'Вход: {user} и пароль этой учётной записи Windows (PIN не подойдёт)'**
  String rdpPeerSignIn(String user);

  /// No description provided for @rdpPeerSignInUnknown.
  ///
  /// In ru, this message translates to:
  /// **'Вход: учётная запись Windows того компьютера и её пароль (PIN не подойдёт)'**
  String get rdpPeerSignInUnknown;

  /// No description provided for @rdpPeerNotReady.
  ///
  /// In ru, this message translates to:
  /// **'Этот ПК не принимает подключения. На нём: Nearspan → «Устройства» → «Разрешить подключаться к этому ПК».'**
  String get rdpPeerNotReady;

  /// No description provided for @rdpPeerNoPassword.
  ///
  /// In ru, this message translates to:
  /// **'У учётной записи {user} нет пароля: Windows не пустит с ней удалённо. Задайте пароль на том компьютере.'**
  String rdpPeerNoPassword(String user);

  /// No description provided for @rdpNoPassword.
  ///
  /// In ru, this message translates to:
  /// **'У вашей учётной записи Windows нет пароля: войти с ней удалённо нельзя. Задайте пароль в параметрах Windows.'**
  String get rdpNoPassword;

  /// No description provided for @rdpOff.
  ///
  /// In ru, this message translates to:
  /// **'Выключено · к этому ПК нельзя подключиться'**
  String get rdpOff;

  /// No description provided for @rdpUnsupported.
  ///
  /// In ru, this message translates to:
  /// **'Windows {edition} не принимает входящие подключения RDP. С этого ПК можно подключаться к другим.'**
  String rdpUnsupported(String edition);

  /// No description provided for @rdpBuiltinOpen.
  ///
  /// In ru, this message translates to:
  /// **'Встроенные правила Windows пускают RDP с любого адреса, а не только с ваших устройств.'**
  String get rdpBuiltinOpen;

  /// No description provided for @rdpCloseBuiltin.
  ///
  /// In ru, this message translates to:
  /// **'Пускать только мои устройства'**
  String get rdpCloseBuiltin;

  /// No description provided for @rdpSignInHint.
  ///
  /// In ru, this message translates to:
  /// **'Входите под своей учётной записью Windows с паролем: вход по PIN для RDP не подходит.'**
  String get rdpSignInHint;

  /// No description provided for @enrollCodeLabel.
  ///
  /// In ru, this message translates to:
  /// **'Ключ подключения'**
  String get enrollCodeLabel;

  /// No description provided for @enrollServerLabel.
  ///
  /// In ru, this message translates to:
  /// **'Адрес сервера'**
  String get enrollServerLabel;

  /// No description provided for @enrollServerRequired.
  ///
  /// In ru, this message translates to:
  /// **'Введите адрес сервера'**
  String get enrollServerRequired;

  /// No description provided for @enrollKeyRequired.
  ///
  /// In ru, this message translates to:
  /// **'Введите ключ подключения'**
  String get enrollKeyRequired;

  /// No description provided for @errInvalidCode.
  ///
  /// In ru, this message translates to:
  /// **'Ключ подключения не подошёл или истёк — попросите новый'**
  String get errInvalidCode;

  /// No description provided for @errKeyNotOnServer.
  ///
  /// In ru, this message translates to:
  /// **'Ключ подключения не подошёл к {server}: он неверный, истёк или выдан другим сервером. Проверьте адрес и ключ или попросите новый ключ.'**
  String errKeyNotOnServer(String server);

  /// No description provided for @errServerUnreachable.
  ///
  /// In ru, this message translates to:
  /// **'Не удаётся связаться с {server}. Проверьте адрес и интернет и попробуйте ещё раз.'**
  String errServerUnreachable(String server);

  /// No description provided for @errInvalidServer.
  ///
  /// In ru, this message translates to:
  /// **'Это не адрес сервера. Введите домен или IP-адрес, например relay.example.com.'**
  String get errInvalidServer;

  /// No description provided for @errInvalidLink.
  ///
  /// In ru, this message translates to:
  /// **'В ссылке неверный адрес. Скопируйте ссылку ещё раз или введите адрес сервера и ключ.'**
  String get errInvalidLink;

  /// No description provided for @linkEnrolledTitle.
  ///
  /// In ru, this message translates to:
  /// **'Это устройство уже добавлено'**
  String get linkEnrolledTitle;

  /// No description provided for @linkEnrolledBody.
  ///
  /// In ru, this message translates to:
  /// **'Оно подключено к релею {server}, поэтому ссылка не использована и ничего не изменилось. Чтобы перенести устройство на другой релей, сначала нажмите «Отключить релей» в настройках, затем откройте ссылку снова.'**
  String linkEnrolledBody(String server);

  /// No description provided for @linkUnreadable.
  ///
  /// In ru, this message translates to:
  /// **'Эта ссылка не подходит для подключения. Скопируйте ссылку в панели релея ещё раз или введите адрес сервера и ключ.'**
  String get linkUnreadable;

  /// No description provided for @errRateLimited.
  ///
  /// In ru, this message translates to:
  /// **'Слишком много попыток — подождите 15 минут'**
  String get errRateLimited;

  /// No description provided for @errInactive.
  ///
  /// In ru, this message translates to:
  /// **'Аккаунт неактивен — обратитесь к администратору'**
  String get errInactive;

  /// No description provided for @errDeviceLimit.
  ///
  /// In ru, this message translates to:
  /// **'Достигнут предел устройств — отзовите старое в панели'**
  String get errDeviceLimit;

  /// No description provided for @errPanelUnavailable.
  ///
  /// In ru, this message translates to:
  /// **'Сервер недоступен — проверьте интернет и попробуйте ещё раз'**
  String get errPanelUnavailable;

  /// No description provided for @errRevoked.
  ///
  /// In ru, this message translates to:
  /// **'Это устройство отозвано. Введите новый ключ подключения, чтобы подключить его снова.'**
  String get errRevoked;

  /// No description provided for @errGeneric.
  ///
  /// In ru, this message translates to:
  /// **'Не получилось: {error}'**
  String errGeneric(String error);

  /// No description provided for @addDevice.
  ///
  /// In ru, this message translates to:
  /// **'Добавить устройство'**
  String get addDevice;

  /// No description provided for @addDeviceTitle.
  ///
  /// In ru, this message translates to:
  /// **'Ключ подключения для нового устройства'**
  String get addDeviceTitle;

  /// No description provided for @addDeviceBody.
  ///
  /// In ru, this message translates to:
  /// **'Установите Nearspan на новом устройстве и введите адрес сервера и этот ключ или вставьте туда ссылку. Ключ одноразовый и действует 10 минут.'**
  String get addDeviceBody;

  /// No description provided for @copyServer.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать адрес сервера'**
  String get copyServer;

  /// No description provided for @copyKey.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать ключ'**
  String get copyKey;

  /// No description provided for @close.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть'**
  String get close;

  /// The brand's shared dialog.unsaved.* strings: asked when a window with unsaved input is closed by Esc, Back or its close arrow (rule dlg-keep).
  ///
  /// In ru, this message translates to:
  /// **'Закрыть без сохранения?'**
  String get dialogUnsavedTitle;

  /// No description provided for @dialogUnsavedBody.
  ///
  /// In ru, this message translates to:
  /// **'То, что вы ввели в этом окне, пропадёт.'**
  String get dialogUnsavedBody;

  /// No description provided for @dialogUnsavedKeep.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить ввод'**
  String get dialogUnsavedKeep;

  /// No description provided for @dialogUnsavedDiscard.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть без сохранения'**
  String get dialogUnsavedDiscard;

  /// No description provided for @refreshConfig.
  ///
  /// In ru, this message translates to:
  /// **'Обновить настройки с сервера'**
  String get refreshConfig;

  /// No description provided for @configUpdated.
  ///
  /// In ru, this message translates to:
  /// **'Настройки обновлены'**
  String get configUpdated;

  /// No description provided for @configUnchanged.
  ///
  /// In ru, this message translates to:
  /// **'Настройки уже актуальные'**
  String get configUnchanged;

  /// No description provided for @enterNewCode.
  ///
  /// In ru, this message translates to:
  /// **'Ввести новый ключ подключения'**
  String get enterNewCode;

  /// No description provided for @deviceIdentity.
  ///
  /// In ru, this message translates to:
  /// **'Устройство {id} · {server}'**
  String deviceIdentity(String id, String server);

  /// No description provided for @stateRetrying.
  ///
  /// In ru, this message translates to:
  /// **'Нет связи'**
  String get stateRetrying;

  /// No description provided for @stateRetryingSub.
  ///
  /// In ru, this message translates to:
  /// **'Повтор через {seconds} с'**
  String stateRetryingSub(int seconds);

  /// No description provided for @autoConnect.
  ///
  /// In ru, this message translates to:
  /// **'Подключаться автоматически'**
  String get autoConnect;

  /// No description provided for @autoConnectBody.
  ///
  /// In ru, this message translates to:
  /// **'При включении компьютера и после сбоев Nearspan подключится автоматически'**
  String get autoConnectBody;

  /// No description provided for @launchAtLogin.
  ///
  /// In ru, this message translates to:
  /// **'Запускать в трее при входе в систему'**
  String get launchAtLogin;

  /// No description provided for @launchAtLoginBody.
  ///
  /// In ru, this message translates to:
  /// **'Nearspan запустится свёрнутым в значок в трее, когда вы входите в систему.'**
  String get launchAtLoginBody;

  /// No description provided for @customRoutesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Свои маршруты'**
  String get customRoutesTitle;

  /// No description provided for @customRoutesBody.
  ///
  /// In ru, this message translates to:
  /// **'Если маршруты релея недоступны (например, при «белых списках»), Nearspan перейдёт на ваши. Вставьте ссылку, ключ, конфиг или адрес подписки.'**
  String get customRoutesBody;

  /// No description provided for @customRoutesHint.
  ///
  /// In ru, this message translates to:
  /// **'vless://… или https://…/sub'**
  String get customRoutesHint;

  /// No description provided for @customRoutesAdded.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено маршрутов: {count}'**
  String customRoutesAdded(int count);

  /// No description provided for @customRoutesEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Своих маршрутов нет — используются только маршруты релея'**
  String get customRoutesEmpty;

  /// No description provided for @routeCustomBadge.
  ///
  /// In ru, this message translates to:
  /// **'свой'**
  String get routeCustomBadge;

  /// No description provided for @subscriptionsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Подписки'**
  String get subscriptionsTitle;

  /// No description provided for @subscriptionInfo.
  ///
  /// In ru, this message translates to:
  /// **'Маршрутов: {count} · обновлено {time}'**
  String subscriptionInfo(int count, String time);

  /// No description provided for @subscriptionError.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось обновить: {error}'**
  String subscriptionError(String error);

  /// No description provided for @refreshSubscriptions.
  ///
  /// In ru, this message translates to:
  /// **'Обновить подписки'**
  String get refreshSubscriptions;

  /// No description provided for @remove.
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get remove;

  /// No description provided for @detectedMany.
  ///
  /// In ru, this message translates to:
  /// **'Распознано: {count}'**
  String detectedMany(int count);

  /// No description provided for @detectedSkipped.
  ///
  /// In ru, this message translates to:
  /// **'не распознано: {count}'**
  String detectedSkipped(int count);

  /// No description provided for @rulesAdded.
  ///
  /// In ru, this message translates to:
  /// **'Готово: {count} → {action}'**
  String rulesAdded(int count, String action);

  /// No description provided for @smartFieldBulkHint.
  ///
  /// In ru, this message translates to:
  /// **'Можно вставить сразу список — через запятую, пробел или с новой строки'**
  String get smartFieldBulkHint;

  /// No description provided for @rdpSetup.
  ///
  /// In ru, this message translates to:
  /// **'Настроить удалённый доступ'**
  String get rdpSetup;

  /// No description provided for @rdpSetupBody.
  ///
  /// In ru, this message translates to:
  /// **'Одной кнопкой: включит удалённый рабочий стол и NLA, запустит службу, откроет брандмауэр только для ваших устройств и разрешит вход вашей учётной записи.'**
  String get rdpSetupBody;

  /// No description provided for @rdpRepair.
  ///
  /// In ru, this message translates to:
  /// **'Исправить настройку'**
  String get rdpRepair;

  /// No description provided for @rdpTurnOff.
  ///
  /// In ru, this message translates to:
  /// **'Отключить доступ'**
  String get rdpTurnOff;

  /// No description provided for @rdpDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово — к этому ПК можно подключаться с ваших устройств'**
  String get rdpDone;

  /// No description provided for @rdpCheckEnabled.
  ///
  /// In ru, this message translates to:
  /// **'Удалённый рабочий стол включён'**
  String get rdpCheckEnabled;

  /// No description provided for @rdpCheckNla.
  ///
  /// In ru, this message translates to:
  /// **'NLA включена'**
  String get rdpCheckNla;

  /// No description provided for @rdpCheckService.
  ///
  /// In ru, this message translates to:
  /// **'Служба удалённых рабочих столов запущена'**
  String get rdpCheckService;

  /// No description provided for @rdpCheckFirewall.
  ///
  /// In ru, this message translates to:
  /// **'Брандмауэр: RDP только с ваших устройств'**
  String get rdpCheckFirewall;

  /// No description provided for @rdpCheckPing.
  ///
  /// In ru, this message translates to:
  /// **'Брандмауэр: ping с ваших устройств'**
  String get rdpCheckPing;

  /// No description provided for @rdpCheckUser.
  ///
  /// In ru, this message translates to:
  /// **'Учётной записи {user} разрешён вход'**
  String rdpCheckUser(String user);

  /// No description provided for @rdpCheckListening.
  ///
  /// In ru, this message translates to:
  /// **'Порт 3389 принимает подключения'**
  String get rdpCheckListening;

  /// No description provided for @errNeedsAdmin.
  ///
  /// In ru, this message translates to:
  /// **'Нужны права администратора. Переустановите Nearspan — служба выполнит настройку сама.'**
  String get errNeedsAdmin;

  /// No description provided for @meshAlways.
  ///
  /// In ru, this message translates to:
  /// **'Частная сеть всегда включена'**
  String get meshAlways;

  /// No description provided for @meshAlwaysBody.
  ///
  /// In ru, this message translates to:
  /// **'Устройства могут подключаться к этому ПК, даже когда VPN выключен'**
  String get meshAlwaysBody;

  /// No description provided for @stateOffMeshSub.
  ///
  /// In ru, this message translates to:
  /// **'VPN выключен · частная сеть работает, RDP доступен'**
  String get stateOffMeshSub;

  /// No description provided for @stateRetryingMeshSub.
  ///
  /// In ru, this message translates to:
  /// **'Повтор через {seconds} с · RDP доступен'**
  String stateRetryingMeshSub(int seconds);

  /// No description provided for @settingsConnection.
  ///
  /// In ru, this message translates to:
  /// **'Подключение'**
  String get settingsConnection;

  /// No description provided for @settingsDevice.
  ///
  /// In ru, this message translates to:
  /// **'Это устройство'**
  String get settingsDevice;

  /// No description provided for @meshNeedsLogin.
  ///
  /// In ru, this message translates to:
  /// **'Это устройство вышло из частной сети: введите новый ключ подключения.'**
  String get meshNeedsLogin;

  /// No description provided for @backToApp.
  ///
  /// In ru, this message translates to:
  /// **'Вернуться в приложение'**
  String get backToApp;

  /// No description provided for @errVpnPermission.
  ///
  /// In ru, this message translates to:
  /// **'Без разрешения на VPN Android не даст подключиться. Нажмите «Подключить» ещё раз и разрешите.'**
  String get errVpnPermission;

  /// No description provided for @rdpPhoneTitle.
  ///
  /// In ru, this message translates to:
  /// **'Подключение к {name}'**
  String rdpPhoneTitle(String name);

  /// No description provided for @rdpPhoneSteps.
  ///
  /// In ru, this message translates to:
  /// **'Адрес скопируется. В Windows App нажмите «+» → «Добавить ПК», вставьте адрес и войдите под учётной записью Windows с паролем (PIN не подходит). Это нужно один раз, дальше ПК будет в списке.'**
  String get rdpPhoneSteps;

  /// No description provided for @rdpPhoneOpen.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать адрес и открыть Windows App'**
  String get rdpPhoneOpen;

  /// No description provided for @diagnostics.
  ///
  /// In ru, this message translates to:
  /// **'Диагностика'**
  String get diagnostics;

  /// No description provided for @diagnosticsBody.
  ///
  /// In ru, this message translates to:
  /// **'Журнал ядра для разбора проблем. В нём адреса и маршруты, но нет паролей и ключей.'**
  String get diagnosticsBody;

  /// No description provided for @showLog.
  ///
  /// In ru, this message translates to:
  /// **'Показать журнал'**
  String get showLog;

  /// No description provided for @copyLog.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать журнал'**
  String get copyLog;

  /// No description provided for @copied.
  ///
  /// In ru, this message translates to:
  /// **'Скопировано'**
  String get copied;

  /// No description provided for @agentsTitle.
  ///
  /// In ru, this message translates to:
  /// **'ИИ-агенты'**
  String get agentsTitle;

  /// Settings, AI agents: what agents connected over MCP see and, when allowed, change; the one warning. No product names.
  ///
  /// In ru, this message translates to:
  /// **'Агенты видят состояние VPN, маршруты, журнал соединений, устройства и исключения, а с разрешением закрепляют маршруты и управляют исключениями и наборами правил. Агент, который запускает программы на этом компьютере, может обратиться к ядру напрямую, поэтому подключайте только тех, кому доверяете.'**
  String get agentsBody;

  /// Settings, AI agents, client Claude Desktop: where the JSON below goes. The menu path names the app's own menu items.
  ///
  /// In ru, this message translates to:
  /// **'Settings → Developer → Edit Config: вставьте это и перезапустите приложение.'**
  String get agentsDesktopHint;

  /// Settings, AI agents, client Claude Code: the command below is for PowerShell.
  ///
  /// In ru, this message translates to:
  /// **'Выполните это в PowerShell.'**
  String get agentsCodeHint;

  /// No description provided for @agentsCopy.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать'**
  String get agentsCopy;

  /// No description provided for @stateBlockingSub.
  ///
  /// In ru, this message translates to:
  /// **'До подключения VPN · повтор через {seconds} с'**
  String stateBlockingSub(int seconds);

  /// The VPN is wanted but has nothing to connect through (the relay revoked this device); the kill switch keeps the internet closed until the user turns the VPN off.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите «Отключить», чтобы открыть его'**
  String get stateHeldSub;

  /// No description provided for @killSwitchFailed.
  ///
  /// In ru, this message translates to:
  /// **'Kill switch не включился: {error}'**
  String killSwitchFailed(String error);

  /// No description provided for @trayOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть Nearspan'**
  String get trayOpen;

  /// No description provided for @trayQuit.
  ///
  /// In ru, this message translates to:
  /// **'Закрыть окно и значок (VPN продолжит работать)'**
  String get trayQuit;

  /// No description provided for @stateFailOpenSub.
  ///
  /// In ru, this message translates to:
  /// **'Трафик идёт напрямую (kill switch выключен) · проверка через {seconds} с'**
  String stateFailOpenSub(int seconds);

  /// No description provided for @stateStuck.
  ///
  /// In ru, this message translates to:
  /// **'VPN не запускается'**
  String get stateStuck;

  /// No description provided for @stateStuckSub.
  ///
  /// In ru, this message translates to:
  /// **'Сетевой адаптер занят, нужна перезагрузка'**
  String get stateStuckSub;

  /// No description provided for @adapterStuckTitle.
  ///
  /// In ru, this message translates to:
  /// **'Поможет перезагрузка'**
  String get adapterStuckTitle;

  /// No description provided for @adapterStuckBody.
  ///
  /// In ru, this message translates to:
  /// **'Система не освобождает сетевой адаптер прошлого подключения, поэтому VPN не запускается.'**
  String get adapterStuckBody;

  /// No description provided for @adapterStuckHeld.
  ///
  /// In ru, this message translates to:
  /// **'До перезагрузки защита от утечек держит интернет закрытым.'**
  String get adapterStuckHeld;

  /// No description provided for @notRecoveringTitle.
  ///
  /// In ru, this message translates to:
  /// **'VPN не восстановился сам'**
  String get notRecoveringTitle;

  /// No description provided for @notRecoveringBody.
  ///
  /// In ru, this message translates to:
  /// **'Сервер отвечает, но через VPN ничего не проходит. Новое подключение не помогло. Попробуйте перезагрузить компьютер.'**
  String get notRecoveringBody;

  /// No description provided for @updateRestartTitle.
  ///
  /// In ru, this message translates to:
  /// **'Перезагрузите компьютер, чтобы закончить обновление'**
  String get updateRestartTitle;

  /// No description provided for @updateRestartBody.
  ///
  /// In ru, this message translates to:
  /// **'Прежняя версия Nearspan не завершилась. Новая запустится после перезагрузки, а до неё VPN и частная сеть выключены.'**
  String get updateRestartBody;

  /// No description provided for @restartComputer.
  ///
  /// In ru, this message translates to:
  /// **'Перезагрузить'**
  String get restartComputer;

  /// No description provided for @openWithoutVpn.
  ///
  /// In ru, this message translates to:
  /// **'Открыть интернет без VPN'**
  String get openWithoutVpn;

  /// No description provided for @restartConfirmTitle.
  ///
  /// In ru, this message translates to:
  /// **'Перезагрузить компьютер?'**
  String get restartConfirmTitle;

  /// No description provided for @restartConfirmBody.
  ///
  /// In ru, this message translates to:
  /// **'Сначала сохраните работу в открытых программах: они закроются.'**
  String get restartConfirmBody;

  /// No description provided for @restartFailed.
  ///
  /// In ru, this message translates to:
  /// **'Перезагрузка не началась. Перезагрузите компьютер через меню «Пуск».'**
  String get restartFailed;

  /// No description provided for @stateNoDns.
  ///
  /// In ru, this message translates to:
  /// **'Сайты не открываются'**
  String get stateNoDns;

  /// No description provided for @stateNoDnsSub.
  ///
  /// In ru, this message translates to:
  /// **'{route} отвечает, но имена сайтов не находятся'**
  String stateNoDnsSub(String route);

  /// No description provided for @updatesTitle.
  ///
  /// In ru, this message translates to:
  /// **'Обновления'**
  String get updatesTitle;

  /// No description provided for @updateChecking.
  ///
  /// In ru, this message translates to:
  /// **'Проверка обновлений…'**
  String get updateChecking;

  /// No description provided for @updateDownloading.
  ///
  /// In ru, this message translates to:
  /// **'Загрузка версии {version} · {percent}%'**
  String updateDownloading(String version, int percent);

  /// No description provided for @updateReady.
  ///
  /// In ru, this message translates to:
  /// **'Доступна версия {version}'**
  String updateReady(String version);

  /// No description provided for @updateInstalling.
  ///
  /// In ru, this message translates to:
  /// **'Устанавливаю {version} — приложение перезапустится'**
  String updateInstalling(String version);

  /// No description provided for @updateFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось обновиться: {error}'**
  String updateFailed(String error);

  /// Updates card: the check could not reach the update server (DNS, no connection); the core tries again by itself.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось связаться с сервером обновлений. Nearspan попробует ещё раз позже.'**
  String get updateOffline;

  /// No description provided for @updateUpToDate.
  ///
  /// In ru, this message translates to:
  /// **'Установлена последняя версия'**
  String get updateUpToDate;

  /// No description provided for @updateDevBuild.
  ///
  /// In ru, this message translates to:
  /// **'Сборка для разработки: обновления выключены'**
  String get updateDevBuild;

  /// No description provided for @updateCheck.
  ///
  /// In ru, this message translates to:
  /// **'Проверить'**
  String get updateCheck;

  /// No description provided for @updateInstall.
  ///
  /// In ru, this message translates to:
  /// **'Установить'**
  String get updateInstall;

  /// No description provided for @updateInstallVersion.
  ///
  /// In ru, this message translates to:
  /// **'Установить обновление {version}'**
  String updateInstallVersion(String version);

  /// No description provided for @updateBeta.
  ///
  /// In ru, this message translates to:
  /// **'Бета-версии'**
  String get updateBeta;

  /// No description provided for @updateBetaBody.
  ///
  /// In ru, this message translates to:
  /// **'Получать новые версии раньше, до общего выпуска'**
  String get updateBetaBody;

  /// No description provided for @shareStats.
  ///
  /// In ru, this message translates to:
  /// **'Отправлять статистику использования'**
  String get shareStats;

  /// No description provided for @shareStatsBody.
  ///
  /// In ru, this message translates to:
  /// **'Версия, система, запуски и длительность сеансов. Без файлов, имён и адресов.'**
  String get shareStatsBody;

  /// Settings, Privacy, under the statistics switch: the random number of this installation (ProAnima Brand settings.install_id.*)
  ///
  /// In ru, this message translates to:
  /// **'Номер установки'**
  String get installIdLabel;

  /// No description provided for @installIdHint.
  ///
  /// In ru, this message translates to:
  /// **'По нему студия найдёт данные этой установки, если вы попросите их удалить.'**
  String get installIdHint;

  /// Title of the message with the number replaced when the statistics were turned off
  ///
  /// In ru, this message translates to:
  /// **'Прежний номер установки'**
  String get installIdOld;

  /// No description provided for @installIdOldHint.
  ///
  /// In ru, this message translates to:
  /// **'Чтобы студия удалила уже отправленное, пришлите этот номер на {email}. Позже он здесь не появится.'**
  String installIdOldHint(String email);

  /// No description provided for @installIdCopied.
  ///
  /// In ru, this message translates to:
  /// **'Номер скопирован'**
  String get installIdCopied;

  /// No description provided for @serverReports.
  ///
  /// In ru, this message translates to:
  /// **'Сообщать серверу о работе подключения'**
  String get serverReports;

  /// No description provided for @serverReportsBody.
  ///
  /// In ru, this message translates to:
  /// **'Раз в 15 минут устройство сообщает серверу Relay, какие маршруты отвечают и как быстро. Адреса сайтов, объём трафика и адреса ваших собственных маршрутов не передаются.'**
  String get serverReportsBody;

  /// No description provided for @consentTitle.
  ///
  /// In ru, this message translates to:
  /// **'Помочь улучшить Nearspan?'**
  String get consentTitle;

  /// No description provided for @consentBody.
  ///
  /// In ru, this message translates to:
  /// **'Nearspan может отправлять в студию обезличенную статистику: версию, систему, запуски и длительность сеансов. Файлы, имена и адреса не отправляются. Решение можно изменить в Настройках → Конфиденциальность.'**
  String get consentBody;

  /// No description provided for @consentUpdates.
  ///
  /// In ru, this message translates to:
  /// **'Проверка обновлений работает отдельно и передаёт версию, систему и случайный номер установки.'**
  String get consentUpdates;

  /// No description provided for @consentYes.
  ///
  /// In ru, this message translates to:
  /// **'Отправлять статистику'**
  String get consentYes;

  /// No description provided for @consentNo.
  ///
  /// In ru, this message translates to:
  /// **'Не отправлять'**
  String get consentNo;

  /// No description provided for @settingsPrivacy.
  ///
  /// In ru, this message translates to:
  /// **'Конфиденциальность'**
  String get settingsPrivacy;

  /// No description provided for @errInstallPermission.
  ///
  /// In ru, this message translates to:
  /// **'Разрешите Nearspan устанавливать приложения (экран уже открыт), затем нажмите «Установить» ещё раз'**
  String get errInstallPermission;

  /// No description provided for @save.
  ///
  /// In ru, this message translates to:
  /// **'Сохранить'**
  String get save;

  /// No description provided for @routesDragHint.
  ///
  /// In ru, this message translates to:
  /// **'Перетащите номер, чтобы изменить приоритет'**
  String get routesDragHint;

  /// No description provided for @routesDownGroup.
  ///
  /// In ru, this message translates to:
  /// **'Не отвечают ({count}) — вернутся на своё место, как только оживут'**
  String routesDownGroup(int count);

  /// No description provided for @routesShowAll.
  ///
  /// In ru, this message translates to:
  /// **'Показать все маршруты ({count})'**
  String routesShowAll(int count);

  /// No description provided for @routesShowFewer.
  ///
  /// In ru, this message translates to:
  /// **'Свернуть'**
  String get routesShowFewer;

  /// No description provided for @networkTitle.
  ///
  /// In ru, this message translates to:
  /// **'Частная сеть'**
  String get networkTitle;

  /// No description provided for @networkBody.
  ///
  /// In ru, this message translates to:
  /// **'Устройства одной сети видят друг друга: RDP работает без проброса портов и даже с выключенным VPN.'**
  String get networkBody;

  /// No description provided for @networkRelay.
  ///
  /// In ru, this message translates to:
  /// **'Nearspan Relay'**
  String get networkRelay;

  /// No description provided for @networkHeadscale.
  ///
  /// In ru, this message translates to:
  /// **'Свой Headscale'**
  String get networkHeadscale;

  /// No description provided for @networkTailscale.
  ///
  /// In ru, this message translates to:
  /// **'Tailscale'**
  String get networkTailscale;

  /// No description provided for @networkNone.
  ///
  /// In ru, this message translates to:
  /// **'Без частной сети'**
  String get networkNone;

  /// No description provided for @networkRelayBody.
  ///
  /// In ru, this message translates to:
  /// **'Сеть вашего релея: в неё попадают все устройства, подключённые по ключу подключения, с папками из панели.'**
  String get networkRelayBody;

  /// No description provided for @networkHeadscaleBody.
  ///
  /// In ru, this message translates to:
  /// **'Ваш сервер Headscale: укажите его адрес и ключ (preauth key) для этого устройства.'**
  String get networkHeadscaleBody;

  /// No description provided for @networkTailscaleBody.
  ///
  /// In ru, this message translates to:
  /// **'Официальный Tailscale: после «Присоединиться» войдите в свой аккаунт в браузере.'**
  String get networkTailscaleBody;

  /// No description provided for @networkNoneBody.
  ///
  /// In ru, this message translates to:
  /// **'Только VPN: другие устройства не смогут подключиться к этому по RDP.'**
  String get networkNoneBody;

  /// No description provided for @headscaleUrl.
  ///
  /// In ru, this message translates to:
  /// **'Адрес Headscale'**
  String get headscaleUrl;

  /// No description provided for @headscaleKey.
  ///
  /// In ru, this message translates to:
  /// **'Ключ устройства (preauth key)'**
  String get headscaleKey;

  /// No description provided for @headscaleKeyHint.
  ///
  /// In ru, this message translates to:
  /// **'На сервере: headscale preauthkeys create --user <имя>'**
  String get headscaleKeyHint;

  /// No description provided for @networkJoin.
  ///
  /// In ru, this message translates to:
  /// **'Присоединиться'**
  String get networkJoin;

  /// No description provided for @networkJoined.
  ///
  /// In ru, this message translates to:
  /// **'Подключено'**
  String get networkJoined;

  /// No description provided for @tailscaleSignIn.
  ///
  /// In ru, this message translates to:
  /// **'Войти в Tailscale'**
  String get tailscaleSignIn;

  /// No description provided for @tailscaleSignInBody.
  ///
  /// In ru, this message translates to:
  /// **'Войдите в браузере — устройство появится в сети'**
  String get tailscaleSignInBody;

  /// No description provided for @networkOnline.
  ///
  /// In ru, this message translates to:
  /// **'Сеть {name} работает'**
  String networkOnline(String name);

  /// No description provided for @networkUnnamed.
  ///
  /// In ru, this message translates to:
  /// **'Частная сеть работает'**
  String get networkUnnamed;

  /// No description provided for @networkConnecting.
  ///
  /// In ru, this message translates to:
  /// **'Подключение к сети…'**
  String get networkConnecting;

  /// No description provided for @meshNeedsSignIn.
  ///
  /// In ru, this message translates to:
  /// **'Сеть просит войти заново или ввести новый ключ.'**
  String get meshNeedsSignIn;

  /// No description provided for @devicesSearch.
  ///
  /// In ru, this message translates to:
  /// **'Поиск устройств'**
  String get devicesSearch;

  /// No description provided for @foldersRelay.
  ///
  /// In ru, this message translates to:
  /// **'Папки релея'**
  String get foldersRelay;

  /// No description provided for @foldersLocal.
  ///
  /// In ru, this message translates to:
  /// **'Свои папки'**
  String get foldersLocal;

  /// No description provided for @folderNew.
  ///
  /// In ru, this message translates to:
  /// **'Новая папка'**
  String get folderNew;

  /// No description provided for @folderName.
  ///
  /// In ru, this message translates to:
  /// **'Название папки'**
  String get folderName;

  /// No description provided for @folderRename.
  ///
  /// In ru, this message translates to:
  /// **'Переименовать'**
  String get folderRename;

  /// No description provided for @folderDelete.
  ///
  /// In ru, this message translates to:
  /// **'Удалить папку'**
  String get folderDelete;

  /// No description provided for @folderNone.
  ///
  /// In ru, this message translates to:
  /// **'Без папки'**
  String get folderNone;

  /// No description provided for @moveToFolder.
  ///
  /// In ru, this message translates to:
  /// **'Переместить в папку'**
  String get moveToFolder;

  /// No description provided for @relayNotConnected.
  ///
  /// In ru, this message translates to:
  /// **'Nearspan Relay не подключён: VPN работает через ваши серверы.'**
  String get relayNotConnected;

  /// No description provided for @relayConnect.
  ///
  /// In ru, this message translates to:
  /// **'Подключиться к релею'**
  String get relayConnect;

  /// No description provided for @chooseTitle.
  ///
  /// In ru, this message translates to:
  /// **'Как подключаться?'**
  String get chooseTitle;

  /// No description provided for @chooseBody.
  ///
  /// In ru, this message translates to:
  /// **'Начните с любого способа — остальные добавите потом в настройках.'**
  String get chooseBody;

  /// No description provided for @chooseRelay.
  ///
  /// In ru, this message translates to:
  /// **'Сервер Nearspan Relay'**
  String get chooseRelay;

  /// No description provided for @chooseRelayBody.
  ///
  /// In ru, this message translates to:
  /// **'VPN, исключения и частная сеть из панели — по адресу сервера и одноразовому ключу подключения'**
  String get chooseRelayBody;

  /// No description provided for @chooseServer.
  ///
  /// In ru, this message translates to:
  /// **'Свой сервер'**
  String get chooseServer;

  /// No description provided for @chooseServerBody.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка или ключ: VLESS, Hysteria, Trojan, VMess, TUIC, WireGuard, AmneziaWG'**
  String get chooseServerBody;

  /// No description provided for @chooseNetwork.
  ///
  /// In ru, this message translates to:
  /// **'Только частная сеть'**
  String get chooseNetwork;

  /// No description provided for @chooseNetworkBody.
  ///
  /// In ru, this message translates to:
  /// **'Свой Headscale или Tailscale: RDP между устройствами без VPN'**
  String get chooseNetworkBody;

  /// No description provided for @serverTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добавьте сервер'**
  String get serverTitle;

  /// No description provided for @serverBody.
  ///
  /// In ru, this message translates to:
  /// **'Вставьте ссылку (vless://, hy2://, trojan://, vmess://, tuic://, ss://…), ключ Amnezia (vpn://), конфиг WireGuard или AmneziaWG, конфиг sing-box, Hiddify, Xray или Clash, или адрес подписки.'**
  String get serverBody;

  /// No description provided for @serverField.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка, ключ или конфиг'**
  String get serverField;

  /// No description provided for @serverAdd.
  ///
  /// In ru, this message translates to:
  /// **'Добавить'**
  String get serverAdd;

  /// No description provided for @serverNothingFound.
  ///
  /// In ru, this message translates to:
  /// **'В этом тексте нет сервера, который можно использовать.'**
  String get serverNothingFound;

  /// No description provided for @errNoRoutes.
  ///
  /// In ru, this message translates to:
  /// **'Сначала добавьте сервер: релей по ключу подключения или свою ссылку.'**
  String get errNoRoutes;

  /// No description provided for @noRoutesHint.
  ///
  /// In ru, this message translates to:
  /// **'Чтобы включить VPN, добавьте сервер: свою ссылку или релей по ключу подключения.'**
  String get noRoutesHint;

  /// No description provided for @addServer.
  ///
  /// In ru, this message translates to:
  /// **'Добавить сервер'**
  String get addServer;

  /// No description provided for @routesEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Пока нет ни одного маршрута. Добавьте свой сервер или подключите Nearspan Relay по ключу подключения.'**
  String get routesEmpty;

  /// No description provided for @leaveRelay.
  ///
  /// In ru, this message translates to:
  /// **'Отключить релей'**
  String get leaveRelay;

  /// No description provided for @leaveRelayTitle.
  ///
  /// In ru, this message translates to:
  /// **'Отключить Nearspan Relay?'**
  String get leaveRelayTitle;

  /// No description provided for @leaveRelayBody.
  ///
  /// In ru, this message translates to:
  /// **'Маршруты, наборы правил и частная сеть релея пропадут с этого устройства. Ваши серверы и своя частная сеть останутся. Вернуться можно по новому ключу подключения.'**
  String get leaveRelayBody;

  /// No description provided for @workWithoutRelay.
  ///
  /// In ru, this message translates to:
  /// **'Работать без релея'**
  String get workWithoutRelay;

  /// No description provided for @networkTurnOff.
  ///
  /// In ru, this message translates to:
  /// **'Выключить частную сеть'**
  String get networkTurnOff;

  /// No description provided for @networkIsOff.
  ///
  /// In ru, this message translates to:
  /// **'Частная сеть выключена'**
  String get networkIsOff;

  /// No description provided for @signInPage.
  ///
  /// In ru, this message translates to:
  /// **'Открыть страницу входа'**
  String get signInPage;

  /// No description provided for @errRoutesUnrecognized.
  ///
  /// In ru, this message translates to:
  /// **'Не нашлось ни одного маршрута. Подойдут ссылки (vless://, vmess://, trojan://, hy2://, ss://, tuic://…), конфиг sing-box, Hiddify, Xray или Clash, конфиг WireGuard или AmneziaWG, адрес подписки и прокси: socks5://, http://, https:// или строка вида хост:порт:логин:пароль.'**
  String get errRoutesUnrecognized;

  /// No description provided for @errRouteInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Маршрут распознан, но использовать его нельзя: {detail}'**
  String errRouteInvalid(String detail);

  /// No description provided for @errRoutesLimit.
  ///
  /// In ru, this message translates to:
  /// **'Своих маршрутов может быть не больше 32. Удалите лишние и попробуйте снова.'**
  String get errRoutesLimit;

  /// No description provided for @share.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться'**
  String get share;

  /// No description provided for @shareRouteTitle.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться маршрутом'**
  String get shareRouteTitle;

  /// No description provided for @shareSubscriptionTitle.
  ///
  /// In ru, this message translates to:
  /// **'Поделиться подпиской'**
  String get shareSubscriptionTitle;

  /// No description provided for @shareSecretWarning.
  ///
  /// In ru, this message translates to:
  /// **'В ссылке — ключ доступа к серверу. Любой, кто её получит, сможет пользоваться сервером за ваш счёт. Отправляйте только тем, кому доверяете.'**
  String get shareSecretWarning;

  /// No description provided for @shareQrHint.
  ///
  /// In ru, this message translates to:
  /// **'Отсканируйте код приложением на другом устройстве или скопируйте ссылку и вставьте её там.'**
  String get shareQrHint;

  /// No description provided for @shareQrTooLong.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка слишком длинная для QR-кода — скопируйте её.'**
  String get shareQrTooLong;

  /// No description provided for @shareQrLabel.
  ///
  /// In ru, this message translates to:
  /// **'QR-код со ссылкой'**
  String get shareQrLabel;

  /// No description provided for @shareCopy.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать ссылку'**
  String get shareCopy;

  /// No description provided for @routeBroken.
  ///
  /// In ru, this message translates to:
  /// **'с ошибкой'**
  String get routeBroken;

  /// No description provided for @routeServicesBadge.
  ///
  /// In ru, this message translates to:
  /// **'только для выбранных сервисов'**
  String get routeServicesBadge;

  /// No description provided for @routeViaVpn.
  ///
  /// In ru, this message translates to:
  /// **'через VPN'**
  String get routeViaVpn;

  /// No description provided for @routeDirectly.
  ///
  /// In ru, this message translates to:
  /// **'напрямую'**
  String get routeDirectly;

  /// No description provided for @routeUse.
  ///
  /// In ru, this message translates to:
  /// **'Для чего маршрут'**
  String get routeUse;

  /// No description provided for @routeServicesOnly.
  ///
  /// In ru, this message translates to:
  /// **'Только для выбранных сервисов'**
  String get routeServicesOnly;

  /// No description provided for @routeServicesOnlyBody.
  ///
  /// In ru, this message translates to:
  /// **'Маршрут не участвует в общем переключении: через него идёт только то, что вы ему назначили. Так купленный прокси не начнёт тратиться на весь трафик.'**
  String get routeServicesOnlyBody;

  /// No description provided for @routeThroughVpn.
  ///
  /// In ru, this message translates to:
  /// **'Подключаться к нему через VPN'**
  String get routeThroughVpn;

  /// No description provided for @routeThroughVpnBody.
  ///
  /// In ru, this message translates to:
  /// **'Соединение с прокси идёт внутри VPN: провайдер не видит ни сам прокси, ни пароль от него и не может его заблокировать. Выключите, если прокси принимает только ваш домашний адрес.'**
  String get routeThroughVpnBody;

  /// No description provided for @routeThroughVpnLocal.
  ///
  /// In ru, this message translates to:
  /// **'Прокси на этом устройстве или в локальной сети: соединение с ним всегда прямое.'**
  String get routeThroughVpnLocal;

  /// No description provided for @exitCheck.
  ///
  /// In ru, this message translates to:
  /// **'Проверить, какой адрес видят сайты'**
  String get exitCheck;

  /// No description provided for @exitResult.
  ///
  /// In ru, this message translates to:
  /// **'Сайты видят адрес {ip} ({country}), ответ за {ms} мс'**
  String exitResult(String ip, String country, int ms);

  /// No description provided for @exitVpnOff.
  ///
  /// In ru, this message translates to:
  /// **'Включите VPN, чтобы проверить адрес.'**
  String get exitVpnOff;

  /// No description provided for @exitFailed.
  ///
  /// In ru, this message translates to:
  /// **'Маршрут не отвечает. Проверьте адрес, логин и пароль.'**
  String get exitFailed;

  /// No description provided for @proxyAddedForServices.
  ///
  /// In ru, this message translates to:
  /// **'Прокси добавлен как выход для выбранных сервисов. Нажмите на значок настройки рядом с ним, чтобы выбрать сервисы.'**
  String get proxyAddedForServices;

  /// No description provided for @errLastRoute.
  ///
  /// In ru, this message translates to:
  /// **'Это единственный маршрут для подключения: его нельзя оставить только для выбранных сервисов.'**
  String get errLastRoute;

  /// An action was refused because another one is still under way.
  ///
  /// In ru, this message translates to:
  /// **'Подождите: предыдущее действие ещё не закончилось.'**
  String get errBusy;

  /// No description provided for @ruleRouteAuto.
  ///
  /// In ru, this message translates to:
  /// **'Маршрут VPN (авто)'**
  String get ruleRouteAuto;

  /// No description provided for @ruleRouteLabel.
  ///
  /// In ru, this message translates to:
  /// **'Через какой маршрут'**
  String get ruleRouteLabel;

  /// No description provided for @ruleVia.
  ///
  /// In ru, this message translates to:
  /// **'через {route}'**
  String ruleVia(String route);

  /// No description provided for @tourWelcomeTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добро пожаловать в Nearspan'**
  String get tourWelcomeTitle;

  /// No description provided for @tourWelcomeBody.
  ///
  /// In ru, this message translates to:
  /// **'Nearspan объединяет ваши компьютеры и телефоны в частную сеть и пускает интернет через ваш сервер. Пара минут, и вы будете знать, где что.'**
  String get tourWelcomeBody;

  /// No description provided for @tourStart.
  ///
  /// In ru, this message translates to:
  /// **'Начать'**
  String get tourStart;

  /// No description provided for @tourSkip.
  ///
  /// In ru, this message translates to:
  /// **'Пропустить'**
  String get tourSkip;

  /// No description provided for @tourDone.
  ///
  /// In ru, this message translates to:
  /// **'Готово'**
  String get tourDone;

  /// No description provided for @tourConnectTitle.
  ///
  /// In ru, this message translates to:
  /// **'Подключение'**
  String get tourConnectTitle;

  /// No description provided for @tourConnectBody.
  ///
  /// In ru, this message translates to:
  /// **'Одна кнопка включает и выключает защиту. Кольцо вокруг неё и строка под ней говорят, что происходит.'**
  String get tourConnectBody;

  /// No description provided for @tourSettingsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Настройки'**
  String get tourSettingsTitle;

  /// No description provided for @tourSettingsBody.
  ///
  /// In ru, this message translates to:
  /// **'Всё, что меняется редко.'**
  String get tourSettingsBody;

  /// No description provided for @tourConnectPoints.
  ///
  /// In ru, this message translates to:
  /// **'зелёное кольцо: защищено, трафик идёт основным маршрутом\nжёлтое: основной не отвечает, работает запасной\nголубое с бегущей дугой: идёт подключение'**
  String get tourConnectPoints;

  /// No description provided for @tourRoutesBody.
  ///
  /// In ru, this message translates to:
  /// **'До сервера ведут несколько путей. Nearspan проверяет их и сам переходит на следующий, если текущий перестал отвечать.'**
  String get tourRoutesBody;

  /// No description provided for @tourRoutesPoints.
  ///
  /// In ru, this message translates to:
  /// **'нажмите на маршрут, чтобы переключиться на него; «Вернуть авто» — в его меню\nперетащите номер, чтобы поменять порядок\nсвои прокси и подписки добавляются в настройках'**
  String get tourRoutesPoints;

  /// No description provided for @tourDevicesBody.
  ///
  /// In ru, this message translates to:
  /// **'Ваши компьютеры и телефоны в одной частной сети, где бы они ни были.'**
  String get tourDevicesBody;

  /// No description provided for @tourDevicesPoints.
  ///
  /// In ru, this message translates to:
  /// **'у каждого свой адрес и путь: напрямую или через сервер\nудалённый рабочий стол Windows в один клик\nпапки и поиск, когда устройств много'**
  String get tourDevicesPoints;

  /// No description provided for @tourExceptionsBody.
  ///
  /// In ru, this message translates to:
  /// **'Здесь решается, что идёт напрямую или блокируется. Всё остальное — через VPN.'**
  String get tourExceptionsBody;

  /// No description provided for @tourExceptionsPoints.
  ///
  /// In ru, this message translates to:
  /// **'вставьте сайт, IP или приложение, тип определится сам\nтри действия: напрямую, через VPN или блокировать\nнаборы правил, свои и от релея, включаются одним переключателем'**
  String get tourExceptionsPoints;

  /// No description provided for @tourActivityBody.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите на запись — увидите, почему она пошла этим путём, и сможете пустить её иначе. Записи хранятся сутки и только на этом устройстве.'**
  String get tourActivityBody;

  /// No description provided for @tourSettingsPoints.
  ///
  /// In ru, this message translates to:
  /// **'язык, тема и палитра оформления\nсвои маршруты по ссылке или подписке; поделиться ими можно QR-кодом\nобновления, частная сеть и это знакомство заново'**
  String get tourSettingsPoints;

  /// No description provided for @tourDoneTitle.
  ///
  /// In ru, this message translates to:
  /// **'Можно начинать'**
  String get tourDoneTitle;

  /// No description provided for @tourDoneBody.
  ///
  /// In ru, this message translates to:
  /// **'Нажмите эту кнопку, чтобы включить VPN.'**
  String get tourDoneBody;

  /// No description provided for @tourDoneBodyNoRoutes.
  ///
  /// In ru, this message translates to:
  /// **'Чтобы включить VPN, добавьте сервер в настройках.'**
  String get tourDoneBodyNoRoutes;

  /// No description provided for @tourDoneAndroid.
  ///
  /// In ru, this message translates to:
  /// **'При первом включении Android спросит разрешение на VPN, а Nearspan — про уведомление.'**
  String get tourDoneAndroid;

  /// No description provided for @tourAgainTitle.
  ///
  /// In ru, this message translates to:
  /// **'Знакомство с приложением'**
  String get tourAgainTitle;

  /// No description provided for @tourAgainBody.
  ///
  /// In ru, this message translates to:
  /// **'Показ всех разделов: подключение, маршруты, устройства, исключения, журнал и настройки. Занимает пару минут.'**
  String get tourAgainBody;

  /// No description provided for @tourAgain.
  ///
  /// In ru, this message translates to:
  /// **'Пройти знакомство снова'**
  String get tourAgain;

  /// No description provided for @aboutTitle.
  ///
  /// In ru, this message translates to:
  /// **'О программе'**
  String get aboutTitle;

  /// No description provided for @aboutFree.
  ///
  /// In ru, this message translates to:
  /// **'Свободная программа: её можно изучать, менять и распространять на условиях GNU GPL версии 3 или новее. Гарантий нет.'**
  String get aboutFree;

  /// No description provided for @aboutSite.
  ///
  /// In ru, this message translates to:
  /// **'Сайт продукта'**
  String get aboutSite;

  /// No description provided for @aboutWhatsNew.
  ///
  /// In ru, this message translates to:
  /// **'Что нового'**
  String get aboutWhatsNew;

  /// No description provided for @aboutSource.
  ///
  /// In ru, this message translates to:
  /// **'Исходный код'**
  String get aboutSource;

  /// No description provided for @aboutLicence.
  ///
  /// In ru, this message translates to:
  /// **'Лицензия'**
  String get aboutLicence;

  /// No description provided for @licenceCopy.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать текст'**
  String get licenceCopy;

  /// No description provided for @aboutLicences.
  ///
  /// In ru, this message translates to:
  /// **'Лицензии третьих сторон'**
  String get aboutLicences;

  /// No description provided for @aboutCopy.
  ///
  /// In ru, this message translates to:
  /// **'Скопировать сведения'**
  String get aboutCopy;

  /// No description provided for @licencesCore.
  ///
  /// In ru, this message translates to:
  /// **'Сетевое ядро'**
  String get licencesCore;

  /// No description provided for @licencesApp.
  ///
  /// In ru, this message translates to:
  /// **'Приложение'**
  String get licencesApp;

  /// No description provided for @licencesVendored.
  ///
  /// In ru, this message translates to:
  /// **'копия в составе Nearspan, с нашими правками'**
  String get licencesVendored;

  /// No description provided for @proxyAdd.
  ///
  /// In ru, this message translates to:
  /// **'Добавить прокси'**
  String get proxyAdd;

  /// No description provided for @proxyEdit.
  ///
  /// In ru, this message translates to:
  /// **'Изменить прокси'**
  String get proxyEdit;

  /// No description provided for @proxyType.
  ///
  /// In ru, this message translates to:
  /// **'Тип'**
  String get proxyType;

  /// No description provided for @proxyAddress.
  ///
  /// In ru, this message translates to:
  /// **'Адрес'**
  String get proxyAddress;

  /// No description provided for @proxyAddressHint.
  ///
  /// In ru, this message translates to:
  /// **'Сюда можно вставить строку от продавца или ссылку целиком: остальные поля заполнятся сами.'**
  String get proxyAddressHint;

  /// No description provided for @proxyPort.
  ///
  /// In ru, this message translates to:
  /// **'Порт'**
  String get proxyPort;

  /// No description provided for @proxyLogin.
  ///
  /// In ru, this message translates to:
  /// **'Логин (если есть)'**
  String get proxyLogin;

  /// No description provided for @proxyPassword.
  ///
  /// In ru, this message translates to:
  /// **'Пароль (если есть)'**
  String get proxyPassword;

  /// No description provided for @proxyPasswordKeep.
  ///
  /// In ru, this message translates to:
  /// **'Оставьте пустым, чтобы не менять пароль.'**
  String get proxyPasswordKeep;

  /// No description provided for @proxyPasswordShow.
  ///
  /// In ru, this message translates to:
  /// **'Показать пароль'**
  String get proxyPasswordShow;

  /// No description provided for @proxyPasswordHide.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть пароль'**
  String get proxyPasswordHide;

  /// No description provided for @proxyName.
  ///
  /// In ru, this message translates to:
  /// **'Название (необязательно)'**
  String get proxyName;

  /// No description provided for @proxyUseAll.
  ///
  /// In ru, this message translates to:
  /// **'Для всего трафика'**
  String get proxyUseAll;

  /// No description provided for @proxyUseAllBody.
  ///
  /// In ru, this message translates to:
  /// **'Устройство выходит в интернет через этот прокси, как через любой маршрут, и переходит на другой маршрут, если прокси перестанет отвечать.'**
  String get proxyUseAllBody;

  /// No description provided for @proxyUseServices.
  ///
  /// In ru, this message translates to:
  /// **'Только для выбранных сервисов'**
  String get proxyUseServices;

  /// No description provided for @proxyUseServicesBody.
  ///
  /// In ru, this message translates to:
  /// **'Через прокси идёт только то, что вы ему назначите: в «Исключениях» и в окне «Для чего маршрут».'**
  String get proxyUseServicesBody;

  /// No description provided for @proxyPlainHint.
  ///
  /// In ru, this message translates to:
  /// **'Логин и пароль передаются этому прокси без шифрования. Прокси типа HTTPS их защищает.'**
  String get proxyPlainHint;

  /// No description provided for @proxyAddressRequired.
  ///
  /// In ru, this message translates to:
  /// **'Укажите адрес прокси.'**
  String get proxyAddressRequired;

  /// No description provided for @proxyPortInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Порт — число от 1 до 65535.'**
  String get proxyPortInvalid;

  /// No description provided for @proxyLoginRequired.
  ///
  /// In ru, this message translates to:
  /// **'Пароль без логина не подойдёт: укажите логин.'**
  String get proxyLoginRequired;

  /// No description provided for @proxyUseForAll.
  ///
  /// In ru, this message translates to:
  /// **'Использовать для всего трафика'**
  String get proxyUseForAll;

  /// No description provided for @proxyAddressInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Адрес — это имя сервера или IP-адрес, без порта, пробелов и http://. Порт указывается в соседнем поле.'**
  String get proxyAddressInvalid;

  /// No description provided for @proxyPasswordAgain.
  ///
  /// In ru, this message translates to:
  /// **'Тип, адрес или порт изменились: введите пароль ещё раз. Сохранённый пароль уходит только тому серверу, для которого его ввели.'**
  String get proxyPasswordAgain;

  /// No description provided for @proxyLoginColon.
  ///
  /// In ru, this message translates to:
  /// **'В логине HTTP- и HTTPS-прокси не может быть двоеточия. Если продавец дал такой логин и прокси поддерживает SOCKS5, выберите SOCKS5.'**
  String get proxyLoginColon;

  /// No description provided for @proxyCredentialsTooLong.
  ///
  /// In ru, this message translates to:
  /// **'Логин или пароль слишком длинный: каждый может занимать не больше {max} байт (латинская буква — один байт, русская — два).'**
  String proxyCredentialsTooLong(int max);

  /// No description provided for @proxyAlreadyAdded.
  ///
  /// In ru, this message translates to:
  /// **'Этот прокси уже есть в списке.'**
  String get proxyAlreadyAdded;

  /// No description provided for @proxyUsedForAll.
  ///
  /// In ru, this message translates to:
  /// **'Прокси теперь используется для всего трафика.'**
  String get proxyUsedForAll;

  /// No description provided for @proxiesUsedForAll.
  ///
  /// In ru, this message translates to:
  /// **'Эти прокси теперь используются для всего трафика.'**
  String get proxiesUsedForAll;

  /// No description provided for @routeTcpOnlyBadge.
  ///
  /// In ru, this message translates to:
  /// **'только TCP'**
  String get routeTcpOnlyBadge;

  /// No description provided for @routeTcpOnlyBody.
  ///
  /// In ru, this message translates to:
  /// **'Этот маршрут передаёт только TCP: пока он в работе, приложения сразу получают отказ по UDP (QUIC, звонки) и переходят на TCP.'**
  String get routeTcpOnlyBody;

  /// No description provided for @routeTcpOnlySocks.
  ///
  /// In ru, this message translates to:
  /// **'Если сервер прокси поддерживает UDP, проверьте адрес кнопкой ниже: Nearspan спросит его ещё раз.'**
  String get routeTcpOnlySocks;

  /// No description provided for @errNotProxy.
  ///
  /// In ru, this message translates to:
  /// **'Этот маршрут нельзя изменить как прокси. Удалите его и добавьте заново.'**
  String get errNotProxy;

  /// No description provided for @feedbackTitle.
  ///
  /// In ru, this message translates to:
  /// **'Обратная связь'**
  String get feedbackTitle;

  /// No description provided for @feedbackMessage.
  ///
  /// In ru, this message translates to:
  /// **'Что случилось или что стоит улучшить'**
  String get feedbackMessage;

  /// No description provided for @feedbackEmail.
  ///
  /// In ru, this message translates to:
  /// **'Адрес для ответа, необязательно'**
  String get feedbackEmail;

  /// No description provided for @feedbackScreenshot.
  ///
  /// In ru, this message translates to:
  /// **'Приложить снимок экрана'**
  String get feedbackScreenshot;

  /// No description provided for @feedbackLog.
  ///
  /// In ru, this message translates to:
  /// **'Приложить технический журнал'**
  String get feedbackLog;

  /// No description provided for @feedbackMeta.
  ///
  /// In ru, this message translates to:
  /// **'Вместе с сообщением уйдут версия, система, язык и название экрана.'**
  String get feedbackMeta;

  /// No description provided for @feedbackSend.
  ///
  /// In ru, this message translates to:
  /// **'Отправить'**
  String get feedbackSend;

  /// No description provided for @feedbackSent.
  ///
  /// In ru, this message translates to:
  /// **'Сообщение отправлено. Номер обращения: {id}.'**
  String feedbackSent(String id);

  /// No description provided for @feedbackFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось отправить. Текст сохранён, попробуйте ещё раз.'**
  String get feedbackFailed;

  /// No description provided for @feedbackLogCleaned.
  ///
  /// In ru, this message translates to:
  /// **'Из журнала заранее убраны имя компьютера и пользователя, адреса и папка пользователя.'**
  String get feedbackLogCleaned;

  /// No description provided for @feedbackEmailInvalid.
  ///
  /// In ru, this message translates to:
  /// **'Это не похоже на адрес почты'**
  String get feedbackEmailInvalid;

  /// No description provided for @feedbackFallback.
  ///
  /// In ru, this message translates to:
  /// **'Можно также написать студии на {email}.'**
  String feedbackFallback(String email);

  /// Android 13+: before the system asks for notifications, the first time the person connects (ProAnima Brand sys-ntf-permission)
  ///
  /// In ru, this message translates to:
  /// **'Уведомление, пока VPN включён'**
  String get notifyAskTitle;

  /// No description provided for @notifyAskBody.
  ///
  /// In ru, this message translates to:
  /// **'Пока VPN включён, Android показывает уведомление Nearspan: по нему видно, что защита работает. Без него VPN работает так же.'**
  String get notifyAskBody;

  /// No description provided for @notifyAskContinue.
  ///
  /// In ru, this message translates to:
  /// **'Продолжить'**
  String get notifyAskContinue;

  /// No description provided for @notifyAskSkip.
  ///
  /// In ru, this message translates to:
  /// **'Без уведомления'**
  String get notifyAskSkip;

  /// No description provided for @clipboardOfferTitle.
  ///
  /// In ru, this message translates to:
  /// **'Добавить из буфера обмена?'**
  String get clipboardOfferTitle;

  /// No description provided for @clipboardOfferRoutes.
  ///
  /// In ru, this message translates to:
  /// **'В буфере обмена ссылка на сервер {host}.'**
  String clipboardOfferRoutes(String host);

  /// No description provided for @clipboardOfferSubscription.
  ///
  /// In ru, this message translates to:
  /// **'В буфере обмена подписка {host}.'**
  String clipboardOfferSubscription(String host);

  /// No description provided for @clipboardOfferEnroll.
  ///
  /// In ru, this message translates to:
  /// **'В буфере обмена ссылка для подключения к релею {host}.'**
  String clipboardOfferEnroll(String host);

  /// No description provided for @clipboardOfferDismiss.
  ///
  /// In ru, this message translates to:
  /// **'Не сейчас'**
  String get clipboardOfferDismiss;

  /// No description provided for @clipboardOfferOpen.
  ///
  /// In ru, this message translates to:
  /// **'Открыть'**
  String get clipboardOfferOpen;

  /// No description provided for @scanQr.
  ///
  /// In ru, this message translates to:
  /// **'Сканировать QR-код'**
  String get scanQr;

  /// No description provided for @scanQrHint.
  ///
  /// In ru, this message translates to:
  /// **'Наведите камеру на QR-код'**
  String get scanQrHint;

  /// No description provided for @scanQrDenied.
  ///
  /// In ru, this message translates to:
  /// **'Чтобы прочитать код, Nearspan нужна камера. Разрешите её в настройках системы.'**
  String get scanQrDenied;

  /// No description provided for @scanNotALink.
  ///
  /// In ru, this message translates to:
  /// **'В этом коде нет ссылки на сервер, подписки или ссылки на релей.'**
  String get scanNotALink;

  /// No description provided for @scanAlreadyAdded.
  ///
  /// In ru, this message translates to:
  /// **'Это уже добавлено.'**
  String get scanAlreadyAdded;

  /// No description provided for @speedTest.
  ///
  /// In ru, this message translates to:
  /// **'Проверить отклик маршрутов'**
  String get speedTest;

  /// No description provided for @speedSortBySpeed.
  ///
  /// In ru, this message translates to:
  /// **'по отклику'**
  String get speedSortBySpeed;

  /// No description provided for @speedSortByOrder.
  ///
  /// In ru, this message translates to:
  /// **'по приоритету'**
  String get speedSortByOrder;

  /// No description provided for @speedUseFastest.
  ///
  /// In ru, this message translates to:
  /// **'Закрепить самый быстрый: {route}'**
  String speedUseFastest(String route);

  /// No description provided for @speedPinned.
  ///
  /// In ru, this message translates to:
  /// **'Закреплён маршрут {route}. Автопереключение выключено'**
  String speedPinned(String route);

  /// No description provided for @speedNoAnswer.
  ///
  /// In ru, this message translates to:
  /// **'не отвечает'**
  String get speedNoAnswer;

  /// No description provided for @speedNeedsVpn.
  ///
  /// In ru, this message translates to:
  /// **'проверка — только с включённым VPN'**
  String get speedNeedsVpn;

  /// No description provided for @speedFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось проверить маршруты: {error}'**
  String speedFailed(String error);

  /// No description provided for @subscriptionUsedOf.
  ///
  /// In ru, this message translates to:
  /// **'Израсходовано {used} из {total}'**
  String subscriptionUsedOf(String used, String total);

  /// No description provided for @subscriptionUsed.
  ///
  /// In ru, this message translates to:
  /// **'Израсходовано {used}'**
  String subscriptionUsed(String used);

  /// No description provided for @subscriptionExpires.
  ///
  /// In ru, this message translates to:
  /// **'действует до {date}'**
  String subscriptionExpires(String date);

  /// No description provided for @subscriptionExpired.
  ///
  /// In ru, this message translates to:
  /// **'закончилась {date}'**
  String subscriptionExpired(String date);

  /// No description provided for @modeTitle.
  ///
  /// In ru, this message translates to:
  /// **'Режим до выключения VPN'**
  String get modeTitle;

  /// No description provided for @modeShown.
  ///
  /// In ru, this message translates to:
  /// **'Режим: {mode}'**
  String modeShown(String mode);

  /// No description provided for @modeRules.
  ///
  /// In ru, this message translates to:
  /// **'по правилам'**
  String get modeRules;

  /// No description provided for @modeRulesBody.
  ///
  /// In ru, this message translates to:
  /// **'Исключения и наборы правил решают, что идёт через VPN.'**
  String get modeRulesBody;

  /// No description provided for @modeGlobal.
  ///
  /// In ru, this message translates to:
  /// **'всё через VPN'**
  String get modeGlobal;

  /// No description provided for @modeGlobalBody.
  ///
  /// In ru, this message translates to:
  /// **'Исключения и наборы отложены до выключения VPN. Локальная и частная сеть работают как прежде.'**
  String get modeGlobalBody;

  /// No description provided for @modeDirect.
  ///
  /// In ru, this message translates to:
  /// **'всё напрямую'**
  String get modeDirect;

  /// No description provided for @modeDirectBody.
  ///
  /// In ru, this message translates to:
  /// **'Весь трафик идёт напрямую, кроме частной сети: устройства остаются на связи.'**
  String get modeDirectBody;

  /// No description provided for @stateTrustedSub.
  ///
  /// In ru, this message translates to:
  /// **'Доверенная сеть {network}: в другой сети VPN включится сам. «Подключить» включит его до смены сети.'**
  String stateTrustedSub(String network);

  /// No description provided for @trustedTitle.
  ///
  /// In ru, this message translates to:
  /// **'Доверенные сети Wi-Fi'**
  String get trustedTitle;

  /// No description provided for @trustedBody.
  ///
  /// In ru, this message translates to:
  /// **'В этих сетях VPN и kill switch встают на паузу: трафик идёт без защиты. Добавляйте только свои сети с паролем — открытая сеть с тем же именем доверенной не считается.'**
  String get trustedBody;

  /// No description provided for @trustedHint.
  ///
  /// In ru, this message translates to:
  /// **'Например, Home'**
  String get trustedHint;

  /// No description provided for @trustedHere.
  ///
  /// In ru, this message translates to:
  /// **'{network} · вы здесь'**
  String trustedHere(String network);

  /// No description provided for @trustedAddCurrent.
  ///
  /// In ru, this message translates to:
  /// **'Добавить текущую сеть: {network}'**
  String trustedAddCurrent(String network);

  /// No description provided for @trustedLocationTitle.
  ///
  /// In ru, this message translates to:
  /// **'Разрешение на геопозицию'**
  String get trustedLocationTitle;

  /// No description provided for @trustedLocationBody.
  ///
  /// In ru, this message translates to:
  /// **'Android сообщает имя сети Wi-Fi только приложениям с разрешением на геопозицию. Nearspan читает лишь имя сети, чтобы узнать доверенную, и не определяет, где вы находитесь. Чтобы это работало и при закрытом приложении, выберите «Разрешить в любом режиме».'**
  String get trustedLocationBody;

  /// No description provided for @trustedLocationDenied.
  ///
  /// In ru, this message translates to:
  /// **'Без разрешения на геопозицию Android не сообщает имя сети, и доверенные сети не работают. Разрешение можно дать в настройках системы.'**
  String get trustedLocationDenied;

  /// No description provided for @trustedLocationForeground.
  ///
  /// In ru, this message translates to:
  /// **'Геопозиция разрешена только при открытом приложении: когда оно закрыто, смена сети может остаться незамеченной.'**
  String get trustedLocationForeground;

  /// No description provided for @trustedReadFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось узнать имя сети Wi-Fi: {error}'**
  String trustedReadFailed(String error);

  /// No description provided for @trustedAddByName.
  ///
  /// In ru, this message translates to:
  /// **'Добавить сеть по имени'**
  String get trustedAddByName;

  /// No description provided for @trustedTooLong.
  ///
  /// In ru, this message translates to:
  /// **'Имя сети Wi-Fi не длиннее 32 байт'**
  String get trustedTooLong;

  /// No description provided for @stateDirect.
  ///
  /// In ru, this message translates to:
  /// **'Всё напрямую'**
  String get stateDirect;

  /// No description provided for @stateDirectSub.
  ///
  /// In ru, this message translates to:
  /// **'VPN не защищает: весь трафик идёт напрямую, кроме частной сети'**
  String get stateDirectSub;

  /// Status title: the VPN runs, but another network adapter (most likely another VPN) holds the route, so the device's traffic does not enter the tunnel
  ///
  /// In ru, this message translates to:
  /// **'Трафик идёт мимо VPN'**
  String get stateRouteTaken;

  /// adapter: the Windows name of the network adapter that carries the traffic, e.g. throne-tun
  ///
  /// In ru, this message translates to:
  /// **'Трафик забрал другой адаптер, {adapter}, скорее всего другой VPN. Выключите его, чтобы трафик шёл через Nearspan'**
  String stateRouteTakenSub(String adapter);

  /// No description provided for @trustedOpen.
  ///
  /// In ru, this message translates to:
  /// **'У сети «{network}» нет пароля: она не считается доверенной, и VPN остаётся включённым.'**
  String trustedOpen(String network);

  /// No description provided for @trustedLockdown.
  ///
  /// In ru, this message translates to:
  /// **'В Android включено «Блокировать соединения без VPN»: без VPN телефон остался бы без интернета, поэтому в доверенных сетях VPN не встаёт на паузу. Чтобы они работали, выключите этот параметр в настройках VPN системы.'**
  String get trustedLockdown;

  /// No description provided for @groupsTitle.
  ///
  /// In ru, this message translates to:
  /// **'Группы маршрутов'**
  String get groupsTitle;

  /// No description provided for @groupsEdit.
  ///
  /// In ru, this message translates to:
  /// **'Группы маршрутов'**
  String get groupsEdit;

  /// No description provided for @groupsIntro.
  ///
  /// In ru, this message translates to:
  /// **'Группа — это один выбор, например страна: VPN или правило держится её и переходит между её маршрутами по порядку. Если ни один не отвечает, группа уступает следующим группам или ждёт — как настроите.'**
  String get groupsIntro;

  /// No description provided for @groupsByCountry.
  ///
  /// In ru, this message translates to:
  /// **'По странам'**
  String get groupsByCountry;

  /// No description provided for @groupsByCountryHint.
  ///
  /// In ru, this message translates to:
  /// **'Соберёт по группе на каждую страну из названий маршрутов; ваши группы останутся как есть.'**
  String get groupsByCountryHint;

  /// No description provided for @groupsByCountrySaveFirst.
  ///
  /// In ru, this message translates to:
  /// **'Сначала сохраните или закройте изменения'**
  String get groupsByCountrySaveFirst;

  /// No description provided for @groupAdd.
  ///
  /// In ru, this message translates to:
  /// **'Новая группа'**
  String get groupAdd;

  /// No description provided for @groupNewName.
  ///
  /// In ru, this message translates to:
  /// **'Группа {n}'**
  String groupNewName(int n);

  /// No description provided for @groupName.
  ///
  /// In ru, this message translates to:
  /// **'Название'**
  String get groupName;

  /// No description provided for @groupNameRequired.
  ///
  /// In ru, this message translates to:
  /// **'Дайте группе название'**
  String get groupNameRequired;

  /// No description provided for @groupNameTooLong.
  ///
  /// In ru, this message translates to:
  /// **'Не длиннее {max} символов'**
  String groupNameTooLong(int max);

  /// No description provided for @groupMoveUp.
  ///
  /// In ru, this message translates to:
  /// **'Выше'**
  String get groupMoveUp;

  /// No description provided for @groupMoveDown.
  ///
  /// In ru, this message translates to:
  /// **'Ниже'**
  String get groupMoveDown;

  /// No description provided for @groupRemove.
  ///
  /// In ru, this message translates to:
  /// **'Удалить группу (маршруты останутся)'**
  String get groupRemove;

  /// No description provided for @groupWhenDownLabel.
  ///
  /// In ru, this message translates to:
  /// **'Если ни один её маршрут не отвечает'**
  String get groupWhenDownLabel;

  /// No description provided for @groupWhenDownNext.
  ///
  /// In ru, this message translates to:
  /// **'Перейти к следующей группе'**
  String get groupWhenDownNext;

  /// No description provided for @groupWhenDownWait.
  ///
  /// In ru, this message translates to:
  /// **'Ждать эту группу'**
  String get groupWhenDownWait;

  /// No description provided for @groupWhenDownNextHint.
  ///
  /// In ru, this message translates to:
  /// **'Трафик уйдёт в следующие группы по порядку и вернётся, когда группа снова заработает.'**
  String get groupWhenDownNextHint;

  /// No description provided for @groupWhenDownWaitHint.
  ///
  /// In ru, this message translates to:
  /// **'Трафик ждёт маршруты этой группы; с включённым kill switch интернет тоже ждёт.'**
  String get groupWhenDownWaitHint;

  /// No description provided for @groupEmpty.
  ///
  /// In ru, this message translates to:
  /// **'Маршрутов пока нет: добавьте через меню рядом с маршрутом.'**
  String get groupEmpty;

  /// No description provided for @groupMissing.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Ещё {count} маршрут сейчас пропал: его место сохранено.} few{Ещё {count} маршрута сейчас пропали: их места сохранены.} many{Ещё {count} маршрутов сейчас пропали: их места сохранены.} other{Ещё {count} маршрута сейчас пропали: их места сохранены.}}'**
  String groupMissing(int count);

  /// No description provided for @groupsUngrouped.
  ///
  /// In ru, this message translates to:
  /// **'Без группы'**
  String get groupsUngrouped;

  /// No description provided for @groupsUngroupedHint.
  ///
  /// In ru, this message translates to:
  /// **'Идут после групп, в порядке карточки маршрутов.'**
  String get groupsUngroupedHint;

  /// No description provided for @groupMoveRoute.
  ///
  /// In ru, this message translates to:
  /// **'Переместить в группу'**
  String get groupMoveRoute;

  /// No description provided for @groupMoveTo.
  ///
  /// In ru, this message translates to:
  /// **'В «{name}»'**
  String groupMoveTo(String name);

  /// No description provided for @groupTakeOut.
  ///
  /// In ru, this message translates to:
  /// **'Убрать из группы'**
  String get groupTakeOut;

  /// No description provided for @groupPickItem.
  ///
  /// In ru, this message translates to:
  /// **'Группа: {name}'**
  String groupPickItem(String name);

  /// No description provided for @routesGroupHint.
  ///
  /// In ru, this message translates to:
  /// **'Группа: {name}'**
  String routesGroupHint(String name);

  /// No description provided for @groupDownWaiting.
  ///
  /// In ru, this message translates to:
  /// **'Не отвечает — ждём её маршруты'**
  String get groupDownWaiting;

  /// No description provided for @groupDownElsewhere.
  ///
  /// In ru, this message translates to:
  /// **'Не отвечает — пока через {route}'**
  String groupDownElsewhere(String route);

  /// No description provided for @groupRouteCount.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} маршрут} few{{count} маршрута} many{{count} маршрутов} other{{count} маршрута}}'**
  String groupRouteCount(int count);

  /// No description provided for @groupSelected.
  ///
  /// In ru, this message translates to:
  /// **'выбрана'**
  String get groupSelected;

  /// No description provided for @groupSelectHint.
  ///
  /// In ru, this message translates to:
  /// **'Трафик пойдёт только через маршруты этой группы'**
  String get groupSelectHint;

  /// No description provided for @groupSelect.
  ///
  /// In ru, this message translates to:
  /// **'Использовать только эту группу'**
  String get groupSelect;

  /// No description provided for @groupUseAll.
  ///
  /// In ru, this message translates to:
  /// **'Все маршруты (авто)'**
  String get groupUseAll;

  /// No description provided for @groupOpen.
  ///
  /// In ru, this message translates to:
  /// **'Показать маршруты'**
  String get groupOpen;

  /// No description provided for @groupClose.
  ///
  /// In ru, this message translates to:
  /// **'Скрыть маршруты'**
  String get groupClose;

  /// Button next to "the core is not running": opens the feedback form (brand string feedback.problem).
  ///
  /// In ru, this message translates to:
  /// **'Сообщить о проблеме'**
  String get reportProblem;

  /// Settings, General: switch for guided tours (brand setting tours, string settings.tours.label).
  ///
  /// In ru, this message translates to:
  /// **'Показывать туры знакомства'**
  String get toursSetting;

  /// Under toursSetting. Names the tourAgain button.
  ///
  /// In ru, this message translates to:
  /// **'Подсказки по разделам после первой настройки.'**
  String get toursSettingBody;

  /// Home: big status title when no VPN server is set up yet but the private network runs
  ///
  /// In ru, this message translates to:
  /// **'Частная сеть работает'**
  String get stateMeshOnly;

  /// Home: subtitle under stateMeshOnly
  ///
  /// In ru, this message translates to:
  /// **'VPN не настроен · RDP между устройствами доступен'**
  String get stateMeshOnlySub;

  /// Dialog button that closes the window and does nothing
  ///
  /// In ru, this message translates to:
  /// **'Отмена'**
  String get cancel;

  /// Confirmation dialog title before the private network is turned off (Settings / Devices)
  ///
  /// In ru, this message translates to:
  /// **'Выключить частную сеть?'**
  String get networkOffTitle;

  /// Confirmation dialog body before the private network is turned off, on a computer
  ///
  /// In ru, this message translates to:
  /// **'Устройства не смогут подключаться к этому ПК, открытые сеансы RDP оборвутся.'**
  String get networkOffBody;

  /// Confirmation dialog body before the private network is turned off, on a phone or tablet
  ///
  /// In ru, this message translates to:
  /// **'Устройства сети станут недоступны, открытые сеансы RDP оборвутся.'**
  String get networkOffBodyMobile;

  /// Confirm button of the dialog that turns the private network off
  ///
  /// In ru, this message translates to:
  /// **'Выключить сеть'**
  String get networkOffConfirm;

  /// Confirmation dialog title before switching to another kind of private network; network is its name (Tailscale, Own Headscale, Nearspan Relay)
  ///
  /// In ru, this message translates to:
  /// **'Перейти на «{network}»?'**
  String networkSwitchTitle(String network);

  /// Confirmation dialog body before switching private networks; from is the network left
  ///
  /// In ru, this message translates to:
  /// **'Это устройство выйдет из сети «{from}»: её устройства станут недоступны, открытые сеансы RDP оборвутся.'**
  String networkSwitchBody(String from);

  /// Button that switches to another kind of private network (and its dialog's confirm button)
  ///
  /// In ru, this message translates to:
  /// **'Перейти на «{network}»'**
  String networkSwitchTo(String network);

  /// Added after the name of the private network chip that is active right now: 'Tailscale · current'
  ///
  /// In ru, this message translates to:
  /// **'сейчас'**
  String get networkCurrentMark;

  /// Settings, private network card: the active network runs
  ///
  /// In ru, this message translates to:
  /// **'Сейчас: {network} · работает'**
  String networkStatusUp(String network);

  /// Settings, private network card: the active network is starting
  ///
  /// In ru, this message translates to:
  /// **'Сейчас: {network} · подключается…'**
  String networkStatusConnecting(String network);

  /// Settings, private network card: the active network waits for a sign-in
  ///
  /// In ru, this message translates to:
  /// **'Сейчас: {network} · нужен вход'**
  String networkStatusSignIn(String network);

  /// Settings, private network card: no private network is used
  ///
  /// In ru, this message translates to:
  /// **'Сейчас частной сети нет'**
  String get networkStatusNone;

  /// Confirmation dialog title before remote desktop access to this PC is turned off
  ///
  /// In ru, this message translates to:
  /// **'Отключить доступ к этому ПК?'**
  String get rdpTurnOffTitle;

  /// Confirmation dialog body before remote desktop access to this PC is turned off
  ///
  /// In ru, this message translates to:
  /// **'С ваших устройств больше нельзя будет подключиться к этому ПК по RDP, открытые сеансы могут оборваться.'**
  String get rdpTurnOffBody;

  /// Dialog title when the PC the user connects to says it does not accept remote desktop connections; name is that PC
  ///
  /// In ru, this message translates to:
  /// **'{name} не принимает подключения'**
  String rdpNotReadyTitle(String name);

  /// Dialog body: how to allow connections on the other PC (quotes the exact card title allowRdp)
  ///
  /// In ru, this message translates to:
  /// **'Откройте Nearspan на том ПК → «Устройства» → «Разрешить подключаться к этому ПК».'**
  String get rdpNotReadyBody;

  /// Dialog button: connect over RDP although the PC says it does not accept connections
  ///
  /// In ru, this message translates to:
  /// **'Подключиться всё равно'**
  String get rdpConnectAnyway;

  /// Devices: the path check got no answer from the device (the technical error is in a tooltip)
  ///
  /// In ru, this message translates to:
  /// **'Не отвечает'**
  String get pathNoReply;

  /// Devices: empty state in the relay's network (no other device yet)
  ///
  /// In ru, this message translates to:
  /// **'Других устройств пока нет. Установите Nearspan на другом устройстве и добавьте его ключом подключения.'**
  String get devicesEmpty;

  /// Devices: empty state in an own Headscale or Tailscale network
  ///
  /// In ru, this message translates to:
  /// **'Других устройств пока нет. Установите Nearspan или Tailscale на другом устройстве и войдите в ту же сеть.'**
  String get devicesEmptyOwn;

  /// Devices: the search found no device
  ///
  /// In ru, this message translates to:
  /// **'По запросу «{query}» ничего не найдено'**
  String devicesNoMatch(String query);

  /// Tooltip of the (x) button in a search field
  ///
  /// In ru, this message translates to:
  /// **'Очистить поиск'**
  String get searchClear;

  /// Devices, this PC's card: access is on but some checks fail
  ///
  /// In ru, this message translates to:
  /// **'Включено, но не всё настроено'**
  String get rdpOnIncomplete;

  /// Devices, this PC's card: one line instead of the checklist when every check is green
  ///
  /// In ru, this message translates to:
  /// **'Все проверки пройдены ({count})'**
  String rdpChecksPassed(int count);

  /// Disclosure button that shows hidden details
  ///
  /// In ru, this message translates to:
  /// **'Подробнее'**
  String get detailsShow;

  /// Disclosure button that hides the details again
  ///
  /// In ru, this message translates to:
  /// **'Свернуть'**
  String get detailsHide;

  /// Settings, private network card: what 'Private network always on' does, on a phone or tablet
  ///
  /// In ru, this message translates to:
  /// **'Устройства сети доступны, даже когда VPN выключен'**
  String get meshAlwaysBodyMobile;

  /// Devices page on a phone or tablet when the private network is stopped
  ///
  /// In ru, this message translates to:
  /// **'Частная сеть выключена: устройства сети недоступны.'**
  String get meshStoppedMobile;

  /// Devices page: button that keeps the private network on even with the VPN off
  ///
  /// In ru, this message translates to:
  /// **'Включить частную сеть'**
  String get meshTurnOn;

  /// Devices page: button that connects the VPN (the private network starts with it)
  ///
  /// In ru, this message translates to:
  /// **'Подключить VPN'**
  String get connectVpn;

  /// Folder name dialog: error under the field
  ///
  /// In ru, this message translates to:
  /// **'Папка с таким названием уже есть'**
  String get folderExists;

  /// Devices: folder header of a folder with no devices
  ///
  /// In ru, this message translates to:
  /// **'Пусто'**
  String get folderEmpty;

  /// Tooltip of a folder's '…' menu
  ///
  /// In ru, this message translates to:
  /// **'Действия с папкой'**
  String get folderActions;

  /// Snackbar after a device folder was deleted
  ///
  /// In ru, this message translates to:
  /// **'Папка удалена'**
  String get folderDeleted;

  /// Snackbar action that undoes what was just done
  ///
  /// In ru, this message translates to:
  /// **'Вернуть'**
  String get undo;

  /// Confirm button of the new folder dialog
  ///
  /// In ru, this message translates to:
  /// **'Создать папку'**
  String get folderCreate;

  /// Devices, this PC's card title when the Windows edition cannot accept RDP (Home)
  ///
  /// In ru, this message translates to:
  /// **'Подключения к этому ПК'**
  String get rdpUnsupportedTitle;

  /// Devices: button that copies a device's private network address
  ///
  /// In ru, this message translates to:
  /// **'Скопировать адрес'**
  String get copyAddress;

  /// Snackbar after a Windows PC's address was copied on macOS or iOS
  ///
  /// In ru, this message translates to:
  /// **'Адрес скопирован: добавьте его в Windows App'**
  String get rdpAddressCopied;

  /// Phone RDP sheet: the steps when the sign-in line is shown separately under them
  ///
  /// In ru, this message translates to:
  /// **'Адрес скопируется. В Windows App нажмите «+» → «Добавить ПК» и вставьте его. Это нужно один раз, дальше ПК будет в списке.'**
  String get rdpPhoneStepsShort;

  /// Snackbar on Android when Windows App could not be opened
  ///
  /// In ru, this message translates to:
  /// **'Установите Windows App и нажмите «Подключиться» ещё раз'**
  String get rdpPhoneInstall;

  /// Home, big status title while the app cannot reach the Nearspan service: what is shown below may be stale.
  ///
  /// In ru, this message translates to:
  /// **'Состояние неизвестно'**
  String get stateUnknown;

  /// Home, big status subtitle under stateUnknown.
  ///
  /// In ru, this message translates to:
  /// **'Нет связи со службой Nearspan'**
  String get stateUnknownSub;

  /// Home, big status title: the VPN is down and the kill switch keeps the internet closed while it retries.
  ///
  /// In ru, this message translates to:
  /// **'Интернет закрыт'**
  String get stateBlocking;

  /// Home, big status title: the kill switch keeps the internet closed and there is nothing to retry through (device revoked).
  ///
  /// In ru, this message translates to:
  /// **'Интернет закрыт защитой'**
  String get stateHeld;

  /// Home, big status title: the VPN is paused because the device is on a trusted Wi-Fi network.
  ///
  /// In ru, this message translates to:
  /// **'На паузе'**
  String get stateTrustedPaused;

  /// Home, critical banner when the kill switch could not be set; the system's own error text is in a tooltip.
  ///
  /// In ru, this message translates to:
  /// **'Защита от утечек не включилась: если VPN оборвётся, трафик пойдёт напрямую'**
  String get killSwitchNotOn;

  /// Home, title of the card with the three traffic counters (via VPN, direct, between devices).
  ///
  /// In ru, this message translates to:
  /// **'Трафик за 24 часа'**
  String get statTitle;

  /// Home, next to statTitle while the service does not answer: the time of the last data (HH:MM).
  ///
  /// In ru, this message translates to:
  /// **'данные на {time}'**
  String statAsOf(String time);

  /// Home, quick-add card everywhere but Windows: what can be typed (no apps there).
  ///
  /// In ru, this message translates to:
  /// **'Домен, ссылка или IP'**
  String get quickAddHintPhone;

  /// Home, routes card: text button on a group's line that makes the VPN use only that group.
  ///
  /// In ru, this message translates to:
  /// **'Выбрать'**
  String get groupUse;

  /// Home, routes card: on a group's line when none of its routes answers.
  ///
  /// In ru, this message translates to:
  /// **'не отвечает'**
  String get groupNotAnswering;

  /// Home, routes card: label before the two order choices (priority, latency).
  ///
  /// In ru, this message translates to:
  /// **'Порядок:'**
  String get routesOrder;

  /// Home, routes card: while sorted by latency the routes cannot be dragged to change priority.
  ///
  /// In ru, this message translates to:
  /// **'перетаскивание выключено'**
  String get routesDragOff;

  /// Home, routes card: how long ago the latency test ran (minutes).
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, =0{проверено только что} other{проверено {count} мин назад}}'**
  String speedTestedAgo(int count);

  /// Home, route row: latency measured by the last test (not live).
  ///
  /// In ru, this message translates to:
  /// **'тест: {ms} мс'**
  String latencyTested(int ms);

  /// Home, routes card: the latency test failed without a known reason; the raw text is in a tooltip.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось проверить маршруты: служба не ответила'**
  String get speedFailedGeneric;

  /// Home, update banner: a verified update is downloaded; installing briefly stops the VPN.
  ///
  /// In ru, this message translates to:
  /// **'Nearspan {version} готов к установке · VPN прервётся на несколько секунд'**
  String updateBanner(String version);

  /// Home, update banner button.
  ///
  /// In ru, this message translates to:
  /// **'Установить обновление'**
  String get updateInstallButton;

  /// Title of the route groups editor as a full page on phones (short to fit next to Save).
  ///
  /// In ru, this message translates to:
  /// **'Группы'**
  String get groupsTitleShort;

  /// Home, routes card on phones: tooltip of the menu with 'Test route latency' and 'Groups of routes'.
  ///
  /// In ru, this message translates to:
  /// **'Действия с маршрутами'**
  String get routesActions;

  /// Home, route row menu: raise the route's priority by one place.
  ///
  /// In ru, this message translates to:
  /// **'Поднять выше'**
  String get routeMoveUp;

  /// Home, route row menu: lower the route's priority by one place.
  ///
  /// In ru, this message translates to:
  /// **'Опустить ниже'**
  String get routeMoveDown;

  /// Exceptions screen on Android: hint inside the single field where people paste sites, addresses and apps. An Android app is written as its package name.
  ///
  /// In ru, this message translates to:
  /// **'Ссылка, домен, IP или пакет приложения (com.example.app)'**
  String get smartFieldHintAndroid;

  /// Exceptions screen on Android: under the single field when nothing typed is recognised. {section} is the title of the section with the list of installed apps (appBypassTitle).
  ///
  /// In ru, this message translates to:
  /// **'Не похоже на сайт, IP или приложение. Примеры: youtube.com, 10.0.0.0/8, com.example.app. Приложение проще выбрать из списка в разделе «{section}»'**
  String detectedNothingAndroid(String section);

  /// Exceptions screen on Linux, macOS and iOS: hint inside the single field where people paste sites and addresses (apps cannot be sent direct there).
  ///
  /// In ru, this message translates to:
  /// **'Ссылка, домен или IP'**
  String get smartFieldHintNoApps;

  /// Exceptions and Home screens on Linux, macOS and iOS: under the field when nothing typed is recognised as a site or an address.
  ///
  /// In ru, this message translates to:
  /// **'Не похоже на сайт или IP. Примеры: youtube.com, 10.0.0.0/8'**
  String get detectedNothingNoApps;

  /// Home, quick-add card title everywhere but Windows, where only sites and addresses can be typed.
  ///
  /// In ru, this message translates to:
  /// **'Пустить сайт напрямую'**
  String get quickAddTitleNoApps;

  /// Exceptions screen: under the field, after 'Recognised: N ·', how many pasted pieces were not recognised and the first few of them, separated by commas.
  ///
  /// In ru, this message translates to:
  /// **'не распознано: {count} ({list})'**
  String detectedSkippedNamed(int count, String list);

  /// Exceptions screen: where newly added rules send traffic, used inside ruleAddedOne and rulesAddedCount after a dash (lower case, mid-sentence).
  ///
  /// In ru, this message translates to:
  /// **'{action, select, direct{напрямую} proxy{через VPN} block{блокируется} other{{action}}}'**
  String ruleAddedWhere(String action);

  /// Exceptions screen: newly added rules go through the VPN by a chosen route or group of routes; used inside ruleAddedOne and rulesAddedCount after a dash.
  ///
  /// In ru, this message translates to:
  /// **'через VPN ({route})'**
  String ruleAddedWhereVia(String route);

  /// Exceptions screen: after one rule was added. {value} is the site, IP or app; {where} is ruleAddedWhere or ruleAddedWhereVia.
  ///
  /// In ru, this message translates to:
  /// **'Добавлено: {value} — {where}'**
  String ruleAddedOne(String value, String where);

  /// Exceptions screen: after several rules were added from a pasted list. {where} is ruleAddedWhere or ruleAddedWhereVia.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Добавлено {count} правило — {where}} few{Добавлено {count} правила — {where}} many{Добавлено {count} правил — {where}} other{Добавлено {count} правила — {where}}}'**
  String rulesAddedCount(int count, String where);

  /// Exceptions screen: after adding, the pasted pieces that were not recognised stay in the field; {list} names them, separated by commas.
  ///
  /// In ru, this message translates to:
  /// **'Не распознаны и остались в поле: {list}'**
  String rulesLeftInField(String list);

  /// Exceptions screen: notice at the top while the quick mode of this session is not 'rules'. {mode} is modeGlobal or modeDirect.
  ///
  /// In ru, this message translates to:
  /// **'Сейчас режим «{mode}»: исключения и наборы не действуют'**
  String exceptionsModeOff(String mode);

  /// Exceptions screen: button in the quick-mode notice that turns the rules back on. {mode} is modeRules ('по правилам' / 'rules').
  ///
  /// In ru, this message translates to:
  /// **'Включить режим «{mode}»'**
  String exceptionsModeBack(String mode);

  /// Exceptions screen: message after one of the user's rules was removed with its X button.
  ///
  /// In ru, this message translates to:
  /// **'Правило удалено'**
  String get ruleRemoved;

  /// Exceptions screen: action in the 'Rule removed' message that puts the rule back.
  ///
  /// In ru, this message translates to:
  /// **'Вернуть'**
  String get ruleRemovedUndo;

  /// Route picker and rule rows: the route or group a rule or set was given no longer exists (its traffic goes the VPN's usual way). Lower case.
  ///
  /// In ru, this message translates to:
  /// **'маршрут удалён'**
  String get ruleRouteGone;

  /// Exceptions screen: one line under the Sets title on which wins when a site is in several places.
  ///
  /// In ru, this message translates to:
  /// **'Правила важнее наборов, ваши наборы — важнее наборов релея'**
  String get setsOrderNote;

  /// Exceptions screen: subheading over the user's own rule sets.
  ///
  /// In ru, this message translates to:
  /// **'Мои наборы'**
  String get setsMine;

  /// Exceptions screen: subheading over the rule sets that come from the relay (Nearspan Relay).
  ///
  /// In ru, this message translates to:
  /// **'От релея'**
  String get setsFromRelay;

  /// Exceptions screen: button on a relay's rule set card that makes an own copy of it (short, fits a card footer).
  ///
  /// In ru, this message translates to:
  /// **'Копировать в мои'**
  String get setCopyShort;

  /// Exceptions screen: message after the user's rule sets were exported, one file each, into the folder {folder} (a path).
  ///
  /// In ru, this message translates to:
  /// **'Сохранено файлов: {count}. Папка: {folder}'**
  String setExportDoneIn(int count, String folder);

  /// Exceptions screen: part of the message after importing rule set files: how many new sets were added. Parts that would say 0 are left out.
  ///
  /// In ru, this message translates to:
  /// **'Импортировано наборов: {count}.'**
  String setImportAddedPart(int count);

  /// Exceptions screen: part of the message after importing rule set files: how many existing sets the files replaced.
  ///
  /// In ru, this message translates to:
  /// **'Заменено наборов: {count}.'**
  String setImportReplacedPart(int count);

  /// Exceptions screen: part of the message after importing rule set files: how many files could not be imported (the reasons follow in a window).
  ///
  /// In ru, this message translates to:
  /// **'Пропущено файлов: {count}.'**
  String setImportSkippedPart(int count);

  /// Rule set editor: the button that saves a new set.
  ///
  /// In ru, this message translates to:
  /// **'Создать набор'**
  String get setCreate;

  /// Rule set editor: the lines (their numbers, comma-separated in {lines}; each number can be tapped to go to it) that are none of a domain, IP or app. {count} is how many lines.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, =1{Строка {lines}: не домен, не IP-адрес и не приложение} other{Строки {lines}: не домен, не IP-адрес и не приложение}}'**
  String setBadLinesAt(int count, String lines);

  /// Rule set editor: a wrong line that is one plain word (such as Telegram), with how to write a Windows program, an Android app (its package name) or a whole top-level zone. {zone} is the word in lower case.
  ///
  /// In ru, this message translates to:
  /// **'Строка {line}: «{word}» — это не сайт и не приложение. Программа: {word}.exe, приложение Android: com.example.app, вся зона: .{zone}'**
  String setBareWord(String line, String word, String zone);

  /// Rule set editor: tooltip of a wrong line's number; tapping it selects that line in the text.
  ///
  /// In ru, this message translates to:
  /// **'Перейти к строке {line}'**
  String setGoToLine(String line);

  /// Android, list of apps outside the VPN: an app that is already outside because a 'direct' rule set holds it; its switch is on and cannot be changed here.
  ///
  /// In ru, this message translates to:
  /// **'из набора «{name}»'**
  String appBypassFromSet(String name);

  /// Android, list of apps outside the VPN: question when the app chosen already has a rule with another action (block or via VPN).
  ///
  /// In ru, this message translates to:
  /// **'Заменить правило для {app}?'**
  String appBypassReplaceTitle(String app);

  /// Android, list of apps outside the VPN: body of the question; {action} is the current rule's action (Block, Via VPN).
  ///
  /// In ru, this message translates to:
  /// **'Сейчас для него действует правило «{action}». Приложение выйдет из VPN, а это правило заменится.'**
  String appBypassReplaceBody(String action);

  /// Android, list of apps outside the VPN: button that replaces the app's other rule.
  ///
  /// In ru, this message translates to:
  /// **'Заменить'**
  String get appBypassReplace;

  /// Settings, trusted Wi-Fi networks: the details under 'Details', after the short explanation.
  ///
  /// In ru, this message translates to:
  /// **'Копию сети может поднять любой, кто знает её пароль. В других сетях VPN вернётся сам. Ваше нажатие кнопки действует до следующей смены сети.'**
  String get trustedMore;

  /// Settings, trusted Wi-Fi networks: the network this device is on now, where the VPN is paused (shown in a warning colour).
  ///
  /// In ru, this message translates to:
  /// **'{network} · VPN на паузе'**
  String trustedHerePaused(String network);

  /// Settings, trusted Wi-Fi networks: error in the window for a network's name when that name is already trusted.
  ///
  /// In ru, this message translates to:
  /// **'Эта сеть уже в списке'**
  String get trustedDuplicate;

  /// Settings, trusted Wi-Fi networks: tooltip of the X button of one network.
  ///
  /// In ru, this message translates to:
  /// **'Удалить {network}'**
  String trustedRemove(String network);

  /// Rule set editor: the wrong lines, none of a domain, IP or app. {lines} is their numbers, comma-separated (each can be tapped to go to it); {several} is 'yes' when there is more than one line, otherwise 'no'.
  ///
  /// In ru, this message translates to:
  /// **'{several, select, yes{Строки {lines}: не домен, не IP-адрес и не приложение} other{Строка {lines}: не домен, не IP-адрес и не приложение}}'**
  String setBadLinesList(String several, String lines);

  /// Android notification question: the button that brings the system's permission dialog
  ///
  /// In ru, this message translates to:
  /// **'Разрешить уведомления'**
  String get notifyAllow;

  /// Android notification question: the button that goes on without notifications
  ///
  /// In ru, this message translates to:
  /// **'Не нужно'**
  String get notifyNoThanks;

  /// Android notification question: small line under the explanation, the switch in Settings turns it on later
  ///
  /// In ru, this message translates to:
  /// **'Включить его можно потом в настройках.'**
  String get notifyAskLater;

  /// Android, Settings: switch for the ongoing notification shown while the VPN runs
  ///
  /// In ru, this message translates to:
  /// **'Уведомление, пока VPN включён'**
  String get notifySetting;

  /// Android, Settings: under the notification switch
  ///
  /// In ru, this message translates to:
  /// **'По нему видно, что защита работает. Без него VPN работает так же.'**
  String get notifySettingBody;

  /// Introduction tour, last card, pointing at the connect button while the VPN is already on
  ///
  /// In ru, this message translates to:
  /// **'VPN уже включён: эта же кнопка его выключает.'**
  String get tourDoneBodyConnected;

  /// Activity: the log does not update because the VPN is off
  ///
  /// In ru, this message translates to:
  /// **'Пауза: VPN выключен'**
  String get livePaused;

  /// Activity: the log does not update because the Nearspan service does not answer
  ///
  /// In ru, this message translates to:
  /// **'Пауза: служба не отвечает'**
  String get liveNoService;

  /// Activity: confirmation after a quick rule; value is a site, an address or an app
  ///
  /// In ru, this message translates to:
  /// **'{value} теперь идёт напрямую'**
  String ruleNowDirect(String value);

  /// Activity: confirmation after a quick rule; value is a site, an address or an app
  ///
  /// In ru, this message translates to:
  /// **'{value} теперь идёт через VPN'**
  String ruleNowVpn(String value);

  /// Activity, an opened entry: which rule sent it; what is a list of sites, addresses or apps, way is one of the ruleWay* texts
  ///
  /// In ru, this message translates to:
  /// **'Исключение: {what} → {way}'**
  String ruleExplain(String what, String way);

  /// Activity, an opened entry: the rule set that sent it; way is one of the ruleWay* texts
  ///
  /// In ru, this message translates to:
  /// **'Набор правил {what} → {way}'**
  String ruleExplainSet(String what, String way);

  /// Activity, an opened entry: it went to another device of the private network
  ///
  /// In ru, this message translates to:
  /// **'Адрес в частной сети → между устройствами'**
  String get ruleExplainMesh;

  /// Activity, an opened entry: a local (LAN) address always goes direct
  ///
  /// In ru, this message translates to:
  /// **'Локальный адрес → напрямую'**
  String get ruleExplainLocal;

  /// Activity, inside ruleExplain after the arrow: the traffic goes direct (lower case, mid-sentence)
  ///
  /// In ru, this message translates to:
  /// **'напрямую'**
  String get ruleWayDirect;

  /// Activity, inside ruleExplain after the arrow: the traffic goes through the VPN
  ///
  /// In ru, this message translates to:
  /// **'через VPN'**
  String get ruleWayVpn;

  /// Activity, inside ruleExplain after the arrow: through one route or group of routes, named
  ///
  /// In ru, this message translates to:
  /// **'через {route}'**
  String ruleWayRoute(String route);

  /// Activity, inside ruleExplain after the arrow: the traffic is blocked
  ///
  /// In ru, this message translates to:
  /// **'блокируется'**
  String get ruleWayBlock;

  /// Activity, an opened entry: label before a rule shown in its technical form
  ///
  /// In ru, this message translates to:
  /// **'Сработало правило:'**
  String get whyRuleRaw;

  /// Activity: tooltip of the mark of a connection that has ended (the ongoing one says inProgress)
  ///
  /// In ru, this message translates to:
  /// **'завершено'**
  String get activityClosed;

  /// Settings, Own routes: title of the confirmation before an own route is removed. {name} is the route's name.
  ///
  /// In ru, this message translates to:
  /// **'Удалить маршрут «{name}»?'**
  String routeRemoveTitle(String name);

  /// Settings, Own routes: body of the confirmation before an own route is removed.
  ///
  /// In ru, this message translates to:
  /// **'Ссылку и пароль не вернуть — маршрут придётся добавить заново.'**
  String get routeRemoveBody;

  /// Settings, Own routes: the destructive button of the remove confirmation and the item of a route's menu.
  ///
  /// In ru, this message translates to:
  /// **'Удалить маршрут'**
  String get routeRemove;

  /// Settings, Own routes: title of the confirmation before a subscription is removed. {host} is the subscription's server name.
  ///
  /// In ru, this message translates to:
  /// **'Удалить подписку {host}?'**
  String subscriptionRemoveTitle(String host);

  /// Settings, Own routes: body of the confirmation before a subscription is removed; the routes it brought go with it.
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, =0{В ней сейчас нет маршрутов.} one{{count} маршрут из неё тоже пропадёт.} few{{count} маршрута из неё тоже пропадут.} many{{count} маршрутов из неё тоже пропадут.} other{{count} маршрута из неё тоже пропадут.}}'**
  String subscriptionRemoveBody(int count);

  /// Settings, Own routes: the destructive button of the subscription remove confirmation and the item of a subscription's menu.
  ///
  /// In ru, this message translates to:
  /// **'Удалить подписку'**
  String get subscriptionRemove;

  /// Tooltip of the three-dot menu button of a route or a subscription row on phones.
  ///
  /// In ru, this message translates to:
  /// **'Ещё действия'**
  String get moreActions;

  /// Settings, Connection: body of the auto-connect switch on Android and iOS.
  ///
  /// In ru, this message translates to:
  /// **'Nearspan подключится сам после перезагрузки телефона и после сбоев'**
  String get autoConnectBodyMobile;

  /// Settings, Connection: body of the kill switch on Android and iOS (no remote desktop there).
  ///
  /// In ru, this message translates to:
  /// **'Если все маршруты недоступны, интернет закрывается, пока VPN не вернётся. Если выключить — на это время трафик идёт напрямую, без защиты.'**
  String get killSwitchBodyMobile;

  /// Settings, About: link to the studio's privacy policy page (brand about.privacy).
  ///
  /// In ru, this message translates to:
  /// **'Конфиденциальность'**
  String get aboutPrivacy;

  /// Settings, About: link to the legal information on the studio's site (brand about.legal).
  ///
  /// In ru, this message translates to:
  /// **'Правовая информация'**
  String get aboutLegal;

  /// Settings, Privacy card: link to the studio's privacy policy page at the bottom of the card.
  ///
  /// In ru, this message translates to:
  /// **'Политика конфиденциальности'**
  String get privacyPolicyLink;

  /// Settings, Updates: the installed version, followed by when updates were last checked.
  ///
  /// In ru, this message translates to:
  /// **'У вас {version}'**
  String updateInstalledLine(String version);

  /// Settings, Updates: after the installed version, when updates were last checked today. {time} is like 14:06.
  ///
  /// In ru, this message translates to:
  /// **'проверено в {time}'**
  String updateCheckedAt(String time);

  /// Settings, Updates: after the installed version, when updates were last checked on an earlier day. {date} is a short date with time.
  ///
  /// In ru, this message translates to:
  /// **'проверено {date}'**
  String updateCheckedOn(String date);

  /// Settings, Updates: opens the full release notes of the waiting update.
  ///
  /// In ru, this message translates to:
  /// **'Подробнее'**
  String get updateNotesMore;

  /// Settings, Updates: folds the release notes back.
  ///
  /// In ru, this message translates to:
  /// **'Свернуть'**
  String get updateNotesLess;

  /// Settings, AI agents: label above the choice of what the commands below allow agents to do.
  ///
  /// In ru, this message translates to:
  /// **'Доступ агентов'**
  String get agentsAccess;

  /// Settings, AI agents: the read-only choice for the commands below.
  ///
  /// In ru, this message translates to:
  /// **'Агенты только смотрят'**
  String get agentsReadOnly;

  /// Settings, AI agents: the choice that adds --allow-changes to the commands below.
  ///
  /// In ru, this message translates to:
  /// **'Агенты могут менять настройки'**
  String get agentsMayChange;

  /// Settings, AI agents: the choice only changes the commands shown; agents added before keep what they had.
  ///
  /// In ru, this message translates to:
  /// **'Уже подключённых агентов это не меняет: подключите их заново.'**
  String get agentsChoiceNote;

  /// Settings, AI agents: label above the chips that pick the MCP client the snippets below are for.
  ///
  /// In ru, this message translates to:
  /// **'Клиент'**
  String get agentsClient;

  /// Settings, AI agents: the first chip, snippets that suit any MCP client. The other chips are product names.
  ///
  /// In ru, this message translates to:
  /// **'Любой клиент'**
  String get agentsAnyClient;

  /// Settings, AI agents, client "Any client": above the command line that starts the stdio server.
  ///
  /// In ru, this message translates to:
  /// **'Любой MCP-клиент запускает сервер этой командой (stdio).'**
  String get agentsCommandHint;

  /// Settings, AI agents, client "Any client": above the generic mcpServers JSON.
  ///
  /// In ru, this message translates to:
  /// **'Или вставьте это в настройки MCP клиента: такой формат понимает большинство.'**
  String get agentsJsonHint;

  /// Settings, AI agents, client Cursor: where the JSON below goes. {file} is a file path.
  ///
  /// In ru, this message translates to:
  /// **'Вставьте это в {file}.'**
  String agentsCursorHint(String file);

  /// Settings, AI agents, client VS Code: where the JSON below goes. {file} is a project file path, {command} the VS Code command that opens the user MCP config.
  ///
  /// In ru, this message translates to:
  /// **'Вставьте это в {file} проекта или в общий конфиг через команду {command}.'**
  String agentsVsCodeHint(String file, String command);

  /// Settings: title of the card and of the page with the service's detailed log (not the activity log of the main tabs).
  ///
  /// In ru, this message translates to:
  /// **'Технический журнал'**
  String get debugLogTitle;

  /// Settings, Debug log card: the button that opens the log page.
  ///
  /// In ru, this message translates to:
  /// **'Открыть технический журнал'**
  String get debugLogOpen;

  /// Settings, Debug log card: what the log is and what is in it (the page shows it uncleaned; feedback cleans it).
  ///
  /// In ru, this message translates to:
  /// **'Подробная запись работы службы Nearspan для разбора проблем. В ней есть адреса, маршруты и имена устройств, поэтому делитесь ею только с теми, кому доверяете. В обратную связь журнал уходит очищенным.'**
  String get debugLogBody;

  /// Debug log page on a computer: the service does not answer.
  ///
  /// In ru, this message translates to:
  /// **'Служба Nearspan не отвечает, поэтому журнал недоступен. Перезапустите приложение или компьютер.'**
  String get logUnavailable;

  /// Debug log page on Android and iOS: the service does not answer.
  ///
  /// In ru, this message translates to:
  /// **'Служба Nearspan не отвечает, поэтому журнал недоступен. Перезапустите приложение или телефон.'**
  String get logUnavailableMobile;

  /// Tooltip of a refresh button that reloads what a page shows (the debug log).
  ///
  /// In ru, this message translates to:
  /// **'Обновить'**
  String get refresh;

  /// Feedback form: under the disabled 'Attach the debug log' tick when the service does not answer.
  ///
  /// In ru, this message translates to:
  /// **'Журнал недоступен: служба Nearspan не отвечает.'**
  String get feedbackLogUnavailable;

  /// Feedback form: label of the message field (its hint is feedbackMessage).
  ///
  /// In ru, this message translates to:
  /// **'Сообщение'**
  String get feedbackMessageLabel;

  /// Feedback form: beside the disabled Send button while the message is empty.
  ///
  /// In ru, this message translates to:
  /// **'Напишите сообщение'**
  String get feedbackSendHint;

  /// Settings, Own routes: opens the list of formats that can be pasted.
  ///
  /// In ru, this message translates to:
  /// **'Что можно вставить?'**
  String get customRoutesFormatsTitle;

  /// Settings, Own routes: the formats that can be pasted, one per line with a bullet. Protocol and product names stay as they are.
  ///
  /// In ru, this message translates to:
  /// **'• ссылки VLESS, Hysteria, Trojan, VMess, TUIC и SS\n• ключ Amnezia (vpn://)\n• конфиг WireGuard или AmneziaWG\n• конфиг sing-box, Hiddify, Xray или Clash\n• адрес подписки\n• купленный прокси: ссылка socks5:// или http://, строка вида хост:порт:логин:пароль или кнопка «Добавить прокси»'**
  String get customRoutesFormats;

  /// Route dialog: heading above the switches of the rule sets that can go through this route.
  ///
  /// In ru, this message translates to:
  /// **'Наборы сайтов через этот маршрут'**
  String get routeSetsTitle;

  /// Settings, Nearspan Relay card: this device's name and the relay's server.
  ///
  /// In ru, this message translates to:
  /// **'Это устройство: {name} · релей {server}'**
  String relayDeviceLine(String name, String server);

  /// Settings, Nearspan Relay card: the device's id at the relay, small and copyable.
  ///
  /// In ru, this message translates to:
  /// **'ID устройства: {id}'**
  String relayDeviceId(String id);

  /// Share dialog of a subscription whose last update failed. {error} is the provider's answer, like HTTP 404.
  ///
  /// In ru, this message translates to:
  /// **'Подписка сейчас не обновляется ({error}). Возможно, ссылка уже не работает.'**
  String shareSubscriptionFailing(String error);

  /// Home, main button when only the private network runs (no VPN server yet): goes to the Devices section.
  ///
  /// In ru, this message translates to:
  /// **'Открыть устройства'**
  String get homeOpenDevices;

  /// Windows: an action only an administrator of the computer may do (Remote Desktop, sharing a route's link, the private network, codes for other devices), asked by a user who is not one.
  ///
  /// In ru, this message translates to:
  /// **'Это может сделать только администратор этого компьютера. Войдите под учётной записью администратора и повторите.'**
  String get errAdminRequired;

  /// No description provided for @deviceMovedTo.
  ///
  /// In ru, this message translates to:
  /// **'Устройство {device} перенесено в папку {folder}'**
  String deviceMovedTo(String device, String folder);

  /// No description provided for @deviceMovedOut.
  ///
  /// In ru, this message translates to:
  /// **'Устройство {device} больше не в папке'**
  String deviceMovedOut(String device);

  /// No description provided for @folderDropOut.
  ///
  /// In ru, this message translates to:
  /// **'Отпустите здесь, чтобы убрать устройство из папки'**
  String get folderDropOut;

  /// ProAnima Brand crash.title: the question after a crash
  ///
  /// In ru, this message translates to:
  /// **'Приложение {product} закрылось из-за ошибки'**
  String crashTitle(String product);

  /// No description provided for @crashBody.
  ///
  /// In ru, this message translates to:
  /// **'Отчёт поможет её исправить. Перед отправкой можно посмотреть, что в нём.'**
  String get crashBody;

  /// No description provided for @crashShow.
  ///
  /// In ru, this message translates to:
  /// **'Показать отчёт'**
  String get crashShow;

  /// No description provided for @crashSend.
  ///
  /// In ru, this message translates to:
  /// **'Отправить отчёт'**
  String get crashSend;

  /// No description provided for @crashSkip.
  ///
  /// In ru, this message translates to:
  /// **'Не отправлять'**
  String get crashSkip;

  /// No description provided for @crashReportsLabel.
  ///
  /// In ru, this message translates to:
  /// **'Отчёты об ошибках'**
  String get crashReportsLabel;

  /// No description provided for @crashAsk.
  ///
  /// In ru, this message translates to:
  /// **'Спрашивать перед отправкой'**
  String get crashAsk;

  /// No description provided for @crashAlways.
  ///
  /// In ru, this message translates to:
  /// **'Отправлять всегда'**
  String get crashAlways;

  /// No description provided for @crashNever.
  ///
  /// In ru, this message translates to:
  /// **'Не отправлять'**
  String get crashNever;

  /// No description provided for @crashReportSent.
  ///
  /// In ru, this message translates to:
  /// **'Отчёт отправлен. Номер: {id}.'**
  String crashReportSent(String id);

  /// No description provided for @crashReportFailed.
  ///
  /// In ru, this message translates to:
  /// **'Не удалось отправить отчёт. Он сохранён: приложение предложит его снова при следующем запуске.'**
  String get crashReportFailed;

  /// Privacy: what the crash reports setting does
  ///
  /// In ru, this message translates to:
  /// **'Если Nearspan закроется из-за ошибки, при следующем запуске приложение предложит отправить отчёт. Имена и адреса из его журнала убраны.'**
  String get crashReportsBody;

  /// Title of the window that shows a crash report as it would be sent
  ///
  /// In ru, this message translates to:
  /// **'Отчёт об ошибке'**
  String get crashReportView;

  /// Privacy: heading of the block with the copy and the deletion of the person's data (ProAnima Brand set-data)
  ///
  /// In ru, this message translates to:
  /// **'Ваши данные'**
  String get dataTitle;

  /// Privacy: what the copy holds and what deleting does
  ///
  /// In ru, this message translates to:
  /// **'Копия всего, что Nearspan хранит на этом устройстве, в файле JSON: маршруты со ссылками, подписки, наборы правил, настройки и отчёты об ошибках. Удаление стирает всё это, как после новой установки.'**
  String get dataBody;

  /// Privacy: button that saves a copy of the person's data to a JSON file
  ///
  /// In ru, this message translates to:
  /// **'Сохранить копию'**
  String get dataExport;

  /// Privacy: button that deletes the person's data (asks first)
  ///
  /// In ru, this message translates to:
  /// **'Удалить мои данные'**
  String get dataErase;

  /// Title of the question before deleting the person's data
  ///
  /// In ru, this message translates to:
  /// **'Удалить ваши данные?'**
  String get dataEraseTitle;

  /// Body of the question before deleting the person's data: what goes, that it cannot be undone
  ///
  /// In ru, this message translates to:
  /// **'VPN выключится, устройство отключится от релея, а ваши маршруты, подписки, наборы правил, папки, доверенные сети, настройки, журналы и отчёты об ошибках будут удалены. Отменить это нельзя. Если копия может понадобиться, сначала сохраните её.'**
  String get dataEraseBody;

  /// The button in that question that deletes (critical colour)
  ///
  /// In ru, this message translates to:
  /// **'Удалить'**
  String get dataEraseConfirm;

  /// The copy of the data was saved; path is where
  ///
  /// In ru, this message translates to:
  /// **'Копия сохранена: {path}'**
  String dataSaved(String path);

  /// The copy of the data was saved where the system chose (Android), no path known
  ///
  /// In ru, this message translates to:
  /// **'Копия сохранена'**
  String get dataSavedHere;

  /// The copy could not be written to the chosen file; reason is the system's message
  ///
  /// In ru, this message translates to:
  /// **'Не удалось сохранить файл: {reason}'**
  String dataSaveFailed(String reason);

  /// The person's data was deleted
  ///
  /// In ru, this message translates to:
  /// **'Ваши данные удалены'**
  String get dataErased;

  /// Tooltip of the button that picks the order of the device list
  ///
  /// In ru, this message translates to:
  /// **'Порядок'**
  String get devicesSort;

  /// Device list order: by name
  ///
  /// In ru, this message translates to:
  /// **'По имени'**
  String get devicesSortName;

  /// Device list order: devices online first
  ///
  /// In ru, this message translates to:
  /// **'Сначала в сети'**
  String get devicesSortOnline;

  /// Device list order: by operating system
  ///
  /// In ru, this message translates to:
  /// **'По системе'**
  String get devicesSortOs;

  /// Filter chip: show only the devices online
  ///
  /// In ru, this message translates to:
  /// **'В сети'**
  String get filterOnline;

  /// Section of starred devices at the top of the device list
  ///
  /// In ru, this message translates to:
  /// **'Избранное'**
  String get devicesFavorites;

  /// Section of every device, under Favourites, when there are no folders
  ///
  /// In ru, this message translates to:
  /// **'Все устройства'**
  String get devicesAll;

  /// Star a device: it goes to Favourites
  ///
  /// In ru, this message translates to:
  /// **'В избранное'**
  String get favoriteAdd;

  /// Take the star off a device
  ///
  /// In ru, this message translates to:
  /// **'Убрать из избранного'**
  String get favoriteRemove;

  /// Tooltip of the menu button of a device row
  ///
  /// In ru, this message translates to:
  /// **'Действия с устройством'**
  String get deviceActions;

  /// Menu item and window title: the person's own name for a device and a note
  ///
  /// In ru, this message translates to:
  /// **'Имя и заметка'**
  String get deviceEdit;

  /// Text of the name and note window; device is the name in the private network
  ///
  /// In ru, this message translates to:
  /// **'Своё имя и заметка видны только на этом устройстве. Имя в сети: {device}.'**
  String deviceEditBody(String device);

  /// Field: the person's own name for a device
  ///
  /// In ru, this message translates to:
  /// **'Ваше имя для устройства'**
  String get deviceLabel;

  /// Field: a note about a device
  ///
  /// In ru, this message translates to:
  /// **'Заметка'**
  String get deviceNote;

  /// Menu item, button and window title: the groups a device is in
  ///
  /// In ru, this message translates to:
  /// **'Группы'**
  String get deviceGroups;

  /// Title of the groups window for several selected devices
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Группы {count} устройства} few{Группы {count} устройств} many{Группы {count} устройств} other{Группы {count} устройства}}'**
  String deviceGroupsFor(int count);

  /// Field, button and window title: a new device group
  ///
  /// In ru, this message translates to:
  /// **'Новая группа'**
  String get deviceGroupNew;

  /// A device group of this name is already there
  ///
  /// In ru, this message translates to:
  /// **'Группа с таким названием уже есть'**
  String get deviceGroupExists;

  /// Button after the group chips: rename, delete or add device groups
  ///
  /// In ru, this message translates to:
  /// **'Изменить группы'**
  String get deviceGroupsManage;

  /// Button after the filter chips while there are no device groups
  ///
  /// In ru, this message translates to:
  /// **'Создать группу'**
  String get deviceGroupsCreate;

  /// Title of the window that lists the device groups
  ///
  /// In ru, this message translates to:
  /// **'Группы устройств'**
  String get deviceGroupsTitle;

  /// What a device group is, in the window that lists them
  ///
  /// In ru, this message translates to:
  /// **'Группа — это метка: одно устройство может быть в нескольких группах. Выберите группу над списком, чтобы показать только её устройства.'**
  String get deviceGroupsBody;

  /// There are no device groups yet; what one is
  ///
  /// In ru, this message translates to:
  /// **'Групп пока нет. Группа — это метка: одно устройство может быть сразу в нескольких, например «Офис» и «Серверы».'**
  String get deviceGroupsEmpty;

  /// Field: the name of a device group
  ///
  /// In ru, this message translates to:
  /// **'Название группы'**
  String get deviceGroupName;

  /// Rename a device group
  ///
  /// In ru, this message translates to:
  /// **'Переименовать группу'**
  String get deviceGroupRename;

  /// Delete a device group (the devices stay)
  ///
  /// In ru, this message translates to:
  /// **'Удалить группу'**
  String get deviceGroupDelete;

  /// A device group was deleted; the snackbar can bring it back
  ///
  /// In ru, this message translates to:
  /// **'Группа {group} удалена'**
  String deviceGroupDeleted(String group);

  /// How many devices are in a group
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} устройство} few{{count} устройства} many{{count} устройств} other{{count} устройства}}'**
  String deviceGroupSize(int count);

  /// Copy the device's name in the private network (its DNS name)
  ///
  /// In ru, this message translates to:
  /// **'Скопировать имя в сети'**
  String get copyName;

  /// The network name was copied
  ///
  /// In ru, this message translates to:
  /// **'Имя скопировано'**
  String get nameCopied;

  /// The address was copied
  ///
  /// In ru, this message translates to:
  /// **'Адрес скопирован'**
  String get addressCopied;

  /// Menu item: select this device
  ///
  /// In ru, this message translates to:
  /// **'Выбрать'**
  String get deviceSelect;

  /// Menu item: take this device out of the selection
  ///
  /// In ru, this message translates to:
  /// **'Убрать из выбранных'**
  String get deviceUnselect;

  /// How many devices are selected, in the bar at the bottom
  ///
  /// In ru, this message translates to:
  /// **'Выбрано: {count}'**
  String selectedCount(int count);

  /// Select every device the list shows
  ///
  /// In ru, this message translates to:
  /// **'Выбрать все'**
  String get selectAll;

  /// Close the selection bar: nothing stays selected
  ///
  /// In ru, this message translates to:
  /// **'Снять выбор'**
  String get selectionClear;

  /// Several devices were moved to a folder
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} устройство перенесено в папку {folder}} few{{count} устройства перенесены в папку {folder}} many{{count} устройств перенесено в папку {folder}} other{{count} устройства перенесены в папку {folder}}}'**
  String devicesMovedTo(int count, String folder);

  /// Several devices were taken out of their folders
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} устройство больше не в папке} few{{count} устройства больше не в папках} many{{count} устройств больше не в папках} other{{count} устройства больше не в папках}}'**
  String devicesMovedOut(int count);

  /// The filter chips leave no device in the list
  ///
  /// In ru, this message translates to:
  /// **'Под эти фильтры ничего не подходит'**
  String get devicesNoFilterMatch;

  /// Turn every filter chip off and clear the search
  ///
  /// In ru, this message translates to:
  /// **'Сбросить фильтры'**
  String get filtersReset;

  /// Under an empty own folder: how to put a device in it
  ///
  /// In ru, this message translates to:
  /// **'Перетащите сюда устройство или выберите «Переместить в папку» в его меню'**
  String get folderEmptyHint;

  /// Title of the folder picker for several selected devices
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{Переместить {count} устройство} few{Переместить {count} устройства} many{Переместить {count} устройств} other{Переместить {count} устройства}}'**
  String moveDevicesTitle(int count);

  /// Home status title: the route pinned by hand does not answer, nothing gets through
  ///
  /// In ru, this message translates to:
  /// **'Закреплённый маршрут не отвечает'**
  String get statePinnedDown;

  /// Under statePinnedDown; the button "Back to auto" follows
  ///
  /// In ru, this message translates to:
  /// **'Закреплён маршрут {route}, поэтому интернет через VPN не работает. Верните авто, чтобы перейти на другой.'**
  String statePinnedDownSub(String route);

  /// Home: the VPN could not start; "Details" shows the technical reason
  ///
  /// In ru, this message translates to:
  /// **'VPN не запустился.'**
  String get vpnStartFailed;

  /// The background service did not answer an action in time
  ///
  /// In ru, this message translates to:
  /// **'Служба Nearspan не ответила вовремя. Попробуйте ещё раз.'**
  String get errCoreTimeout;

  /// The connection to the background service broke during an action
  ///
  /// In ru, this message translates to:
  /// **'Связь со службой Nearspan прервалась. Попробуйте ещё раз.'**
  String get errCoreLost;

  /// A key for servers was entered in the ordinary app
  ///
  /// In ru, this message translates to:
  /// **'Это ключ для серверов. Для этого устройства создайте в панели релея обычный ключ подключения.'**
  String get errServerModeRequired;

  /// A key for servers no longer works
  ///
  /// In ru, this message translates to:
  /// **'Ключ для серверов истёк, отозван или уже использован. Создайте новый в панели релея.'**
  String get errServerKeySpent;

  /// The relay does not take servers yet
  ///
  /// In ru, this message translates to:
  /// **'Этот релей пока не принимает серверы: его панель не управляет правилами доступа частной сети.'**
  String get errMeshRulesExternal;

  /// Two users of the relay have the same name in the private network
  ///
  /// In ru, this message translates to:
  /// **'У другого пользователя релея такое же имя в частной сети. Администратору нужно переименовать одного из них.'**
  String get errServerNameShared;

  /// Refused: this computer runs Nearspan in server mode
  ///
  /// In ru, this message translates to:
  /// **'На этом компьютере Nearspan работает в серверном режиме: VPN и маршруты здесь не используются.'**
  String get errServerMode;

  /// Refused: this machine is a copy of a server already in the private network
  ///
  /// In ru, this message translates to:
  /// **'Этот компьютер — копия другого. Подключите его к релею заново отдельным ключом.'**
  String get errMachineCopied;

  /// Consent screen, after saving the answer failed: go on to the app and be asked again another time
  ///
  /// In ru, this message translates to:
  /// **'Продолжить, спросить позже'**
  String get consentLater;

  /// Under the buttons while the device is being added
  ///
  /// In ru, this message translates to:
  /// **'Подключаемся. Это может занять до полутора минут.'**
  String get enrollWaiting;

  /// Completes "Could not update: {error}"
  ///
  /// In ru, this message translates to:
  /// **'нет связи с сервером'**
  String get reasonNoConnection;

  /// Completes "Could not update: {error}"; code is an HTTP status such as 404
  ///
  /// In ru, this message translates to:
  /// **'сервер ответил ошибкой {code}'**
  String reasonServerCode(String code);

  /// Button after something could not be read
  ///
  /// In ru, this message translates to:
  /// **'Повторить'**
  String get retry;

  /// Rule set editor: the set itself was saved, its route or group was not
  ///
  /// In ru, this message translates to:
  /// **'Набор сохранён, но маршрут для него не задан. {error}'**
  String setSavedNoRoute(String error);

  /// Android app picker: the list of installed apps could not be read
  ///
  /// In ru, this message translates to:
  /// **'Не удалось прочитать список приложений.'**
  String get appsReadFailed;

  /// Activity: there are connections, but none for the chosen filter
  ///
  /// In ru, this message translates to:
  /// **'По этому фильтру соединений нет.'**
  String get activityFilterEmpty;

  /// Button under activityFilterEmpty
  ///
  /// In ru, this message translates to:
  /// **'Показать все'**
  String get activityShowAll;

  /// Activity: entries that came while a row is open; a press shows them
  ///
  /// In ru, this message translates to:
  /// **'{count, plural, one{{count} новая запись} few{{count} новые записи} many{{count} новых записей} other{{count} новых записи}}'**
  String activityNewEntries(int count);

  /// Activity: under the list, when older entries are not shown
  ///
  /// In ru, this message translates to:
  /// **'Показаны последние записи: {count}'**
  String activityCut(int count);

  /// Activity, by app: under the list, when there are more apps
  ///
  /// In ru, this message translates to:
  /// **'Показаны приложения с наибольшим трафиком: {count}'**
  String activityAppsCut(int count);

  /// Under a new connection key
  ///
  /// In ru, this message translates to:
  /// **'Действует до {time}'**
  String keyValidUntil(String time);

  /// Under a connection key whose time is over
  ///
  /// In ru, this message translates to:
  /// **'Срок ключа истёк. Закройте окно и создайте новый.'**
  String get keyExpired;

  /// A rule names a group of routes that is gone
  ///
  /// In ru, this message translates to:
  /// **'группа удалена'**
  String get ruleGroupGone;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) => <String>[
    'ar',
    'de',
    'en',
    'es',
    'fr',
    'hi',
    'ja',
    'ko',
    'pt',
    'ru',
    'zh',
  ].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'ar':
      return AppLocalizationsAr();
    case 'de':
      return AppLocalizationsDe();
    case 'en':
      return AppLocalizationsEn();
    case 'es':
      return AppLocalizationsEs();
    case 'fr':
      return AppLocalizationsFr();
    case 'hi':
      return AppLocalizationsHi();
    case 'ja':
      return AppLocalizationsJa();
    case 'ko':
      return AppLocalizationsKo();
    case 'pt':
      return AppLocalizationsPt();
    case 'ru':
      return AppLocalizationsRu();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
