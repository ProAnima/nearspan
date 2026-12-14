import 'package:material_ui/material_ui.dart';

import '../core/android_bridge.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';

/// How the app reaches the system's notification permission; tests pass
/// their own.
class NotificationAccess {
  const NotificationAccess({required this.state, required this.request, required this.decline, this.openSettings});

  /// 'granted', 'ask' while the app has not asked yet, or 'off' once it has
  /// and the answer was no.
  final Future<String> Function() state;

  /// The system's own question; true when notifications are allowed.
  final Future<bool> Function() request;

  /// Remembers that the person went on without notifications.
  final Future<void> Function() decline;

  /// Opens the app's notification settings in the system.
  final Future<void> Function()? openSettings;

  static const android = NotificationAccess(
    state: AndroidBridge.notifications,
    request: AndroidBridge.requestNotifications,
    decline: AndroidBridge.declineNotifications,
    openSettings: AndroidBridge.openNotificationSettings,
  );
}

/// Asks for notifications when they are first needed: the first time the
/// person connects, which starts the VPN and its ongoing notification
/// (ProAnima Brand rule sys-ntf-permission). The app explains first; only
/// "Allow notifications" brings the system's question, and "No thanks" is
/// remembered. Closed without an answer (Back, Esc) nothing is remembered:
/// the next connect explains again. The switch in Settings
/// ([NotificationSwitch]) turns them on later. Without notifications the VPN
/// works the same, and nothing here stops the connect: a failure of the
/// platform side is only logged.
Future<void> askNotificationsOnce(
  BuildContext context, {
  NotificationAccess access = NotificationAccess.android,
}) async {
  try {
    if (await access.state() != 'ask' || !context.mounted) return;
    // A tap outside does nothing (brand rule dlg-outside).
    final go = await showPaDialog<bool>(context: context, builder: (_) => const NotificationPrompt());
    if (go == true) {
      await access.request();
    } else if (go == false) {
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
    // A phone: the window takes nearly the whole width, so the title keeps
    // its words whole at a large font.
    final phone = MediaQuery.sizeOf(context).width < 600;
    return Dialog(
      backgroundColor: Pa.card,
      insetPadding: phone
          ? const EdgeInsets.symmetric(horizontal: 16, vertical: 24)
          : const EdgeInsets.symmetric(horizontal: 40, vertical: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Pa.radiusCard),
        side: BorderSide(color: Pa.line),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(phone ? 20 : 24, 24, phone ? 20 : 24, 20),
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
              const SizedBox(height: 8),
              Text(l.notifyAskLater, style: TextStyle(color: Pa.muted, fontSize: 13, height: 1.45)),
              const SizedBox(height: 22),
              LayoutBuilder(
                builder: (context, c) {
                  final allow = FilledButton(
                    key: const Key('notify-continue'),
                    autofocus: true,
                    onPressed: () => Navigator.of(context).pop(true),
                    child: Text(l.notifyAllow, textAlign: TextAlign.center),
                  );
                  final skip = TextButton(
                    key: const Key('notify-skip'),
                    onPressed: () => Navigator.of(context).pop(false),
                    child: Text(l.notifyNoThanks, textAlign: TextAlign.center),
                  );
                  // Side by side where both fit; otherwise one above the
                  // other, each as wide as the window.
                  if (layoutWidth(context, c.maxWidth) < 400) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [allow, const SizedBox(height: 8), skip],
                    );
                  }
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Flexible(child: skip),
                      const SizedBox(width: 10),
                      Flexible(child: allow),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Android, Settings → Connection: the notification shown while the VPN
/// runs. Off, the switch asks the system (when the app has not asked yet)
/// or opens the app's notification settings, where Android keeps the
/// answer; on, it opens them too, as only the system turns it off. The
/// state is read again when the person comes back to the app.
class NotificationSwitch extends StatefulWidget {
  const NotificationSwitch({super.key, this.access = NotificationAccess.android});
  final NotificationAccess access;

  @override
  State<NotificationSwitch> createState() => _NotificationSwitchState();
}

class _NotificationSwitchState extends State<NotificationSwitch> with WidgetsBindingObserver {
  /// 'granted', 'ask' or 'off'; null until read, or when the platform side
  /// does not answer (the row is not shown then).
  String? _state;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _read();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) _read();
  }

  Future<void> _read() async {
    try {
      final now = await widget.access.state();
      if (mounted && now != _state) setState(() => _state = now);
    } on Exception catch (e) {
      debugPrint('notifications: $e');
    }
  }

  Future<void> _changed(bool on) async {
    try {
      if (on && _state == 'ask') {
        await widget.access.request();
      } else {
        await widget.access.openSettings?.call();
      }
    } on Exception catch (e) {
      debugPrint('notifications: $e');
    }
    await _read();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    if (state == null) return const SizedBox.shrink();
    final l = AppLocalizations.of(context);
    return Container(
      key: const Key('settings-notification'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Pa.line)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.notifySetting, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15)),
                const SizedBox(height: 4),
                Text(l.notifySettingBody, style: TextStyle(color: Pa.text2, fontSize: 14)),
              ],
            ),
          ),
          Switch(value: state == 'granted', onChanged: _changed),
        ],
      ),
    );
  }
}
