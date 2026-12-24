/// What this build is and who made it: the one place the app's version,
/// build number, names and addresses are written (About, the details copied
/// for a report).
///
/// The version and the build number repeat `version:` of pubspec.yaml, which
/// the packaging scripts read; test/about_test.dart keeps the two equal.
library;

/// SemVer of this release.
const appVersion = '1.0.4';

/// Build number: the part after "+" in pubspec.yaml, Android's versionCode.
const appBuild = 28;

/// The product's name. Never translated or declined (ProAnima Brand,
/// `l10n-names`).
const appName = 'Nearspan';

/// The studio's signature under the name, as the brand writes it.
const appEndorsement = 'by ProAnima';

/// The year of this release, for the copyright line.
const appCopyrightYear = 2026;

/// The copyright line of ProAnima Brand (`name.copyright`): no personal names.
const appCopyright = '© $appCopyrightYear ProAnima Studio';

/// The studio's address (ProAnima Brand, `name.contact`): where to write
/// when the feedback form cannot be sent (`fb-result`).
const appContact = 'info@proanima.net';

/// SPDX identifier of the licence this program is distributed under.
const appLicence = 'GPL-3.0-or-later';

/// Where the source code is: the licence promises it to everyone who has the
/// program.
const appSourceUrl = 'https://github.com/ProAnima/nearspan';

/// Release notes of every version.
const appReleasesUrl = 'https://github.com/ProAnima/nearspan/releases';

/// The languages the studio's site has, with its folder for each; the others get English.
const _siteLanguages = {
  'ru': 'ru',
  'en': 'en',
  'de': 'de',
  'fr': 'fr',
  'es': 'es',
  'pt': 'pt-br',
  'zh': 'zh',
  'ja': 'ja',
  'ko': 'ko',
  'hi': 'hi',
  'ar': 'ar',
};

/// The product's page on the studio's site, in the interface language
/// (ProAnima Brand, `about-links`).
String appSiteUrl(String languageCode) => 'https://proanima.net/${_siteLanguage(languageCode)}/products/nearspan/';

/// The studio's privacy policy, one page for all its products (ProAnima
/// Brand, `about-links`: every product that sends anything has one).
String appPrivacyUrl(String languageCode) => 'https://proanima.net/${_siteLanguage(languageCode)}/privacy/';

/// The legal information: the brand's legal line (`name.legal`) lives on the
/// privacy page of the site, in its "Operator and contact" section.
String appLegalUrl(String languageCode) => '${appPrivacyUrl(languageCode)}#operator';

String _siteLanguage(String languageCode) => _siteLanguages[languageCode] ?? 'en';

/// "0.1.14 (15)", with the channel when it is not the stable one
/// (ProAnima Brand, `about-version`).
String appVersionLabel({String channel = ''}) {
  final beta = channel.isNotEmpty && channel != 'stable';
  return '$appVersion ($appBuild)${beta ? ' · $channel' : ''}';
}

/// What "Copy details" puts on the clipboard, to attach to a report: the
/// version, the build, the channel, the system and the language. Nothing that
/// names the person or the device.
String appDetails({required String channel, required String system, required String language}) =>
    [
      '$appName ${appVersionLabel(channel: channel)}',
      'Channel: ${channel.isEmpty ? 'stable' : channel}',
      'System: $system',
      'Language: $language',
      'Licence: $appLicence',
    ].join('\n');
