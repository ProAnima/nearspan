import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// The brand's interface font (ProAnima Brand, `font.body`), bundled with
/// the app (assets/fonts).
const fontBody = 'Inter';

/// The brand's monospace font (`font.mono`), for keys, links and logs.
const fontMono = 'JetBrains Mono';

/// Inter has Latin, Cyrillic and Greek. The scripts it lacks fall back to
/// the system's UI fonts: Arabic (Segoe UI), Chinese, Japanese, Korean and
/// Devanagari; Windows ships all of these, Android finds its own.
const fontFallback = [
  'Segoe UI',
  'Microsoft YaHei UI',
  'Microsoft YaHei',
  'Yu Gothic UI',
  'Malgun Gothic',
  'Nirmala UI',
  'Noto Sans',
];

/// [fontMono] with what to use where it lacks a glyph.
const fontMonoFallback = ['Cascadia Mono', 'Consolas', 'monospace', ...fontFallback];

ThemeData buildTheme() {
  final scheme = (Pa.dark ? ColorScheme.dark : ColorScheme.light)(
    surface: Pa.card,
    onSurface: Pa.text,
    primary: Pa.accent,
    onPrimary: Pa.onAccent,
    secondary: Pa.info,
    error: Pa.critical,
    outline: Pa.lineStrong,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    brightness: Pa.dark ? Brightness.dark : Brightness.light,
    fontFamily: fontBody,
    fontFamilyFallback: fontFallback,
  );
  // Explicit fallbacks so Arabic, Chinese, Japanese, Korean and Hindi never
  // render as missing glyphs (spike C11).
  final text = base.textTheme.apply(
    bodyColor: Pa.text,
    displayColor: Pa.text,
    fontFamily: fontBody,
    fontFamilyFallback: fontFallback,
  );
  // Buttons and chips take their style from here, so they keep the fallbacks.
  final label = text.labelLarge!.copyWith(fontWeight: FontWeight.w700, fontSize: 15);
  return base.copyWith(
    scaffoldBackgroundColor: Pa.bg,
    textTheme: text,
    dividerColor: Pa.line,
    focusColor: Pa.accent.withValues(alpha: 0.25),
    // Pushed pages (the code screen from settings) fade and rise slightly.
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
      },
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Pa.well,
      hintStyle: TextStyle(color: Pa.muted),
      helperStyle: TextStyle(color: Pa.muted, fontSize: 12),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Pa.radiusControl),
        borderSide: BorderSide(color: Pa.lineStrong),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Pa.radiusControl),
        borderSide: BorderSide(color: Pa.lineStrong),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(Pa.radiusControl),
        borderSide: BorderSide(color: Pa.accent, width: 2),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Pa.accent,
        foregroundColor: Pa.onAccent,
        minimumSize: const Size(40, 40),
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Pa.radiusControl)),
        textStyle: label,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Pa.text,
        minimumSize: const Size(40, 38),
        side: BorderSide(color: Pa.lineStrong),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Pa.radiusControl)),
        textStyle: label.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
        // Light ink on the dark track; white on the light one, on or off.
        (s) => Pa.dark ? Pa.text : (s.contains(WidgetState.selected) ? Pa.onAccent : Pa.card),
      ),
      trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Pa.accent : Pa.trackOff),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(textStyle: label.copyWith(fontWeight: FontWeight.w500, fontSize: 13)),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: SegmentedButton.styleFrom(textStyle: label.copyWith(fontSize: 14)),
    ),
    chipTheme: ChipThemeData(labelStyle: label.copyWith(fontWeight: FontWeight.w500, fontSize: 14)),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: Pa.popover,
      contentTextStyle: TextStyle(color: Pa.text),
      behavior: SnackBarBehavior.floating,
    ),
    tooltipTheme: TooltipThemeData(
      decoration: BoxDecoration(color: Pa.popover, borderRadius: BorderRadius.all(Radius.circular(8))),
      textStyle: TextStyle(color: Pa.text),
    ),
  );
}
