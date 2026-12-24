import 'dart:io';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart' show Locale;

import '../l10n/app_localizations.dart';
import '../ui/common.dart' show describeState;
import 'app_state.dart';
import 'locale_controller.dart';
import 'models.dart';

/// The brand's state marks on the tray icon and the taskbar button
/// (ProAnima Brand, rule `sys-state`): a mark in the bottom-right corner
/// whose shape carries the meaning, the colour only supports it. The names
/// are the brand's and name the icon files in `assets/tray/`
/// (packaging/windows/assets/make_assets.py).
enum TrayMark {
  /// A dot in pa-success: running.
  live,

  /// An arc in the product accent, turning once per 1400 ms: working.
  working,

  /// A cross in pa-critical: not working, and it will not pass by itself.
  error,

  /// A ring in pa-dim: switched off or no network.
  offline,
}

/// What the VPN is doing at a glance, and the mark that shows it.
enum TrayState {
  /// Connected, traffic goes through the VPN.
  on(TrayMark.live),

  /// Wanted but not up yet: starting, retrying, every route down.
  connecting(TrayMark.working),

  /// The kill switch holds the internet closed, the core is not running, or
  /// the VPN runs but names do not resolve through it.
  blocked(TrayMark.error),

  /// The VPN is off (the private network may still run). The brand's ring
  /// for "switched off", not a bare mark: whether the VPN protects the
  /// computer is what the tray is there to show (`sys-state-when`).
  off(TrayMark.offline);

  const TrayState(this.mark);

  /// The mark on the tray icon.
  final TrayMark mark;

  /// The overlay on the taskbar button while the window is minimised or
  /// hidden (rule `sys-overlay`): only for a state that needs to be seen,
  /// an error or no connection while one is wanted; null for none.
  TrayMark? get overlay => switch (this) {
    blocked || connecting => mark,
    on || off => null,
  };
}

TrayState trayStateFor(CoreStatus? st, {required bool coreDown}) {
  if (coreDown) return TrayState.blocked;
  if (st == null) return TrayState.off;
  // Paused on a trusted Wi-Fi, or all direct: not protected, and the ring
  // says so (the tooltip says why).
  if (st.trustedPause || st.allDirect) return TrayState.off;
  // Another VPN took the route: the tunnel runs, but carries nothing.
  if (st.connected && st.routeTakenBy.isNotEmpty) return TrayState.blocked;
  if (st.connected) {
    if (st.failover.mode == Mode.reconnecting) return TrayState.connecting;
    return st.dnsFailing || st.failover.pinnedDown ? TrayState.blocked : TrayState.on;
  }
  if (st.wanted) return st.blocking ? TrayState.blocked : TrayState.connecting;
  return TrayState.off;
}

/// Keeps the tray icon (drawn by the runner: windows/runner/flutter_window.cpp,
/// linux/runner/tray.cc) in step with the app state: mark, taskbar overlay,
/// tooltip and menu.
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

  /// Windows' and Linux's tray icon and macOS' menu bar item
  /// (app/apple/App/StatusItem.swift).
  static bool get supported => Platform.isWindows || Platform.isLinux || Platform.isMacOS;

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
        await state.installUpdate(show: false, home: true);
        // Refused: the tray has nowhere to say why, the home screen does.
        if (state.homeError != null) await _channel.invokeMethod<void>('show');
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
    final coreDown = state.coreDown;
    final tray = trayStateFor(st, coreDown: coreDown);
    final look = describeState(l, st, now);
    final headline = coreDown
        ? (state.restartNeeded
              ? l.updateRestartTitle
              : state.coreNotAnswering
              ? l.coreNotAnsweringTitle
              : l.coreNotRunningTitle)
        : '${look.title} · ${look.subtitle}';
    // The tooltip holds at most 127 characters.
    final update = state.update;
    var tooltip = '${l.appTitle}\n$headline';
    if (update.ready) tooltip = '$tooltip\n${l.updateReady(update.latest)}';
    if (tooltip.length > 127) tooltip = '${tooltip.substring(0, 126)}…';
    final active = st?.active == true;
    return {
      'state': tray.name,
      'mark': tray.mark.name,
      // Empty for no overlay; the label is what a screen reader says for it.
      'overlay': tray.overlay?.name ?? '',
      'overlayLabel': '${l.appTitle}: $headline',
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
