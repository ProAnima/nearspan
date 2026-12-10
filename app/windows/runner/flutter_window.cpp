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

// The tray icons ship as Flutter assets next to the executable: <state>.ico
// with a light mark for a dark taskbar, <state>-light.ico with a dark mark
// for a light one (packaging/windows/assets/make_assets.py).
std::wstring TrayIconPath(const std::wstring& state, bool light_taskbar) {
  wchar_t exe[MAX_PATH];
  DWORD n = GetModuleFileNameW(nullptr, exe, MAX_PATH);
  std::wstring dir(exe, n);
  dir = dir.substr(0, dir.find_last_of(L"\\/"));
  return dir + L"\\data\\flutter_assets\\assets\\tray\\" + state + (light_taskbar ? L"-light" : L"") + L".ico";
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
    : project_(project), start_hidden_(start_hidden), reported_visible_(!start_hidden) {
  if (IsNearspanLink(link)) pending_link_ = std::move(link);
}

FlutterWindow::~FlutterWindow() {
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
  RemoveTrayIcon();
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
  std::wstring state = Widen(StringField(args, "state"));
  if (state.empty()) state = L"off";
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
  if (state != tray_state_ || tray_icon_ == nullptr || TaskbarIsLight() != tray_light_) LoadTrayIcon(state);
  AddTrayIcon();
}

bool FlutterWindow::LoadTrayIcon(const std::wstring& state) {
  const bool light = TaskbarIsLight();
  HICON icon = static_cast<HICON>(LoadImageW(
      nullptr, TrayIconPath(state, light).c_str(), IMAGE_ICON, GetSystemMetrics(SM_CXSMICON),
      GetSystemMetrics(SM_CYSMICON), LR_LOADFROMFILE));
  if (icon == nullptr) return false;
  if (tray_icon_ != nullptr) DestroyIcon(tray_icon_);
  tray_icon_ = icon;
  tray_state_ = state;
  tray_light_ = light;
  return true;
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
  data.hIcon = tray_icon_ != nullptr ? tray_icon_ : LoadIcon(nullptr, IDI_APPLICATION);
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
    if (!tray_state_.empty()) AddTrayIcon();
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
          !tray_state_.empty() && TaskbarIsLight() != tray_light_ && LoadTrayIcon(tray_state_)) {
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
      ReportVisible(wparam != 0 && !IsIconic(hwnd));
      break;
    case WM_SIZE:
      if (wparam == SIZE_MINIMIZED) {
        ReportVisible(false);
      } else if (wparam == SIZE_RESTORED || wparam == SIZE_MAXIMIZED) {
        ReportVisible(IsWindowVisible(hwnd) != 0);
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
