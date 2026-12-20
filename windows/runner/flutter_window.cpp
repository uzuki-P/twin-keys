#include "flutter_window.h"

#include <optional>
#include <algorithm>
#include <cstdint>
#include <commdlg.h>
#include "utils.h"
#include <xinput.h>
#include <mmsystem.h>
#include "resource.h"
using Value = flutter::EncodableValue;

#include "flutter/generated_plugin_registrant.h"

namespace {
INPUT KeyEvent(int key, bool up) {
  INPUT e{};
  e.type = INPUT_KEYBOARD;
  e.ki.wVk = static_cast<WORD>(key);
  e.ki.wScan = static_cast<WORD>(MapVirtualKey(key, MAPVK_VK_TO_VSC));
  e.ki.dwFlags = up ? KEYEVENTF_KEYUP : 0;
  if ((key >= VK_PRIOR && key <= VK_DOWN) || key == VK_INSERT ||
      key == VK_DELETE || key == VK_LWIN || key == VK_SNAPSHOT) {
    e.ki.dwFlags |= KEYEVENTF_EXTENDEDKEY;
  }
  return e;
}

std::wstring PickLayout(HWND owner, bool save) {
  wchar_t path[32768]{};
  if (save) wcscpy_s(path, L"Twin Keys.json");
  OPENFILENAMEW dialog{};
  dialog.lStructSize = sizeof(dialog);
  dialog.hwndOwner = owner;
  dialog.lpstrFile = path;
  dialog.nMaxFile = _countof(path);
  dialog.lpstrFilter = L"Twin Keys layouts (*.json)\0*.json\0";
  dialog.lpstrDefExt = L"json";
  dialog.Flags = OFN_NOCHANGEDIR | OFN_PATHMUSTEXIST | OFN_EXPLORER |
                 (save ? OFN_OVERWRITEPROMPT : OFN_FILEMUSTEXIST);
  const BOOL ok = save ? GetSaveFileNameW(&dialog) : GetOpenFileNameW(&dialog);
  return ok ? path : L"";
}

std::optional<bool> StartWithWindows(const bool* enabled, bool& tray) {
  constexpr auto key = L"Software\\Microsoft\\Windows\\CurrentVersion\\Run";
  constexpr auto name = L"TwinKeys";
  wchar_t path[MAX_PATH];
  const DWORD length = GetModuleFileNameW(nullptr, path, MAX_PATH);
  if (!length || length >= MAX_PATH) return std::nullopt;
  const std::wstring command = L"\"" + std::wstring(path) + L"\"";
  const auto minimized = command + L" --tray";
  if (enabled) {
    if (*enabled) {
      const auto& launch = tray ? minimized : command;
      if (launch.size() > 260) return std::nullopt;
      const DWORD bytes = static_cast<DWORD>((launch.size() + 1) * sizeof(wchar_t));
      if (RegSetKeyValueW(HKEY_CURRENT_USER, key, name, REG_SZ,
                          launch.c_str(), bytes) != ERROR_SUCCESS) return std::nullopt;
    } else {
      const auto status = RegDeleteKeyValueW(HKEY_CURRENT_USER, key, name);
      if (status != ERROR_SUCCESS && status != ERROR_FILE_NOT_FOUND) return std::nullopt;
    }
  }
  wchar_t value[MAX_PATH + 3];
  DWORD bytes = sizeof(value);
  const auto status = RegGetValueW(HKEY_CURRENT_USER, key, name, RRF_RT_REG_SZ,
                                   nullptr, value, &bytes);
  if (status == ERROR_FILE_NOT_FOUND) return false;
  if (status != ERROR_SUCCESS) return std::nullopt;
  tray = _wcsicmp(minimized.c_str(), value) == 0;
  return tray || _wcsicmp(command.c_str(), value) == 0;
}

bool StartupBlocked() {
  constexpr auto key =
      L"Software\\Microsoft\\Windows\\CurrentVersion\\Explorer\\StartupApproved\\Run";
  BYTE approval[12]{};
  DWORD bytes = sizeof(approval);
  return RegGetValueW(HKEY_CURRENT_USER, key, L"TwinKeys", RRF_RT_REG_BINARY,
                      nullptr, approval, &bytes) == ERROR_SUCCESS &&
         bytes >= sizeof(DWORD) && (approval[0] == 3 || approval[0] == 7);
}

void PlayClick(int volume, int profile, int variation) {
  static std::vector<char> audio;
  static int cached_volume = -1;
  static int cached_profile = -1;
  static int cached_variation = 1000;
  profile = std::clamp(profile, 0, 10);
  variation = std::clamp(variation, -4, 4);
  if (cached_volume != volume || cached_profile != profile ||
      cached_variation != variation) {
    auto module = GetModuleHandle(nullptr);
    auto resource = FindResource(module, MAKEINTRESOURCE(102 + profile), L"WAVE");
    auto bytes = SizeofResource(module, resource);
    auto wav = static_cast<const char*>(LockResource(LoadResource(module, resource)));
    // Embedded WAV resources are mono 16-bit PCM with a standard 44-byte header.
    if (!wav || bytes < 44 || memcmp(wav + 36, "data", 4)) return;
    PlaySound(nullptr, nullptr, 0);
    audio.assign(wav, wav + bytes);
    uint32_t sample_rate = 44100;
    uint16_t block_align = 2;
    memcpy(&sample_rate, wav + 24, 4);
    memcpy(&block_align, wav + 32, 2);
    const uint32_t varied_rate = static_cast<uint32_t>(
        std::clamp<int64_t>(static_cast<int64_t>(sample_rate) + variation * 180,
                            8000, 96000));
    const uint32_t varied_byte_rate = varied_rate * block_align;
    memcpy(audio.data() + 24, &varied_rate, 4);
    memcpy(audio.data() + 28, &varied_byte_rate, 4);
    const int varied_volume = std::clamp(volume + variation, 0, 100);
    for (size_t pos = 44; pos + 1 < bytes; pos += 2) {
      int16_t sample;
      memcpy(&sample, wav + pos, 2);
      sample = static_cast<int16_t>(sample * varied_volume / 100);
      memcpy(audio.data() + pos, &sample, 2);
    }
    cached_volume = volume;
    cached_profile = profile;
    cached_variation = variation;
  }
  PlaySound(reinterpret_cast<LPCWSTR>(audio.data()), nullptr,
            SND_MEMORY | SND_ASYNC | SND_NODEFAULT);
}
}

FlutterWindow::FlutterWindow(const flutter::DartProject& project, FlutterWindow* owner, bool hidden)
    : project_(project), owner_(owner), start_hidden_(hidden) {}

FlutterWindow::~FlutterWindow() {}

void FlutterWindow::FitWorkArea() {
  RECT area{};
  if (!SystemParametersInfo(SPI_GETWORKAREA, 0, &area, 0)) return;
  SetWindowPos(GetHandle(), HWND_TOPMOST, area.left, area.top,
               area.right - area.left, area.bottom - area.top, SWP_NOACTIVATE);
}

bool FlutterWindow::OnCreate() {
  if (!Win32Window::OnCreate()) {
    return false;
  }

  FitWorkArea();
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
  if (!owner_ && !Shell_NotifyIcon(NIM_ADD, &tray_)) start_hidden_ = false;

  channel_ = std::make_unique<flutter::MethodChannel<Value>>(
      flutter_controller_->engine()->messenger(), "twin",
      &flutter::StandardMethodCodec::GetInstance());
  channel_->SetMethodCallHandler([this, hwnd](const auto& call, auto result) {
    const auto& name = call.method_name();
    if (name == "layoutFile") {
      const auto path = PickLayout(hwnd, std::get<bool>(*call.arguments()));
      if (!path.empty()) {
        result->Success(Value(Utf8FromUtf16(path.c_str())));
      } else if (CommDlgExtendedError()) {
        result->Error("dialog", "Could not open file picker");
      } else {
        result->Success();
      }
      return;
    } else if (name == "startWithWindows" && !owner_) {
      const auto mode = std::get_if<std::string>(call.arguments());
      bool tray = mode && *mode == "tray";
      const bool enable = true;
      const auto state = StartWithWindows(
          tray ? &enable : std::get_if<bool>(call.arguments()), tray);
      if (state.value_or(false) && StartupBlocked()) {
        result->Success(Value(std::string("blocked")));
      } else if (state.value_or(false) && tray) {
        result->Success(Value(std::string("tray")));
      } else if (state.has_value()) {
        result->Success(Value(*state));
      } else {
        result->Success();
      }
      return;
    } else if (name == "preview" && !owner_) {
      const auto* options = std::get_if<std::string>(call.arguments());
      preview_options_ = options ? *options : "";
      PostMessage(hwnd, WM_APP + 3, 0, 0);
    } else if (name == "previewReady" && owner_) {
      listening_ = true;
      owner_->UpdatePreview();
    } else if (name == "done" && owner_) {
      owner_->channel_->InvokeMethod("done", nullptr);
    } else if (name == "hide") {
      (owner_ ? owner_ : this)->Toggle();
    } else if (name == "exit") {
      PostMessage(hwnd, WM_CLOSE, 0, 0);
    } else {
      const auto& a = std::get<std::vector<int32_t>>(*call.arguments());
      if (name == "hold") {
        result->Success(Value((a.empty() || IsWindowVisible(hwnd)) && SetHeld(a)));
        return;
      } else if (name == "frame") {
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
          if (!start_hidden_ && (!owner_ || (!owner_->preview_options_.empty() &&
                          IsWindowVisible(owner_->GetHandle())))) Show();
        }
      } else if (name == "shortcut") {
        if (a.size() != 2) {
          result->Success(Value(false));
          return;
        }
        const int key = a[0];
        const UINT mods = static_cast<UINT>(a[1]);
        constexpr UINT allowed = MOD_CONTROL | MOD_ALT | MOD_SHIFT | MOD_WIN;
        if (key && (key < 'A' || key > 'Z' || (mods & ~allowed) ||
                    !(mods & (mods - 1)))) {
          result->Success(Value(false));
          return;
        }
        const int id = key ? (static_cast<int>(mods) << 8) | key : 0;
        if (id != shortcut_) {
          if (key && !RegisterHotKey(hwnd, id, mods | MOD_NOREPEAT, key)) {
            result->Success(Value(false));
            return;
          }
          if (shortcut_) UnregisterHotKey(hwnd, shortcut_);
          shortcut_ = id;
        }
        result->Success(Value(true));
        return;
      } else if (name == "press") {
        std::vector<INPUT> events;
        auto append = [&](int key, bool up) {
          if (std::find(held_.begin(), held_.end(), key) == held_.end()) {
            events.push_back(KeyEvent(key, up));
          }
        };
        const int sound_profile = a.size() > 2 ? static_cast<int>(a[2]) : 0;
        const int sound_variation = a.size() > 3 ? static_cast<int>(a[3]) : 0;
        for (size_t i = 4; i < a.size(); ++i) append(a[i], false);
        for (size_t i = a.size(); i > 4; --i) append(a[i-1], true);
        UINT count = static_cast<UINT>(events.size());
        bool sent = count == 0 || SendInput(count, events.data(), sizeof(INPUT)) == count;
        if (a[0]) PlayClick(a[0], sound_profile, sound_variation);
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

void FlutterWindow::UpdatePreview() {
  if (preview_options_.empty() || !IsWindowVisible(GetHandle())) {
    if (preview_ && preview_->listening_) {
      preview_->channel_->InvokeMethod("cancel", nullptr);
      ShowWindow(preview_->GetHandle(), SW_HIDE);
    }
    return;
  }
  if (!preview_) {
    flutter::DartProject project(L"data");
    project.set_dart_entrypoint_arguments({"--preview"});
    preview_ = std::make_unique<FlutterWindow>(project, this);
    if (!preview_->Create(L"Twin Keys Preview", Point(0, 0), Size(640, 360))) {
      preview_.reset();
    }
    return;
  }
  if (!preview_->listening_) return;
  preview_->channel_->InvokeMethod("preview", std::make_unique<Value>(preview_options_));
  if (preview_->ready_ && !IsWindowVisible(preview_->GetHandle())) preview_->Show();
}

bool FlutterWindow::SetHeld(const std::vector<int32_t>& keys) {
  bool ok = true;
  for (auto it = held_.begin(); it != held_.end();) {
    if (std::find(keys.begin(), keys.end(), *it) == keys.end()) {
      auto event = KeyEvent(*it, true);
      if (SendInput(1, &event, sizeof(INPUT))) {
        it = held_.erase(it);
        continue;
      }
      ok = false;
    }
    ++it;
  }
  for (const auto key : keys) {
    if (key != VK_SHIFT && key != VK_CONTROL && key != VK_MENU && key != VK_LWIN) continue;
    if (std::find(held_.begin(), held_.end(), key) != held_.end()) continue;
    auto event = KeyEvent(key, false);
    if (SendInput(1, &event, sizeof(INPUT))) {
      held_.push_back(key);
    } else {
      ok = false;
    }
  }
  return ok;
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
  if (alpha <= 1) {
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
  SetHeld({});
  StopPulse();
  if (preview_) {
    preview_->Destroy();
    preview_.reset();
  }
  if (!owner_) Shell_NotifyIcon(NIM_DELETE, &tray_);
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
    case WM_DPICHANGED:
    case WM_DISPLAYCHANGE:
    case WM_SETTINGCHANGE:
      PostMessage(hwnd, WM_APP + 4, 0, 0);
      if (message == WM_DPICHANGED) return 0;
      break;
    case WM_APP + 4: {
      FitWorkArea();
      if (flutter_controller_) {
        // Flutter caches DPI before the parent changes. Refresh it after Windows
        // settles, even if the new work area has the same pixel dimensions.
        const auto child = flutter_controller_->view()->GetNativeWindow();
        const auto area = GetClientArea();
        SendMessage(child, WM_DPICHANGED_BEFOREPARENT, 0, 0);
        SendMessage(child, WM_SIZE, SIZE_RESTORED, MAKELPARAM(area.right, area.bottom));
      }
      return 0;
    }
    case WM_APP + 3:
      UpdatePreview();
      return 0;
    case WM_SHOWWINDOW:
      if (!wparam) SetHeld({});
      if (!owner_ && preview_) PostMessage(hwnd, WM_APP + 3, 0, 0);
      break;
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
