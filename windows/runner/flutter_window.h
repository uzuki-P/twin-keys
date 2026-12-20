#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>

#include <memory>
#include <vector>
#include <flutter/method_channel.h>
#include <flutter/standard_method_codec.h>
#include <shellapi.h>

#include "win32_window.h"

class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project, FlutterWindow* owner = nullptr, bool hidden = false);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  NOTIFYICONDATA tray_{};
  FlutterWindow* owner_;
  std::unique_ptr<FlutterWindow> preview_;
  std::string preview_options_;
  bool listening_ = false;
  bool start_hidden_;
  bool keep_audio_active_ = false;
  void FitWorkArea();
  void UpdatePreview();
  int caps_state_ = -1;
  int shortcut_ = 0;
  bool ready_ = false, vibrating_ = false;
  void Toggle();
  void StopPulse();
  std::vector<int32_t> held_;
  bool SetHeld(const std::vector<int32_t>& keys);
  struct PopupBubble {
    RECT rect;
    COLORREF bg;
    COLORREF fg;
    int radius;
    int font_px;
    std::wstring label;
  };
  HWND popup_hwnd_ = nullptr;
  std::vector<PopupBubble> popups_;
  void UpdatePopups(std::vector<PopupBubble> bubbles);
  static LRESULT CALLBACK PopupWndProc(HWND hwnd, UINT msg, WPARAM wp, LPARAM lp);
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
