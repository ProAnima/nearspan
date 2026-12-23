import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show LicenseEntry, LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/app_state.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart' show fontMono, fontMonoFallback;
import '../theme/tokens.dart';
import 'common.dart';
import 'feedback.dart';
import 'network_setup.dart' show openInBrowser;

/// One component and the texts that state its terms.
class LicenceItem {
  const LicenceItem({required this.name, this.version = '', this.vendored = false, required this.texts});
  final String name;
  final String version;

  /// A copy kept in this repository, with our changes (core/third_party).
  final bool vendored;
  final List<String> texts;

  String get text => texts.join('\n\n\n');
}

/// Everything the program is made of, by where it comes from.
class LicenceSet {
  const LicenceSet({required this.product, required this.core, required this.app});

  /// The program's own licence.
  final LicenceItem product;

  /// Go modules of the network core (assets/licenses/core.json, written by
  /// core/cmd/nearspan-licenses at every build).
  final List<LicenceItem> core;

  /// Dart packages and the Flutter engine (collected by Flutter itself).
  final List<LicenceItem> app;
}

const _coreNotices = 'assets/licenses/core.json';

/// Reads the file core/cmd/nearspan-licenses writes: components that point
/// into one list of texts, each text stored once.
({LicenceItem product, List<LicenceItem> core}) parseCoreNotices(String source) {
  final j = jsonDecode(source) as Map<String, dynamic>;
  final texts = [for (final t in j['texts'] as List) t as String];
  LicenceItem item(Map<String, dynamic> e) => LicenceItem(
    name: e['name'] as String,
    version: (e['version'] as String?) ?? '',
    vendored: e['vendored'] == true,
    texts: [
      for (final f in e['files'] as List) texts[(f as Map<String, dynamic>)['text'] as int],
    ],
  );
  return (
    product: item(j['product'] as Map<String, dynamic>),
    core: [for (final m in j['modules'] as List) item(m as Map<String, dynamic>)],
  );
}

/// The brand's fonts bundled with the app (pubspec.yaml, assets/fonts),
/// each under the SIL Open Font License; About lists them with the Dart
/// packages. Called once at start.
void registerFontLicences() {
  LicenseRegistry.addLicense(() async* {
    for (final (family, file) in const [
      ('Inter', 'assets/fonts/OFL-Inter.txt'),
      ('JetBrains Mono', 'assets/fonts/OFL-JetBrainsMono.txt'),
    ]) {
      yield LicenseEntryWithLineBreaks([family], await rootBundle.loadString(file));
    }
  });
}

/// The licences of the Dart side, one item per package.
Future<List<LicenceItem>> _appLicences() async {
  final byPackage = <String, List<String>>{};
  await for (final LicenseEntry entry in LicenseRegistry.licenses) {
    final text = entry.paragraphs.map((p) => p.text).join('\n\n');
    for (final package in entry.packages) {
      byPackage.putIfAbsent(package, () => []).add(text);
    }
  }
  final names = byPackage.keys.toList()..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  return [for (final n in names) LicenceItem(name: n, texts: byPackage[n]!)];
}

/// The Android libraries of the app (the QR scanner's CameraX and ZXing),
/// in the same shape as [_coreNotices]; they are only in the Android build.
const _androidNotices = 'assets/licenses/android.json';

Future<LicenceSet> loadLicences() async {
  final core = parseCoreNotices(await rootBundle.loadString(_coreNotices));
  final app = await _appLicences();
  if (Platform.isAndroid) {
    final j = jsonDecode(await rootBundle.loadString(_androidNotices)) as Map<String, dynamic>;
    final texts = [for (final t in j['texts'] as List) t as String];
    for (final m in (j['modules'] as List).cast<Map<String, dynamic>>()) {
      app.add(
        LicenceItem(
          name: m['name'] as String,
          version: (m['version'] as String?) ?? '',
          texts: [for (final f in m['files'] as List) texts[(f as Map<String, dynamic>)['text'] as int]],
        ),
      );
    }
    app.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
  }
  return LicenceSet(product: core.product, core: core.core, app: app);
}

/// About: what this is, which version, who made it, under which terms, and
/// where to go next (ProAnima Brand, `about-content`).
class AboutCard extends StatelessWidget {
  const AboutCard({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final language = Localizations.localeOf(context).languageCode;
    final channel = state.settings.updateChannel;
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    Widget link(String label, String url, {Key? key}) => OutlinedButton.icon(
      key: key,
      onPressed: () => openInBrowser(url),
      icon: const Icon(Icons.open_in_new_rounded, size: 18),
      label: Text(label),
    );
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionTitle(l.aboutTitle),
          const SizedBox(height: 14),
          Row(
            children: [
              const BrandMark(size: 44),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(appName, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(appEndorsement, style: TextStyle(color: Pa.text2, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            l.version(appVersionLabel(channel: channel)),
            key: const Key('about-version'),
            style: TextStyle(color: Pa.text, fontSize: 14),
          ),
          const SizedBox(height: 4),
          Text(appCopyright, style: TextStyle(color: Pa.text2, fontSize: 13)),
          const SizedBox(height: 10),
          Text(l.aboutFree, style: TextStyle(color: Pa.text2, fontSize: 13, height: 1.35)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: rowGap(context),
            children: [
              link(l.aboutSite, appSiteUrl(language)),
              link(l.aboutWhatsNew, appReleasesUrl),
              link(l.aboutSource, appSourceUrl),
              // ProAnima Brand `about-content`: privacy and the legal line.
              link(l.aboutPrivacy, appPrivacyUrl(language), key: const Key('about-privacy')),
              link(l.aboutLegal, appLegalUrl(language), key: const Key('about-legal')),
              OutlinedButton.icon(
                onPressed: () => open(const LicenceTextPage.product()),
                icon: const Icon(Icons.description_outlined, size: 18),
                label: Text(l.aboutLicence),
              ),
              OutlinedButton.icon(
                onPressed: () => open(const LicencesPage()),
                icon: const Icon(Icons.description_outlined, size: 18),
                label: Text(l.aboutLicences),
              ),
              OutlinedButton.icon(
                key: const Key('about-feedback'),
                onPressed: () => openFeedback(context, state, screen: 'settings'),
                icon: const Icon(Icons.feedback_outlined, size: 18),
                label: Text(l.feedbackTitle),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final details = appDetails(
                    channel: channel,
                    system: '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
                    language: language,
                  );
                  await Clipboard.setData(ClipboardData(text: details));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.copied)));
                  }
                },
                icon: const Icon(Icons.copy_rounded, size: 18),
                label: Text(l.aboutCopy),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Third-party licences: the network core's modules and the app's packages.
class LicencesPage extends StatefulWidget {
  const LicencesPage({super.key});

  @override
  State<LicencesPage> createState() => _LicencesPageState();
}

class _LicencesPageState extends State<LicencesPage> {
  late final Future<LicenceSet> _set = loadLicences();

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(backgroundColor: Pa.bg, title: Text(l.aboutLicences)),
      body: FutureBuilder<LicenceSet>(
        future: _set,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('${snap.error}', style: TextStyle(color: Pa.critical)));
          }
          final set = snap.data;
          if (set == null) return const Center(child: CircularProgressIndicator());
          Widget header(String text) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
            child: Text(
              text,
              style: TextStyle(color: Pa.muted, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          );
          Widget row(LicenceItem item) => ListTile(
            dense: true,
            title: Text(item.name, style: TextStyle(color: Pa.text, fontSize: 14)),
            subtitle: item.version.isEmpty && !item.vendored
                ? null
                : Text(
                    [if (item.version.isNotEmpty) item.version, if (item.vendored) l.licencesVendored].join(' · '),
                    style: TextStyle(color: Pa.muted, fontSize: 12),
                  ),
            trailing: Icon(Icons.chevron_right_rounded, color: Pa.muted, size: 20),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => LicenceTextPage(item: item))),
          );
          return Scrollbar(
            child: ListView(
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        header(l.licencesCore),
                        for (final item in set.core) row(item),
                        header(l.licencesApp),
                        for (final item in set.app) row(item),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The text of one licence; [LicenceTextPage.product] is the program's own.
class LicenceTextPage extends StatefulWidget {
  const LicenceTextPage({super.key, required LicenceItem this.item});
  const LicenceTextPage.product({super.key}) : item = null;
  final LicenceItem? item;

  @override
  State<LicenceTextPage> createState() => _LicenceTextPageState();
}

class _LicenceTextPageState extends State<LicenceTextPage> {
  late final Future<LicenceItem> _item = widget.item != null
      ? Future.value(widget.item)
      : rootBundle.loadString(_coreNotices).then((s) => parseCoreNotices(s).product);

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return FutureBuilder<LicenceItem>(
      future: _item,
      builder: (context, snap) {
        final item = snap.data;
        return Scaffold(
          appBar: AppBar(backgroundColor: Pa.bg, title: Text(item?.name ?? l.aboutLicence)),
          body: item == null
              ? Center(
                  child: snap.hasError
                      ? Text('${snap.error}', style: TextStyle(color: Pa.critical))
                      : const CircularProgressIndicator(),
                )
              : _LicenceReader(item: item),
        );
      },
    );
  }
}

/// One block of a licence as [reflowLicence] reads it.
enum LicenceBlockKind { heading, paragraph, preformatted }

typedef LicenceBlock = ({LicenceBlockKind kind, String text});

/// Licence texts come hard-wrapped at about 72 columns, for a terminal. For
/// reading they are reflowed: the lines of a paragraph join, a short line on
/// its own (a centred title, "0. Definitions.", "TERMS AND CONDITIONS") is a
/// heading, and an indented block (a notice to copy, a code sample) keeps its
/// lines.
List<LicenceBlock> reflowLicence(String text) {
  final blocks = <LicenceBlock>[];
  final chunks = text.replaceAll('\r\n', '\n').split(RegExp(r'\n[ \t]*\n'));
  final numbered = RegExp(r'^\d{1,2}\.\s+\S.{0,60}\.$');
  for (final chunk in chunks) {
    final lines = chunk.split('\n').where((l) => l.trim().isNotEmpty).toList();
    if (lines.isEmpty) continue;
    final indents = [for (final l in lines) l.length - l.trimLeft().length];
    final minIndent = indents.reduce((a, b) => a < b ? a : b);
    final joined = lines.map((l) => l.trim()).join(' ').replaceAll(RegExp(r'\s+'), ' ');
    final letters = joined.replaceAll(RegExp(r'[^A-Za-z]'), '');
    final caps = letters.length > 3 && letters == letters.toUpperCase();
    // A short line standing alone that does not end like a sentence: "MIT
    // License", "Preamble". A copyright line is not a title.
    final title =
        joined.length <= 50 && !RegExp(r'[.,;:]$').hasMatch(joined) && !joined.toLowerCase().startsWith('copyright');
    if (lines.length == 1 && joined.length <= 72 && (minIndent >= 8 || caps || title || numbered.hasMatch(joined))) {
      blocks.add((kind: LicenceBlockKind.heading, text: joined));
    } else if (minIndent >= 8 && lines.every((l) => l.trim().length <= 60)) {
      // A centred title with lines under it (the GPL's name and version).
      blocks.add((kind: LicenceBlockKind.heading, text: lines.first.trim()));
      blocks.add((kind: LicenceBlockKind.paragraph, text: lines.skip(1).map((l) => l.trim()).join(' ')));
    } else if (lines.length > 1 && minIndent >= 4 && lines.every((l) => l.trim().length < 70)) {
      blocks.add((kind: LicenceBlockKind.preformatted, text: lines.map((l) => l.substring(minIndent)).join('\n')));
    } else {
      blocks.add((kind: LicenceBlockKind.paragraph, text: joined));
    }
  }
  return blocks;
}

/// A licence to read: its name and a copy button on top, then the text in
/// paragraphs of a comfortable measure.
class _LicenceReader extends StatelessWidget {
  const _LicenceReader({required this.item});
  final LicenceItem item;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final blocks = reflowLicence(item.text);
    final body = TextStyle(color: Pa.text, fontSize: 15, height: 1.6);
    return Scrollbar(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 40),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: SelectionArea(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          [item.name, if (item.version.isNotEmpty) item.version].join(' · '),
                          style: TextStyle(color: Pa.muted, fontSize: 13, fontWeight: FontWeight.w600),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: item.text));
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.copied)));
                        },
                        icon: const Icon(Icons.copy_rounded, size: 16),
                        label: Text(l.licenceCopy),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final b in blocks)
                    switch (b.kind) {
                      LicenceBlockKind.heading => Padding(
                        padding: const EdgeInsets.only(top: 18, bottom: 6),
                        child: Text(
                          b.text,
                          style: TextStyle(color: Pa.text, fontSize: 16.5, fontWeight: FontWeight.w700, height: 1.35),
                        ),
                      ),
                      LicenceBlockKind.paragraph => Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Text(b.text, style: body),
                      ),
                      LicenceBlockKind.preformatted => Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Pa.well,
                          borderRadius: BorderRadius.circular(Pa.radiusControl),
                          border: Border.all(color: Pa.line),
                        ),
                        child: Text(
                          b.text,
                          style: TextStyle(color: Pa.text2, fontSize: 13, height: 1.5, fontFamily: fontMono, fontFamilyFallback: fontMonoFallback),
                        ),
                      ),
                    },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
