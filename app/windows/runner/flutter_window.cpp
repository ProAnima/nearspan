#include <dwmapi.h>
#include "flutter_window.h"

#include <flutter/standard_method_codec.h>

#include <optional>

#include "flutter/generated_plugin_registrant.h"
#include "utils.h"

namespace {

constexpr UINT kTrayMessage = WM_APP + 1;
constexpr UINT kTrayId = 1;
constexpr UINT_PTR kRevealTimer = 1;
constexpr UINT_PTR kTrayTurnTimer = 2;
// The working arc turns once per this long (ProAnima Brand,
// motion.core_states.working.period), drawn in kTrayTurnFrames frames
// assets/tray/working-<n>.ico (TURN_FRAMES in make_assets.py).
constexpr UINT kTrayTurnMs = 1400;
constexpr int kTrayTurnFrames = 8;
// Started hidden but the tray never appeared (the UI failed early): show
// the window after this long, so the app is never invisible.
constexpr UINT kRevealAfterMs = 15000;
// The smallest window, in logical pixels (frame included).
constexpr int kMinWindowWidth = 400;
constexpr int kMinWindowHeight = 560;

std::wstring Widen(const std::string& utf8) {
  if (utf8.empty()) return std::wstring();
  int n = MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), nullptr, 0);
  std::wstring out(n, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, utf8.data(), static_cast<int>(utf8.size()), out.data(), n);
  return out;
}

const flutter::EncodableValue* Field(const flutter::EncodableMap& map, const char* key) {
  auto it = map.find(flutter::EncodableValue(std::string(key)));
  return it == map.end() ? nullptr : &it->second;
}

std::string StringField(const flutter::EncodableMap& map, const char* key) {
  const auto* v = Field(map, key);
  if (v == nullptr) return std::string();
  if (const auto* s = std::get_if<std::string>(v)) return *s;
  return std::string();
}

bool BoolField(const flutter::EncodableMap& map, const char* key, bool fallback) {
  const auto* v = Field(map, key);
  if (v == nullptr) return fallback;
  if (const auto* b = std::get_if<bool>(v)) return *b;
  return fallback;
}

int IntField(const flutter::EncodableMap& map, const char* key) {
  const auto* v = Field(map, key);
  if (v == nullptr) return 0;
  if (const auto* i = std::get_if<int32_t>(v)) return *i;
  if (const auto* l = std::get_if<int64_t>(v)) return static_cast<int>(*l);
  return 0;
}

// The tray icons ship as Flutter assets next to the executable
// (packaging/windows/assets/make_assets.py), named by the brand's state
// marks: <mark>.ico with a light mark for a dark taskbar, <mark>-light.ico
// with a dark mark for a light one, and the taskbar overlays in overlay\.
std::wstring TrayAssetsDir() {
  wchar_t exe[MAX_PATH];
  DWORD n = GetModuleFileNameW(nullptr, exe, MAX_PATH);
  std::wstring dir(exe, n);
  dir = dir.substr(0, dir.find_last_of(L"\\/"));
  return dir + L"\\data\\flutter_assets\\assets\\tray\\";
}

std::wstring TrayIconPath(const std::wstring& name, bool light_taskbar) {
  return TrayAssetsDir() + name + (light_taskbar ? L"-light" : L"") + L".ico";
}

std::wstring OverlayIconPath(const std::wstring& mark) {
  return TrayAssetsDir() + L"overlay\\" + mark + L".ico";
}

// A small (16 px at 100 %) icon from a file, or nullptr.
HICON LoadSmallIcon(const std::wstring& path) {
  return static_cast<HICON>(LoadImageW(nullptr, path.c_str(), IMAGE_ICON, GetSystemMetrics(SM_CXSMICON),
                                       GetSystemMetrics(SM_CYSMICON), LR_LOADFROMFILE));
}

// "Show animations in Windows" (Settings > Accessibility > Visual effects):
// with it off, the working arc stands still (ProAnima Brand, inst-motion).
bool AnimationsOn() {
  BOOL on = TRUE;
  if (!SystemParametersInfoW(SPI_GETCLIENTAREAANIMATION, 0, &on, 0)) return true;
  return on != FALSE;
}

// Whether the taskbar is light: "Choose your Windows mode" in Settings.
// Windows before 10 1903 has no such value and a dark taskbar.
bool TaskbarIsLight() {
  DWORD light = 0;
  DWORD size = sizeof(light);
  LSTATUS result = RegGetValueW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize",
                                L"SystemUsesLightTheme", RRF_RT_REG_DWORD, nullptr, &light, &size);
  return result == ERROR_SUCCESS && light != 0;
}

}  // namespace

FlutterWindow::FlutterWindow(const flutter::DartProject& project, bool start_hidden, std::string link)
    // Started in the tray, the app itself begins as not visible (main.dart).
    : project_(project), start_hidden_(start_hidden), reported_visible_(!start_hidden),
      window_seen_(!start_hidden) {
  if (IsNearspanLink(link)) pending_link_ = std::move(link);
}

FlutterWindow::~FlutterWindow() {
  StopTrayTurn();
  if (tray_icon_ != nullptr) DestroyIcon(tray_icon_);
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT frame = GetClientArea();

  // The size here must match the window dimensions to avoid unnecessary surface
  // creation / destruction in the startup path.
  flutter_controller_ = std::make_unique<flutter::FlutterViewController>(
      frame.right - frame.left, frame.bottom - frame.top, project_);
  // Ensure that basic setup of the controller was successful.
  if (!flutter_controller_->engine() || !flutter_controller_->view()) {
    return false;
  }
  RegisterPlugins(flutter_controller_->engine());
  SetChildContent(flutter_controller_->view()->GetNativeWindow());

  taskbar_created_ = RegisterWindowMessageW(L"TaskbarCreated");
  show_window_ = RegisterWindowMessageW(kShowWindowMessage);
  taskbar_button_created_ = RegisterWindowMessageW(L"TaskbarButtonCreated");
  // Explorer's message still arrives if the app ever runs elevated.
  if (taskbar_button_created_ != 0) {
    ChangeWindowMessageFilterEx(GetHandle(), taskbar_button_created_, MSGFLT_ALLOW, nullptr);
  }
  tray_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "nearspan/tray",
      &flutter::StandardMethodCodec::GetInstance());
  tray_channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    HandleTrayCall(call, std::move(result));
  });
  links_channel_ = std::make_unique<flutter::MethodChannel<flutter::EncodableValue>>(
      flutter_controller_->engine()->messenger(), "nearspan/links",
      &flutter::StandardMethodCodec::GetInstance());
  links_channel_->SetMethodCallHandler([this](const auto& call, auto result) {
    HandleLinksCall(call, std::move(result));
  });

  if (start_hidden_) {
    SetTimer(GetHandle(), kRevealTimer, kRevealAfterMs, nullptr);
  } else {
    flutter_controller_->engine()->SetNextFrameCallback([&]() {
      this->Show();
    });
  }

  // Flutter can complete the first frame before the "show window" callback is
  // registered. The following call ensures a frame is pending to ensure the
  // window is shown. It is a no-op if the first frame hasn't completed yet.
  flutter_controller_->ForceRedraw();

  return true;
}

void FlutterWindow::OnDestroy() {
  StopTrayTurn();
  RemoveTrayIcon();
  // Released while COM is still initialized: wWinMain calls CoUninitialize
  // before this object is destroyed.
  if (taskbar_ != nullptr) {
    taskbar_->Release();
    taskbar_ = nullptr;
  }
  tray_channel_ = nullptr;
  links_channel_ = nullptr;
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
}

void FlutterWindow::HandleTrayCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  const std::string& method = call.method_name();
  if (method == "update") {
    const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
    if (args == nullptr) {
      result->Error("args", "expected a map");
      return;
    }
    UpdateTray(*args);
    result->Success();
  } else if (method == "show") {
    RestoreWindow();
    result->Success();
  } else if (method == "frame") {
    // The app's theme, which may differ from the system's: the title bar
    // follows it from now on (WM_DWMCOLORIZATIONCOLORCHANGED below).
    const auto* args = std::get_if<flutter::EncodableMap>(call.arguments());
    frame_dark_ = args != nullptr && BoolField(*args, "dark", false) ? 1 : 0;
    ApplyFrame();
    result->Success();
  } else if (method == "quit") {
    result->Success();
    PostMessage(GetHandle(), WM_CLOSE, 0, 0);
  } else {
    result->NotImplemented();
  }
}

void FlutterWindow::HandleLinksCall(
    const flutter::MethodCall<flutter::EncodableValue>& call,
    std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result) {
  if (call.method_name() != "take") {
    result->NotImplemented();
    return;
  }
  links_ready_ = true;
  if (pending_link_.empty()) {
    result->Success();
  } else {
    result->Success(flutter::EncodableValue(pending_link_));
    pending_link_.clear();
  }
}

void FlutterWindow::OpenLink(const std::string& link) {
  if (!IsNearspanLink(link)) return;
  if (links_ready_ && links_channel_) {
    links_channel_->InvokeMethod("link", std::make_unique<flutter::EncodableValue>(link));
  } else {
    pending_link_ = link;
  }
  RestoreWindow();
}

void FlutterWindow::UpdateTray(const flutter::EncodableMap& args) {
  // The brand state mark (lib/core/tray.dart, TrayMark).
  std::wstring mark = Widen(StringField(args, "mark"));
  if (mark.empty()) mark = L"offline";
  overlay_mark_ = Widen(StringField(args, "overlay"));
  overlay_label_ = Widen(StringField(args, "overlayLabel"));
  tray_tooltip_ = Widen(StringField(args, "tooltip"));
  tray_menu_.clear();
  if (const auto* items = Field(args, "items")) {
    if (const auto* list = std::get_if<flutter::EncodableList>(items)) {
      for (const auto& entry : *list) {
        const auto* m = std::get_if<flutter::EncodableMap>(&entry);
        if (m == nullptr) continue;
        TrayItem item;
        item.id = IntField(*m, "id");
        item.label = Widen(StringField(*m, "label"));
        item.enabled = BoolField(*m, "enabled", true);
        item.separator = BoolField(*m, "separator", false);
        item.bold = BoolField(*m, "bold", false);
        tray_menu_.push_back(std::move(item));
      }
    }
  }
  if (mark != tray_mark_ || tray_icon_ == nullptr || TaskbarIsLight() != tray_light_) LoadTrayIcon(mark);
  AddTrayIcon();
  ApplyOverlay();
}

bool FlutterWindow::LoadTrayIcon(const std::wstring& mark) {
  const bool light = TaskbarIsLight();
  HICON icon = LoadSmallIcon(TrayIconPath(mark, light));
  if (icon == nullptr) return false;
  if (tray_icon_ != nullptr) DestroyIcon(tray_icon_);
  tray_icon_ = icon;
  tray_mark_ = mark;
  tray_light_ = light;
  RefreshTrayTurn();
  return true;
}

void FlutterWindow::RefreshTrayTurn() {
  StopTrayTurn();
  HWND hwnd = GetHandle();
  if (hwnd == nullptr || tray_mark_ != L"working" || !AnimationsOn()) return;
  for (int n = 0; n < kTrayTurnFrames; ++n) {
    HICON frame = LoadSmallIcon(TrayIconPath(L"working-" + std::to_wstring(n), tray_light_));
    if (frame == nullptr) {
      // A frame is missing: the still arc stays.
      StopTrayTurn();
      return;
    }
    tray_frames_.push_back(frame);
  }
  tray_frame_ = 0;
  SetTimer(hwnd, kTrayTurnTimer, kTrayTurnMs / kTrayTurnFrames, nullptr);
}

void FlutterWindow::StopTrayTurn() {
  if (GetHandle() != nullptr) KillTimer(GetHandle(), kTrayTurnTimer);
  for (HICON frame : tray_frames_) DestroyIcon(frame);
  tray_frames_.clear();
  tray_frame_ = 0;
}

HICON FlutterWindow::CurrentTrayIcon() const {
  if (!tray_frames_.empty()) return tray_frames_[tray_frame_ % tray_frames_.size()];
  return tray_icon_;
}

void FlutterWindow::AddTrayIcon() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) return;
  NOTIFYICONDATAW data = {};
  data.cbSize = sizeof(data);
  data.hWnd = hwnd;
  data.uID = kTrayId;
  data.uFlags = NIF_MESSAGE | NIF_ICON | NIF_TIP | NIF_SHOWTIP;
  data.uCallbackMessage = kTrayMessage;
  HICON icon = CurrentTrayIcon();
  data.hIcon = icon != nullptr ? icon : LoadIcon(nullptr, IDI_APPLICATION);
  wcsncpy_s(data.szTip, tray_tooltip_.c_str(), _TRUNCATE);
  if (tray_added_) {
    if (Shell_NotifyIconW(NIM_MODIFY, &data)) return;
    tray_added_ = false;  // Explorer lost it: add it again.
  }
  if (Shell_NotifyIconW(NIM_ADD, &data)) {
    tray_added_ = true;
    KillTimer(hwnd, kRevealTimer);
  }
}

void FlutterWindow::RemoveTrayIcon() {
  if (!tray_added_) return;
  NOTIFYICONDATAW data = {};
  data.cbSize = sizeof(data);
  data.hWnd = GetHandle();
  data.uID = kTrayId;
  Shell_NotifyIconW(NIM_DELETE, &data);
  tray_added_ = false;
}

void FlutterWindow::ShowTrayMenu() {
  HWND hwnd = GetHandle();
  HMENU menu = CreatePopupMenu();
  if (menu == nullptr) return;
  for (const auto& item : tray_menu_) {
    if (item.separator) {
      AppendMenuW(menu, MF_SEPARATOR, 0, nullptr);
      continue;
    }
    UINT flags = MF_STRING | (item.enabled ? MF_ENABLED : MF_GRAYED);
    AppendMenuW(menu, flags, static_cast<UINT_PTR>(item.id), item.label.c_str());
    if (item.bold) SetMenuDefaultItem(menu, item.id, FALSE);
  }
  POINT pt;
  GetCursorPos(&pt);
  // Without this the menu does not close when the user clicks elsewhere.
  SetForegroundWindow(hwnd);
  int chosen = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_NONOTIFY | TPM_RIGHTBUTTON, pt.x, pt.y, 0, hwnd, nullptr);
  PostMessage(hwnd, WM_NULL, 0, 0);
  DestroyMenu(menu);
  if (chosen != 0 && tray_channel_) {
    tray_channel_->InvokeMethod("menu", std::make_unique<flutter::EncodableValue>(chosen));
  }
}

void FlutterWindow::ReportVisible(bool visible) {
  if (visible == reported_visible_ || !tray_channel_) return;
  reported_visible_ = visible;
  tray_channel_->InvokeMethod("visible", std::make_unique<flutter::EncodableValue>(visible));
}

void FlutterWindow::SetWindowSeen(bool seen) {
  ReportVisible(seen);
  window_seen_ = seen;
  ApplyOverlay();
}

void FlutterWindow::ApplyOverlay() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr || !taskbar_button_ready_) return;
  const std::wstring mark = window_seen_ ? std::wstring() : overlay_mark_;
  const std::wstring want = mark.empty() ? std::wstring() : mark + L"\n" + overlay_label_;
  if (want == overlay_shown_) return;
  if (taskbar_ == nullptr) {
    ITaskbarList3* list = nullptr;
    if (FAILED(CoCreateInstance(CLSID_TaskbarList, nullptr, CLSCTX_INPROC_SERVER, IID_PPV_ARGS(&list)))) return;
    if (FAILED(list->HrInit())) {
      list->Release();
      return;
    }
    taskbar_ = list;
  }
  HICON icon = nullptr;
  if (!mark.empty()) {
    icon = LoadSmallIcon(OverlayIconPath(mark));
    if (icon == nullptr) return;
  }
  // The description is what a screen reader says for the overlay.
  const HRESULT hr = taskbar_->SetOverlayIcon(hwnd, icon, icon != nullptr ? overlay_label_.c_str() : nullptr);
  // The taskbar keeps its own copy of the icon.
  if (icon != nullptr) DestroyIcon(icon);
  if (SUCCEEDED(hr)) overlay_shown_ = want;
}

void FlutterWindow::RestoreWindow() {
  HWND hwnd = GetHandle();
  if (hwnd == nullptr) return;
  KillTimer(hwnd, kRevealTimer);
  ShowWindow(hwnd, IsIconic(hwnd) ? SW_RESTORE : SW_SHOW);
  SetForegroundWindow(hwnd);
}

LRESULT
FlutterWindow::MessageHandler(HWND hwnd, UINT const message,
                              WPARAM const wparam,
                              LPARAM const lparam) noexcept {
  // Give Flutter, including plugins, an opportunity to handle window messages.
  if (flutter_controller_) {
    std::optional<LRESULT> result =
        flutter_controller_->HandleTopLevelWindowProc(hwnd, message, wparam,
                                                      lparam);
    if (result) {
      return *result;
    }
  }

  if (message == taskbar_created_ && taskbar_created_ != 0) {
    // Explorer restarted: the tray icon is gone.
    tray_added_ = false;
    if (!tray_mark_.empty()) AddTrayIcon();
    return 0;
  }
  if (message == taskbar_button_created_ && taskbar_button_created_ != 0) {
    // A new taskbar button (first show, Explorer restarted) has no overlay.
    taskbar_button_ready_ = true;
    overlay_shown_.clear();
    ApplyOverlay();
    return 0;
  }
  if (message == show_window_ && show_window_ != 0) {
    RestoreWindow();
    return 0;
  }

  switch (message) {
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
    case WM_DWMCOLORIZATIONCOLORCHANGED:
      // Win32Window would set the frame to the system's mode again.
      if (frame_dark_ >= 0) {
        ApplyFrame();
        return 0;
      }
      break;
    case WM_SETTINGCHANGE:
      // The taskbar turned light or dark: the tray icon follows it.
      if (lparam != 0 && wcscmp(reinterpret_cast<const wchar_t*>(lparam), L"ImmersiveColorSet") == 0 &&
          !tray_mark_.empty() && TaskbarIsLight() != tray_light_ && LoadTrayIcon(tray_mark_)) {
        AddTrayIcon();
      }
      // Animations turned on or off: the working arc turns or stands still.
      if (wparam == SPI_SETCLIENTAREAANIMATION && !tray_mark_.empty()) {
        RefreshTrayTurn();
        AddTrayIcon();
      }
      break;
    case WM_COPYDATA: {
      // A second start opened with a nearspan: link hands it over (main.cpp).
      const auto* data = reinterpret_cast<const COPYDATASTRUCT*>(lparam);
      if (data != nullptr && data->dwData == kLinkCopyData && data->lpData != nullptr && data->cbData > 0 &&
          data->cbData <= kMaxLinkBytes) {
        OpenLink(std::string(static_cast<const char*>(data->lpData), data->cbData));
        return TRUE;
      }
      break;
    }
    case WM_SHOWWINDOW:
      // Hidden in the tray or shown again (Flutter's own lifecycle does not
      // see ShowWindow on the top-level window).
      SetWindowSeen(wparam != 0 && !IsIconic(hwnd));
      break;
    case WM_SIZE:
      if (wparam == SIZE_MINIMIZED) {
        SetWindowSeen(false);
      } else if (wparam == SIZE_RESTORED || wparam == SIZE_MAXIMIZED) {
        SetWindowSeen(IsWindowVisible(hwnd) != 0);
      }
      break;
    case WM_GETMINMAXINFO: {
      // The window does not shrink below a narrow phone's width: under it
      // the layout has nothing left to fold and text would be cut
      // (test/layout_sweep_test.dart covers 320 px of content and up).
      const double scale = ::GetDpiForWindow(hwnd) / 96.0;
      auto* info = reinterpret_cast<MINMAXINFO*>(lparam);
      info->ptMinTrackSize.x = static_cast<LONG>(kMinWindowWidth * scale);
      info->ptMinTrackSize.y = static_cast<LONG>(kMinWindowHeight * scale);
      return 0;
    }
    case WM_SYSCOMMAND:
      // The × button and Alt+F4: keep running in the tray.
      if ((wparam & 0xFFF0) == SC_CLOSE && tray_added_) {
        ShowWindow(hwnd, SW_HIDE);
        return 0;
      }
      break;
    case WM_TIMER:
      if (wparam == kRevealTimer) {
        KillTimer(hwnd, kRevealTimer);
        if (!tray_added_) RestoreWindow();
        return 0;
      }
      if (wparam == kTrayTurnTimer) {
        // The next frame of the turning arc.
        if (tray_frames_.empty()) {
          KillTimer(hwnd, kTrayTurnTimer);
        } else {
          tray_frame_ = (tray_frame_ + 1) % tray_frames_.size();
          AddTrayIcon();
        }
        return 0;
      }
      break;
    case kTrayMessage:
      switch (LOWORD(lparam)) {
        case WM_LBUTTONUP:
        case WM_LBUTTONDBLCLK:
          RestoreWindow();
          return 0;
        case WM_RBUTTONUP:
        case WM_CONTEXTMENU:
          ShowTrayMenu();
          return 0;
      }
      return 0;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}

void FlutterWindow::ApplyFrame() {
  if (frame_dark_ < 0 || GetHandle() == nullptr) return;
  // DWMWA_USE_IMMERSIVE_DARK_MODE (20), as win32_window.cpp sets it.
  BOOL dark = frame_dark_ == 1;
  DwmSetWindowAttribute(GetHandle(), 20, &dark, sizeof(dark));
}
