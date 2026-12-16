import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart';
import '../core/app_state.dart';
import '../core/feedback.dart';
import '../l10n/app_localizations.dart';
import '../theme/theme.dart' show fontMono, fontMonoFallback;
import '../theme/tokens.dart';
import 'common.dart';
import 'dialogs.dart';

/// The boundary around the app's window ([NearspanApp] puts it there): what
/// "Attach a screenshot" takes. Only the app's own window, never the screen.
final appScreenKey = GlobalKey(debugLabel: 'app-screen');

/// A PNG of the app's window as it is now; null when there is none.
Future<Uint8List?> captureAppScreen() async {
  final boundary = appScreenKey.currentContext?.findRenderObject();
  if (boundary is! RenderRepaintBoundary || !boundary.hasSize) return null;
  try {
    final image = await boundary.toImage();
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data?.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  } on Object {
    return null;
  }
}

/// Opens the feedback form (ProAnima Brand, `fb-entry`). [screen] names the
/// screen it was opened from, in English; the window is taken as it is now,
/// before the form covers it, and goes only if the person ticks it.
Future<void> openFeedback(BuildContext context, AppState state, {required String screen}) {
  final screenshot = captureAppScreen();
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => FeedbackPage(state: state, screen: screen, screenshot: screenshot),
    ),
  );
}

/// The one feedback form (`fb-form`): the text (required), a reply address
/// (optional), the log and a screenshot by ticks the person sees, and what
/// else goes with them (`fb-meta`). It sends only on Send (`fb-explicit`),
/// whatever the statistics answer; it shows the Hub's number when the
/// message went, and keeps the text with a retry when it did not
/// (`fb-result`).
class FeedbackPage extends StatefulWidget {
  const FeedbackPage({super.key, required this.state, required this.screen, this.screenshot});
  final AppState state;
  final String screen;
  final Future<Uint8List?>? screenshot;

  @override
  State<FeedbackPage> createState() => _FeedbackPageState();
}

/// What was typed and not sent: back in the form when it opens again.
({String message, String email})? _draft;

/// Forgets the text not sent (tests start each form empty).
@visibleForTesting
void clearFeedbackDraft() => _draft = null;

class _FeedbackPageState extends State<FeedbackPage> {
  late final _message = TextEditingController(text: _draft?.message ?? '');
  late final _email = TextEditingController(text: _draft?.email ?? '');
  late final Future<String?> _log = _readLog();
  Uint8List? _screenshot;
  bool _attachLog = true;
  bool _attachScreenshot = false;
  bool _sending = false;
  bool _emailInvalid = false;
  bool _failed = false;
  String? _sentId;

  @override
  void initState() {
    super.initState();
    _message.addListener(_changed);
    _email.addListener(_changed);
    widget.screenshot?.then((png) {
      if (mounted) setState(() => _screenshot = png);
    });
  }

  @override
  void dispose() {
    _message.dispose();
    _email.dispose();
    super.dispose();
  }

  void _changed() {
    if (_sentId == null) _draft = (message: _message.text, email: _email.text);
    setState(() => _emailInvalid = false);
  }

  /// The core's log, cleaned before anyone sees it; null when the core does
  /// not answer.
  Future<String?> _readLog() async {
    try {
      return cleanLog(widget.state, await widget.state.core.debugLog());
    } on Object {
      return null;
    }
  }

  FeedbackMeta _meta(BuildContext context) => FeedbackMeta.current(
    channel: widget.state.settings.updateChannel,
    lang: Localizations.localeOf(context).languageCode,
    screen: widget.screen,
  );

  Future<void> _send() async {
    final email = _email.text.trim();
    if (email.isNotEmpty && !looksLikeEmail(email)) {
      setState(() => _emailInvalid = true);
      return;
    }
    final meta = _meta(context);
    setState(() {
      _sending = true;
      _failed = false;
    });
    final log = _attachLog ? await _log : null;
    try {
      final id = await widget.state.feedback.send(
        FeedbackReport(
          message: _message.text.trim(),
          email: email,
          meta: meta,
          screenshot: _attachScreenshot ? _screenshot : null,
          log: log,
        ),
      );
      _draft = null;
      if (mounted) setState(() => _sentId = id);
    } on FeedbackException catch (e) {
      if (!mounted) return;
      setState(() {
        _emailInvalid = e.code == 'feedback.email_invalid';
        _failed = !_emailInvalid;
      });
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final sent = _sentId;
    return Scaffold(
      appBar: AppBar(backgroundColor: Pa.bg, title: Text(l.feedbackTitle)),
      body: Scrollbar(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: sent == null ? _form(context, l) : _done(context, l, sent),
            ),
          ),
        ),
      ),
    );
  }

  Widget _done(BuildContext context, AppLocalizations l, String id) => PaCard(
    key: const Key('feedback-sent'),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.check_circle_rounded, color: Pa.success),
            const SizedBox(width: 12),
            Expanded(
              child: SelectableText(l.feedbackSent(id), style: TextStyle(color: Pa.text, fontSize: 15, height: 1.45)),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: FilledButton(onPressed: () => Navigator.of(context).maybePop(), child: Text(l.close)),
        ),
      ],
    ),
  );

  Widget _form(BuildContext context, AppLocalizations l) {
    final canSend = _message.text.trim().isNotEmpty && !_sending;
    final hint = TextStyle(color: Pa.muted, fontSize: 13, height: 1.4);
    return PaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const Key('feedback-message'),
            controller: _message,
            enabled: !_sending,
            minLines: 5,
            maxLines: 12,
            maxLength: feedbackMaxMessage,
            maxLengthEnforcement: MaxLengthEnforcement.enforced,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: l.feedbackMessageLabel,
              hintText: l.feedbackMessage,
              hintMaxLines: 2,
              alignLabelWithHint: true,
              counterText: '',
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('feedback-email'),
            controller: _email,
            enabled: !_sending,
            keyboardType: TextInputType.emailAddress,
            autocorrect: false,
            maxLength: 254,
            decoration: InputDecoration(
              labelText: l.feedbackEmail,
              counterText: '',
              errorText: _emailInvalid ? l.feedbackEmailInvalid : null,
            ),
          ),
          const SizedBox(height: 8),
          FutureBuilder<String?>(
            future: _log,
            builder: (context, snap) {
              final log = snap.data;
              final done = snap.connectionState == ConnectionState.done;
              final ready = done && log != null && log.isNotEmpty;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [
                      _Tick(
                        key: const Key('feedback-log'),
                        value: _attachLog && ready,
                        label: l.feedbackLog,
                        onChanged: ready && !_sending ? (v) => setState(() => _attachLog = v) : null,
                      ),
                      if (ready)
                        TextButton(
                          key: const Key('feedback-show-log'),
                          onPressed: () => showLogText(context, l.debugLogTitle, log),
                          child: Text(l.showLog),
                        ),
                    ],
                  ),
                  // A greyed tick says why: the service did not give its log.
                  if (done && !ready)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 12, bottom: 4),
                      child: Text(
                        l.feedbackLogUnavailable,
                        key: const Key('feedback-log-unavailable'),
                        style: TextStyle(color: Pa.warning, fontSize: 13, height: 1.4),
                      ),
                    ),
                ],
              );
            },
          ),
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 12, bottom: 4),
            child: Text(l.feedbackLogCleaned, style: hint),
          ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            children: [
              _Tick(
                key: const Key('feedback-screenshot'),
                value: _attachScreenshot && _screenshot != null,
                label: l.feedbackScreenshot,
                onChanged: _screenshot != null && !_sending ? (v) => setState(() => _attachScreenshot = v) : null,
              ),
              if (_screenshot case final png?)
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Image.memory(png, height: 56, fit: BoxFit.contain, gaplessPlayback: true),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Pa.well,
              borderRadius: BorderRadius.circular(Pa.radiusControl),
              border: Border.all(color: Pa.line),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.feedbackMeta, style: hint),
                const SizedBox(height: 4),
                SelectableText(
                  readableMeta(_meta(context)),
                  key: const Key('feedback-meta'),
                  style: TextStyle(color: Pa.text2, fontSize: 12.5, height: 1.4),
                ),
              ],
            ),
          ),
          if (_failed) ...[
            const SizedBox(height: 14),
            Container(
              key: const Key('feedback-failed'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Pa.criticalSurface,
                borderRadius: BorderRadius.circular(Pa.radiusControl),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline_rounded, color: Pa.critical),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SelectableText(
                      '${l.feedbackFailed}\n${l.feedbackFallback(appContact)}',
                      style: TextStyle(color: Pa.text, fontSize: 14, height: 1.45),
                    ),
                  ),
                ],
              ),
            ),
          ],
          const SizedBox(height: 16),
          // A greyed Send says what it waits for.
          Wrap(
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 6,
            children: [
              if (_message.text.trim().isEmpty)
                Text(l.feedbackSendHint, key: const Key('feedback-send-hint'), style: hint),
              FilledButton.icon(
                key: const Key('feedback-send'),
                onPressed: canSend ? _send : null,
                icon: _sending
                    ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.send_rounded, size: 18),
                label: Text(l.feedbackSend),
              ),
            ],
          ),
        ],
      ),
    );
  }

}

/// [raw] (a log of the core) with the names of this computer, its user and
/// the device, the user's folders, addresses and secrets taken out
/// ([scrubLog]): what a person sees and what is sent.
String cleanLog(AppState state, String raw) {
  final device = state.status?.deviceName ?? '';
  final account = state.windowsAccount.split(r'\');
  final privacy = LogPrivacy.ofThisDevice(deviceName: device);
  return scrubLog(
    raw,
    LogPrivacy(
      computer: [...privacy.computer, if (account.length > 1) account.first],
      users: [...privacy.users, account.last],
      folders: privacy.folders,
    ),
  );
}

/// A log exactly as it would go, under [title]; it opens at its end (the
/// newest lines), or at its start with [fromEnd] false.
Future<void> showLogText(BuildContext context, String title, String log, {bool fromEnd = true}) => showPaDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: SizedBox(
      width: 720,
      height: 480,
      child: Scrollbar(
        child: SingleChildScrollView(
          reverse: fromEnd,
          // A log reads left to right in every language.
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: SelectableText(
              log,
              style: TextStyle(
                fontFamily: fontMono,
                fontFamilyFallback: fontMonoFallback,
                fontSize: 11.5,
                color: Pa.text2,
                height: 1.35,
              ),
            ),
          ),
        ),
      ),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(AppLocalizations.of(context).close)),
    ],
  ),
);

/// What goes with a message, as a person reads it: "Nearspan 0.4.0 (18) ·
/// Windows 11 Pro · x64 · ru · settings". The same values as [FeedbackMeta]
/// sends, only the system said by its name rather than as Dart reports it.
String readableMeta(FeedbackMeta meta) =>
    ['Nearspan ${meta.version}', readableSystem(meta.os), meta.arch, meta.lang, meta.screen]
        .where((v) => v.trim().isNotEmpty)
        .join(' · ');

/// `windows "Microsoft Windows 11 Pro" 10.0 (Build 22621)` reads "Windows 11
/// Pro"; a system without a product name in quotes reads "Android 14".
String readableSystem(String os) {
  final quoted = RegExp(r'"([^"]+)"').firstMatch(os)?.group(1)?.trim();
  if (quoted != null && quoted.isNotEmpty) {
    // Windows names itself with the vendor first, in the system's language.
    final at = quoted.indexOf('Windows');
    return at > 0 ? quoted.substring(at) : quoted;
  }
  final cut = os.indexOf(' ');
  final name = cut < 0 ? os : os.substring(0, cut);
  final version = cut < 0 ? '' : os.substring(cut + 1).trim();
  final pretty = switch (name) {
    'windows' => 'Windows',
    'android' => 'Android',
    'ios' => 'iOS',
    'macos' => 'macOS',
    'linux' => 'Linux',
    _ => name,
  };
  return version.isEmpty ? pretty : '$pretty $version';
}

/// A checkbox with its label, the whole row a tap target.
class _Tick extends StatelessWidget {
  const _Tick({super.key, required this.value, required this.label, required this.onChanged});
  final bool value;
  final String label;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final onChanged = this.onChanged;
    return InkWell(
      borderRadius: BorderRadius.circular(Pa.radiusControl),
      onTap: onChanged == null ? null : () => onChanged(!value),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(end: 8),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Checkbox(value: value, onChanged: onChanged == null ? null : (v) => onChanged(v ?? false)),
            Flexible(
              child: Text(label, style: TextStyle(color: onChanged == null ? Pa.off : Pa.text, fontSize: 14)),
            ),
          ],
        ),
      ),
    );
  }
}
