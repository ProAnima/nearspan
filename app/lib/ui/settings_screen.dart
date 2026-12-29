import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart' show appVersion, appPrivacyUrl;
import '../core/app_state.dart';
import '../core/core_client.dart' show CoreException;
import '../core/locale_controller.dart';
import '../core/models.dart';
import 'dialogs.dart';
import 'network_setup.dart';
import 'notification_prompt.dart' show NotificationSwitch;
import 'onboarding_screen.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart' show fontMono, fontMonoFallback;
import '../theme/tokens.dart';
import 'about.dart';
import 'agents_card.dart';
import 'appearance.dart';
import 'common.dart';
import 'install_number.dart';
import 'proxy_form.dart';
import 'qr_scan.dart';
import 'share_dialog.dart';
import 'trusted_wifi.dart';
import 'your_data.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state, required this.locale, this.startTour, this.addServer = false, this.addServerSeen});
  final AppState state;
  final LocaleController locale;

  /// Shows the introduction tour again (ui/tour.dart).
  final VoidCallback? startTour;

  /// Opened by "Add a server": the page starts at the own routes, with the
  /// cursor in the field for the link. [addServerSeen] is told once it has:
  /// the page built anew (the window crossed a width) stays where it is.
  final bool addServer;
  final VoidCallback? addServerSeen;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  AppState get state => widget.state;
  LocaleController get locale => widget.locale;
  VoidCallback? get startTour => widget.startTour;

  final _connection = GlobalKey();
  final _network = GlobalKey();
  final _routes = GlobalKey();
  final _relay = GlobalKey();
  final _updates = GlobalKey();
  final _privacy = GlobalKey();
  final _agents = GlobalKey();
  final _about = GlobalKey();
  final _routeField = FocusNode();

  @override
  void initState() {
    super.initState();
    if (widget.addServer) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.addServerSeen?.call();
        _routeField.requestFocus();
        _show(_routes);
      });
    }
  }

  @override
  void dispose() {
    _routeField.dispose();
    super.dispose();
  }

  /// Scrolls to a card.
  void _show(GlobalKey card) {
    final at = card.currentContext;
    if (at == null) return;
    final still = MediaQuery.disableAnimationsOf(context);
    Scrollable.ensureVisible(at, duration: still ? Duration.zero : Pa.motion, curve: Curves.easeOutCubic);
  }

  /// The page is long: its main cards by name, one press away.
  Widget _contents(AppLocalizations l) {
    final cards = [
      (l.settingsConnection, _connection),
      (l.networkTitle, _network),
      (l.customRoutesTitle, _routes),
      ('Nearspan Relay', _relay),
      (l.updatesTitle, _updates),
      (l.settingsPrivacy, _privacy),
      if (_desktop) (l.agentsTitle, _agents),
      (l.aboutTitle, _about),
    ];
    final links = [
      for (final (title, card) in cards)
        TextButton(
          style: TextButton.styleFrom(foregroundColor: Pa.text2, padding: const EdgeInsets.symmetric(horizontal: 10)),
          onPressed: () => _show(card),
          child: Text(title),
        ),
    ];
    // In line with the title above: the first word starts at the page's edge.
    return Transform.translate(
      offset: Offset(Directionality.of(context) == TextDirection.rtl ? 10 : -10, 0),
      child: layoutWidth(context) < 600
          ? SingleChildScrollView(
              key: const Key('settings-contents'),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              child: Row(children: links),
            )
          : Wrap(key: const Key('settings-contents'), children: links),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    // Every card is built, also those out of sight: the page is scrolled to
    // them by name. Coming back to it finds it where it was left.
    return SingleChildScrollView(
      key: const PageStorageKey('settings'),
      padding: pagePadding(context),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: _cards(l)),
    );
  }

  List<Widget> _cards(AppLocalizations l) => [
        PageHeader(title: l.navSettings),
        SizedBox(height: touchTargets(context) ? 0 : 4),
        _contents(l),
        SizedBox(height: touchTargets(context) ? 2 : 8),
        PaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // On a phone twelve chips take five rows: one row that opens
              // the list instead.
              if (layoutWidth(context) < 600)
                _LanguageRow(locale: locale)
              else ...[
                SectionTitle(l.settingsLanguage),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: rowGap(context),
                  children: [
                    _langChip(l.languageSystem, null),
                    for (final code in LocaleController.supported)
                      _langChip(LocaleController.nativeNames[code]!, code),
                  ],
                ),
              ],
              const SizedBox(height: 4),
              // Guided tours (ProAnima Brand `tours`, section General).
              SwitchRow(
                key: const Key('settings-tours'),
                title: l.toursSetting,
                body: l.toursSettingBody,
                value: locale.tours,
                onChanged: locale.setTours,
                last: true,
              ),
              // The tour itself, at any time: under the switch that keeps it
              // from opening by itself.
              if (startTour != null) ...[
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    key: const Key('settings-tour-again'),
                    onPressed: startTour,
                    icon: const Icon(Icons.explore_outlined, size: 18),
                    label: Text(l.tourAgain),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Pa.gap),
        AppearanceCard(locale: locale),
        const SizedBox(height: Pa.gap),
        PaCard(
          key: _connection,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.settingsConnection),
              const SizedBox(height: 4),
              SwitchRow(
                title: l.autoConnect,
                body: _mobile ? l.autoConnectBodyMobile : l.autoConnectBody,
                value: state.settings.autoConnect,
                onChanged: state.busy ? null : state.setAutoConnect,
                report: state,
                last: !_killSwitchHere,
              ),
              if (_killSwitchHere)
                SwitchRow(
                  title: l.killSwitch,
                  body: _mobile ? l.killSwitchBodyMobile : l.killSwitchBody,
                  value: state.settings.killSwitch,
                  onChanged: state.busy ? null : state.setKillSwitch,
                  report: state,
                  // The last row where nothing follows it.
                  last: !_desktop && !Platform.isAndroid,
                ),
              if (_desktop)
                SwitchRow(
                  title: l.launchAtLogin,
                  body: l.launchAtLoginBody,
                  value: state.launchAtLogin,
                  onChanged: state.setLaunchAtLogin,
                  report: state,
                  last: true,
                ),
              if (Platform.isAndroid) const NotificationSwitch(),
            ],
          ),
        ),
        const SizedBox(height: Pa.gap),
        // Nothing reports the Wi-Fi name on Apple yet.
        if (_desktop || Platform.isAndroid) ...[TrustedWifiCard(state: state), const SizedBox(height: Pa.gap)],
        PaCard(
          key: _network,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.networkTitle),
              const SizedBox(height: 6),
              Text(l.networkBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
              const SizedBox(height: 14),
              NetworkSetup(state: state),
              // Belongs to the network in use; with none there is nothing
              // to keep on.
              if ((state.status?.network ?? state.mesh.network) != 'none') ...[
                const SizedBox(height: 12),
                Divider(height: 1, color: Pa.line),
                SwitchRow(
                  key: const Key('settings-mesh-always'),
                  title: l.meshAlways,
                  body: Platform.isAndroid || Platform.isIOS ? l.meshAlwaysBodyMobile : l.meshAlwaysBody,
                  value: state.settings.meshAlways,
                  onChanged: state.busy ? null : state.setMeshAlways,
                  report: state,
                  last: true,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: Pa.gap),
        _CustomRoutesCard(key: _routes, state: state, locale: locale, field: _routeField),
        const SizedBox(height: Pa.gap),
        _EnrollmentCard(key: _relay, state: state, locale: locale),
        const SizedBox(height: Pa.gap),
        _UpdatesCard(key: _updates, state: state),
        const SizedBox(height: Pa.gap),
        _PrivacyCard(key: _privacy, state: state, locale: locale),
        // MCP for AI agents runs on the computer (nearspan-core mcp).
        if (_desktop) ...[
          const SizedBox(height: Pa.gap),
          AgentsCard(key: _agents, corePath: nearspanCorePath()),
        ],
        const SizedBox(height: Pa.gap),
        PaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.debugLogTitle),
              const SizedBox(height: 6),
              Text(l.debugLogBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: const Key('settings-debug-log'),
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _LogPage(state: state))),
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: Text(l.debugLogOpen),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: Pa.gap),
        KeyedSubtree(key: _about, child: AboutCard(state: state)),
      ];

  Widget _langChip(String label, String? code) =>
      ChoicePill(label: Text(label), selected: locale.code == code, onSelected: () => locale.set(code));
}

/// [text] (an id, an address) kept left to right inside a sentence of any
/// direction: Unicode's left-to-right isolate around it.
String _ltrIsolate(String text) => '\u2066$text\u2069';

/// A phone or a tablet: texts that speak of the computer and remote desktop
/// have their own wording there.
bool get _mobile => Platform.isAndroid || Platform.isIOS;

/// The computers whose core is a system service: Windows and Linux.
bool get _desktop => Platform.isWindows || Platform.isLinux;

/// Where the kill switch works: the services of Windows and Linux block
/// traffic themselves, Android has the system's "Block connections without
/// VPN". iOS and macOS have none yet (docs/apple.md).
bool get _killSwitchHere => !Platform.isIOS && !Platform.isMacOS;

/// "Language · Русский ›" on a phone: the list opens in a window.
class _LanguageRow extends StatelessWidget {
  const _LanguageRow({required this.locale});
  final LocaleController locale;

  Future<void> _pick(BuildContext context) async {
    final l = AppLocalizations.of(context);
    final options = <(String?, String)>[
      (null, l.languageSystem),
      for (final code in LocaleController.supported) (code, LocaleController.nativeNames[code]!),
    ];
    // A picker without input: Esc, Back or a choice closes it.
    final picked = await showPaDialog<(String?,)>(
      context: context,
      builder: (context) => SimpleDialog(
        key: const Key('language-picker'),
        backgroundColor: Pa.card,
        title: Text(l.settingsLanguage),
        children: [
          for (final (code, name) in options)
            SimpleDialogOption(
              onPressed: () => Navigator.of(context).pop((code,)),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      style: TextStyle(
                        color: locale.code == code ? Pa.text : Pa.text2,
                        fontSize: 16,
                        fontWeight: locale.code == code ? FontWeight.w600 : FontWeight.w400,
                      ),
                    ),
                  ),
                  if (locale.code == code) Icon(Icons.check_rounded, size: 20, color: Pa.accent),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked != null) await locale.set(picked.$1);
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final current = locale.code == null ? l.languageSystem : LocaleController.nativeNames[locale.code]!;
    return InkWell(
      key: const Key('settings-language'),
      borderRadius: BorderRadius.circular(Pa.radiusControl),
      onTap: () => _pick(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        // The value and its arrow stand at the end of the row, where the
        // switches below have their edge.
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(l.settingsLanguage, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Flexible(
                    child: Text(
                      current,
                      textAlign: TextAlign.end,
                      style: TextStyle(color: Pa.text2, fontSize: 15),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: Pa.muted, size: 22),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EnrollmentCard extends StatefulWidget {
  const _EnrollmentCard({super.key, required this.state, required this.locale});
  final AppState state;
  final LocaleController locale;

  @override
  State<_EnrollmentCard> createState() => _EnrollmentCardState();
}

class _EnrollmentCardState extends State<_EnrollmentCard> {
  String? _message;
  bool _failed = false;

  Future<void> _refresh() async {
    final l = AppLocalizations.of(context);
    final changed = await widget.state.refreshConfig();
    if (!mounted) return;
    setState(() {
      _failed = changed == null;
      _message = changed == null
          ? errorText(l, widget.state.errorCode, widget.state.error)
          : (changed ? l.configUpdated : l.configUnchanged);
    });
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final e = widget.state.enrollment;
    final server = Uri.tryParse(e.panelBase)?.host ?? e.panelBase;
    final name = widget.state.status?.deviceName ?? '';
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // The product's name, never translated (ProAnima Brand `l10n-names`).
          const SectionTitle('Nearspan Relay'),
          const SizedBox(height: 6),
          Text(
            e.deviceId.isNotEmpty
                ? l.relayDeviceLine(name.isNotEmpty ? name : _ltrIsolate(e.deviceId), _ltrIsolate(server))
                : l.relayNotConnected,
            style: TextStyle(color: Pa.text2, fontSize: 14),
          ),
          if (e.deviceId.isNotEmpty) ...[
            const SizedBox(height: 4),
            // An id is not text of the language: isolated left to right, so
            // Arabic keeps its label and the id reads as it is.
            SelectableText(
              l.relayDeviceId(_ltrIsolate(e.deviceId)),
              key: const Key('relay-device-id'),
              style: TextStyle(color: Pa.muted, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: rowGap(context),
            children: [
              if (e.deviceId.isNotEmpty && !e.revoked)
                OutlinedButton(onPressed: widget.state.busy ? null : _refresh, child: Text(l.refreshConfig)),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: SafeArea(
                        child: OnboardingScreen(state: widget.state, locale: widget.locale, startAtCode: true),
                      ),
                    ),
                  ),
                ),
                child: Text(e.deviceId.isNotEmpty ? l.enterNewCode : l.relayConnect),
              ),
              if (e.deviceId.isNotEmpty)
                OutlinedButton(
                  onPressed: widget.state.busy ? null : () => confirmLeaveRelay(context, widget.state),
                  child: Text(l.leaveRelay),
                ),
            ],
          ),
          if (_message != null) ...[
            const SizedBox(height: 10),
            Text(_message!, style: TextStyle(color: _failed ? Pa.critical : Pa.success)),
          ],
        ],
      ),
    );
  }
}

/// The user's own routes and subscriptions: tried after ours, for example
/// when only whitelisted servers get through.
class _CustomRoutesCard extends StatefulWidget {
  const _CustomRoutesCard({super.key, required this.state, required this.locale, required this.field});
  final AppState state;
  final LocaleController locale;

  /// The field for links has the cursor ("Add a server").
  final FocusNode field;

  @override
  State<_CustomRoutesCard> createState() => _CustomRoutesCardState();
}

class _CustomRoutesCardState extends State<_CustomRoutesCard> {
  late final _ctrl = DraftController(widget.state, 'own-routes');
  String? _message;
  bool _failed = false;

  /// The message tells of nothing done that went wrong either (the proxy was
  /// there already): neither the colour of success nor of failure.
  bool _nothingDone = false;

  /// Proxies the last free-text add kept for chosen services: the message
  /// about them offers to use them for all traffic instead.
  List<String> _forServices = const [];

  /// The list of formats that can be pasted is open.
  bool _formats = false;

  /// Takes a message that told of success away after a while.
  Timer? _fade;

  @override
  void dispose() {
    _fade?.cancel();
    _ctrl.dispose();
    super.dispose();
  }

  /// Shows [message] under the buttons. Success fades after a few seconds
  /// (unless it offers something to do); a failure stays until the next
  /// action.
  void _say(String? message, {bool failed = false, bool nothingDone = false, List<String> forServices = const []}) {
    _fade?.cancel();
    setState(() {
      _message = message;
      _failed = failed;
      _nothingDone = nothingDone;
      _forServices = forServices;
    });
    if (message != null && !failed && forServices.isEmpty) {
      _fade = Timer(const Duration(seconds: 8), () {
        if (mounted) setState(() => _message = null);
      });
    }
  }

  /// The failure of the last action, in words.
  String _failure(AppLocalizations l) => errorText(l, widget.state.errorCode, widget.state.actionError);

  /// A scanned QR code: routes and a subscription fill the field, so the
  /// person sees what the code held and presses Add (as on the first run);
  /// a relay's link opens the connect step. Text typed in the field before
  /// is replaced: the code was scanned on purpose.
  Future<void> _scanned(String text) async {
    final message = await handleScanned(
      context,
      widget.state,
      widget.locale,
      text,
      add: (text) async {
        _ctrl.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
        _say(null);
      },
    );
    if (message == null || !mounted) return;
    _say(message, nothingDone: true);
  }

  Future<void> _add() async {
    final typed = _ctrl.text;
    if (typed.trim().isEmpty) return;
    final l = AppLocalizations.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final state = widget.state;
    final added = await state.addRoutes(typed.trim());
    if (added == null) {
      final reason = errorText(l, state.errorCode, state.error);
      mounted ? _say(reason, failed: true) : showNote(messenger, reason, failed: true);
      return;
    }
    // Added: the link does not wait in the field, whatever page is open now.
    _ctrl.done(typed);
    if (!mounted) return;
    _say(
      widget.state.lastAddedServices > 0 ? l.proxyAddedForServices : l.customRoutesAdded(added),
      forServices: widget.state.lastAddedServiceIds,
    );
  }

  /// The proxies just added for chosen services become ordinary routes.
  Future<void> _useForAll() async {
    final l = AppLocalizations.of(context);
    final ids = _forServices;
    final ok = await widget.state.useForAllTraffic(ids);
    if (!mounted) return;
    _say(
      !ok
          ? errorText(l, widget.state.errorCode, widget.state.error)
          : ids.length == 1
          ? l.proxyUsedForAll
          : l.proxiesUsedForAll,
      failed: !ok,
    );
  }

  Future<void> _addProxy() async {
    final l = AppLocalizations.of(context);
    final ok = await showProxyForm(context, widget.state);
    if (!ok || !mounted) return;
    final state = widget.state;
    _say(
      state.lastProxyAdded == 0
          ? l.proxyAlreadyAdded
          : state.lastProxyServices > 0
          ? l.proxyAddedForServices
          : l.customRoutesAdded(state.lastProxyAdded),
      nothingDone: state.lastProxyAdded == 0,
    );
  }

  /// Removes an own route after asking: its link and password are gone
  /// for good.
  Future<void> _removeRoute(ExtraRoute r) async {
    final l = AppLocalizations.of(context);
    final ok = await _confirmRemove(
      context,
      key: const Key('route-remove-dialog'),
      title: l.routeRemoveTitle(r.label),
      body: l.routeRemoveBody,
      action: l.routeRemove,
    );
    if (!ok || !mounted) return;
    await widget.state.removeRoute(r.id);
    if (!mounted) return;
    if (widget.state.actionError != null) _say(_failure(l), failed: true);
  }

  /// Removes a subscription and the routes it brought, after asking.
  Future<void> _removeSubscription(Subscription sub, String host, int count) async {
    final l = AppLocalizations.of(context);
    final ok = await _confirmRemove(
      context,
      key: const Key('subscription-remove-dialog'),
      title: l.subscriptionRemoveTitle(_ltrIsolate(host)),
      body: l.subscriptionRemoveBody(count),
      action: l.subscriptionRemove,
    );
    if (!ok || !mounted) return;
    await widget.state.removeSubscription(sub.url);
    if (!mounted) return;
    if (widget.state.actionError != null) _say(_failure(l), failed: true);
  }

  Future<void> _refreshSubscriptions() async {
    final l = AppLocalizations.of(context);
    await widget.state.refreshSubscriptions();
    if (!mounted) return;
    if (widget.state.actionError != null) _say(_failure(l), failed: true);
  }

  /// "For chosen services only · through the VPN", or null for a route of
  /// the ladder.
  String? _useText(AppLocalizations l, ExtraRoute r) {
    final info = widget.state.status?.serviceRoutes.where((x) => x.id == r.id).firstOrNull;
    if (info == null) return null;
    return '${l.routeServicesBadge} · ${info.throughVpn ? l.routeViaVpn : l.routeDirectly}';
  }

  /// The route carries no UDP (the status says so).
  bool _tcpOnly(ExtraRoute r) => widget.state.status?.allRoutes.any((x) => x.id == r.id && x.tcpOnly) ?? false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    final s = state.settings;
    final manual = s.extraRoutes.where((r) => r.source.isEmpty).toList();
    final compact = _compact(context);
    final field = TextField(
      key: const Key('custom-routes-input'),
      controller: _ctrl,
      focusNode: widget.field,
      minLines: 1,
      maxLines: 3,
      keyboardType: TextInputType.multiline,
      decoration: InputDecoration(hintText: l.customRoutesHint),
    );
    final add = FilledButton(
      key: const Key('custom-routes-add'),
      // As tall as the field it stands beside.
      style: FilledButton.styleFrom(minimumSize: const Size(0, 48), visualDensity: VisualDensity.standard),
      onPressed: state.busy ? null : _add,
      child: Text(l.add),
    );
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.customRoutesTitle),
          const SizedBox(height: 6),
          Text(l.customRoutesBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
          Flush(
            child: TextButton.icon(
              key: const Key('custom-routes-formats'),
              onPressed: () => setState(() => _formats = !_formats),
              icon: Icon(_formats ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 18),
              label: Text(l.customRoutesFormatsTitle),
            ),
          ),
          if (_formats)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(l.customRoutesFormats, style: TextStyle(color: Pa.text2, fontSize: 14, height: 1.45)),
            ),
          const SizedBox(height: 8),
          // A phone or a large font: the field gets the whole width and the
          // button goes under it.
          if (compact) ...[
            field,
            const SizedBox(height: 10),
            add,
          ] else
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: field),
                const SizedBox(width: 10),
                add,
              ],
            ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: 8,
              runSpacing: rowGap(context),
              children: [
                OutlinedButton.icon(
                  onPressed: state.busy ? null : _addProxy,
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: Text(l.proxyAdd),
                ),
                if (canScanQr) ScanQrButton(enabled: !state.busy, onScanned: _scanned),
              ],
            ),
          ),
          if (_message != null) ...[
            const SizedBox(height: 8),
            Text(
              _message!,
              style: TextStyle(
                color: _failed
                    ? Pa.critical
                    : _nothingDone
                    ? Pa.warning
                    : Pa.success,
                fontSize: 14,
              ),
            ),
          ],
          if (_forServices.isNotEmpty)
            Flush(
              child: TextButton(onPressed: state.busy ? null : _useForAll, child: Text(l.proxyUseForAll)),
            ),
          const SizedBox(height: 12),
          if (s.extraRoutes.isEmpty) Text(l.customRoutesEmpty, style: TextStyle(color: Pa.muted, fontSize: 14)),
          for (final r in manual)
            _row(
              l,
              r.label,
              _useText(l, r),
              badge: _tcpOnly(r) ? l.routeTcpOnlyBadge : null,
              onUse: () => showPaDialog<void>(
                context: context,
                builder: (_) => _RouteUseDialog(state: state, routeId: r.id, label: r.label),
              ),
              onEdit: r.proxy == null ? null : () => showProxyForm(context, state, route: r),
              onShare: () => showShareDialog(context, state, name: r.label, routeId: r.id),
              onRemove: () => _removeRoute(r),
              removeLabel: l.routeRemove,
              compact: compact,
              last: r == manual.last,
            ),
          if (s.subscriptions.isNotEmpty) ...[
            const SizedBox(height: 14),
            // The button goes under the heading when both do not fit,
            // instead of squeezing the heading into syllables.
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 12,
              children: [
                Text(l.subscriptionsTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
                Flush(
                  end: true,
                  child: TextButton.icon(
                    key: const Key('subscriptions-refresh'),
                    onPressed: state.busy ? null : _refreshSubscriptions,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: Text(l.refreshSubscriptions),
                  ),
                ),
              ],
            ),
            for (final sub in s.subscriptions) _subscription(context, l, sub),
          ],
        ],
      ),
    );
  }

  Widget _subscription(BuildContext context, AppLocalizations l, Subscription sub) {
    final count = widget.state.settings.extraRoutes.where((r) => r.source == sub.url).length;
    final host = Uri.tryParse(sub.url)?.host ?? sub.url;
    final detail = sub.error.isNotEmpty
        ? l.subscriptionError(plainReason(l, sub.error))
        : l.subscriptionInfo(count, sub.updatedAt == null ? '—' : formatWhen(context, sub.updatedAt!));
    // A subscription is shared as its URL, not route by route.
    return _row(
      l,
      host,
      detail,
      onShare: () =>
          showShareDialog(context, widget.state, name: host, subscription: sub.url, subscriptionError: sub.error),
      onRemove: () => _removeSubscription(sub, host, count),
      removeLabel: l.subscriptionRemove,
      compact: _compact(context),
      failed: sub.error.isNotEmpty,
      extra: _usage(context, l, sub),
      last: sub == widget.state.settings.subscriptions.last,
    );
  }

  /// What the provider said of the plan: traffic used of the total with a
  /// bar, and when it ends; in the warning colour near the end, critical
  /// once it is over. Nothing when the provider said nothing.
  Widget? _usage(BuildContext context, AppLocalizations l, Subscription sub) {
    final share = sub.usedShare;
    final expire = sub.expire;
    if (share == null && sub.used == 0 && expire == null) return null;
    final now = DateTime.now();
    final color = sub.ended(now)
        ? Pa.critical
        : sub.nearEnd(now)
        ? Pa.warning
        : Pa.muted;
    final traffic = sub.total > 0
        ? l.subscriptionUsedOf(formatBytes(l, sub.used), formatBytes(l, sub.total))
        : sub.used > 0
        ? l.subscriptionUsed(formatBytes(l, sub.used))
        : null;
    final date = expire == null ? null : formatDay(context, expire, year: true);
    final when = date == null
        ? null
        : expire!.isAfter(now)
        ? l.subscriptionExpires(date)
        : l.subscriptionExpired(date);
    return Padding(
      key: ValueKey('usage-${sub.url}'),
      padding: const EdgeInsetsDirectional.only(top: 4, end: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (share != null) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(99),
              child: LinearProgressIndicator(
                value: share,
                minHeight: 5,
                backgroundColor: Pa.trackOff,
                color: color == Pa.muted ? Pa.accent : color,
              ),
            ),
            const SizedBox(height: 4),
          ],
          Text(
            [?traffic, ?when].join(' · '),
            style: TextStyle(color: color, fontSize: 12),
          ),
        ],
      ),
    );
  }

  /// A route or a subscription. On a computer its actions are icons beside
  /// it; on a phone or with a large font the title keeps the whole width and
  /// the actions are named items of one menu.
  Widget _row(
    AppLocalizations l,
    String title,
    String? detail, {
    required VoidCallback onShare,
    required VoidCallback onRemove,
    required String removeLabel,
    required bool compact,
    VoidCallback? onUse,
    VoidCallback? onEdit,
    String? badge,
    bool failed = false,
    Widget? extra,
    bool last = false,
  }) {
    final busy = widget.state.busy;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: compact ? 3 : 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        if (detail != null) Text(detail, style: TextStyle(color: failed ? Pa.critical : Pa.muted, fontSize: 12)),
        ?extra,
        if (badge != null)
          Container(
            margin: const EdgeInsets.only(top: 3),
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
            decoration: BoxDecoration(
              color: Pa.warningSurface,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              badge,
              style: TextStyle(color: Pa.warning, fontSize: 11, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
    final List<Widget> actions;
    if (compact) {
      final items = <(String, IconData, VoidCallback?)>[
        if (onUse != null) (l.routeUse, Icons.settings_outlined, onUse),
        if (onEdit != null) (l.proxyEdit, Icons.edit_outlined, busy ? null : onEdit),
        (l.share, Icons.qr_code_2_rounded, onShare),
        (removeLabel, Icons.delete_outline_rounded, busy ? null : onRemove),
      ];
      actions = [
        PopupMenuButton<int>(
          key: const Key('route-row-menu'),
          tooltip: l.moreActions,
          icon: Icon(Icons.more_vert_rounded, color: Pa.muted),
          color: Pa.popover,
          onSelected: (i) => items[i].$3?.call(),
          itemBuilder: (context) => [
            for (final (i, (label, icon, action)) in items.indexed)
              PopupMenuItem<int>(
                value: i,
                enabled: action != null,
                child: Row(
                  children: [
                    Icon(icon, size: 20, color: i == items.length - 1 ? Pa.critical : Pa.text2),
                    const SizedBox(width: 12),
                    Flexible(
                      child: Text(label, style: TextStyle(color: i == items.length - 1 ? Pa.critical : Pa.text)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ];
    } else {
      // Targets of at least 40 px; what each does is in its tooltip.
      Widget icon(String tooltip, IconData data, VoidCallback? onPressed) => IconButton(
        tooltip: tooltip,
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        icon: Icon(data, size: 20, color: Pa.muted),
        onPressed: onPressed,
      );
      actions = [
        if (onEdit != null) icon(l.proxyEdit, Icons.edit_outlined, busy ? null : onEdit),
        if (onUse != null) icon(l.routeUse, Icons.settings_outlined, onUse),
        icon(l.share, Icons.qr_code_2_rounded, onShare),
        icon(removeLabel, Icons.delete_outline_rounded, busy ? null : onRemove),
      ];
    }
    return Container(
      padding: EdgeInsets.only(top: 6, bottom: last ? 0 : 6),
      decoration: BoxDecoration(
        // A line parts a row from the next one: none after the last.
        border: last ? null : Border(bottom: BorderSide(color: Pa.line)),
      ),
      child: Row(
        children: [
          Expanded(child: text),
          ...actions,
        ],
      ),
    );
  }
}

/// A phone, or a font so large that a row of a card no longer has room for
/// a field and a button side by side, or a title and four icons.
bool _compact(BuildContext context) => layoutWidth(context) < 600 || textScaleOf(context) >= 1.3;

/// Asks before something is removed for good: [title] and [body] say what
/// goes, Cancel has the focus and the destructive [action] is in the
/// critical colour. True to remove.
Future<bool> _confirmRemove(
  BuildContext context, {
  required Key key,
  required String title,
  required String body,
  required String action,
}) async {
  final l = AppLocalizations.of(context);
  return await showPaDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          key: key,
          backgroundColor: Pa.card,
          title: Text(title),
          scrollable: true,
          content: Text(body),
          actions: [
            TextButton(
              key: const Key('remove-cancel'),
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l.cancel),
            ),
            FilledButton(
              key: const Key('remove-confirm'),
              style: FilledButton.styleFrom(backgroundColor: Pa.critical),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(action),
            ),
          ],
        ),
      ) ??
      false;
}

/// What one own route is for: every site (a rung of the failover ladder) or
/// chosen services only, how such a route is reached, which "through the
/// VPN" sets go through it, and where its traffic comes out.
class _RouteUseDialog extends StatelessWidget {
  const _RouteUseDialog({required this.state, required this.routeId, required this.label});
  final AppState state;
  final String routeId;
  final String label;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) {
        final st = state.status;
        final info = st?.serviceRoutes.where((r) => r.id == routeId).firstOrNull;
        final services = info != null;
        final route = st?.allRoutes.where((r) => r.id == routeId).firstOrNull;
        // Sets of the "through the VPN" kind can go through this route.
        final sets = st?.ruleSets.where((s) => s.action == RuleAction.proxy).toList() ?? const <RuleSetInfo>[];
        final exit = state.exits[routeId];
        final exitError = state.exitErrors[routeId];
        final asking = state.exitsAsked.contains(routeId);
        // The address sites see can only be asked through the tunnel.
        final vpnOn = st?.connected ?? false;
        final padding = FormPadding.of(context);
        return AlertDialog(
          backgroundColor: Pa.card,
          insetPadding: padding.inset,
          titlePadding: padding.title,
          contentPadding: padding.content,
          actionsPadding: padding.actions,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
              const SizedBox(height: 2),
              Text(l.routeUse, style: TextStyle(color: Pa.text2, fontSize: 14, fontWeight: FontWeight.w400)),
            ],
          ),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SwitchRow(
                    title: l.routeServicesOnly,
                    body: l.routeServicesOnlyBody,
                    value: services,
                    onChanged: state.busy
                        ? null
                        : (v) => state.setRouteUse(routeId, services: v, direct: info != null && !info.throughVpn),
                    report: state,
                    last: info == null && sets.isEmpty,
                  ),
                  if (info != null)
                    SwitchRow(
                      title: l.routeThroughVpn,
                      body: info.local ? l.routeThroughVpnLocal : l.routeThroughVpnBody,
                      value: info.throughVpn,
                      onChanged: state.busy || info.local
                          ? null
                          : (v) => state.setRouteUse(routeId, services: true, direct: !v),
                      report: state,
                      last: sets.isEmpty,
                    ),
                  if (sets.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 14, bottom: 2),
                      child: Text(
                        l.routeSetsTitle,
                        style: TextStyle(color: Pa.text2, fontSize: 13, fontWeight: FontWeight.w600),
                      ),
                    ),
                  for (final s in sets)
                    SwitchRow(
                      title: s.label,
                      value: s.enabled && s.route == routeId,
                      onChanged: state.busy ? null : (v) => state.setRuleSetRoute(s.id, v ? routeId : ''),
                      report: state,
                      last: s == sets.last,
                    ),
                  if (route != null && route.tcpOnly)
                    Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text(
                        route.protocol == 'socks' ? '${l.routeTcpOnlyBody} ${l.routeTcpOnlySocks}' : l.routeTcpOnlyBody,
                        style: TextStyle(color: Pa.warning, fontSize: 13),
                      ),
                    ),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        key: const Key('route-exit-check'),
                        onPressed: asking || !vpnOn ? null : () => state.checkExit(routeId),
                        icon: asking
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.travel_explore_rounded, size: 18),
                        label: Text(l.exitCheck),
                      ),
                      if (!vpnOn) Text(l.exitVpnOff, style: TextStyle(color: Pa.muted, fontSize: 14)),
                      if (exit != null)
                        Text(
                          l.exitResult(exit.ip, exit.country.isEmpty ? '—' : exit.country, exit.latencyMs),
                          style: TextStyle(color: Pa.success, fontSize: 14),
                        ),
                      if (exitError != null && (vpnOn || exitError != 'vpn_off'))
                        Text(
                          exitError == 'vpn_off' ? l.exitVpnOff : l.exitFailed,
                          style: TextStyle(color: Pa.critical, fontSize: 14),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l.close))],
        );
      },
    );
  }
}

/// The core's log, to copy and send when something does not work (on a
/// phone there is no other way to read it).
class _LogPage extends StatefulWidget {
  const _LogPage({required this.state});
  final AppState state;

  @override
  State<_LogPage> createState() => _LogPageState();
}

class _LogPageState extends State<_LogPage> {
  late Future<String> _log = widget.state.core.debugLog();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Pa.bg,
        title: Text(l.debugLogTitle),
        actions: [
          IconButton(
            key: const Key('log-refresh'),
            tooltip: l.refresh,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => setState(() => _log = widget.state.core.debugLog()),
          ),
        ],
      ),
      body: FutureBuilder<String>(
        future: _log,
        builder: (context, snap) {
          if (!snap.hasData && !snap.hasError) return const Center(child: CircularProgressIndicator());
          final text = snap.data;
          final error = snap.error;
          // No log to show or copy: say why in words, not as an error code.
          final problem = text != null
              ? null
              : error is CoreException && error.status != null
              ? errorText(l, error.code, error.message)
              : _mobile
              ? l.logUnavailableMobile
              : l.logUnavailable;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: FilledButton.icon(
                  key: const Key('log-copy'),
                  onPressed: text == null || text.isEmpty
                      ? null
                      : () async {
                          await Clipboard.setData(ClipboardData(text: text));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.copied)));
                          }
                        },
                  icon: const Icon(Icons.copy_rounded, size: 18),
                  label: Text(l.copyLog),
                ),
              ),
              Expanded(
                child: problem != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 460),
                            child: Text(
                              problem,
                              key: const Key('log-unavailable'),
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Pa.text2, fontSize: 15, height: 1.45),
                            ),
                          ),
                        ),
                      )
                    : SingleChildScrollView(
                        reverse: true,
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                        // A log reads left to right in every language.
                        child: Directionality(
                          textDirection: TextDirection.ltr,
                          child: SelectableText(
                            text!,
                            style: TextStyle(
                              fontFamily: fontMono,
                              fontFamilyFallback: fontMonoFallback,
                              fontSize: 11.5,
                              color: Pa.text2,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Updates through ProAnima Hub: the state, check / install, the channel
/// and the anonymous statistics; and the route reports to the relay.
class _UpdatesCard extends StatefulWidget {
  const _UpdatesCard({super.key, required this.state});
  final AppState state;

  @override
  State<_UpdatesCard> createState() => _UpdatesCardState();
}

class _UpdatesCardState extends State<_UpdatesCard> {
  /// The release notes are open in full.
  bool _allNotes = false;

  /// Why the last install or check did not start, in words.
  String? _error;

  Future<void> _act(Future<void> Function() action) async {
    final l = AppLocalizations.of(context);
    setState(() => _error = null);
    await action();
    if (!mounted) return;
    final state = widget.state;
    final failed = state.actionError;
    setState(() => _error = failed == null ? null : errorText(l, state.errorCode, failed));
  }

  /// "You have 0.4.0 · checked at 14:06" (a date when not today).
  String _installed(BuildContext context, AppLocalizations l, UpdateInfo u) {
    final version = l.updateInstalledLine(u.current.isNotEmpty ? u.current : appVersion);
    final at = u.checkedAt?.toLocal();
    if (at == null) return version;
    final now = DateTime.now();
    final today = at.year == now.year && at.month == now.month && at.day == now.day;
    final when = today
        ? l.updateCheckedAt(formatTime(context, at))
        : l.updateCheckedOn('${formatDay(context, at)}, ${formatTime(context, at)}');
    return '$version · $when';
  }

  /// The notes do not fit in [lines] lines of [width].
  static bool _long(BuildContext context, String text, TextStyle style, double width, int lines) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: lines,
    )..layout(maxWidth: width);
    final over = painter.didExceedMaxLines;
    painter.dispose();
    return over;
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final state = widget.state;
    final u = state.update;
    final String line;
    switch (u.state) {
      case 'checking':
        line = l.updateChecking;
      case 'downloading':
        line = u.total > 0
            ? l.updateDownloading(u.latest, (u.received * 100 ~/ u.total).clamp(0, 100))
            : l.updateDownloading(u.latest, 0);
      case 'ready':
        line = l.updateReady(u.latest);
      case 'installing':
        line = l.updateInstalling(u.latest);
      case 'error':
        line = u.offline ? l.updateOffline : l.updateFailed(plainReason(l, u.error));
      default:
        line = u.enabled ? l.updateUpToDate : l.updateDevBuild;
    }
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.updatesTitle),
          const SizedBox(height: 6),
          LayoutBuilder(
            builder: (context, c) {
              final status = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    line,
                    key: const Key('update-line'),
                    style: TextStyle(color: u.state == 'error' ? Pa.critical : Pa.text2, fontSize: 14),
                  ),
                  if (u.enabled) ...[
                    const SizedBox(height: 2),
                    Text(
                      _installed(context, l, u),
                      key: const Key('update-installed'),
                      style: TextStyle(color: Pa.muted, fontSize: 13),
                    ),
                  ],
                ],
              );
              final Widget button = u.ready
                  ? FilledButton.icon(
                      onPressed: state.busy ? null : () => _act(state.installUpdate),
                      icon: const Icon(Icons.system_update_alt_rounded, size: 18),
                      label: Text(l.updateInstall),
                    )
                  : OutlinedButton(
                      onPressed: !u.enabled || state.busy || u.state == 'checking' || u.state == 'downloading'
                          ? null
                          : () => _act(state.checkUpdate),
                      child: Text(l.updateCheck),
                    );
              // A narrow card or a large font: the button under the text,
              // never a column of letters beside it.
              if (c.maxWidth < 480 || textScaleOf(context) >= 1.3) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [status, const SizedBox(height: 10), button],
                );
              }
              return Row(
                children: [
                  Expanded(child: status),
                  const SizedBox(width: 12),
                  button,
                ],
              );
            },
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_error!, style: TextStyle(color: Pa.critical, fontSize: 13)),
            ),
          if (u.ready && u.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            // The notes come from the release, in English: left to right
            // in every language.
            Directionality(
              textDirection: TextDirection.ltr,
              child: LayoutBuilder(
                builder: (context, c) {
                  final style = TextStyle(color: Pa.muted, fontSize: 13, height: 1.35);
                  final long = _long(context, u.notes, style, c.maxWidth, 6);
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        u.notes,
                        key: const Key('update-notes'),
                        maxLines: _allNotes ? null : 6,
                        overflow: _allNotes ? null : TextOverflow.ellipsis,
                        style: style,
                      ),
                      if (long)
                        Directionality(
                          textDirection: Directionality.of(this.context),
                          child: Flush(
                            child: TextButton(
                              key: const Key('update-notes-more'),
                              onPressed: () => setState(() => _allNotes = !_allNotes),
                              child: Text(_allNotes ? l.updateNotesLess : l.updateNotesMore),
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
          const SizedBox(height: 4),
          SwitchRow(
            title: l.updateBeta,
            body: l.updateBetaBody,
            value: state.settings.updateChannel == 'beta',
            onChanged: state.busy ? null : state.setUpdateChannel,
            report: state,
            last: true,
          ),
        ],
      ),
    );
  }
}

/// Privacy (ProAnima Brand set-order: after Updates): usage statistics to
/// the studio and route reports to the relay, each with its switch, and a
/// word on update checks, which are not statistics (stat-updates).
class _PrivacyCard extends StatefulWidget {
  const _PrivacyCard({super.key, required this.state, required this.locale});
  final AppState state;
  final LocaleController locale;

  @override
  State<_PrivacyCard> createState() => _PrivacyCardState();
}

class _PrivacyCardState extends State<_PrivacyCard> {
  AppState get state => widget.state;
  LocaleController get locale => widget.locale;

  /// The question about deleting the data is open.
  bool _asking = false;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.settingsPrivacy),
          const SizedBox(height: 4),
          SwitchRow(
            title: l.shareStats,
            body: l.shareStatsBody,
            value: state.settings.statsOn,
            onChanged: state.busy ? null : state.setShareStats,
            report: state,
          ),
          InstallNumber(state: state, asking: _asking),
          SwitchRow(
            title: l.serverReports,
            body: l.serverReportsBody,
            value: state.settings.serverReports,
            onChanged: state.busy ? null : state.setServerReports,
            report: state,
          ),
          // Crash reports (ProAnima Brand `stat-crash`): ask, always, never.
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(
              l.crashReportsLabel,
              style: TextStyle(color: Pa.text, fontSize: 15, fontWeight: FontWeight.w600),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 8),
            child: Text(l.crashReportsBody, style: TextStyle(color: Pa.muted, fontSize: 13, height: 1.4)),
          ),
          ListenableBuilder(
            listenable: locale,
            builder: (context, _) => Wrap(
              spacing: 8,
              runSpacing: rowGap(context),
              children: [
                for (final MapEntry(key: mode, value: label) in {
                  'ask': l.crashAsk,
                  'always': l.crashAlways,
                  'never': l.crashNever,
                }.entries)
                  ChoicePill(
                    key: Key('crash-reports-$mode'),
                    label: Text(label),
                    selected: locale.crashReports == mode,
                    onSelected: () => locale.setCrashReports(mode),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 12, bottom: 4),
            child: Text(l.consentUpdates, style: TextStyle(color: Pa.muted, fontSize: 13, height: 1.4)),
          ),
          YourDataBlock(
            state: state,
            locale: locale,
            onAsking: (asking) {
              if (mounted) setState(() => _asking = asking);
            },
          ),
          // What is sent and kept, in full (ProAnima Brand `about-links`).
          const SizedBox(height: 4),
          Flush(
            child: TextButton.icon(
              key: const Key('privacy-policy'),
              onPressed: () => openInBrowser(appPrivacyUrl(Localizations.localeOf(context).languageCode)),
              icon: const Icon(Icons.open_in_new_rounded, size: 16),
              label: Text(l.privacyPolicyLink),
            ),
          ),
        ],
      ),
    );
  }
}
