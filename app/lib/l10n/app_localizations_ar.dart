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
  String get stateOffSub => 'اضغط «اتصال» لتشغيل VPN';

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
    return 'تم التبديل: $from ‏←‏ $to';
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
  String get coreNotAnsweringTitle => 'خدمة Nearspan لا تستجيب';

  @override
  String get coreNotAnsweringBody =>
      'الخدمة تعمل لكنها لا تُبلغ عن حالتها، لذا قد يكون ما تعرضه الشاشة قديمًا. أعد تشغيل خدمة Nearspan أو الحاسوب.';

  @override
  String get stateResetNotice =>
      'تلف جزء من البيانات المحفوظة ولم تمكن قراءته. بدأ Nearspan من دونه واحتفظ بنسخة منه للدعم. راجع إعداداتك ومساراتك.';

  @override
  String get exceptionsSubtitle =>
      'ما يمر مباشرة أو عبر VPN أو يُحظر. كل ما عداه يمر عبر VPN';

  @override
  String get smartFieldLabel => 'إضافة استثناء';

  @override
  String get smartFieldHint => 'رابط أو نطاق أو IP أو برنامج (steam.exe)';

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
  String get detectedNothing =>
      'لا يبدو هذا موقعًا أو IP أو تطبيقًا. أمثلة: youtube.com، 10.0.0.0/8، steam.exe';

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
      other: '$count إدخال',
      many: '$count إدخالًا',
      few: '$count إدخالات',
      two: 'إدخالان',
      one: 'إدخال واحد',
      zero: 'لا إدخالات',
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
  String get setExport => 'تصدير';

  @override
  String get fileTypeAll => 'كل الملفات';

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
      'تعود مواقعها وعناوينها إلى المسار المعتاد. لا يمكن التراجع عن ذلك. للاحتفاظ بنسخة، اضغط «تصدير» أولًا.';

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
  String get setImportReplace => 'استبدال القوائم';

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
  String get live => 'مباشر';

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
      'إذا توقفت كل المسارات، يبقى الإنترنت مغلقًا حتى يعود VPN. تستمر الشبكة المحلية وRDP في العمل. عند تعطيله، تمر حركة البيانات مباشرة دون حماية في هذه الأثناء.';

  @override
  String version(String version) {
    return 'الإصدار $version';
  }

  @override
  String get welcomeTitle => 'مرحبًا';

  @override
  String get welcomeBody => 'اختر لغة. يمكنك تغييرها في أي وقت من الإعدادات.';

  @override
  String get next => 'التالي';

  @override
  String get back => 'السابق';

  @override
  String get enrollTitle => 'أضف هذا الجهاز إلى المرحّل';

  @override
  String get enrollBody =>
      'أدخل عنوان خادم المرحّل ومفتاح اتصال. تجدهما في لوحة المرحّل أو في أي جهاز من أجهزتك عليه Nearspan: الأجهزة ← إضافة جهاز. والرابط الذي يتضمنهما يملأ الحقلين معًا.';

  @override
  String get enrollButton => 'إضافة إلى المرحّل';

  @override
  String get doneTitle => 'كل شيء جاهز';

  @override
  String get doneBody => 'تمت إضافة الجهاز. تُضبط المسارات تلقائيًا.';

  @override
  String get startUsing => 'اتصال';

  @override
  String unitB(String n) {
    return '$n ب';
  }

  @override
  String unitKB(String n) {
    return '$n ك.ب';
  }

  @override
  String unitMB(String n) {
    return '$n م.ب';
  }

  @override
  String unitGB(String n) {
    return '$n ج.ب';
  }

  @override
  String devicesCount(int online, int total) {
    return '$online من $total متصل';
  }

  @override
  String get meshStopped =>
      'الشبكة الخاصة متوقفة: لا تستطيع أجهزتك الوصول إلى هذا الكمبيوتر.';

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
    return '$ms ملي ث · عبر المرحّل ($relay)';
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
      'هذا الكمبيوتر لا يقبل الاتصالات. عليه: Nearspan ← الأجهزة ← «السماح بالاتصال بهذا الكمبيوتر».';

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
  String get rdpCloseBuiltin => 'السماح لأجهزتي فقط';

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
  String get launchAtLogin => 'التشغيل في علبة النظام عند تسجيل الدخول';

  @override
  String get launchAtLoginBody =>
      'يبدأ Nearspan مصغّرًا إلى أيقونته في علبة النظام عند تسجيل الدخول إلى الحاسوب.';

  @override
  String get customRoutesTitle => 'مساراتك الخاصة';

  @override
  String get customRoutesBody =>
      'إذا تعذّر الوصول إلى مسارات المرحّل (مثلًا مع القوائم البيضاء)، ينتقل Nearspan إلى مساراتك. الصق رابطًا أو مفتاحًا أو ملف إعدادات أو رابط اشتراك.';

  @override
  String get customRoutesHint => 'vless://… أو https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return 'المسارات المضافة: $count';
  }

  @override
  String get customRoutesEmpty =>
      'لا مسارات خاصة بك — تُستخدم مسارات المرحّل فقط';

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
  String get refreshSubscriptions => 'تحديث الاشتراكات';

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
  String get rdpRepair => 'إصلاح الإعداد';

  @override
  String get rdpTurnOff => 'إيقاف الوصول';

  @override
  String get rdpDone => 'تم — يمكن لأجهزتك الآن الاتصال بهذا الكمبيوتر';

  @override
  String get rdpCheckEnabled => 'سطح المكتب البعيد مفعّل';

  @override
  String get rdpCheckNla => 'NLA مفعّلة';

  @override
  String get rdpCheckService => 'خدمة سطح المكتب البعيد تعمل';

  @override
  String get rdpCheckFirewall => 'جدار الحماية: RDP من أجهزتك فقط';

  @override
  String get rdpCheckPing => 'جدار الحماية: ping من أجهزتك';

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
      'يمكن لأجهزتك الوصول إلى هذا الكمبيوتر حتى مع إيقاف VPN';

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
      'سُجّل خروج هذا الجهاز من الشبكة الخاصة: أدخل مفتاح اتصال جديدًا.';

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
      'يرى الوكلاء حالة VPN ومساراته وسجل اتصالاته وأجهزته واستثناءاته، ومع السماح بالتغيير يثبّتون المسارات ويديرون الاستثناءات وقوائم القواعد أيضًا. الوكيل الذي يشغّل برامج على هذا الكمبيوتر يمكنه الوصول إلى النواة مباشرة، لذا لا توصل إلا الوكلاء الذين تثق بهم.';

  @override
  String get agentsDesktopHint =>
      'افتح Settings → Developer → Edit Config، والصق هذا، ثم أعد تشغيل التطبيق.';

  @override
  String get agentsCodeHint => 'شغّل هذا في PowerShell.';

  @override
  String get agentsCopy => 'نسخ';

  @override
  String stateBlockingSub(int seconds) {
    return 'حتى يعود VPN · إعادة المحاولة بعد $seconds ث';
  }

  @override
  String get stateHeldSub => 'اضغط «قطع الاتصال» لفتحه';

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
  String get stateStuck => 'يتعذّر بدء VPN';

  @override
  String get stateStuckSub => 'محوّل الشبكة مشغول، يلزم إعادة التشغيل';

  @override
  String get adapterStuckTitle => 'إعادة التشغيل ستحل المشكلة';

  @override
  String get adapterStuckBody =>
      'لا يحرّر النظام محوّل الشبكة الخاص باتصال سابق، لذلك لا يمكن بدء VPN.';

  @override
  String get adapterStuckHeld =>
      'حتى إعادة التشغيل يُبقي مفتاح الإيقاف الإنترنت محجوبًا.';

  @override
  String get notRecoveringTitle => 'لم يستعد VPN عمله تلقائيًا';

  @override
  String get notRecoveringBody =>
      'الخادم يستجيب، لكن لا شيء يمر عبر VPN. لم تنفع إعادة الاتصال. جرّب إعادة تشغيل الحاسوب.';

  @override
  String get updateRestartTitle => 'أعد تشغيل الحاسوب لإكمال التحديث';

  @override
  String get updateRestartBody =>
      'لم يتوقف الإصدار السابق من Nearspan. سيعمل الإصدار الجديد بعد إعادة التشغيل، وحتى ذلك الحين يكون VPN والشبكة الخاصة متوقفين.';

  @override
  String get restartComputer => 'إعادة التشغيل';

  @override
  String get openWithoutVpn => 'فتح الإنترنت بدون VPN';

  @override
  String get restartConfirmTitle => 'هل تريد إعادة تشغيل الحاسوب؟';

  @override
  String get restartConfirmBody =>
      'احفظ عملك في البرامج المفتوحة أولًا، فسيتم إغلاقها.';

  @override
  String get restartFailed =>
      'لم تبدأ إعادة التشغيل. أعد تشغيل الحاسوب من قائمة ابدأ.';

  @override
  String get stateNoDns => 'لا تُفتح المواقع';

  @override
  String stateNoDnsSub(String route) {
    return '$route يستجيب، لكن تعذّر تحليل أسماء المواقع';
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
  String get updateOffline =>
      'تعذّر الاتصال بخادم التحديثات. سيحاول Nearspan مرة أخرى لاحقًا.';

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
  String get installIdLabel => 'رقم التثبيت';

  @override
  String get installIdHint =>
      'يعثر الاستوديو من خلاله على بيانات هذا التثبيت إذا طلبت حذفها.';

  @override
  String get installIdOld => 'رقم التثبيت السابق';

  @override
  String installIdOldHint(String email) {
    return 'لحذف ما أُرسل من قبل، أرسل هذا الرقم إلى $email. لن يظهر هنا لاحقًا.';
  }

  @override
  String get installIdCopied => 'تم نسخ الرقم';

  @override
  String get serverReports => 'إبلاغ الخادم بحالة الاتصال';

  @override
  String get serverReportsBody =>
      'كل 15 دقيقة يُبلغ الجهاز خادم Relay بالمسارات التي تستجيب وبسرعتها. لا تُرسَل عناوين المواقع ولا حجم حركة البيانات ولا عناوين مساراتك الخاصة.';

  @override
  String get consentTitle => 'المساعدة في تحسين Nearspan؟';

  @override
  String get consentBody =>
      'يمكن لـ Nearspan إرسال إحصاءات مجهولة الهوية إلى الاستوديو: الإصدار والنظام ومرات التشغيل ومدة الجلسات. لا تُرسَل الملفات والأسماء والعناوين أبدًا. يمكن تغيير ذلك من الإعدادات ← الخصوصية.';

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
  String get meshNeedsSignIn =>
      'تطلب الشبكة تسجيل الدخول مجددًا أو إدخال مفتاح جديد.';

  @override
  String get devicesSearch => 'البحث في الأجهزة';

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
  String get exitCheck => 'التحقق من العنوان الذي تراه المواقع';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'ترى المواقع العنوان $ip ($country)، والاستجابة خلال $ms ملي ث';
  }

  @override
  String get exitVpnOff => 'شغّل VPN للتحقق من العنوان.';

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
      'هنا تقرر ما يمر مباشرة أو يُحظر. كل ما عداه يمر عبر VPN.';

  @override
  String get tourExceptionsPoints =>
      'الصق موقعًا أو IP أو تطبيقًا: يُكتشف النوع تلقائيًا\nثلاثة إجراءات: مباشرة، أو عبر VPN، أو حظر\nقوائم القواعد، الخاصة بك وتلك التي من المرحّل، يُشغَّل كلٌّ منها بمفتاح واحد';

  @override
  String get tourActivityBody =>
      'اضغط على سجل لترى لماذا سلك هذا المسار وتوجّهه بطريقة أخرى. تبقى السجلات على هذا الجهاز 24 ساعة.';

  @override
  String get tourSettingsPoints =>
      'اللغة والسمة ولوحة الألوان\nمساراتك الخاصة من رابط أو اشتراك، ومشاركتها برمز QR\nالتحديثات، والشبكة الخاصة، وهذه الجولة مجددًا';

  @override
  String get tourDoneTitle => 'جاهز للانطلاق';

  @override
  String get tourDoneBody => 'اضغط هذا الزر لتشغيل VPN.';

  @override
  String get tourDoneBodyNoRoutes => 'لتشغيل VPN، أضف خادمًا من الإعدادات.';

  @override
  String get tourDoneAndroid =>
      'في المرة الأولى يطلب Android إذن VPN، ويسأل Nearspan عن الإشعار.';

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
  String get proxyLogin => 'اسم المستخدم (إن وُجد)';

  @override
  String get proxyPassword => 'كلمة المرور (إن وُجدت)';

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
      'لا ينقل البروكسي إلا ما ترسله إليه، في «الاستثناءات» وفي «الغرض من المسار».';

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
      'إذا كان خادم البروكسي يدعم UDP، فتحقق من العنوان بالزر أدناه: سيسأله Nearspan مجددًا.';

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
  String get feedbackLog => 'إرفاق سجل التصحيح';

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
      'أثناء تشغيل VPN، يعرض Android إشعارًا من Nearspan لترى أن الحماية تعمل. يعمل VPN كما هو بدونه.';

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
  String get speedTest => 'اختبار زمن استجابة المسارات';

  @override
  String get speedSortBySpeed => 'زمن الاستجابة';

  @override
  String get speedSortByOrder => 'الأولوية';

  @override
  String speedUseFastest(String route) {
    return 'تثبيت الأسرع: $route';
  }

  @override
  String speedPinned(String route) {
    return 'تم تثبيت $route. التبديل التلقائي متوقف';
  }

  @override
  String get speedNoAnswer => 'لا استجابة';

  @override
  String get speedNeedsVpn => 'يتطلب الاختبار تشغيل VPN';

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
  String get modeTitle => 'الوضع حتى إيقاف VPN';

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
    return 'شبكة موثوقة $network: يعود VPN تلقائيًا على شبكة أخرى. «اتصال» يشغّله حتى تتغير الشبكة.';
  }

  @override
  String get trustedTitle => 'شبكات Wi-Fi الموثوقة';

  @override
  String get trustedBody =>
      'على هذه الشبكات يتوقف VPN ومفتاح الإيقاف مؤقتًا: تمر حركة البيانات دون حماية. لا تُضف إلا شبكاتك المحمية بكلمة مرور — لا تُعدّ الشبكة المفتوحة بالاسم نفسه موثوقة أبدًا.';

  @override
  String get trustedHint => 'مثلًا، Home';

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
  String get stateRouteTaken => 'حركة البيانات لا تمر عبر VPN';

  @override
  String stateRouteTakenSub(String adapter) {
    return 'محوّل آخر، $adapter، يحمل حركة البيانات، وغالبًا هو VPN آخر. أوقفه لتمر حركة البيانات عبر Nearspan';
  }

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
    return 'المجموعة: $name';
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
  String get groupSelectHint =>
      'تمرّ حركة البيانات عبر مسارات هذه المجموعة فقط';

  @override
  String get groupSelect => 'استخدام هذه المجموعة فقط';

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
  String get toursSettingBody => 'تلميحات لكل قسم بعد الإعداد الأول.';

  @override
  String get stateMeshOnly => 'الشبكة الخاصة تعمل';

  @override
  String get stateMeshOnlySub => 'لم يُعدّ VPN · يعمل RDP بين أجهزتك';

  @override
  String get cancel => 'إلغاء';

  @override
  String get networkOffTitle => 'إيقاف الشبكة الخاصة؟';

  @override
  String get networkOffBody =>
      'لن تصل أجهزتك إلى هذا الكمبيوتر، وستنقطع جلسات RDP المفتوحة.';

  @override
  String get networkOffBodyMobile =>
      'لن يمكن الوصول إلى أجهزة شبكتك، وستنقطع جلسات RDP المفتوحة.';

  @override
  String get networkOffConfirm => 'إيقاف الشبكة';

  @override
  String networkSwitchTitle(String network) {
    return 'الانتقال إلى $network؟';
  }

  @override
  String networkSwitchBody(String from) {
    return 'سيغادر هذا الجهاز $from: لن يمكن الوصول إلى أجهزتها، وستنقطع جلسات RDP المفتوحة.';
  }

  @override
  String networkSwitchTo(String network) {
    return 'الانتقال إلى $network';
  }

  @override
  String get networkCurrentMark => 'الحالية';

  @override
  String networkStatusUp(String network) {
    return 'الحالية: $network · تعمل';
  }

  @override
  String networkStatusConnecting(String network) {
    return 'الحالية: $network · جارٍ الاتصال…';
  }

  @override
  String networkStatusSignIn(String network) {
    return 'الحالية: $network · يلزم تسجيل الدخول';
  }

  @override
  String get networkStatusNone => 'لا توجد شبكة خاصة الآن';

  @override
  String get rdpTurnOffTitle => 'إيقاف الوصول إلى هذا الكمبيوتر؟';

  @override
  String get rdpTurnOffBody =>
      'لن تتمكن أجهزتك بعد الآن من الوصول إلى هذا الكمبيوتر عبر RDP، وقد تنقطع الجلسات المفتوحة.';

  @override
  String rdpNotReadyTitle(String name) {
    return '$name لا يقبل الاتصالات';
  }

  @override
  String get rdpNotReadyBody =>
      'على ذلك الكمبيوتر افتح Nearspan ← الأجهزة ← «السماح بالاتصال بهذا الكمبيوتر».';

  @override
  String get rdpConnectAnyway => 'الاتصال على أي حال';

  @override
  String get pathNoReply => 'لا رد';

  @override
  String get devicesEmpty =>
      'لا توجد أجهزة أخرى بعد. ثبّت Nearspan على جهاز آخر وأضفه بمفتاح اتصال.';

  @override
  String get devicesEmptyOwn =>
      'لا توجد أجهزة أخرى بعد. ثبّت Nearspan أو Tailscale على جهاز آخر وسجّل الدخول إلى الشبكة نفسها.';

  @override
  String devicesNoMatch(String query) {
    return 'لا نتائج لـ «$query»';
  }

  @override
  String get searchClear => 'مسح البحث';

  @override
  String get rdpOnIncomplete => 'مفعّل، لكن الإعداد غير مكتمل';

  @override
  String rdpChecksPassed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'نجحت كل الفحوص ($count)',
      many: 'نجحت كل الفحوص ($count)',
      few: 'نجحت كل الفحوص ($count)',
      two: 'نجح الفحصان',
      one: 'نجح الفحص',
      zero: 'نجحت كل الفحوص',
    );
    return '$_temp0';
  }

  @override
  String get detailsShow => 'التفاصيل';

  @override
  String get detailsHide => 'إخفاء التفاصيل';

  @override
  String get meshAlwaysBodyMobile => 'تبقى أجهزة شبكتك متاحة حتى مع إيقاف VPN';

  @override
  String get meshStoppedMobile =>
      'الشبكة الخاصة متوقفة: لا يمكن الوصول إلى أجهزة شبكتك.';

  @override
  String get meshTurnOn => 'تشغيل الشبكة الخاصة';

  @override
  String get connectVpn => 'توصيل VPN';

  @override
  String get folderExists => 'يوجد مجلد بهذا الاسم بالفعل';

  @override
  String get folderEmpty => 'فارغ';

  @override
  String get folderActions => 'إجراءات المجلد';

  @override
  String get folderDeleted => 'حُذف المجلد';

  @override
  String get undo => 'تراجع';

  @override
  String get folderCreate => 'إنشاء مجلد';

  @override
  String get rdpUnsupportedTitle => 'الاتصالات بهذا الكمبيوتر';

  @override
  String get copyAddress => 'نسخ العنوان';

  @override
  String get rdpAddressCopied => 'نُسخ العنوان: أضفه في Windows App';

  @override
  String get rdpPhoneStepsShort =>
      'سيُنسخ العنوان. في Windows App اضغط «+» ← «إضافة كمبيوتر» والصقه. مرة واحدة فقط: بعدها يبقى الكمبيوتر في القائمة.';

  @override
  String get rdpPhoneInstall => 'ثبّت Windows App، ثم اضغط «اتصال» مجددًا';

  @override
  String get stateUnknown => 'الحالة غير معروفة';

  @override
  String get stateUnknownSub => 'لا اتصال بخدمة Nearspan';

  @override
  String get stateBlocking => 'الإنترنت محجوب';

  @override
  String get stateHeld => 'الإنترنت محجوب بمفتاح الإيقاف';

  @override
  String get stateTrustedPaused => 'متوقف مؤقتًا';

  @override
  String get killSwitchNotOn =>
      'لم يُفعَّل مفتاح الإيقاف: إذا انقطع VPN تمر حركة البيانات مباشرة';

  @override
  String get statTitle => 'حركة البيانات خلال 24 ساعة';

  @override
  String statAsOf(String time) {
    return 'حتى $time';
  }

  @override
  String get quickAddHintPhone => 'نطاق أو رابط أو IP';

  @override
  String get groupUse => 'استخدام';

  @override
  String get groupNotAnswering => 'لا تستجيب';

  @override
  String get routesOrder => 'الترتيب:';

  @override
  String get routesDragOff => 'السحب معطّل';

  @override
  String speedTestedAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'اختُبر قبل $count دقيقة',
      many: 'اختُبر قبل $count دقيقة',
      few: 'اختُبر قبل $count دقائق',
      two: 'اختُبر قبل دقيقتين',
      one: 'اختُبر قبل دقيقة',
      zero: 'اختُبر الآن',
    );
    return '$_temp0';
  }

  @override
  String latencyTested(int ms) {
    return 'اختبار: $ms ملي ث';
  }

  @override
  String get speedFailedGeneric => 'تعذّر اختبار المسارات: لم تستجب الخدمة';

  @override
  String updateBanner(String version) {
    return 'Nearspan $version جاهز للتثبيت · سينقطع VPN لبضع ثوانٍ';
  }

  @override
  String get updateInstallButton => 'تثبيت التحديث';

  @override
  String get groupsTitleShort => 'المجموعات';

  @override
  String get routesActions => 'إجراءات المسارات';

  @override
  String get routeMoveUp => 'نقل لأعلى';

  @override
  String get routeMoveDown => 'نقل لأسفل';

  @override
  String get smartFieldHintAndroid =>
      'رابط أو نطاق أو IP أو حزمة تطبيق (com.example.app)';

  @override
  String detectedNothingAndroid(String section) {
    return 'لا يبدو هذا موقعًا أو IP أو تطبيقًا. أمثلة: youtube.com، 10.0.0.0/8، com.example.app. اختيار التطبيق من القائمة في «$section» أسهل';
  }

  @override
  String get smartFieldHintNoApps => 'رابط أو نطاق أو IP';

  @override
  String get detectedNothingNoApps =>
      'لا يبدو هذا موقعًا أو IP. أمثلة: youtube.com، 10.0.0.0/8';

  @override
  String get quickAddTitleNoApps => 'تمرير موقع مباشرة';

  @override
  String detectedSkippedNamed(int count, String list) {
    return 'لم يُتعرّف عليها: $count ($list)';
  }

  @override
  String ruleAddedWhere(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'direct': 'مباشرة',
      'proxy': 'عبر VPN',
      'block': 'محظور',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String ruleAddedWhereVia(String route) {
    return 'عبر VPN ($route)';
  }

  @override
  String ruleAddedOne(String value, String where) {
    return 'أُضيف $value — $where';
  }

  @override
  String rulesAddedCount(int count, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'أُضيفت $count قاعدة — $where',
      many: 'أُضيفت $count قاعدة — $where',
      few: 'أُضيفت $count قواعد — $where',
      two: 'أُضيفت قاعدتان — $where',
      one: 'أُضيفت قاعدة واحدة — $where',
      zero: 'لم تُضف قواعد — $where',
    );
    return '$_temp0';
  }

  @override
  String rulesLeftInField(String list) {
    return 'لم يُتعرّف عليها وبقيت في الحقل: $list';
  }

  @override
  String exceptionsModeOff(String mode) {
    return 'الوضع الحالي «$mode»: الاستثناءات والقوائم غير سارية';
  }

  @override
  String exceptionsModeBack(String mode) {
    return 'التبديل إلى «$mode»';
  }

  @override
  String get ruleRemoved => 'أُزيلت القاعدة';

  @override
  String get ruleRemovedUndo => 'تراجع';

  @override
  String get ruleRouteGone => 'أُزيل المسار';

  @override
  String get setsOrderNote =>
      'قواعدك تتقدّم على القوائم، وقوائمك تتقدّم على قوائم المرحّل';

  @override
  String get setsMine => 'قوائمي';

  @override
  String get setsFromRelay => 'من المرحّل';

  @override
  String get setCopyShort => 'نسخ إلى قوائمي';

  @override
  String setExportDoneIn(int count, String folder) {
    return 'الملفات المحفوظة: $count. المجلد: $folder';
  }

  @override
  String setImportAddedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'استُوردت $count قائمة.',
      many: 'استُوردت $count قائمة.',
      few: 'استُوردت $count قوائم.',
      two: 'استُوردت قائمتان.',
      one: 'استُوردت قائمة واحدة.',
      zero: 'لم تُستورد أي قائمة.',
    );
    return '$_temp0';
  }

  @override
  String setImportReplacedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'استُبدلت $count قائمة.',
      many: 'استُبدلت $count قائمة.',
      few: 'استُبدلت $count قوائم.',
      two: 'استُبدلت قائمتان.',
      one: 'استُبدلت قائمة واحدة.',
      zero: 'لم تُستبدل أي قائمة.',
    );
    return '$_temp0';
  }

  @override
  String setImportSkippedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تُخطّي $count ملف.',
      many: 'تُخطّي $count ملفًا.',
      few: 'تُخطّيت $count ملفات.',
      two: 'تُخطّي ملفان.',
      one: 'تُخطّي ملف واحد.',
      zero: 'لم يُتخطَّ أي ملف.',
    );
    return '$_temp0';
  }

  @override
  String get setCreate => 'إنشاء قائمة';

  @override
  String setBadLinesAt(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'الأسطر $lines: ليست نطاقًا ولا عنوان IP ولا تطبيقًا',
      many: 'الأسطر $lines: ليست نطاقًا ولا عنوان IP ولا تطبيقًا',
      few: 'الأسطر $lines: ليست نطاقًا ولا عنوان IP ولا تطبيقًا',
      two: 'السطران $lines: ليسا نطاقًا ولا عنوان IP ولا تطبيقًا',
      one: 'السطر $lines: ليس نطاقًا ولا عنوان IP ولا تطبيقًا',
      zero: 'الأسطر $lines: ليست نطاقًا ولا عنوان IP ولا تطبيقًا',
    );
    return '$_temp0';
  }

  @override
  String setBareWord(String line, String word, String zone) {
    return 'السطر $line: «$word» ليس موقعًا ولا تطبيقًا. برنامج: $word.exe؛ تطبيق Android: com.example.app؛ نطاق كامل: .$zone';
  }

  @override
  String setGoToLine(String line) {
    return 'الانتقال إلى السطر $line';
  }

  @override
  String appBypassFromSet(String name) {
    return 'من القائمة «$name»';
  }

  @override
  String appBypassReplaceTitle(String app) {
    return 'استبدال قاعدة $app؟';
  }

  @override
  String appBypassReplaceBody(String action) {
    return 'لديه الآن القاعدة «$action». سيخرج التطبيق من VPN، وستُستبدل هذه القاعدة.';
  }

  @override
  String get appBypassReplace => 'استبدال';

  @override
  String get trustedMore =>
      'يمكن لأي شخص يعرف كلمة المرور إنشاء نسخة من الشبكة. على الشبكات الأخرى يعود VPN تلقائيًا. ضغطة الزر تبقى سارية حتى تتغير الشبكة.';

  @override
  String trustedHerePaused(String network) {
    return '$network · VPN متوقف مؤقتًا';
  }

  @override
  String get trustedDuplicate => 'هذه الشبكة موجودة في القائمة بالفعل';

  @override
  String trustedRemove(String network) {
    return 'إزالة $network';
  }

  @override
  String setBadLinesList(String several, String lines) {
    String _temp0 = intl.Intl.selectLogic(several, {
      'yes': 'الأسطر $lines: ليست نطاقًا ولا عنوان IP ولا تطبيقًا',
      'other': 'السطر $lines: ليس نطاقًا ولا عنوان IP ولا تطبيقًا',
    });
    return '$_temp0';
  }

  @override
  String get notifyAllow => 'السماح بالإشعارات';

  @override
  String get notifyNoThanks => 'لا، شكرًا';

  @override
  String get notifyAskLater => 'يمكنك تشغيله لاحقًا من الإعدادات.';

  @override
  String get notifySetting => 'إشعار أثناء تشغيل VPN';

  @override
  String get notifySettingBody =>
      'يُظهر أن الحماية تعمل. يعمل VPN كما هو بدونه.';

  @override
  String get tourDoneBodyConnected => 'VPN يعمل: الزر نفسه يوقفه.';

  @override
  String get livePaused => 'متوقف مؤقتًا: VPN غير مشغّل';

  @override
  String get liveNoService => 'متوقف مؤقتًا: الخدمة لا تستجيب';

  @override
  String ruleNowDirect(String value) {
    return '$value يمر الآن مباشرة';
  }

  @override
  String ruleNowVpn(String value) {
    return '$value يمر الآن عبر VPN';
  }

  @override
  String ruleExplain(String what, String way) {
    return 'استثناء: $what ← $way';
  }

  @override
  String ruleExplainSet(String what, String way) {
    return 'قائمة القواعد $what ← $way';
  }

  @override
  String get ruleExplainMesh => 'عنوان في الشبكة الخاصة ← بين الأجهزة';

  @override
  String get ruleExplainLocal => 'عنوان محلي ← مباشرة';

  @override
  String get ruleWayDirect => 'مباشرة';

  @override
  String get ruleWayVpn => 'عبر VPN';

  @override
  String ruleWayRoute(String route) {
    return 'عبر $route';
  }

  @override
  String get ruleWayBlock => 'محظور';

  @override
  String get whyRuleRaw => 'القاعدة المطابقة:';

  @override
  String get activityClosed => 'انتهى';

  @override
  String routeRemoveTitle(String name) {
    return 'إزالة المسار «$name»؟';
  }

  @override
  String get routeRemoveBody =>
      'لا يمكن استعادة رابطه وكلمة مروره؛ سيتعيّن عليك إضافته من جديد.';

  @override
  String get routeRemove => 'إزالة المسار';

  @override
  String subscriptionRemoveTitle(String host) {
    return 'إزالة الاشتراك $host؟';
  }

  @override
  String subscriptionRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ستُزال مساراته ($count) أيضًا.',
      many: 'ستُزال مساراته ($count) أيضًا.',
      few: 'ستُزال مساراته ($count) أيضًا.',
      two: 'سيُزال مساراه أيضًا.',
      one: 'سيُزال مساره أيضًا.',
      zero: 'لا يحتوي على مسارات الآن.',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionRemove => 'إزالة الاشتراك';

  @override
  String get moreActions => 'مزيد من الإجراءات';

  @override
  String get autoConnectBodyMobile =>
      'يتصل Nearspan تلقائيًا بعد إعادة تشغيل الهاتف وبعد الأعطال';

  @override
  String get killSwitchBodyMobile =>
      'إذا توقفت كل المسارات، يبقى الإنترنت مغلقًا حتى يعود VPN. عند تعطيله، تمر حركة البيانات مباشرة دون حماية في هذه الأثناء.';

  @override
  String get aboutPrivacy => 'الخصوصية';

  @override
  String get aboutLegal => 'معلومات قانونية';

  @override
  String get privacyPolicyLink => 'سياسة الخصوصية';

  @override
  String updateInstalledLine(String version) {
    return 'لديك $version';
  }

  @override
  String updateCheckedAt(String time) {
    return 'تم التحقق في $time';
  }

  @override
  String updateCheckedOn(String date) {
    return 'تم التحقق في $date';
  }

  @override
  String get updateNotesMore => 'اقرأ المزيد';

  @override
  String get updateNotesLess => 'عرض أقل';

  @override
  String get agentsAccess => 'صلاحيات الوكلاء';

  @override
  String get agentsReadOnly => 'الوكلاء يطّلعون فقط';

  @override
  String get agentsMayChange => 'يمكن للوكلاء تغيير الإعدادات';

  @override
  String get agentsChoiceNote =>
      'يحتفظ الوكلاء الموصولون سابقًا بصلاحياتهم؛ لتغييرها أعد توصيلهم.';

  @override
  String get agentsClient => 'العميل';

  @override
  String get agentsAnyClient => 'أي عميل';

  @override
  String get agentsCommandHint =>
      'يشغّل أي عميل MCP الخادم بهذا الأمر (stdio).';

  @override
  String get agentsJsonHint =>
      'أو الصق هذا في إعدادات MCP للعميل: معظم العملاء يقبلون هذا التنسيق.';

  @override
  String agentsCursorHint(String file) {
    return 'الصق هذا في $file.';
  }

  @override
  String agentsVsCodeHint(String file, String command) {
    return 'الصق هذا في $file الخاص بالمشروع، أو في إعدادات المستخدم عبر $command.';
  }

  @override
  String get debugLogTitle => 'سجل التصحيح';

  @override
  String get debugLogOpen => 'فتح سجل التصحيح';

  @override
  String get debugLogBody =>
      'سجل مفصّل لعمل خدمة Nearspan لاستكشاف الأخطاء. يتضمن العناوين والمسارات وأسماء الأجهزة، لذا لا تشاركه إلا مع من تثق بهم. عند إرساله مع الملاحظات يُنظَّف أولًا.';

  @override
  String get logUnavailable =>
      'خدمة Nearspan لا تستجيب، لذا السجل غير متاح. أعد تشغيل التطبيق أو الكمبيوتر.';

  @override
  String get logUnavailableMobile =>
      'خدمة Nearspan لا تستجيب، لذا السجل غير متاح. أعد تشغيل التطبيق أو الهاتف.';

  @override
  String get refresh => 'تحديث';

  @override
  String get feedbackLogUnavailable =>
      'السجل غير متاح: خدمة Nearspan لا تستجيب.';

  @override
  String get feedbackMessageLabel => 'الرسالة';

  @override
  String get feedbackSendHint => 'اكتب رسالة';

  @override
  String get customRoutesFormatsTitle => 'ما الذي يمكنني لصقه؟';

  @override
  String get customRoutesFormats =>
      '• روابط VLESS وHysteria وTrojan وVMess وTUIC وSS\n• مفتاح Amnezia (vpn://)\n• ملف إعدادات WireGuard أو AmneziaWG\n• ملف إعدادات sing-box أو Hiddify أو Xray أو Clash\n• رابط اشتراك\n• بروكسي اشتريته: رابط socks5:// أو http://، أو سطر مثل host:port:login:password، أو زر «إضافة بروكسي»';

  @override
  String get routeSetsTitle => 'قوائم المواقع عبر هذا المسار';

  @override
  String relayDeviceLine(String name, String server) {
    return 'هذا الجهاز: $name · المرحّل $server';
  }

  @override
  String relayDeviceId(String id) {
    return 'معرّف الجهاز: $id';
  }

  @override
  String shareSubscriptionFailing(String error) {
    return 'الاشتراك لا يتحدّث حاليًا ($error). ربما لم يعد الرابط يعمل.';
  }

  @override
  String get homeOpenDevices => 'فتح الأجهزة';

  @override
  String get errAdminRequired =>
      'لا يمكن القيام بذلك إلا لمسؤول هذا الكمبيوتر. سجّل الدخول كمسؤول ثم حاول مرة أخرى.';

  @override
  String deviceMovedTo(String device, String folder) {
    return 'نُقل $device إلى المجلد $folder';
  }

  @override
  String deviceMovedOut(String device) {
    return 'لم يعد $device في أي مجلد';
  }

  @override
  String get folderDropOut => 'أفلِت هنا لإخراج الجهاز من مجلده';

  @override
  String crashTitle(String product) {
    return 'أُغلق $product بسبب خطأ';
  }

  @override
  String get crashBody =>
      'يساعد التقرير على إصلاحه. يمكن الاطلاع على محتواه قبل الإرسال.';

  @override
  String get crashShow => 'عرض التقرير';

  @override
  String get crashSend => 'إرسال التقرير';

  @override
  String get crashSkip => 'عدم الإرسال';

  @override
  String get crashReportsLabel => 'تقارير الأعطال';

  @override
  String get crashAsk => 'السؤال قبل الإرسال';

  @override
  String get crashAlways => 'الإرسال دائمًا';

  @override
  String get crashNever => 'عدم الإرسال أبدًا';

  @override
  String crashReportSent(String id) {
    return 'أُرسل التقرير. الرقم: $id.';
  }

  @override
  String get crashReportFailed =>
      'تعذّر إرسال التقرير. سيُحفظ وسيعرضه التطبيق مرة أخرى عند التشغيل التالي.';

  @override
  String get crashReportsBody =>
      'إذا أُغلق Nearspan بسبب خطأ، يعرض التطبيق إرسال تقرير عند التشغيل التالي. تُزال الأسماء والعناوين من سجله.';

  @override
  String get crashReportView => 'تقرير العطل';

  @override
  String get dataTitle => 'بياناتك';

  @override
  String get dataBody =>
      'نسخة من كل ما يحفظه Nearspan على هذا الجهاز في ملف JSON: المسارات مع روابطها والاشتراكات وقوائم القواعد والإعدادات وتقارير الأعطال. الحذف يمسح كل ذلك كما بعد تثبيت جديد.';

  @override
  String get dataExport => 'حفظ نسخة';

  @override
  String get dataErase => 'حذف بياناتي';

  @override
  String get dataEraseTitle => 'حذف بياناتك؟';

  @override
  String get dataEraseBody =>
      'سيتوقف VPN، وسيغادر هذا الجهاز المرحّل، وستُحذف مساراتك واشتراكاتك وقوائم القواعد والمجلدات والشبكات الموثوقة والإعدادات والسجلات وتقارير الأعطال. لا يمكن التراجع عن ذلك. إذا كنت قد تحتاج إلى نسخة، فاحفظها أولًا.';

  @override
  String get dataEraseConfirm => 'حذف';

  @override
  String dataSaved(String path) {
    return 'حُفظت النسخة: $path';
  }

  @override
  String get dataSavedHere => 'حُفظت النسخة';

  @override
  String dataSaveFailed(String reason) {
    return 'تعذّر حفظ الملف: $reason';
  }

  @override
  String get dataErased => 'حُذفت بياناتك';

  @override
  String get devicesSort => 'الترتيب';

  @override
  String get devicesSortName => 'حسب الاسم';

  @override
  String get devicesSortOnline => 'المتصلة أولًا';

  @override
  String get devicesSortOs => 'حسب النظام';

  @override
  String get filterOnline => 'المتصلة';

  @override
  String get devicesFavorites => 'المفضلة';

  @override
  String get devicesAll => 'كل الأجهزة';

  @override
  String get favoriteAdd => 'إضافة إلى المفضلة';

  @override
  String get favoriteRemove => 'إزالة من المفضلة';

  @override
  String get deviceActions => 'إجراءات الجهاز';

  @override
  String get deviceEdit => 'الاسم والملاحظة';

  @override
  String deviceEditBody(String device) {
    return 'يظهر اسمك وملاحظتك على هذا الجهاز فقط. الاسم في الشبكة: $device';
  }

  @override
  String get deviceLabel => 'اسمك له';

  @override
  String get deviceNote => 'ملاحظة';

  @override
  String get deviceGroups => 'المجموعات';

  @override
  String deviceGroupsFor(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'مجموعات $count جهاز',
      many: 'مجموعات $count جهازًا',
      few: 'مجموعات $count أجهزة',
      two: 'مجموعات جهازين',
      one: 'مجموعات جهاز واحد',
      zero: 'مجموعات الأجهزة',
    );
    return '$_temp0';
  }

  @override
  String get deviceGroupNew => 'مجموعة جديدة';

  @override
  String get deviceGroupExists => 'توجد مجموعة بهذا الاسم';

  @override
  String get deviceGroupsManage => 'تعديل المجموعات';

  @override
  String get deviceGroupsCreate => 'إنشاء مجموعة';

  @override
  String get deviceGroupsTitle => 'مجموعات الأجهزة';

  @override
  String get deviceGroupsBody =>
      'المجموعة وسم: يمكن أن يكون الجهاز في عدة مجموعات. اختر مجموعة فوق القائمة لعرض أجهزتها فقط.';

  @override
  String get deviceGroupsEmpty =>
      'لا توجد مجموعات بعد. المجموعة وسم: يمكن أن يكون الجهاز في عدة مجموعات، مثل المكتب والخوادم.';

  @override
  String get deviceGroupName => 'اسم المجموعة';

  @override
  String get deviceGroupRename => 'إعادة تسمية المجموعة';

  @override
  String get deviceGroupDelete => 'حذف المجموعة';

  @override
  String deviceGroupDeleted(String group) {
    return 'حُذفت المجموعة $group';
  }

  @override
  String deviceGroupSize(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count جهاز',
      many: '$count جهازًا',
      few: '$count أجهزة',
      two: 'جهازان',
      one: 'جهاز واحد',
      zero: 'لا أجهزة',
    );
    return '$_temp0';
  }

  @override
  String get copyName => 'نسخ الاسم في الشبكة';

  @override
  String get nameCopied => 'نُسخ الاسم';

  @override
  String get addressCopied => 'نُسخ العنوان';

  @override
  String get deviceSelect => 'تحديد';

  @override
  String get deviceUnselect => 'إلغاء التحديد';

  @override
  String selectedCount(int count) {
    return 'المحدد: $count';
  }

  @override
  String get selectAll => 'تحديد الكل';

  @override
  String get selectionClear => 'إلغاء التحديد';

  @override
  String devicesMovedTo(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'نُقل $count جهاز إلى المجلد $folder',
      many: 'نُقل $count جهازًا إلى المجلد $folder',
      few: 'نُقلت $count أجهزة إلى المجلد $folder',
      two: 'نُقل جهازان إلى المجلد $folder',
      one: 'نُقل جهاز واحد إلى المجلد $folder',
      zero: 'لم يُنقل أي جهاز إلى المجلد $folder',
    );
    return '$_temp0';
  }

  @override
  String devicesMovedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'لم يعد $count جهاز في أي مجلد',
      many: 'لم يعد $count جهازًا في أي مجلد',
      few: 'لم تعد $count أجهزة في أي مجلد',
      two: 'لم يعد جهازان في أي مجلد',
      one: 'لم يعد جهاز واحد في أي مجلد',
      zero: 'لم يُخرج أي جهاز من مجلده',
    );
    return '$_temp0';
  }

  @override
  String get devicesNoFilterMatch => 'لا يطابق أي جهاز هذه المرشحات';

  @override
  String get filtersReset => 'إعادة ضبط المرشحات';

  @override
  String get folderEmptyHint =>
      'اسحب جهازًا إلى هنا، أو اختر «نقل إلى مجلد» من قائمته';

  @override
  String moveDevicesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'نقل $count جهاز',
      many: 'نقل $count جهازًا',
      few: 'نقل $count أجهزة',
      two: 'نقل جهازين',
      one: 'نقل جهاز واحد',
      zero: 'نقل الأجهزة',
    );
    return '$_temp0';
  }

  @override
  String get statePinnedDown => 'المسار المثبَّت لا يستجيب';

  @override
  String statePinnedDownSub(String route) {
    return 'المسار $route مثبَّت، لذلك لا يمرّ شيء عبر VPN. عُد إلى التلقائي لاستخدام مسار آخر.';
  }

  @override
  String get vpnStartFailed => 'لم يبدأ تشغيل VPN.';

  @override
  String get errCoreTimeout =>
      'لم تستجب خدمة Nearspan في الوقت المناسب. حاول مرة أخرى.';

  @override
  String get errCoreLost => 'انقطع الاتصال بخدمة Nearspan. حاول مرة أخرى.';

  @override
  String get errServerModeRequired =>
      'هذا المفتاح مخصَّص للخوادم. أنشئ مفتاح اتصال عاديًا لهذا الجهاز في لوحة المرحّل.';

  @override
  String get errServerKeySpent =>
      'انتهت صلاحية مفتاح الخوادم أو أُلغي أو استُنفد. أنشئ مفتاحًا جديدًا في لوحة المرحّل.';

  @override
  String get errMeshRulesExternal =>
      'لا يقبل هذا المرحّل الخوادم بعد: لوحته لا تدير قواعد الوصول إلى الشبكة الخاصة.';

  @override
  String get errServerNameShared =>
      'لدى مستخدم آخر على المرحّل الاسم نفسه في الشبكة الخاصة. على المسؤول تغيير اسم أحدهما.';

  @override
  String get errServerMode =>
      'يعمل Nearspan على هذا الحاسوب في وضع الخادم: لا يُستخدم VPN ومساراته هنا.';

  @override
  String get errMachineCopied =>
      'هذا الحاسوب نسخة من حاسوب آخر. أضِفه إلى المرحّل من جديد بمفتاح خاص به.';

  @override
  String get consentLater => 'المتابعة والسؤال لاحقًا';

  @override
  String get enrollWaiting => 'جارٍ الاتصال. قد يستغرق ذلك دقيقة ونصفًا.';

  @override
  String get reasonNoConnection => 'لا يوجد اتصال بالخادم';

  @override
  String reasonServerCode(String code) {
    return 'ردّ الخادم بالخطأ $code';
  }

  @override
  String get retry => 'إعادة المحاولة';

  @override
  String setSavedNoRoute(String error) {
    return 'حُفظت القائمة، لكن لم يُضبط مسارها. $error';
  }

  @override
  String get appsReadFailed => 'تعذّرت قراءة قائمة التطبيقات.';

  @override
  String get activityFilterEmpty => 'لا توجد اتصالات لهذا المرشِّح.';

  @override
  String get activityShowAll => 'إظهار الكل';

  @override
  String activityNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count إدخال جديد',
      many: '$count إدخالًا جديدًا',
      few: '$count إدخالات جديدة',
      two: 'إدخالان جديدان',
      one: 'إدخال جديد واحد',
      zero: 'لا إدخالات جديدة',
    );
    return '$_temp0';
  }

  @override
  String activityCut(int count) {
    return 'تُعرض آخر الإدخالات: $count';
  }

  @override
  String activityAppsCut(int count) {
    return 'تُعرض التطبيقات الأكثر استهلاكًا للبيانات: $count';
  }

  @override
  String keyValidUntil(String time) {
    return 'صالح حتى $time';
  }

  @override
  String get keyExpired =>
      'انتهت صلاحية هذا المفتاح. أغلق النافذة وأنشئ مفتاحًا جديدًا.';

  @override
  String get ruleGroupGone => 'أُزيلت المجموعة';
}
