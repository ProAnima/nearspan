import 'dart:io';

import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../core/app_state.dart';
import '../core/locale_controller.dart';
import '../core/models.dart';
import 'dialogs.dart';
import 'network_setup.dart';
import 'onboarding_screen.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart' show fontMono, fontMonoFallback;
import '../theme/tokens.dart';
import 'about.dart';
import 'agents_card.dart';
import 'appearance.dart';
import 'common.dart';
import 'proxy_form.dart';
import 'qr_scan.dart';
import 'share_dialog.dart';
import 'trusted_wifi.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key, required this.state, required this.locale, this.startTour});
  final AppState state;
  final LocaleController locale;

  /// Shows the introduction tour again (ui/tour.dart).
  final VoidCallback? startTour;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return ListView(
      padding: pagePadding(context),
      children: [
        PageHeader(title: l.navSettings),
        const SizedBox(height: Pa.headerGap),
        PaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.settingsLanguage),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  _langChip(l.languageSystem, null),
                  for (final code in LocaleController.supported) _langChip(LocaleController.nativeNames[code]!, code),
                ],
              ),
              const SizedBox(height: 8),
              // Guided tours (ProAnima Brand `tours`, section General).
              _SwitchRow(
                key: const Key('settings-tours'),
                title: l.toursSetting,
                body: l.toursSettingBody,
                value: locale.tours,
                onChanged: locale.setTours,
                last: true,
              ),
            ],
          ),
        ),
        const SizedBox(height: Pa.gap),
        AppearanceCard(locale: locale),
        const SizedBox(height: Pa.gap),
        PaCard(
          padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 12, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.settingsConnection),
              const SizedBox(height: 4),
              _SwitchRow(
                title: l.autoConnect,
                body: l.autoConnectBody,
                value: state.settings.autoConnect,
                onChanged: state.busy ? null : state.setAutoConnect,
              ),
              _SwitchRow(
                title: l.meshAlways,
                body: l.meshAlwaysBody,
                value: state.settings.meshAlways,
                onChanged: state.busy ? null : state.setMeshAlways,
              ),
              _SwitchRow(
                title: l.killSwitch,
                body: l.killSwitchBody,
                value: state.settings.killSwitch,
                onChanged: state.busy ? null : state.setKillSwitch,
              ),
              if (Platform.isWindows)
                _SwitchRow(
                  title: l.launchAtLogin,
                  body: l.launchAtLoginBody,
                  value: state.launchAtLogin,
                  onChanged: state.setLaunchAtLogin,
                  last: true,
                ),
            ],
          ),
        ),
        const SizedBox(height: Pa.gap),
        // Nothing reports the Wi-Fi name on Apple yet.
        if (Platform.isWindows || Platform.isAndroid) ...[TrustedWifiCard(state: state), const SizedBox(height: Pa.gap)],
        PaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.networkTitle),
              const SizedBox(height: 6),
              Text(l.networkBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
              const SizedBox(height: 14),
              NetworkSetup(state: state),
            ],
          ),
        ),
        const SizedBox(height: Pa.gap),
        _CustomRoutesCard(state: state, locale: locale),
        const SizedBox(height: Pa.gap),
        _EnrollmentCard(state: state, locale: locale),
        const SizedBox(height: Pa.gap),
        _UpdatesCard(state: state),
        const SizedBox(height: Pa.gap),
        _PrivacyCard(state: state),
        // MCP for AI agents runs on the computer (nearspan-core mcp).
        if (Platform.isWindows) ...[const SizedBox(height: Pa.gap), AgentsCard(corePath: nearspanCorePath())],
        const SizedBox(height: Pa.gap),
        PaCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SectionTitle(l.diagnostics),
              const SizedBox(height: 6),
              Text(l.diagnosticsBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
              const SizedBox(height: 12),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  onPressed: () =>
                      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _LogPage(state: state))),
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: Text(l.showLog),
                ),
              ),
            ],
          ),
        ),
        if (startTour != null) ...[
          const SizedBox(height: Pa.gap),
          PaCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SectionTitle(l.tourAgainTitle),
                const SizedBox(height: 6),
                Text(l.tourAgainBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
                const SizedBox(height: 12),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: OutlinedButton.icon(
                    onPressed: startTour,
                    icon: const Icon(Icons.explore_outlined, size: 18),
                    label: Text(l.tourAgain),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: Pa.gap),
        AboutCard(state: state),
      ],
    );
  }

  Widget _langChip(String label, String? code) {
    final selected = locale.code == code;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      showCheckmark: false,
      backgroundColor: Pa.well,
      selectedColor: Pa.accentSurface,
      side: BorderSide(color: selected ? Pa.accent : Pa.lineStrong),
      labelStyle: TextStyle(color: selected ? Pa.text : Pa.text2, fontSize: 15, fontWeight: FontWeight.w600),
      onSelected: (_) => locale.set(code),
    );
  }
}

class _EnrollmentCard extends StatefulWidget {
  const _EnrollmentCard({required this.state, required this.locale});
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
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.settingsDevice),
          const SizedBox(height: 6),
          Text(
            e.deviceId.isNotEmpty ? l.deviceIdentity(e.deviceId, server) : l.relayNotConnected,
            style: TextStyle(color: Pa.text2, fontSize: 14),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              if (e.deviceId.isNotEmpty && !e.revoked)
                OutlinedButton(onPressed: widget.state.busy ? null : _refresh, child: Text(l.refreshConfig)),
              OutlinedButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => Scaffold(
                      body: OnboardingScreen(state: widget.state, locale: widget.locale, startAtCode: true),
                    ),
                  ),
                ),
                child: Text(e.deviceId.isNotEmpty ? l.enterNewCode : l.relayConnect),
              ),
              if (e.deviceId.isNotEmpty)
                TextButton(
                  onPressed: widget.state.busy ? null : () => confirmLeaveRelay(context, widget.state),
                  child: Text(l.leaveRelay, style: TextStyle(color: Pa.text2)),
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

/// A setting with a switch, one row of the grouped card.
class _SwitchRow extends StatelessWidget {
  const _SwitchRow({
    super.key,
    required this.title,
    required this.body,
    required this.value,
    required this.onChanged,
    this.last = false,
  });
  final String title;
  final String body;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 12),
    decoration: BoxDecoration(
      border: last ? null : Border(bottom: BorderSide(color: Pa.line)),
    ),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
              const SizedBox(height: 4),
              Text(body, style: TextStyle(color: Pa.text2, fontSize: 14)),
            ],
          ),
        ),
        Switch(value: value, onChanged: onChanged),
      ],
    ),
  );
}

/// The user's own routes and subscriptions: tried after ours, for example
/// when only whitelisted servers get through.
class _CustomRoutesCard extends StatefulWidget {
  const _CustomRoutesCard({required this.state, required this.locale});
  final AppState state;
  final LocaleController locale;

  @override
  State<_CustomRoutesCard> createState() => _CustomRoutesCardState();
}

class _CustomRoutesCardState extends State<_CustomRoutesCard> {
  final _ctrl = TextEditingController();
  String? _message;
  bool _failed = false;

  /// The message tells of nothing done that went wrong either (the proxy was
  /// there already): neither the colour of success nor of failure.
  bool _nothingDone = false;

  /// Proxies the last free-text add kept for chosen services: the message
  /// about them offers to use them for all traffic instead.
  List<String> _forServices = const [];

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  /// A scanned QR code: routes and a subscription are added as if pasted,
  /// a relay's link opens the connect step.
  Future<void> _scanned(String text) async {
    final message = await handleScanned(
      context,
      widget.state,
      widget.locale,
      text,
      add: (text) async {
        _ctrl.text = text;
        await _add();
      },
    );
    if (message == null || !mounted) return;
    setState(() {
      _failed = false;
      _nothingDone = true;
      _forServices = const [];
      _message = message;
    });
  }

  Future<void> _add() async {
    final input = _ctrl.text.trim();
    if (input.isEmpty) return;
    final l = AppLocalizations.of(context);
    final added = await widget.state.addRoutes(input);
    if (!mounted) return;
    setState(() {
      _failed = added == null;
      _nothingDone = false;
      _forServices = added == null ? const [] : widget.state.lastAddedServiceIds;
      _message = added == null
          ? errorText(l, widget.state.errorCode, widget.state.error)
          : widget.state.lastAddedServices > 0
          ? l.proxyAddedForServices
          : l.customRoutesAdded(added);
      if (added != null) _ctrl.clear();
    });
  }

  /// The proxies just added for chosen services become ordinary routes.
  Future<void> _useForAll() async {
    final l = AppLocalizations.of(context);
    final ids = _forServices;
    final ok = await widget.state.useForAllTraffic(ids);
    if (!mounted) return;
    setState(() {
      _failed = !ok;
      _nothingDone = false;
      _forServices = const [];
      _message = !ok
          ? errorText(l, widget.state.errorCode, widget.state.error)
          : ids.length == 1
          ? l.proxyUsedForAll
          : l.proxiesUsedForAll;
    });
  }

  Future<void> _addProxy() async {
    final l = AppLocalizations.of(context);
    final ok = await showProxyForm(context, widget.state);
    if (!ok || !mounted) return;
    final state = widget.state;
    setState(() {
      _failed = false;
      _nothingDone = state.lastProxyAdded == 0;
      _forServices = const [];
      _message = state.lastProxyAdded == 0
          ? l.proxyAlreadyAdded
          : state.lastProxyServices > 0
          ? l.proxyAddedForServices
          : l.customRoutesAdded(state.lastProxyAdded);
    });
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
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.customRoutesTitle),
          const SizedBox(height: 6),
          Text(l.customRoutesBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
          const SizedBox(height: 14),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: TextField(
                  controller: _ctrl,
                  minLines: 1,
                  maxLines: 3,
                  keyboardType: TextInputType.multiline,
                  decoration: InputDecoration(hintText: l.customRoutesHint),
                ),
              ),
              const SizedBox(width: 10),
              FilledButton(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: state.busy ? null : _add,
                child: Text(l.add),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: Wrap(
              spacing: 10,
              runSpacing: 8,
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
            Align(
              alignment: AlignmentDirectional.centerStart,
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
              onRemove: () => state.removeRoute(r.id),
            ),
          if (s.subscriptions.isNotEmpty) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(l.subscriptionsTitle, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                TextButton.icon(
                  onPressed: state.busy ? null : state.refreshSubscriptions,
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: Text(l.refreshSubscriptions),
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
        ? l.subscriptionError(sub.error)
        : l.subscriptionInfo(count, sub.updatedAt == null ? '—' : formatTime(context, sub.updatedAt!));
    // A subscription is shared as its URL, not route by route.
    return _row(
      l,
      host,
      detail,
      onShare: () => showShareDialog(context, widget.state, name: host, subscription: sub.url),
      onRemove: () => widget.state.removeSubscription(sub.url),
      failed: sub.error.isNotEmpty,
      extra: _usage(context, l, sub),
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
    final date = expire == null ? null : DateFormat.yMMMd(Localizations.localeOf(context).toLanguageTag()).format(expire);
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

  Widget _row(
    AppLocalizations l,
    String title,
    String? detail, {
    required VoidCallback onShare,
    required VoidCallback onRemove,
    VoidCallback? onUse,
    VoidCallback? onEdit,
    String? badge,
    bool failed = false,
    Widget? extra,
  }) =>
      Container(
        padding: const EdgeInsets.symmetric(vertical: 6),
        decoration: BoxDecoration(
          border: Border(bottom: BorderSide(color: Pa.line)),
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                  if (detail != null)
                    Text(detail, style: TextStyle(color: failed ? Pa.critical : Pa.muted, fontSize: 12)),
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
              ),
            ),
            if (onEdit != null)
              IconButton(
                tooltip: l.proxyEdit,
                icon: Icon(Icons.edit_outlined, size: 18, color: Pa.muted),
                onPressed: widget.state.busy ? null : onEdit,
              ),
            if (onUse != null)
              IconButton(
                tooltip: l.routeUse,
                icon: Icon(Icons.settings_outlined, size: 18, color: Pa.muted),
                onPressed: onUse,
              ),
            IconButton(
              tooltip: l.share,
              icon: Icon(Icons.qr_code_2_rounded, size: 18, color: Pa.muted),
              onPressed: onShare,
            ),
            IconButton(
              tooltip: l.remove,
              icon: Icon(Icons.close_rounded, size: 18, color: Pa.muted),
              onPressed: widget.state.busy ? null : onRemove,
            ),
          ],
        ),
      );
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
        final failed = state.actionError != null && state.errorCode == 'last_route';
        return AlertDialog(
          backgroundColor: Pa.card,
          title: Text(label, maxLines: 2, overflow: TextOverflow.ellipsis),
          contentPadding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _SwitchRow(
                    title: l.routeServicesOnly,
                    body: l.routeServicesOnlyBody,
                    value: services,
                    onChanged: state.busy
                        ? null
                        : (v) => state.setRouteUse(routeId, services: v, direct: info != null && !info.throughVpn),
                  ),
                  if (failed)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(l.errLastRoute, style: TextStyle(color: Pa.critical, fontSize: 13)),
                    ),
                  if (info != null)
                    _SwitchRow(
                      title: l.routeThroughVpn,
                      body: info.local ? l.routeThroughVpnLocal : l.routeThroughVpnBody,
                      value: info.throughVpn,
                      onChanged: state.busy || info.local
                          ? null
                          : (v) => state.setRouteUse(routeId, services: true, direct: !v),
                    ),
                  for (final s in sets)
                    _SwitchRow(
                      title: s.label,
                      body: l.routeSetBody,
                      value: s.enabled && s.route == routeId,
                      onChanged: state.busy ? null : (v) => state.setRuleSetRoute(s.id, v ? routeId : ''),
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
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 12,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      OutlinedButton.icon(
                        onPressed: asking ? null : () => state.checkExit(routeId),
                        icon: asking
                            ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
                            : const Icon(Icons.travel_explore_rounded, size: 18),
                        label: Text(l.exitCheck),
                      ),
                      if (exit != null)
                        Text(
                          l.exitResult(exit.ip, exit.country.isEmpty ? '—' : exit.country, exit.latencyMs),
                          style: TextStyle(color: Pa.success, fontSize: 14),
                        ),
                      if (exitError != null)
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
        title: Text(l.diagnostics),
        actions: [
          IconButton(
            tooltip: l.showLog,
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => setState(() => _log = widget.state.core.debugLog()),
          ),
        ],
      ),
      body: FutureBuilder<String>(
        future: _log,
        builder: (context, snap) {
          if (!snap.hasData && !snap.hasError) return const Center(child: CircularProgressIndicator());
          final text = snap.data ?? '${snap.error}';
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                child: FilledButton.icon(
                  onPressed: () async {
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
                child: SingleChildScrollView(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  child: SelectableText(
                    text,
                    style: TextStyle(fontFamily: fontMono, fontFamilyFallback: fontMonoFallback, fontSize: 11.5, color: Pa.text2, height: 1.35),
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
class _UpdatesCard extends StatelessWidget {
  const _UpdatesCard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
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
        line = l.updateFailed(u.error);
      default:
        line = u.enabled ? l.updateUpToDate : l.updateDevBuild;
    }
    return PaCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.updatesTitle),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsetsDirectional.only(end: 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    line,
                    style: TextStyle(color: u.state == 'error' ? Pa.critical : Pa.text2, fontSize: 14),
                  ),
                ),
                const SizedBox(width: 12),
                if (u.ready)
                  FilledButton.icon(
                    onPressed: state.busy ? null : () => state.installUpdate(),
                    icon: const Icon(Icons.system_update_alt_rounded, size: 18),
                    label: Text(l.updateInstall),
                  )
                else
                  OutlinedButton(
                    onPressed: !u.enabled || state.busy || u.state == 'checking' || u.state == 'downloading'
                        ? null
                        : state.checkUpdate,
                    child: Text(l.updateCheck),
                  ),
              ],
            ),
          ),
          if (u.ready && u.notes.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(u.notes, maxLines: 6, overflow: TextOverflow.ellipsis,
                style: TextStyle(color: Pa.muted, fontSize: 13, height: 1.35)),
          ],
          const SizedBox(height: 8),
          _SwitchRow(
            title: l.updateBeta,
            body: l.updateBetaBody,
            value: state.settings.updateChannel == 'beta',
            onChanged: state.busy ? null : state.setUpdateChannel,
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
class _PrivacyCard extends StatelessWidget {
  const _PrivacyCard({required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PaCard(
      padding: const EdgeInsetsDirectional.fromSTEB(18, 16, 12, 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.settingsPrivacy),
          const SizedBox(height: 4),
          _SwitchRow(
            title: l.shareStats,
            body: l.shareStatsBody,
            value: state.settings.statsAsked && !state.settings.noStats,
            onChanged: state.busy ? null : state.setShareStats,
          ),
          _SwitchRow(
            title: l.serverReports,
            body: l.serverReportsBody,
            value: state.settings.serverReports,
            onChanged: state.busy ? null : state.setServerReports,
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(0, 12, 6, 12),
            child: Text(l.consentUpdates, style: TextStyle(color: Pa.muted, fontSize: 13, height: 1.4)),
          ),
        ],
      ),
    );
  }
}
