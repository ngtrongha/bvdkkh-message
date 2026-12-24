#include <flutter/dart_project.h>
#include <flutter/flutter_view_controller.h>
#include <windows.h>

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

  flutter::DartProject project(L"data");

  std::vector<std::string> command_line_arguments =
      GetCommandLineArguments();

  bool start_minimized = false;
  bool after_update = false;
  for (const auto& arg : command_line_arguments) {
    if (arg == "--minimized") {
      start_minimized = true;
    } else if (arg == "--after-update") {
      after_update = true;
    }
  }

  HANDLE single_instance_mutex = nullptr;
  const int max_attempts = after_update ? 20 : 1;
  for (int attempt = 0; attempt < max_attempts; ++attempt) {
    single_instance_mutex =
        ::CreateMutexW(nullptr, TRUE, L"Local\\BVDKKH_Message_SingleInstance_Mutex");
    if (single_instance_mutex != nullptr &&
        ::GetLastError() == ERROR_ALREADY_EXISTS) {
      if (after_update && attempt + 1 < max_attempts) {
        ::CloseHandle(single_instance_mutex);
        single_instance_mutex = nullptr;
        ::Sleep(250);
        continue;
      }
      HWND existing = ::FindWindowW(L"BVDKKH_MESSAGE_WIN32_WINDOW", nullptr);
      if (existing != nullptr) {
        UINT wm_show = ::RegisterWindowMessageW(L"BVDKKH_MESSAGE_SHOW_EXISTING");
        ::PostMessageW(existing, wm_show, 0, 0);
      }
      ::CloseHandle(single_instance_mutex);
      ::CoUninitialize();
      return EXIT_SUCCESS;
    }
    break;
  }

  project.set_dart_entrypoint_arguments(std::move(command_line_arguments));

  FlutterWindow window(project, start_minimized);
  RECT work_area{};
  int win_width = 1360;
  int win_height = 820;
  int origin_x = 10;
  int origin_y = 10;
  if (::SystemParametersInfo(SPI_GETWORKAREA, 0, &work_area, 0)) {
    int work_w = work_area.right - work_area.left;
    int work_h = work_area.bottom - work_area.top;
    if (win_width > work_w - 20) win_width = work_w - 20;
    if (win_height > work_h - 20) win_height = work_h - 20;
    origin_x = work_area.left + (work_w - win_width) / 2;
    origin_y = work_area.top + (work_h - win_height) / 2;
    if (origin_x < 10) origin_x = 10;
    if (origin_y < 10) origin_y = 10;
  }
  Win32Window::Point origin(origin_x, origin_y);
  Win32Window::Size size(win_width, win_height);
  if (!window.Create(L"BVDKKH-Message \u2014 B\u1ec7nh vi\u1ec7n \u0110a khoa Kh\u00e1nh H\u00f2a", origin, size)) {
    if (single_instance_mutex != nullptr) {
      ::CloseHandle(single_instance_mutex);
    }
    ::CoUninitialize();
    return EXIT_FAILURE;
  }
  window.SetQuitOnClose(true);

  ::MSG msg;
  while (::GetMessage(&msg, nullptr, 0, 0)) {
    ::TranslateMessage(&msg);
    ::DispatchMessage(&msg);
  }

  if (single_instance_mutex != nullptr) {
    ::CloseHandle(single_instance_mutex);
  }
  ::CoUninitialize();
  return EXIT_SUCCESS;
}
