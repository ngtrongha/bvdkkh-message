#ifndef RUNNER_FLUTTER_WINDOW_H_
#define RUNNER_FLUTTER_WINDOW_H_

#include <flutter/dart_project.h>
#include <flutter/encodable_value.h>
#include <flutter/flutter_view_controller.h>
#include <flutter/method_channel.h>
#include <shellapi.h>

#include <memory>
#include <string>

#include "win32_window.h"

// A window that does nothing but host a Flutter view.
class FlutterWindow : public Win32Window {
 public:
  // Creates a new FlutterWindow hosting a Flutter view running |project|.
  explicit FlutterWindow(const flutter::DartProject& project,
                         bool start_minimized = false);
  virtual ~FlutterWindow();

 protected:
  // Win32Window:
  bool OnCreate() override;
  void OnDestroy() override;
  LRESULT MessageHandler(HWND window, UINT const message, WPARAM const wparam,
                         LPARAM const lparam) noexcept override;

 private:
  void SetupSystemChannel();
  void AddTrayIcon();
  void RemoveTrayIcon();
  void UpdateTrayTooltip(const std::string& utf8_text);
  void ShowTrayBalloon(const wchar_t* title, const wchar_t* message);
  void ShowTrayContextMenu(HWND hwnd);
  void RestoreAndShowWindow();
  bool SetLaunchAtStartup(bool enabled, bool minimized);
  bool GetLaunchAtStartup() const;

  // The project to run.
  flutter::DartProject project_;

  // The Flutter instance hosted by this window.
  std::unique_ptr<flutter::FlutterViewController> flutter_controller_;

  // Native desktop system channel for tray/startup integration.
  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>>
      system_channel_;

  bool start_minimized_ = false;
  bool run_in_background_ = true;
  bool allow_real_close_ = false;
  bool tray_icon_added_ = false;
  bool minimized_balloon_shown_ = false;
  UINT wm_taskbar_created_ = 0;
  UINT wm_show_existing_ = 0;
  NOTIFYICONDATAW nid_{};
};

#endif  // RUNNER_FLUTTER_WINDOW_H_
