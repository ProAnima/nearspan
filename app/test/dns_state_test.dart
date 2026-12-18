import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/models.dart';
import 'package:nearspan/core/tray.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/l10n/app_localizations_en.dart';
import 'package:nearspan/ui/common.dart';

import 'fixtures.dart';

CoreStatus status({String mode = 'primary', String dnsError = '', bool connected = true}) => CoreStatus.fromJson({
  ...statusJson(mode: mode, connected: connected),
  if (dnsError.isNotEmpty) 'dns_error': dnsError,
});

void main() {
  final AppLocalizations l = AppLocalizationsEn();
  final now = DateTime.now();
  const broken =
      'lookup www.gstatic.com: tls: failed to verify certificate: x509: certificate signed by unknown authority';

  test('a route that answers while names do not resolve is not "protected"', () {
    for (final mode in ['primary', 'reserve', 'pinned']) {
      final look = describeState(l, status(mode: mode, dnsError: broken), now);
      expect(look.title, l.stateNoDns, reason: mode);
      expect(look.subtitle, contains('answers'), reason: mode);
      expect(
        trayStateFor(status(mode: mode, dnsError: broken), coreDown: false),
        TrayState.blocked,
        reason: mode,
      );
    }
  });

  test('names that resolve, or a VPN that reconnects anyway, say what they said before', () {
    expect(describeState(l, status(), now).title, l.stateProtected);
    expect(trayStateFor(status(), coreDown: false), TrayState.on);
    final reconnecting = status(mode: 'reconnecting', dnsError: broken);
    expect(describeState(l, reconnecting, now).title, l.stateReconnecting);
    expect(trayStateFor(reconnecting, coreDown: false), TrayState.connecting);
  });

  test('the error only counts while the VPN runs', () {
    final off = status(connected: false, dnsError: broken);
    expect(off.dnsFailing, isFalse);
    expect(status(dnsError: broken).dnsFailing, isTrue);
    expect(status().dnsError, isEmpty);
  });
}
