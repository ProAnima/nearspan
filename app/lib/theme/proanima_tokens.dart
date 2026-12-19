// Copied unchanged from ProAnima Brand, dist/flutter/proanima_tokens.dart
// (https://github.com/ProAnima/proanima-brand). Not edited in this repository:
// a colour changes in the brand first, then the file is copied again.
// ProAnima Brand 2.13.24 — generated. Do not edit.
import 'package:flutter/animation.dart';

class ProAnimaDark {
  static const canvas = Color(0xFF05070A);
  static const surface1 = Color(0xFF0A0E14);
  static const surface2 = Color(0xFF111317);
  static const surface3 = Color(0xFF171B21);
  static const surface4 = Color(0xFF1C2128);
  static const line = Color.fromRGBO(232, 241, 255, 0.14);
  static const lineStrong = Color.fromRGBO(232, 241, 255, 0.32);
  static const ink = Color(0xFFF7F8FB);
  static const muted = Color(0xFFAAB4C3);
  static const dim = Color(0xFF6D7787);
  static const paper = Color(0xFFF2EFE7);
  static const cyan = Color(0xFF43D9FF);
  static const success = Color(0xFF8BFFCA);
  static const warning = Color(0xFFFFBD54);
  static const critical = Color(0xFFFF6478);
  static const info = Color(0xFF43D9FF);
  static const onAccent = Color(0xFF05070A);
  static const highlight = Color.fromRGBO(255, 255, 255, 0.05);
}

class ProAnimaLight {
  static const canvas = Color(0xFFF3F5F9);
  static const surface1 = Color(0xFFFAFBFD);
  static const surface2 = Color(0xFFFFFFFF);
  static const surface3 = Color(0xFFFFFFFF);
  static const surface4 = Color(0xFFEBEFF5);
  static const line = Color.fromRGBO(10, 20, 40, 0.12);
  static const lineStrong = Color.fromRGBO(10, 20, 40, 0.28);
  static const ink = Color(0xFF0A0E14);
  static const muted = Color(0xFF4A5566);
  static const dim = Color(0xFF7A8494);
  static const paper = Color(0xFFFBF8F1);
  static const cyan = Color(0xFF117991);
  static const success = Color(0xFF107E58);
  static const warning = Color(0xFF936406);
  static const critical = Color(0xFFC9304D);
  static const info = Color(0xFF117991);
  static const onAccent = Color(0xFFFFFFFF);
  static const highlight = Color.fromRGBO(255, 255, 255, 0);
}

class ProAnimaWorlds {
  static const canvas = Color(0xFF0E0D0B);
  static const surface1 = Color(0xFF15130F);
  static const surface2 = Color(0xFF1B1914);
  static const surface3 = Color(0xFF22201A);
  static const ink = Color(0xFFECE6D8);
  static const muted = Color(0xFFB3AA98);
  static const line = Color.fromRGBO(236, 230, 216, 0.14);
  static const brass = Color(0xFFC9A45C);
  static const parchment = Color(0xFFEFE2C3);
  static const parchmentInk = Color(0xFF3B3326);
  static const labelHalo = Color.fromRGBO(14, 13, 11, 0.72);
}

class ProAnimaData {
  static const series = [Color(0xFF43D9FF), Color(0xFFFFA94D), Color(0xFFA193FC), Color(0xFF7DDB8F), Color(0xFFFD729F), Color(0xFFE8BF3A), Color(0xFF6EADFE), Color(0xFFE77C5F)];
  static const seriesLight = [Color(0xFF1393B0), Color(0xFFC37506), Color(0xFF897AE1), Color(0xFF3B9B53), Color(0xFFE15887), Color(0xFFA58510), Color(0xFF4D8AD9), Color(0xFFD2694D)];
}

class ProAnimaProduct {
  const ProAnimaProduct(this.name, this.accentDark, this.accentLight);
  final String name;
  final Color accentDark;
  final Color accentLight;
  static const studio = ProAnimaProduct('ProAnima Studio', Color(0xFF43D9FF), Color(0xFF117991));
  static const arkvory = ProAnimaProduct('Arkvory', Color(0xFFFFA94D), Color(0xFF9F5E03));
  static const signalLab = ProAnimaProduct('Signal Lab', Color(0xFF3CEABF), Color(0xFF047B62));
  static const vdsGuardian = ProAnimaProduct('VDS Guardian', Color(0xFFD3EF1C), Color(0xFF66750A));
  static const cartalith = ProAnimaProduct('Cartalith', Color(0xFF7DDB8F), Color(0xFF167F38));
  static const streetloom = ProAnimaProduct('Streetloom', Color(0xFFE77C5F), Color(0xFFB44E32));
  static const plotale = ProAnimaProduct('Plotale', Color(0xFFFD729F), Color(0xFFC13B6C));
  static const kodeksNexus = ProAnimaProduct('Kodeks Nexus', Color(0xFFA193FC), Color(0xFF6F5FC2));
  static const sketchover = ProAnimaProduct('Sketchover', Color(0xFFDE80ED), Color(0xFFA348B1));
  static const focusnook = ProAnimaProduct('FocusNook', Color(0xFF6EADFE), Color(0xFF316FBB));
  static const animadrop = ProAnimaProduct('AnimaDrop', Color(0xFF4DDCDC), Color(0xFF027B7C));
  static const animaplay = ProAnimaProduct('AnimaPlay', Color(0xFFE8BF3A), Color(0xFF866B01));
  static const tendstory = ProAnimaProduct('Tendstory', Color(0xFFF17BC9), Color(0xFFB34290));
  static const kodeksGateway = ProAnimaProduct('Kodeks AI Gateway', Color(0xFFA193FC), Color(0xFF6F5FC2));
  static const uvcsMcp = ProAnimaProduct('UVCS MCP', Color(0xFF43D9FF), Color(0xFF117991));
  static const nearspan = ProAnimaProduct('Nearspan', Color(0xFF43D9FF), Color(0xFF117991));
  static const hub = ProAnimaProduct('ProAnima Hub', Color(0xFF43D9FF), Color(0xFF117991));
  static const nearspanRelay = ProAnimaProduct('Nearspan Relay', Color(0xFF43D9FF), Color(0xFF117991));
  static const visionTracker = ProAnimaProduct('Vision Tracker', Color(0xFF43D9FF), Color(0xFF117991));
}

class ProAnimaRadius {
  static const double sm = 4;
  static const double md = 8;
  static const double lg = 14;
  static const double iconTile = 168;
}

class ProAnimaMotion {
  static const instant = Duration(milliseconds: 80);
  static const fast = Duration(milliseconds: 120);
  static const base = Duration(milliseconds: 200);
  static const slow = Duration(milliseconds: 320);
  static const draw = Duration(milliseconds: 560);
  static const reveal = Duration(milliseconds: 480);
  static const ring = Duration(milliseconds: 600);
  static const splash = Duration(milliseconds: 1000);
  static const intro = Duration(milliseconds: 2600);
  static const loop = Duration(milliseconds: 1400);
  static const stagger = Duration(milliseconds: 40);
  static const easeStandard = Cubic(0.2, 0.7, 0.2, 1);
  static const easeEnter = Cubic(0.05, 0.7, 0.1, 1);
  static const easeExit = Cubic(0.3, 0, 0.8, 0.15);
  static const easeMove = Cubic(0.65, 0, 0.35, 1);
  static const easeDraw = Cubic(0.7, 0, 0.2, 1);
  static const double slantDeg = 59.04;
  static const tempo = {'studio': 1, 'systems': 0.9, 'ai': 1.1, 'daily': 0.85, 'worlds': 1.3, 'sdk': 1, 'infra': 1};
}

/// The palette catalogue: every shared palette in both modes. A null accent means the product's own.
class ProAnimaPalette {
  const ProAnimaPalette({required this.id, required this.dark, required this.nameEn, required this.nameRu, required this.canvas, required this.surface1, required this.surface2, required this.surface3, required this.surface4, required this.line, required this.lineStrong, required this.ink, required this.muted, required this.dim, required this.onAccent, this.accent});
  final String id;
  final bool dark;
  final String nameEn;
  final String nameRu;
  final Color canvas;
  final Color surface1;
  final Color surface2;
  final Color surface3;
  final Color surface4;
  final Color line;
  final Color lineStrong;
  final Color ink;
  final Color muted;
  final Color dim;
  final Color onAccent;
  final Color? accent;
  static const proanimaDark = ProAnimaPalette(id: 'proanima', dark: true, nameEn: 'ProAnima', nameRu: 'ProAnima', canvas: Color(0xFF05070A), surface1: Color(0xFF0A0E14), surface2: Color(0xFF111317), surface3: Color(0xFF171B21), surface4: Color(0xFF1C2128), line: Color.fromRGBO(232, 241, 255, 0.14), lineStrong: Color.fromRGBO(232, 241, 255, 0.32), ink: Color(0xFFF7F8FB), muted: Color(0xFFAAB4C3), dim: Color(0xFF6D7787), onAccent: Color(0xFF05070A));
  static const proanimaLight = ProAnimaPalette(id: 'proanima', dark: false, nameEn: 'ProAnima', nameRu: 'ProAnima', canvas: Color(0xFFF3F5F9), surface1: Color(0xFFFAFBFD), surface2: Color(0xFFFFFFFF), surface3: Color(0xFFFFFFFF), surface4: Color(0xFFEBEFF5), line: Color.fromRGBO(10, 20, 40, 0.12), lineStrong: Color.fromRGBO(10, 20, 40, 0.28), ink: Color(0xFF0A0E14), muted: Color(0xFF4A5566), dim: Color(0xFF7A8494), onAccent: Color(0xFFFFFFFF));
  static const graphiteDark = ProAnimaPalette(id: 'graphite', dark: true, nameEn: 'Graphite', nameRu: 'Графит', canvas: Color(0xFF121214), surface1: Color(0xFF17171A), surface2: Color(0xFF1B1B1E), surface3: Color(0xFF222226), surface4: Color(0xFF2A2A2F), line: Color.fromRGBO(255, 255, 255, 0.12), lineStrong: Color.fromRGBO(255, 255, 255, 0.28), ink: Color(0xFFECECEF), muted: Color(0xFFA3A3AD), dim: Color(0xFF74747F), onAccent: Color(0xFF121214));
  static const graphiteLight = ProAnimaPalette(id: 'graphite', dark: false, nameEn: 'Frost', nameRu: 'Иней', canvas: Color(0xFFF3F4F6), surface1: Color(0xFFFAFAFB), surface2: Color(0xFFFFFFFF), surface3: Color(0xFFFFFFFF), surface4: Color(0xFFE8EAEE), line: Color.fromRGBO(20, 24, 32, 0.12), lineStrong: Color.fromRGBO(20, 24, 32, 0.28), ink: Color(0xFF1D1F24), muted: Color(0xFF555A64), dim: Color(0xFF7C818B), onAccent: Color(0xFFFFFFFF));
  static const obsidianDark = ProAnimaPalette(id: 'obsidian', dark: true, nameEn: 'Obsidian', nameRu: 'Обсидиан', canvas: Color(0xFF0E0D0B), surface1: Color(0xFF15130F), surface2: Color(0xFF1B1914), surface3: Color(0xFF22201A), surface4: Color(0xFF2A2720), line: Color.fromRGBO(236, 230, 216, 0.14), lineStrong: Color.fromRGBO(236, 230, 216, 0.3), ink: Color(0xFFECE6D8), muted: Color(0xFFB3AA98), dim: Color(0xFF7F7768), onAccent: Color(0xFF0E0D0B));
  static const obsidianLight = ProAnimaPalette(id: 'obsidian', dark: false, nameEn: 'Parchment', nameRu: 'Пергамент', canvas: Color(0xFFF7F3EA), surface1: Color(0xFFFBF8F1), surface2: Color(0xFFFFFDF8), surface3: Color(0xFFFFFDF8), surface4: Color(0xFFECE6D9), line: Color.fromRGBO(60, 40, 20, 0.12), lineStrong: Color.fromRGBO(60, 40, 20, 0.28), ink: Color(0xFF2A2620), muted: Color(0xFF655C50), dim: Color(0xFF857C6F), onAccent: Color(0xFFFFFFFF));
  static const lavenderDark = ProAnimaPalette(id: 'lavender', dark: true, nameEn: 'Lavender', nameRu: 'Лаванда', canvas: Color(0xFF05070A), surface1: Color(0xFF0A0E14), surface2: Color(0xFF111317), surface3: Color(0xFF171B21), surface4: Color(0xFF1C2128), line: Color.fromRGBO(232, 241, 255, 0.14), lineStrong: Color.fromRGBO(232, 241, 255, 0.32), ink: Color(0xFFF7F8FB), muted: Color(0xFFAAB4C3), dim: Color(0xFF6D7787), onAccent: Color(0xFF05070A), accent: Color(0xFFC6B8F2));
  static const lavenderLight = ProAnimaPalette(id: 'lavender', dark: false, nameEn: 'Lavender', nameRu: 'Лаванда', canvas: Color(0xFFF3F5F9), surface1: Color(0xFFFAFBFD), surface2: Color(0xFFFFFFFF), surface3: Color(0xFFFFFFFF), surface4: Color(0xFFEBEFF5), line: Color.fromRGBO(10, 20, 40, 0.12), lineStrong: Color.fromRGBO(10, 20, 40, 0.28), ink: Color(0xFF0A0E14), muted: Color(0xFF4A5566), dim: Color(0xFF7A8494), onAccent: Color(0xFFFFFFFF), accent: Color(0xFF6D4FD0));
  static const amberDark = ProAnimaPalette(id: 'amber', dark: true, nameEn: 'Amber', nameRu: 'Янтарь', canvas: Color(0xFF0E0D0B), surface1: Color(0xFF15130F), surface2: Color(0xFF1B1914), surface3: Color(0xFF22201A), surface4: Color(0xFF2A2720), line: Color.fromRGBO(236, 230, 216, 0.14), lineStrong: Color.fromRGBO(236, 230, 216, 0.3), ink: Color(0xFFECE6D8), muted: Color(0xFFB3AA98), dim: Color(0xFF7F7768), onAccent: Color(0xFF0E0D0B), accent: Color(0xFFE3BB76));
  static const amberLight = ProAnimaPalette(id: 'amber', dark: false, nameEn: 'Amber', nameRu: 'Янтарь', canvas: Color(0xFFF7F3EA), surface1: Color(0xFFFBF8F1), surface2: Color(0xFFFFFDF8), surface3: Color(0xFFFFFDF8), surface4: Color(0xFFECE6D9), line: Color.fromRGBO(60, 40, 20, 0.12), lineStrong: Color.fromRGBO(60, 40, 20, 0.28), ink: Color(0xFF2A2620), muted: Color(0xFF655C50), dim: Color(0xFF857C6F), onAccent: Color(0xFFFFFFFF), accent: Color(0xFF8A5F17));
  static const all = [proanimaDark, proanimaLight, graphiteDark, graphiteLight, obsidianDark, obsidianLight, lavenderDark, lavenderLight, amberDark, amberLight];
}

/// The product standard, revision 1: shared setting keys, statistics events, licence states, Hub routes, shared strings.
class ProAnimaStandard {
  static const revision = 1;
  static const hub = 'https://hub.proanima.net';
  /// "Support the project" address (rule about-support): free and open products only, released once supportPublished.
  static const supportUrl = 'https://github.com/sponsors/ProAnima';
  static const supportPublished = false;
  static const installIdHeader = 'X-Install-Id';
  /// The file in the install folder with the language chosen in the installer (rule inst-handoff).
  static const handoffFile = 'setup-choice.json';
  static const settingLanguage = 'language';
  static const settingRecommendations = 'recommendations';
  static const settingThemeMode = 'theme.mode';
  static const settingThemePalette = 'theme.palette';
  static const settingUpdatesAuto = 'updates.auto';
  static const settingUpdatesChannel = 'updates.channel';
  static const settingStatisticsEnabled = 'statistics.enabled';
  static const settingStatisticsAsked = 'statistics.asked';
  static const settingCrashReports = 'crash_reports';
  static const settingServerReports = 'server_reports';
  static const settingInstallId = 'install_id';
  static const settingSetupHandoff = 'setup.handoff';
  static const settingNotifications = 'notifications';
  static const settingSoundSignals = 'sound.signals';
  static const settingSoundEffects = 'sound.effects';
  static const settingTours = 'tours';
  static const settingHaptics = 'haptics';
  static const eventLaunch = 'launch';
  static const eventSession = 'session';
  static const eventUpdated = 'updated';
  static const eventHeartbeat = 'heartbeat';
  static const eventPaywallShown = 'paywall_shown';
  static const eventPlanSelected = 'plan_selected';
  static const eventCheckoutOpened = 'checkout_opened';
  static const eventPurchaseCompleted = 'purchase_completed';
  static const eventPaywallDismissed = 'paywall_dismissed';
  static const licenceNone = 'none';
  static const licenceTrial = 'trial';
  static const licenceActive = 'active';
  static const licenceExpiring = 'expiring';
  static const licenceOffline = 'offline';
  static const licenceGrace = 'grace';
  static const licencePaymentFailed = 'payment_failed';
  static const licenceExpired = 'expired';
  static const licenceMismatch = 'mismatch';
  static const routeUpdate = '/v1/{project}/update/{target}/{arch}/{current}';
  static const routeDownload = '/v1/{project}/download/{version}/{file}';
  static const routeRelayDownload = '/v1/{project}/download/{version}/{file}';
  static const routeEvents = '/v1/{project}/events';
  static const routeFeedback = '/v1/{project}/feedback';
  static const routeChallenge = '/v1/{project}/challenge';
  static const routeLicenceActivate = '/v1/{project}/licence/activate';
  static const routeLicenceRefresh = '/v1/{project}/licence/refresh';
  static const routeLicenceDeactivate = '/v1/{project}/licence/deactivate';
  static const routeLicenceRevocations = '/v1/{project}/licence/revocations';
  static const routeWebEvents = '/v1/{project}/web-events';
  static const routeContact = '/v1/{project}/contact';
  static const routePaywall = '/v1/{project}/paywall';
  static const routePromoRedeem = '/v1/{project}/promo/redeem';
  static const routeBillingClaim = '/v1/{project}/billing/claim';
  /// key: {ru, en}
  static const strings = {
    'settings.language.system': {'ru': 'Как в системе', 'en': 'Same as system'},
    'settings.title': {'ru': 'Настройки', 'en': 'Settings'},
    'settings.theme.system': {'ru': 'Как в системе', 'en': 'Same as system'},
    'settings.theme.dark': {'ru': 'Тёмная', 'en': 'Dark'},
    'settings.theme.light': {'ru': 'Светлая', 'en': 'Light'},
    'settings.updates.stable': {'ru': 'Стабильный', 'en': 'Stable'},
    'settings.updates.beta': {'ru': 'Бета', 'en': 'Beta'},
    'settings.updates.check': {'ru': 'Проверить обновления', 'en': 'Check for updates'},
    'settings.updates.current': {'ru': 'У вас последняя версия', 'en': 'You have the latest version'},
    'settings.statistics.hint': {'ru': 'Версия, система, запуски и длительность сеансов. Без файлов, имён и адресов.', 'en': 'Version, system, launches and session length. No files, names or addresses.'},
    'settings.crash.ask': {'ru': 'Спрашивать перед отправкой', 'en': 'Ask before sending'},
    'settings.crash.always': {'ru': 'Отправлять всегда', 'en': 'Always send'},
    'settings.crash.never': {'ru': 'Не отправлять', 'en': 'Never send'},
    'settings.data.export': {'ru': 'Выгрузить мои данные', 'en': 'Export my data'},
    'settings.data.delete': {'ru': 'Удалить мои данные', 'en': 'Delete my data'},
    'settings.data.reset': {'ru': 'Сбросить настройки', 'en': 'Reset settings'},
    'consent.title': {'ru': 'Помочь улучшить приложение {product}?', 'en': 'Help improve {product}?'},
    'consent.body': {'ru': '{product} может отправлять в студию обезличенную статистику: версию, систему, запуски и длительность сеансов. Файлы, имена и адреса не отправляются. Решение можно изменить в настройках.', 'en': '{product} can send anonymous statistics to the studio: version, system, launches and session length. Files, names and addresses are never sent. You can change this in settings.'},
    'consent.updates': {'ru': 'Проверка обновлений работает отдельно и передаёт версию, систему и случайный номер установки.', 'en': 'Update checks work separately and send the version, the system and a random install number.'},
    'consent.yes': {'ru': 'Отправлять статистику', 'en': 'Send statistics'},
    'consent.no': {'ru': 'Не отправлять', 'en': 'Do not send'},
    'update.available': {'ru': 'Доступна версия {version}', 'en': 'Version {version} is available'},
    'update.whats_new': {'ru': 'Что нового', 'en': 'What is new'},
    'update.install': {'ru': 'Обновить', 'en': 'Update'},
    'update.restart': {'ru': 'Перезапустить', 'en': 'Restart'},
    'update.later': {'ru': 'Позже', 'en': 'Later'},
    'feedback.title': {'ru': 'Обратная связь', 'en': 'Feedback'},
    'feedback.problem': {'ru': 'Сообщить о проблеме', 'en': 'Report a problem'},
    'feedback.message': {'ru': 'Что случилось или что стоит улучшить', 'en': 'What happened or what could be better'},
    'feedback.email': {'ru': 'Адрес для ответа, необязательно', 'en': 'Reply address, optional'},
    'feedback.screenshot': {'ru': 'Приложить снимок экрана', 'en': 'Attach a screenshot'},
    'feedback.log': {'ru': 'Приложить журнал работы', 'en': 'Attach the log'},
    'feedback.meta': {'ru': 'Вместе с сообщением уйдут версия, система, язык и название экрана.', 'en': 'The message is sent with the version, system, language and screen name.'},
    'feedback.send': {'ru': 'Отправить', 'en': 'Send'},
    'feedback.sent': {'ru': 'Сообщение отправлено. Номер обращения: {id}.', 'en': 'Message sent. Reference: {id}.'},
    'feedback.failed': {'ru': 'Не удалось отправить. Текст сохранён, попробуйте ещё раз.', 'en': 'Could not send. Your text is saved, try again.'},
    'feedback.rate_limited': {'ru': 'Слишком много обращений подряд. Попробуйте через несколько минут.', 'en': 'Too many messages in a row. Try again in a few minutes.'},
    'feedback.too_large': {'ru': 'Вложения слишком большие. Уберите снимок или журнал и отправьте ещё раз.', 'en': 'The attachments are too large. Remove the screenshot or the log and send again.'},
    'feedback.email_invalid': {'ru': 'Проверьте адрес для ответа или оставьте поле пустым.', 'en': 'Check the reply address or leave the field empty.'},
    'feedback.fallback': {'ru': 'Можно написать и на почту: {email}', 'en': 'You can also write to {email}'},
    'crash.title': {'ru': 'Приложение {product} закрылось из-за ошибки', 'en': '{product} closed because of an error'},
    'crash.body': {'ru': 'Отчёт поможет её исправить. Перед отправкой можно посмотреть, что в нём.', 'en': 'A report helps fix it. You can see what is in it before sending.'},
    'crash.show': {'ru': 'Показать отчёт', 'en': 'Show the report'},
    'crash.send': {'ru': 'Отправить отчёт', 'en': 'Send the report'},
    'crash.skip': {'ru': 'Не отправлять', 'en': 'Do not send'},
    'about.version': {'ru': 'Версия {version}', 'en': 'Version {version}'},
    'about.site': {'ru': 'Сайт продукта', 'en': 'Product website'},
    'about.licences': {'ru': 'Лицензии третьих сторон', 'en': 'Third-party licences'},
    'about.legal': {'ru': 'Правовая информация', 'en': 'Legal information'},
    'about.privacy': {'ru': 'Конфиденциальность', 'en': 'Privacy'},
    'about.copy': {'ru': 'Скопировать сведения', 'en': 'Copy details'},
    'support.link': {'ru': 'Поддержать проект', 'en': 'Support the project'},
    'support.note': {'ru': 'Добровольный подарок студии: он ничего не открывает, всё остаётся бесплатным.', 'en': 'A voluntary gift to the studio: it unlocks nothing, and everything stays free.'},
    'licence.restore': {'ru': 'Восстановить покупку', 'en': 'Restore purchase'},
    'licence.have_key': {'ru': 'У меня есть ключ', 'en': 'I have a key'},
    'price.tax.included': {'ru': 'включая НДС', 'en': 'incl. VAT'},
    'price.tax.included_named': {'ru': 'включая {tax}', 'en': 'incl. {tax}'},
    'price.tax.added': {'ru': 'плюс налог', 'en': 'plus tax'},
    'action.not_now': {'ru': 'Не сейчас', 'en': 'Not now'},
    'action.close': {'ru': 'Закрыть', 'en': 'Close'},
    'dialog.unsaved.title': {'ru': 'Закрыть без сохранения?', 'en': 'Close without saving?'},
    'dialog.unsaved.body': {'ru': 'То, что вы ввели в этом окне, пропадёт.', 'en': 'What you entered in this window will be lost.'},
    'dialog.unsaved.keep': {'ru': 'Продолжить ввод', 'en': 'Keep editing'},
    'dialog.unsaved.discard': {'ru': 'Закрыть без сохранения', 'en': 'Close without saving'},
    'tour.start': {'ru': 'Показать тур', 'en': 'Take the tour'},
    'tour.next': {'ru': 'Дальше', 'en': 'Next'},
    'tour.back': {'ru': 'Назад', 'en': 'Back'},
    'tour.skip': {'ru': 'Пропустить', 'en': 'Skip'},
    'tour.done': {'ru': 'Готово', 'en': 'Done'},
    'tour.step': {'ru': 'Шаг {n} из {total}', 'en': 'Step {n} of {total}'},
    'tour.restart': {'ru': 'Показать туры заново', 'en': 'Show tours again'},
    'settings.section.general': {'ru': 'Общие', 'en': 'General'},
    'settings.section.appearance': {'ru': 'Внешний вид', 'en': 'Appearance'},
    'settings.section.product': {'ru': 'Разделы продукта', 'en': 'Product sections'},
    'settings.section.hotkeys': {'ru': 'Горячие клавиши', 'en': 'Keyboard shortcuts'},
    'settings.section.account': {'ru': 'Аккаунт и лицензия', 'en': 'Account and licence'},
    'settings.section.updates': {'ru': 'Обновления', 'en': 'Updates'},
    'settings.section.privacy': {'ru': 'Конфиденциальность', 'en': 'Privacy'},
    'settings.section.advanced': {'ru': 'Дополнительно', 'en': 'Advanced'},
    'settings.section.about': {'ru': 'О программе', 'en': 'About'},
    'settings.language.label': {'ru': 'Язык', 'en': 'Language'},
    'settings.recommendations.label': {'ru': 'Рекомендации продуктов ProAnima', 'en': 'ProAnima product recommendations'},
    'settings.theme.mode.label': {'ru': 'Тема', 'en': 'Theme'},
    'settings.theme.palette.label': {'ru': 'Палитра', 'en': 'Palette'},
    'settings.updates.auto.label': {'ru': 'Проверять обновления автоматически', 'en': 'Check for updates automatically'},
    'settings.updates.channel.label': {'ru': 'Канал обновлений', 'en': 'Update channel'},
    'settings.statistics.enabled.label': {'ru': 'Отправлять статистику использования', 'en': 'Send usage statistics'},
    'settings.crash_reports.label': {'ru': 'Отчёты об ошибках', 'en': 'Crash reports'},
    'settings.server_reports.label': {'ru': 'Сообщать серверу о работе подключения', 'en': 'Send connection health to the server'},
    'settings.notifications.label': {'ru': 'Уведомления', 'en': 'Notifications'},
    'settings.sound.signals.label': {'ru': 'Звуковые сигналы', 'en': 'Sound signals'},
    'settings.sound.effects.label': {'ru': 'Звуки интерфейса', 'en': 'Interface sounds'},
    'settings.tours.label': {'ru': 'Показывать туры знакомства', 'en': 'Show guided tours'},
    'settings.haptics.label': {'ru': 'Вибрация', 'en': 'Haptics'},
    'licence.state.none': {'ru': 'Без лицензии', 'en': 'No licence'},
    'licence.state.trial': {'ru': 'Пробный период', 'en': 'Trial'},
    'licence.state.active': {'ru': 'Активна', 'en': 'Active'},
    'licence.state.expiring': {'ru': 'Истекает', 'en': 'Expiring'},
    'licence.state.offline': {'ru': 'Нет связи с сервером лицензий', 'en': 'Licence server unreachable'},
    'licence.state.grace': {'ru': 'Льготный период', 'en': 'Grace period'},
    'licence.state.payment_failed': {'ru': 'Платёж не прошёл', 'en': 'Payment failed'},
    'licence.state.expired': {'ru': 'Истекла', 'en': 'Expired'},
    'licence.state.mismatch': {'ru': 'Не подходит к этой установке', 'en': 'Does not match this installation'},
  };
}
