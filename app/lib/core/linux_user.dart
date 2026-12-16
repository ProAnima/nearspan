import 'dart:ffi';
import 'dart:io';

int? _uid;
bool _looked = false;

/// The id of the Linux user this app runs as, from libc's getuid(). The
/// installed service names the user's access file by it
/// (`/run/nearspan/access/<uid>.json`). Null off Linux. Asked once: a user
/// does not change while the app runs.
int? linuxUserId() {
  if (!Platform.isLinux) return null;
  if (!_looked) {
    _looked = true;
    try {
      final getuid = DynamicLibrary.process().lookupFunction<Uint32 Function(), int Function()>('getuid');
      _uid = getuid();
    } on Object {
      _uid = null;
    }
  }
  return _uid;
}

/// The access file the Linux service gives user [uid].
String linuxAccessFile(int uid) => '/run/nearspan/access/$uid.json';
