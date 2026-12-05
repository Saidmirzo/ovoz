import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  // Ovoz keeps running in the menu bar / as a floating button after its window is closed.
  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return false
  }

  override func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
    DesktopChannel.shared?.emit("reopen")
    return false
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
