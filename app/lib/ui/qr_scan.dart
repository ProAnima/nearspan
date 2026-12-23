import 'dart:io';

import 'package:flutter/services.dart' show PlatformException;
import 'package:material_ui/material_ui.dart';

import '../core/android_bridge.dart';
import '../core/app_state.dart';
import '../core/core_client.dart' show CoreException;
import '../core/enroll_input.dart' show serverHost;
import '../core/link_offer.dart';
import '../core/locale_controller.dart';
import '../l10n/app_localizations.dart';
import 'common.dart' show errorText;
import 'onboarding_screen.dart';

/// Whether this device reads QR codes with its camera: Android (the
/// scanner is QrScanActivity, CameraX and ZXing, nothing leaves the phone).
/// Tests set [debugCanScanQr] and [debugScanQr].
bool get canScanQr => debugCanScanQr ?? Platform.isAndroid;

@visibleForTesting
bool? debugCanScanQr;

@visibleForTesting
Future<String?> Function()? debugScanQr;

/// Opens the camera and returns the text of the first QR code it reads, or
/// null when the person closed it (or the camera is not allowed: the
/// scanner says so itself).
Future<String?> scanQrCode(BuildContext context) async {
  final l = AppLocalizations.of(context);
  final fake = debugScanQr;
  if (fake != null) return fake();
  try {
    final text = await AndroidBridge.scanQr(hint: l.scanQrHint, denied: l.scanQrDenied);
    return text == null || text.length > maxOfferLength ? null : text;
  } on PlatformException {
    return null;
  }
}

/// The scan button next to a field where links are pasted.
class ScanQrButton extends StatelessWidget {
  const ScanQrButton({super.key, required this.onScanned, this.enabled = true});
  final ValueChanged<String> onScanned;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return OutlinedButton.icon(
      key: const Key('scan-qr'),
      onPressed: !enabled
          ? null
          : () async {
              final text = await scanQrCode(context);
              if (text != null && text.trim().isNotEmpty) onScanned(text.trim());
            },
      icon: const Icon(Icons.qr_code_scanner_rounded, size: 18),
      label: Text(l.scanQr),
    );
  }
}

/// What a scanned code means where own routes are added: a relay's link
/// opens the connect step (the person presses Connect there), routes and a
/// subscription go to [add]; otherwise the words to show. Nothing is added
/// for a code that holds something else or something stored already.
Future<String?> handleScanned(
  BuildContext context,
  AppState state,
  LocaleController locale,
  String text, {
  required Future<void> Function(String text) add,
}) async {
  final l = AppLocalizations.of(context);
  final LinkOffer? offer;
  try {
    offer = await state.readLink(text);
  } on CoreException catch (e) {
    // The service could not say what the code is: not the code's fault.
    return errorText(l, e.code, e.message);
  } on Object {
    return l.scanNotALink;
  }
  if (!context.mounted) return null;
  if (offer == null) {
    // A relay's link on a device that has a relay already: maybe another
    // one's, so not "added already".
    if (enrollOffer(text) != null) {
      return '${l.linkEnrolledTitle}. ${l.linkEnrolledBody(serverHost(state.enrollment.panelBase))}';
    }
    return looksLikeLinks(text) ? l.scanAlreadyAdded : l.scanNotALink;
  }
  if (offer.kind == OfferKind.enroll) {
    await openConnectStep(context, state, locale, offer);
    return null;
  }
  await add(offer.text);
  return null;
}

/// The connect step with a relay's link filled in.
Future<void> openConnectStep(BuildContext context, AppState state, LocaleController locale, LinkOffer offer) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => Scaffold(
          body: SafeArea(
            child: OnboardingScreen(state: state, locale: locale, startAtCode: true, link: offer.enroll),
          ),
        ),
      ),
    );
