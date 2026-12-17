import 'package:material_ui/material_ui.dart';

import 'proanima_tokens.dart';

/// Nearspan's colours, shape and motion. Every colour comes from ProAnima
/// Brand (proanima_tokens.dart, copied from the brand's dist/flutter):
/// nothing here is chosen by the app. test/theme_test.dart checks each value
/// against the brand file and the contrast of text on its surfaces.
///
/// Palettes: the five the brand's palette catalogue offers Nearspan, Graphite
/// (the default; "Frost" in its light mode), ProAnima, Obsidian ("Parchment"
/// in the light), Lavender and Amber, each dark and light (`ProAnimaPalette`).
/// The person picks the mode (as the system, dark, light) and the palette in
/// Settings, Appearance; [Pa.use] switches every colour below at once.
/// Accent: the product's own, `ProAnimaProduct.nearspan` (#43D9FF dark,
/// #117991 light). It fills the main button, marks the selection, the active
/// page and the focus; the rest stays neutral. Lavender and Amber carry an
/// accent of their own, which takes the product's place in those roles; the
/// app icon and the mark keep the product's colour, and the state colours
/// below are the same in every palette, as the brand asks.
///
/// Each meaning the app gives a colour, and the brand colour it takes:
///
/// | Meaning in the app                       | Pa         | Brand                      |
/// |------------------------------------------|------------|----------------------------|
/// | protected, direct, online, done          | `success`  | pa-success #8BFFCA         |
/// | through the VPN, checking, connecting    | `info`     | pa-info #43D9FF            |
/// | reserve route, warning                   | `warning`  | pa-warning #FFBD54         |
/// | error, blocked                           | `critical` | pa-critical #FF6478        |
/// | between devices (the private network)    | `mesh`     | pa-data-3 #A193FC          |
/// | off, disabled                            | `off`      | pa-dim of the palette      |
/// | main button, selection, focus, the tour  | `accent`   | pa-accent-nearspan #43D9FF |
///
/// The brand has four state colours; the fifth meaning, traffic between
/// devices, is a category next to "VPN" and "direct" in the statistics and
/// the activity log, so it takes a colour of the brand's data palette, which
/// is meant for categories with a label. "Through the VPN" and "connecting"
/// share pa-info, which the brand sets to the Infra cyan: the same as the
/// accent, so a connecting button pulses in the product's own colour, as the
/// brand's "working" state of the core does.
///
/// The light mode takes the light values of the same brand colours: pa-info
/// and the accent #117991, the state colours of `ProAnimaLight`. The data
/// palette's light violet (#897AE1) is for marks, not text (3.2:1 on the
/// light canvas), so "between devices" takes the brand's text pair of that
/// hue, #6F5FC2 (the light accent of the violet products, 5:1).
///
/// The tinted surfaces under a coloured label or card are the state colour
/// over [card]: 14 % (borders 35 %) in the dark, 7 % (borders 28 %) in the
/// light, where a stronger tint would take the label under 4.5:1 (on the
/// warm card of Parchment the cyan and green labels drop below it at 8 %).
/// They are worked out when the palette is chosen.
/// Colour is always paired with an icon and text, never alone.
abstract final class Pa {
  /// The palettes the brand offers Nearspan, in the order Settings lists
  /// them; the first is the default.
  static const palettes = ['graphite', 'proanima', 'obsidian', 'lavender', 'amber'];

  static PaScheme _s = PaScheme.of('graphite', dark: true);

  /// The scheme in use.
  static PaScheme get scheme => _s;

  /// Switches every colour to [palette] in its dark or light mode. The app
  /// rebuilds itself after this (main.dart).
  static void use(String palette, {required bool dark}) => _s = PaScheme.of(palette, dark: dark);

  static bool get dark => _s.dark;

  // Neutrals of the palette.
  static Color get bg => _s.bg; // canvas
  static Color get sidebar => _s.sidebar; // surface-1
  static Color get card => _s.card; // surface-2
  static Color get well => _s.well; // canvas: fields and wells inside a card
  static Color get popover => _s.popover; // surface-3: menus, toasts, tooltips
  static Color get raised => _s.raised; // surface-3: badges, hover
  static Color get selected => _s.selected; // surface-4: the selected item
  static Color get line => _s.line;
  static Color get lineStrong => _s.lineStrong; // fields, outlined buttons
  static Color get lineSelected => _s.lineStrong;
  static Color get trackOff => _s.lineStrong; // a switch that is off, steps not reached
  static Color get text => _s.text; // ink
  // The brand has one secondary level for body text (pa-muted); pa-dim is only
  // for text of 18 px and more and for what is switched off.
  static Color get text2 => _s.text2; // muted
  static Color get muted => _s.text2;
  static Color get off => _s.off; // dim

  // The product's accent and the text on it.
  static Color get accent => _s.accent;
  static Color get onAccent => _s.onAccent;
  static Color get accentSurface => _s.accentSurface;
  static Color get accentBorder => _s.accentBorder;

  // States: the same in every brand palette, per mode.
  static Color get success => _s.success;
  static Color get successSurface => _s.successSurface;
  static Color get successBorder => _s.successBorder;
  static Color get info => _s.info;
  static Color get infoSurface => _s.infoSurface;
  static Color get infoBorder => _s.infoBorder;
  static Color get warning => _s.warning;
  static Color get warningSurface => _s.warningSurface;
  static Color get critical => _s.critical;
  static Color get criticalSurface => _s.criticalSurface;

  // Between devices: the brand's data palette, series[2].
  static Color get mesh => _s.mesh;
  static Color get meshSurface => _s.meshSurface;

  // Shape and rhythm.
  static const radiusCard = 18.0;
  static const radiusControl = 12.0;
  static const gap = 14.0;

  /// One duration and curve for state changes, so the app moves as one.
  static const motion = Duration(milliseconds: 220);

  /// Space between a page header and its first card.
  static const headerGap = 16.0;

  // The introduction tour (ui/tour.dart): the window dims, the light glides
  // from one target to the next, and its ring breathes at the pace of the
  // connect button.
  static Color get scrim => _s.scrim;
  static const tourMove = ProAnimaMotion.slow;
  static const tourPulse = Duration(milliseconds: 1600);
  static const easeMove = ProAnimaMotion.easeMove;
}

/// The colours of one palette in one mode, as [Pa] hands them out.
class PaScheme {
  PaScheme._(this.palette, ProAnimaPalette p)
    : dark = p.dark,
      bg = p.canvas,
      sidebar = p.surface1,
      card = p.surface2,
      well = p.canvas,
      popover = p.surface3,
      raised = p.dark ? p.surface3 : p.surface4,
      selected = p.surface4,
      line = p.line,
      lineStrong = p.lineStrong,
      text = p.ink,
      text2 = p.muted,
      off = p.dim,
      accent = p.accent ?? (p.dark ? ProAnimaProduct.nearspan.accentDark : ProAnimaProduct.nearspan.accentLight),
      onAccent = p.onAccent,
      success = p.dark ? ProAnimaDark.success : ProAnimaLight.success,
      info = p.dark ? ProAnimaDark.info : ProAnimaLight.info,
      warning = p.dark ? ProAnimaDark.warning : ProAnimaLight.warning,
      critical = p.dark ? ProAnimaDark.critical : ProAnimaLight.critical,
      mesh = p.dark ? ProAnimaData.series[2] : ProAnimaProduct.kodeksNexus.accentLight,
      // The tour dims the window: the canvas at 74 % in the dark, the ink at
      // 45 % in the light, so the lit target stands out in both.
      scrim = p.dark ? p.canvas.withValues(alpha: 0.74) : p.ink.withValues(alpha: 0.45);

  /// [palette] (an id of [Pa.palettes]) in its dark or light mode; an unknown
  /// id is the default palette.
  factory PaScheme.of(String palette, {required bool dark}) {
    final id = Pa.palettes.contains(palette) ? palette : Pa.palettes.first;
    final p = ProAnimaPalette.all.firstWhere((p) => p.id == id && p.dark == dark);
    return PaScheme._(id, p);
  }

  final String palette;
  final bool dark;
  final Color bg, sidebar, card, well, popover, raised, selected, line, lineStrong, text, text2, off;
  final Color accent, onAccent, success, info, warning, critical, mesh, scrim;

  /// How strongly a state colour tints the card under it, and its border.
  double get surfaceAlpha => dark ? 0.14 : 0.07;
  double get borderAlpha => dark ? 0.35 : 0.28;

  Color _tint(Color c, double a) => Color.alphaBlend(c.withValues(alpha: a), card);
  late final Color accentSurface = _tint(accent, surfaceAlpha);
  late final Color accentBorder = _tint(accent, borderAlpha);
  late final Color successSurface = _tint(success, surfaceAlpha);
  late final Color successBorder = _tint(success, borderAlpha);
  late final Color infoSurface = _tint(info, surfaceAlpha);
  late final Color infoBorder = _tint(info, borderAlpha);
  late final Color warningSurface = _tint(warning, surfaceAlpha);
  late final Color criticalSurface = _tint(critical, surfaceAlpha);
  late final Color meshSurface = _tint(mesh, surfaceAlpha);
}
