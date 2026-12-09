import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' show Locale;

import '../l10n/app_localizations.dart';
import '../ui/common.dart' show describeState;
import 'app_state.dart';
import 'locale_controller.dart';
import 'models.dart';

/// The tray icon's colour: what the VPN is doing at a glance.
enum TrayState {
  /// Connected, traffic goes through the VPN.
  on,

  /// Wanted but not up yet: starting, retrying, every route down.
  connecting,

  /// The kill switch holds the internet closed, or the core is not running.
  blocked,

  /// The VPN is off (the private network may still run).
  off,
}

TrayState trayStateFor(CoreStatus? st, {required bool coreDown}) {
  if (coreDown) return TrayState.blocked;
  if (st == null) return TrayState.off;
  if (st.connected) {
    return st.failover.mode == Mode.reconnecting ? TrayState.connecting : TrayState.on;
  }
  if (st.wanted) return st.blocking ? TrayState.blocked : TrayState.connecting;
  return TrayState.off;
}

/// Keeps the Windows tray icon (drawn by the runner, see flutter_window.cpp)
/// in step with the app state: colour, tooltip and menu.
class TrayController {
  TrayController(this.state, this.locale, {MethodChannel? channel})
    : _channel = channel ?? const MethodChannel('nearspan/tray');

  final AppState state;
  final LocaleController locale;
  final MethodChannel _channel;
  String _last = '';

  static const _idToggle = 1;
  static const _idOpen = 2;
  static const _idQuit = 3;
  static const _idUpdate = 4;

  static bool get supported => Platform.isWindows;

  void start() {
    if (!supported) return;
    _channel.setMethodCallHandler(_onCall);
    state.quitApp = () => _channel.invokeMethod<void>('quit');
    state.addListener(_push);
    locale.addListener(_push);
    _push();
  }

  Future<dynamic> _onCall(MethodCall call) async {
    if (call.method == 'visible') {
      // The window went to the tray, was minimised, or came back.
      state.setVisible(call.arguments == true);
      return null;
    }
    if (call.method != 'menu') return null;
    switch (call.arguments as int?) {
      case _idToggle:
        await state.toggleConnection();
      case _idOpen:
        await _channel.invokeMethod<void>('show');
      case _idQuit:
        await _channel.invokeMethod<void>('quit');
      case _idUpdate:
        // From the tray: the app comes back in the tray after the update.
        await state.installUpdate(show: false);
    }
    return null;
  }

  AppLocalizations _l10n() {
    final want = locale.locale ?? PlatformDispatcher.instance.locale;
    final match = AppLocalizations.supportedLocales.where((s) => s.languageCode == want.languageCode);
    return lookupAppLocalizations(match.isEmpty ? const Locale('en') : match.first);
  }

  /// What the runner shows; exposed for tests.
  Map<String, Object> describe(DateTime now) {
    final l = _l10n();
    final st = state.status;
    final coreDown = state.error == 'core-not-running';
    final tray = trayStateFor(st, coreDown: coreDown);
    final look = describeState(l, st, now);
    final headline = coreDown ? l.coreNotRunningTitle : '${look.title} · ${look.subtitle}';
    // The tooltip holds at most 127 characters.
    final update = state.update;
    var tooltip = '${l.appTitle}\n$headline';
    if (update.ready) tooltip = '$tooltip\n${l.updateReady(update.latest)}';
    if (tooltip.length > 127) tooltip = '${tooltip.substring(0, 126)}…';
    final active = st?.active == true;
    return {
      'state': tray.name,
      'tooltip': tooltip,
      'items': [
        {'id': 100, 'label': headline, 'enabled': false},
        {'separator': true},
        {'id': _idToggle, 'label': active ? l.disconnect : l.connect, 'enabled': (active || st?.canConnect == true) && !coreDown},
        {'id': _idOpen, 'label': l.trayOpen, 'bold': true},
        if (update.ready) ...[
          {'separator': true},
          {'id': _idUpdate, 'label': l.updateInstallVersion(update.latest)},
        ],
        {'separator': true},
        {'id': _idQuit, 'label': l.trayQuit},
      ],
    };
  }

  void _push() {
    final args = describe(DateTime.now());
    final key = args.toString();
    if (key == _last) return;
    _last = key;
    _channel.invokeMethod<void>('update', args).catchError((Object _) {});
  }
}
