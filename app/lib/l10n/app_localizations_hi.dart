// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Hindi (`hi`).
class AppLocalizationsHi extends AppLocalizations {
  AppLocalizationsHi([String locale = 'hi']) : super(locale);

  @override
  String get appTitle => 'Nearspan';

  @override
  String get navHome => 'होम';

  @override
  String get navDevices => 'डिवाइस';

  @override
  String get navExceptions => 'अपवाद';

  @override
  String get navActivity => 'लॉग';

  @override
  String get navSettings => 'सेटिंग्स';

  @override
  String get stateProtected => 'सुरक्षित';

  @override
  String statePrimarySub(String route) {
    return 'मुख्य रूट · $route';
  }

  @override
  String get stateReserve => 'सुरक्षित · बैकअप';

  @override
  String stateReserveSub(String route, int minutes) {
    return '$route · मुख्य रूट $minutes मिनट से बंद — जाँच जारी';
  }

  @override
  String get stateReconnecting => 'फिर से जुड़ रहा है…';

  @override
  String stateReconnectingSub(int attempt, int seconds) {
    return 'प्रयास $attempt · अगला $seconds सेकंड में';
  }

  @override
  String get stateStarting => 'जुड़ रहा है…';

  @override
  String get stateStartingSub => 'रूट जाँचे जा रहे हैं';

  @override
  String get stateStartingNow => 'VPN शुरू हो रहा है';

  @override
  String get statePinned => 'सुरक्षित · मैन्युअल';

  @override
  String statePinnedSub(String route) {
    return 'रूट $route पिन है';
  }

  @override
  String get stateOff => 'डिस्कनेक्ट';

  @override
  String get stateOffSub => 'VPN चालू करने के लिए कनेक्ट दबाएँ';

  @override
  String get connect => 'कनेक्ट करें';

  @override
  String get disconnect => 'डिस्कनेक्ट करें';

  @override
  String get routesTitle => 'रूट';

  @override
  String get routesAuto => 'ऑटो · प्राथमिकता से';

  @override
  String get routesPinnedHint => 'मैन्युअल रूप से पिन';

  @override
  String get routeActive => 'सक्रिय';

  @override
  String get routeReady => 'तैयार';

  @override
  String get routeDown => 'बंद';

  @override
  String get routeChecking => 'जाँच';

  @override
  String get routeIdle => 'निष्क्रिय';

  @override
  String get routePin => 'पिन करें';

  @override
  String get routeUnpin => 'ऑटो पर लौटें';

  @override
  String get routeSwitchHint => 'इस रूट पर जाएँ';

  @override
  String latencyMs(int ms) {
    return '$ms मि.से.';
  }

  @override
  String get statVpn => 'VPN से';

  @override
  String get statDirect => 'सीधे';

  @override
  String get statMesh => 'डिवाइसों के बीच';

  @override
  String get statWindow => 'पिछले 24 घंटों में';

  @override
  String get quickAddTitle => 'साइट या ऐप को सीधे भेजें';

  @override
  String get quickAddHint => 'डोमेन, लिंक, IP या ऐप (.exe)';

  @override
  String get add => 'जोड़ें';

  @override
  String ruleAdded(String value, String action) {
    return 'हो गया: $value → $action';
  }

  @override
  String get recentEvents => 'हाल की घटनाएँ';

  @override
  String get openActivity => 'लॉग खोलें';

  @override
  String get noEvents => 'अभी सब ठीक है';

  @override
  String eventSwitched(String from, String to) {
    return 'बदला गया: $from → $to';
  }

  @override
  String get eventAllDown => 'कोई रूट जवाब नहीं दे रहा — फिर से जुड़ रहे हैं';

  @override
  String get eventRefresh => 'सर्वर से सेटिंग्स अपडेट हो रही हैं';

  @override
  String get eventNetwork => 'नेटवर्क बदला — रूट फिर से जाँचे जा रहे हैं';

  @override
  String get coreNotRunningTitle => 'Nearspan सेवा नहीं चल रही';

  @override
  String get coreNotRunningBody =>
      'ऐप क्लाइंट कोर तक नहीं पहुँच पा रहा। Nearspan सेवा शुरू करें और कुछ सेकंड रुकें।';

  @override
  String get coreNotAnsweringTitle => 'Nearspan सेवा जवाब नहीं दे रही';

  @override
  String get coreNotAnsweringBody =>
      'सेवा चल रही है पर अपनी स्थिति नहीं बता रही, इसलिए स्क्रीन पर दिखी जानकारी पुरानी हो सकती है। Nearspan सेवा या कंप्यूटर को फिर से शुरू करें।';

  @override
  String get stateResetNotice =>
      'सहेजे गए डेटा का कुछ हिस्सा खराब था और पढ़ा नहीं जा सका। Nearspan उसके बिना शुरू हुआ और सहायता के लिए उसकी एक प्रति रख ली। अपनी सेटिंग्स और रूट जाँच लें।';

  @override
  String get exceptionsSubtitle =>
      'क्या सीधे जाता है, VPN से जाता है या ब्लॉक होता है। बाकी सब VPN से जाता है';

  @override
  String get smartFieldLabel => 'अपवाद जोड़ें';

  @override
  String get smartFieldHint => 'लिंक, डोमेन, IP या प्रोग्राम (steam.exe)';

  @override
  String get detectedEmpty => 'प्रकार अपने आप पहचाना जाएगा: साइट, IP या ऐप';

  @override
  String detectedSite(String value) {
    return 'साइट $value और उसके सभी सबडोमेन';
  }

  @override
  String detectedIp(String value) {
    return 'IP पता या सबनेट $value';
  }

  @override
  String detectedApp(String value) {
    return 'ऐप $value';
  }

  @override
  String get detectedNothing =>
      'यह साइट, IP या ऐप जैसा नहीं लगता। उदाहरण: youtube.com, 10.0.0.0/8, steam.exe';

  @override
  String get actionDirect => 'सीधे';

  @override
  String get actionProxy => 'VPN से';

  @override
  String get actionBlock => 'ब्लॉक करें';

  @override
  String get presetsTitle => 'सेट';

  @override
  String get appBypassTitle => 'VPN से बाहर के ऐप';

  @override
  String get appBypassBody =>
      'कुछ ऐप VPN देखकर काम करने से मना कर देते हैं। यहाँ चुने गए ऐप सामान्य नेटवर्क पाते हैं और VPN को नहीं देखते।';

  @override
  String get appBypassPick => 'ऐप चुनें';

  @override
  String get appBypassSearch => 'ऐप खोजें';

  @override
  String presetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count प्रविष्टियाँ',
      one: '$count प्रविष्टि',
    );
    return '$_temp0';
  }

  @override
  String get setsEmpty =>
      'सेट साइटों, पतों और ऐप की एक सूची है जिस पर एक ही कार्रवाई लागू होती है: सीधे, VPN के ज़रिए या ब्लॉक। अभी कोई सेट नहीं है: नया बनाएँ या सेट फ़ाइलें इम्पोर्ट करें।';

  @override
  String get setNew => 'नया सेट';

  @override
  String get setImport => 'इम्पोर्ट';

  @override
  String get setExport => 'एक्सपोर्ट';

  @override
  String get fileTypeAll => 'सभी फ़ाइलें';

  @override
  String get setFromRelay => 'रिले से';

  @override
  String get setMine => 'मेरा सेट';

  @override
  String get setCopy => 'मेरे सेट में कॉपी करें';

  @override
  String get setEditTitle => 'सेट संपादित करें';

  @override
  String get setDelete => 'सेट हटाएँ';

  @override
  String setDeleteTitle(String name) {
    return 'सेट $name हटाएँ?';
  }

  @override
  String get setDeleteBody =>
      'इसकी साइटें और पते सामान्य रूट पर लौट आएँगे। इसे वापस नहीं किया जा सकता। कॉपी रखने के लिए पहले “एक्सपोर्ट” दबाएँ।';

  @override
  String get delete => 'हटाएँ';

  @override
  String get setName => 'नाम';

  @override
  String get setAction => 'कार्रवाई';

  @override
  String get setEntries => 'साइटें, पते और ऐप';

  @override
  String get setEntriesHint => 'हर पंक्ति में एक डोमेन, IP पता या ऐप';

  @override
  String setCount(int count) {
    return 'प्रविष्टियाँ: $count';
  }

  @override
  String setBadLines(String lines) {
    return 'डोमेन, IP पता या ऐप नहीं है, पंक्तियाँ: $lines';
  }

  @override
  String get setNameRequired => 'नाम लिखें';

  @override
  String setNameTooLong(int max) {
    return 'अधिकतम $max अक्षर';
  }

  @override
  String get setEmptyEntries => 'कम से कम एक डोमेन, IP पता या ऐप जोड़ें';

  @override
  String setTooMany(int max) {
    return 'एक सेट में अधिकतम $max प्रविष्टियाँ हो सकती हैं';
  }

  @override
  String errSetLimit(int max) {
    return 'सेटों की अधिकतम संख्या पहले ही हो चुकी है: $max';
  }

  @override
  String errSetTotal(int max) {
    return 'सभी सेटों में मिलाकर अधिकतम $max प्रविष्टियाँ हो सकती हैं';
  }

  @override
  String errSetEntry(String entry) {
    return 'डोमेन, IP पता या ऐप नहीं है: $entry';
  }

  @override
  String get errSetNotFound => 'यह सेट अब मौजूद नहीं है';

  @override
  String get errSetRelayGone => 'रिले पर अब यह सेट नहीं है';

  @override
  String get errSetSchema => 'यह Nearspan सेट फ़ाइल नहीं है';

  @override
  String get errSetId => 'फ़ाइल में सेट की पहचान मान्य नहीं है';

  @override
  String get errSetDuplicate => 'दूसरी फ़ाइल में वही सेट है';

  @override
  String get errSetAction => 'अज्ञात कार्रवाई';

  @override
  String get errSetName => 'नाम 1 से 80 अक्षरों का होना चाहिए';

  @override
  String get errSetFileTooLarge => 'फ़ाइल 2 MB से बड़ी है';

  @override
  String get errSetFileUnreadable => 'फ़ाइल पढ़ी नहीं जा सकती';

  @override
  String get errSetFileJson => 'फ़ाइल खराब है या सेट नहीं है';

  @override
  String get setImportConfirmTitle => 'मौजूदा सेट की जगह नया रखें?';

  @override
  String get setImportConfirmBody =>
      'ये सेट इस डिवाइस पर पहले से हैं। फ़ाइलें इन्हें बदल देंगी:';

  @override
  String get setImportReplace => 'मौजूदा सेट की जगह रखें';

  @override
  String setImportSummary(int added, int updated, int skipped) {
    return 'जोड़े गए: $added। अपडेट किए गए: $updated। छोड़े गए: $skipped।';
  }

  @override
  String get setImportNone => 'कोई सेट फ़ाइल नहीं मिली';

  @override
  String setExportDone(int count) {
    return 'सहेजी गई फ़ाइलें: $count';
  }

  @override
  String setCopied(String name) {
    return 'आपके सेट में कॉपी किया गया: $name';
  }

  @override
  String get routeSetBody => 'इस सेट की साइटें इस रूट से जाती हैं।';

  @override
  String get yourRules => 'आपके नियम';

  @override
  String get noRules => 'अभी आपके अपने नियम नहीं हैं';

  @override
  String removeRule(String value) {
    return 'नियम $value हटाएँ';
  }

  @override
  String get kindSite => 'साइट';

  @override
  String get kindIp => 'IP';

  @override
  String get kindApp => 'ऐप';

  @override
  String get activitySubtitle =>
      'कौन-सा ऐप कहाँ जाता है, किस रास्ते से और क्यों';

  @override
  String get live => 'लाइव';

  @override
  String get filterAll => 'सभी';

  @override
  String get viewConnections => 'कनेक्शन';

  @override
  String get viewApps => 'ऐप के अनुसार';

  @override
  String get pathDirect => 'सीधे';

  @override
  String get pathMesh => 'डिवाइसों के बीच';

  @override
  String pathVpn(String route) {
    return 'VPN · $route';
  }

  @override
  String get whyDefault =>
      'डिफ़ॉल्ट नियम: अपवादों के अलावा सब कुछ VPN से जाता है';

  @override
  String whyRule(String rule) {
    return 'लागू नियम: $rule';
  }

  @override
  String get inProgress => 'जारी';

  @override
  String get unknownApp => 'सिस्टम';

  @override
  String get noConnections => 'अभी कोई कनेक्शन नहीं';

  @override
  String sendDirect(String dest) {
    return '$dest को सीधे भेजें';
  }

  @override
  String sendVpn(String dest) {
    return '$dest को VPN से भेजें';
  }

  @override
  String get privacyNote => 'लॉग केवल इसी डिवाइस पर 24 घंटे तक रहता है।';

  @override
  String get devicesSubtitle => 'आपका निजी नेटवर्क';

  @override
  String thisDevice(String name) {
    return 'यह कंप्यूटर · $name';
  }

  @override
  String get allowRdp => 'इस पीसी पर कनेक्शन की अनुमति दें';

  @override
  String get allowRdpBody =>
      'RDP से, केवल आपके डिवाइसों से। पोर्ट इंटरनेट और लोकल नेटवर्क के लिए बंद रहता है।';

  @override
  String get settingsLanguage => 'भाषा';

  @override
  String get languageSystem => 'सिस्टम के अनुसार';

  @override
  String get settingsAppearance => 'रूप-रंग';

  @override
  String get themeModeLabel => 'थीम';

  @override
  String get themeSystem => 'सिस्टम के अनुसार';

  @override
  String get themeDark => 'डार्क';

  @override
  String get themeLight => 'लाइट';

  @override
  String get paletteLabel => 'पैलेट';

  @override
  String get killSwitch => 'किल स्विच';

  @override
  String get killSwitchBody =>
      'सभी रूट बंद हों तो VPN लौटने तक इंटरनेट बंद रहता है। लोकल नेटवर्क और RDP चलते रहते हैं। बंद करने पर तब तक ट्रैफ़िक बिना सुरक्षा के सीधे जाता है।';

  @override
  String version(String version) {
    return 'संस्करण $version';
  }

  @override
  String get welcomeTitle => 'स्वागत है';

  @override
  String get welcomeBody =>
      'भाषा चुनें। इसे सेटिंग्स में कभी भी बदला जा सकता है।';

  @override
  String get next => 'आगे';

  @override
  String get back => 'पीछे';

  @override
  String get enrollTitle => 'इस डिवाइस को अपने रिले में जोड़ें';

  @override
  String get enrollBody =>
      'अपने रिले सर्वर का पता और कनेक्शन कुंजी डालें। दोनों रिले के पैनल से या Nearspan वाले आपके किसी भी डिवाइस से मिलते हैं: डिवाइस → डिवाइस जोड़ें। दोनों वाला लिंक चिपकाने से दोनों फ़ील्ड एक साथ भर जाते हैं।';

  @override
  String get enrollButton => 'रिले में जोड़ें';

  @override
  String get doneTitle => 'सब तैयार है';

  @override
  String get doneBody => 'डिवाइस जुड़ गया। रूट अपने आप सेट हो गए हैं।';

  @override
  String get startUsing => 'कनेक्ट करें';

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
    return '$total में से $online ऑनलाइन';
  }

  @override
  String get meshStopped =>
      'निजी नेटवर्क बंद है: आपके डिवाइस इस पीसी तक नहीं पहुँच सकते।';

  @override
  String get deviceOnline => 'ऑनलाइन';

  @override
  String get deviceOffline => 'ऑफ़लाइन';

  @override
  String get deviceThis => 'यह पीसी';

  @override
  String pathDirectMs(int ms) {
    return 'सीधे · $ms मि.से.';
  }

  @override
  String pathRelayMs(String relay, int ms) {
    return '$ms मि.से. · रिले से ($relay)';
  }

  @override
  String pathFailed(String error) {
    return 'कनेक्शन नहीं: $error';
  }

  @override
  String get checkPath => 'कनेक्शन जाँचें';

  @override
  String get connectRdp => 'कनेक्ट करें';

  @override
  String get rdpOn => 'चालू · पोर्ट केवल आपके डिवाइसों के लिए खुला है';

  @override
  String rdpPeerSignIn(String user) {
    return 'साइन इन: $user और उस Windows खाते का पासवर्ड (PIN काम नहीं करेगा)';
  }

  @override
  String get rdpPeerSignInUnknown =>
      'साइन इन: उस कंप्यूटर का Windows खाता और उसका पासवर्ड (PIN काम नहीं करेगा)';

  @override
  String get rdpPeerNotReady =>
      'यह पीसी कनेक्शन स्वीकार नहीं करता। उस पर: Nearspan → डिवाइस → “इस पीसी पर कनेक्शन की अनुमति दें”।';

  @override
  String rdpPeerNoPassword(String user) {
    return 'खाते $user का कोई पासवर्ड नहीं है: Windows उसे दूर से साइन इन नहीं करने देगा। उस कंप्यूटर पर पासवर्ड सेट करें।';
  }

  @override
  String get rdpNoPassword =>
      'आपके Windows खाते का कोई पासवर्ड नहीं है: इससे दूर से साइन इन नहीं हो सकता। Windows सेटिंग्स में पासवर्ड सेट करें।';

  @override
  String get rdpOff => 'बंद · इस पीसी से कोई कनेक्ट नहीं कर सकता';

  @override
  String rdpUnsupported(String edition) {
    return 'Windows $edition आने वाले RDP कनेक्शन स्वीकार नहीं करता। इस पीसी से आप दूसरों से कनेक्ट कर सकते हैं।';
  }

  @override
  String get rdpBuiltinOpen =>
      'Windows के अंतर्निहित नियम किसी भी पते से RDP आने देते हैं, केवल आपके डिवाइसों से नहीं।';

  @override
  String get rdpCloseBuiltin => 'केवल मेरे डिवाइस की अनुमति दें';

  @override
  String get rdpSignInHint =>
      'अपने Windows खाते के पासवर्ड से साइन इन करें: RDP के लिए PIN काम नहीं करता।';

  @override
  String get enrollCodeLabel => 'कनेक्शन कुंजी';

  @override
  String get enrollServerLabel => 'सर्वर का पता';

  @override
  String get enrollServerRequired => 'सर्वर का पता डालें';

  @override
  String get enrollKeyRequired => 'कनेक्शन कुंजी डालें';

  @override
  String get errInvalidCode =>
      'कनेक्शन कुंजी गलत है या समाप्त हो गई — नई कुंजी लें';

  @override
  String errKeyNotOnServer(String server) {
    return 'कनेक्शन कुंजी $server पर काम नहीं आई: यह गलत है, समाप्त हो गई है या किसी दूसरे सर्वर ने दी है। पता और कुंजी जाँचें या नई कुंजी लें।';
  }

  @override
  String errServerUnreachable(String server) {
    return '$server तक नहीं पहुँच पा रहे। पता और इंटरनेट जाँचें और फिर से कोशिश करें।';
  }

  @override
  String get errInvalidServer =>
      'यह सर्वर का पता नहीं है। डोमेन नाम या IP पता डालें, जैसे relay.example.com।';

  @override
  String get errInvalidLink =>
      'लिंक में एक अमान्य पता है। लिंक फिर से कॉपी करें या सर्वर का पता और कुंजी खुद डालें।';

  @override
  String get linkEnrolledTitle => 'यह डिवाइस पहले से जुड़ा है';

  @override
  String linkEnrolledBody(String server) {
    return 'यह रिले $server से जुड़ा है, इसलिए लिंक का उपयोग नहीं हुआ और कुछ नहीं बदला। इस डिवाइस को दूसरे रिले पर ले जाने के लिए पहले सेटिंग्स में “रिले हटाएँ” दबाएँ, फिर लिंक दोबारा खोलें।';
  }

  @override
  String get linkUnreadable =>
      'इस लिंक से कनेक्ट नहीं किया जा सकता। रिले के पैनल से लिंक फिर से कॉपी करें या सर्वर का पता और कुंजी खुद डालें।';

  @override
  String get errRateLimited => 'बहुत अधिक प्रयास — 15 मिनट प्रतीक्षा करें';

  @override
  String get errInactive => 'खाता सक्रिय नहीं है — व्यवस्थापक से संपर्क करें';

  @override
  String get errDeviceLimit =>
      'डिवाइस सीमा पूरी हो गई — पैनल में पुराना डिवाइस हटाएँ';

  @override
  String get errPanelUnavailable =>
      'सर्वर तक नहीं पहुँच पा रहे — इंटरनेट जाँचें और फिर से कोशिश करें';

  @override
  String get errRevoked =>
      'यह डिवाइस हटा दिया गया है। फिर से जोड़ने के लिए नई कनेक्शन कुंजी डालें।';

  @override
  String errGeneric(String error) {
    return 'नहीं हो सका: $error';
  }

  @override
  String get addDevice => 'डिवाइस जोड़ें';

  @override
  String get addDeviceTitle => 'नए डिवाइस के लिए कनेक्शन कुंजी';

  @override
  String get addDeviceBody =>
      'नए डिवाइस पर Nearspan इंस्टॉल करें और सर्वर का पता और यह कुंजी डालें, या वहाँ लिंक चिपकाएँ। कुंजी एक बार काम करती है और 10 मिनट में समाप्त हो जाती है।';

  @override
  String get copyServer => 'सर्वर का पता कॉपी करें';

  @override
  String get copyKey => 'कुंजी कॉपी करें';

  @override
  String get close => 'बंद करें';

  @override
  String get dialogUnsavedTitle => 'सहेजे बिना बंद करें?';

  @override
  String get dialogUnsavedBody => 'इस विंडो में आपने जो लिखा है, वह मिट जाएगा।';

  @override
  String get dialogUnsavedKeep => 'लिखना जारी रखें';

  @override
  String get dialogUnsavedDiscard => 'सहेजे बिना बंद करें';

  @override
  String get refreshConfig => 'सर्वर से सेटिंग्स अपडेट करें';

  @override
  String get configUpdated => 'सेटिंग्स अपडेट हो गईं';

  @override
  String get configUnchanged => 'सेटिंग्स पहले से अद्यतित हैं';

  @override
  String get enterNewCode => 'नई कनेक्शन कुंजी डालें';

  @override
  String deviceIdentity(String id, String server) {
    return 'डिवाइस $id · $server';
  }

  @override
  String get stateRetrying => 'कनेक्शन नहीं';

  @override
  String stateRetryingSub(int seconds) {
    return '$seconds से. में फिर कोशिश';
  }

  @override
  String get autoConnect => 'अपने-आप कनेक्ट करें';

  @override
  String get autoConnectBody =>
      'कंप्यूटर चालू होने पर और गड़बड़ी के बाद Nearspan खुद कनेक्ट हो जाएगा';

  @override
  String get launchAtLogin => 'साइन इन करने पर ट्रे में शुरू करें';

  @override
  String get launchAtLoginBody =>
      'कंप्यूटर में साइन इन करने पर Nearspan ट्रे के आइकन में छोटा होकर शुरू होता है।';

  @override
  String get customRoutesTitle => 'आपके अपने रूट';

  @override
  String get customRoutesBody =>
      'अगर रिले के रूट उपलब्ध न हों (जैसे व्हाइटलिस्ट में), Nearspan आपके रूट पर चला जाएगा। लिंक, कुंजी, कॉन्फ़िग या सदस्यता URL चिपकाएँ।';

  @override
  String get customRoutesHint => 'vless://… या https://…/sub';

  @override
  String customRoutesAdded(int count) {
    return 'जोड़े गए रूट: $count';
  }

  @override
  String get customRoutesEmpty =>
      'आपका कोई रूट नहीं — सिर्फ़ रिले के रूट इस्तेमाल होते हैं';

  @override
  String get routeCustomBadge => 'आपका';

  @override
  String get subscriptionsTitle => 'सदस्यताएँ';

  @override
  String subscriptionInfo(int count, String time) {
    return 'रूट: $count · अपडेट $time';
  }

  @override
  String subscriptionError(String error) {
    return 'अपडेट नहीं हो सका: $error';
  }

  @override
  String get refreshSubscriptions => 'सदस्यताएँ अपडेट करें';

  @override
  String get remove => 'हटाएँ';

  @override
  String detectedMany(int count) {
    return 'पहचानी गईं: $count';
  }

  @override
  String detectedSkipped(int count) {
    return 'पहचानी नहीं गईं: $count';
  }

  @override
  String rulesAdded(int count, String action) {
    return 'हो गया: $count → $action';
  }

  @override
  String get smartFieldBulkHint =>
      'पूरी सूची एक साथ चिपका सकते हैं — कॉमा, स्पेस या नई लाइन से अलग करके';

  @override
  String get rdpSetup => 'रिमोट एक्सेस सेट करें';

  @override
  String get rdpSetupBody =>
      'एक क्लिक में: रिमोट डेस्कटॉप और NLA चालू, सेवा शुरू, फ़ायरवॉल सिर्फ़ आपके डिवाइसों के लिए खुला और आपके खाते को साइन इन की अनुमति।';

  @override
  String get rdpRepair => 'सेटअप ठीक करें';

  @override
  String get rdpTurnOff => 'एक्सेस बंद करें';

  @override
  String get rdpDone => 'हो गया — अब आपके डिवाइस इस पीसी से जुड़ सकते हैं';

  @override
  String get rdpCheckEnabled => 'रिमोट डेस्कटॉप चालू है';

  @override
  String get rdpCheckNla => 'NLA चालू है';

  @override
  String get rdpCheckService => 'रिमोट डेस्कटॉप सेवा चल रही है';

  @override
  String get rdpCheckFirewall => 'फ़ायरवॉल: RDP सिर्फ़ आपके डिवाइसों से';

  @override
  String get rdpCheckPing => 'फ़ायरवॉल: आपके डिवाइसों से ping';

  @override
  String rdpCheckUser(String user) {
    return 'खाता $user साइन इन कर सकता है';
  }

  @override
  String get rdpCheckListening => 'पोर्ट 3389 कनेक्शन ले रहा है';

  @override
  String get errNeedsAdmin =>
      'एडमिनिस्ट्रेटर अधिकार चाहिए। Nearspan फिर से इंस्टॉल करें — उसकी सेवा सेटअप खुद कर देगी।';

  @override
  String get meshAlways => 'निजी नेटवर्क हमेशा चालू';

  @override
  String get meshAlwaysBody =>
      'VPN बंद होने पर भी आपके डिवाइस इस पीसी तक पहुँच सकते हैं';

  @override
  String get stateOffMeshSub => 'VPN बंद · निजी नेटवर्क चालू, RDP उपलब्ध';

  @override
  String stateRetryingMeshSub(int seconds) {
    return '$seconds से. में फिर कोशिश · RDP उपलब्ध';
  }

  @override
  String get settingsConnection => 'कनेक्शन';

  @override
  String get settingsDevice => 'यह डिवाइस';

  @override
  String get meshNeedsLogin =>
      'यह डिवाइस निजी नेटवर्क से साइन आउट हो गया: नई कनेक्शन कुंजी डालें।';

  @override
  String get backToApp => 'ऐप पर वापस जाएँ';

  @override
  String get errVpnPermission =>
      'कनेक्ट करने के लिए Android को VPN अनुमति चाहिए। फिर से कनेक्ट दबाएँ और अनुमति दें।';

  @override
  String rdpPhoneTitle(String name) {
    return '$name से कनेक्ट करें';
  }

  @override
  String get rdpPhoneSteps =>
      'पता कॉपी हो जाएगा। Windows App में “+” → “PC जोड़ें” दबाएँ, पता चिपकाएँ और Windows खाते के पासवर्ड से साइन इन करें (PIN काम नहीं करेगा)। सिर्फ़ एक बार: फिर PC सूची में रहेगा।';

  @override
  String get rdpPhoneOpen => 'पता कॉपी करें और Windows App खोलें';

  @override
  String get diagnostics => 'निदान';

  @override
  String get diagnosticsBody =>
      'समस्याओं की जाँच के लिए कोर का लॉग। इसमें पते और रूट हैं, पर पासवर्ड या कुंजियाँ नहीं।';

  @override
  String get showLog => 'लॉग दिखाएँ';

  @override
  String get copyLog => 'लॉग कॉपी करें';

  @override
  String get copied => 'कॉपी हो गया';

  @override
  String get agentsTitle => 'AI एजेंट';

  @override
  String get agentsBody =>
      'एजेंट VPN की स्थिति, रूट, कनेक्शन लॉग, डिवाइस और अपवाद देख सकते हैं; बदलाव की अनुमति हो तो वे रूट पिन भी कर सकते हैं और अपवाद व नियम सेट संभाल सकते हैं। जो एजेंट इस कंप्यूटर पर प्रोग्राम चलाता है, वह सीधे कोर तक पहुँच सकता है, इसलिए केवल भरोसेमंद एजेंट ही जोड़ें।';

  @override
  String get agentsDesktopHint =>
      'Settings → Developer → Edit Config में यह चिपकाएँ, फिर ऐप दोबारा शुरू करें।';

  @override
  String get agentsCodeHint => 'इसे PowerShell में चलाएँ।';

  @override
  String get agentsCopy => 'कॉपी करें';

  @override
  String stateBlockingSub(int seconds) {
    return 'VPN लौटने तक · $seconds सेकंड में फिर कोशिश';
  }

  @override
  String get stateHeldSub => 'खोलने के लिए “डिस्कनेक्ट करें” दबाएँ';

  @override
  String killSwitchFailed(String error) {
    return 'किल स्विच चालू नहीं हो सका: $error';
  }

  @override
  String get trayOpen => 'Nearspan खोलें';

  @override
  String get trayQuit => 'ऐप बंद करें (VPN चलता रहेगा)';

  @override
  String stateFailOpenSub(int seconds) {
    return 'ट्रैफ़िक सीधे जा रहा है (किल स्विच बंद) · $seconds सेकंड में फिर जाँच';
  }

  @override
  String get stateStuck => 'VPN शुरू नहीं हो पा रहा';

  @override
  String get stateStuckSub => 'नेटवर्क एडेप्टर व्यस्त है, रीस्टार्ट ज़रूरी है';

  @override
  String get adapterStuckTitle => 'रीस्टार्ट से ठीक हो जाएगा';

  @override
  String get adapterStuckBody =>
      'सिस्टम पिछले कनेक्शन का नेटवर्क एडेप्टर नहीं छोड़ रहा, इसलिए VPN शुरू नहीं हो पा रहा।';

  @override
  String get adapterStuckHeld =>
      'रीस्टार्ट होने तक किल स्विच इंटरनेट रोके रखेगा।';

  @override
  String get notRecoveringTitle => 'VPN अपने आप ठीक नहीं हुआ';

  @override
  String get notRecoveringBody =>
      'सर्वर जवाब दे रहा है, पर VPN से कुछ नहीं गुज़र रहा। दोबारा कनेक्ट करने से फ़ायदा नहीं हुआ। कंप्यूटर रीस्टार्ट करके देखें।';

  @override
  String get updateRestartTitle =>
      'अपडेट पूरा करने के लिए कंप्यूटर रीस्टार्ट करें';

  @override
  String get updateRestartBody =>
      'Nearspan का पिछला संस्करण बंद नहीं हुआ। नया संस्करण रीस्टार्ट के बाद चलेगा; तब तक VPN और निजी नेटवर्क बंद हैं।';

  @override
  String get restartComputer => 'रीस्टार्ट करें';

  @override
  String get openWithoutVpn => 'VPN के बिना इंटरनेट खोलें';

  @override
  String get restartConfirmTitle => 'कंप्यूटर रीस्टार्ट करें?';

  @override
  String get restartConfirmBody =>
      'पहले खुले प्रोग्रामों में अपना काम सहेजें: वे बंद हो जाएँगे।';

  @override
  String get restartFailed =>
      'रीस्टार्ट शुरू नहीं हुआ। स्टार्ट मेन्यू से कंप्यूटर रीस्टार्ट करें।';

  @override
  String get stateNoDns => 'साइटें नहीं खुल रहीं';

  @override
  String stateNoDnsSub(String route) {
    return '$route जवाब दे रहा है, लेकिन साइटों के नाम हल नहीं हो रहे';
  }

  @override
  String get updatesTitle => 'अपडेट';

  @override
  String get updateChecking => 'अपडेट जाँच रहे हैं…';

  @override
  String updateDownloading(String version, int percent) {
    return 'संस्करण $version डाउनलोड हो रहा है · $percent%';
  }

  @override
  String updateReady(String version) {
    return 'संस्करण $version तैयार है';
  }

  @override
  String updateInstalling(String version) {
    return '$version इंस्टॉल हो रहा है: ऐप फिर से शुरू होगा';
  }

  @override
  String updateFailed(String error) {
    return 'अपडेट नहीं हो सका: $error';
  }

  @override
  String get updateOffline =>
      'अपडेट सर्वर से संपर्क नहीं हो सका। Nearspan बाद में फिर कोशिश करेगा।';

  @override
  String get updateUpToDate => 'आपके पास नवीनतम संस्करण है';

  @override
  String get updateDevBuild => 'डेवलपमेंट बिल्ड: अपडेट बंद हैं';

  @override
  String get updateCheck => 'जाँचें';

  @override
  String get updateInstall => 'इंस्टॉल करें';

  @override
  String updateInstallVersion(String version) {
    return 'अपडेट $version इंस्टॉल करें';
  }

  @override
  String get updateBeta => 'बीटा संस्करण';

  @override
  String get updateBetaBody => 'नए संस्करण सबसे पहले पाएँ';

  @override
  String get shareStats => 'उपयोग के आंकड़े भेजें';

  @override
  String get shareStatsBody =>
      'संस्करण, सिस्टम, लॉन्च और सत्र की अवधि। फ़ाइलें, नाम और पते नहीं।';

  @override
  String get installIdLabel => 'इंस्टॉल नंबर';

  @override
  String get installIdHint =>
      'अगर आप डेटा हटाने का अनुरोध करते हैं, तो स्टूडियो इसी नंबर से इस इंस्टॉल का डेटा खोजता है।';

  @override
  String get installIdOld => 'पिछला इंस्टॉल नंबर';

  @override
  String installIdOldHint(String email) {
    return 'पहले भेजा गया डेटा हटवाने के लिए यह नंबर $email पर भेजें। बाद में यह यहां नहीं दिखेगा।';
  }

  @override
  String get installIdCopied => 'नंबर कॉपी हो गया';

  @override
  String get serverReports => 'सर्वर को कनेक्शन की स्थिति भेजें';

  @override
  String get serverReportsBody =>
      'हर 15 मिनट में डिवाइस Relay सर्वर को बताता है कि कौन-से रूट जवाब दे रहे हैं और कितनी तेज़ी से। साइटों के पते, ट्रैफ़िक की मात्रा और आपके अपने रूट के पते नहीं भेजे जाते।';

  @override
  String get consentTitle => 'Nearspan को बेहतर बनाने में मदद करेंगे?';

  @override
  String get consentBody =>
      'Nearspan स्टूडियो को गुमनाम आंकड़े भेज सकता है: संस्करण, सिस्टम, लॉन्च और सत्र की अवधि। फ़ाइलें, नाम और पते कभी नहीं भेजे जाते। आप इसे सेटिंग्स → गोपनीयता में बदल सकते हैं।';

  @override
  String get consentUpdates =>
      'अपडेट की जांच अलग से चलती है और संस्करण, सिस्टम और एक रैंडम इंस्टॉल नंबर भेजती है।';

  @override
  String get consentYes => 'आंकड़े भेजें';

  @override
  String get consentNo => 'न भेजें';

  @override
  String get settingsPrivacy => 'गोपनीयता';

  @override
  String get errInstallPermission =>
      'Nearspan को ऐप इंस्टॉल करने की अनुमति दें (स्क्रीन खुली है), फिर से “इंस्टॉल करें” दबाएँ';

  @override
  String get save => 'सहेजें';

  @override
  String get routesDragHint => 'प्राथमिकता बदलने के लिए नंबर खींचें';

  @override
  String routesDownGroup(int count) {
    return 'जवाब नहीं ($count): जवाब मिलते ही अपनी जगह लौटेंगे';
  }

  @override
  String routesShowAll(int count) {
    return 'सभी रूट दिखाएँ ($count)';
  }

  @override
  String get routesShowFewer => 'कम दिखाएँ';

  @override
  String get networkTitle => 'निजी नेटवर्क';

  @override
  String get networkBody =>
      'एक नेटवर्क के डिवाइस एक-दूसरे को देखते हैं: पोर्ट फ़ॉरवर्डिंग के बिना, VPN बंद होने पर भी RDP चलता है।';

  @override
  String get networkRelay => 'Nearspan Relay';

  @override
  String get networkHeadscale => 'अपना Headscale';

  @override
  String get networkTailscale => 'Tailscale';

  @override
  String get networkNone => 'निजी नेटवर्क नहीं';

  @override
  String get networkRelayBody =>
      'आपके रिले का नेटवर्क: कनेक्शन कुंजी से जोड़े गए सभी डिवाइस और पैनल के फ़ोल्डर इसमें हैं।';

  @override
  String get networkHeadscaleBody =>
      'आपका Headscale सर्वर: उसका पता और इस डिवाइस के लिए कुंजी (preauth key) डालें।';

  @override
  String get networkTailscaleBody =>
      'आधिकारिक Tailscale: «जुड़ें» के बाद ब्राउज़र में अपने खाते से साइन इन करें।';

  @override
  String get networkNoneBody =>
      'सिर्फ़ VPN: दूसरे डिवाइस इससे RDP से नहीं जुड़ पाएँगे।';

  @override
  String get headscaleUrl => 'Headscale का पता';

  @override
  String get headscaleKey => 'डिवाइस कुंजी (preauth key)';

  @override
  String get headscaleKeyHint =>
      'सर्वर पर: headscale preauthkeys create --user <नाम>';

  @override
  String get networkJoin => 'जुड़ें';

  @override
  String get networkJoined => 'जुड़ा हुआ';

  @override
  String get tailscaleSignIn => 'Tailscale में साइन इन करें';

  @override
  String get tailscaleSignInBody =>
      'ब्राउज़र में साइन इन करें, डिवाइस नेटवर्क से जुड़ जाएगा';

  @override
  String networkOnline(String name) {
    return 'नेटवर्क $name चालू है';
  }

  @override
  String get networkUnnamed => 'निजी नेटवर्क चालू है';

  @override
  String get networkConnecting => 'नेटवर्क से जुड़ रहे हैं…';

  @override
  String get meshNeedsSignIn =>
      'नेटवर्क दोबारा साइन इन करने या नई कुंजी डालने को कह रहा है।';

  @override
  String get devicesSearch => 'डिवाइस खोजें';

  @override
  String get foldersRelay => 'रिले के फ़ोल्डर';

  @override
  String get foldersLocal => 'मेरे फ़ोल्डर';

  @override
  String get folderNew => 'नया फ़ोल्डर';

  @override
  String get folderName => 'फ़ोल्डर का नाम';

  @override
  String get folderRename => 'नाम बदलें';

  @override
  String get folderDelete => 'फ़ोल्डर हटाएँ';

  @override
  String get folderNone => 'बिना फ़ोल्डर';

  @override
  String get moveToFolder => 'फ़ोल्डर में ले जाएँ';

  @override
  String get relayNotConnected =>
      'Nearspan Relay जुड़ा नहीं है: VPN आपके अपने सर्वर इस्तेमाल करता है।';

  @override
  String get relayConnect => 'रिले से जोड़ें';

  @override
  String get chooseTitle => 'कैसे जुड़ें?';

  @override
  String get chooseBody =>
      'किसी से भी शुरू करें; बाकी बाद में सेटिंग्स में जोड़ें।';

  @override
  String get chooseRelay => 'Nearspan Relay सर्वर';

  @override
  String get chooseRelayBody =>
      'सर्वर के पते और एक बार की कनेक्शन कुंजी से पैनल का VPN, अपवाद और निजी नेटवर्क';

  @override
  String get chooseServer => 'अपना सर्वर';

  @override
  String get chooseServerBody =>
      'लिंक या कुंजी: VLESS, Hysteria, Trojan, VMess, TUIC, WireGuard, AmneziaWG';

  @override
  String get chooseNetwork => 'सिर्फ़ निजी नेटवर्क';

  @override
  String get chooseNetworkBody =>
      'अपना Headscale या Tailscale: VPN के बिना डिवाइसों के बीच RDP';

  @override
  String get serverTitle => 'सर्वर जोड़ें';

  @override
  String get serverBody =>
      'लिंक (vless://, hy2://, trojan://, vmess://, tuic://, ss://…), Amnezia कुंजी (vpn://), WireGuard या AmneziaWG कॉन्फ़िग, sing-box, Hiddify, Xray या Clash कॉन्फ़िग, या सदस्यता URL चिपकाएँ।';

  @override
  String get serverField => 'लिंक, कुंजी या कॉन्फ़िग';

  @override
  String get serverAdd => 'जोड़ें';

  @override
  String get serverNothingFound =>
      'इस टेक्स्ट में कोई इस्तेमाल लायक सर्वर नहीं है।';

  @override
  String get errNoRoutes =>
      'पहले सर्वर जोड़ें: कनेक्शन कुंजी से रिले या अपना लिंक।';

  @override
  String get noRoutesHint =>
      'VPN चालू करने के लिए सर्वर जोड़ें: अपना लिंक या कनेक्शन कुंजी से रिले।';

  @override
  String get addServer => 'सर्वर जोड़ें';

  @override
  String get routesEmpty =>
      'अभी कोई रूट नहीं। अपना सर्वर जोड़ें या कनेक्शन कुंजी से Nearspan Relay जोड़ें।';

  @override
  String get leaveRelay => 'रिले हटाएँ';

  @override
  String get leaveRelayTitle => 'Nearspan Relay हटाएँ?';

  @override
  String get leaveRelayBody =>
      'रिले के रूट, नियम सेट और निजी नेटवर्क इस डिवाइस से हट जाएँगे। आपके सर्वर और नेटवर्क बने रहेंगे। नई कनेक्शन कुंजी से फिर जोड़ सकते हैं।';

  @override
  String get workWithoutRelay => 'रिले के बिना जारी रखें';

  @override
  String get networkTurnOff => 'निजी नेटवर्क बंद करें';

  @override
  String get networkIsOff => 'निजी नेटवर्क बंद है';

  @override
  String get signInPage => 'साइन-इन पेज खोलें';

  @override
  String get errRoutesUnrecognized =>
      'कोई रूट नहीं मिला। ये चलते हैं: लिंक (vless://, vmess://, trojan://, hy2://, ss://, tuic://…), sing-box, Hiddify, Xray या Clash कॉन्फ़िग, WireGuard या AmneziaWG कॉन्फ़िग, सदस्यता URL, और प्रॉक्सी: socks5://, http://, https:// या host:port:login:password जैसी पंक्ति।';

  @override
  String errRouteInvalid(String detail) {
    return 'रूट पहचाना गया, लेकिन इस्तेमाल नहीं किया जा सकता: $detail';
  }

  @override
  String get errRoutesLimit =>
      'अपने रूट ज़्यादा से ज़्यादा 32 हो सकते हैं। कुछ हटाकर फिर कोशिश करें।';

  @override
  String get share => 'साझा करें';

  @override
  String get shareRouteTitle => 'रूट साझा करें';

  @override
  String get shareSubscriptionTitle => 'सदस्यता साझा करें';

  @override
  String get shareSecretWarning =>
      'लिंक में सर्वर की एक्सेस कुंजी है। जिसे भी यह मिलेगा, वह आपके खर्च पर सर्वर इस्तेमाल कर सकेगा। केवल भरोसेमंद लोगों को भेजें।';

  @override
  String get shareQrHint =>
      'दूसरे डिवाइस पर ऐप से कोड स्कैन करें, या लिंक कॉपी करके वहाँ चिपकाएँ।';

  @override
  String get shareQrTooLong =>
      'लिंक QR कोड के लिए बहुत लंबा है — इसे कॉपी करें।';

  @override
  String get shareQrLabel => 'लिंक वाला QR कोड';

  @override
  String get shareCopy => 'लिंक कॉपी करें';

  @override
  String get routeBroken => 'त्रुटि है';

  @override
  String get routeServicesBadge => 'केवल चुनी हुई सेवाओं के लिए';

  @override
  String get routeViaVpn => 'VPN के ज़रिए';

  @override
  String get routeDirectly => 'सीधे';

  @override
  String get routeUse => 'रूट किस काम का है';

  @override
  String get routeServicesOnly => 'केवल चुनी हुई सेवाओं के लिए';

  @override
  String get routeServicesOnlyBody =>
      'यह रूट अपने-आप होने वाले बदलाव में शामिल नहीं होता: इससे वही ट्रैफ़िक जाता है जो आप इसे सौंपते हैं। इस तरह ख़रीदा हुआ प्रॉक्सी पूरे ट्रैफ़िक पर ख़र्च नहीं होगा।';

  @override
  String get routeThroughVpn => 'इससे VPN के ज़रिए जुड़ें';

  @override
  String get routeThroughVpnBody =>
      'प्रॉक्सी से कनेक्शन VPN के भीतर जाता है: आपका प्रदाता न प्रॉक्सी देखता है, न उसका पासवर्ड, और उसे ब्लॉक नहीं कर सकता। अगर प्रॉक्सी केवल आपके घर का पता स्वीकार करता है तो इसे बंद करें।';

  @override
  String get routeThroughVpnLocal =>
      'प्रॉक्सी इसी डिवाइस या स्थानीय नेटवर्क पर है: उससे कनेक्शन हमेशा सीधा होता है।';

  @override
  String get exitCheck => 'जाँचें कि साइटें कौन-सा पता देखती हैं';

  @override
  String exitResult(String ip, String country, int ms) {
    return 'साइटों को पता $ip ($country) दिखता है, जवाब $ms ms में';
  }

  @override
  String get exitVpnOff => 'पता जाँचने के लिए VPN चालू करें।';

  @override
  String get exitFailed =>
      'रूट जवाब नहीं दे रहा। पता, उपयोगकर्ता नाम और पासवर्ड जाँचें।';

  @override
  String get proxyAddedForServices =>
      'प्रॉक्सी चुनी हुई सेवाओं के निकास के रूप में जोड़ा गया। सेवाएँ चुनने के लिए उसके पास वाला सेटिंग आइकन दबाएँ।';

  @override
  String get errLastRoute =>
      'जुड़ने के लिए यही एकमात्र रूट है: इसे केवल चुनी हुई सेवाओं के लिए नहीं रखा जा सकता।';

  @override
  String get errBusy => 'प्रतीक्षा करें: पिछली कार्रवाई अभी पूरी नहीं हुई है।';

  @override
  String get ruleRouteAuto => 'VPN का रूट (अपने-आप)';

  @override
  String get ruleRouteLabel => 'किस रूट से';

  @override
  String ruleVia(String route) {
    return '$route के ज़रिए';
  }

  @override
  String get tourWelcomeTitle => 'Nearspan में आपका स्वागत है';

  @override
  String get tourWelcomeBody =>
      'Nearspan आपके कंप्यूटर और फ़ोन को एक निजी नेटवर्क में जोड़ता है और आपका इंटरनेट आपके अपने सर्वर से भेजता है। कुछ मिनट में आप जान जाएँगे कि क्या कहाँ है।';

  @override
  String get tourStart => 'शुरू करें';

  @override
  String get tourSkip => 'छोड़ें';

  @override
  String get tourDone => 'हो गया';

  @override
  String get tourConnectTitle => 'कनेक्शन';

  @override
  String get tourConnectBody =>
      'एक ही बटन सुरक्षा चालू और बंद करता है। इसके चारों ओर का घेरा और नीचे की पंक्ति बताती है कि क्या हो रहा है।';

  @override
  String get tourSettingsTitle => 'सेटिंग्स';

  @override
  String get tourSettingsBody => 'वह सब जो कभी-कभार बदला जाता है।';

  @override
  String get tourConnectPoints =>
      'हरा घेरा: सुरक्षित, ट्रैफ़िक मुख्य रूट से जा रहा है\nपीला: मुख्य रूट जवाब नहीं दे रहा, बैकअप रूट काम कर रहा है\nनीला, घूमते चाप के साथ: कनेक्ट हो रहा है';

  @override
  String get tourRoutesBody =>
      'आपके सर्वर तक कई रास्ते जाते हैं। Nearspan उन्हें जाँचता है और मौजूदा रास्ता जवाब देना बंद करे तो अपने-आप अगले पर चला जाता है।';

  @override
  String get tourRoutesPoints =>
      'किसी रूट पर टैप करें, ऐप उसी पर चला जाएगा; \"ऑटो पर लौटें\" उसके मेनू में है\nक्रम बदलने के लिए नंबर खींचें\nअपने प्रॉक्सी और सदस्यताएँ सेटिंग्स में जोड़ें';

  @override
  String get tourDevicesBody =>
      'आपके कंप्यूटर और फ़ोन एक निजी नेटवर्क में, चाहे वे कहीं भी हों।';

  @override
  String get tourDevicesPoints =>
      'हर एक का अपना पता और रास्ता: सीधा या सर्वर से होकर\nएक क्लिक में Windows रिमोट डेस्कटॉप\nडिवाइस ज़्यादा हों तो फ़ोल्डर और खोज';

  @override
  String get tourExceptionsBody =>
      'यहाँ तय होता है कि क्या सीधे जाएगा या ब्लॉक होगा। बाकी सब VPN से जाता है।';

  @override
  String get tourExceptionsPoints =>
      'साइट, IP या ऐप चिपकाएँ: प्रकार अपने-आप पहचाना जाता है\nतीन क्रियाएँ: सीधे, VPN से, या ब्लॉक\nनियम सेट, आपके अपने और रिले के, हर एक एक स्विच से चालू होता है';

  @override
  String get tourActivityBody =>
      'किसी रिकॉर्ड पर टैप करें: दिखेगा कि वह इस रास्ते से क्यों गया, और आप उसे दूसरे रास्ते भेज सकेंगे। रिकॉर्ड 24 घंटे तक केवल इसी डिवाइस पर रहते हैं।';

  @override
  String get tourSettingsPoints =>
      'भाषा, थीम और पैलेट\nलिंक या सदस्यता से अपने रूट जोड़ें, QR कोड से साझा करें\nअपडेट, निजी नेटवर्क और यह परिचय दोबारा';

  @override
  String get tourDoneTitle => 'अब शुरू कर सकते हैं';

  @override
  String get tourDoneBody => 'VPN चालू करने के लिए यह बटन दबाएँ।';

  @override
  String get tourDoneBodyNoRoutes =>
      'VPN चालू करने के लिए सेटिंग्स में सर्वर जोड़ें।';

  @override
  String get tourDoneAndroid =>
      'पहली बार Android VPN की अनुमति माँगेगा और Nearspan सूचना के बारे में पूछेगा।';

  @override
  String get tourAgainTitle => 'ऐप का परिचय';

  @override
  String get tourAgainBody =>
      'हर हिस्से का परिचय: कनेक्शन, रूट, डिवाइस, अपवाद, लॉग और सेटिंग्स। इसमें कुछ मिनट लगते हैं।';

  @override
  String get tourAgain => 'परिचय दोबारा देखें';

  @override
  String get aboutTitle => 'ऐप के बारे में';

  @override
  String get aboutFree =>
      'यह मुक्त सॉफ़्टवेयर है: आप इसे GNU GPL संस्करण 3 या बाद के संस्करण की शर्तों पर पढ़, बदल और बाँट सकते हैं। कोई वारंटी नहीं है।';

  @override
  String get aboutSite => 'उत्पाद की वेबसाइट';

  @override
  String get aboutWhatsNew => 'नया क्या है';

  @override
  String get aboutSource => 'स्रोत कोड';

  @override
  String get aboutLicence => 'लाइसेंस';

  @override
  String get licenceCopy => 'टेक्स्ट कॉपी करें';

  @override
  String get aboutLicences => 'तृतीय-पक्ष लाइसेंस';

  @override
  String get aboutCopy => 'विवरण कॉपी करें';

  @override
  String get licencesCore => 'नेटवर्क कोर';

  @override
  String get licencesApp => 'ऐप';

  @override
  String get licencesVendored =>
      'Nearspan के साथ रखी गई प्रति, हमारे बदलावों के साथ';

  @override
  String get proxyAdd => 'प्रॉक्सी जोड़ें';

  @override
  String get proxyEdit => 'प्रॉक्सी बदलें';

  @override
  String get proxyType => 'प्रकार';

  @override
  String get proxyAddress => 'पता';

  @override
  String get proxyAddressHint =>
      'विक्रेता की पूरी पंक्ति या लिंक यहाँ चिपकाया जा सकता है: बाकी फ़ील्ड अपने आप भर जाएँगे।';

  @override
  String get proxyPort => 'पोर्ट';

  @override
  String get proxyLogin => 'लॉगिन (अगर हो)';

  @override
  String get proxyPassword => 'पासवर्ड (अगर हो)';

  @override
  String get proxyPasswordKeep => 'मौजूदा पासवर्ड रखने के लिए खाली छोड़ें।';

  @override
  String get proxyPasswordShow => 'पासवर्ड दिखाएँ';

  @override
  String get proxyPasswordHide => 'पासवर्ड छिपाएँ';

  @override
  String get proxyName => 'नाम (वैकल्पिक)';

  @override
  String get proxyUseAll => 'पूरे ट्रैफ़िक के लिए';

  @override
  String get proxyUseAllBody =>
      'डिवाइस किसी भी रूट की तरह इस प्रॉक्सी से इंटरनेट पर जाता है, और प्रॉक्सी के जवाब न देने पर दूसरे रूट पर चला जाता है।';

  @override
  String get proxyUseServices => 'केवल चुनी हुई सेवाओं के लिए';

  @override
  String get proxyUseServicesBody =>
      'प्रॉक्सी से केवल वही जाता है जो आप उसे अपवाद में और “रूट किस काम का है” में सौंपते हैं।';

  @override
  String get proxyPlainHint =>
      'लॉगिन और पासवर्ड इस प्रॉक्सी को बिना एन्क्रिप्शन के भेजे जाते हैं। HTTPS प्रॉक्सी उन्हें सुरक्षित रखता है।';

  @override
  String get proxyAddressRequired => 'प्रॉक्सी का पता लिखें।';

  @override
  String get proxyPortInvalid => 'पोर्ट 1 से 65535 तक की संख्या है।';

  @override
  String get proxyLoginRequired =>
      'पासवर्ड के लिए लॉगिन ज़रूरी है: लॉगिन लिखें।';

  @override
  String get proxyUseForAll => 'पूरे ट्रैफ़िक के लिए इस्तेमाल करें';

  @override
  String get proxyAddressInvalid =>
      'पता केवल सर्वर का नाम या IP पता होता है, बिना पोर्ट, स्पेस या http:// के। पोर्ट बगल वाले फ़ील्ड में लिखें।';

  @override
  String get proxyPasswordAgain =>
      'प्रकार, पता या पोर्ट बदल गया है: पासवर्ड फिर से दर्ज करें। सहेजा गया पासवर्ड केवल उसी सर्वर को भेजा जाता है जिसके लिए वह दर्ज किया गया था।';

  @override
  String get proxyLoginColon =>
      'HTTP या HTTPS प्रॉक्सी के लॉगिन में कोलन नहीं हो सकता। अगर विक्रेता ने ऐसा ही लॉगिन दिया है और प्रॉक्सी SOCKS5 सपोर्ट करता है, तो SOCKS5 चुनें।';

  @override
  String proxyCredentialsTooLong(int max) {
    return 'लॉगिन या पासवर्ड बहुत लंबा है: हर एक अधिकतम $max बाइट का हो सकता है (लैटिन अक्षर एक बाइट लेता है, देवनागरी अक्षर तीन)।';
  }

  @override
  String get proxyAlreadyAdded => 'यह प्रॉक्सी पहले से सूची में है।';

  @override
  String get proxyUsedForAll =>
      'प्रॉक्सी अब पूरे ट्रैफ़िक के लिए इस्तेमाल होता है।';

  @override
  String get proxiesUsedForAll =>
      'ये प्रॉक्सी अब पूरे ट्रैफ़िक के लिए इस्तेमाल होते हैं।';

  @override
  String get routeTcpOnlyBadge => 'केवल TCP';

  @override
  String get routeTcpOnlyBody =>
      'यह रूट केवल TCP ले जाता है: जब तक यह इस्तेमाल में है, ऐप्स को UDP (QUIC, कॉल) पर तुरंत इनकार मिलता है और वे TCP पर चले जाते हैं।';

  @override
  String get routeTcpOnlySocks =>
      'अगर प्रॉक्सी का सर्वर UDP सपोर्ट करता है, तो नीचे के बटन से पता जाँचें: Nearspan उससे दोबारा पूछेगा।';

  @override
  String get errNotProxy =>
      'इस रूट को प्रॉक्सी के रूप में बदला नहीं जा सकता। इसे हटाकर फिर से जोड़ें।';

  @override
  String get feedbackTitle => 'फ़ीडबैक';

  @override
  String get feedbackMessage => 'क्या हुआ या क्या बेहतर हो सकता है';

  @override
  String get feedbackEmail => 'जवाब के लिए पता, वैकल्पिक';

  @override
  String get feedbackScreenshot => 'स्क्रीनशॉट जोड़ें';

  @override
  String get feedbackLog => 'डीबग लॉग जोड़ें';

  @override
  String get feedbackMeta =>
      'संदेश के साथ संस्करण, सिस्टम, भाषा और स्क्रीन का नाम भेजा जाता है।';

  @override
  String get feedbackSend => 'भेजें';

  @override
  String feedbackSent(String id) {
    return 'संदेश भेज दिया गया। संदर्भ संख्या: $id।';
  }

  @override
  String get feedbackFailed =>
      'भेजा नहीं जा सका। आपका टेक्स्ट सहेज लिया गया है, कृपया फिर से कोशिश करें।';

  @override
  String get feedbackLogCleaned =>
      'लॉग से कंप्यूटर और उपयोगकर्ता के नाम, पते और आपका उपयोगकर्ता फ़ोल्डर पहले ही हटा दिए जाते हैं।';

  @override
  String get feedbackEmailInvalid => 'यह ईमेल पते जैसा नहीं लगता';

  @override
  String feedbackFallback(String email) {
    return 'आप स्टूडियो को $email पर भी लिख सकते हैं।';
  }

  @override
  String get notifyAskTitle => 'VPN चालू रहने पर सूचना';

  @override
  String get notifyAskBody =>
      'VPN चालू रहने तक Android, Nearspan की सूचना दिखाता है, ताकि आप देख सकें कि सुरक्षा काम कर रही है। इसके बिना भी VPN वैसे ही चलता है।';

  @override
  String get notifyAskContinue => 'जारी रखें';

  @override
  String get notifyAskSkip => 'सूचना के बिना';

  @override
  String get clipboardOfferTitle => 'क्लिपबोर्ड से जोड़ें?';

  @override
  String clipboardOfferRoutes(String host) {
    return 'क्लिपबोर्ड में सर्वर $host का लिंक है।';
  }

  @override
  String clipboardOfferSubscription(String host) {
    return 'क्लिपबोर्ड में $host की सदस्यता है।';
  }

  @override
  String clipboardOfferEnroll(String host) {
    return 'क्लिपबोर्ड में रिले $host से जुड़ने का लिंक है।';
  }

  @override
  String get clipboardOfferDismiss => 'अभी नहीं';

  @override
  String get clipboardOfferOpen => 'खोलें';

  @override
  String get scanQr => 'QR कोड स्कैन करें';

  @override
  String get scanQrHint => 'कैमरे को QR कोड की ओर करें';

  @override
  String get scanQrDenied =>
      'कोड पढ़ने के लिए Nearspan को कैमरा चाहिए। सिस्टम सेटिंग में इसकी अनुमति दें।';

  @override
  String get scanNotALink =>
      'इस कोड में सर्वर का लिंक, सदस्यता या रिले का लिंक नहीं है।';

  @override
  String get scanAlreadyAdded => 'यह पहले से जोड़ा हुआ है।';

  @override
  String get speedTest => 'रूट की लेटेंसी जाँचें';

  @override
  String get speedSortBySpeed => 'लेटेंसी';

  @override
  String get speedSortByOrder => 'प्राथमिकता';

  @override
  String speedUseFastest(String route) {
    return 'सबसे तेज़ पिन करें: $route';
  }

  @override
  String speedPinned(String route) {
    return '$route पिन किया गया। अपने आप बदलना बंद है';
  }

  @override
  String get speedNoAnswer => 'जवाब नहीं';

  @override
  String get speedNeedsVpn => 'जाँच के लिए VPN चालू करें';

  @override
  String speedFailed(String error) {
    return 'रूट जाँचे नहीं जा सके: $error';
  }

  @override
  String subscriptionUsedOf(String used, String total) {
    return '$total में से $used इस्तेमाल';
  }

  @override
  String subscriptionUsed(String used) {
    return '$used इस्तेमाल';
  }

  @override
  String subscriptionExpires(String date) {
    return '$date को समाप्त';
  }

  @override
  String subscriptionExpired(String date) {
    return '$date को समाप्त हो गई';
  }

  @override
  String get modeTitle => 'VPN बंद होने तक का मोड';

  @override
  String modeShown(String mode) {
    return 'मोड: $mode';
  }

  @override
  String get modeRules => 'नियम';

  @override
  String get modeRulesBody =>
      'अपवाद और नियम सेट तय करते हैं कि क्या VPN से जाए।';

  @override
  String get modeGlobal => 'सब VPN से';

  @override
  String get modeGlobalBody =>
      'VPN बंद होने तक अपवाद और नियम सेट रुके रहते हैं। लोकल और निजी नेटवर्क पहले जैसे चलते हैं।';

  @override
  String get modeDirect => 'सब सीधे';

  @override
  String get modeDirectBody =>
      'निजी नेटवर्क को छोड़ सारा ट्रैफ़िक सीधे जाता है: आपके डिवाइस जुड़े रहते हैं।';

  @override
  String stateTrustedSub(String network) {
    return 'भरोसेमंद नेटवर्क $network: दूसरे नेटवर्क पर VPN अपने आप लौट आएगा। कनेक्ट दबाने पर नेटवर्क बदलने तक VPN चालू रहेगा।';
  }

  @override
  String get trustedTitle => 'भरोसेमंद Wi-Fi नेटवर्क';

  @override
  String get trustedBody =>
      'इन नेटवर्क पर VPN और किल स्विच रुक जाते हैं: ट्रैफ़िक बिना सुरक्षा के जाता है। केवल पासवर्ड वाले अपने नेटवर्क जोड़ें — उसी नाम का खुला नेटवर्क कभी भरोसेमंद नहीं माना जाता।';

  @override
  String get trustedHint => 'उदाहरण: Home';

  @override
  String trustedHere(String network) {
    return '$network · आप यहीं हैं';
  }

  @override
  String trustedAddCurrent(String network) {
    return 'मौजूदा नेटवर्क जोड़ें: $network';
  }

  @override
  String get trustedLocationTitle => 'लोकेशन की अनुमति';

  @override
  String get trustedLocationBody =>
      'Android Wi-Fi नेटवर्क का नाम सिर्फ़ लोकेशन अनुमति वाले ऐप को बताता है। Nearspan भरोसेमंद नेटवर्क पहचानने के लिए सिर्फ़ नेटवर्क का नाम पढ़ता है, आपकी जगह नहीं जानता। ऐप बंद होने पर भी काम करे, इसके लिए «हमेशा अनुमति दें» चुनें।';

  @override
  String get trustedLocationDenied =>
      'लोकेशन अनुमति के बिना Android नेटवर्क का नाम नहीं बताता, और भरोसेमंद नेटवर्क काम नहीं करते। आप सिस्टम सेटिंग में अनुमति दे सकते हैं।';

  @override
  String get trustedLocationForeground =>
      'लोकेशन सिर्फ़ ऐप खुला होने पर अनुमत है: ऐप बंद होने पर नेटवर्क बदलना पता नहीं भी चल सकता।';

  @override
  String trustedReadFailed(String error) {
    return 'Wi-Fi नेटवर्क का नाम पढ़ा नहीं जा सका: $error';
  }

  @override
  String get trustedAddByName => 'नाम से नेटवर्क जोड़ें';

  @override
  String get trustedTooLong => 'Wi-Fi का नाम 32 बाइट से लंबा नहीं होता';

  @override
  String get stateDirect => 'सब सीधे';

  @override
  String get stateDirectSub =>
      'VPN सुरक्षा नहीं दे रहा: निजी नेटवर्क को छोड़कर सारा ट्रैफ़िक सीधे जाता है';

  @override
  String get stateRouteTaken => 'ट्रैफ़िक VPN से होकर नहीं जा रहा';

  @override
  String stateRouteTakenSub(String adapter) {
    return 'दूसरा एडेप्टर, $adapter, ट्रैफ़िक ले जा रहा है: शायद कोई दूसरा VPN। उसे बंद करें ताकि ट्रैफ़िक Nearspan से होकर जाए';
  }

  @override
  String trustedOpen(String network) {
    return '“$network” पर पासवर्ड नहीं है: इसे भरोसेमंद नहीं माना जाता, और VPN चालू रहता है।';
  }

  @override
  String get trustedLockdown =>
      'Android में “VPN के बिना कनेक्शन ब्लॉक करें” चालू है: VPN के बिना फ़ोन पर इंटरनेट नहीं होगा, इसलिए भरोसेमंद नेटवर्क पर VPN नहीं रुकता। इन्हें इस्तेमाल करने के लिए सिस्टम की VPN सेटिंग में यह विकल्प बंद करें।';

  @override
  String get groupsTitle => 'रूट के समूह';

  @override
  String get groupsEdit => 'रूट के समूह';

  @override
  String get groupsIntro =>
      'समूह एक ही विकल्प है, जैसे कोई देश: VPN या कोई नियम उसी पर रहता है और उसके रूटों के बीच उनके क्रम से बदलता है। अगर कोई भी रूट जवाब न दे, तो समूह आपकी सेटिंग के अनुसार अगले समूहों को जगह देता है या इंतज़ार करता है।';

  @override
  String get groupsByCountry => 'देश के अनुसार';

  @override
  String get groupsByCountryHint =>
      'रूटों के नामों में मिले हर देश के लिए एक समूह बनाता है; आपके अपने समूह जैसे हैं वैसे रहते हैं।';

  @override
  String get groupsByCountrySaveFirst => 'पहले अपने बदलाव सहेजें या बंद करें';

  @override
  String get groupAdd => 'नया समूह';

  @override
  String groupNewName(int n) {
    return 'समूह $n';
  }

  @override
  String get groupName => 'नाम';

  @override
  String get groupNameRequired => 'समूह को नाम दें';

  @override
  String groupNameTooLong(int max) {
    return 'अधिकतम $max अक्षर';
  }

  @override
  String get groupMoveUp => 'ऊपर';

  @override
  String get groupMoveDown => 'नीचे';

  @override
  String get groupRemove => 'समूह हटाएँ (उसके रूट बने रहेंगे)';

  @override
  String get groupWhenDownLabel => 'जब उसका कोई भी रूट जवाब न दे';

  @override
  String get groupWhenDownNext => 'अगले समूह पर जाएँ';

  @override
  String get groupWhenDownWait => 'इसी समूह का इंतज़ार करें';

  @override
  String get groupWhenDownNextHint =>
      'ट्रैफ़िक क्रम से अगले समूहों पर जाता है और समूह के फिर से चलने पर लौट आता है।';

  @override
  String get groupWhenDownWaitHint =>
      'ट्रैफ़िक इस समूह के रूटों का इंतज़ार करता है; किल स्विच चालू हो तो इंटरनेट भी इंतज़ार करता है।';

  @override
  String get groupEmpty =>
      'अभी कोई रूट नहीं: किसी रूट के पास वाले मेन्यू से जोड़ें।';

  @override
  String groupMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count और रूट अभी नहीं हैं: उनकी जगहें बनी रहती हैं।',
      one: 'एक और रूट अभी नहीं है: उसकी जगह बनी रहती है।',
    );
    return '$_temp0';
  }

  @override
  String get groupsUngrouped => 'किसी समूह में नहीं';

  @override
  String get groupsUngroupedHint =>
      'ये समूहों के बाद, रूट कार्ड के क्रम में आते हैं।';

  @override
  String get groupMoveRoute => 'समूह में ले जाएँ';

  @override
  String groupMoveTo(String name) {
    return '“$name” में';
  }

  @override
  String get groupTakeOut => 'समूह से निकालें';

  @override
  String groupPickItem(String name) {
    return 'समूह: $name';
  }

  @override
  String routesGroupHint(String name) {
    return 'समूह: $name';
  }

  @override
  String get groupDownWaiting => 'जवाब नहीं: इसके रूटों का इंतज़ार';

  @override
  String groupDownElsewhere(String route) {
    return 'जवाब नहीं: अभी $route से';
  }

  @override
  String groupRouteCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count रूट',
      one: '$count रूट',
    );
    return '$_temp0';
  }

  @override
  String get groupSelected => 'चुना गया';

  @override
  String get groupSelectHint => 'ट्रैफ़िक सिर्फ़ इस समूह के रूट से जाएगा';

  @override
  String get groupSelect => 'केवल यह समूह इस्तेमाल करें';

  @override
  String get groupUseAll => 'सभी रूट (अपने-आप)';

  @override
  String get groupOpen => 'रूट दिखाएँ';

  @override
  String get groupClose => 'रूट छिपाएँ';

  @override
  String get reportProblem => 'समस्या की रिपोर्ट करें';

  @override
  String get toursSetting => 'गाइडेड टूर दिखाएँ';

  @override
  String get toursSettingBody => 'पहली सेटिंग के बाद हर हिस्से के लिए सुझाव।';

  @override
  String get stateMeshOnly => 'निजी नेटवर्क चालू';

  @override
  String get stateMeshOnlySub =>
      'VPN सेट नहीं · आपके डिवाइसों के बीच RDP चलता है';

  @override
  String get cancel => 'रद्द करें';

  @override
  String get networkOffTitle => 'निजी नेटवर्क बंद करें?';

  @override
  String get networkOffBody =>
      'आपके डिवाइस इस पीसी तक नहीं पहुँच पाएँगे और खुले RDP सत्र कट जाएँगे।';

  @override
  String get networkOffBodyMobile =>
      'नेटवर्क के डिवाइस पहुँच से बाहर हो जाएँगे और खुले RDP सत्र कट जाएँगे।';

  @override
  String get networkOffConfirm => 'नेटवर्क बंद करें';

  @override
  String networkSwitchTitle(String network) {
    return '$network पर जाएँ?';
  }

  @override
  String networkSwitchBody(String from) {
    return 'यह डिवाइस $from से निकल जाएगा: उसके डिवाइस पहुँच से बाहर हो जाएँगे और खुले RDP सत्र कट जाएँगे।';
  }

  @override
  String networkSwitchTo(String network) {
    return '$network पर जाएँ';
  }

  @override
  String get networkCurrentMark => 'अभी';

  @override
  String networkStatusUp(String network) {
    return 'अभी: $network · चालू';
  }

  @override
  String networkStatusConnecting(String network) {
    return 'अभी: $network · कनेक्ट हो रहा है…';
  }

  @override
  String networkStatusSignIn(String network) {
    return 'अभी: $network · साइन इन ज़रूरी';
  }

  @override
  String get networkStatusNone => 'अभी कोई निजी नेटवर्क नहीं';

  @override
  String get rdpTurnOffTitle => 'इस पीसी तक पहुँच बंद करें?';

  @override
  String get rdpTurnOffBody =>
      'आपके डिवाइस अब RDP से इस पीसी तक नहीं पहुँच पाएँगे, और खुले सत्र कट सकते हैं।';

  @override
  String rdpNotReadyTitle(String name) {
    return '$name कनेक्शन स्वीकार नहीं करता';
  }

  @override
  String get rdpNotReadyBody =>
      'उस पीसी पर Nearspan → डिवाइस → “इस पीसी पर कनेक्शन की अनुमति दें” खोलें।';

  @override
  String get rdpConnectAnyway => 'फिर भी कनेक्ट करें';

  @override
  String get pathNoReply => 'जवाब नहीं';

  @override
  String get devicesEmpty =>
      'अभी कोई दूसरा डिवाइस नहीं है। दूसरे डिवाइस पर Nearspan इंस्टॉल करें और उसे कनेक्शन कुंजी से जोड़ें।';

  @override
  String get devicesEmptyOwn =>
      'अभी कोई दूसरा डिवाइस नहीं है। दूसरे डिवाइस पर Nearspan या Tailscale इंस्टॉल करें और उसी नेटवर्क में साइन इन करें।';

  @override
  String devicesNoMatch(String query) {
    return '“$query” से कुछ नहीं मिला';
  }

  @override
  String get searchClear => 'खोज साफ़ करें';

  @override
  String get rdpOnIncomplete => 'चालू, पर पूरी तरह सेट नहीं';

  @override
  String rdpChecksPassed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'सभी $count जाँचें पास हुईं',
      one: 'जाँच पास हुई',
    );
    return '$_temp0';
  }

  @override
  String get detailsShow => 'विवरण';

  @override
  String get detailsHide => 'विवरण छिपाएँ';

  @override
  String get meshAlwaysBodyMobile =>
      'VPN बंद होने पर भी नेटवर्क के डिवाइस पहुँच में रहते हैं';

  @override
  String get meshStoppedMobile =>
      'निजी नेटवर्क बंद है: नेटवर्क के डिवाइस पहुँच से बाहर हैं।';

  @override
  String get meshTurnOn => 'निजी नेटवर्क चालू करें';

  @override
  String get connectVpn => 'VPN कनेक्ट करें';

  @override
  String get folderExists => 'इस नाम का फ़ोल्डर पहले से है';

  @override
  String get folderEmpty => 'खाली';

  @override
  String get folderActions => 'फ़ोल्डर की क्रियाएँ';

  @override
  String get folderDeleted => 'फ़ोल्डर हटाया गया';

  @override
  String get undo => 'पूर्ववत करें';

  @override
  String get folderCreate => 'फ़ोल्डर बनाएँ';

  @override
  String get rdpUnsupportedTitle => 'इस पीसी पर कनेक्शन';

  @override
  String get copyAddress => 'पता कॉपी करें';

  @override
  String get rdpAddressCopied => 'पता कॉपी हो गया: इसे Windows App में जोड़ें';

  @override
  String get rdpPhoneStepsShort =>
      'पता कॉपी हो जाएगा। Windows App में “+” → “PC जोड़ें” दबाएँ और पता चिपकाएँ। यह एक ही बार करना है: फिर पीसी सूची में रहेगा।';

  @override
  String get rdpPhoneInstall =>
      'Windows App इंस्टॉल करें, फिर कनेक्ट दोबारा दबाएँ';

  @override
  String get stateUnknown => 'स्थिति अज्ञात';

  @override
  String get stateUnknownSub => 'Nearspan सेवा से संपर्क नहीं';

  @override
  String get stateBlocking => 'इंटरनेट रुका है';

  @override
  String get stateHeld => 'किल स्विच ने इंटरनेट रोक रखा है';

  @override
  String get stateTrustedPaused => 'रुका हुआ';

  @override
  String get killSwitchNotOn =>
      'किल स्विच चालू नहीं हुआ: VPN कटने पर ट्रैफ़िक सीधे जाएगा';

  @override
  String get statTitle => 'पिछले 24 घंटे का ट्रैफ़िक';

  @override
  String statAsOf(String time) {
    return '$time तक का डेटा';
  }

  @override
  String get quickAddHintPhone => 'डोमेन, लिंक या IP';

  @override
  String get groupUse => 'चुनें';

  @override
  String get groupNotAnswering => 'जवाब नहीं दे रहा';

  @override
  String get routesOrder => 'क्रम:';

  @override
  String get routesDragOff => 'खींचना बंद है';

  @override
  String speedTestedAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count मिनट पहले जाँचा',
      one: '$count मिनट पहले जाँचा',
      zero: 'अभी जाँचा गया',
    );
    return '$_temp0';
  }

  @override
  String latencyTested(int ms) {
    return 'जाँच: $ms मि.से.';
  }

  @override
  String get speedFailedGeneric =>
      'रूट जाँचे नहीं जा सके: सेवा ने जवाब नहीं दिया';

  @override
  String updateBanner(String version) {
    return 'Nearspan $version इंस्टॉल के लिए तैयार · VPN कुछ सेकंड के लिए कटेगा';
  }

  @override
  String get updateInstallButton => 'अपडेट इंस्टॉल करें';

  @override
  String get groupsTitleShort => 'समूह';

  @override
  String get routesActions => 'रूट की क्रियाएँ';

  @override
  String get routeMoveUp => 'ऊपर ले जाएँ';

  @override
  String get routeMoveDown => 'नीचे ले जाएँ';

  @override
  String get smartFieldHintAndroid =>
      'लिंक, डोमेन, IP या ऐप पैकेज (com.example.app)';

  @override
  String detectedNothingAndroid(String section) {
    return 'यह साइट, IP या ऐप जैसा नहीं लगता। उदाहरण: youtube.com, 10.0.0.0/8, com.example.app। ऐप को “$section” की सूची से चुनना आसान है';
  }

  @override
  String get smartFieldHintNoApps => 'लिंक, डोमेन या IP';

  @override
  String get detectedNothingNoApps =>
      'यह साइट या IP जैसा नहीं लगता। उदाहरण: youtube.com, 10.0.0.0/8';

  @override
  String get quickAddTitleNoApps => 'साइट को सीधे भेजें';

  @override
  String detectedSkippedNamed(int count, String list) {
    return 'पहचाने नहीं गए: $count ($list)';
  }

  @override
  String ruleAddedWhere(String action) {
    String _temp0 = intl.Intl.selectLogic(action, {
      'direct': 'सीधे',
      'proxy': 'VPN से',
      'block': 'ब्लॉक',
      'other': '$action',
    });
    return '$_temp0';
  }

  @override
  String ruleAddedWhereVia(String route) {
    return 'VPN से ($route)';
  }

  @override
  String ruleAddedOne(String value, String where) {
    return '$value जोड़ा गया — $where';
  }

  @override
  String rulesAddedCount(int count, String where) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count नियम जोड़े गए — $where',
      one: '$count नियम जोड़ा गया — $where',
    );
    return '$_temp0';
  }

  @override
  String rulesLeftInField(String list) {
    return 'पहचाने नहीं गए, फ़ील्ड में छोड़े गए: $list';
  }

  @override
  String exceptionsModeOff(String mode) {
    return 'मोड “$mode” है: अपवाद और सेट लागू नहीं हैं';
  }

  @override
  String exceptionsModeBack(String mode) {
    return '“$mode” मोड पर जाएँ';
  }

  @override
  String get ruleRemoved => 'नियम हटाया गया';

  @override
  String get ruleRemovedUndo => 'पूर्ववत करें';

  @override
  String get ruleRouteGone => 'रूट हटाया गया';

  @override
  String get setsOrderNote =>
      'आपके नियम सेट से ऊपर हैं; आपके सेट रिले के सेट से ऊपर';

  @override
  String get setsMine => 'मेरे सेट';

  @override
  String get setsFromRelay => 'रिले से';

  @override
  String get setCopyShort => 'मेरे सेट में कॉपी';

  @override
  String setExportDoneIn(int count, String folder) {
    return 'सहेजी गई फ़ाइलें: $count। फ़ोल्डर: $folder';
  }

  @override
  String setImportAddedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count सेट इम्पोर्ट किए गए।',
      one: '$count सेट इम्पोर्ट किया गया।',
    );
    return '$_temp0';
  }

  @override
  String setImportReplacedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count सेट बदले गए।',
      one: '$count सेट बदला गया।',
    );
    return '$_temp0';
  }

  @override
  String setImportSkippedPart(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count फ़ाइलें छोड़ी गईं।',
      one: '$count फ़ाइल छोड़ी गई।',
    );
    return '$_temp0';
  }

  @override
  String get setCreate => 'सेट बनाएँ';

  @override
  String setBadLinesAt(int count, String lines) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'पंक्तियाँ $lines: डोमेन, IP पता या ऐप नहीं',
      one: 'पंक्ति $lines: डोमेन, IP पता या ऐप नहीं',
    );
    return '$_temp0';
  }

  @override
  String setBareWord(String line, String word, String zone) {
    return 'पंक्ति $line: “$word” साइट या ऐप नहीं है। प्रोग्राम: $word.exe; Android ऐप: com.example.app; पूरा ज़ोन: .$zone';
  }

  @override
  String setGoToLine(String line) {
    return 'पंक्ति $line पर जाएँ';
  }

  @override
  String appBypassFromSet(String name) {
    return 'सेट “$name” से';
  }

  @override
  String appBypassReplaceTitle(String app) {
    return '$app का नियम बदलें?';
  }

  @override
  String appBypassReplaceBody(String action) {
    return 'अभी इस पर नियम “$action” लागू है। ऐप VPN से बाहर हो जाएगा और यह नियम बदल दिया जाएगा।';
  }

  @override
  String get appBypassReplace => 'बदलें';

  @override
  String get trustedMore =>
      'जो भी पासवर्ड जानता है, वह नेटवर्क की नकल बना सकता है। दूसरे नेटवर्क पर VPN अपने आप लौट आता है। बटन दबाने का असर नेटवर्क बदलने तक रहता है।';

  @override
  String trustedHerePaused(String network) {
    return '$network · VPN रुका है';
  }

  @override
  String get trustedDuplicate => 'यह नेटवर्क पहले से सूची में है';

  @override
  String trustedRemove(String network) {
    return '$network हटाएँ';
  }

  @override
  String setBadLinesList(String several, String lines) {
    String _temp0 = intl.Intl.selectLogic(several, {
      'yes': 'पंक्तियाँ $lines: डोमेन, IP पता या ऐप नहीं',
      'other': 'पंक्ति $lines: डोमेन, IP पता या ऐप नहीं',
    });
    return '$_temp0';
  }

  @override
  String get notifyAllow => 'सूचनाओं की अनुमति दें';

  @override
  String get notifyNoThanks => 'नहीं, धन्यवाद';

  @override
  String get notifyAskLater => 'आप इसे बाद में सेटिंग्स में चालू कर सकते हैं।';

  @override
  String get notifySetting => 'VPN चालू रहने पर सूचना';

  @override
  String get notifySettingBody =>
      'दिखाती है कि सुरक्षा काम कर रही है। इसके बिना भी VPN वैसे ही चलता है।';

  @override
  String get tourDoneBodyConnected => 'VPN चालू है: यही बटन इसे बंद करता है।';

  @override
  String get livePaused => 'रुका है: VPN बंद है';

  @override
  String get liveNoService => 'रुका है: सेवा जवाब नहीं दे रही';

  @override
  String ruleNowDirect(String value) {
    return '$value अब सीधे जाता है';
  }

  @override
  String ruleNowVpn(String value) {
    return '$value अब VPN से जाता है';
  }

  @override
  String ruleExplain(String what, String way) {
    return 'अपवाद: $what → $way';
  }

  @override
  String ruleExplainSet(String what, String way) {
    return 'नियम सेट $what → $way';
  }

  @override
  String get ruleExplainMesh => 'निजी नेटवर्क का पता → डिवाइसों के बीच';

  @override
  String get ruleExplainLocal => 'लोकल पता → सीधे';

  @override
  String get ruleWayDirect => 'सीधे';

  @override
  String get ruleWayVpn => 'VPN से';

  @override
  String ruleWayRoute(String route) {
    return '$route से';
  }

  @override
  String get ruleWayBlock => 'ब्लॉक';

  @override
  String get whyRuleRaw => 'लागू हुआ नियम:';

  @override
  String get activityClosed => 'समाप्त';

  @override
  String routeRemoveTitle(String name) {
    return 'रूट “$name” हटाएँ?';
  }

  @override
  String get routeRemoveBody =>
      'इसका लिंक और पासवर्ड वापस नहीं मिलेंगे; इसे फिर से जोड़ना होगा।';

  @override
  String get routeRemove => 'रूट हटाएँ';

  @override
  String subscriptionRemoveTitle(String host) {
    return 'सदस्यता $host हटाएँ?';
  }

  @override
  String subscriptionRemoveBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'इसके $count रूट भी हट जाएँगे।',
      one: 'इसका रूट भी हट जाएगा।',
      zero: 'इसमें अभी कोई रूट नहीं है।',
    );
    return '$_temp0';
  }

  @override
  String get subscriptionRemove => 'सदस्यता हटाएँ';

  @override
  String get moreActions => 'और क्रियाएँ';

  @override
  String get autoConnectBodyMobile =>
      'फ़ोन रीस्टार्ट होने और गड़बड़ियों के बाद Nearspan अपने आप कनेक्ट हो जाता है';

  @override
  String get killSwitchBodyMobile =>
      'सभी रूट बंद हों तो VPN लौटने तक इंटरनेट बंद रहता है। बंद करने पर तब तक ट्रैफ़िक बिना सुरक्षा के सीधे जाता है।';

  @override
  String get aboutPrivacy => 'गोपनीयता';

  @override
  String get aboutLegal => 'कानूनी जानकारी';

  @override
  String get privacyPolicyLink => 'गोपनीयता नीति';

  @override
  String updateInstalledLine(String version) {
    return 'आपके पास $version है';
  }

  @override
  String updateCheckedAt(String time) {
    return '$time पर जाँचा गया';
  }

  @override
  String updateCheckedOn(String date) {
    return '$date को जाँचा गया';
  }

  @override
  String get updateNotesMore => 'और पढ़ें';

  @override
  String get updateNotesLess => 'कम दिखाएँ';

  @override
  String get agentsAccess => 'एजेंटों की पहुँच';

  @override
  String get agentsReadOnly => 'एजेंट केवल देखते हैं';

  @override
  String get agentsMayChange => 'एजेंट सेटिंग्स बदल सकते हैं';

  @override
  String get agentsChoiceNote =>
      'पहले से जुड़े एजेंटों की पहुँच नहीं बदलती; बदलने के लिए उन्हें फिर से जोड़ें।';

  @override
  String get agentsClient => 'क्लाइंट';

  @override
  String get agentsAnyClient => 'कोई भी क्लाइंट';

  @override
  String get agentsCommandHint =>
      'हर MCP क्लाइंट इस कमांड से सर्वर शुरू करता है (stdio)।';

  @override
  String get agentsJsonHint =>
      'या इसे क्लाइंट के MCP कॉन्फ़िग में चिपकाएँ: ज़्यादातर क्लाइंट यह फ़ॉर्मैट समझते हैं।';

  @override
  String agentsCursorHint(String file) {
    return 'इसे $file में चिपकाएँ।';
  }

  @override
  String agentsVsCodeHint(String file, String command) {
    return 'इसे प्रोजेक्ट की $file में या $command से खुलने वाले यूज़र कॉन्फ़िग में चिपकाएँ।';
  }

  @override
  String get debugLogTitle => 'डीबग लॉग';

  @override
  String get debugLogOpen => 'डीबग लॉग खोलें';

  @override
  String get debugLogBody =>
      'समस्याएँ सुलझाने के लिए Nearspan सेवा का विस्तृत रिकॉर्ड। इसमें पते, रूट और डिवाइसों के नाम हैं, इसलिए इसे केवल भरोसेमंद लोगों से साझा करें। फ़ीडबैक के साथ भेजने पर इसे पहले साफ़ किया जाता है।';

  @override
  String get logUnavailable =>
      'Nearspan सेवा जवाब नहीं दे रही, इसलिए लॉग उपलब्ध नहीं है। ऐप या कंप्यूटर रीस्टार्ट करें।';

  @override
  String get logUnavailableMobile =>
      'Nearspan सेवा जवाब नहीं दे रही, इसलिए लॉग उपलब्ध नहीं है। ऐप या फ़ोन रीस्टार्ट करें।';

  @override
  String get refresh => 'रीफ़्रेश करें';

  @override
  String get feedbackLogUnavailable =>
      'लॉग उपलब्ध नहीं है: Nearspan सेवा जवाब नहीं दे रही।';

  @override
  String get feedbackMessageLabel => 'संदेश';

  @override
  String get feedbackSendHint => 'संदेश लिखें';

  @override
  String get customRoutesFormatsTitle => 'क्या चिपका सकते हैं?';

  @override
  String get customRoutesFormats =>
      '• VLESS, Hysteria, Trojan, VMess, TUIC और SS लिंक\n• Amnezia कुंजी (vpn://)\n• WireGuard या AmneziaWG कॉन्फ़िग\n• sing-box, Hiddify, Xray या Clash कॉन्फ़िग\n• सदस्यता URL\n• खरीदा हुआ प्रॉक्सी: socks5:// या http:// लिंक, host:port:login:password जैसी पंक्ति, या “प्रॉक्सी जोड़ें” बटन';

  @override
  String get routeSetsTitle => 'इस रूट से जाने वाले साइट सेट';

  @override
  String relayDeviceLine(String name, String server) {
    return 'यह डिवाइस: $name · रिले $server';
  }

  @override
  String relayDeviceId(String id) {
    return 'डिवाइस ID: $id';
  }

  @override
  String shareSubscriptionFailing(String error) {
    return 'सदस्यता अभी अपडेट नहीं हो रही ($error)। हो सकता है लिंक अब काम न करे।';
  }

  @override
  String get homeOpenDevices => 'डिवाइस खोलें';

  @override
  String get errAdminRequired =>
      'यह केवल इस कंप्यूटर का एडमिनिस्ट्रेटर कर सकता है। एडमिनिस्ट्रेटर के रूप में साइन इन करके फिर से कोशिश करें।';

  @override
  String deviceMovedTo(String device, String folder) {
    return '$device को फ़ोल्डर $folder में ले जाया गया';
  }

  @override
  String deviceMovedOut(String device) {
    return '$device अब किसी फ़ोल्डर में नहीं है';
  }

  @override
  String get folderDropOut => 'डिवाइस को फ़ोल्डर से निकालने के लिए यहाँ छोड़ें';

  @override
  String crashTitle(String product) {
    return '$product एक त्रुटि के कारण बंद हो गया';
  }

  @override
  String get crashBody =>
      'रिपोर्ट इसे ठीक करने में मदद करती है। भेजने से पहले आप देख सकते हैं कि इसमें क्या है।';

  @override
  String get crashShow => 'रिपोर्ट दिखाएं';

  @override
  String get crashSend => 'रिपोर्ट भेजें';

  @override
  String get crashSkip => 'न भेजें';

  @override
  String get crashReportsLabel => 'क्रैश रिपोर्ट';

  @override
  String get crashAsk => 'भेजने से पहले पूछें';

  @override
  String get crashAlways => 'हमेशा भेजें';

  @override
  String get crashNever => 'कभी न भेजें';

  @override
  String crashReportSent(String id) {
    return 'रिपोर्ट भेज दी गई। संख्या: $id।';
  }

  @override
  String get crashReportFailed =>
      'रिपोर्ट नहीं भेजी जा सकी। वह सहेजी गई है: अगली बार शुरू होने पर ऐप उसे फिर से भेजने का सुझाव देगा।';

  @override
  String get crashReportsBody =>
      'अगर Nearspan किसी त्रुटि के कारण बंद हो जाता है, तो अगली बार शुरू होने पर ऐप रिपोर्ट भेजने का सुझाव देता है। उसके लॉग से नाम और पते हटा दिए जाते हैं।';

  @override
  String get crashReportView => 'क्रैश रिपोर्ट';

  @override
  String get dataTitle => 'आपका डेटा';

  @override
  String get dataBody =>
      'Nearspan इस डिवाइस पर जो कुछ रखता है उसकी एक प्रति JSON फ़ाइल में: लिंक सहित रूट, सदस्यताएँ, नियम सेट, सेटिंग्स और क्रैश रिपोर्ट। हटाने पर यह सब मिट जाता है, जैसे नई इंस्टॉल के बाद।';

  @override
  String get dataExport => 'प्रति सहेजें';

  @override
  String get dataErase => 'मेरा डेटा हटाएँ';

  @override
  String get dataEraseTitle => 'अपना डेटा हटाएँ?';

  @override
  String get dataEraseBody =>
      'VPN बंद हो जाएगा, यह डिवाइस रिले से हट जाएगा, और आपके रूट, सदस्यताएँ, नियम सेट, फ़ोल्डर, भरोसेमंद नेटवर्क, सेटिंग्स, लॉग और क्रैश रिपोर्ट हटा दी जाएँगी। इसे वापस नहीं किया जा सकता। अगर प्रति की ज़रूरत पड़ सकती है, तो पहले उसे सहेज लें।';

  @override
  String get dataEraseConfirm => 'हटाएँ';

  @override
  String dataSaved(String path) {
    return 'प्रति सहेजी गई: $path';
  }

  @override
  String get dataSavedHere => 'प्रति सहेजी गई';

  @override
  String dataSaveFailed(String reason) {
    return 'फ़ाइल सहेजी नहीं जा सकी: $reason';
  }

  @override
  String get dataErased => 'आपका डेटा हटा दिया गया';

  @override
  String get devicesSort => 'क्रम';

  @override
  String get devicesSortName => 'नाम के अनुसार';

  @override
  String get devicesSortOnline => 'पहले ऑनलाइन';

  @override
  String get devicesSortOs => 'सिस्टम के अनुसार';

  @override
  String get filterOnline => 'ऑनलाइन';

  @override
  String get devicesFavorites => 'पसंदीदा';

  @override
  String get devicesAll => 'सभी डिवाइस';

  @override
  String get favoriteAdd => 'पसंदीदा में जोड़ें';

  @override
  String get favoriteRemove => 'पसंदीदा से हटाएँ';

  @override
  String get deviceActions => 'डिवाइस की क्रियाएँ';

  @override
  String get deviceEdit => 'नाम और नोट';

  @override
  String deviceEditBody(String device) {
    return 'आपका नाम और नोट सिर्फ़ इसी डिवाइस पर दिखते हैं। नेटवर्क में नाम: $device';
  }

  @override
  String get deviceLabel => 'आपका दिया नाम';

  @override
  String get deviceNote => 'नोट';

  @override
  String get deviceGroups => 'समूह';

  @override
  String deviceGroupsFor(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count डिवाइसों के समूह',
      one: '$count डिवाइस के समूह',
    );
    return '$_temp0';
  }

  @override
  String get deviceGroupNew => 'नया समूह';

  @override
  String get deviceGroupExists => 'इस नाम का समूह पहले से है';

  @override
  String get deviceGroupsManage => 'समूह बदलें';

  @override
  String get deviceGroupsCreate => 'समूह बनाएँ';

  @override
  String get deviceGroupsTitle => 'डिवाइस समूह';

  @override
  String get deviceGroupsBody =>
      'समूह एक लेबल है: एक डिवाइस कई समूहों में हो सकता है। सूची के ऊपर कोई समूह चुनें, तो सिर्फ़ उसके डिवाइस दिखेंगे।';

  @override
  String get deviceGroupsEmpty =>
      'अभी कोई समूह नहीं है। समूह एक लेबल है: एक डिवाइस कई समूहों में हो सकता है, जैसे दफ़्तर और सर्वर।';

  @override
  String get deviceGroupName => 'समूह का नाम';

  @override
  String get deviceGroupRename => 'समूह का नाम बदलें';

  @override
  String get deviceGroupDelete => 'समूह हटाएँ';

  @override
  String deviceGroupDeleted(String group) {
    return 'समूह $group हटाया गया';
  }

  @override
  String deviceGroupSize(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count डिवाइस',
      one: '$count डिवाइस',
    );
    return '$_temp0';
  }

  @override
  String get copyName => 'नेटवर्क नाम कॉपी करें';

  @override
  String get nameCopied => 'नाम कॉपी हुआ';

  @override
  String get addressCopied => 'पता कॉपी हुआ';

  @override
  String get deviceSelect => 'चुनें';

  @override
  String get deviceUnselect => 'चुनाव हटाएँ';

  @override
  String selectedCount(int count) {
    return '$count चुने गए';
  }

  @override
  String get selectAll => 'सब चुनें';

  @override
  String get selectionClear => 'चुनाव हटाएँ';

  @override
  String devicesMovedTo(int count, String folder) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count डिवाइस फ़ोल्डर $folder में ले जाए गए',
      one: '$count डिवाइस फ़ोल्डर $folder में ले जाया गया',
    );
    return '$_temp0';
  }

  @override
  String devicesMovedOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count डिवाइस अब किसी फ़ोल्डर में नहीं हैं',
      one: '$count डिवाइस अब किसी फ़ोल्डर में नहीं है',
    );
    return '$_temp0';
  }

  @override
  String get devicesNoFilterMatch => 'इन फ़िल्टरों से कोई डिवाइस मेल नहीं खाता';

  @override
  String get filtersReset => 'फ़िल्टर हटाएँ';

  @override
  String get folderEmptyHint =>
      'कोई डिवाइस यहाँ खींचें, या उसके मेनू में “फ़ोल्डर में ले जाएँ” चुनें';

  @override
  String moveDevicesTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count डिवाइस ले जाएँ',
      one: '$count डिवाइस ले जाएँ',
    );
    return '$_temp0';
  }

  @override
  String get statePinnedDown => 'पिन किया रूट जवाब नहीं दे रहा';

  @override
  String statePinnedDownSub(String route) {
    return '$route पिन है, इसलिए VPN से कुछ नहीं गुज़र रहा। दूसरा रूट इस्तेमाल करने के लिए ऑटो पर लौटें।';
  }

  @override
  String get vpnStartFailed => 'VPN शुरू नहीं हुआ।';

  @override
  String get errCoreTimeout =>
      'Nearspan सेवा ने समय पर जवाब नहीं दिया। फिर कोशिश करें।';

  @override
  String get errCoreLost => 'Nearspan सेवा से कनेक्शन टूट गया। फिर कोशिश करें।';

  @override
  String get errServerModeRequired =>
      'यह कुंजी सर्वरों के लिए है। इस डिवाइस के लिए रिले पैनल में सामान्य कनेक्शन कुंजी बनाएँ।';

  @override
  String get errServerKeySpent =>
      'सर्वर कुंजी की अवधि खत्म हो गई, उसे रद्द किया गया या वह इस्तेमाल हो चुकी है। रिले पैनल में नई कुंजी बनाएँ।';

  @override
  String get errMeshRulesExternal =>
      'यह रिले अभी सर्वर नहीं लेता: इसका पैनल निजी नेटवर्क के एक्सेस नियम नहीं सँभालता।';

  @override
  String get errServerNameShared =>
      'रिले के किसी दूसरे उपयोगकर्ता का निजी नेटवर्क में यही नाम है। व्यवस्थापक को किसी एक का नाम बदलना होगा।';

  @override
  String get errServerMode =>
      'इस कंप्यूटर पर Nearspan सर्वर मोड में चल रहा है: VPN और उसके रूट यहाँ इस्तेमाल नहीं होते।';

  @override
  String get errMachineCopied =>
      'यह कंप्यूटर किसी दूसरे की नकल है। इसे इसकी अपनी कुंजी से रिले में फिर जोड़ें।';

  @override
  String get consentLater => 'आगे बढ़ें, बाद में पूछें';

  @override
  String get enrollWaiting =>
      'कनेक्ट हो रहा है। इसमें डेढ़ मिनट तक लग सकता है।';

  @override
  String get reasonNoConnection => 'सर्वर से कनेक्शन नहीं है';

  @override
  String reasonServerCode(String code) {
    return 'सर्वर ने त्रुटि $code दी';
  }

  @override
  String get retry => 'फिर कोशिश करें';

  @override
  String setSavedNoRoute(String error) {
    return 'सेट सहेजा गया, पर उसका रूट सेट नहीं हुआ। $error';
  }

  @override
  String get appsReadFailed => 'ऐप्स की सूची पढ़ी नहीं जा सकी।';

  @override
  String get activityFilterEmpty => 'इस फ़िल्टर के लिए कोई कनेक्शन नहीं।';

  @override
  String get activityShowAll => 'सभी दिखाएँ';

  @override
  String activityNewEntries(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count नई प्रविष्टियाँ',
      one: '$count नई प्रविष्टि',
    );
    return '$_temp0';
  }

  @override
  String activityCut(int count) {
    return 'आखिरी $count प्रविष्टियाँ दिखाई गई हैं';
  }

  @override
  String activityAppsCut(int count) {
    return 'सबसे ज़्यादा ट्रैफ़िक वाले $count ऐप्स दिखाए गए हैं';
  }

  @override
  String keyValidUntil(String time) {
    return '$time तक मान्य';
  }

  @override
  String get keyExpired =>
      'इस कुंजी की अवधि खत्म हो गई। विंडो बंद करें और नई कुंजी बनाएँ।';

  @override
  String get ruleGroupGone => 'समूह हटा दिया गया';
}
