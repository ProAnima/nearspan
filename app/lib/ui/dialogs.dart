import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../theme/tokens.dart';
import 'common.dart' show layoutWidth;

/// Shows a window over the screen the way the brand asks (rules `dlg-*`):
/// a click or a tap outside it does nothing, so nothing typed into it is
/// lost by a slip of the mouse; Esc and Back still close it. Use it in
/// place of [showDialog] for every window of the app.
Future<T?> showPaDialog<T>({required BuildContext context, required WidgetBuilder builder}) {
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push<T>(
    PaDialogRoute<T>(
      context: context,
      builder: builder,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      barrierColor: DialogTheme.of(context).barrierColor ?? Theme.of(context).dialogTheme.barrierColor ?? Colors.black54,
    ),
  );
}

/// A dialog route whose barrier ignores taps. The route stays
/// barrier-dismissible on purpose: that is what lets Esc close it (through
/// the route's dismiss action, which asks [PopScope] first). A barrier that
/// is not dismissible would also beep at every tap outside.
class PaDialogRoute<T> extends DialogRoute<T> {
  PaDialogRoute({required super.context, required super.builder, super.themes, super.barrierColor})
    : super(barrierDismissible: true, traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);

  @override
  Widget buildModalBarrier() {
    final color = barrierColor;
    if (color == null || color.a == 0 || offstage) {
      return ModalBarrier(onDismiss: _ignore, semanticsLabel: barrierLabel, barrierSemanticsDismissible: false);
    }
    return AnimatedModalBarrier(
      color: animation!.drive(
        ColorTween(begin: color.withValues(alpha: 0), end: color).chain(CurveTween(curve: barrierCurve)),
      ),
      onDismiss: _ignore,
      semanticsLabel: barrierLabel,
      barrierSemanticsDismissible: false,
    );
  }

  static void _ignore() {}
}

/// Keeps what was typed into a window or a page: when [dirty] says there is
/// unsaved input, Esc, Back and the close arrow ask before closing (rule
/// `dlg-keep`); with nothing changed they close at once. [dirty] is asked at
/// the moment of closing, so fields need not rebuild the window to keep it
/// current. The window's own Cancel or Close button is a plain no and closes
/// at once: it calls [Navigator.pop], which does not ask.
class UnsavedGuard extends StatelessWidget {
  const UnsavedGuard({super.key, required this.dirty, required this.child});

  final bool Function() dirty;
  final Widget child;

  @override
  Widget build(BuildContext context) => PopScope<Object?>(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      if (dirty() && !await confirmDiscard(context)) return;
      if (context.mounted) Navigator.of(context).pop();
    },
    child: child,
  );
}

/// "Close without saving?", in the brand's shared words (`dialog.unsaved.*`).
/// The safe answer, keep editing, has the focus. True to throw the input away.
Future<bool> confirmDiscard(BuildContext context) async {
  final l = AppLocalizations.of(context);
  return await showPaDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          key: const Key('unsaved-dialog'),
          backgroundColor: Pa.card,
          title: Text(l.dialogUnsavedTitle),
          scrollable: true,
          content: Text(l.dialogUnsavedBody),
          actions: [
            TextButton(
              key: const Key('unsaved-discard'),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l.dialogUnsavedDiscard),
            ),
            FilledButton(
              key: const Key('unsaved-keep'),
              autofocus: true,
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l.dialogUnsavedKeep),
            ),
          ],
        ),
      ) ??
      false;
}

/// The paddings of a window with a form or a list. On a phone it takes
/// nearly the whole width; heading, fields and buttons keep one edge, and
/// what scrolls stops short of the buttons.
class FormPadding {
  FormPadding.of(BuildContext context) : _narrow = layoutWidth(context) < 600;
  final bool _narrow;

  double get _side => _narrow ? 16 : 24;

  /// From the window to the screen's edge.
  EdgeInsets get inset => EdgeInsets.symmetric(horizontal: _narrow ? 12 : 40, vertical: 24);
  EdgeInsets get title => EdgeInsets.fromLTRB(_side, _narrow ? 18 : 22, _side, 0);
  EdgeInsets get content => EdgeInsets.fromLTRB(_side, 14, _side, 0);
  EdgeInsets get actions => EdgeInsets.fromLTRB(_side, 14, _side, _narrow ? 14 : 20);
}
