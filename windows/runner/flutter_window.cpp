#include "flutter_window.h"

#include <optional>
#include <xinput.h>
#include <mmsystem.h>
#include "resource.h"
using Value = flutter::EncodableValue;

#include "flutter/generated_plugin_registrant.h"

FlutterWindow::FlutterWindow(const flutter::DartProject& project)
    : project_(project) {}

FlutterWindow::~FlutterWindow() {}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  RECT area{};
  SystemParametersInfo(SPI_GETWORKAREA, 0, &area, 0);
  SetWindowPos(GetHandle(), HWND_TOPMOST, area.left, area.top,
               area.right-area.left, area.bottom-area.top, SWP_NOACTIVATE);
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

  auto hwnd = GetHandle();
  tray_.cbSize = sizeof(tray_);
  tray_.hWnd = hwnd;
  tray_.uID = 1;
  tray_.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
  tray_.uCallbackMessage = WM_APP + 1;
  tray_.hIcon = LoadIcon(GetModuleHandle(nullptr), MAKEINTRESOURCE(IDI_APP_ICON));
  wcscpy_s(tray_.szTip, L"Twin Keys");
  Shell_NotifyIcon(NIM_ADD, &tray_);

  channel_ = std::make_unique<flutter::MethodChannel<Value>>(
      flutter_controller_->engine()->messenger(), "twin",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this, hwnd](const auto& call, auto result) {
    const auto& name = call.method_name();
    if (name == "hide") {
      Toggle();
    } else if (name == "exit") {
      PostMessage(hwnd, WM_CLOSE, 0, 0);
    } else {
      const auto& a = std::get<std::vector<int32_t>>(*call.arguments());
      if (name == "frame") {
        HRGN region = CreateRectRgn(0, 0, 0, 0);
        for (size_t i = 2; i + 3 < a.size(); i += 4) {
          HRGN panel = CreateRoundRectRgn(a[i], a[i+1], a[i+2]+1, a[i+3]+1, a[1], a[1]);
          CombineRgn(region, region, panel, RGN_OR);
          DeleteObject(panel);
        }
        if (!SetWindowRgn(hwnd, region, TRUE)) DeleteObject(region);
        SetLayeredWindowAttributes(hwnd, 0, static_cast<BYTE>(a[0]), LWA_ALPHA);
        if (!ready_) {
          ready_ = true;
          SetTimer(hwnd, 2, 180, nullptr);
          Show();
        }
      } else if (name == "shortcut") {
        int id = a[0] + 1;
        if (id != shortcut_) {
          if (a[0] && !RegisterHotKey(hwnd, id, MOD_CONTROL | MOD_ALT | MOD_NOREPEAT, a[0])) {
            result->Success(Value(false));
            return;
          }
          if (shortcut_) UnregisterHotKey(hwnd, shortcut_);
          shortcut_ = a[0] ? id : 0;
        }
        result->Success(Value(true));
        return;
      } else if (name == "press") {
        std::vector<INPUT> events;
        auto append = [&](int key, bool up) {
          INPUT e{};
          e.type = INPUT_KEYBOARD;
          e.ki.wVk = static_cast<WORD>(key);
          e.ki.wScan = static_cast<WORD>(MapVirtualKey(key, MAPVK_VK_TO_VSC));
          e.ki.dwFlags = up ? KEYEVENTF_KEYUP : 0;
          if ((key >= VK_PRIOR && key <= VK_DOWN) || key == VK_INSERT ||
              key == VK_DELETE || key == VK_LWIN || key == VK_SNAPSHOT) {
            e.ki.dwFlags |= KEYEVENTF_EXTENDEDKEY;
          }
          events.push_back(e);
        };
        for (size_t i = 2; i < a.size(); ++i) append(a[i], false);
        for (size_t i = a.size(); i > 2; --i) append(a[i-1], true);
        UINT count = static_cast<UINT>(events.size());
        bool sent = count == 0 || SendInput(count, events.data(), sizeof(INPUT)) == count;
        if (a[0]) PlaySound(MAKEINTRESOURCE(102), GetModuleHandle(nullptr),
                            SND_RESOURCE | SND_ASYNC | SND_NODEFAULT);
        if (a[1]) {
          const auto power = static_cast<WORD>(65535 * a[1] / 100);
          XINPUT_VIBRATION pulse{static_cast<WORD>(power * 83 / 100), power};
          if (XInputSetState(0, &pulse) == ERROR_SUCCESS) {
            SetTimer(hwnd, 1, 45, nullptr);
            vibrating_ = true;
          }
        }
        result->Success(Value(sent));
        return;
      } else {
        result->NotImplemented();
        return;
      }
    }
    result->Success();
  });

  return true;
}

void FlutterWindow::StopPulse() {
  if (!vibrating_) return;
  KillTimer(GetHandle(), 1);
  XINPUT_VIBRATION off{};
  XInputSetState(0, &off);
  vibrating_ = false;
}

void FlutterWindow::Toggle() {
  BYTE alpha = 255;
  GetLayeredWindowAttributes(GetHandle(), nullptr, &alpha, nullptr);
  if (alpha == 0) {
    channel_->InvokeMethod("settings", nullptr);
    Show();
  } else if (IsWindowVisible(GetHandle())) {
    channel_->InvokeMethod("cancel", nullptr);
    ShowWindow(GetHandle(), SW_HIDE);
  } else {
    Show();
  }
}

void FlutterWindow::OnDestroy() {
  StopPulse();
  Shell_NotifyIcon(NIM_DELETE, &tray_);
  channel_.reset();
  if (flutter_controller_) {
    flutter_controller_ = nullptr;
  }

  Win32Window::OnDestroy();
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

  switch (message) {
    case WM_TIMER:
      if (wparam == 1) StopPulse();
      if (wparam == 2 && channel_ && IsWindowVisible(hwnd)) {
        int state = GetKeyState(VK_CAPITAL) & 1;
        if (state != caps_state_) {
          caps_state_ = state;
          channel_->InvokeMethod("caps", std::make_unique<Value>(state != 0));
        }
      }
      break;
    case WM_HOTKEY:
      Toggle();
      return 0;
    case WM_APP + 2:
      if (channel_) {
        channel_->InvokeMethod("settings", nullptr);
        Show();
      }
      return 0;
    case WM_APP + 1:
      if (lparam == WM_LBUTTONUP) Toggle();
      if (lparam == WM_RBUTTONUP) {
        HMENU menu = CreatePopupMenu();
        AppendMenu(menu, MF_STRING, 1, L"Show settings");
        AppendMenu(menu, MF_STRING, 2, L"Exit Twin Keys");
        POINT pt{};
        GetCursorPos(&pt);
        SetForegroundWindow(hwnd);
        int action = TrackPopupMenu(menu, TPM_RETURNCMD | TPM_RIGHTBUTTON,
                                    pt.x, pt.y, 0, hwnd, nullptr);
        DestroyMenu(menu);
        PostMessage(hwnd, WM_NULL, 0, 0);
        if (action == 1) {
          channel_->InvokeMethod("settings", nullptr);
          Show();
        }
        if (action == 2) PostMessage(hwnd, WM_CLOSE, 0, 0);
      }
      return 0;
    case WM_FONTCHANGE:
      flutter_controller_->engine()->ReloadSystemFonts();
      break;
  }

  return Win32Window::MessageHandler(hwnd, message, wparam, lparam);
}
