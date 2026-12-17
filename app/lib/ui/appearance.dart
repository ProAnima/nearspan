import 'package:material_ui/material_ui.dart';

import '../core/locale_controller.dart';
import '../l10n/app_localizations.dart';
import '../theme/proanima_tokens.dart';
import '../theme/tokens.dart';
import 'common.dart';

/// Settings, Appearance (ProAnima Brand: `theme.mode` and `theme.palette`):
/// the theme (as the system, dark, light) and the palette, each palette shown
/// as a small window in its own colours. Both apply at once.
class AppearanceCard extends StatelessWidget {
  const AppearanceCard({super.key, required this.locale});
  final LocaleController locale;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final modes = {'system': l.themeSystem, 'dark': l.themeDark, 'light': l.themeLight};
    final icons = {
      'system': Icons.brightness_auto_outlined,
      'dark': Icons.dark_mode_outlined,
      'light': Icons.light_mode_outlined,
    };
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.settingsAppearance),
          const SizedBox(height: 14),
          Text(
            l.themeModeLabel,
            style: TextStyle(color: Pa.text2, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final MapEntry(key: mode, value: label) in modes.entries)
                ChoiceChip(
                  avatar: Icon(icons[mode], size: 18, color: locale.themeMode == mode ? Pa.accent : Pa.text2),
                  label: Text(label),
                  selected: locale.themeMode == mode,
                  showCheckmark: false,
                  backgroundColor: Pa.well,
                  selectedColor: Pa.accentSurface,
                  side: BorderSide(color: locale.themeMode == mode ? Pa.accent : Pa.lineStrong),
                  labelStyle: TextStyle(
                    color: locale.themeMode == mode ? Pa.text : Pa.text2,
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                  ),
                  onSelected: (_) => locale.setThemeMode(mode),
                ),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            l.paletteLabel,
            style: TextStyle(color: Pa.text2, fontSize: 13, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          // A row of tiles on a computer; on a phone two to a row, narrower,
          // so the five palettes do not stack into one long column.
          LayoutBuilder(
            builder: (context, box) {
              final width = ((box.maxWidth - 12) / 2).clamp(120.0, 168.0);
              return Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  for (final id in Pa.palettes)
                    _PaletteTile(
                      id: id,
                      width: width,
                      selected: Pa.scheme.palette == id,
                      onTap: () => locale.setPalette(id),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

/// One palette, drawn in the mode now in use: a sidebar, a card with a line
/// of text and the accent button, and its name in the brand's words for that
/// mode ("Graphite" is "Frost" in the light).
class _PaletteTile extends StatelessWidget {
  const _PaletteTile({required this.id, required this.width, required this.selected, required this.onTap});
  final String id;
  final double width;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = ProAnimaPalette.all.firstWhere((p) => p.id == id && p.dark == Pa.dark);
    final s = PaScheme.of(id, dark: Pa.dark);
    final ru = Localizations.localeOf(context).languageCode == 'ru';
    final name = ru ? p.nameRu : p.nameEn;
    // An InkWell, not a bare gesture: the tile takes the keyboard focus and
    // Enter or Space chooses it.
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          key: ValueKey('palette-$id'),
          onTap: onTap,
          borderRadius: BorderRadius.circular(Pa.radiusControl + 2),
          child: AnimatedContainer(
            duration: Pa.motion,
            width: width,
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Pa.well,
              borderRadius: BorderRadius.circular(Pa.radiusControl + 2),
              border: Border.all(color: selected ? Pa.accent : Pa.line, width: selected ? 2 : 1),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    height: 72,
                    color: s.bg,
                    child: Row(
                      children: [
                        Container(
                          width: 34,
                          color: s.sidebar,
                          padding: const EdgeInsets.fromLTRB(7, 10, 7, 0),
                          child: Column(
                            children: [
                              for (var i = 0; i < 3; i++)
                                Container(
                                  height: 5,
                                  margin: const EdgeInsets.only(bottom: 6),
                                  decoration: BoxDecoration(
                                    color: i == 0 ? s.accent : s.line,
                                    borderRadius: BorderRadius.circular(3),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: Container(
                            margin: const EdgeInsets.all(9),
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: s.card,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: s.line),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(width: 46, height: 5, color: s.text),
                                const SizedBox(height: 5),
                                Container(width: 30, height: 4, color: s.text2),
                                const Spacer(),
                                Container(
                                  width: 34,
                                  height: 9,
                                  decoration: BoxDecoration(color: s.accent, borderRadius: BorderRadius.circular(3)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        name,
                        style: TextStyle(
                          color: selected ? Pa.text : Pa.text2,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    if (selected) Icon(Icons.check_circle, size: 18, color: Pa.accent),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
