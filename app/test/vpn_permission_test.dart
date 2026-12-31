import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nearspan/core/android_bridge.dart';
import 'package:nearspan/core/core_client.dart';
import 'package:nearspan/l10n/app_localizations.dart';
import 'package:nearspan/ui/common.dart';

/// What the person is told when the system does not let the VPN start.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('nearspan/core');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  void answer(Future<Object?> Function(MethodCall call) with_) => messenger.setMockMethodCallHandler(channel, with_);
  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  test('a copy signed without the right to a VPN is told apart from a refusal', () async {
    answer((_) async => throw PlatformException(code: 'vpn_not_signed', message: 'no right'));
    await expectLater(
      AndroidBridge.prepareVpn(),
      throwsA(isA<CoreException>().having((e) => e.code, 'code', 'vpn_not_signed')),
    );
    answer((_) async => false);
    expect(await AndroidBridge.prepareVpn(), isFalse);
    answer((_) async => throw PlatformException(code: 'other'));
    await expectLater(AndroidBridge.prepareVpn(), throwsA(isA<PlatformException>()));
  });

  test('every language says why, and only Android speaks of Android', () async {
    for (final locale in AppLocalizations.supportedLocales) {
      final l = await AppLocalizations.delegate.load(locale);
      final signed = errorText(l, 'vpn_not_signed', 'no right');
      expect(signed, contains('Apple'), reason: '$locale');
      final refused = errorText(l, 'vpn_permission', 'vpn-permission');
      expect(refused, contains('VPN'), reason: '$locale');
      expect(refused, isNot(contains('Android')), reason: '$locale');
      expect(refused, isNot(signed), reason: '$locale');
    }
  });
}
