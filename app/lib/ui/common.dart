import 'dart:async';
import 'dart:io' show Platform;

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart' show DateFormat, NumberFormat;

import '../core/app_state.dart';
import '../core/models.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'country.dart';
import 'dialogs.dart';

export 'country.dart' show CountryTag, groupLabel, showFlagEmoji;

/// The user's text scale (1.0 = 100 %), within the range the layouts are
/// checked for (test/layout_sweep goes up to 200 %).
double textScaleOf(BuildContext context) => (MediaQuery.textScalerOf(context).scale(100) / 100).clamp(1.0, 2.5);

/// A width measured in text rather than pixels: the real width (the
/// window's, or [width]) divided by the text scale. Layouts fold by it, so a
/// row that needs 600 px of text at 100 % folds at the same point of
/// crowding whatever the font size: 200 % text in a 1000 px window folds
/// like 100 % text in a 500 px one.
double layoutWidth(BuildContext context, [double? width]) =>
    (width ?? MediaQuery.sizeOf(context).width) / textScaleOf(context);

/// Wide enough for the sidebar and table-like rows (a desktop window);
/// below it the app is laid out like on a phone.
bool isWideLayout(BuildContext context) => layoutWidth(context) >= 900;

/// Shrinks a control that cannot wrap (a segmented button) to the width it
/// has, instead of letting its labels be cut.
class FitWidth extends StatelessWidget {
  const FitWidth({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => FittedBox(fit: BoxFit.scaleDown, alignment: AlignmentDirectional.centerStart, child: child);
}

/// Page margins: generous on desktop, compact on phones.
EdgeInsets pagePadding(BuildContext context) => layoutWidth(context) < 600
    ? const EdgeInsets.fromLTRB(16, 16, 16, 20)
    : const EdgeInsets.fromLTRB(28, 20, 28, 20);

/// Controls keep the 48 px a finger needs (a phone); with a mouse they are
/// as large as they look.
bool touchTargets(BuildContext context) => Theme.of(context).materialTapTargetSize == MaterialTapTargetSize.padded;

/// The space between rows of chips or buttons that wrap, so that [gap] is
/// what is seen: a chip on a phone already has room above and below it
/// inside its touch target.
double rowGap(BuildContext context, [double gap = 8]) => touchTargets(context) ? 0 : gap;

/// The padding of a card whose title has a button beside it. The button is
/// taller than the title: with the usual padding the title would stand
/// lower than in the card next to it.
EdgeInsets titleActionPadding(BuildContext context) => EdgeInsets.fromLTRB(18, touchTargets(context) ? 6 : 14, 18, 18);

/// Puts a text button in line with the text around it: a text button has
/// room inside its edges for the highlight, and without this its words start
/// (or, with [end], finish) that far from everything above and below. The
/// highlight reaches out over the edge instead.
class Flush extends StatelessWidget {
  const Flush({super.key, required this.child, this.end = false, this.inline = false});
  final Widget child;
  final bool end;

  /// First in a row of buttons: as wide as the button, not as the card.
  final bool inline;

  static const _room = 8.0;

  @override
  Widget build(BuildContext context) {
    final back = (Directionality.of(context) == TextDirection.rtl) == end;
    return TextButtonTheme(
      data: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: _room),
        ).merge(Theme.of(context).textButtonTheme.style),
      ),
      child: Align(
        alignment: end ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
        widthFactor: end || inline ? 1 : null,
        heightFactor: 1,
        child: Transform.translate(offset: Offset(back ? -_room : _room, 0), child: child),
      ),
    );
  }
}

/// One of several answers, chosen by a press: the language, the theme, a
/// private network.
class ChoicePill extends StatelessWidget {
  const ChoicePill({super.key, required this.label, required this.selected, required this.onSelected, this.icon});
  final Widget label;
  final bool selected;
  final VoidCallback onSelected;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => ChoiceChip(
    avatar: icon == null ? null : Icon(icon, size: 18, color: selected ? Pa.accent : Pa.text2),
    label: label,
    selected: selected,
    showCheckmark: false,
    backgroundColor: Pa.well,
    selectedColor: Pa.accentSurface,
    side: BorderSide(color: selected ? Pa.accent : Pa.lineStrong),
    labelStyle: TextStyle(
      color: selected ? Pa.text : Pa.text2,
      fontSize: 14,
      // One line height for every script: Hindi, Arabic and Chinese names
      // would otherwise make their chips taller than the rest of the row.
      height: 20 / 14,
      fontWeight: FontWeight.w600,
    ),
    onSelected: (_) => onSelected(),
  );
}

/// A setting with a switch, one row of a card. A press anywhere on the row
/// turns it, and a screen reader hears its name with the switch.
class SwitchRow extends StatefulWidget {
  const SwitchRow({
    super.key,
    required this.title,
    this.body,
    required this.value,
    required this.onChanged,
    this.report,
    this.last = false,
  });
  final String title;
  final String? body;
  final bool value;
  final FutureOr<void> Function(bool)? onChanged;

  /// When set, the switch's action is an action of [report]: if it fails,
  /// what went wrong is said under the row until the switch is used again.
  final AppState? report;

  /// The last row of its group: no line under it, and the card's own
  /// padding is all the room below.
  final bool last;

  @override
  State<SwitchRow> createState() => _SwitchRowState();
}

class _SwitchRowState extends State<SwitchRow> {
  String? _error;

  Future<void> _changed(bool value) async {
    final report = widget.report;
    if (_error != null) setState(() => _error = null);
    await widget.onChanged?.call(value);
    if (report == null || !mounted) return;
    final failed = report.actionError;
    final l = AppLocalizations.of(context);
    setState(() => _error = failed == null ? null : errorText(l, report.errorCode, failed));
  }

  @override
  Widget build(BuildContext context) {
    final body = widget.body;
    final error = _error;
    final onChanged = widget.onChanged == null ? null : _changed;
    return MergeSemantics(
      child: MouseRegion(
        cursor: onChanged == null ? MouseCursor.defer : SystemMouseCursors.click,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // The switch itself says what a press does.
          excludeFromSemantics: true,
          onTap: onChanged == null ? null : () => onChanged(!widget.value),
          child: Container(
            padding: EdgeInsets.only(top: 12, bottom: widget.last ? 0 : 12),
            decoration: BoxDecoration(
              border: widget.last ? null : Border(bottom: BorderSide(color: Pa.line)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                      if (body != null) ...[
                        const SizedBox(height: 4),
                        Text(body, style: TextStyle(color: Pa.text2, fontSize: 14)),
                      ],
                      if (error != null) ...[
                        const SizedBox(height: 6),
                        Text(error, style: TextStyle(color: Pa.critical, fontSize: 13)),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Switch(value: widget.value, onChanged: onChanged),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The Nearspan product icon from ProAnima Brand (packaging/windows/assets/make_assets.py).
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 36});
  final double size;

  @override
  // The mark is a dark tile: on a dark surface a thin line keeps its edge.
  Widget build(BuildContext context) => Container(
    foregroundDecoration: Pa.dark
        ? BoxDecoration(
            borderRadius: BorderRadius.circular(size * 0.24),
            border: Border.all(color: Pa.lineStrong),
          )
        : null,
    child: Image.asset(
      'assets/brand/mark.png',
      width: size,
      height: size,
      filterQuality: FilterQuality.high,
      semanticLabel: 'Nearspan',
    ),
  );
}

/// "Nearspan" in one colour, as the brand's lockup sets the product name.
class Wordmark extends StatelessWidget {
  const Wordmark({super.key, this.size = 16});
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    'Nearspan',
    maxLines: 1,
    softWrap: false,
    style: TextStyle(fontWeight: FontWeight.w700, fontSize: size, letterSpacing: -0.1),
  );
}

/// One step replaces another (the first start, the introduction tour): the
/// new one fades in with a short rise over the old one, and the box grows or
/// shrinks to it smoothly. [child] carries a key that names its step and
/// takes the whole width. With animations switched off in the system the
/// change is immediate.
class StepSwitcher extends StatelessWidget {
  const StepSwitcher({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final time = MediaQuery.disableAnimationsOf(context) ? const Duration(milliseconds: 1) : Pa.motion;
    return AnimatedSize(
      duration: time,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: AnimatedSwitcher(
        duration: time,
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        // The box follows the new step from the first frame. The old one is
        // out of the flow and fades where it stood, cut at the new height if
        // it was taller. One wrapper type with the step's key for both, so a
        // step keeps its state when it turns from current to previous (a
        // Positioned without edges lays its child out as an ordinary one).
        layoutBuilder: (current, previous) => Stack(
          alignment: Alignment.topCenter,
          children: [
            for (final old in previous) Positioned(key: old.key, top: 0, left: 0, right: 0, child: old),
            if (current != null) Positioned(key: current.key, child: current),
          ],
        ),
        // Only the step that comes in rises; the one that leaves just fades.
        transitionBuilder: (child, animation) => FadeTransition(
          opacity: animation,
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, inner) => Transform.translate(
              offset: Offset(0, animation.status == AnimationStatus.reverse ? 0 : 8 * (1 - animation.value)),
              child: inner,
            ),
            child: child,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Rounded graphite card used for every section.
class PaCard extends StatelessWidget {
  const PaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(18),
    this.color,
    this.borderColor,
    this.clip = false,
  });
  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Color? borderColor;

  /// Clip children to the rounded corners (tables whose rows have a fill).
  final bool clip;

  @override
  Widget build(BuildContext context) => AnimatedContainer(
    duration: Pa.motion,
    curve: Curves.easeOutCubic,
    clipBehavior: clip ? Clip.antiAlias : Clip.none,
    padding: padding,
    decoration: BoxDecoration(
      color: color ?? Pa.card,
      borderRadius: BorderRadius.circular(Pa.radiusCard),
      border: Border.all(color: borderColor ?? Pa.line),
    ),
    child: child,
  );
}

class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final title = Text(text, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600));
    final trailing = this.trailing;
    if (trailing == null) return Align(alignment: AlignmentDirectional.centerStart, child: title);
    // As tall as the button beside it, also where the button wraps under it:
    // the title keeps its distance from the card's edge (titleActionPadding).
    final line = ConstrainedBox(
      constraints: BoxConstraints(minHeight: touchTargets(context) ? 48 : 32),
      child: Column(mainAxisSize: MainAxisSize.min, mainAxisAlignment: MainAxisAlignment.center, children: [title]),
    );
    // Side by side while both fit; otherwise the trailing note goes under
    // the title instead of squeezing it into a column of syllables (a narrow
    // phone, a large font). A Wrap, not a LayoutBuilder: the home cards
    // measure their content's height.
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 2,
      children: [line, trailing],
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.title, this.subtitle, this.trailing});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final heading = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700, letterSpacing: -0.2)),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(subtitle!, style: TextStyle(color: Pa.text2, fontSize: 14)),
        ],
      ],
    );
    return LayoutBuilder(
      builder: (context, c) {
        if (trailing != null && layoutWidth(context, c.maxWidth) < 560) {
          // Phones: the action goes under the title instead of squeezing it.
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [heading, const SizedBox(height: 12), trailing!],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: heading),
            ?trailing,
          ],
        );
      },
    );
  }
}

/// Small rounded label, e.g. a route or an action.
class Pill extends StatelessWidget {
  const Pill(this.text, {super.key, required this.fg, required this.bg, this.maxLines = 1});
  final String text;
  final Color fg;
  final Color bg;

  /// More than one lets a long label (a rule's route) wrap instead of
  /// losing its end when the text is large.
  final int maxLines;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(maxLines > 1 ? 12 : 999)),
    child: Text(
      text,
      maxLines: maxLines,
      softWrap: maxLines > 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: fg, fontSize: 12.5, fontWeight: FontWeight.w600),
    ),
  );
}

class Dot extends StatelessWidget {
  const Dot(this.color, {super.key, this.size = 8});
  final Color color;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(color: color, shape: BoxShape.circle),
  );
}

/// Colours and label for a rule action.
({Color fg, Color bg, String label}) actionStyle(AppLocalizations l, RuleAction a) => switch (a) {
  RuleAction.direct => (fg: Pa.success, bg: Pa.successSurface, label: l.actionDirect),
  RuleAction.proxy => (fg: Pa.info, bg: Pa.infoSurface, label: l.actionProxy),
  RuleAction.block => (fg: Pa.critical, bg: Pa.criticalSurface, label: l.actionBlock),
};

/// The name a group goes by: its flag, when it is a country's (not on
/// Windows, which cannot draw flags: see [CountryTag]), and label. With [l]
/// a country's name the core gave in English is in the app's language.
String groupName(RouteGroup g, [AppLocalizations? l]) {
  final label = l == null ? g.label : groupLabel(g, l.localeName);
  final flag = showFlagEmoji ? countryFlag(g.country) : '';
  return flag.isEmpty ? label : '$flag $label';
}

/// Picks the route some traffic takes: '' is the VPN's own route (whichever
/// one it is on). With [onGroup] a group of routes can be picked instead
/// ([group] is the one picked): the traffic then has a failover of its own
/// over the group's routes. The menu marks the current choice; a route or
/// group that no longer exists is said in a warning colour rather than
/// passed off as the VPN's own route.
class RoutePicker extends StatelessWidget {
  const RoutePicker({
    super.key,
    required this.routes,
    required this.value,
    required this.onChanged,
    this.groups = const [],
    this.group = '',
    this.onGroup,
  });
  final List<RouteInfo> routes;
  final String value;
  final ValueChanged<String>? onChanged;
  final List<RouteGroup> groups;
  final String group;
  final ValueChanged<String>? onGroup;

  /// A group's menu value; a route id never starts with a NUL.
  static const _groupMark = '\u0000';

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final shownGroups = onGroup == null ? const <RouteGroup>[] : groups;
    final currentGroup = shownGroups.where((g) => g.id == group).firstOrNull;
    final current = currentGroup != null ? null : routes.where((r) => r.id == value).firstOrNull;
    final name = currentGroup != null ? l.groupPickItem(groupName(currentGroup, l)) : current?.label;
    // A route or group was given, and it is gone (a subscription dropped
    // the route, the group was deleted): the traffic takes the VPN's route.
    final gone = name == null && (value.isNotEmpty || (group.isNotEmpty && onGroup != null));
    final chosen = currentGroup != null ? '$_groupMark${currentGroup.id}' : (current?.id ?? (gone ? null : ''));
    Widget item(String text, String v) => Row(
      children: [
        SizedBox(
          width: 26,
          child: v == chosen ? Icon(Icons.check_rounded, size: 18, color: Pa.accent) : null,
        ),
        Flexible(child: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis)),
      ],
    );
    return PopupMenuButton<String>(
      tooltip: l.ruleRouteLabel,
      color: Pa.popover,
      enabled: onChanged != null,
      initialValue: chosen,
      onSelected: (v) {
        if (v.startsWith(_groupMark)) {
          onGroup?.call(v.substring(1));
        } else {
          onChanged?.call(v);
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: '', child: item(l.ruleRouteAuto, '')),
        if (shownGroups.isNotEmpty) ...[
          const PopupMenuDivider(),
          for (final g in shownGroups)
            PopupMenuItem(
              value: '$_groupMark${g.id}',
              child: item(l.groupPickItem(groupName(g, l)), '$_groupMark${g.id}'),
            ),
          const PopupMenuDivider(),
        ],
        for (final r in routes) PopupMenuItem(value: r.id, child: item(r.label, r.id)),
      ],
      child: Container(
        padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 6, 6),
        decoration: BoxDecoration(
          color: Pa.well,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: Pa.lineStrong),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                name ?? (gone ? l.ruleRouteGone : l.ruleRouteAuto),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: gone
                      ? Pa.warning
                      : name == null
                      ? Pa.text2
                      : Pa.info,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 2),
            Icon(Icons.expand_more_rounded, size: 18, color: Pa.muted),
          ],
        ),
      ),
    );
  }
}

/// Human-readable size in the current locale.
String formatBytes(AppLocalizations l, int bytes) {
  final locale = l.localeName;
  String n(double v, int digits) => NumberFormat.decimalPatternDigits(locale: locale, decimalDigits: digits).format(v);
  if (bytes < 1024) return l.unitB(n(bytes.toDouble(), 0));
  if (bytes < 1024 * 1024) return l.unitKB(n(bytes / 1024, 0));
  if (bytes < 1024 * 1024 * 1024) return l.unitMB(n(bytes / (1024 * 1024), bytes < 10 * 1024 * 1024 ? 1 : 0));
  return l.unitGB(n(bytes / (1024 * 1024 * 1024), 1));
}

/// A time of day in the current locale, in the digits [formatBytes] uses
/// (intl's numbers are Latin; its Arabic dates would be Arabic-Indic), so
/// one row of the log never mixes two digit systems.
String formatTime(BuildContext context, DateTime t) =>
    (DateFormat.Hm(Localizations.localeOf(context).toLanguageTag())..useNativeDigits = false).format(t);

/// When something was done: the time today, the date with it on another day.
String formatWhen(BuildContext context, DateTime t) {
  final at = t.toLocal(), now = DateTime.now();
  final time = formatTime(context, at);
  if (at.year == now.year && at.month == now.month && at.day == now.day) return time;
  return '${formatDay(context, at)}, $time';
}

/// A day in the current locale, in the digits of [formatTime].
String formatDay(BuildContext context, DateTime t, {bool year = false}) {
  final tag = Localizations.localeOf(context).toLanguageTag();
  return ((year ? DateFormat.yMMMd(tag) : DateFormat.MMMd(tag))..useNativeDigits = false).format(t);
}

/// What the big status shows for the current connection state.
class StateLook {
  const StateLook(
    this.title,
    this.subtitle,
    this.accent,
    this.glow, {
    this.pulsing = false,
    this.icon = Icons.power_settings_new_rounded,
  });
  final String title;
  final String subtitle;
  final Color accent;
  final Color glow;
  final bool pulsing;

  /// The mark in the connect button while the VPN is on or wanted: the
  /// shield with a check only where traffic is protected.
  final IconData icon;
}

/// [coreDown]: the service does not answer, so whatever [st] says is old
/// news; the look is neutral instead of a state that may no longer hold.
StateLook describeState(
  AppLocalizations l,
  CoreStatus? st,
  DateTime now, {
  bool connectPending = false,
  bool coreDown = false,
}) {
  if (coreDown) {
    return StateLook(l.stateUnknown, l.stateUnknownSub, Pa.off, Colors.transparent);
  }
  if (st != null && st.trustedPause && !connectPending) {
    // Paused by the trusted Wi-Fi: say why, that it comes back, and what
    // the button does meanwhile.
    return StateLook(
      l.stateTrustedPaused,
      l.stateTrustedSub(st.trustedNetwork),
      Pa.off,
      Colors.transparent,
      icon: Icons.pause_circle_outline_rounded,
    );
  }
  if (st != null && st.connected && st.routeTakenBy.isNotEmpty) {
    // Another adapter, most likely another VPN, took the route: the tunnel
    // and its checks work, but the device's traffic does not go into it.
    return StateLook(
      l.stateRouteTaken,
      l.stateRouteTakenSub(st.routeTakenBy),
      Pa.critical,
      Pa.critical.withValues(alpha: 0.14),
      icon: Icons.alt_route_rounded,
    );
  }
  if (st != null && st.allDirect) {
    // The VPN runs, but everything goes direct: not protected.
    return StateLook(
      l.stateDirect,
      l.stateDirectSub,
      Pa.warning,
      Pa.warning.withValues(alpha: 0.14),
      icon: Icons.public_rounded,
    );
  }
  if (st != null && !st.connected && (connectPending || (st.wanted && st.starting))) {
    // The adapter is coming up right now (or the press that asks for it has
    // just been made): not a failure, nothing to count down to.
    return StateLook(
      l.stateStarting,
      l.stateStartingNow,
      Pa.info,
      Pa.info.withValues(alpha: 0.12),
      pulsing: true,
      icon: Icons.sync_rounded,
    );
  }
  if (st != null && !st.connected && st.adapterStuck) {
    // It retries, but only a restart of the computer is likely to help: no
    // countdown to a retry that fails like the last one.
    final color = st.blocking ? Pa.critical : Pa.warning;
    return StateLook(
      st.blocking ? l.stateBlocking : l.stateStuck,
      l.stateStuckSub,
      color,
      color.withValues(alpha: 0.14),
      icon: st.blocking ? Icons.lock_rounded : Icons.restart_alt_rounded,
    );
  }
  if (st != null && !st.connected && st.wanted && st.blocking) {
    // The kill switch holds the internet closed: nothing calm about it.
    // With nothing to retry through (the relay revoked this device) it
    // stays so until the user turns the VPN off, and nothing runs.
    final held = !st.canConnect;
    final wait = st.nextRetryAt == null ? 0 : st.nextRetryAt!.difference(now).inSeconds.clamp(0, 3600);
    return StateLook(
      held ? l.stateHeld : l.stateBlocking,
      held ? l.stateHeldSub : l.stateBlockingSub(wait),
      Pa.critical,
      Pa.critical.withValues(alpha: 0.14),
      pulsing: !held,
      icon: Icons.lock_rounded,
    );
  }
  if (st != null && !st.connected && st.wanted) {
    // The start failed; the core retries on its own until it works.
    final wait = st.nextRetryAt == null ? 0 : st.nextRetryAt!.difference(now).inSeconds.clamp(0, 3600);
    return StateLook(
      l.stateRetrying,
      st.meshOnly ? l.stateRetryingMeshSub(wait) : l.stateRetryingSub(wait),
      Pa.info,
      Pa.info.withValues(alpha: 0.12),
      pulsing: true,
      icon: Icons.sync_rounded,
    );
  }
  if (st != null && !st.connected && !st.canConnect) {
    // Nothing to connect through yet. Someone who chose only a private
    // network has what they asked for: say that it runs, not "off".
    if (st.meshOnly) {
      return StateLook(l.stateMeshOnly, l.stateMeshOnlySub, Pa.mesh, Pa.mesh.withValues(alpha: 0.12));
    }
    return StateLook(l.stateOff, l.noRoutesHint, Pa.off, Colors.transparent);
  }
  if (st == null || !st.connected) {
    // VPN off, private network on: say that RDP still works.
    return StateLook(l.stateOff, st?.meshOnly == true ? l.stateOffMeshSub : l.stateOffSub, Pa.off, Colors.transparent);
  }
  final f = st.failover;
  final active = st.labelFor(f.active);
  const shield = Icons.verified_user_rounded;
  if (f.pinnedDown) {
    // The core keeps to a pinned route also when it is down: nothing is
    // protected and nothing opens, whatever the mode says.
    return StateLook(
      l.statePinnedDown,
      l.statePinnedDownSub(active),
      Pa.critical,
      Pa.critical.withValues(alpha: 0.14),
      icon: Icons.link_off_rounded,
    );
  }
  if (st.dnsFailing && f.mode != Mode.reconnecting && f.mode != Mode.starting && f.mode != Mode.off) {
    // The route answers its checks, yet no site opens: say so instead of
    // "protected" (the core's DNS check, Status.DNSError).
    return StateLook(
      l.stateNoDns,
      l.stateNoDnsSub(active),
      Pa.critical,
      Pa.critical.withValues(alpha: 0.14),
      icon: Icons.dns_rounded,
    );
  }
  switch (f.mode) {
    case Mode.primary:
      return StateLook(
        l.stateProtected,
        l.statePrimarySub(active),
        Pa.success,
        Pa.success.withValues(alpha: 0.14),
        icon: shield,
      );
    case Mode.reserve:
      final minutes = f.reserveSince == null ? 0 : now.difference(f.reserveSince!).inMinutes;
      return StateLook(
        l.stateReserve,
        l.stateReserveSub(active, minutes),
        Pa.warning,
        Pa.warning.withValues(alpha: 0.14),
        icon: shield,
      );
    case Mode.pinned:
      return StateLook(
        l.statePinned,
        l.statePinnedSub(active),
        Pa.success,
        Pa.success.withValues(alpha: 0.12),
        icon: shield,
      );
    case Mode.reconnecting:
      final wait = f.nextAttemptAt == null ? 0 : f.nextAttemptAt!.difference(now).inSeconds.clamp(0, 3600);
      return StateLook(
        l.stateReconnecting,
        st.failOpen ? l.stateFailOpenSub(wait) : l.stateReconnectingSub(f.attempt, wait),
        Pa.info,
        Pa.info.withValues(alpha: 0.12),
        pulsing: true,
        icon: Icons.sync_rounded,
      );
    case Mode.starting:
    case Mode.off:
      return StateLook(
        l.stateStarting,
        l.stateStartingSub,
        Pa.info,
        Pa.info.withValues(alpha: 0.12),
        pulsing: true,
        icon: Icons.sync_rounded,
      );
  }
}

/// Where a traffic record went, as shown in the activity log.
({String label, Color fg, Color bg}) pathStyle(AppLocalizations l, CoreStatus? st, String path) => switch (path) {
  'direct' => (label: l.pathDirect, fg: Pa.success, bg: Pa.successSurface),
  'mesh' => (label: l.pathMesh, fg: Pa.mesh, bg: Pa.meshSurface),
  _ => (label: l.pathVpn(st?.labelFor(path) ?? path), fg: Pa.info, bg: Pa.infoSurface),
};

/// A coloured notice with one action: side by side when there is room, the
/// action under the text otherwise.
class NoticeRow extends StatelessWidget {
  const NoticeRow({super.key, required this.icon, required this.color, required this.text, required this.action});
  final IconData icon;
  final Color color;
  final String text;
  final Widget action;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, c) {
      final body = Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 12),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(text, style: TextStyle(color: Pa.text2, fontSize: 14)),
            ),
          ),
        ],
      );
      // A large font: the action takes its own full-width line, so a long
      // label stays on one line inside its button.
      final large = textScaleOf(context) > 1.2;
      if (!large && layoutWidth(context, c.maxWidth) >= 620) {
        return Row(
          children: [
            Expanded(child: body),
            const SizedBox(width: 16),
            action,
          ],
        );
      }
      return Column(
        crossAxisAlignment: large ? CrossAxisAlignment.stretch : CrossAxisAlignment.end,
        children: [body, const SizedBox(height: 10), action],
      );
    },
  );
}

/// Banner shown when the UI cannot reach the core, with "Report a problem"
/// (ProAnima Brand, `fb-entry`): the feedback form talks to the Hub itself,
/// so it works with the core down.
class CoreUnavailable extends StatelessWidget {
  const CoreUnavailable({super.key, this.onReport, this.notAnswering = false});

  /// Opens the feedback form; null shows no button.
  final VoidCallback? onReport;

  /// The service runs but does not answer (AppState.coreNotAnswering),
  /// rather than not running at all.
  final bool notAnswering;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return PaCard(
      color: Pa.criticalSurface,
      borderColor: Pa.critical.withValues(alpha: 0.4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.power_off_rounded, color: Pa.critical),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  notAnswering ? l.coreNotAnsweringTitle : l.coreNotRunningTitle,
                  style: TextStyle(fontWeight: FontWeight.w700, color: Pa.critical),
                ),
                const SizedBox(height: 4),
                Text(notAnswering ? l.coreNotAnsweringBody : l.coreNotRunningBody, style: TextStyle(color: Pa.text2)),
                if (onReport != null) ...[
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const Key('core-report'),
                    onPressed: onReport,
                    icon: const Icon(Icons.feedback_outlined, size: 18),
                    label: Text(l.reportProblem),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A message at the bottom of the screen. The one there goes first: a queue
/// would show this one long after the press it answers. It leaves by itself
/// also with an [action] (by default such a bar stays for good).
void showNote(ScaffoldMessengerState messenger, String text, {SnackBarAction? action, bool failed = false}) => messenger
  ..removeCurrentSnackBar()
  ..showSnackBar(
    SnackBar(
      key: failed ? const Key('action-failed') : null,
      content: Text(text),
      action: action,
      persist: false,
      showCloseIcon: failed,
      duration: Duration(seconds: failed || action != null ? 8 : 4),
    ),
  );

/// Does [action] on [state], after those asked for before it, and returns
/// why it failed, or null. [action] reads what it changes from [state]
/// itself: the action before it may have changed that.
Future<String?> attempt(AppLocalizations l, AppState state, Future<void> Function() action) => state.queued(() async {
  // An action that finds nothing to do leaves no error of the one before.
  state.actionError = null;
  await action();
  return state.actionError == null ? null : errorText(l, state.errorCode, state.actionError);
});

/// [attempt] that says at the bottom of the screen why it failed: for
/// controls with no place of their own for an error, which would otherwise
/// just jump back. True when it was done.
Future<bool> reported(BuildContext context, AppState state, Future<void> Function() action) async {
  final messenger = ScaffoldMessenger.of(context);
  final error = await attempt(AppLocalizations.of(context), state, action);
  if (error != null) showNote(messenger, error, failed: true);
  return error == null;
}

/// A field's text that outlives its page: another section opened and closed
/// again brings back what was typed (kept in memory only, [AppState.drafts]).
/// The draft is the truth: changed or dropped by whoever finished the work
/// ([done], [AppState.setDraft]), it changes the field that shows it now.
class DraftController extends TextEditingController {
  DraftController(this._state, this._field, {String Function() initial = _empty})
    : _initial = initial,
      super(text: _state.drafts[_field] ?? initial()) {
    addListener(_keep);
    _state.addListener(_follow);
  }

  final AppState _state;
  final String _field;

  /// What the field shows with nothing typed.
  final String Function() _initial;

  static String _empty() => '';

  void _keep() {
    if (text == _initial()) {
      _state.drafts.remove(_field);
    } else {
      _state.drafts[_field] = text;
    }
  }

  void _follow() {
    final now = _state.drafts[_field] ?? _initial();
    if (text != now) text = now;
  }

  /// [sent] has been done: it is no draft any more, whether its page is
  /// still there or not. What was typed since stays.
  void done(String sent) {
    if (_state.drafts[_field] == sent) _state.setDraft(_field, null);
  }

  @override
  void dispose() {
    _state.removeListener(_follow);
    super.dispose();
  }
}

/// A button's label while its work runs: a small ring before the words, so
/// a wait of a minute does not look like a button that did nothing.
class BusyLabel extends StatelessWidget {
  const BusyLabel(this.text, {super.key, required this.busy});
  final String text;
  final bool busy;

  @override
  Widget build(BuildContext context) => busy
      ? Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: DefaultTextStyle.of(context).style.color),
            ),
            const SizedBox(width: 10),
            Flexible(child: Text(text)),
          ],
        )
      : Text(text);
}

/// Said under the buttons while a device is being added to a network.
class WaitingNote extends StatelessWidget {
  const WaitingNote({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Semantics(
      liveRegion: true,
      child: Text(AppLocalizations.of(context).enrollWaiting, style: TextStyle(color: Pa.muted, fontSize: 13)),
    ),
  );
}

/// The core's own words for a failed download ([raw], English) as the words
/// that complete "Could not update: …": no connection, or the server's
/// answer. What is neither stays as it is.
String plainReason(AppLocalizations l, String raw) {
  final code = RegExp(r'answered (?:HTTP )?(\d{3})').firstMatch(raw)?.group(1);
  if (code != null) return l.reasonServerCode(code);
  final low = raw.toLowerCase();
  const network = ['unreachable', 'dial tcp', 'no such host', 'timeout', 'deadline exceeded', 'connection re', 'eof'];
  return network.any(low.contains) ? l.reasonNoConnection : raw;
}

/// Human text for a failed core action, from its stable error code.
String errorText(AppLocalizations l, String code, String? message) => switch (code) {
  'invalid_code' => l.errInvalidCode,
  'server_required' => l.enrollServerRequired,
  'code_required' => l.enrollKeyRequired,
  'invalid_server' => l.errInvalidServer,
  'invalid_via' => l.errInvalidLink,
  'rate_limited' => l.errRateLimited,
  'inactive' => l.errInactive,
  'device_limit' => l.errDeviceLimit,
  'panel_unavailable' => l.errPanelUnavailable,
  'revoked' => l.errRevoked,
  'needs_admin' => l.errNeedsAdmin,
  // The Windows service: what only an administrator of the computer may do,
  // asked by a user who is not one (core/api).
  'admin_required' => l.errAdminRequired,
  'vpn_permission' => Platform.isAndroid ? l.errVpnPermission : l.errVpnPermissionApple,
  'vpn_not_signed' => l.errVpnNotSigned,
  'no_routes' => l.errNoRoutes,
  'install_permission' => l.errInstallPermission,
  'routes_unrecognized' => l.errRoutesUnrecognized,
  'route_invalid' => l.errRouteInvalid(message ?? ''),
  'routes_limit' => l.errRoutesLimit,
  'last_route' => l.errLastRoute,
  'busy' => l.errBusy,
  'server_mode_required' => l.errServerModeRequired,
  'server_key_spent' => l.errServerKeySpent,
  'mesh_rules_external' => l.errMeshRulesExternal,
  'server_name_shared' => l.errServerNameShared,
  'server_mode' => l.errServerMode,
  'machine_copied' => l.errMachineCopied,
  // What the app itself could not do: reach the service (core_client.dart).
  _ => switch (message ?? '') {
    'core-not-running' => l.coreNotRunningTitle,
    'core-timeout' => l.errCoreTimeout,
    final m when m.startsWith('core-connection') || m.startsWith('core-bad-answer') => l.errCoreLost,
    final m => l.errGeneric(m),
  },
};

/// Asks before forgetting the relay (its routes and network go; own
/// routes stay), then does it.
Future<void> confirmLeaveRelay(BuildContext context, AppState state) async {
  final l = AppLocalizations.of(context);
  final ok = await showPaDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: Pa.card,
      title: Text(l.leaveRelayTitle),
      scrollable: true,
      content: Text(l.leaveRelayBody),
      // The safe answer has the focus; the one that takes the relay away is
      // in the critical colour, not the accent.
      actions: [
        TextButton(
          key: const Key('leave-relay-cancel'),
          autofocus: true,
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l.cancel),
        ),
        FilledButton(
          key: const Key('leave-relay-confirm'),
          style: FilledButton.styleFrom(backgroundColor: Pa.critical),
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(l.leaveRelay),
        ),
      ],
    ),
  );
  if (ok == true && context.mounted) await reported(context, state, state.leaveRelay);
}
