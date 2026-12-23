import 'package:material_ui/material_ui.dart';

import '../core/app_info.dart' show appName;
import '../core/app_state.dart';
import '../core/core_client.dart' show CoreException;
import '../core/feedback.dart';
import '../core/locale_controller.dart';
import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'dialogs.dart';
import 'feedback.dart' show cleanLog, showLogText;

/// Crash reports (ProAnima Brand `stat-crash`, `fb-crash`).
///
/// The core keeps a report of each crash of its own (core/crashreport) and
/// counts them in its state. The app looks at them when that number changes
/// and does what `crash_reports` says: "ask" (the default) shows one question
/// per report, with the report itself a press away; "always" sends it;
/// "never" removes it. A report goes the way of a feedback form: through
/// ProAnima Hub, the log cleaned of names and addresses before anyone sees
/// it, with the screen named `crash`. It never depends on the statistics
/// consent.
///
/// A report the person closed without an answer, or one that could not be
/// sent, stays with the core: the app asks again at its next start, not
/// again in this one.
class CrashReportFlow {
  CrashReportFlow(this.state, this.locale);

  final AppState state;
  final LocaleController locale;

  /// Reports already asked about, sent or tried in this run of the app.
  final _handled = <String>{};

  /// The reports last looked at (their count and the newest id): the list
  /// is read only when that changes, not on every refresh of the state. The
  /// id tells a new crash apart once the core keeps its most, five.
  String _lastKey = '';
  bool _busy = false;

  /// The core said the reports are an administrator's: this user's app
  /// leaves them to one.
  bool _notOurs = false;

  /// Reads of a report that failed, by id: after [_maxFailures] it is left
  /// alone in this run, not read again on every refresh.
  final _failures = <String, int>{};
  static const _maxFailures = 3;

  /// Looks at the reports if the core counts [count], the newest [newest],
  /// and that is new. [context] is under the app's navigator (the shell).
  Future<void> look(BuildContext context, int count, [String newest = '']) async {
    if (count == 0) {
      _lastKey = '';
      return;
    }
    final key = '$count/$newest';
    if (_busy || _notOurs || key == _lastKey) return;
    _busy = true;
    _lastKey = key;
    try {
      for (final report in await state.core.crashReports()) {
        if (_handled.contains(report.id)) continue;
        if (locale.crashReports == 'never') {
          _handled.add(report.id);
          await _remove(report.id);
          continue;
        }
        // Marked once read: a report the core could not give is tried again,
        // a few times.
        final ({String id, String text}) read;
        try {
          read = await _read(report.id);
        } on Object {
          final n = (_failures[report.id] ?? 0) + 1;
          _failures[report.id] = n;
          if (n >= _maxFailures) _handled.add(report.id);
          _lastKey = '';
          continue;
        }
        _handled.add(report.id);
        if (!context.mounted) return;
        if (locale.crashReports == 'always') {
          await _send(context, read, quiet: true);
        } else {
          await _ask(context, read);
        }
      }
    } on CoreException catch (e) {
      if (e.code == 'admin_required') {
        _notOurs = true;
      } else {
        _lastKey = '';
      }
    } on Object {
      // The core did not answer: the next change of the state tries again.
      _lastKey = '';
    } finally {
      _busy = false;
    }
  }

  Future<({String id, String text})> _read(String id) async {
    final report = await state.core.crashReport(id);
    return (id: id, text: cleanLog(state, report.text));
  }

  Future<void> _remove(String id) async {
    try {
      await state.core.removeCrashReport(id);
    } on Object {
      // Gone already, or the core is away: it is asked about again later.
    }
  }

  Future<void> _ask(BuildContext context, ({String id, String text}) report) async {
    final answer = await showPaDialog<String>(
      context: context,
      builder: (context) {
        final l = AppLocalizations.of(context);
        return AlertDialog(
          key: const Key('crash-report'),
          title: Text(l.crashTitle(appName)),
          scrollable: true,
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(l.crashBody),
                const SizedBox(height: 10),
                Text(l.feedbackLogCleaned, style: TextStyle(color: Pa.muted, fontSize: 13, height: 1.4)),
                const SizedBox(height: 6),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    key: const Key('crash-show'),
                    style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 4)),
                    onPressed: () => showLogText(context, l.crashReportView, report.text, fromEnd: false),
                    child: Text(l.crashShow),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              key: const Key('crash-skip'),
              onPressed: () => Navigator.of(context).pop('skip'),
              child: Text(l.crashSkip),
            ),
            FilledButton(
              key: const Key('crash-send'),
              onPressed: () => Navigator.of(context).pop('send'),
              child: Text(l.crashSend),
            ),
          ],
        );
      },
    );
    if (!context.mounted) return;
    switch (answer) {
      case 'send':
        await _send(context, report);
      case 'skip':
        await _remove(report.id);
      default:
      // Closed without an answer: asked again at the next start.
    }
  }

  Future<void> _send(BuildContext context, ({String id, String text}) report, {bool quiet = false}) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final l = AppLocalizations.of(context);
    final meta = FeedbackMeta.current(
      channel: state.settings.updateChannel,
      lang: Localizations.localeOf(context).languageCode,
      screen: 'crash',
    );
    try {
      final number = await state.feedback.send(
        FeedbackReport(message: crashMessage(report.text), meta: meta, log: report.text),
      );
      await _remove(report.id);
      messenger?.showSnackBar(SnackBar(content: Text(l.crashReportSent(number))));
    } on FeedbackException {
      // Kept with the core; offered again at the next start.
      if (!quiet) messenger?.showSnackBar(SnackBar(content: Text(l.crashReportFailed)));
    }
  }
}

/// The message of a crash report, for the studio: the first line of the
/// runtime's output says what broke ("panic: ...", "fatal error: ...").
String crashMessage(String report) {
  for (final line in report.split('\n')) {
    final text = line.trim();
    if (text.startsWith('panic:') || text.startsWith('fatal error:')) {
      return 'Crash report: the core stopped. $text';
    }
  }
  return 'Crash report: the core stopped with an error.';
}
