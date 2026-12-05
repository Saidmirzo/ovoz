#ifndef RUNNER_DESKTOP_CHANNEL_H_
#define RUNNER_DESKTOP_CHANNEL_H_

#include <flutter/binary_messenger.h>
#include <flutter/encodable_value.h>
#include <flutter/method_channel.h>
#include <windows.h>

#include <memory>

// Native helpers for the desktop overlay (channel "uz.ovoz/desktop"):
// remembers the focused window, finds the text caret and pastes into it.
class DesktopChannel {
 public:
  DesktopChannel(flutter::BinaryMessenger* messenger, HWND window);
  ~DesktopChannel();

 private:
  void Handle(const flutter::MethodCall<flutter::EncodableValue>& call,
              std::unique_ptr<flutter::MethodResult<flutter::EncodableValue>> result);
  bool IsOwn(HWND hwnd) const;
  static void CALLBACK OnForeground(HWINEVENTHOOK hook, DWORD event, HWND hwnd, LONG id_object,
                                    LONG id_child, DWORD thread, DWORD time);

  std::unique_ptr<flutter::MethodChannel<flutter::EncodableValue>> channel_;
  HWND window_;
  HWND target_ = nullptr;
  HWINEVENTHOOK hook_ = nullptr;
  static DesktopChannel* instance_;
  static HWND last_other_;
};

#endif  // RUNNER_DESKTOP_CHANNEL_H_
