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
    // What Material draws in second place: the label of an empty field, icon
    // buttons, the text of a dialog. Without it they take the ink's colour.
    onSurfaceVariant: Pa.text2,
    primary: Pa.accent,
    onPrimary: Pa.onAccent,
    secondary: Pa.info,
    error: Pa.critical,
    outline: Pa.lineStrong,
    outlineVariant: Pa.line,
    surfaceTint: Colors.transparent,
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
  // Filled and outlined buttons share one height: 40 on a phone, 36 on a
  // computer (the brand's), where Flutter's own compact density makes it 32.
  const buttonSize = Size(40, 40);
  final buttonDensity = base.visualDensity == VisualDensity.compact
      ? const VisualDensity(horizontal: -2, vertical: -1)
      : null;
  return base.copyWith(
    scaffoldBackgroundColor: Pa.bg,
    textTheme: text,
    dividerColor: Pa.line,
    focusColor: Pa.accent.withValues(alpha: 0.25),
    dividerTheme: DividerThemeData(color: Pa.line),
    // Pushed pages: a heading like the other pages', no tint once scrolled.
    appBarTheme: AppBarThemeData(
      backgroundColor: Pa.bg,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      titleTextStyle: text.titleLarge!.copyWith(fontSize: 20, fontWeight: FontWeight.w700, letterSpacing: -0.2),
    ),
    // Windows and menus look like the cards they open over: their corners,
    // their thin line, a heading in the weight of a section's.
    dialogTheme: DialogThemeData(
      backgroundColor: Pa.card,
      surfaceTintColor: Colors.transparent,
      // A phone has no width to spare around a window; on a computer the
      // windows have widths of their own.
      insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Pa.radiusCard),
        side: BorderSide(color: Pa.line),
      ),
      titleTextStyle: text.titleLarge!.copyWith(fontSize: 18, fontWeight: FontWeight.w600, height: 1.35),
      contentTextStyle: text.bodyMedium!.copyWith(color: Pa.text2, height: 1.45),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: Pa.popover,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Pa.radiusControl),
        side: BorderSide(color: Pa.line),
      ),
    ),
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
        minimumSize: buttonSize,
        visualDensity: buttonDensity,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Pa.radiusControl)),
        textStyle: label,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: Pa.text,
        minimumSize: buttonSize,
        visualDensity: buttonDensity,
        padding: const EdgeInsets.symmetric(horizontal: 18),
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
      // The track ends where the row ends, in line with the dividers, buttons
      // and texts of its card; the rows leave the room before it.
      padding: EdgeInsets.zero,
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
