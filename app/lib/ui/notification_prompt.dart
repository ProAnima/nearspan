import 'package:material_ui/material_ui.dart';

import '../core/android_bridge.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';

/// How the app reaches the system's notification permission; tests pass
/// their own.
class NotificationAccess {
  const NotificationAccess({required this.state, required this.request, required this.decline});

  /// 'granted', 'ask' while the app has not asked yet, or 'off' once it has
  /// and the answer was no.
  final Future<String> Function() state;

  /// The system's own question; true when notifications are allowed.
  final Future<bool> Function() request;

  /// Remembers that the person went on without notifications.
  final Future<void> Function() decline;

  static const android = NotificationAccess(
    state: AndroidBridge.notifications,
    request: AndroidBridge.requestNotifications,
    decline: AndroidBridge.declineNotifications,
  );
}

/// Asks for notifications when they are first needed: the first time the
/// person connects, which starts the VPN and its ongoing notification
/// (ProAnima Brand rule sys-ntf-permission). The app explains first; only
/// "Continue" brings the system's question. Either way it never asks again,
/// and without notifications the VPN works the same. Nothing here stops the
/// connect: a failure of the platform side is only logged.
Future<void> askNotificationsOnce(
  BuildContext context, {
  NotificationAccess access = NotificationAccess.android,
}) async {
  try {
    if (await access.state() != 'ask' || !context.mounted) return;
    final go = await showPaDialog<bool>(context: context, builder: (_) => const NotificationPrompt());
    // Closed without an answer (Back, Esc) counts as no. A tap outside does
    // nothing (brand rule dlg-outside).
    if (go == true) {
      await access.request();
    } else {
      await access.decline();
    }
  } on Exception catch (e) {
    debugPrint('notifications: $e');
  }
}

/// The explanation before the system's question, styled like the other
/// brand screens of the app (the statistics question).
class NotificationPrompt extends StatelessWidget {
  const NotificationPrompt({super.key});

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Dialog(
      backgroundColor: Pa.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Pa.radiusCard),
        side: BorderSide(color: Pa.line),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(color: Pa.accentSurface, borderRadius: BorderRadius.circular(12)),
                    child: Icon(Icons.notifications_none_rounded, color: Pa.accent),
                  ),
                  const Spacer(),
                  const BrandMark(size: 32),
                ],
              ),
              const SizedBox(height: 18),
              Text(
                l.notifyAskTitle,
                style: TextStyle(color: Pa.text, fontSize: 20, fontWeight: FontWeight.w700, height: 1.25),
              ),
              const SizedBox(height: 10),
              Text(l.notifyAskBody, style: TextStyle(color: Pa.text2, fontSize: 15, height: 1.5)),
              const SizedBox(height: 22),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.end,
                children: [
                  TextButton(
                    key: const Key('notify-skip'),
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(l.notifyAskSkip),
                  ),
                  FilledButton(
                    key: const Key('notify-continue'),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(l.notifyAskContinue),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
