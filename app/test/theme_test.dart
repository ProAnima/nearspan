// Every colour of the app comes from ProAnima Brand (lib/theme/tokens.dart):
// these tests hold Pa to the brand file and keep text readable on the
// surfaces it is drawn on.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/theme/proanima_tokens.dart';
import 'package:nearspan/theme/tokens.dart';

const _graphite = ProAnimaPalette.graphiteDark;

/// WCAG contrast ratio of [fg] drawn over [bg].
double contrast(Color fg, Color bg) {
  final a = Color.alphaBlend(fg, bg).computeLuminance();
  final b = bg.computeLuminance();
  return (a > b ? a + 0.05 : b + 0.05) / (a > b ? b + 0.05 : a + 0.05);
}

void main() {
  test('the neutrals are the dark Graphite palette', () {
    expect(_graphite.dark, isTrue);
    expect(Pa.bg, _graphite.canvas);
    expect(Pa.sidebar, _graphite.surface1);
    expect(Pa.card, _graphite.surface2);
    expect(Pa.well, _graphite.canvas);
    expect(Pa.popover, _graphite.surface3);
    expect(Pa.raised, _graphite.surface3);
    expect(Pa.selected, _graphite.surface4);
    expect(Pa.line, _graphite.line);
    expect(Pa.lineStrong, _graphite.lineStrong);
    expect(Pa.lineSelected, _graphite.lineStrong);
    expect(Pa.trackOff, _graphite.lineStrong);
    expect(Pa.text, _graphite.ink);
    expect(Pa.text2, _graphite.muted);
    expect(Pa.muted, _graphite.muted);
    expect(Pa.off, _graphite.dim);
    expect(Pa.scrim.withValues(alpha: 1), _graphite.canvas);
  });

  test('the accent is Nearspan\'s own', () {
    expect(_graphite.accent, isNull, reason: 'Graphite takes the product accent');
    expect(Pa.accent, ProAnimaProduct.nearspan.accentDark);
    expect(Pa.onAccent, _graphite.onAccent);
  });

  test('the states are the brand\'s, the private network a data colour', () {
    expect(Pa.success, ProAnimaDark.success);
    expect(Pa.info, ProAnimaDark.info);
    expect(Pa.warning, ProAnimaDark.warning);
    expect(Pa.critical, ProAnimaDark.critical);
    expect(Pa.mesh, ProAnimaData.series[2]);
  });

  test('tinted surfaces are their colour over a card', () {
    final tints = {
      'accentSurface': (Pa.accentSurface, Pa.accent, 0.14),
      'accentBorder': (Pa.accentBorder, Pa.accent, 0.35),
      'successSurface': (Pa.successSurface, Pa.success, 0.14),
      'successBorder': (Pa.successBorder, Pa.success, 0.35),
      'infoSurface': (Pa.infoSurface, Pa.info, 0.14),
      'infoBorder': (Pa.infoBorder, Pa.info, 0.35),
      'warningSurface': (Pa.warningSurface, Pa.warning, 0.14),
      'criticalSurface': (Pa.criticalSurface, Pa.critical, 0.14),
      'meshSurface': (Pa.meshSurface, Pa.mesh, 0.14),
    };
    for (final MapEntry(key: name, value: (tint, colour, alpha)) in tints.entries) {
      final blended = Color.alphaBlend(colour.withValues(alpha: alpha), Pa.card);
      expect(tint.toARGB32(), blended.toARGB32(), reason: name);
    }
  });

  test('text stays readable on its surfaces (WCAG AA)', () {
    const surfaces = {
      'bg': Pa.bg,
      'sidebar': Pa.sidebar,
      'card': Pa.card,
      'popover': Pa.popover,
      'selected': Pa.selected,
    };
    const body = {
      'text': Pa.text,
      'text2': Pa.text2,
      'accent': Pa.accent,
      'success': Pa.success,
      'info': Pa.info,
      'warning': Pa.warning,
      'critical': Pa.critical,
      'mesh': Pa.mesh,
    };
    for (final s in surfaces.entries) {
      for (final t in body.entries) {
        expect(contrast(t.value, s.value), greaterThanOrEqualTo(4.5), reason: '${t.key} on ${s.key}');
      }
    }
    // A coloured label on its own tint.
    final labels = {
      'accent': (Pa.accent, Pa.accentSurface),
      'success': (Pa.success, Pa.successSurface),
      'info': (Pa.info, Pa.infoSurface),
      'warning': (Pa.warning, Pa.warningSurface),
      'critical': (Pa.critical, Pa.criticalSurface),
      'mesh': (Pa.mesh, Pa.meshSurface),
      'text': (Pa.text, Pa.accentSurface),
    };
    for (final MapEntry(key: name, value: (fg, bg)) in labels.entries) {
      expect(contrast(fg, bg), greaterThanOrEqualTo(4.5), reason: '$name on its surface');
    }
    expect(contrast(Pa.onAccent, Pa.accent), greaterThanOrEqualTo(4.5), reason: 'a filled button');
    // pa-dim: only text of 18 px and more (the "off" headline) and what is
    // switched off, so the large-text level.
    expect(contrast(Pa.off, Pa.bg), greaterThanOrEqualTo(3));
    expect(contrast(Pa.off, Pa.card), greaterThanOrEqualTo(3));
  });
}
