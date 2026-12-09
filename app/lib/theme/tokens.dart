import 'package:material_ui/material_ui.dart';

import 'proanima_tokens.dart';

/// Nearspan's colours, shape and motion. Every colour comes from ProAnima
/// Brand (proanima_tokens.dart, copied from the brand's dist/flutter):
/// nothing here is chosen by the app. test/theme_test.dart checks each value
/// against the brand file and the contrast of text on its surfaces.
///
/// Palette: Graphite in its dark mode (`ProAnimaPalette.graphiteDark`), the
/// product's default in the brand's palette catalogue; Nearspan has no light
/// mode yet. Accent: the product's own, `ProAnimaProduct.nearspan` (#43D9FF).
/// It fills the main button, marks the selection, the active page and the
/// focus; the rest of the interface stays neutral.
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
/// | off, disabled                            | `off`      | pa-dim (Graphite) #74747F  |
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
/// The tinted surfaces under a coloured label or card are the state colour at
/// 14 % (borders 35 %) over [card], worked out ahead so they stay constants.
/// Colour is always paired with an icon and text, never alone.
abstract final class Pa {
  // Neutrals: the Graphite palette, dark mode.
  static const bg = Color(0xFF121214); // canvas
  static const sidebar = Color(0xFF17171A); // surface-1
  static const card = Color(0xFF1B1B1E); // surface-2
  static const well = Color(0xFF121214); // canvas: fields and wells inside a card
  static const popover = Color(0xFF222226); // surface-3: menus, toasts, tooltips
  static const raised = Color(0xFF222226); // surface-3: badges, hover
  static const selected = Color(0xFF2A2A2F); // surface-4: the selected item
  static const line = Color.fromRGBO(255, 255, 255, 0.12); // line
  static const lineStrong = Color.fromRGBO(255, 255, 255, 0.28); // line-strong: fields, outlined buttons
  static const lineSelected = lineStrong;
  static const trackOff = lineStrong; // a switch that is off, steps not reached
  static const text = Color(0xFFECECEF); // ink
  // The brand has one secondary level for body text (pa-muted); pa-dim is only
  // for text of 18 px and more and for what is switched off.
  static const text2 = Color(0xFFA3A3AD); // muted
  static const muted = text2;
  static const off = Color(0xFF74747F); // dim

  // The product's accent and the text on it.
  static const accent = Color(0xFF43D9FF); // ProAnimaProduct.nearspan.accentDark
  static const onAccent = Color(0xFF121214); // Graphite on-accent
  static const accentSurface = Color(0xFF21363E);
  static const accentBorder = Color(0xFF295E6D);

  // States: the same in every brand palette.
  static const success = ProAnimaDark.success;
  static const successSurface = Color(0xFF2B3B36);
  static const successBorder = Color(0xFF426B5A);
  static const info = ProAnimaDark.info;
  static const infoSurface = Color(0xFF21363E);
  static const infoBorder = Color(0xFF295E6D);
  static const warning = ProAnimaDark.warning;
  static const warningSurface = Color(0xFF3B3226);
  static const critical = ProAnimaDark.critical;
  static const criticalSurface = Color(0xFF3B252B);

  // Between devices: the brand's data palette, ProAnimaData.series[2].
  static const mesh = Color(0xFFA193FC);
  static const meshSurface = Color(0xFF2E2C3D);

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
  static const scrim = Color(0xBD121214); // canvas at 74 %
  static const tourMove = ProAnimaMotion.slow;
  static const tourPulse = Duration(milliseconds: 1600);
  static const easeMove = ProAnimaMotion.easeMove;
}
