#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

#include <flutter_windows.h>

#include <algorithm>

#include "flutter_window.h"
#include "utils.h"

int APIENTRY wWinMain(_In_ HINSTANCE instance, _In_opt_ HINSTANCE prev,
                      _In_ wchar_t *command_line, _In_ int show_command) {
  // Attach to console when present (e.g., 'flutter run') or create a
  // new console when running with a debugger.
  if (!::AttachConsole(ATTACH_PARENT_PROCESS) && ::IsDebuggerPresent()) {
    CreateAndAttachConsole();
  }

  // Initialize COM, so that it is available for use in the library and/or
  // plugins.
  ::CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();
  // Started at sign-in (HKCU Run): stay in the tray.
  const bool start_hidden =
      std::find(command_line_arguments.begin(), command_line_arguments.end(), "--tray") !=
      command_line_arguments.end();
  // Opened with a nearspan: link (the URL protocol setup.toml registers).
  const std::string link = NearspanLinkArgument(command_line_arguments);

  // One window per user: a second start shows the running one instead, and
  // hands it the link it was opened with.
  // A development run pointed at another core (NEARSPAN_STATE) is not the
  // user's window: it neither takes that one's place nor wakes it.
  const bool development = ::GetEnvironmentVariableW(L"NEARSPAN_STATE", nullptr, 0) != 0;
  HANDLE single = development ? nullptr : ::CreateMutexW(nullptr, TRUE, L"Local\\NearspanUI");
  if (single != nullptr && ::GetLastError() == ERROR_ALREADY_EXISTS) {
    HWND running = ::FindWindowW(L"FLUTTER_RUNNER_WIN32_WINDOW", L"Nearspan");
    if (running != nullptr && !start_hidden) {
      DWORD pid = 0;
      ::GetWindowThreadProcessId(running, &pid);
      ::AllowSetForegroundWindow(pid);
      if (!link.empty()) {
        COPYDATASTRUCT data = {};
        data.dwData = kLinkCopyData;
        data.cbData = static_cast<DWORD>(link.size());
        data.lpData = const_cast<char*>(link.data());
        DWORD_PTR answer = 0;
        ::SendMessageTimeoutW(running, WM_COPYDATA, 0, reinterpret_cast<LPARAM>(&data),
                              SMTO_ABORTIFHUNG | SMTO_BLOCK, 5000, &answer);
      }
      ::PostMessageW(running, ::RegisterWindowMessageW(kShowWindowMessage), 0, 0);
    }
    if (running != nullptr) {
      ::CoUninitialize();
      return EXIT_SUCCESS;
    }
    // The other instance is still starting or closing: run anyway.
  }

  flutter::DartProject project(L"data");
  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project, start_hidden, link);
  // 1280x840 fits every main screen without scrolling (test/fit_test.dart);
  // on a smaller screen the window shrinks to the work area. Centred.
  Win32Window::Point origin(10, 10);
  Win32Window::Size size(1280, 840);
  {
    HMONITOR monitor = ::MonitorFromPoint({0, 0}, MONITOR_DEFAULTTOPRIMARY);
    MONITORINFO info = {sizeof(info)};
    if (::GetMonitorInfo(monitor, &info)) {
      // Win32Window::Create scales logical units by the monitor's DPI.
      const double scale = FlutterDesktopGetDpiForMonitor(monitor) / 96.0;
      const long work_w = static_cast<long>((info.rcWork.right - info.rcWork.left) / scale);
      const long work_h = static_cast<long>((info.rcWork.bottom - info.rcWork.top) / scale);
      const long w = std::min<long>(size.width, std::max<long>(work_w - 24, 640));
      const long h = std::min<long>(size.height, std::max<long>(work_h - 24, 480));
      size = Win32Window::Size(static_cast<unsigned int>(w), static_cast<unsigned int>(h));
      const long left = static_cast<long>(info.rcWork.left / scale) + (work_w - w) / 2;
      const long top = static_cast<long>(info.rcWork.top / scale) + (work_h - h) / 2;
      origin = Win32Window::Point(static_cast<unsigned int>(std::max<long>(left, 0)),
                                  static_cast<unsigned int>(std::max<long>(top, 0)));
    }
  }
  if (!window.Create(L"Nearspan", origin, size)) {
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  ::CoUninitialize();
  return EXIT_SUCCESS;
}
