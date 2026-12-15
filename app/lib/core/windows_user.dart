import 'dart:ffi';
import 'dart:io';

typedef _HandleNative = IntPtr Function();
typedef _Handle = int Function();
typedef _OpenProcessTokenNative = Int32 Function(IntPtr, Uint32, Pointer<IntPtr>);
typedef _OpenProcessToken = int Function(int, int, Pointer<IntPtr>);
typedef _GetTokenInformationNative = Int32 Function(IntPtr, Int32, Pointer<Void>, Uint32, Pointer<Uint32>);
typedef _GetTokenInformation = int Function(int, int, Pointer<Void>, int, Pointer<Uint32>);
typedef _ConvertSidNative = Int32 Function(Pointer<Void>, Pointer<Pointer<Uint16>>);
typedef _ConvertSid = int Function(Pointer<Void>, Pointer<Pointer<Uint16>>);
typedef _LocalAllocNative = Pointer<Void> Function(Uint32, IntPtr);
typedef _LocalAlloc = Pointer<Void> Function(int, int);
typedef _LocalFreeNative = Pointer<Void> Function(Pointer<Void>);
typedef _LocalFree = Pointer<Void> Function(Pointer<Void>);
typedef _CloseHandleNative = Int32 Function(IntPtr);
typedef _CloseHandle = int Function(int);

/// The shape of a SID as Windows writes it; nothing else goes into a path.
final _sidPattern = RegExp(r'^S-1-[0-9]+(-[0-9]+){1,15}$');

String? _sid;
bool _looked = false;

/// The SID of the Windows account this app runs as ("S-1-5-21-..."), from
/// its own process token (advapi32: OpenProcessToken, GetTokenInformation
/// TokenUser, ConvertSidToStringSidW). The installed service names the
/// user's access file by it. Null off Windows or when it cannot be had.
/// Asked once: an account does not change while the app runs.
String? windowsUserSid() {
  if (!Platform.isWindows) return null;
  if (!_looked) {
    _looked = true;
    try {
      final sid = _currentUserSid();
      _sid = sid != null && _sidPattern.hasMatch(sid) ? sid : null;
    } on Object {
      _sid = null;
    }
  }
  return _sid;
}

String? _currentUserSid() {
  final kernel32 = DynamicLibrary.open('kernel32.dll');
  final advapi32 = DynamicLibrary.open('advapi32.dll');
  final currentProcess = kernel32.lookupFunction<_HandleNative, _Handle>('GetCurrentProcess');
  final closeHandle = kernel32.lookupFunction<_CloseHandleNative, _CloseHandle>('CloseHandle');
  final localAlloc = kernel32.lookupFunction<_LocalAllocNative, _LocalAlloc>('LocalAlloc');
  final localFree = kernel32.lookupFunction<_LocalFreeNative, _LocalFree>('LocalFree');
  final openProcessToken = advapi32.lookupFunction<_OpenProcessTokenNative, _OpenProcessToken>('OpenProcessToken');
  final tokenInformation = advapi32.lookupFunction<_GetTokenInformationNative, _GetTokenInformation>(
    'GetTokenInformation',
  );
  final convertSid = advapi32.lookupFunction<_ConvertSidNative, _ConvertSid>('ConvertSidToStringSidW');

  const tokenQuery = 0x0008; // TOKEN_QUERY
  const tokenUser = 1; // TokenUser
  const zeroed = 0x0040; // LPTR: fixed, zero-initialised memory

  // Memory from LocalAlloc: no allocator package is needed for so little.
  final handle = localAlloc(zeroed, sizeOf<IntPtr>()).cast<IntPtr>();
  final size = localAlloc(zeroed, sizeOf<Uint32>()).cast<Uint32>();
  final text = localAlloc(zeroed, sizeOf<IntPtr>()).cast<Pointer<Uint16>>();
  var info = nullptr.cast<Void>();
  try {
    if (handle == nullptr || size == nullptr || text == nullptr) return null;
    if (openProcessToken(currentProcess(), tokenQuery, handle) == 0) return null;
    final token = handle.value;
    try {
      // The first call says how large TOKEN_USER is.
      tokenInformation(token, tokenUser, nullptr, 0, size);
      if (size.value == 0 || size.value > 4096) return null;
      info = localAlloc(zeroed, size.value);
      if (info == nullptr || tokenInformation(token, tokenUser, info, size.value, size) == 0) return null;
      // TOKEN_USER starts with SID_AND_ATTRIBUTES, which starts with the SID.
      final sid = info.cast<Pointer<Void>>().value;
      if (convertSid(sid, text) == 0 || text.value == nullptr) return null;
      try {
        return _utf16(text.value);
      } finally {
        localFree(text.value.cast());
      }
    } finally {
      closeHandle(token);
    }
  } finally {
    for (final p in [handle.cast<Void>(), size.cast<Void>(), text.cast<Void>(), info]) {
      if (p != nullptr) localFree(p);
    }
  }
}

String _utf16(Pointer<Uint16> p) {
  final units = <int>[];
  for (var i = 0; i < 256; i++) {
    final c = p[i];
    if (c == 0) break;
    units.add(c);
  }
  return String.fromCharCodes(units);
}
