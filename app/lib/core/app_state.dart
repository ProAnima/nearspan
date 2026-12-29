import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'autostart.dart';
import 'android_bridge.dart';
import 'core_client.dart';
import 'enroll_input.dart';
import 'enroll_links.dart';
import 'feedback.dart';
import 'link_offer.dart';
import 'linux_update.dart';
import 'models.dart';
import 'system_restart.dart';

/// Single source of truth for the UI. Polls the core and exposes actions.
class AppState extends ChangeNotifier {
  AppState(
    this.core, {
    Autostart? autostart,
    String? windowsAccount,
    this.beforeConnect,
    FeedbackClient? feedback,
    ClipboardOffers? offers,
    DateTime Function()? now,
    this.system = const SystemRestart(),
  }) : autostart = autostart ?? Autostart.forPlatform(),
       windowsAccount = windowsAccount ?? currentWindowsAccount(),
       feedback = feedback ?? FeedbackClient(),
       offers = offers ?? ClipboardOffers(),
       now = now ?? DateTime.now;

  /// The clock of [statusAt] and [coreNotAnswering] (tests replace it).
  final DateTime Function() now;

  /// The clipboard texts already offered ([offerFromClipboard]).
  final ClipboardOffers offers;

  /// Runs before connecting; false stops the connect (Android: the VPN
  /// permission dialog was declined).
  final Future<bool> Function()? beforeConnect;

  final CoreClient core;
  final Autostart autostart;

  /// Restarts the computer, and knows whether an update waits for that.
  final SystemRestart system;

  /// No core runs because an update finishes only after a restart of the
  /// computer (looked up while the core does not answer).
  bool restartNeeded = false;
  DateTime? _restartLooked;

  /// Asks for the mark of such an update, at most every ten seconds.
  Future<void> _lookForRestart() async {
    final at = _restartLooked;
    if (!system.supported || (at != null && now().difference(at) < const Duration(seconds: 10))) return;
    _restartLooked = now();
    final needed = await system.needed();
    if (needed == restartNeeded || statusError == null) return;
    restartNeeded = needed;
    _notify();
  }

  /// Sends the feedback form to ProAnima Hub.
  final FeedbackClient feedback;

  /// The signed-in Windows account (PC\name); the RDP setup lets it sign in.
  final String windowsAccount;

  /// The window opens when the user signs in (HKCU Run).
  bool launchAtLogin = false;

  CoreStatus? status;
  LocalSettings _settings = const LocalSettings();

  /// The core's settings as last read or saved.
  LocalSettings get settings => _settings;
  set settings(LocalSettings next) {
    _settings = next;
    previousInstallIds = [
      for (final id in {...next.previousInstallIds, ...previousInstallIds})
        if (!_closedInstallIds.contains(id)) id,
    ];
  }

  /// The install numbers replaced because the statistics were turned off,
  /// the latest first, until the person closes the message about each
  /// (ProAnima Brand `stat-number-old`). In memory only. The core keeps them
  /// too, but one that starts again has forgotten them (on iOS the tunnel's
  /// core takes over from the app's), and they cannot be found anywhere else.
  List<String> previousInstallIds = const [];
  final _closedInstallIds = <String>{};

  /// Closes the message about the previous number [id]. Not a [_run] action:
  /// it holds no other control, and with the core gone it is closed here.
  Future<void> closePreviousInstallId(String id) async {
    _closedInstallIds.add(id);
    previousInstallIds = [...previousInstallIds.where((p) => p != id)];
    _notify();
    try {
      await core.closePreviousInstallId(id);
    } on Object {
      // The core forgets it when it stops; here it stays closed.
    }
  }

  /// The core's settings have been read at least once: until then the app
  /// does not know whether the statistics question was answered.
  bool settingsLoaded = false;
  List<TrafficRecord> connections = const [];
  List<RouteEvent> events = const [];
  MeshInfo mesh = const MeshInfo.empty();
  EnrollmentInfo enrollment = const EnrollmentInfo.none();
  UpdateInfo update = const UpdateInfo.none();

  /// Set by the tray on Windows: closes the app before an update installs.
  Future<void> Function()? quitApp;
  RdpStatus rdp = const RdpStatus.unknown();
  final Map<String, PathInfo> paths = {};

  /// 'core-not-running' or a message from the core; null when all is well.
  /// Every refresh sets it anew: a screen that asks how its own action went
  /// reads [actionError] instead.
  String? error;

  /// How the last action went: its message when it failed ('busy' when it
  /// was refused because another one was under way), null when it worked.
  /// Refreshes do not touch it.
  String? actionError;

  /// The last failure of the connect button or of a press on a route, shown
  /// on the home screen until such an action works.
  String? homeError;
  String homeErrorCode = '';

  /// When the core last answered with its state: with the core gone, what
  /// the screens show is as of then.
  DateTime? statusAt;

  /// Why the last request for the state failed; null when it was answered.
  String? statusError;

  /// How long the state may go unanswered before the screens stop showing
  /// the last one as the present: a request lost while the core restarts
  /// does not count, a core that stopped answering does.
  static const coreSilence = Duration(seconds: 6);

  /// The core runs (its port takes the request) but has not answered with
  /// its state for [coreSilence]: it is hung, or drops every request. The
  /// screens used to go on showing its last state, "Protected" too, for as
  /// long as it stayed so.
  bool get coreNotAnswering {
    final e = statusError;
    if (e == null || !(e == 'core-timeout' || e.startsWith('core-connection'))) return false;
    final at = statusAt;
    return at == null || now().difference(at) >= coreSilence;
  }

  /// The core cannot tell its state: not running, or not answering. What
  /// [status] says is old news then.
  bool get coreDown => error == 'core-not-running' || coreNotAnswering;

  /// What is typed in the pages' fields, by field: a page is gone when
  /// another section opens. In memory only, and only until it is done or
  /// the person's data is deleted: a draft may hold a key.
  final drafts = <String, String>{};

  /// Changes a draft (null: there is none) from outside its field, also when
  /// the page has been left or opened anew: the field, if any, follows.
  void setDraft(String field, String? text) {
    text == null ? drafts.remove(field) : drafts[field] = text;
    _notify();
  }

  /// Hides [homeError] (its close button on the home screen).
  void dismissHomeError() {
    homeError = null;
    homeErrorCode = '';
    _notify();
  }

  /// Machine code of the last failed action (invalid_code, revoked, ...).
  String errorCode = '';

  /// The rule set entry the core refused in the last failed action.
  String errorEntry = '';

  /// A settings action is under way: its controls wait for it.
  bool busy = false;

  /// The connect button's own press is under way. It is not tied to [busy]:
  /// a slow action elsewhere (refreshing subscriptions, entering a code)
  /// must never lock the one button that turns the VPN off.
  bool toggling = false;

  /// The press under way is a connect whose answer has not come yet (a slow
  /// start answers after up to three seconds): the button already reads
  /// "disconnect", and pressing it calls the start off.
  bool connectPending = false;
  bool _calledOff = false;

  Timer? _timer;
  bool _disposed = false;
  bool _started = false;
  bool _visible = true;

  static const _period = Duration(seconds: 2);

  void start() {
    _started = true;
    autostart.enabled().then((v) {
      launchAtLogin = v;
      _notify();
    });
    refresh();
    _schedule();
  }

  /// The window is on screen (or not): hidden, nothing reads the traffic
  /// log, the devices or the settings, so they are not asked for every two
  /// seconds. On Windows the tray (on macOS the menu bar item) still shows
  /// the state; on a phone nothing does, and the polling stops until the app
  /// is opened again.
  void setVisible(bool visible) {
    if (visible == _visible) return;
    _visible = visible;
    if (!_started) return;
    _schedule();
    // Not refresh(): that would join a refresh begun while hidden, which
    // asks for the state only, and the screens would show what they had
    // when the window was closed until the next tick.
    if (visible) _refreshAfter();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    if (_disposed || (!_visible && !Platform.isWindows && !Platform.isLinux && !Platform.isMacOS)) return;
    _timer = Timer.periodic(_period, (_) => refresh());
  }

  /// The refresh under way: the 2-second timer and actions join it instead
  /// of piling more requests on a core that answers slowly.
  Future<void>? _refreshing;

  Future<void> refresh() => _refreshing ??= _refresh().whenComplete(() => _refreshing = null);

  /// A refresh that starts after now: one already under way may have read
  /// the core before an action changed it.
  Future<void> _refreshAfter() async {
    await _refreshing;
    await refresh();
  }

  Future<void> _refresh() async {
    try {
      // The state first, and shown at once: the button and the big status
      // must not wait for the slower answers (the Remote Desktop checklist,
      // a long traffic log).
      status = await core.status();
      statusAt = now();
      statusError = null;
      restartNeeded = false;
      error = null;
      _expireSpeeds();
      _notify();
      String? failed;
      Future<void> part(Future<void> Function() load) async {
        try {
          await load();
        } on CoreException catch (e) {
          failed ??= e.message;
        } on Object catch (e) {
          // An answer the app cannot read must not stop the refreshes.
          failed ??= '$e';
        }
      }

      await Future.wait([
        part(() async {
          try {
            update = await core.update();
          } on CoreException catch (e) {
            // An older core has no updater: keep "none".
            if (e.status == null) rethrow;
          }
        }),
        // With the window hidden only the tray is looking: the state and
        // a waiting update are all it shows.
        if (_visible) ...[
          part(() async {
            final tr = await core.traffic();
            connections = tr.connections.reversed.toList();
            events = tr.events.reversed.toList();
          }),
          part(() async {
            final had = settings;
            final read = await core.settings();
            // Saved meanwhile: this answer may be from before that.
            if (identical(settings, had)) settings = read;
            settingsLoaded = true;
          }),
          part(() async {
            mesh = await core.devices();
            _prunePaths();
          }),
          part(() async => enrollment = await core.enrollment()),
          part(() async => rdp = await core.rdp(user: windowsAccount)),
        ],
      ]);
      // The core has just answered with its state: one of the slower
      // answers that did not come does not make it "not running" (the home
      // screen would call its state unknown); the next refresh tells.
      error = failed == 'core-not-running' ? null : failed;
    } on CoreException catch (e) {
      // Only core.status() gets here: the other answers catch their own.
      error = statusError = e.message;
    } on Object catch (e) {
      error = statusError = '$e';
    }
    if (statusError != null) unawaited(_lookForRestart());
    _notify();
  }

  /// The last action asked for through [queued]: over, or still to come.
  Future<void> _last = Future.value();

  /// How long an action waits for the ones before it.
  static const _patience = Duration(seconds: 10);

  /// Does [action] after the actions asked for before it, each with its
  /// refresh: quick presses are done one after another, where [_run] would
  /// refuse the second. What [action] saves is to be read in it, not before.
  /// Behind an action that takes too long it is refused after all ("busy").
  Future<T> queued<T>(Future<T> Function() action) async {
    final before = _last;
    final over = Completer<void>();
    _last = over.future;
    try {
      await before.timeout(_patience, onTimeout: () {});
      await _idle();
      return await action();
    } finally {
      over.complete();
    }
  }

  /// Waits for an action under way that is not in the queue.
  Future<void> _idle() async {
    var patient = true;
    while (busy && patient) {
      final done = Completer<void>();
      void check() {
        if (!busy && !done.isCompleted) done.complete();
      }

      addListener(check);
      await done.future.timeout(_patience, onTimeout: () => patient = false);
      removeListener(check);
    }
  }

  Future<void> _run(Future<void> Function() action, {bool toggle = false, bool home = false}) async {
    home = home || toggle;
    if (toggle ? toggling : busy) {
      // Refused, not done: the screen that asked must not report success.
      error = actionError = 'busy';
      errorCode = 'busy';
      errorEntry = '';
      if (home) {
        homeError = 'busy';
        homeErrorCode = 'busy';
      }
      _notify();
      return;
    }
    if (toggle) {
      toggling = true;
    } else {
      busy = true;
    }
    _notify();
    String? failed;
    var failedCode = '';
    var failedEntry = '';
    try {
      await action();
    } on CoreException catch (e) {
      failed = e.message;
      failedCode = e.code;
      failedEntry = e.entry;
    } on Object catch (e) {
      // Anything unexpected is still shown where the user acted.
      failed = '$e';
    } finally {
      if (toggle) {
        toggling = false;
      } else {
        busy = false;
      }
      await _refreshAfter();
      // The refresh must not wipe the action's error before the screen
      // that asked has read it (it clears `error` when the core answers).
      if (failed != null) {
        error = failed;
        errorCode = failedCode;
        errorEntry = failedEntry;
      } else {
        errorCode = '';
        errorEntry = '';
      }
      actionError = failed;
      if (home) {
        homeError = failed;
        homeErrorCode = failedCode;
      } else if (homeErrorCode == 'busy') {
        // A press on the home screen was refused because this action was
        // under way: with it done, "busy" no longer holds.
        homeError = null;
        homeErrorCode = '';
      }
      _notify();
    }
  }

  Future<void> toggleConnection() async {
    if (toggling && connectPending && !_calledOff) {
      // Pressed again before the start was even confirmed: the user changed
      // their mind, and the core lets Off win over a start under way.
      _calledOff = true;
      try {
        status = await core.disconnect();
      } on CoreException {
        // The refresh after the first press shows what came of it.
      }
      _notify();
      return;
    }
    await _toggle();
  }

  /// Turns the VPN off, whatever its state is by now: the way out when it
  /// does not come back. A connect still under way is called off.
  Future<void> turnOff() async {
    if (!toggling) return _run(() async => status = await core.disconnect(), toggle: true);
    _calledOff = true;
    try {
      status = await core.disconnect();
    } on CoreException {
      // The refresh after the first press shows what came of it.
    }
    _notify();
  }

  Future<void> _toggle() => _run(() async {
    if (status?.active == true) {
      status = await core.disconnect();
    } else if (status?.canConnect == false) {
      // Nothing to go through yet: say so before any VPN permission prompt.
      throw CoreException('no-routes', code: 'no_routes');
    } else {
      final hook = beforeConnect;
      if (hook != null && !await hook()) {
        throw CoreException('vpn-permission', code: 'vpn_permission');
      }
      connectPending = true;
      _calledOff = false;
      _notify();
      try {
        // The answer is the new state: show it without waiting for a
        // refresh (unless the start was called off meanwhile).
        final answer = await core.connect();
        if (!_calledOff) status = answer;
      } finally {
        connectPending = false;
      }
    }
  }, toggle: true);

  Future<void> addRule(LocalRule rule) => _run(() async {
    final rules = [rule, ...settings.rules.where((r) => !(r.kind == rule.kind && r.value == rule.value))];
    settings = await core.updateSettings(settings.copyWith(rules: rules));
  });

  /// Adds many rules at once (a pasted list); a rule for the same value
  /// replaces the old one.
  Future<void> addRules(List<LocalRule> added) => _run(() async {
    bool replaced(LocalRule r) => added.any((a) => a.kind == r.kind && a.value == r.value);
    final rules = [...added, ...settings.rules.where((r) => !replaced(r))];
    settings = await core.updateSettings(settings.copyWith(rules: rules));
  });

  Future<void> removeRule(LocalRule rule) => _run(() async {
    final rules = settings.rules.where((r) => !(r.kind == rule.kind && r.value == rule.value)).toList();
    settings = await core.updateSettings(settings.copyWith(rules: rules));
  });

  /// Puts a removed rule back at [index] (an Undo); a rule for the same
  /// value made meanwhile gives way.
  Future<void> insertRule(LocalRule rule, int index) => _run(() async {
    final rules = settings.rules.where((r) => !(r.kind == rule.kind && r.value == rule.value)).toList();
    rules.insert(index.clamp(0, rules.length), rule);
    settings = await core.updateSettings(settings.copyWith(rules: rules));
  });

  Future<void> setRuleSet(String id, bool enabled) => _run(() async {
    settings = await core.updateSettings(settings.copyWith(ruleSets: {...settings.ruleSets, id: enabled}));
  });

  /// Gives a rule set a route of its own and turns the set on; an empty
  /// [routeId] takes it off the route (the set stays as it is).
  Future<void> setRuleSetRoute(String id, String routeId) => _run(() async {
    settings = await core.updateSettings(
      settings.copyWith(
        ruleSets: routeId.isEmpty ? null : {...settings.ruleSets, id: true},
        ruleSetRoutes: {...settings.ruleSetRoutes, id: routeId},
        // A group it had gives way.
        ruleSetGroups: settings.ruleSetGroups.containsKey(id) ? {...settings.ruleSetGroups, id: ''} : null,
      ),
    );
  });

  /// The user's own rule sets with their entries, or null on failure.
  Future<List<OwnRuleSet>?> ownRuleSets() async {
    List<OwnRuleSet>? sets;
    await _run(() async => sets = await core.ruleSets());
    return sets;
  }

  /// One own set with its entries, or null on failure.
  Future<OwnRuleSet?> ownRuleSet(String id) async {
    OwnRuleSet? set;
    await _run(() async => set = await core.ruleSet(id));
    return set;
  }

  /// Creates an own set ([set] without an id) or changes the set [id]; the
  /// set as stored, or null (see [error], [errorCode], [errorEntry]).
  Future<OwnRuleSet?> saveRuleSet(OwnRuleSet set, {String id = ''}) async {
    OwnRuleSet? saved;
    await _run(() async => saved = id.isEmpty ? await core.createRuleSet(set) : await core.updateRuleSet(id, set));
    return saved;
  }

  /// Deletes an own set; true when it is gone.
  Future<bool> deleteRuleSet(String id) async {
    var ok = false;
    await _run(() async {
      await core.deleteRuleSet(id);
      ok = true;
    });
    return ok;
  }

  /// Makes an own set of the relay's set [relayId]; the copy, or null.
  Future<OwnRuleSet?> copyRuleSet(String relayId) async {
    OwnRuleSet? copy;
    await _run(() async => copy = await core.copyRuleSet(relayId));
    return copy;
  }

  /// Sends sets read from files to the core (see CoreClient.importRuleSets).
  Future<RuleSetImportReport?> importRuleSets(
    List<({String file, Map<String, dynamic> set})> files, {
    bool dryRun = false,
  }) async {
    RuleSetImportReport? report;
    await _run(() async => report = await core.importRuleSets(files, dryRun: dryRun));
    return report;
  }

  /// What an own route is for (see CoreClient.setRouteUse).
  Future<void> setRouteUse(String id, {required bool services, bool direct = false}) =>
      _run(() => core.setRouteUse(id, services: services, direct: direct));

  /// Where each route's traffic comes out, as last asked ([checkExit]).
  final exits = <String, ExitInfo>{};

  /// Why the last [checkExit] of a route failed: vpn_off or exit_failed.
  final exitErrors = <String, String>{};

  /// Routes being asked right now.
  final exitsAsked = <String>{};

  /// Asks where traffic through a route comes out. Not a [_run] action:
  /// it changes nothing and must not hold the other controls.
  Future<void> checkExit(String id) async {
    if (!exitsAsked.add(id)) return;
    exitErrors.remove(id);
    _notify();
    try {
      exits[id] = await core.routeExit(id);
      // The check also asks a SOCKS5 proxy about UDP: the status says what
      // it answered. A status that could not be read is read next time.
      try {
        status = await core.status();
      } on Object {
        // Nothing to show differently.
      }
    } on CoreException catch (e) {
      exits.remove(id);
      exitErrors[id] = e.code == 'vpn_off' ? 'vpn_off' : 'exit_failed';
    } on Object {
      exits.remove(id);
      exitErrors[id] = 'exit_failed';
    } finally {
      exitsAsked.remove(id);
    }
    _notify();
  }

  /// The quick mode of this session (CoreClient.setMode).
  Future<void> setQuickMode(String mode) => _run(() async {
    status = await core.setMode(mode);
  }, home: true);

  /// The trusted Wi-Fi networks, in the order the user added them.
  Future<void> setTrustedWifi(List<String> names) => _run(() async {
    settings = await core.updateSettings(settings.copyWith(trustedWifi: names));
  });

  Future<void> setKillSwitch(bool on) => _run(() async {
    settings = await core.updateSettings(settings.copyWith(killSwitch: on));
  });

  Future<void> setMeshAlways(bool on) => _run(() async {
    // The always-on private network needs the VPN interface on Android too.
    final hook = beforeConnect;
    if (on && hook != null && !await hook()) {
      throw CoreException('vpn-permission', code: 'vpn_permission');
    }
    settings = await core.updateSettings(settings.copyWith(meshAlways: on));
  });

  /// The failover priority, as the user dragged it.
  Future<void> setRouteOrder(List<String> ids) => _run(() async {
    settings = await core.updateSettings(settings.copyWith(routeOrder: ids));
  });

  /// Joins a private network (see CoreClient.setNetwork).
  Future<bool> setNetwork(String kind, {String controlUrl = '', String authKey = ''}) async {
    var ok = false;
    await _run(() async {
      mesh = await core.setNetwork(kind: kind, controlUrl: controlUrl, authKey: authKey);
      ok = true;
    });
    return ok;
  }

  /// Forgets the relay (its routes, network and folders); own routes stay.
  Future<void> leaveRelay() => _run(core.leaveRelay);

  /// A copy of the person's data (ProAnima Brand `set-data`): the core's
  /// document (nearspan.data/v1) with this app's own settings under "app",
  /// as indented JSON. Null when the core refused or failed: the reason is
  /// in [actionError] and [errorCode].
  Future<String?> exportData({required Map<String, dynamic> app}) async {
    String? out;
    await _run(() async {
      final data = await core.exportData();
      data['app'] = app;
      out = const JsonEncoder.withIndent('  ').convert(data);
    });
    return out;
  }

  /// Deletes the person's data in the core (`sec-data-delete`); the app's
  /// own settings go with [LocaleController.erase]. [shown] is the install
  /// number the question named: no message about it follows.
  Future<void> eraseData({String? shown}) => _run(() async {
    await core.eraseData();
    // What was typed and not sent is the person's data too.
    drafts.clear();
    if (shown != null) await closePreviousInstallId(shown);
  });

  /// Device folders: the relay's or this device's own.
  Future<void> setFolderSource(String source) => _run(() async {
    // Switching to own folders for the first time starts from the relay's.
    final seed = source == 'local' && settings.folders.isEmpty ? mesh.folders : null;
    settings = await core.updateSettings(settings.copyWith(folderSource: source, folders: seed));
  });

  /// The own folders, which the list then shows; [show] false leaves it at
  /// the folders it shows (an Undo pressed after the switch to the relay's).
  Future<void> saveFolders(List<DeviceFolder> folders, {bool show = true}) => _run(() async {
    settings = await core.updateSettings(
      show ? settings.copyWith(folderSource: 'local', folders: folders) : settings.copyWith(folders: folders),
    );
  });

  /// What the user keeps about the devices (own names, notes, Favourites)
  /// and their groups; marks with nothing in them are not stored.
  Future<void> saveDeviceMarks(Map<String, DeviceMark> marks, List<String> groups) => _run(() async {
    settings = await core.updateSettings(
      settings.copyWith(
        deviceMarks: {
          for (final e in marks.entries)
            if (!e.value.isEmpty) e.key: e.value,
        },
        deviceGroups: groups,
      ),
    );
  });

  Future<void> setUpdateChannel(bool beta) => _run(() async {
    settings = await core.updateSettings(settings.copyWith(updateChannel: beta ? 'beta' : ''));
  });

  /// The statistics switch, and the answer to the question the app asks
  /// once: either way the person has now been asked, on the day of the
  /// first answer (`statistics.asked`).
  Future<void> setShareStats(bool on) => _run(() async {
    final asked = settings.statsAsked ? settings.statisticsAsked : isoDay(DateTime.now());
    settings = await core.updateSettings(settings.copyWith(statisticsEnabled: on, statisticsAsked: asked));
  });

  /// Route reports to the relay; off also erases the ones not yet sent.
  Future<void> setServerReports(bool on) => _run(() async {
    settings = await core.updateSettings(settings.copyWith(serverReports: on));
  });

  Future<void> checkUpdate() => _run(core.checkUpdate);

  /// Installs the waiting update. Windows: the core runs the installer and
  /// reopens the app afterwards, so the app closes itself now. Android: the
  /// system installer asks the user.
  /// [home]: a failure is said on the home screen (asked for in the tray).
  Future<void> installUpdate({bool show = true, bool home = false}) => _run(home: home, () async {
    if (Platform.isAndroid) {
      final r = await AndroidBridge.installUpdate(update.file);
      if (r == 'permission') throw CoreException('install-permission', code: 'install_permission');
      return;
    }
    final target = update.latest;
    await core.installUpdate(pid: pid, show: show);
    // Linux: the package tool replaces the app under it; the new one starts
    // once the new core answers (on Windows the service starts it). Until
    // then this app stays, to show a failed install.
    if (Platform.isLinux && target.isNotEmpty) {
      unawaited(_relaunchWhenInstalled(target, show));
      return;
    }
    await quitApp?.call();
  });

  Future<void> _relaunchWhenInstalled(String target, bool show) async {
    if (await waitForInstalled(core.update, target: target)) {
      await relaunchAfterUpdate(to: target, show: show);
      await quitApp?.call();
      return;
    }
    // The core's update state says why; the person can try again.
    await refresh();
  }

  Future<void> setAutoConnect(bool on) => _run(() async {
    settings = await core.updateSettings(settings.copyWith(autoConnect: on));
  });

  /// Settings reads [actionError] (and [errorCode]) to say why it failed.
  Future<void> setLaunchAtLogin(bool on) async {
    try {
      await autostart.set(on);
      launchAtLogin = await autostart.enabled();
      error = actionError = null;
      errorCode = '';
    } on Exception catch (e) {
      error = actionError = '$e';
      errorCode = '';
    }
    _notify();
  }

  /// Adds the user's own routes (links or a subscription URL); returns how
  /// many were added, or null on failure (see [error]).
  Future<int?> addRoutes(String input) async {
    int? added;
    lastAddedServices = 0;
    lastAddedServiceIds = const [];
    await _run(() async {
      final report = await core.addRoutesReport(input);
      added = report.added;
      lastAddedServices = report.services;
      lastAddedServiceIds = report.serviceIds;
    });
    return added;
  }

  /// How many routes of the last [addRoutes] are kept for chosen services
  /// (plain proxies): the screen then says where to choose the services.
  int lastAddedServices = 0;

  /// Those routes: the screen offers to use them for all traffic instead
  /// ([useForAllTraffic]).
  List<String> lastAddedServiceIds = const [];

  /// Adds a proxy from the fields of its form; true when the core took it
  /// (see [error] and [errorCode] otherwise).
  Future<bool> addProxy(ProxyInput proxy, {required bool services}) async {
    var ok = false;
    lastProxyAdded = 0;
    lastProxyServices = 0;
    await _run(() async {
      final report = await core.addProxy(proxy, services: services);
      lastProxyAdded = report.added;
      lastProxyServices = report.services;
      ok = true;
    });
    return ok;
  }

  /// How many routes the last [addProxy] added: 0 when the same proxy was
  /// there already.
  int lastProxyAdded = 0;

  /// How many of them are kept for chosen services: the screen then says
  /// where to choose the services.
  int lastProxyServices = 0;

  /// Changes a stored proxy in place; true when the core took the change.
  Future<bool> editProxy(String id, ProxyInput proxy) async {
    var ok = false;
    await _run(() async {
      await core.editProxy(id, proxy);
      ok = true;
    });
    return ok;
  }

  /// Makes routes kept for chosen services rungs of the ladder: all traffic
  /// may leave through them. True when every one was moved.
  Future<bool> useForAllTraffic(List<String> ids) async {
    var ok = false;
    await _run(() async {
      for (final id in ids) {
        await core.setRouteUse(id, services: false);
      }
      ok = true;
    });
    return ok;
  }

  Future<void> removeRoute(String id) => _run(() => core.removeRoute(id));

  Future<void> removeSubscription(String url) => _run(() => core.removeSubscription(url));

  Future<void> refreshSubscriptions() => _run(core.refreshSubscriptions);

  Future<void> pin(String? routeId) => _run(() async {
    if (routeId == null) {
      await core.unpin();
    } else {
      await core.pin(routeId);
    }
  }, home: true);

  /// The VPN keeps to this group of routes ('' for all routes); a pin gives
  /// way to it. The tunnel stays up.
  Future<void> selectGroup(String groupId) => _run(() async {
    status = await core.selectGroup(groupId);
  }, home: true);

  /// The groups of routes as the user arranged them.
  Future<void> setRouteGroups(List<RouteGroup> groups) => _run(() async {
    settings = await core.updateSettings(settings.copyWith(routeGroups: groups));
  });

  /// A group of each country among the routes; the user's own groups stay.
  Future<void> groupByCountry() => _run(() async {
    settings = await core.groupByCountry();
  });

  /// Sends a rule set through a group of routes ('' takes it off its group)
  /// and turns the set on; a route it had gives way.
  Future<void> setRuleSetGroup(String id, String groupId) => _run(() async {
    settings = await core.updateSettings(
      settings.copyWith(
        ruleSets: groupId.isEmpty ? null : {...settings.ruleSets, id: true},
        ruleSetRoutes: {...settings.ruleSetRoutes, id: ''},
        ruleSetGroups: {...settings.ruleSetGroups, id: groupId},
      ),
    );
  });

  /// The last speed test, by route.
  Map<String, RouteSpeed> speeds = const {};

  /// A speed test is under way.
  bool speedTesting = false;

  /// Why the last speed test failed, with its code; null when it worked.
  String? speedError;
  String speedErrorCode = '';

  /// The routes card lists the routes by their speed instead of priority.
  bool sortBySpeed = false;

  /// When the last speed test answered, and whether the VPN was on then.
  DateTime? speedsAt;
  bool _speedsConnected = false;

  /// How long a speed test's results are shown: after that, and after the
  /// VPN went on or off, they no longer say how the routes answer now.
  static const speedsTtl = Duration(minutes: 10);

  /// Drops the speed test's results once they are stale ([speedsTtl]).
  void _expireSpeeds() {
    if (speeds.isEmpty) return;
    final at = speedsAt;
    final old = at == null || DateTime.now().difference(at) > speedsTtl;
    if (old || (status?.connected ?? false) != _speedsConnected) {
      speeds = const {};
      speedsAt = null;
    }
  }

  /// Measures every route ([CoreClient.speedTest]). Not a [_run] action: it
  /// changes nothing, and the other controls stay usable meanwhile.
  Future<void> runSpeedTest() async {
    if (speedTesting) return;
    speedTesting = true;
    speedError = null;
    speedErrorCode = '';
    _notify();
    try {
      final routes = status?.routes.length ?? 0;
      speeds = {for (final r in await core.speedTest(routes: routes)) r.id: r};
      speedsAt = DateTime.now();
      _speedsConnected = status?.connected ?? false;
    } on CoreException catch (e) {
      speedError = e.message;
      speedErrorCode = e.code;
    } on Object catch (e) {
      speedError = '$e';
    } finally {
      speedTesting = false;
      _notify();
    }
  }

  void setSortBySpeed(bool on) {
    sortBySpeed = on;
    _notify();
  }

  /// The route of the ladder that answered fastest in the last speed test,
  /// or null.
  String? get fastestRoute {
    final ladder = {for (final r in status?.routes ?? const <RouteInfo>[]) r.id};
    RouteSpeed? best;
    for (final r in speeds.values) {
      if (!r.ok || !ladder.contains(r.id)) continue;
      if (best == null || r.latencyMs < best.latencyMs) best = r;
    }
    return best?.id;
  }

  /// Pins the fastest route, as a tap on it on the home screen does.
  Future<void> useFastest() async {
    final id = fastestRoute;
    if (id != null) await pin(id);
  }

  /// One click: RDP, NLA, service, mesh-only firewall, ping, and remote
  /// sign-in for this account. True when the checklist came back green.
  Future<bool> setupRdp() async {
    await _run(() async {
      rdp = await core.rdpAction('allow', user: windowsAccount);
    });
    return actionError == null && rdp.complete;
  }

  Future<void> disableRdp() => _run(() async {
    rdp = await core.rdpAction('disallow', user: windowsAccount);
  });

  Future<void> closeBuiltinRdp() => _run(() async {
    rdp = await core.rdpAction('close-builtin', user: windowsAccount);
  });

  /// Measures the path to a device; the result is kept per address.
  /// What devices of the private network said about themselves, by address.
  final peers = <String, PeerInfo>{};

  /// Addresses being asked right now (their Connect buttons show it).
  final peersAsked = <String>{};

  /// Asks the device at [ip] who to sign in as over Remote Desktop.
  Future<PeerInfo> fetchPeer(String ip) async {
    peersAsked.add(ip);
    _notify();
    PeerInfo info;
    try {
      info = await core.peer(ip);
    } on CoreException {
      info = const PeerInfo.unknown();
    } finally {
      peersAsked.remove(ip);
    }
    peers[ip] = info;
    _notify();
    return info;
  }

  /// Addresses whose path is being measured right now (their buttons spin).
  final pathsChecking = <String>{};

  /// When each result in [paths] was measured.
  final pathsAt = <String, DateTime>{};

  /// How long a measured path stays on screen: it changes as the devices
  /// move between networks.
  static const pathTtl = Duration(minutes: 5);

  Future<void> checkPath(String ip) async {
    if (!pathsChecking.add(ip)) return;
    _notify();
    try {
      paths[ip] = await core.ping(ip);
    } on CoreException catch (e) {
      paths[ip] = PathInfo.fromJson({'error': e.message});
    } finally {
      pathsChecking.remove(ip);
    }
    pathsAt[ip] = DateTime.now();
    _notify();
  }

  /// Forgets the paths of devices that went offline or left the network,
  /// and the ones measured too long ago.
  void _prunePaths() {
    final online = {
      for (final d in mesh.devices)
        if (d.online) d.address,
    };
    final now = DateTime.now();
    paths.removeWhere((ip, _) {
      final at = pathsAt[ip];
      final stale = !online.contains(ip) || (at != null && now.difference(at) > pathTtl);
      if (stale) pathsAt.remove(ip);
      return stale;
    });
  }

  /// Enrolls this device with the relay at [server] and a one-time
  /// connection key; true on success. [via] are the ingress addresses a
  /// link carried.
  Future<bool> enroll(String code, {required String server, List<String> via = const []}) async {
    var ok = false;
    final before = enrollment.deviceId;
    await _run(() async {
      await core.enroll(code, server: server, via: via);
      ok = true;
    });
    if (!ok && enrollment.deviceId.isNotEmpty && enrollment.deviceId != before) {
      // The answer was lost (a timeout) but the core finished enrolling:
      // a retry with the same code would only say "expired".
      ok = true;
      error = actionError = null;
      errorCode = '';
      _notify();
    }
    return ok;
  }

  /// A link from the clipboard the home screen offers to add ("Add from
  /// clipboard?"); null when there is nothing to offer.
  LinkOffer? clipboardOffer;

  /// What a scanned or copied text is, for this device: a relay's link it
  /// can be connected with, routes or a subscription that are not stored
  /// yet. Null for anything else, and for what is there already. Only text
  /// that looks like links is shown to the core (looksLikeLinks).
  Future<LinkOffer?> readLink(String text) async {
    final t = text.trim();
    final enroll = enrollOffer(t);
    if (enroll != null) {
      if (linkAction(status, enrollment) != LinkAction.fill) return null;
      return (kind: OfferKind.enroll, text: t, host: serverHost(enroll.server), enroll: enroll);
    }
    if (!looksLikeLinks(t)) return null;
    final answer = await core.inputKind(t);
    if (answer.known) return null;
    final kind = switch (answer.kind) {
      'routes' => OfferKind.routes,
      'subscription' => OfferKind.subscription,
      _ => null,
    };
    return kind == null ? null : (kind: kind, text: t, host: offerHost(t), enroll: null);
  }

  /// The app came to the front with [text] on the clipboard: a link that
  /// can be added and has not been offered before becomes [clipboardOffer].
  /// Nothing is added here; the person taps Add. The screen reads the
  /// clipboard only then (never in the background) and passes its text.
  Future<void> offerFromClipboard(String? text) async {
    if (text == null || status == null || !settingsLoaded || coreDown) return;
    final t = text.trim();
    if (t.isEmpty || t.length > maxOfferLength || await offers.seen(t)) return;
    // Stricter than a scanned code: web pages and local addresses are copied
    // all day and are never offered (clipboardLinks). A relay's link is read
    // as strictly by enrollOffer: a web address with a code= is not one.
    if (enrollOffer(t) == null && !clipboardLinks(t)) return;
    LinkOffer? offer;
    try {
      offer = await readLink(t);
    } on Object {
      // The core could not say: offered on the next return, not now.
      return;
    }
    // Asked once, whatever the answer: the same text never comes back.
    await offers.markSeen(t);
    if (offer == null) return;
    clipboardOffer = offer;
    _notify();
  }

  void dismissClipboardOffer() {
    clipboardOffer = null;
    _notify();
  }

  /// Adds the offered routes or subscription; the number added, or null on
  /// failure (see [actionError]). A relay's link is not handled here: the
  /// screen opens the connect step with it.
  Future<int?> acceptClipboardOffer() async {
    final offer = clipboardOffer;
    if (offer == null || offer.kind == OfferKind.enroll) return null;
    // The offer stays until it worked: the same text is never offered again
    // (offers.markSeen), so a network that is down must not use it up.
    final added = await addRoutes(offer.text);
    if (added != null && clipboardOffer == offer) {
      clipboardOffer = null;
      _notify();
    }
    return added;
  }

  /// Links the system opened the app with, waiting for a screen.
  final links = EnrollLinks();

  /// A nearspan://enroll link from outside the app (see [EnrollLinks]): the
  /// screens take it from [links]. Nothing is sent to the core.
  void openLink(String raw) {
    links.open(raw);
    _notify();
  }

  /// Fetches the config now; null on failure, otherwise whether it changed.
  Future<bool?> refreshConfig() async {
    bool? changed;
    await _run(() async {
      changed = await core.refreshConfig();
    });
    return changed;
  }

  /// A one-time code for adding another device, or null on failure.
  Future<EnrollCode?> issueCode() async {
    EnrollCode? code;
    await _run(() async {
      code = await core.issueCode();
    });
    return code;
  }

  Future<bool> importConfig(Map<String, dynamic> config, String meshKey) async {
    var ok = false;
    await _run(() async {
      await core.importConfig(config, meshAuthKey: meshKey);
      ok = true;
    });
    return ok;
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    core.close();
    super.dispose();
  }
}
