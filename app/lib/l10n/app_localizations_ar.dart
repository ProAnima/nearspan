// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'Nearspan';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navDevices => 'الأجهزة';

  @override
  String get navExceptions => 'الاستثناءات';

  @override
  String get navActivity => 'النشاط';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get stateProtected => 'محمي';

  @override
  String statePrimarySub(String route) {
    return 'المسار الأساسي · $route';
  }

  @override
  String get stateReserve => 'محمي · احتياطي';

  @override
  String stateReserveSub(String route, int minutes) {
    return '$route · الأساسي متوقف منذ $minutes د — جارٍ الفحص';
  }

  @override
  String get stateReconnecting => 'جارٍ إعادة الاتصال…';

  @override
  String stateReconnectingSub(int attempt, int seconds) {
    return 'المحاولة $attempt · التالية بعد $seconds ث';
  }

  @override
  String get stateStarting => 'جارٍ الاتصال…';

  @override
  String get stateStartingSub => 'جارٍ فحص المسارات';

  @override
  String get stateStartingNow => 'جارٍ تشغيل VPN';

  @override
  String get statePinned => 'محمي · يدوي';

  @override
  String statePinnedSub(String route) {
    return 'المسار $route مثبّت';
  }

  @override
  String get stateOff => 'غير متصل';

  @override
  String get stateOffSub => 'اضغط للاتصال';

  @override
  String get connect => 'اتصال';

  @override
  String get disconnect => 'قطع الاتصال';

  @override
  String get routesTitle => 'المسارات';

  @override
  String get routesAuto => 'تلقائي · حسب الأولوية';

  @override
  String get routesPinnedHint => 'مثبّت يدويًا';

  @override
  String get routeActive => 'نشط';

  @override
  String get routeReady => 'جاهز';

  @override
  String get routeDown => 'متوقف';

  @override
  String get routeChecking => 'قيد الفحص';

  @override
  String get routeIdle => 'غير مستخدم';

  @override
  String get routePin => 'تثبيت';

  @override
  String get routeUnpin => 'العودة إلى التلقائي';

  @override
  String get routeSwitchHint => 'التبديل إلى هذا المسار';

  @override
  String latencyMs(int ms) {
    return '$ms ملي ث';
  }

  @override
  String get statVpn => 'عبر VPN';

  @override
  String get statDirect => 'مباشرة';

  @override
  String get statMesh => 'بين الأجهزة';

  @override
  String get statWindow => 'خلال آخر 24 ساعة';

  @override
  String get quickAddTitle => 'تمرير موقع أو تطبيق مباشرة';

  @override
  String get quickAddHint => 'نطاق أو رابط أو IP أو تطبيق (.exe)';

  @override
  String get add => 'إضافة';

  @override
  String ruleAdded(String value, String action) {
    return 'تم: $value ← $action';
  }

  @override
  String get recentEvents => 'آخر الأحداث';

  @override
  String get openActivity => 'فتح النشاط';

  @override
  String get noEvents => 'كل شيء هادئ حتى الآن';

  @override
  String eventSwitched(String from, String to) {
    return '$from ← $to';
  }

  @override
  String get eventAllDown => 'لا يستجيب أي مسار — جارٍ إعادة الاتصال';

  @override
  String get eventRefresh => 'جارٍ تحديث الإعدادات من الخادم';

  @override
  String get eventNetwork => 'تغيّرت الشبكة — جارٍ فحص المسارات مجددًا';

  @override
  String get coreNotRunningTitle => 'خدمة Nearspan لا تعمل';

  @override
  String get coreNotRunningBody =>
      'لا يستطيع التطبيق الوصول إلى نواة العميل. شغّل خدمة Nearspan وانتظر بضع ثوانٍ.';

  @override
  String get exceptionsSubtitle => 'ما يتجاوز VPN. كل ما عداه محمي تلقائيًا.';

  @override
  String get smartFieldLabel => 'إضافة استثناء';

  @override
  String get smartFieldHint => 'الصق رابطًا أو نطاقًا أو IP أو اسم تطبيق';

  @override
  String get detectedEmpty => 'يُكتشف النوع تلقائيًا: موقع أو IP أو تطبيق';

  @override
  String detectedSite(String value) {
    return 'الموقع $value وكل نطاقاته الفرعية';
  }

  @override
  String detectedIp(String value) {
    return 'عنوان IP أو شبكة فرعية $value';
  }

  @override
  String detectedApp(String value) {
    return 'التطبيق $value';
  }

  @override
  String get detectedNothing => 'لا يبدو هذا موقعًا أو IP أو تطبيقًا';

  @override
  String get actionDirect => 'مباشرة';

  @override
  String get actionProxy => 'عبر VPN';

  @override
  String get actionBlock => 'حظر';

  @override
  String get presetsTitle => 'القوائم';

  @override
  String get appBypassTitle => 'تطبيقات خارج VPN';

  @override
  String get appBypassBody =>
      'بعض التطبيقات ترفض العمل عندما ترى VPN. التطبيقات التي تختارها هنا تحصل على الشبكة العادية ولا تلاحظ VPN.';

  @override
  String get appBypassPick => 'اختيار التطبيقات';

  @override
  String get appBypassSearch => 'البحث عن تطبيق';

  @override
  String presetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عنوان',
      many: '$count عنوانًا',
      few: '$count عناوين',
      two: 'عنوانان',
      one: 'عنوان واحد',
      zero: 'لا عناوين',
    );
    return '$_temp0';
  }

  @override
  String get setsEmpty =>
      'القائمة تضم مواقع وعناوين وتطبيقات بإجراء واحد: مباشرة أو عبر VPN أو حظر. لا توجد قوائم بعد: أنشئ قائمة أو استورد ملفات القوائم.';

  @override
  String get setNew => 'قائمة جديدة';

  @override
  String get setImport => 'استيراد';

  @override
  String get setImportFiles => 'استيراد ملفات';

  @override
  String get setExport => 'تصدير';

  @override
  String get setFromRelay => 'من المرحّل';

  @override
  String get setMine => 'قائمتي';

  @override
  String get setCopy => 'نسخ إلى قوائمي';

  @override
  String get setEditTitle => 'تعديل القائمة';

  @override
  String get setDelete => 'حذف القائمة';

  @override
  String setDeleteTitle(String name) {
    return 'حذف القائمة $name؟';
  }

  @override
  String get setDeleteBody =>
      'تعود مواقعها وعناوينها إلى المسار المعتاد. لا يمكن التراجع عن ذلك: للاحتفاظ بنسخة، صدّر القائمة أولًا.';

  @override
  String get delete => 'حذف';

  @override
  String get setName => 'الاسم';

  @override
  String get setAction => 'الإجراء';

  @override
  String get setEntries => 'المواقع والعناوين والتطبيقات';

  @override
  String get setEntriesHint => 'نطاق أو عنوان IP أو تطبيق واحد في كل سطر';

  @override
  String setCount(int count) {
    return 'العناصر: $count';
  }

  @override
  String setBadLines(String lines) {
    return 'ليست نطاقًا أو عنوان IP أو تطبيقًا، الأسطر: $lines';
  }

  @override
  String get setNameRequired => 'أدخل اسمًا';

  @override
  String setNameTooLong(int max) {
    return 'عدد الأحرف لا يتجاوز $max';
  }

  @override
  String get setEmptyEntries =>
      'أضف نطاقًا أو عنوان IP أو تطبيقًا واحدًا على الأقل';

  @override
  String setTooMany(int max) {
    return 'لا يتجاوز عدد عناصر القائمة $max';
  }

  @override
  String errSetLimit(int max) {
    return 'لديك بالفعل الحد الأقصى من القوائم: $max';
  }

  @override
  String errSetTotal(int max) {
    return 'لا يتجاوز مجموع عناصر كل القوائم $max';
  }

  @override
  String errSetEntry(String entry) {
    return 'ليس نطاقًا أو عنوان IP أو تطبيقًا: $entry';
  }

  @override
  String get errSetNotFound => 'هذه القائمة لم تعد موجودة';

  @override
  String get errSetRelayGone => 'لم تعد هذه القائمة موجودة على المرحّل';

  @override
  String get errSetSchema => 'ليس ملف قائمة Nearspan';

  @override
  String get errSetId => 'معرّف القائمة في الملف غير صالح';

  @override
  String get errSetDuplicate => 'القائمة نفسها موجودة في ملف آخر';

  @override
  String get errSetAction => 'إجراء غير معروف';

  @override
  String get errSetName => 'يجب أن يتكون الاسم من 1 إلى 80 حرفًا';

  @override
  String get errSetFileTooLarge => 'حجم الملف أكبر من 2 ميغابايت';

  @override
  String get errSetFileUnreadable => 'تتعذّر قراءة الملف';

  @override
  String get errSetFileJson => 'الملف تالف أو ليس قائمة';

  @override
  String get setImportConfirmTitle => 'استبدال القوائم؟';

  @override
  String get setImportConfirmBody =>
      'هذه القوائم موجودة بالفعل على هذا الجهاز. ستحل الملفات محلها:';

  @override
  String get setImportReplace => 'استبدال';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return 'المضافة: $added. المحدّثة: $updated. المتخطاة: $skipped.';
  }

  @override
  String get setImportNone => 'لم يُعثر على ملفات قوائم';

  @override
  String setExportDone(int count) {
    return 'الملفات المحفوظة: $count';
  }

  @override
  String get setExportUnavailable => 'التصدير غير متاح على هذا الجهاز بعد';

  @override
  String setCopied(String name) {
    return 'نُسخت إلى قوائمك: $name';
  }

  @override
  String get routeSetBody => 'تمر مواقع هذه القائمة عبر هذا المسار.';

  @override
  String get yourRules => 'قواعدك';

  @override
  String get noRules => 'لا توجد قواعد خاصة بك بعد';

  @override
  String removeRule(String value) {
    return 'إزالة القاعدة $value';
  }

  @override
  String get kindSite => 'موقع';

  @override
  String get kindIp => 'IP';

  @override
  String get kindApp => 'تطبيق';

  @override
  String get activitySubtitle => 'أي تطبيق يذهب إلى أين، وعبر أي مسار، ولماذا';

  @override
  String get live => 'تحديث مباشر';

  @override
  String get filterAll => 'الكل';

  @override
  String get viewConnections => 'الاتصالات';

  @override
  String get viewApps => 'حسب التطبيق';

  @override
  String get pathDirect => 'مباشرة';

  @override
  String get pathMesh => 'بين الأجهزة';

  @override
  String pathVpn(String route) {
    return 'VPN · $route';
  }

  @override
  String get whyDefault =>
      'القاعدة الافتراضية: كل ما ليس في الاستثناءات يمر عبر VPN';

  @override
  String whyRule(String rule) {
    return 'القاعدة المطابقة: $rule';
  }

  @override
  String get inProgress => 'جارٍ';

  @override
  String get unknownApp => 'النظام';

  @override
  String get noConnections => 'لا توجد اتصالات بعد';

  @override
  String sendDirect(String dest) {
    return 'تمرير $dest مباشرة';
  }

  @override
  String sendVpn(String dest) {
    return 'تمرير $dest عبر VPN';
  }

  @override
  String get privacyNote => 'يبقى السجل على هذا الجهاز فقط، لمدة 24 ساعة.';

  @override
  String get devicesSubtitle => 'شبكتك الخاصة';

  @override
  String thisDevice(String name) {
    return 'هذا الكمبيوتر · $name';
  }

  @override
  String get allowRdp => 'السماح بالاتصال بهذا الكمبيوتر';

  @override
  String get allowRdpBody =>
      'عبر RDP، ومن أجهزتك فقط. يبقى المنفذ مغلقًا أمام الإنترنت والشبكة المحلية.';

  @override
  String get settingsLanguage => 'اللغة';

  @override
  String get languageSystem => 'مثل النظام';

  @override
  String get settingsAppearance => 'المظهر';

  @override
  String get themeModeLabel => 'السمة';

  @override
  String get themeSystem => 'مثل النظام';

  @override
  String get themeDark => 'داكن';

  @override
  String get themeLight => 'فاتح';

  @override
  String get paletteLabel => 'لوحة الألوان';

  @override
  String get killSwitch => 'مفتاح الإيقاف';

  @override
  String get killSwitchBody =>
      'إذا توقفت كل مسارات VPN، يبقى الإنترنت مغلقًا حتى يعود VPN. عند تعطيله — تمر حركة البيانات مباشرة في هذه الأثناء. تعمل الشبكة المحلية وRDP دائمًا';

  @override
  String version(String version) {
    return 'الإصدار $version';
  }

  @override
  String get welcomeTitle => 'مرحبًا';

  @override
  String get welcomeBody =>
      'تتبع اللغة إعدادات نظامك. يمكنك تغييرها في أي وقت.';

  @override
  String get next => 'التالي';

  @override
  String get back => 'السابق';

  @override
  String get enrollTitle => 'توصيل هذا الجهاز';

  @override
  String get enrollBody =>
      'أدخل عنوان خادم المرحّل ومفتاح اتصال. تجدهما في لوحة المرحّل أو في أي جهاز من أجهزتك عليه Nearspan: الأجهزة ← إضافة جهاز. والرابط الذي يتضمنهما يملأ الحقلين معًا.';

  @override
  String get enrollButton => 'توصيل الجهاز';

  @override
  String get doneTitle => 'كل شيء جاهز';

  @override
  String get doneBody => 'تمت إضافة الجهاز. تُضبط المسارات تلقائيًا.';

  @override
  String get startUsing => 'اتصال';

  @override
  String unitB(String n) {
    return '$n بايت';
  }

  @override
  String unitKB(String n) {
    return '$n كيلوبايت';
  }

  @override
  String unitMB(String n) {
    return '$n ميغابايت';
  }

  @override
  String unitGB(String n) {
    return '$n غيغابايت';
  }

  @override
  String devicesCount(int online, int total) {
    return '$online من $total متصل';
  }

  @override
  String get meshStopped => 'اتصل لرؤية أجهزتك';

  @override
  String get deviceOnline => 'متصل';

  @override
  String get deviceOffline => 'غير متصل';

  @override
  String get deviceThis => 'هذا الكمبيوتر';

  @override
  String pathDirectMs(int ms) {
    return 'مباشرة · $ms ملي ث';
  }

  @override
  String pathRelayMs(String relay, int ms) {
    return 'عبر خادم الترحيل $relay · $ms ملي ث';
  }

  @override
  String pathFailed(String error) {
    return 'لا اتصال: $error';
  }

  @override
  String get checkPath => 'فحص الاتصال';

  @override
  String get connectRdp => 'اتصال';

  @override
  String get rdpOn => 'مفعّل · المنفذ مفتوح لأجهزتك فقط';

  @override
  String rdpPeerSignIn(String user) {
    return 'سجّل الدخول باسم $user بكلمة مرور حساب Windows هذا (رمز PIN لن يعمل)';
  }

  @override
  String get rdpPeerSignInUnknown =>
      'سجّل الدخول بحساب Windows على ذلك الكمبيوتر وكلمة مروره (رمز PIN لن يعمل)';

  @override
  String get rdpPeerNotReady =>
      'هذا الكمبيوتر لا يقبل الاتصالات. افتح Nearspan عليه ← الأجهزة ← السماح بالاتصالات. اضغط «اتصال» مجددًا للمحاولة على أي حال.';

  @override
  String rdpPeerNoPassword(String user) {
    return 'الحساب $user بلا كلمة مرور: لن يسمح Windows بتسجيل الدخول به عن بُعد. عيّن كلمة مرور على ذلك الكمبيوتر.';
  }

  @override
  String get rdpNoPassword =>
      'حساب Windows الخاص بك بلا كلمة مرور: لا يمكنه تسجيل الدخول عن بُعد. عيّن كلمة مرور في إعدادات Windows.';

  @override
  String get rdpOff => 'معطّل · لا يمكن لأحد الاتصال بهذا الكمبيوتر';

  @override
  String rdpUnsupported(String edition) {
    return 'لا يقبل Windows $edition اتصالات RDP الواردة. لا يزال بإمكانك الاتصال من هذا الكمبيوتر بأجهزة أخرى.';
  }

  @override
  String get rdpBuiltinOpen =>
      'تسمح قواعد Windows المضمّنة باتصالات RDP من أي عنوان، لا من أجهزتك فقط.';

  @override
  String get rdpCloseBuiltin => 'السماح للشبكة الخاصة فقط';

  @override
  String get rdpSignInHint =>
      'سجّل الدخول بكلمة مرور حساب Windows: رمز PIN لا يعمل مع RDP.';

  @override
  String get enrollCodeLabel => 'مفتاح الاتصال';

  @override
  String get enrollServerLabel => 'عنوان الخادم';

  @override
  String get enrollServerRequired => 'أدخل عنوان الخادم';

  @override
  String get enrollKeyRequired => 'أدخل مفتاح الاتصال';

  @override
  String get errInvalidCode =>
      'مفتاح الاتصال خاطئ أو منتهي الصلاحية — اطلب مفتاحًا جديدًا';

  @override
  String errKeyNotOnServer(String server) {
    return 'لم يعمل مفتاح الاتصال على $server: فهو خاطئ أو منتهي الصلاحية أو صادر عن خادم آخر. تحقّق من العنوان والمفتاح، أو اطلب مفتاحًا جديدًا.';
  }

  @override
  String errServerUnreachable(String server) {
    return 'تعذّر الوصول إلى $server. تحقّق من العنوان ومن اتصال الإنترنت، ثم حاول مجددًا.';
  }

  @override
  String get errInvalidServer =>
      'هذا ليس عنوان خادم. أدخل اسم نطاق أو عنوان IP، مثل relay.example.com.';

  @override
  String get errInvalidLink =>
      'يحتوي الرابط على عنوان غير صالح. انسخ الرابط مجددًا، أو اكتب عنوان الخادم والمفتاح.';

  @override
  String get linkEnrolledTitle => 'هذا الجهاز مضاف بالفعل';

  @override
  String linkEnrolledBody(String server) {
    return 'إنه متصل بالمرحّل $server، لذا لم يُستخدم الرابط ولم يتغير شيء. لنقل هذا الجهاز إلى مرحّل آخر، اضغط أولًا «مغادرة المرحّل» في الإعدادات، ثم افتح الرابط مجددًا.';
  }

  @override
  String get linkUnreadable =>
      'لا يمكن استخدام هذا الرابط للاتصال. انسخ الرابط من لوحة المرحّل مجددًا، أو اكتب عنوان الخادم والمفتاح.';

  @override
  String get errRateLimited => 'محاولات كثيرة جدًا — انتظر 15 دقيقة';

  @override
  String get errInactive => 'الحساب غير نشط — تواصل مع المسؤول';

  @override
  String get errDeviceLimit =>
      'بلغت الحد الأقصى للأجهزة — ألغِ جهازًا قديمًا في اللوحة';

  @override
  String get errPanelUnavailable =>
      'تعذّر الوصول إلى الخادم — تحقّق من الإنترنت وحاول مجددًا';

  @override
  String get errRevoked =>
      'أُلغي هذا الجهاز. أدخل مفتاح اتصال جديدًا لتوصيله مجددًا.';

  @override
  String errGeneric(String error) {
    return 'لم ينجح ذلك: $error';
  }

  @override
  String get addDevice => 'إضافة جهاز';

  @override
  String get addDeviceTitle => 'مفتاح اتصال لجهاز جديد';

  @override
  String get addDeviceBody =>
      'ثبّت Nearspan على الجهاز الجديد وأدخل عنوان الخادم وهذا المفتاح، أو الصق الرابط هناك. يعمل المفتاح مرة واحدة وتنتهي صلاحيته بعد 10 دقائق.';

  @override
  String get copyServer => 'نسخ عنوان الخادم';

  @override
  String get copyKey => 'نسخ المفتاح';

  @override
  String get close => 'إغلاق';

  @override
  String get dialogUnsavedTitle => 'الإغلاق دون حفظ؟';

  @override
  String get dialogUnsavedBody => 'سيُفقد ما أدخلته في هذه النافذة.';

  @override
  String get dialogUnsavedKeep => 'متابعة التحرير';

  @override
  String get dialogUnsavedDiscard => 'إغلاق دون حفظ';

  @override
  String get refreshConfig => 'تحديث الإعدادات من الخادم';

  @override
  String get configUpdated => 'تم تحديث الإعدادات';

  @override
  String get configUnchanged => 'الإعدادات محدّثة بالفعل';

  @override
  String get enterNewCode => 'إدخال مفتاح اتصال جديد';

  @override
  String deviceIdentity(String id, String server) {
    return 'الجهاز $id · $server';
  }

  @override
  String get stateRetrying => 'لا اتصال';

  @override
  String stateRetryingSub(int seconds) {
    return 'إعادة المحاولة بعد $seconds ث';
  }

  @override
  String get autoConnect => 'الاتصال تلقائيًا';

  @override
  String get autoConnectBody =>
      'يتصل Nearspan من تلقاء نفسه عند تشغيل الكمبيوتر وبعد الأعطال';

  @override
  String get launchAtLogin =>
      'التشغيل في علبة النظام عند تسجيل الدخول إلى Windows';

  @override
  String get launchAtLoginBody =>
      'تُظهر الأيقونة بجوار الساعة حالة VPN: نقطة — يعمل، قوس — جارٍ الاتصال، علامة × — الإنترنت محجوب، حلقة — متوقف';

  @override
  String get customRoutesTitle => 'مساراتك الخاصة';

  @override
  String get customRoutesBody =>
      'إذا تعذّر الوصول إلى مساراتنا (مثلًا مع القوائم البيضاء)، ينتقل Nearspan إلى مساراتك. الصق رابط VLESS أو Hysteria أو Trojan أو VMess أو TUIC أو SS، أو مفتاح Amnezia (vpn://)، أو ملف إعدادات WireGuard/AmneziaWG، أو ملف إعدادات sing-box أو Hiddify أو Xray أو Clash، أو رابط اشتراك. يُضاف البروكسي الذي اشتريته (SOCKS5 أو HTTP أو HTTPS) بزر «إضافة بروكسي»؛ ويمكن أيضًا لصق رابط socks5:// أو http:// أو سطر مثل host:port:login:password هنا.';

  @override
  String get customRoutesHint => 'vless://… أو https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return 'المسارات المضافة: $count';
  }

  @override
  String get customRoutesEmpty => 'لا مسارات خاصة بك — تُستخدم مساراتنا فقط';

  @override
  String get routeCustomBadge => 'خاص بك';

  @override
  String get subscriptionsTitle => 'الاشتراكات';

  @override
  String subscriptionInfo(int count, String time) {
    return 'المسارات: $count · آخر تحديث $time';
  }

  @override
  String subscriptionError(String error) {
    return 'تعذّر التحديث: $error';
  }

  @override
  String get refreshSubscriptions => 'تحديث';

  @override
  String get remove => 'إزالة';

  @override
  String detectedMany(int count) {
    return 'تم التعرّف على: $count';
  }

  @override
  String detectedSkipped(int count) {
    return 'لم يُتعرّف على: $count';
  }

  @override
  String rulesAdded(int count, String action) {
    return 'تم: $count ← $action';
  }

  @override
  String get smartFieldBulkHint =>
      'يمكنك لصق قائمة كاملة — مفصولة بفواصل أو مسافات أو أسطر جديدة';

  @override
  String get rdpSetup => 'إعداد الوصول عن بُعد';

  @override
  String get rdpSetupBody =>
      'بنقرة واحدة: يفعّل سطح المكتب البعيد وNLA، ويشغّل الخدمة، ويفتح جدار الحماية لأجهزتك فقط، ويسمح لحسابك بتسجيل الدخول.';

  @override
  String get rdpRepair => 'إصلاح';

  @override
  String get rdpTurnOff => 'إيقاف الوصول';

  @override
  String get rdpDone => 'تم — يمكن لأجهزتك الآن الاتصال بهذا الكمبيوتر';

  @override
  String get rdpCheckEnabled => 'سطح المكتب البعيد مفعّل';

  @override
  String get rdpCheckNla => 'مصادقة مستوى الشبكة (NLA)';

  @override
  String get rdpCheckService => 'خدمة سطح المكتب البعيد تعمل';

  @override
  String get rdpCheckFirewall => 'جدار الحماية: RDP من أجهزتك فقط';

  @override
  String get rdpCheckPing => 'جدار الحماية: اختبار الاتصال (ping) من أجهزتك';

  @override
  String rdpCheckUser(String user) {
    return 'يُسمح للحساب $user بتسجيل الدخول';
  }

  @override
  String get rdpCheckListening => 'المنفذ 3389 يقبل الاتصالات';

  @override
  String get errNeedsAdmin =>
      'تلزم صلاحيات المسؤول. أعد تثبيت Nearspan وستتولى خدمته الإعداد.';

  @override
  String get meshAlways => 'الشبكة الخاصة تعمل دائمًا';

  @override
  String get meshAlwaysBody =>
      'يمكن لأجهزتك الوصول إلى هذا الكمبيوتر عبر RDP حتى مع إيقاف VPN';

  @override
  String get stateOffMeshSub => 'VPN متوقف · الشبكة الخاصة تعمل، وRDP متاح';

  @override
  String stateRetryingMeshSub(int seconds) {
    return 'إعادة المحاولة بعد $seconds ث · RDP متاح';
  }

  @override
  String get settingsConnection => 'الاتصال';

  @override
  String get settingsDevice => 'هذا الجهاز';

  @override
  String get meshNeedsLogin =>
      'الشبكة الخاصة لم تسجّل الدخول: يحتاج هذا الكمبيوتر إلى مفتاح اتصال جديد.';

  @override
  String get backToApp => 'العودة إلى التطبيق';

  @override
  String get errVpnPermission =>
      'يحتاج Android إلى إذن VPN للاتصال. اضغط «اتصال» مجددًا واسمح به.';

  @override
  String rdpPhoneTitle(String name) {
    return 'الاتصال بـ $name';
  }

  @override
  String get rdpPhoneSteps =>
      'سيُنسخ العنوان. في Windows App اضغط «+» ← «إضافة كمبيوتر»، والصقه، وسجّل الدخول بكلمة مرور حساب Windows (رمز PIN لن يعمل). مرة واحدة فقط: يبقى الكمبيوتر بعدها في القائمة.';

  @override
  String get rdpPhoneOpen => 'نسخ العنوان وفتح Windows App';

  @override
  String get diagnostics => 'التشخيص';

  @override
  String get diagnosticsBody =>
      'سجل النواة لاستكشاف الأخطاء. يتضمن العناوين والمسارات، لكن دون كلمات مرور أو مفاتيح.';

  @override
  String get showLog => 'عرض السجل';

  @override
  String get copyLog => 'نسخ السجل';

  @override
  String get copied => 'تم النسخ';

  @override
  String get agentsTitle => 'وكلاء الذكاء الاصطناعي';

  @override
  String get agentsBody =>
      'يمكن لـ Claude Desktop وClaude Code وعملاء MCP الآخرين الاطلاع على VPN في هذا الكمبيوتر: حالته ومساراته وسجل اتصالاته وأجهزته واستثناءاته. ولا يمكنهم عبر هذا الخادم أبدًا تشغيل VPN أو إيقافه أو رؤية أسرار المسارات. لكن الوكيل الذي يشغّل برامج على هذا الكمبيوتر (مثل Claude Code) يمكنه الوصول إلى النواة متجاوزًا الخادم: لا توصل إلا الوكلاء الذين تثق بهم.';

  @override
  String get agentsAllowChanges => 'السماح للوكلاء بتغيير الإعدادات';

  @override
  String get agentsAllowChangesBody =>
      'تثبيت مسار، وإضافة الاستثناءات وإزالتها، وتشغيل قوائم القواعد وإيقافها. عند التعطيل: يكتفي الوكلاء بالاطلاع.';

  @override
  String get agentsDesktopHint =>
      'في Claude Desktop: افتح Settings → Developer → Edit Config، وأضف هذا، ثم أعد تشغيل Claude Desktop.';

  @override
  String get agentsCodeHint => 'في Claude Code: شغّل هذا في PowerShell.';

  @override
  String get agentsCopy => 'نسخ';

  @override
  String stateBlockingSub(int seconds) {
    return 'الإنترنت محجوب حتى يعود VPN · إعادة المحاولة بعد $seconds ث';
  }

  @override
  String get stateHeldSub =>
      'الإنترنت محجوب بمفتاح الإيقاف · اضغط «قطع الاتصال» لفتحه';

  @override
  String killSwitchFailed(String error) {
    return 'تعذّر تشغيل مفتاح الإيقاف: $error';
  }

  @override
  String get trayOpen => 'فتح Nearspan';

  @override
  String get trayQuit => 'إنهاء التطبيق (يستمر VPN في العمل)';

  @override
  String stateFailOpenSub(int seconds) {
    return 'تمر حركة البيانات مباشرة (مفتاح الإيقاف معطّل) · الفحص التالي بعد $seconds ث';
  }

  @override
  String get updatesTitle => 'التحديثات';

  @override
  String get updateChecking => 'جارٍ البحث عن تحديثات…';

  @override
  String updateDownloading(String version, int percent) {
    return 'جارٍ تنزيل الإصدار $version · $percent%';
  }

  @override
  String updateReady(String version) {
    return 'الإصدار $version جاهز';
  }

  @override
  String updateInstalling(String version) {
    return 'جارٍ تثبيت $version: سيُعاد تشغيل التطبيق';
  }

  @override
  String updateFailed(String error) {
    return 'تعذّر التحديث: $error';
  }

  @override
  String get updateUpToDate => 'لديك أحدث إصدار';

  @override
  String get updateDevBuild => 'نسخة تطوير: التحديثات معطّلة';

  @override
  String get updateCheck => 'البحث الآن';

  @override
  String get updateInstall => 'تثبيت';

  @override
  String updateInstallVersion(String version) {
    return 'تثبيت التحديث $version';
  }

  @override
  String get updateBeta => 'الإصدارات التجريبية';

  @override
  String get updateBetaBody => 'احصل على الإصدارات الجديدة مبكرًا، قبل الجميع';

  @override
  String get shareStats => 'إرسال إحصاءات الاستخدام';

  @override
  String get shareStatsBody =>
      'الإصدار والنظام ومرات التشغيل ومدة الجلسات. من دون ملفات أو أسماء أو عناوين.';

  @override
  String get serverReports => 'إبلاغ الخادم بحالة الاتصال';

  @override
  String get serverReportsBody =>
      'كل 15 دقيقة يُبلغ الجهاز خادم Relay بالمسارات التي تستجيب وبسرعتها. لا تُرسَل عناوين المواقع ولا حجم حركة البيانات ولا عناوين مساراتك الخاصة.';

  @override
  String get consentTitle => 'المساعدة في تحسين Nearspan؟';

  @override
  String get consentBody =>
      'يمكن لـ Nearspan إرسال إحصاءات مجهولة الهوية إلى الاستوديو: الإصدار والنظام ومرات التشغيل ومدة الجلسات. لا تُرسَل الملفات والأسماء والعناوين أبدًا. يمكن تغيير ذلك من الإعدادات.';

  @override
  String get consentUpdates =>
      'يعمل التحقق من التحديثات بشكل منفصل ويرسل الإصدار والنظام ورقم تثبيت عشوائيًا.';

  @override
  String get consentYes => 'إرسال الإحصاءات';

  @override
  String get consentNo => 'عدم الإرسال';

  @override
  String get settingsPrivacy => 'الخصوصية';

  @override
  String get errInstallPermission =>
      'اسمح لـ Nearspan بتثبيت التطبيقات (الشاشة مفتوحة)، ثم اضغط «تثبيت» مجددًا';

  @override
  String get save => 'حفظ';

  @override
  String get routesDragHint => 'اسحب الرقم لتغيير الأولوية';

  @override
  String routesDownGroup(int count) {
    return 'لا تستجيب ($count): تعود إلى مكانها عندما تستجيب';
  }

  @override
  String routesShowAll(int count) {
    return 'عرض كل المسارات ($count)';
  }

  @override
  String get routesShowFewer => 'عرض أقل';

  @override
  String get networkTitle => 'الشبكة الخاصة';

  @override
  String get networkBody =>
      'ترى الأجهزة في شبكة واحدة بعضها بعضًا: يعمل RDP دون إعادة توجيه المنافذ، حتى مع إيقاف VPN.';

  @override
  String get networkRelay => 'Nearspan Relay';

  @override
  String get networkHeadscale => 'Headscale خاص بك';

  @override
  String get networkTailscale => 'Tailscale';

  @override
  String get networkNone => 'بلا شبكة خاصة';

  @override
  String get networkRelayBody =>
      'شبكة المرحّل الخاص بك: تضم كل جهاز أُضيف بمفتاح اتصال، مع المجلدات من اللوحة.';

  @override
  String get networkHeadscaleBody =>
      'خادم Headscale الخاص بك: أدخل عنوانه ومفتاحًا (preauth key) لهذا الجهاز.';

  @override
  String get networkTailscaleBody =>
      'Tailscale الرسمي: بعد «انضمام»، سجّل الدخول إلى حسابك في المتصفح.';

  @override
  String get networkNoneBody =>
      'VPN فقط: لن تتمكن الأجهزة الأخرى من الوصول إلى هذا الجهاز عبر RDP.';

  @override
  String get headscaleUrl => 'عنوان Headscale';

  @override
  String get headscaleKey => 'مفتاح الجهاز (preauth key)';

  @override
  String get headscaleKeyHint =>
      'على الخادم: headscale preauthkeys create --user <name>';

  @override
  String get networkJoin => 'انضمام';

  @override
  String get networkJoined => 'تم الانضمام';

  @override
  String get tailscaleSignIn => 'تسجيل الدخول إلى Tailscale';

  @override
  String get tailscaleSignInBody =>
      'سجّل الدخول في المتصفح وسينضم الجهاز إلى الشبكة';

  @override
  String networkOnline(String name) {
    return 'الشبكة $name تعمل';
  }

  @override
  String get networkUnnamed => 'الشبكة الخاصة تعمل';

  @override
  String get networkConnecting => 'جارٍ الانضمام إلى الشبكة…';

  @override
  String get meshNeedsSignIn => 'تطلب الشبكة تسجيل الدخول أو مفتاحًا جديدًا.';

  @override
  String get devicesSearch => 'البحث بالاسم أو العنوان';

  @override
  String get foldersRelay => 'مجلدات المرحّل';

  @override
  String get foldersLocal => 'مجلداتي';

  @override
  String get folderNew => 'مجلد جديد';

  @override
  String get folderName => 'اسم المجلد';

  @override
  String get folderRename => 'إعادة تسمية';

  @override
  String get folderDelete => 'حذف المجلد';

  @override
  String get folderNone => 'بلا مجلد';

  @override
  String get moveToFolder => 'نقل إلى مجلد';

  @override
  String get relayNotConnected =>
      'Nearspan Relay غير متصل: يستخدم VPN خوادمك الخاصة.';

  @override
  String get relayConnect => 'الاتصال بمرحّل';

  @override
  String get chooseTitle => 'كيف تتصل؟';

  @override
  String get chooseBody => 'ابدأ بأي منها، وأضف البقية لاحقًا من الإعدادات.';

  @override
  String get chooseRelay => 'خادم Nearspan Relay';

  @override
  String get chooseRelayBody =>
      'VPN والاستثناءات والشبكة الخاصة من اللوحة، بعنوان الخادم ومفتاح اتصال لمرة واحدة';

  @override
  String get chooseServer => 'خادم خاص بك';

  @override
  String get chooseServerBody =>
      'رابط أو مفتاح: VLESS، Hysteria، Trojan، VMess، TUIC، WireGuard، AmneziaWG';

  @override
  String get chooseNetwork => 'شبكة خاصة فقط';

  @override
  String get chooseNetworkBody =>
      'Headscale خاص بك أو Tailscale: RDP بين الأجهزة دون VPN';

  @override
  String get serverTitle => 'إضافة خادم';

  @override
  String get serverBody =>
      'الصق رابطًا (vless://، hy2://، trojan://، vmess://، tuic://، ss://…)، أو مفتاح Amnezia (vpn://)، أو ملف إعدادات WireGuard أو AmneziaWG، أو ملف إعدادات sing-box أو Hiddify أو Xray أو Clash، أو رابط اشتراك.';

  @override
  String get serverField => 'رابط أو مفتاح أو ملف إعدادات';

  @override
  String get serverAdd => 'إضافة';

  @override
  String get serverNothingFound => 'لا يوجد في هذا النص خادم يمكنني استخدامه.';

  @override
  String get errNoRoutes =>
      'أضف خادمًا أولًا: مرحّلًا بمفتاح اتصال، أو رابطك الخاص.';

  @override
  String get noRoutesHint =>
      'لتشغيل VPN، أضف خادمًا: رابطك الخاص أو مرحّلًا بمفتاح اتصال.';

  @override
  String get addServer => 'إضافة خادم';

  @override
  String get routesEmpty =>
      'لا توجد مسارات بعد. أضف خادمك الخاص أو صِل Nearspan Relay بمفتاح اتصال.';

  @override
  String get leaveRelay => 'مغادرة المرحّل';

  @override
  String get leaveRelayTitle => 'مغادرة Nearspan Relay؟';

  @override
  String get leaveRelayBody =>
      'ستُزال مسارات المرحّل وقوائم قواعده وشبكته الخاصة من هذا الجهاز. تبقى خوادمك وشبكتك الخاصة. ويعيده مفتاح اتصال جديد.';

  @override
  String get workWithoutRelay => 'المتابعة دون المرحّل';

  @override
  String get networkTurnOff => 'إيقاف الشبكة الخاصة';

  @override
  String get networkIsOff => 'الشبكة الخاصة متوقفة';

  @override
  String get signInPage => 'فتح صفحة تسجيل الدخول';

  @override
  String get errRoutesUnrecognized =>
      'لم يُعثر على مسارات. يصلح ما يلي: الروابط (vless://، vmess://، trojan://، hy2://، ss://، tuic://…)، وملف إعدادات sing-box أو Hiddify أو Xray أو Clash، وملف إعدادات WireGuard أو AmneziaWG، ورابط اشتراك، وبروكسي: socks5:// أو http:// أو https:// أو سطر مثل host:port:login:password.';

  @override
  String errRouteInvalid(String detail) {
    return 'تم التعرّف على المسار لكن لا يمكن استخدامه: $detail';
  }

  @override
  String get errRoutesLimit =>
      'يمكنك امتلاك 32 مسارًا خاصًا كحد أقصى. أزل بعضها وحاول مجددًا.';

  @override
  String get share => 'مشاركة';

  @override
  String get shareRouteTitle => 'مشاركة المسار';

  @override
  String get shareSubscriptionTitle => 'مشاركة الاشتراك';

  @override
  String get shareSecretWarning =>
      'يحتوي الرابط على مفتاح الخادم. يمكن لأي شخص يحصل عليه استخدام الخادم على حسابك. لا ترسله إلا لمن تثق بهم.';

  @override
  String get shareQrHint =>
      'امسح الرمز بتطبيق على جهاز آخر، أو انسخ الرابط والصقه هناك.';

  @override
  String get shareQrTooLong =>
      'الرابط أطول من أن يتسع له رمز QR — انسخه بدلًا من ذلك.';

  @override
  String get shareQrLabel => 'رمز QR يحتوي على الرابط';

  @override
  String get shareCopy => 'نسخ الرابط';

  @override
  String get routeBroken => 'غير صالح';

  @override
  String get routeServicesBadge => 'للخدمات المختارة فقط';

  @override
  String get routeViaVpn => 'عبر VPN';

  @override
  String get routeDirectly => 'مباشرة';

  @override
  String get routeUse => 'الغرض من المسار';

  @override
  String get routeServicesOnly => 'للخدمات المختارة فقط';

  @override
  String get routeServicesOnlyBody =>
      'لا يشارك المسار في التبديل التلقائي: لا ينقل إلا ما ترسله إليه. وبذلك لن ينقل البروكسي المدفوع كل حركة بياناتك.';

  @override
  String get routeThroughVpn => 'الاتصال به عبر VPN';

  @override
  String get routeThroughVpnBody =>
      'يمر الاتصال بالبروكسي داخل VPN: لا يرى مزوّد الخدمة البروكسي ولا كلمة مروره ولا يستطيع حظره. عطّل هذا إذا كان البروكسي لا يقبل إلا عنوان منزلك.';

  @override
  String get routeThroughVpnLocal =>
      'البروكسي على هذا الجهاز أو في الشبكة المحلية: الاتصال به مباشر دائمًا.';

  @override
  String get exitCheck => 'فحص نقطة الخروج';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'ترى المواقع العنوان $ip ($country)، والاستجابة خلال $ms ملي ث';
  }

  @override
  String get exitVpnOff => 'شغّل VPN لفحص نقطة الخروج.';

  @override
  String get exitFailed =>
      'المسار لا يستجيب. تحقّق من العنوان واسم المستخدم وكلمة المرور.';

  @override
  String get proxyAddedForServices =>
      'أُضيف البروكسي كنقطة خروج للخدمات المختارة. اضغط أيقونة الإعدادات بجواره لاختيار الخدمات.';

  @override
  String get errLastRoute =>
      'هذا هو المسار الوحيد للاتصال: لا يمكن تخصيصه للخدمات المختارة فقط.';

  @override
  String get errBusy => 'انتظر: الإجراء السابق لم ينتهِ بعد.';

  @override
  String get ruleRouteAuto => 'مسار VPN (تلقائي)';

  @override
  String get ruleRouteLabel => 'عبر أي مسار';

  @override
  String ruleVia(String route) {
    return 'عبر $route';
  }

  @override
  String get tourWelcomeTitle => 'مرحبًا بك في Nearspan';

  @override
  String get tourWelcomeBody =>
      'يجمع Nearspan أجهزة الكمبيوتر والهواتف لديك في شبكة خاصة واحدة، ويمرّر اتصالك بالإنترنت عبر خادمك الخاص. دقيقتان وستعرف مكان كل شيء.';

  @override
  String get tourStart => 'ابدأ';

  @override
  String get tourSkip => 'تخطٍّ';

  @override
  String get tourDone => 'تم';

  @override
  String get tourConnectTitle => 'الاتصال';

  @override
  String get tourConnectBody =>
      'زر واحد يشغّل الحماية ويوقفها. الحلقة حوله والسطر أسفله يوضحان ما يحدث.';

  @override
  String get tourSettingsTitle => 'الإعدادات';

  @override
  String get tourSettingsBody => 'كل ما تغيّره نادرًا.';

  @override
  String get tourConnectPoints =>
      'حلقة خضراء: محمي، وحركة البيانات تمر عبر المسار الأساسي\nصفراء: المسار الأساسي لا يستجيب، ويعمل مسار احتياطي\nزرقاء مع قوس متحرك: جارٍ الاتصال';

  @override
  String get tourRoutesBody =>
      'تؤدي عدة مسارات إلى خادمك. يفحصها Nearspan وينتقل بنفسه إلى التالي عندما يتوقف الحالي عن الاستجابة.';

  @override
  String get tourRoutesPoints =>
      'اضغط مسارًا للتبديل إليه؛ و«العودة إلى التلقائي» في قائمته\nاسحب رقمًا لتغيير الترتيب\nأضف البروكسيات والاشتراكات الخاصة بك من الإعدادات';

  @override
  String get tourDevicesBody =>
      'أجهزة الكمبيوتر والهواتف لديك في شبكة خاصة واحدة، أينما كانت.';

  @override
  String get tourDevicesPoints =>
      'لكل جهاز عنوانه ومساره: مباشرة أو عبر الخادم\nسطح المكتب البعيد في Windows بنقرة واحدة\nمجلدات وبحث عند كثرة الأجهزة';

  @override
  String get tourExceptionsBody =>
      'هنا تقرر ما يتجاوز VPN. كل ما عداه محمي تلقائيًا.';

  @override
  String get tourExceptionsPoints =>
      'الصق موقعًا أو IP أو تطبيقًا: يُكتشف النوع تلقائيًا\nثلاثة إجراءات: مباشرة، أو عبر VPN، أو حظر\nقوائم القواعد، الخاصة بك وتلك التي من الخادم، يُشغَّل كلٌّ منها بمفتاح واحد';

  @override
  String get tourActivityBody =>
      'أي تطبيق يذهب إلى أين، وعبر أي مسار، ولماذا. تُحفظ السجلات 24 ساعة وعلى هذا الجهاز فقط.';

  @override
  String get tourSettingsPoints =>
      'اللغة والسمة ولوحة الألوان\nمساراتك الخاصة من رابط أو اشتراك، ومشاركتها برمز QR\nالتحديثات، والشبكة الخاصة، وهذه الجولة مجددًا';

  @override
  String get tourDoneTitle => 'جاهز للانطلاق';

  @override
  String get tourDoneBody => 'اضغط الزر في الشاشة الرئيسية لتشغيل VPN.';

  @override
  String get tourDoneBodyNoRoutes => 'لتشغيل VPN، أضف خادمًا من الإعدادات.';

  @override
  String get tourDoneAndroid => 'سيطلب Android مرة واحدة إذنًا لإعداد VPN.';

  @override
  String get tourAgainTitle => 'التعريف بالتطبيق';

  @override
  String get tourAgainBody =>
      'جولة في كل الأقسام: الاتصال، والمسارات، والأجهزة، والاستثناءات، وسجل النشاط، والإعدادات. تستغرق دقيقتين.';

  @override
  String get tourAgain => 'عرض التعريف مجددًا';

  @override
  String get aboutTitle => 'حول';

  @override
  String get aboutFree =>
      'برنامج حر: يمكنك دراسته وتعديله ومشاركته وفق رخصة GNU GPL، الإصدار 3 أو أحدث. يُقدَّم دون أي ضمان.';

  @override
  String get aboutSite => 'موقع المنتج';

  @override
  String get aboutWhatsNew => 'ما الجديد';

  @override
  String get aboutSource => 'الشيفرة المصدرية';

  @override
  String get aboutLicence => 'الترخيص';

  @override
  String get licenceCopy => 'نسخ النص';

  @override
  String get aboutLicences => 'تراخيص الجهات الخارجية';

  @override
  String get aboutCopy => 'نسخ التفاصيل';

  @override
  String get licencesCore => 'نواة الشبكة';

  @override
  String get licencesApp => 'التطبيق';

  @override
  String get licencesVendored => 'نسخة مرفقة مع Nearspan، مع تعديلاتنا';

  @override
  String get proxyAdd => 'إضافة بروكسي';

  @override
  String get proxyEdit => 'تعديل البروكسي';

  @override
  String get proxyType => 'النوع';

  @override
  String get proxyAddress => 'العنوان';

  @override
  String get proxyAddressHint =>
      'يمكنك لصق سطر البائع كاملًا أو رابطًا هنا: تُملأ الحقول الأخرى تلقائيًا.';

  @override
  String get proxyPort => 'المنفذ';

  @override
  String get proxyLogin => 'اسم المستخدم';

  @override
  String get proxyPassword => 'كلمة المرور';

  @override
  String get proxyPasswordKeep =>
      'اتركه فارغًا للإبقاء على كلمة المرور الحالية.';

  @override
  String get proxyPasswordShow => 'إظهار كلمة المرور';

  @override
  String get proxyPasswordHide => 'إخفاء كلمة المرور';

  @override
  String get proxyName => 'الاسم (اختياري)';

  @override
  String get proxyUseAll => 'لكل حركة البيانات';

  @override
  String get proxyUseAllBody =>
      'يتصل الجهاز بالإنترنت عبر هذا البروكسي، كما عبر أي مسار، وينتقل إلى مسار آخر إذا توقف البروكسي عن الاستجابة.';

  @override
  String get proxyUseServices => 'للخدمات المختارة فقط';

  @override
  String get proxyUseServicesBody =>
      'لا ينقل البروكسي إلا ما ترسله إليه: القواعد وخدمات Google.';

  @override
  String get proxyPlainHint =>
      'يُرسَل اسم المستخدم وكلمة المرور إلى هذا البروكسي دون تشفير. بروكسي HTTPS يحميهما.';

  @override
  String get proxyAddressRequired => 'أدخل عنوان البروكسي.';

  @override
  String get proxyPortInvalid => 'المنفذ رقم من 1 إلى 65535.';

  @override
  String get proxyLoginRequired =>
      'كلمة المرور تحتاج إلى اسم مستخدم: أدخل اسم المستخدم.';

  @override
  String get proxyUseForAll => 'استخدامه لكل حركة البيانات';

  @override
  String get proxyAddressInvalid =>
      'العنوان هو اسم خادم أو عنوان IP، دون منفذ أو مسافات أو http://. يُكتب المنفذ في الحقل المجاور.';

  @override
  String get proxyPasswordAgain =>
      'تغيّر النوع أو العنوان أو المنفذ: أدخل كلمة المرور مجددًا. لا تُرسَل كلمة المرور المحفوظة إلا إلى الخادم الذي أُدخلت له.';

  @override
  String get proxyLoginColon =>
      'لا يمكن أن يحتوي اسم مستخدم بروكسي HTTP أو HTTPS على نقطتين (:). إذا أعطاك البائع اسمًا كهذا وكان البروكسي يدعم SOCKS5، فاختر SOCKS5.';

  @override
  String proxyCredentialsTooLong(int max) {
    return 'اسم المستخدم أو كلمة المرور طويل جدًا: يمكن أن يشغل كل منهما $max بايت كحد أقصى (الحرف اللاتيني بايت واحد، ومعظم الحروف الأخرى بايتان أو أكثر).';
  }

  @override
  String get proxyAlreadyAdded => 'هذا البروكسي موجود في القائمة بالفعل.';

  @override
  String get proxyUsedForAll => 'يُستخدم البروكسي الآن لكل حركة البيانات.';

  @override
  String get proxiesUsedForAll =>
      'تُستخدم هذه البروكسيات الآن لكل حركة البيانات.';

  @override
  String get routeTcpOnlyBadge => 'TCP فقط';

  @override
  String get routeTcpOnlyBody =>
      'ينقل هذا المسار TCP فقط: أثناء استخدامه، تتلقى التطبيقات رفضًا فوريًا لـ UDP (QUIC، المكالمات) فتنتقل إلى TCP.';

  @override
  String get routeTcpOnlySocks =>
      'إذا كان خادم البروكسي يدعم UDP، فاضغط «فحص نقطة الخروج»: سيسأله Nearspan مجددًا.';

  @override
  String get errNotProxy =>
      'لا يمكن تعديل هذا المسار كبروكسي. أزله وأضفه مجددًا.';

  @override
  String get feedbackTitle => 'الملاحظات';

  @override
  String get feedbackMessage => 'ما الذي حدث أو ما الذي يمكن تحسينه';

  @override
  String get feedbackEmail => 'عنوان للرد، اختياري';

  @override
  String get feedbackScreenshot => 'إرفاق لقطة شاشة';

  @override
  String get feedbackLog => 'إرفاق سجل التشغيل';

  @override
  String get feedbackMeta =>
      'تُرسَل مع الرسالة معلومات الإصدار والنظام واللغة واسم الشاشة.';

  @override
  String get feedbackSend => 'إرسال';

  @override
  String feedbackSent(String id) {
    return 'تم إرسال الرسالة. الرقم المرجعي: $id.';
  }

  @override
  String get feedbackFailed =>
      'تعذّر الإرسال. تم حفظ النص، يُرجى المحاولة مرة أخرى.';

  @override
  String get feedbackLogCleaned =>
      'تُزال من السجل أولًا أسماء الكمبيوتر والمستخدم والعناوين ومجلد المستخدم.';

  @override
  String get feedbackEmailInvalid => 'لا يبدو هذا عنوان بريد إلكتروني';

  @override
  String feedbackFallback(String email) {
    return 'يمكنك أيضًا الكتابة إلى الاستوديو على $email.';
  }

  @override
  String get notifyAskTitle => 'إشعار أثناء تشغيل VPN';

  @override
  String get notifyAskBody =>
      'أثناء حماية Nearspan للاتصال، يعرض Android إشعاره: يخبرك بأن VPN يعمل ويفتح التطبيق. دون الإذن يعمل كل شيء كما هو، لكن بلا إشعار. يسأل Nearspan عن هذا مرة واحدة.';

  @override
  String get notifyAskContinue => 'متابعة';

  @override
  String get notifyAskSkip => 'بلا إشعار';

  @override
  String get clipboardOfferTitle => 'الإضافة من الحافظة؟';

  @override
  String clipboardOfferRoutes(String host) {
    return 'تحتوي الحافظة على رابط للخادم $host.';
  }

  @override
  String clipboardOfferSubscription(String host) {
    return 'تحتوي الحافظة على اشتراك من $host.';
  }

  @override
  String clipboardOfferEnroll(String host) {
    return 'تحتوي الحافظة على رابط للاتصال بالمرحّل $host.';
  }

  @override
  String get clipboardOfferDismiss => 'ليس الآن';

  @override
  String get clipboardOfferOpen => 'فتح';

  @override
  String get scanQr => 'مسح رمز QR';

  @override
  String get scanQrHint => 'وجّه الكاميرا نحو رمز QR';

  @override
  String get scanQrDenied =>
      'يحتاج Nearspan إلى الكاميرا لقراءة الرمز. اسمح بها في إعدادات النظام.';

  @override
  String get scanNotALink =>
      'لا يحتوي هذا الرمز على رابط خادم أو اشتراك أو رابط مرحّل.';

  @override
  String get scanAlreadyAdded => 'هذا مضاف بالفعل.';

  @override
  String get speedTest => 'اختبار سرعة المسارات';

  @override
  String get speedSortBySpeed => 'الأسرع أولًا';

  @override
  String get speedSortByOrder => 'حسب الأولوية';

  @override
  String speedUseFastest(String route) {
    return 'استخدام الأسرع: $route';
  }

  @override
  String speedPinned(String route) {
    return 'تم تثبيت $route';
  }

  @override
  String get speedNoAnswer => 'لا استجابة';

  @override
  String get speedNeedsVpn => 'يُقاس مع تشغيل VPN';

  @override
  String speedFailed(String error) {
    return 'تعذّر اختبار المسارات: $error';
  }

  @override
  String subscriptionUsedOf(String used, String total) {
    return 'المستخدم $used من $total';
  }

  @override
  String subscriptionUsed(String used) {
    return 'المستخدم $used';
  }

  @override
  String subscriptionExpires(String date) {
    return 'تنتهي في $date';
  }

  @override
  String subscriptionExpired(String date) {
    return 'انتهت في $date';
  }

  @override
  String get modeTitle => 'الوضع لهذه الجلسة';

  @override
  String modeShown(String mode) {
    return 'الوضع: $mode';
  }

  @override
  String get modeRules => 'حسب القواعد';

  @override
  String get modeRulesBody => 'تحدد الاستثناءات وقوائم القواعد ما يمر عبر VPN.';

  @override
  String get modeGlobal => 'الكل عبر VPN';

  @override
  String get modeGlobalBody =>
      'تنتظر الاستثناءات وقوائم القواعد حتى إيقاف VPN. تعمل الشبكة المحلية والشبكة الخاصة كما من قبل.';

  @override
  String get modeDirect => 'الكل مباشرة';

  @override
  String get modeDirectBody =>
      'تمر كل حركة البيانات مباشرة باستثناء الشبكة الخاصة: تبقى أجهزتك قابلة للوصول.';

  @override
  String stateTrustedSub(String network) {
    return 'شبكة موثوقة: $network · VPN متوقف مؤقتًا ويعود تلقائيًا على شبكة أخرى';
  }

  @override
  String get trustedTitle => 'شبكات Wi-Fi الموثوقة';

  @override
  String get trustedBody =>
      'على هذه الشبكات يتوقف VPN مؤقتًا من تلقاء نفسه، ومعه مفتاح الإيقاف: تمر حركة البيانات دون حماية، كما لو لم يكن Nearspan موجودًا. لا تُضف إلا الشبكات التي تتحكم بها. لا تُعدّ موثوقة إلا الشبكة المحمية بكلمة مرور، وليس أبدًا شبكة مفتوحة بالاسم نفسه، لكن يمكن لأي شخص يعرف كلمة المرور إنشاء نسخة منها. على الشبكات الأخرى يعود VPN تلقائيًا. ضغطة الزر تبقى سارية حتى تتغير الشبكة.';

  @override
  String get trustedHint => 'اسم الشبكة، مثل Home';

  @override
  String trustedHere(String network) {
    return '$network · أنت هنا';
  }

  @override
  String trustedAddCurrent(String network) {
    return 'إضافة الشبكة الحالية: $network';
  }

  @override
  String get trustedLocationTitle => 'إذن الموقع';

  @override
  String get trustedLocationBody =>
      'لا يكشف Android اسم شبكة Wi-Fi إلا للتطبيقات التي لديها إذن الموقع. يقرأ Nearspan اسم الشبكة فقط ليتعرّف على الشبكة الموثوقة، ولا يعرف مكانك. ولكي يعمل هذا والتطبيق مغلق أيضًا، اختر «السماح طوال الوقت».';

  @override
  String get trustedLocationDenied =>
      'دون إذن الموقع لا يكشف Android اسم الشبكة، ولا تعمل الشبكات الموثوقة. يمكنك منح الإذن في إعدادات النظام.';

  @override
  String get trustedLocationForeground =>
      'الموقع مسموح فقط والتطبيق مفتوح: عندما يكون مغلقًا، قد يمر تغيّر الشبكة دون أن يُلاحَظ.';

  @override
  String trustedReadFailed(String error) {
    return 'تعذّرت قراءة اسم شبكة Wi-Fi: $error';
  }

  @override
  String get trustedAddByName => 'إضافة شبكة بالاسم';

  @override
  String get trustedTooLong => 'الحد الأقصى لطول اسم شبكة Wi-Fi هو 32 بايت';

  @override
  String get stateDirect => 'الكل مباشرة';

  @override
  String get stateDirectSub =>
      'VPN لا يحمي: تمر كل حركة البيانات مباشرة، باستثناء الشبكة الخاصة';

  @override
  String trustedOpen(String network) {
    return '«$network» بلا كلمة مرور: ليست موثوقة، ويبقى VPN قيد التشغيل.';
  }

  @override
  String get trustedLockdown =>
      'خيار «حظر الاتصالات بدون VPN» في Android مفعّل: دون VPN سيبقى الهاتف بلا إنترنت، لذا لا يتوقف VPN مؤقتًا على الشبكات الموثوقة. لاستخدامها، عطّل هذا الخيار في إعدادات VPN في النظام.';

  @override
  String get groupsTitle => 'مجموعات المسارات';

  @override
  String get groupsEdit => 'مجموعات المسارات';

  @override
  String get groupsIntro =>
      'المجموعة اختيار واحد، كدولة مثلًا: يلتزم بها VPN أو القاعدة وينتقل بين مساراتها بترتيبها. وعندما لا يستجيب أي منها، تُفسح المجموعة المجال للمجموعات التالية أو تنتظر، حسب إعدادك.';

  @override
  String get groupsByCountry => 'حسب الدولة';

  @override
  String get groupsByCountryHint =>
      'ينشئ مجموعة لكل دولة موجودة في أسماء المسارات؛ وتبقى مجموعاتك كما هي.';

  @override
  String get groupsByCountrySaveFirst => 'احفظ تغييراتك أو أغلقها أولًا';

  @override
  String get groupAdd => 'مجموعة جديدة';

  @override
  String groupNewName(int n) {
    return 'المجموعة $n';
  }

  @override
  String get groupName => 'الاسم';

  @override
  String get groupNameRequired => 'أعطِ المجموعة اسمًا';

  @override
  String groupNameTooLong(int max) {
    return 'عدد الأحرف لا يتجاوز $max';
  }

  @override
  String get groupMoveUp => 'لأعلى';

  @override
  String get groupMoveDown => 'لأسفل';

  @override
  String get groupRemove => 'حذف المجموعة (تبقى مساراتها)';

  @override
  String get groupWhenDownLabel => 'عندما لا يستجيب أي من مساراتها';

  @override
  String get groupWhenDownNext => 'الانتقال إلى المجموعة التالية';

  @override
  String get groupWhenDownWait => 'انتظار هذه المجموعة';

  @override
  String get groupWhenDownNextHint =>
      'تنتقل حركة البيانات إلى المجموعات التالية بترتيبها، وتعود حين تعمل المجموعة مجددًا.';

  @override
  String get groupWhenDownWaitHint =>
      'تنتظر حركة البيانات مسارات هذه المجموعة؛ ومع تشغيل مفتاح الإيقاف، ينتظر الإنترنت أيضًا.';

  @override
  String get groupEmpty =>
      'لا مسارات بعد: أضف مسارًا من القائمة بجوار أي مسار.';

  @override
  String groupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'غاب $count مسار آخر مؤقتًا، وأماكنها محفوظة.',
      many: 'غاب $count مسارًا آخر مؤقتًا، وأماكنها محفوظة.',
      few: 'غابت $count مسارات أخرى مؤقتًا، وأماكنها محفوظة.',
      two: 'غاب مساران آخران مؤقتًا، ومكاناهما محفوظان.',
      one: 'غاب مسار آخر مؤقتًا، ومكانه محفوظ.',
      zero: 'لم يغب أي مسار آخر.',
    );
    return '$_temp0';
  }

  @override
  String get groupsUngrouped => 'خارج المجموعات';

  @override
  String get groupsUngroupedHint =>
      'تأتي بعد المجموعات، بترتيب بطاقة المسارات.';

  @override
  String get groupMoveRoute => 'نقل إلى مجموعة';

  @override
  String groupMoveTo(String name) {
    return 'إلى «$name»';
  }

  @override
  String get groupTakeOut => 'إخراج من المجموعة';

  @override
  String groupPickItem(String name) {
    return 'المجموعة: $name';
  }

  @override
  String routesGroupHint(String name) {
    return 'يلتزم بـ $name';
  }

  @override
  String get groupDownWaiting => 'لا تستجيب: بانتظار مساراتها';

  @override
  String groupDownElsewhere(String route) {
    return 'لا تستجيب: عبر $route مؤقتًا';
  }

  @override
  String groupRouteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مسار',
      many: '$count مسارًا',
      few: '$count مسارات',
      two: 'مساران',
      one: 'مسار واحد',
      zero: 'لا مسارات',
    );
    return '$_temp0';
  }

  @override
  String get groupSelected => 'مختارة';

  @override
  String get groupSelectHint => 'إبقاء VPN في هذه المجموعة';

  @override
  String get groupSelect => 'الالتزام بهذه المجموعة';

  @override
  String get groupUseAll => 'كل المسارات (تلقائي)';

  @override
  String get groupOpen => 'عرض المسارات';

  @override
  String get groupClose => 'إخفاء المسارات';

  @override
  String get reportProblem => 'الإبلاغ عن مشكلة';

  @override
  String get toursSetting => 'إظهار الجولات الإرشادية';

  @override
  String get toursSettingBody =>
      'يُفتح التعريف بكل قسم تلقائيًا بعد الإعداد الأول. ويمكنك عرضه في أي وقت من «التعريف بالتطبيق» أدناه.';
}
