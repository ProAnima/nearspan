import 'dart:ffi';
import 'dart:io';

typedef _SequenceNative = Uint32 Function();
typedef _Sequence = int Function();

_Sequence? _sequence;
bool _looked = false;

/// The Windows clipboard's sequence number (GetClipboardSequenceNumber in
/// user32): it moves on every change of the clipboard, and asking for it
/// does not read the clipboard. The app reads the clipboard only when it
/// moved. Null off Windows, or when the number cannot be had (then the
/// clipboard is read as before).
int? windowsClipboardSequence() {
  if (!Platform.isWindows) return null;
  if (!_looked) {
    _looked = true;
    try {
      _sequence = DynamicLibrary.open(
        'user32.dll',
      ).lookupFunction<_SequenceNative, _Sequence>('GetClipboardSequenceNumber');
    } on Object {
      _sequence = null;
    }
  }
  try {
    final n = _sequence?.call();
    // 0: no access to the clipboard's window station.
    return n == null || n == 0 ? null : n;
  } on Object {
    return null;
  }
}
