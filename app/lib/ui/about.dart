import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show LicenseEntry, LicenseRegistry;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/app_state.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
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

Future<LicenceSet> loadLicences() async {
  final core = parseCoreNotices(await rootBundle.loadString(_coreNotices));
  return LicenceSet(product: core.product, core: core.core, app: await _appLicences());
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
    Widget link(String label, String url) => OutlinedButton.icon(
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
                    const Text(appEndorsement, style: TextStyle(color: Pa.text2, fontSize: 13)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            l.version(appVersionLabel(channel: channel)),
            key: const Key('about-version'),
            style: const TextStyle(color: Pa.text, fontSize: 14),
          ),
          const SizedBox(height: 4),
          const Text(appCopyright, style: TextStyle(color: Pa.text2, fontSize: 13)),
          const SizedBox(height: 10),
          Text(l.aboutFree, style: const TextStyle(color: Pa.text2, fontSize: 13, height: 1.35)),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              link(l.aboutSite, appSiteUrl(language)),
              link(l.aboutWhatsNew, appReleasesUrl),
              link(l.aboutSource, appSourceUrl),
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
            return Center(child: Text('${snap.error}', style: const TextStyle(color: Pa.critical)));
          }
          final set = snap.data;
          if (set == null) return const Center(child: CircularProgressIndicator());
          Widget header(String text) => Padding(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 6),
            child: Text(
              text,
              style: const TextStyle(color: Pa.muted, fontSize: 13, fontWeight: FontWeight.w600),
            ),
          );
          Widget row(LicenceItem item) => ListTile(
            dense: true,
            title: Text(item.name, style: const TextStyle(color: Pa.text, fontSize: 14)),
            subtitle: item.version.isEmpty && !item.vendored
                ? null
                : Text(
                    [if (item.version.isNotEmpty) item.version, if (item.vendored) l.licencesVendored].join(' · '),
                    style: const TextStyle(color: Pa.muted, fontSize: 12),
                  ),
            trailing: const Icon(Icons.chevron_right_rounded, color: Pa.muted, size: 20),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: (_) => LicenceTextPage(item: item))),
          );
          return ListView(
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              header(l.licencesCore),
              for (final item in set.core) row(item),
              header(l.licencesApp),
              for (final item in set.app) row(item),
            ],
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
                      ? Text('${snap.error}', style: const TextStyle(color: Pa.critical))
                      : const CircularProgressIndicator(),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                  child: SelectableText(
                    item.text,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 11.5, color: Pa.text2, height: 1.35),
                  ),
                ),
        );
      },
    );
  }
}
