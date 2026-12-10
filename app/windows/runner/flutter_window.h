#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <shellapi.h>

#include <memory>
#include <string>
#include <vector>

#include "win32_window.h"

// The second instance of the app asks the first to show its window.
constexpr const wchar_t kShowWindowMessage[] = L"NearspanShowWindow";

// WM_COPYDATA tag of a nearspan: link (UTF-8) that a second instance hands
// to the running window ("NSLK").
constexpr ULONG_PTR kLinkCopyData = 0x4E534C4B;

// A window that hosts a Flutter view and the tray icon. The × button and
// Alt+F4 hide it to the tray (the VPN does not depend on the window); a
// plain WM_CLOSE (the installer, "Quit" in the tray menu) still closes it.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  // |start_hidden|: started at sign-in, the window stays in the tray.
  // |link|: the nearspan: link the app was started with, or empty.
  FlutterWindow(const flutter::DartProject& project, bool start_hidden, std::string link = std::string());
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  struct TrayItem {
    int id = 0;
    std::wstring label;
    bool enabled = true;
    bool separator = false;
    bool bold = false;
  };

  void HandleTrayCall(const flutter::MethodCall<flutter::EncodableValue>& call,
                      std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  void UpdateTray(const flutter::EncodableMap& args);
  // Loads the icon of |state| drawn for the taskbar's current theme; keeps
  // the old one if the file cannot be read.
  bool LoadTrayIcon(const std::wstring& state);
  void AddTrayIcon();
  void RemoveTrayIcon();
  void ShowTrayMenu();
  void RestoreWindow();
  // "nearspan/links": the app takes the link it was started with ("take"),
  // then gets every later one as it comes ("link").
  void HandleLinksCall(const flutter::MethodCall<flutter::EncodableValue>& call,
                       std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  // A nearspan: link for the app, from a second instance; anything else is
  // dropped. The window comes forward.
  void OpenLink(const std::string& link);
  // Tells the app whether anyone can see the window (not hidden in the tray,
  // not minimised): unseen, it stops asking the core for the screens' data.
  void ReportVisible(bool visible);

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> tray_channel_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> links_channel_;
  // A link the app has not taken yet; once it has (links_ready_), links go
  // to it at once.
  std::string pending_link_;
  bool links_ready_ = false;
  bool start_hidden_ = false;

  // The title bar's mode as the app chose it: -1 not yet (the system's), 0
  // light, 1 dark.
  int frame_dark_ = -1;
  void ApplyFrame();
  bool reported_visible_ = true;
  bool tray_added_ = false;
  std::wstring tray_state_;
  // The loaded icon is the one for a light taskbar (a dark mark).
  bool tray_light_ = false;
  std::wstring tray_tooltip_;
  HICON tray_icon_ = nullptr;
  std::vector<TrayItem> tray_menu_;
  UINT taskbar_created_ = 0;
  UINT show_window_ = 0;
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
