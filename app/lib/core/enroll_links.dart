import 'enroll_input.dart';
import 'models.dart';

/// Links the system opens the app with: "nearspan://enroll?server=...&code=..."
/// from a relay's panel (Android: an intent of MainActivity; Windows: the URL
/// protocol the installer registers, see app/windows/runner). A link comes
/// from outside: it is read by [parseEnrollLink], and it never enrolls by
/// itself. It fills the connect step, and the person presses Connect.
class EnrollLinks {
  EnrollInput? _pending;
  bool _unreadable = false;
  final _targets = <Object>[];

  /// The link waiting for a screen to take it ([take]).
  EnrollInput? get pending => _pending;

  /// A link waits, or one could not be read: the shell has something to do.
  bool get waiting => _pending != null || _unreadable;

  /// Keeps the link the system passed for the screens; a link that is not a
  /// connection link is only noted ([takeUnreadable]).
  void open(String raw) {
    final link = parseEnrollLink(raw);
    if (link == null) {
      _unreadable = true;
    } else {
      _pending = link;
      _unreadable = false;
    }
  }

  /// The waiting link, now taken: no other screen gets it.
  EnrollInput? take() {
    final link = _pending;
    _pending = null;
    return link;
  }

  /// True once after a link that could not be read.
  bool takeUnreadable() {
    final was = _unreadable;
    _unreadable = false;
    return was;
  }

  /// The connect steps on screen, the latest last: the latest one takes a
  /// link (instead of another connect step being opened for it).
  void addTarget(Object target) => _targets.add(target);
  void removeTarget(Object target) => _targets.remove(target);
  bool get hasTarget => _targets.isNotEmpty;
  bool isTarget(Object target) => _targets.isNotEmpty && identical(_targets.last, target);
}

/// What a waiting link does on this device.
enum LinkAction {
  /// The core has not said yet whether the device is enrolled.
  wait,

  /// Not enrolled (or revoked): the link fills the connect step.
  fill,

  /// Already added to a relay: the app says so, with that relay's server,
  /// and leaves everything as it is.
  alreadyEnrolled,
}

LinkAction linkAction(CoreStatus? status, EnrollmentInfo enrollment) {
  if (status == null) return LinkAction.wait;
  if (status.enrolled && !enrollment.revoked) {
    // The server is named in the answer: wait for the enrollment to load.
    return enrollment.panelBase.isEmpty ? LinkAction.wait : LinkAction.alreadyEnrolled;
  }
  return LinkAction.fill;
}
