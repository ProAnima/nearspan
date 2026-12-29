import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/android_bridge.dart';
import '../core/app_state.dart';
import '../core/enroll_input.dart';
import '../core/enroll_links.dart';
import '../core/locale_controller.dart';
import '../core/windows_clipboard.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'activity_screen.dart';
import 'common.dart';
import 'consent.dart';
import 'crash_report.dart';
import 'dialogs.dart';
import 'motion.dart';
import 'devices_screen.dart';
import 'exceptions_screen.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';
import 'settings_screen.dart';
import 'tour.dart';

/// Sidebar on wide windows, bottom navigation on narrow ones (and phones).
class Shell extends StatefulWidget {
  const Shell({super.key, required this.state, required this.locale});
  final AppState state;
  final LocaleController locale;

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _index = 0;

  /// Settings were opened by "Add a server": they start at the own routes.
  bool _addServer = false;

  /// The statistics question could not be saved and was put off: it is not
  /// asked again in this run.
  bool _statsLater = false;

  // The introduction tour (ui/tour.dart). It is owed after the first start's
  // setup, or when the previous run closed in the middle of it; Settings can
  // ask for it again.
  late bool _tourOwed = widget.locale.tourPending && widget.locale.tours;
  bool _tourOpen = false;

  /// The tour was asked for and opens after this frame: the statistics
  /// question waits for it.
  bool _tourStarting = false;
  int _tourRun = 0;
  final _anchors = TourAnchors();

  /// The first start's setup is on screen. Once a way in has been chosen
  /// (its step 3) it stays until its "Back to the app", although the core
  /// reports the device set up before the setup shows "All set".
  bool _inSetup = false;
  int _setupStep = 1;

  /// "Back to the app" was pressed: the app shows even while the state still
  /// reports the device as new, until it reports it set up.
  bool _setupDone = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Opened: the clipboard is looked at once the state has loaded.
    widget.state.addListener(_firstLook);
    widget.state.addListener(_lookAtCrashes);
    // The state may have loaded before the shell was built.
    WidgetsBinding.instance.addPostFrameCallback((_) => _lookAtCrashes());
  }

  /// After a crash of the core: ask about its report (ui/crash_report.dart).
  late final _crashes = CrashReportFlow(widget.state, widget.locale);

  void _lookAtCrashes() {
    final st = widget.state.status;
    if (!mounted || !widget.state.settingsLoaded) return;
    _crashes.look(context, st?.crashReports ?? 0, st?.crashReportNewest ?? '');
  }

  bool _looked = false;

  void _firstLook() {
    if (_looked || !widget.state.settingsLoaded) return;
    _looked = true;
    widget.state.removeListener(_firstLook);
    final now = WidgetsBinding.instance.lifecycleState;
    if (now == null || now == AppLifecycleState.resumed) _offerClipboard();
  }

  /// The clipboard's timestamp when it was last read (Android).
  int? _clipStamp;

  /// Reads the clipboard, only now that the app is in front, and lets the
  /// state offer a link on it ("Add from clipboard?"). Android tells the
  /// person of every read and iOS asks: the clipboard is read only when it
  /// changed. A read that got nothing (no text, or "Don't Allow" on iOS)
  /// still counts, so the same clipboard is not asked for on every return.
  /// The same text is never offered twice either way (ClipboardOffers).
  ///
  /// Android 10 and later give the clipboard only to the app with the
  /// window's focus, which comes a moment after "resumed": there a read
  /// that got nothing is tried once more shortly, and the clip counts as
  /// read only once its text came, so a clip is not lost to that moment.
  /// Android asks nothing, and finding no text reads nothing.
  Future<void> _offerClipboard({bool again = false}) async {
    final state = widget.state;
    if (!state.settingsLoaded || state.status == null) return;
    try {
      int? stamp;
      // Android reports every read, iOS 16+ asks "Allow Paste?": the
      // clipboard is read only when its change count moved.
      if (Platform.isAndroid || Platform.isIOS || Platform.isMacOS) {
        stamp = await AndroidBridge.clipStamp();
        if (stamp == null || stamp == _clipStamp) return;
      } else if (Platform.isWindows) {
        // Windows asks nothing, but a read on every focus is still a read.
        stamp = windowsClipboardSequence();
        if (stamp != null && stamp == _clipStamp) return;
      }
      final data = await Clipboard.hasStrings() ? await Clipboard.getData(Clipboard.kTextPlain) : null;
      final text = data?.text;
      if (text == null) {
        if (Platform.isAndroid) {
          if (!again && mounted) {
            Future<void>.delayed(const Duration(milliseconds: 600), () {
              final now = WidgetsBinding.instance.lifecycleState;
              if (mounted && (now == null || now == AppLifecycleState.resumed)) _offerClipboard(again: true);
            });
          }
          return;
        }
        _clipStamp = stamp;
        return;
      }
      _clipStamp = stamp;
      await state.offerFromClipboard(text);
    } on Object {
      // No clipboard to read here (a test, a locked screen): nothing to offer.
    }
  }

  @override
  void dispose() {
    widget.state.removeListener(_firstLook);
    widget.state.removeListener(_lookAtCrashes);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// In the background nobody reads the screens: the state stops asking the
  /// core for them. On Windows and Linux the runner says when the window is
  /// hidden in the tray or minimised (core/tray.dart): Flutter's lifecycle
  /// does not see that, and would report a hidden window that lost focus as
  /// visible.
  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    // Back in front: a link copied meanwhile may be offered.
    if (lifecycle == AppLifecycleState.resumed) _offerClipboard();
    if (Platform.isWindows || Platform.isLinux) return;
    widget.state.setVisible(lifecycle == AppLifecycleState.resumed || lifecycle == AppLifecycleState.inactive);
  }

  /// A link the system opened the app with: the connect step on screen
  /// takes it, or one opens for it; on a device already added to a relay
  /// the app only says so. Nothing is sent: the person presses Connect.
  void _handleLink() {
    if (!mounted) return;
    final state = widget.state;
    final l = AppLocalizations.of(context);
    if (state.links.takeUnreadable()) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.linkUnreadable)));
    }
    if (state.links.pending == null) return;
    switch (linkAction(state.status, state.enrollment)) {
      case LinkAction.wait:
        return;
      case LinkAction.fill:
        // An open connect step takes the link itself.
        if (state.links.hasTarget) return;
        final link = state.links.take();
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(
              body: SafeArea(
                child: OnboardingScreen(state: state, locale: widget.locale, startAtCode: true, link: link),
              ),
            ),
          ),
        );
      case LinkAction.alreadyEnrolled:
        state.links.take();
        final server = serverHost(state.enrollment.panelBase);
        showPaDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            key: const Key('link-enrolled'),
            title: Text(l.linkEnrolledTitle),
            scrollable: true,
            content: Text(l.linkEnrolledBody(server)),
            actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.close))],
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final st = widget.state.status;
    if (widget.state.links.waiting) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _handleLink());
    }

    // First start: nothing to connect through and no private network yet
    // (no relay code, no own server, no Headscale or Tailscale).
    final fresh = st != null && !st.enrolled && !st.canConnect && st.network == 'none';
    if (st != null && !fresh) _setupDone = false;
    if (fresh && !_setupDone) {
      _inSetup = true;
      // The introduction follows the setup, once the app itself is on screen
      // (not for someone who has seen it and sets the device up again).
      if (!widget.locale.tourDone && widget.locale.tours) _tourOwed = true;
    } else if (st != null && _inSetup && _setupStep < 3) {
      // Set up from elsewhere while the setup was still at its start.
      _inSetup = false;
    }
    if (_inSetup) {
      return Scaffold(
        body: NetworkBackdrop(
          child: SafeArea(
            child: OnboardingScreen(
              state: widget.state,
              locale: widget.locale,
              onStep: (step) => _setupStep = step,
              onFinished: () => setState(() {
                _inSetup = false;
                _setupDone = true;
              }),
            ),
          ),
        ),
      );
    }
    if (st != null && _tourOwed) {
      _tourOwed = false;
      _tourStarting = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _startTour();
      });
    }
    // Statistics: asked once, after the first start's tour (right after the
    // setup when the tour is off or was seen before; once on a device set up
    // before the question existed). Not asked when the tick in the Windows
    // installer was left on: the core has that answer before the app opens.
    // Nothing is sent until the answer.
    if (st != null &&
        widget.state.settingsLoaded &&
        !widget.state.settings.statsAsked &&
        // The answer could not be kept: asked once the service is back, or
        // at the next start.
        !widget.state.coreDown &&
        !_statsLater &&
        !_tourOpen &&
        !_tourStarting) {
      return Scaffold(
        body: NetworkBackdrop(
          child: SafeArea(
            child: StatsConsent(
              state: widget.state,
              onLater: () => setState(() => _statsLater = true),
            ),
          ),
        ),
      );
    }

    final destinations = [
      (Icons.shield_outlined, l.navHome),
      (Icons.desktop_windows_outlined, l.navDevices),
      (Icons.alt_route_rounded, l.navExceptions),
      (Icons.receipt_long_outlined, l.navActivity),
      (Icons.tune_rounded, l.navSettings),
    ];
    final page = switch (_index) {
      0 => HomeScreen(
        state: widget.state,
        locale: widget.locale,
        openActivity: () => setState(() => _index = 3),
        openSettings: () => setState(() {
          _index = 4;
          _addServer = true;
        }),
        openDevices: () => setState(() => _index = 1),
        anchors: _anchors,
      ),
      1 => DevicesScreen(state: widget.state, locale: widget.locale),
      2 => ExceptionsScreen(state: widget.state),
      3 => ActivityScreen(state: widget.state),
      _ => SettingsScreen(
        state: widget.state,
        locale: widget.locale,
        startTour: _startTour,
        addServer: _addServer,
        addServerSeen: () => setState(() => _addServer = false),
      ),
    };

    final app = LayoutBuilder(
      builder: (context, c) {
        if (layoutWidth(context, c.maxWidth) < 900) {
          // Compact labels: the longest ones (Russian "Exceptions", "Devices")
          // fit on one line on a 360-390 px phone (theme font, so zh/ja/hi
          // keep fallbacks).
          final labelStyle = Theme.of(context).textTheme.labelSmall!.copyWith(fontSize: 11, letterSpacing: 0);
          // A label cannot wrap or scroll: it grows with the user's font only
          // as far as the widest one still fits its fifth of the bar.
          final fit = _labelScale(context, c.maxWidth, [for (final (_, label) in destinations) label], labelStyle);
          return Scaffold(
            body: SafeArea(child: _animated(page)),
            bottomNavigationBar: MediaQuery(
              // Without the top inset, as Scaffold gives it to its bar: the
              // bar would keep clear of the status bar or the camera, which
              // are at the other end of the screen.
              data: MediaQuery.of(context).removePadding(removeTop: true).copyWith(textScaler: TextScaler.linear(fit)),
              child: TourAnchor(
                anchors: _anchors,
                id: 'bar',
                child: NavigationBar(
                  backgroundColor: Pa.sidebar,
                  indicatorColor: Pa.selected,
                  height: 68 + 14 * (fit - 1).clamp(0.0, 1.0),
                  labelTextStyle: WidgetStateProperty.resolveWith(
                    (states) => labelStyle.copyWith(
                      fontWeight: states.contains(WidgetState.selected) ? FontWeight.w600 : FontWeight.w500,
                      color: states.contains(WidgetState.selected) ? Pa.text : Pa.text2,
                    ),
                  ),
                  selectedIndex: _index,
                  onDestinationSelected: _open,
                  destinations: [
                    for (final (icon, label) in destinations)
                      NavigationDestination(
                        icon: Icon(icon, color: Pa.text2),
                        selectedIcon: Icon(icon, color: Pa.accent),
                        label: label,
                      ),
                  ],
                ),
              ),
            ),
          );
        }
        return Scaffold(
          body: Row(
            children: [
              _Sidebar(
                items: destinations,
                index: _index,
                deviceName: st?.deviceName ?? '',
                onSelect: _open,
                anchors: _anchors,
              ),
              Expanded(
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1120), child: _animated(page)),
                ),
              ),
            ],
          ),
        );
      },
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        // Under the tour the app is a picture: it takes no keys, and the
        // tour's dimmed layer takes the taps.
        // Ctrl+, opens Settings, as in every studio product (ProAnima Brand
        // set-shortcut); Cmd+, where that is the convention.
        ExcludeFocus(
          excluding: _tourOpen,
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.comma, control: true): () => _open(4),
              const SingleActivator(LogicalKeyboardKey.comma, meta: true): () => _open(4),
            },
            child: Focus(autofocus: true, child: app),
          ),
        ),
        if (_tourOpen) TourOverlay(key: ValueKey(_tourRun), steps: _tourSteps(l), onClose: _closeTour),
      ],
    );
  }

  /// Opens a section from the navigation.
  void _open(int index) => setState(() {
    _index = index;
    _addServer = false;
  });

  /// Opens the tour on the home screen, where its first place is.
  void _startTour() {
    // Remembered until it is finished or skipped: an app closed in the
    // middle of the tour starts with it the next time.
    widget.locale.tourStarted();
    setState(() {
      _index = 0;
      _tourOpen = true;
      _tourStarting = false;
      _tourRun++;
    });
  }

  void _closeTour() {
    widget.locale.tourClosed();
    setState(() => _tourOpen = false);
  }

  /// The button that does the job and the routes behind it, then each
  /// section in turn: the tour opens the section it talks about, so the
  /// place lit in the navigation has its page beside it. Settings, last,
  /// is where the tour can be asked for again.
  List<TourStep> _tourSteps(AppLocalizations l) {
    final canConnect = widget.state.status?.canConnect != false;
    final connected = widget.state.status?.active == true;
    final wide = isWideLayout(context);
    // The card stands beside the sidebar on a wide window and above the
    // bottom bar on a phone; the sidebar's entries stand close, so their
    // light is tight.
    final navSide = wide ? TourSide.end : TourSide.above;
    final navPad = wide ? 1.0 : 6.0;
    // The button with the line under it that says the state: the card must
    // not cover what it talks about. On a phone the place goes to the top of
    // the screen and the card stands under it.
    final connectSide = wide ? TourSide.end : TourSide.below;
    final align = wide ? 0.3 : 0.0;
    Rect? connect() => _anchors.rect('connect');
    void page(int i) {
      if (_index != i) setState(() => _index = i);
    }

    // The page may have just been opened: scroll once it is laid out.
    void showOnHome(String id) {
      if (_index == 0) _anchors.reveal(id, alignment: align);
      page(0);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _anchors.reveal(id, alignment: align);
      });
    }

    void showConnect() => showOnHome('connect');
    // The routes card on a phone is taller than the screen leaves beside a
    // card: only its top (the header and the first routes) is lit, and the
    // card stands under it.
    Rect? routes() {
      final r = _anchors.rect('routes');
      if (r == null || wide) return r;
      final room = math.max(160.0, MediaQuery.sizeOf(context).height * 0.36);
      return r.height <= room ? r : Rect.fromLTWH(r.left, r.top, r.width, room);
    }

    List<String> points(String text) => text.split('\n');
    TourStep section(int i, String title, String body, [String? list]) => TourStep(
      title: title,
      body: body,
      points: list == null ? const [] : points(list),
      target: () => _navPlace(i, i),
      reveal: () => page(i),
      side: navSide,
      pad: navPad,
    );
    return [
      TourStep(title: l.tourWelcomeTitle, body: l.tourWelcomeBody, hero: TourHero.mark, reveal: () => page(0)),
      TourStep(
        title: l.tourConnectTitle,
        body: l.tourConnectBody,
        points: points(l.tourConnectPoints),
        target: connect,
        reveal: showConnect,
        side: connectSide,
        radius: Pa.radiusCard,
      ),
      TourStep(
        title: l.routesTitle,
        body: l.tourRoutesBody,
        points: points(l.tourRoutesPoints),
        target: routes,
        reveal: () => showOnHome('routes'),
        side: TourSide.below,
        radius: Pa.radiusCard,
      ),
      section(1, l.navDevices, l.tourDevicesBody, l.tourDevicesPoints),
      section(2, l.navExceptions, l.tourExceptionsBody, l.tourExceptionsPoints),
      section(3, l.navActivity, l.tourActivityBody),
      section(4, l.tourSettingsTitle, l.tourSettingsBody, l.tourSettingsPoints),
      // The end points back at the button it asks to press; with nothing to
      // connect through yet it stands in the middle and sends to Settings.
      TourStep(
        title: l.tourDoneTitle,
        body: [
          if (!canConnect) l.tourDoneBodyNoRoutes else if (connected) l.tourDoneBodyConnected else l.tourDoneBody,
          // Android asks for the VPN permission at the first connect, not
          // before: say so, and the system's question is no surprise.
          if (canConnect && !connected && Platform.isAndroid) l.tourDoneAndroid,
        ].join(' '),
        target: canConnect ? connect : null,
        reveal: canConnect ? showConnect : null,
        side: connectSide,
        radius: Pa.radiusCard,
        hero: TourHero.done,
      ),
    ];
  }

  /// The place of the sections [from]..[to] in the navigation: a share of
  /// the bottom bar, or their entries in the sidebar. The bar puts the
  /// first section on the right in a right-to-left language.
  Rect? _navPlace(int from, int to) {
    final bar = _anchors.rect('bar');
    if (bar != null) {
      final each = bar.width / 5;
      if (Directionality.of(context) == TextDirection.rtl) {
        return Rect.fromLTRB(bar.right - each * (to + 1), bar.top, bar.right - each * from, bar.bottom);
      }
      return Rect.fromLTRB(bar.left + each * from, bar.top, bar.left + each * (to + 1), bar.bottom);
    }
    Rect? place;
    for (var i = from; i <= to; i++) {
      final entry = _anchors.rect('nav$i');
      if (entry != null) place = place?.expandToInclude(entry) ?? entry;
    }
    return place;
  }

  /// The text scale for the bottom bar's labels: the user's, capped at 130 %
  /// and at what lets the widest label fit one destination.
  double _labelScale(BuildContext context, double width, List<String> labels, TextStyle style) {
    var widest = 1.0;
    for (final label in labels) {
      final painter = TextPainter(
        text: TextSpan(text: label, style: style.copyWith(fontWeight: FontWeight.w600)),
        textDirection: TextDirection.ltr,
        maxLines: 1,
      )..layout();
      widest = math.max(widest, painter.width);
      painter.dispose();
    }
    final room = width / labels.length - 8;
    return (room / widest).clamp(0.8, math.min(textScaleOf(context), 1.3));
  }

  /// Sections cross-fade with a short rise instead of jumping.
  Widget _animated(Widget page) => AnimatedSwitcher(
    duration: Pa.motion,
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    layoutBuilder: (current, previous) => Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
    transitionBuilder: (child, animation) => FadeTransition(
      opacity: animation,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.012), end: Offset.zero).animate(animation),
        child: child,
      ),
    ),
    child: KeyedSubtree(key: ValueKey(_index), child: page),
  );
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.items,
    required this.index,
    required this.deviceName,
    required this.onSelect,
    required this.anchors,
  });
  final List<(IconData, String)> items;
  final int index;
  final String deviceName;
  final void Function(int) onSelect;
  final TourAnchors anchors;

  @override
  Widget build(BuildContext context) {
    return Container(
      // Wider with a larger font, so the section names stay on one line.
      width: 248 * textScaleOf(context).clamp(1.0, 1.4),
      padding: const EdgeInsets.fromLTRB(18, 28, 18, 28),
      decoration: BoxDecoration(
        color: Pa.sidebar,
        // The line between the sidebar and the page: on the right, and on
        // the left in Arabic, where the sidebar stands on the right.
        border: BorderDirectional(end: BorderSide(color: Pa.line)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Row(
              children: [
                const BrandMark(size: 38),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: AlignmentDirectional.centerStart,
                        child: Wordmark(size: 15),
                      ),
                      if (deviceName.isNotEmpty)
                        Text(
                          deviceName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: Pa.muted, fontSize: 12),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          for (final (i, (icon, label)) in items.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: TourAnchor(
                anchors: anchors,
                id: 'nav$i',
                child: _NavItem(icon: icon, label: label, selected: i == index, onTap: () => onSelect(i)),
              ),
            ),
        ],
      ),
    );
  }
}

/// One sidebar entry: hover is a faint wash, the selection a raised fill with
/// a mint marker, and both animate. Tab reaches it, Enter or Space opens the
/// section, and the focus shows as an accent outline.
class _NavItem extends StatefulWidget {
  const _NavItem({required this.icon, required this.label, required this.selected, required this.onTap});
  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem> {
  bool _hover = false;
  bool _focus = false;

  @override
  Widget build(BuildContext context) {
    final selected = widget.selected;
    return Semantics(
      selected: selected,
      button: true,
      child: FocusableActionDetector(
        mouseCursor: SystemMouseCursors.click,
        onShowHoverHighlight: (on) => setState(() => _hover = on),
        onShowFocusHighlight: (on) => setState(() => _focus = on),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onTap();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: AnimatedContainer(
            duration: Pa.motion,
            curve: Curves.easeOutCubic,
            padding: const EdgeInsetsDirectional.fromSTEB(0, 10, 12, 10),
            decoration: BoxDecoration(
              color: selected ? Pa.selected : (_hover ? Pa.raised.withValues(alpha: 0.55) : Colors.transparent),
              borderRadius: BorderRadius.circular(12),
            ),
            // Drawn over the entry, so it does not move its content.
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _focus ? Pa.accent : Colors.transparent, width: 2),
            ),
            child: Row(
              children: [
                AnimatedContainer(
                  duration: Pa.motion,
                  curve: Curves.easeOutCubic,
                  width: 3,
                  height: selected ? 18 : 0,
                  margin: const EdgeInsetsDirectional.only(end: 9),
                  decoration: BoxDecoration(color: Pa.accent, borderRadius: BorderRadius.circular(2)),
                ),
                TweenAnimationBuilder<Color?>(
                  duration: Pa.motion,
                  tween: ColorTween(end: selected ? Pa.accent : (_hover ? Pa.text : Pa.text2)),
                  builder: (context, color, _) => Icon(widget.icon, size: 20, color: color),
                ),
                const SizedBox(width: 12),
                // Long labels (es, hi) wrap instead of being cut off.
                Expanded(
                  child: AnimatedDefaultTextStyle(
                    duration: Pa.motion,
                    // From the theme, so the font and its fallbacks (zh, ja, hi) stay.
                    style: Theme.of(context).textTheme.bodyMedium!.copyWith(
                      color: selected || _hover ? Pa.text : Pa.text2,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                      fontSize: 14,
                    ),
                    child: Text(widget.label),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
