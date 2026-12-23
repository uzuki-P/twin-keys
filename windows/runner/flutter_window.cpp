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

struct ClickPlayer {
  static constexpr int kProfiles = 12;
  static constexpr int kVoices = 8;

  struct Voice {
    HWAVEOUT out = nullptr;
    WAVEHDR hdr{};
    std::vector<int16_t> pcm;
    bool prepared = false;
  };

  std::vector<int16_t> clips[kProfiles];
  Voice voices[kVoices];
  int next_voice = 0;

  static void CloseVoice(Voice& voice) {
    if (!voice.out) return;
    waveOutReset(voice.out);
    if (voice.prepared) {
      waveOutUnprepareHeader(voice.out, &voice.hdr, sizeof(WAVEHDR));
      voice.prepared = false;
    }
    waveOutClose(voice.out);
    voice.out = nullptr;
  }

  static bool OpenVoice(Voice& voice) {
    if (voice.out) return true;
    WAVEFORMATEX fmt{};
    fmt.wFormatTag = WAVE_FORMAT_PCM;
    fmt.nChannels = 1;
    fmt.nSamplesPerSec = 44100;
    fmt.wBitsPerSample = 16;
    fmt.nBlockAlign = 2;
    fmt.nAvgBytesPerSec = 88200;
    if (waveOutOpen(&voice.out, WAVE_MAPPER, &fmt, 0, 0, CALLBACK_NULL) !=
        MMSYSERR_NOERROR) {
      voice.out = nullptr;
      return false;
    }
    return true;
  }

  ~ClickPlayer() {
    for (auto& v : voices) CloseVoice(v);
  }

  const std::vector<int16_t>* LoadClip(int profile) {
    if (clips[profile].empty()) {
      auto module = GetModuleHandle(nullptr);
      auto resource = FindResource(module, MAKEINTRESOURCE(102 + profile), L"WAVE");
      if (!resource) return nullptr;
      auto bytes = SizeofResource(module, resource);
      auto loaded = LoadResource(module, resource);
      if (!loaded) return nullptr;
      auto wav = static_cast<const char*>(LockResource(loaded));
      // Embedded WAV resources are mono 16-bit 44100 Hz PCM with a 44-byte header.
      if (!wav || bytes < 46 || memcmp(wav + 36, "data", 4)) return nullptr;
      const size_t count = (bytes - 44) / 2;
      clips[profile].resize(count);
      memcpy(clips[profile].data(), wav + 44, count * 2);
    }
    return &clips[profile];
  }

  void Play(int volume, int profile, int variation) {
    profile = std::clamp(profile, 0, kProfiles - 1);
    variation = std::clamp(variation, -4, 4);
    const auto* clip = LoadClip(profile);
    if (!clip || clip->empty()) return;

    auto& v = voices[next_voice];
    next_voice = (next_voice + 1) % kVoices;

    if (!OpenVoice(v)) return;

    if (v.prepared) {
      if ((v.hdr.dwFlags & WHDR_DONE) == 0) {
        waveOutReset(v.out);
      }
      waveOutUnprepareHeader(v.out, &v.hdr, sizeof(WAVEHDR));
      v.prepared = false;
    }

    // Resample for subtle pitch variation (+/-1.6%) and apply volume variation (+/-4%).
    const double pitch = (44100.0 + variation * 180.0) / 44100.0;
    const double gain = std::clamp(volume + variation, 0, 100) / 100.0;
    const size_t src_len = clip->size();
    const size_t out_len = std::max<size_t>(1, static_cast<size_t>(src_len / pitch));
    v.pcm.resize(out_len);
    for (size_t i = 0; i < out_len; ++i) {
      const double pos = i * pitch;
      const size_t idx = static_cast<size_t>(pos);
      const double frac = pos - static_cast<double>(idx);
      const double s0 = idx < src_len ? (*clip)[idx] : 0.0;
      const double s1 = idx + 1 < src_len ? (*clip)[idx + 1] : 0.0;
      const double val = (s0 + (s1 - s0) * frac) * gain;
      v.pcm[i] = static_cast<int16_t>(std::clamp(val, -32767.0, 32767.0));
    }

    for (int attempt = 0; attempt < 2; ++attempt) {
      if (!OpenVoice(v)) return;
      v.hdr = {};
      v.hdr.lpData = reinterpret_cast<LPSTR>(v.pcm.data());
      v.hdr.dwBufferLength = static_cast<DWORD>(v.pcm.size() * sizeof(int16_t));
      if (waveOutPrepareHeader(v.out, &v.hdr, sizeof(WAVEHDR)) ==
          MMSYSERR_NOERROR) {
        v.prepared = true;
        if (waveOutWrite(v.out, &v.hdr, sizeof(WAVEHDR)) == MMSYSERR_NOERROR) {
          return;
        }
      }
      // Recover from unplugged/switched audio endpoints or sleep/wake.
      CloseVoice(v);
    }
  }
};

// Keep the loop separate so key presses never interrupt it.
void SetSilentPlayback(bool active) {
  static ClickPlayer::Voice silence;
  if (!active) {
    ClickPlayer::CloseVoice(silence);
    return;
  }
  if (silence.out || !ClickPlayer::OpenVoice(silence)) return;

  silence.pcm.assign(44100, 0);
  auto& header = silence.hdr;
  header = {};
  header.lpData = reinterpret_cast<LPSTR>(silence.pcm.data());
  header.dwBufferLength = static_cast<DWORD>(silence.pcm.size() * sizeof(int16_t));
  header.dwFlags = WHDR_BEGINLOOP | WHDR_ENDLOOP;
  header.dwLoops = MAXDWORD;
  silence.prepared = waveOutPrepareHeader(silence.out, &header, sizeof(header)) ==
                     MMSYSERR_NOERROR;
  if (!silence.prepared ||
      waveOutWrite(silence.out, &header, sizeof(header)) != MMSYSERR_NOERROR) {
    ClickPlayer::CloseVoice(silence);
  }
}

void PlayClick(int volume, int profile, int variation) {
  static ClickPlayer player;
  player.Play(volume, profile, variation);
}

std::wstring Utf16FromUtf8(const std::string& s) {
  if (s.empty()) return {};
  const int len = MultiByteToWideChar(CP_UTF8, 0, s.c_str(), -1, nullptr, 0);
  if (len <= 1) return {};
  std::wstring out(static_cast<size_t>(len - 1), L'\0');
  MultiByteToWideChar(CP_UTF8, 0, s.c_str(), -1, out.data(), len);
  return out;
}

COLORREF ArgbToColorRef(int64_t argb) {
  return RGB((argb >> 16) & 0xFF, (argb >> 8) & 0xFF, argb & 0xFF);
}

int EncodableToInt(const flutter::EncodableValue& value) {
  if (const auto* i32 = std::get_if<int32_t>(&value)) return *i32;
  if (const auto* i64 = std::get_if<int64_t>(&value)) {
    return static_cast<int>(*i64);
  }
  return 0;
}

int64_t EncodableToInt64(const flutter::EncodableValue& value) {
  if (const auto* i64 = std::get_if<int64_t>(&value)) return *i64;
  if (const auto* i32 = std::get_if<int32_t>(&value)) return *i32;
  return 0;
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
    } else if (name == "version") {
#ifdef FLUTTER_VERSION
      result->Success(Value(std::string(FLUTTER_VERSION)));
#else
      result->Success(Value(std::string()));
#endif
      return;
    } else if (name == "popups") {
      std::vector<PopupBubble> bubbles;
      if (const auto* list =
              std::get_if<flutter::EncodableList>(call.arguments())) {
        for (const auto& entry : *list) {
          const auto* item = std::get_if<flutter::EncodableList>(&entry);
          if (!item || item->size() < 9) continue;
          const auto* label = std::get_if<std::string>(&(*item)[8]);
          if (!label) continue;
          PopupBubble b{};
          b.rect = {
              EncodableToInt((*item)[0]),
              EncodableToInt((*item)[1]),
              EncodableToInt((*item)[2]),
              EncodableToInt((*item)[3]),
          };
          b.bg = ArgbToColorRef(EncodableToInt64((*item)[4]));
          b.fg = ArgbToColorRef(EncodableToInt64((*item)[5]));
          b.radius = EncodableToInt((*item)[6]);
          b.font_px = EncodableToInt((*item)[7]);
          b.label = Utf16FromUtf8(*label);
          bubbles.push_back(std::move(b));
        }
      }
      UpdatePopups(std::move(bubbles));
      result->Success();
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
    } else if (name == "keepAudioActive" && !owner_) {
      keep_audio_active_ = std::get<bool>(*call.arguments());
      SetSilentPlayback(keep_audio_active_ && IsWindowVisible(hwnd));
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
    UpdatePopups({});
    channel_->InvokeMethod("cancel", nullptr);
    ShowWindow(GetHandle(), SW_HIDE);
  } else {
    Show();
  }
}

LRESULT CALLBACK FlutterWindow::PopupWndProc(HWND hwnd, UINT msg, WPARAM wp,
                                             LPARAM lp) {
  if (msg == WM_NCCREATE) {
    auto* cs = reinterpret_cast<CREATESTRUCTW*>(lp);
    SetWindowLongPtrW(hwnd, GWLP_USERDATA,
                      reinterpret_cast<LONG_PTR>(cs->lpCreateParams));
    return TRUE;
  }
  auto* self = reinterpret_cast<FlutterWindow*>(
      GetWindowLongPtrW(hwnd, GWLP_USERDATA));
  if (msg == WM_PAINT && self) {
    PAINTSTRUCT ps{};
    HDC hdc = BeginPaint(hwnd, &ps);
    SetBkMode(hdc, TRANSPARENT);
    for (const auto& b : self->popups_) {
      HBRUSH brush = CreateSolidBrush(b.bg);
      FillRect(hdc, &b.rect, brush);
      DeleteObject(brush);
      HFONT font = CreateFontW(
          -b.font_px, 0, 0, 0, FW_SEMIBOLD, FALSE, FALSE, FALSE,
          DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
          CLEARTYPE_QUALITY, DEFAULT_PITCH | FF_SWISS, L"Segoe UI");
      HGDIOBJ old_font = SelectObject(hdc, font);
      SetTextColor(hdc, b.fg);
      RECT rc = b.rect;
      DrawTextW(hdc, b.label.c_str(), -1, &rc,
                DT_CENTER | DT_VCENTER | DT_SINGLELINE);
      SelectObject(hdc, old_font);
      DeleteObject(font);
    }
    EndPaint(hwnd, &ps);
    return 0;
  }
  return DefWindowProcW(hwnd, msg, wp, lp);
}

void FlutterWindow::UpdatePopups(std::vector<PopupBubble> bubbles) {
  popups_ = std::move(bubbles);
  HWND parent = GetHandle();
  if (popups_.empty() || !parent || !IsWindowVisible(parent)) {
    if (popup_hwnd_) ShowWindow(popup_hwnd_, SW_HIDE);
    return;
  }
  if (!popup_hwnd_) {
    static bool registered = false;
    HINSTANCE instance = GetModuleHandle(nullptr);
    if (!registered) {
      WNDCLASSW wc{};
      wc.lpfnWndProc = PopupWndProc;
      wc.hInstance = instance;
      wc.lpszClassName = L"TwinKeysPopup";
      RegisterClassW(&wc);
      registered = true;
    }
    popup_hwnd_ = CreateWindowExW(
        WS_EX_LAYERED | WS_EX_TRANSPARENT | WS_EX_TOPMOST | WS_EX_NOACTIVATE |
            WS_EX_TOOLWINDOW,
        L"TwinKeysPopup", L"", WS_POPUP, 0, 0, 1, 1, parent, nullptr, instance,
        this);
    if (!popup_hwnd_) return;
    SetLayeredWindowAttributes(popup_hwnd_, 0, 255, LWA_ALPHA);
  }
  RECT wr{};
  GetWindowRect(parent, &wr);
  HRGN region = CreateRectRgn(0, 0, 0, 0);
  for (const auto& b : popups_) {
    const int d = b.radius * 2;
    HRGN rgn = CreateRoundRectRgn(b.rect.left, b.rect.top, b.rect.right + 1,
                                  b.rect.bottom + 1, d, d);
    CombineRgn(region, region, rgn, RGN_OR);
    DeleteObject(rgn);
  }
  if (!SetWindowRgn(popup_hwnd_, region, TRUE)) DeleteObject(region);
  SetWindowPos(popup_hwnd_, HWND_TOPMOST, wr.left, wr.top, wr.right - wr.left,
               wr.bottom - wr.top, SWP_NOACTIVATE | SWP_SHOWWINDOW);
  InvalidateRect(popup_hwnd_, nullptr, FALSE);
  UpdateWindow(popup_hwnd_);
}

void FlutterWindow::OnDestroy() {
  if (!owner_) SetSilentPlayback(false);
  SetHeld({});
  StopPulse();
  if (popup_hwnd_) {
    DestroyWindow(popup_hwnd_);
    popup_hwnd_ = nullptr;
  }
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

  // Explorer drops every tray icon when it restarts, then broadcasts this.
  static const UINT taskbar_created = RegisterWindowMessage(L"TaskbarCreated");
  if (!owner_ && taskbar_created && message == taskbar_created) {
    Shell_NotifyIcon(NIM_ADD, &tray_);
    return 0;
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
      if (!owner_) SetSilentPlayback(keep_audio_active_ && wparam != 0);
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
