import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;

import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart' show PlatformException, SystemChrome, SystemUiOverlayStyle;

import 'core/android_bridge.dart';
import 'core/app_state.dart';
import 'core/core_client.dart';
import 'core/link_channel.dart';
import 'core/link_offer.dart';
import 'core/locale_controller.dart';
import 'core/tray.dart';
import 'core/user_dirs.dart';
import 'core/window_frame.dart';
import 'theme/tokens.dart';
import 'l10n/app_localizations.dart';
import 'theme/theme.dart';
import 'ui/about.dart' show registerFontLicences;
import 'ui/feedback.dart' show appScreenKey;
import 'ui/notification_prompt.dart';
import 'ui/shell.dart';

/// The navigator of the app on screen: a dialog shown from outside the
/// widget tree (the notification question before a connect) opens on it.
/// Each app has its own key, so a new app never takes over the routes of
/// the one it replaces.
GlobalKey<NavigatorState>? _navigator;

/// Android, before a connect: the VPN permission (the system's dialog,
/// once), then, the first time, the question about notifications; the VPN
/// starts whatever the answer to that.
Future<bool> _beforeConnectOnAndroid() async {
  if (!await AndroidBridge.prepareVpn()) return false;
  final context = _navigator?.currentContext;
  if (context != null && context.mounted) await askNotificationsOnce(context);
  return true;
}

/// Android, iOS and macOS: starts the core inside the app (on iOS while the
/// tunnel is off; on macOS in the system extension: docs/apple.md) and
/// returns its state folder. If
/// the core does not start (its port taken by another copy, a full disk),
/// the app still opens, shows that the core is not running and tries again
/// every few seconds: a blank screen would tell nobody anything.
Future<String> _startCoreOnAndroid() async {
  try {
    return await AndroidBridge.start();
  } on PlatformException catch (e) {
    debugPrint('nearspan: the core did not start: ${e.message}');
    var trying = false;
    Timer.periodic(const Duration(seconds: 5), (timer) async {
      if (trying) return; // the last try has not answered yet
      trying = true;
      try {
        await AndroidBridge.start();
        timer.cancel();
      } on PlatformException {
        // Still not running; the next tick tries again.
      } finally {
        trying = false;
      }
    });
    final dir = e.details;
    if (dir is String && dir.isNotEmpty) return dir;
    rethrow;
  }
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  registerFontLicences();
  final AppState state;
  final LocaleController locale;
  final coreInApp = Platform.isAndroid || Platform.isIOS || Platform.isMacOS;
  if (coreInApp) {
    // The core runs inside the app (on iOS, or in its packet tunnel; on
    // macOS in the system extension, which hands its port and token over);
    // its access file (api.json: the port and the token) and the UI
    // settings live in the app's private files (the App Group on Apple).
    final stateDir = await _startCoreOnAndroid();
    locale = LocaleController(File('$stateDir/ui.json'));
    state = AppState(
      CoreClient(
        base: Uri.parse('http://127.0.0.1:${CoreClient.defaultPort}'),
        tokenFile: File('$stateDir/api.json'),
        tokenSource: Platform.isMacOS ? AndroidBridge.token : null,
      ),
      // Apple: the VPN configuration, then the core moves to the tunnel.
      beforeConnect: Platform.isAndroid ? _beforeConnectOnAndroid : AndroidBridge.prepareVpn,
      offers: ClipboardOffers.besides(File('$stateDir/ui.json')),
    );
  } else {
    locale = LocaleController.forUser();
    state = AppState(
      CoreClient.fromEnvironment(),
      offers: ClipboardOffers.besides(File('${userConfigDir()}${Platform.pathSeparator}ui.json')),
    );
  }
  await locale.load();
  // The language picked in the installer, once (Windows). The answer about
  // statistics given there is taken by the core.
  await locale.takeSetupChoice(LocaleController.setupChoiceFile());
  // Started in the tray at sign-in: no window to feed until it is opened.
  if (args.contains('--tray')) state.setVisible(false);
  state.start();
  // nearspan://enroll links from a relay's panel fill the connect step.
  if (coreInApp || Platform.isWindows || Platform.isLinux) LinkChannel.listen(state.openLink);
  // Windows, Linux and macOS: the tray icon (the menu bar item) shows the
  // VPN's state; the window can be closed.
  TrayController(state, locale).start();
  runApp(NearspanApp(state: state, locale: locale));
}

class NearspanApp extends StatefulWidget {
  const NearspanApp({super.key, required this.state, required this.locale});
  final AppState state;
  final LocaleController locale;

  @override
  State<NearspanApp> createState() => _NearspanAppState();
}

class _NearspanAppState extends State<NearspanApp> with WidgetsBindingObserver {
  final _navigatorKey = GlobalKey<NavigatorState>();
  AppState get state => widget.state;
  LocaleController get locale => widget.locale;

  @override
  void initState() {
    super.initState();
    _navigator = _navigatorKey;
    WidgetsBinding.instance.addObserver(this);
    locale.addListener(_themeChanged);
    _applyTheme();
  }

  @override
  void dispose() {
    locale.removeListener(_themeChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() => _themeChanged();

  /// Puts the chosen palette in the chosen mode ("system" follows the
  /// system's light or dark setting) into Pa; true when it changed.
  bool _applyTheme() {
    final system = WidgetsBinding.instance.platformDispatcher.platformBrightness;
    final dark = switch (locale.themeMode) {
      'dark' => true,
      'light' => false,
      _ => system == Brightness.dark,
    };
    final changed = Pa.scheme.palette != locale.palette || Pa.dark != dark || !_applied;
    if (!changed) return false;
    _applied = true;
    Pa.use(locale.palette, dark: dark);
    WindowFrame.set(dark: dark);
    // Android: the transparent bars take light icons in the dark, dark ones
    // in the light (ProAnima Brand, sys-edge-bars).
    SystemChrome.setSystemUIOverlayStyle(dark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark);
    return true;
  }

  bool _applied = false;

  void _themeChanged() {
    if (!_applyTheme() || !mounted) return;
    // Every widget reads its colours from Pa when it builds: build them all.
    void rebuild(Element e) {
      e.markNeedsBuild();
      e.visitChildren(rebuild);
    }

    (context as Element).visitChildren(rebuild);
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([state, locale]),
      builder: (context, _) => MaterialApp(
        navigatorKey: _navigatorKey,
        title: 'Nearspan',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        locale: locale.locale,
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [
          AppLocalizations.delegate,
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        // Only languages we fully support are picked automatically.
        localeResolutionCallback: (device, supported) {
          for (final s in supported) {
            if (s.languageCode == device?.languageCode) return s;
          }
          return const Locale('en');
        },
        // The window as "Attach a screenshot" of the feedback form takes it.
        builder: (context, child) => RepaintBoundary(key: appScreenKey, child: child),
        home: Shell(state: state, locale: locale),
      ),
    );
  }
}
