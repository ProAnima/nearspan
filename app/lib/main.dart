import 'package:material_ui/material_ui.dart';
import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;

import 'dart:io';

import 'core/android_bridge.dart';
import 'core/app_state.dart';
import 'core/core_client.dart';
import 'core/link_channel.dart';
import 'core/locale_controller.dart';
import 'core/tray.dart';
import 'l10n/app_localizations.dart';
import 'theme/theme.dart';
import 'ui/shell.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final AppState state;
  final LocaleController locale;
  if (Platform.isAndroid) {
    // The core runs inside the app; its token and the UI settings live in
    // the app's private files.
    final stateDir = await AndroidBridge.start();
    locale = LocaleController(File('$stateDir/ui.json'));
    state = AppState(
      CoreClient(base: Uri.parse('http://127.0.0.1:47321'), tokenFile: File('$stateDir/api.token')),
      beforeConnect: AndroidBridge.prepareVpn,
    );
  } else {
    locale = LocaleController.forUser();
    state = AppState(CoreClient.fromEnvironment());
  }
  await locale.load();
  // Started in the tray at sign-in: no window to feed until it is opened.
  if (args.contains('--tray')) state.setVisible(false);
  state.start();
  // nearspan://enroll links from a relay's panel fill the connect step.
  if (Platform.isAndroid || Platform.isWindows) LinkChannel.listen(state.openLink);
  // Windows: the tray icon shows the VPN's state; the window can be closed.
  TrayController(state, locale).start();
  runApp(NearspanApp(state: state, locale: locale));
}

class NearspanApp extends StatelessWidget {
  const NearspanApp({super.key, required this.state, required this.locale});
  final AppState state;
  final LocaleController locale;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([state, locale]),
      builder: (context, _) => MaterialApp(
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
        home: Shell(state: state, locale: locale),
      ),
    );
  }
}
