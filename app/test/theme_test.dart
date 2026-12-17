// Every colour of the app comes from ProAnima Brand (lib/theme/tokens.dart):
// these tests hold Pa to the brand file in every palette and mode Nearspan
// offers and keep text readable on the surfaces it is drawn on.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nearspan/theme/proanima_tokens.dart';
import 'package:nearspan/theme/tokens.dart';

/// WCAG contrast ratio of [fg] drawn over [bg].
double contrast(Color fg, Color bg) {
  final a = Color.alphaBlend(fg, bg).computeLuminance();
  final b = bg.computeLuminance();
  return (a > b ? a + 0.05 : b + 0.05) / (a > b ? b + 0.05 : a + 0.05);
}

void main() {
  tearDown(() => Pa.use('graphite', dark: true));

  test('the default is the dark Graphite palette', () {
    expect(Pa.palettes.first, 'graphite');
    expect(Pa.scheme.palette, 'graphite');
    expect(Pa.dark, isTrue);
  });

  test('an unknown palette is the default one', () {
    expect(PaScheme.of('nope', dark: false).palette, 'graphite');
  });

  for (final palette in Pa.palettes) {
    for (final dark in [true, false]) {
      final brand = ProAnimaPalette.all.firstWhere((p) => p.id == palette && p.dark == dark);
      final name = '$palette ${dark ? 'dark' : 'light'}';
      group(name, () {
        setUp(() => Pa.use(palette, dark: dark));

        test('the neutrals are the brand palette', () {
          expect(Pa.dark, dark);
          expect(Pa.bg, brand.canvas);
          expect(Pa.sidebar, brand.surface1);
          expect(Pa.card, brand.surface2);
          expect(Pa.well, brand.canvas);
          expect(Pa.popover, brand.surface3);
          expect(Pa.raised, dark ? brand.surface3 : brand.surface4);
          expect(Pa.selected, brand.surface4);
          expect(Pa.line, brand.line);
          expect(Pa.lineStrong, brand.lineStrong);
          expect(Pa.lineSelected, brand.lineStrong);
          expect(Pa.trackOff, brand.lineStrong);
          expect(Pa.text, brand.ink);
          expect(Pa.text2, brand.muted);
          expect(Pa.muted, brand.muted);
          expect(Pa.off, brand.dim);
          expect(Pa.scrim.withValues(alpha: 1), dark ? brand.canvas : brand.ink);
        });

        test('the accent is the palette\'s own, or else Nearspan\'s', () {
          // Lavender and Amber carry an accent; the others take the product's.
          expect(brand.accent != null, palette == 'lavender' || palette == 'amber');
          final product = ProAnimaProduct.nearspan;
          expect(Pa.accent, brand.accent ?? (dark ? product.accentDark : product.accentLight));
          expect(Pa.onAccent, brand.onAccent);
        });

        test('the states are the brand\'s, the private network a data colour', () {
          expect(Pa.success, dark ? ProAnimaDark.success : ProAnimaLight.success);
          expect(Pa.info, dark ? ProAnimaDark.info : ProAnimaLight.info);
          expect(Pa.warning, dark ? ProAnimaDark.warning : ProAnimaLight.warning);
          expect(Pa.critical, dark ? ProAnimaDark.critical : ProAnimaLight.critical);
          // Light: the brand's text pair of the data violet (tokens.dart).
          expect(Pa.mesh, dark ? ProAnimaData.series[2] : ProAnimaProduct.kodeksNexus.accentLight);
        });

        test('tinted surfaces are their colour over a card', () {
          final (s, b) = dark ? (0.14, 0.35) : (0.07, 0.28);
          final tints = {
            'accentSurface': (Pa.accentSurface, Pa.accent, s),
            'accentBorder': (Pa.accentBorder, Pa.accent, b),
            'successSurface': (Pa.successSurface, Pa.success, s),
            'successBorder': (Pa.successBorder, Pa.success, b),
            'infoSurface': (Pa.infoSurface, Pa.info, s),
            'infoBorder': (Pa.infoBorder, Pa.info, b),
            'warningSurface': (Pa.warningSurface, Pa.warning, s),
            'criticalSurface': (Pa.criticalSurface, Pa.critical, s),
            'meshSurface': (Pa.meshSurface, Pa.mesh, s),
          };
          for (final MapEntry(key: name, value: (tint, colour, alpha)) in tints.entries) {
            final blended = Color.alphaBlend(colour.withValues(alpha: alpha), Pa.card);
            expect(tint.toARGB32(), blended.toARGB32(), reason: name);
          }
        });

        test('text stays readable on its surfaces (WCAG AA)', () {
          final surfaces = {
            'bg': Pa.bg,
            'sidebar': Pa.sidebar,
            'card': Pa.card,
            'popover': Pa.popover,
            'selected': Pa.selected,
          };
          final body = {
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
              // The selected item (navigation, filters) carries text in ink
              // and muted only; a colour there is an icon or a mark, which
              // needs 3:1 (WCAG 1.4.11).
              final coloured = t.key != 'text' && t.key != 'text2';
              final need = s.key == 'selected' && coloured ? 3.0 : 4.5;
              expect(contrast(t.value, s.value), greaterThanOrEqualTo(need), reason: '${t.key} on ${s.key}');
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
          // pa-dim: only text of 18 px and more (the "off" headline) and what
          // is switched off, so the large-text level.
          expect(contrast(Pa.off, Pa.bg), greaterThanOrEqualTo(3));
          expect(contrast(Pa.off, Pa.card), greaterThanOrEqualTo(3));
        });
      });
    }
  }
}
