import ApplicationServices
import Cocoa
import FlutterMacOS

/// Native helpers for the desktop overlay (channel "uz.ovoz/desktop"):
/// remembers which app had focus, finds the text cursor (Accessibility API) and pastes into it.
final class DesktopChannel: NSObject {
  static var shared: DesktopChannel?

  let channel: FlutterMethodChannel
  weak var window: NSWindow?
  /// Last app other than Ovoz that was frontmost.
  private var lastOtherApp: NSRunningApplication?
  /// App to paste into, captured when recording starts.
  private var target: NSRunningApplication?

  init(messenger: FlutterBinaryMessenger, window: NSWindow) {
    channel = FlutterMethodChannel(name: "uz.ovoz/desktop", binaryMessenger: messenger)
    self.window = window
    super.init()
    if let f = NSWorkspace.shared.frontmostApplication, f.processIdentifier != getpid() { lastOtherApp = f }
    NSWorkspace.shared.notificationCenter.addObserver(
      self, selector: #selector(appActivated(_:)),
      name: NSWorkspace.didActivateApplicationNotification, object: nil)
    channel.setMethodCallHandler { [weak self] call, result in self?.handle(call, result) }
  }

  @objc private func appActivated(_ n: Notification) {
    guard let app = n.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
    if app.processIdentifier != getpid() { lastOtherApp = app }
  }

  func emit(_ event: String) { channel.invokeMethod("event", arguments: event) }

  private func handle(_ call: FlutterMethodCall, _ result: @escaping FlutterResult) {
    let args = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "captureTarget":
      if let f = NSWorkspace.shared.frontmostApplication, f.processIdentifier != getpid() {
        target = f
      } else {
        target = lastOtherApp
      }
      result(target != nil)
    case "caretRect":
      result(caretRect())
    case "paste":
      paste(result)
    case "isTrusted":
      result(trusted(prompt: args["prompt"] as? Bool ?? false))
    case "openAccessibilitySettings":
      if let url = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility") {
        NSWorkspace.shared.open(url)
      }
      result(nil)
    case "showInactive":
      window?.orderFrontRegardless()
      result(nil)
    case "activate":
      NSApp.activate(ignoringOtherApps: true)
      window?.makeKeyAndOrderFront(nil)
      result(nil)
    case "setOverlay":
      let on = args["on"] as? Bool ?? false
      if let w = window {
        w.isOpaque = false
        w.backgroundColor = .clear
        w.hasShadow = !on
        w.level = on ? .floating : .normal
        w.collectionBehavior = on ? [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary] : [.managed]
      }
      result(nil)
    case "setDockIcon":
      let visible = args["visible"] as? Bool ?? true
      NSApp.setActivationPolicy(visible ? .regular : .accessory)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func trusted(prompt: Bool) -> Bool {
    let opts = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: prompt] as CFDictionary
    return AXIsProcessTrustedWithOptions(opts)
  }

  /// Text cursor (or focused field) in global top-left coordinates, the same space window_manager uses.
  private func caretRect() -> [String: Any]? {
    guard AXIsProcessTrusted() else { return nil }
    let system = AXUIElementCreateSystemWide()
    var focusedRef: CFTypeRef?
    guard AXUIElementCopyAttributeValue(system, kAXFocusedUIElementAttribute as CFString, &focusedRef) == .success,
      let focusedRef, CFGetTypeID(focusedRef) == AXUIElementGetTypeID()
    else { return nil }
    let element = focusedRef as! AXUIElement

    var rangeRef: CFTypeRef?
    if AXUIElementCopyAttributeValue(element, kAXSelectedTextRangeAttribute as CFString, &rangeRef) == .success,
      let rangeRef, CFGetTypeID(rangeRef) == AXValueGetTypeID()
    {
      var range = CFRange()
      if AXValueGetValue(rangeRef as! AXValue, .cfRange, &range) {
        // Some apps return an empty rect for a zero-length range: retry with the previous character.
        let tries = [range, CFRange(location: max(range.location - 1, 0), length: 1)]
        for var r in tries {
          guard let rv = AXValueCreate(.cfRange, &r) else { continue }
          var boundsRef: CFTypeRef?
          if AXUIElementCopyParameterizedAttributeValue(
            element, kAXBoundsForRangeParameterizedAttribute as CFString, rv, &boundsRef) == .success,
            let boundsRef, CFGetTypeID(boundsRef) == AXValueGetTypeID()
          {
            var rect = CGRect.zero
            if AXValueGetValue(boundsRef as! AXValue, .cgRect, &rect), rect.height > 0,
              !(rect.origin.x == 0 && rect.origin.y == 0)
            {
              let x = r.location == range.location ? rect.minX : rect.maxX
              return ["x": Double(x), "y": Double(rect.minY), "w": 2.0, "h": Double(rect.height), "kind": "caret"]
            }
          }
        }
      }
    }
    // Fallback: the focused text field itself.
    var posRef: CFTypeRef?
    var sizeRef: CFTypeRef?
    if AXUIElementCopyAttributeValue(element, kAXPositionAttribute as CFString, &posRef) == .success,
      AXUIElementCopyAttributeValue(element, kAXSizeAttribute as CFString, &sizeRef) == .success,
      let posRef, let sizeRef
    {
      var p = CGPoint.zero
      var s = CGSize.zero
      if AXValueGetValue(posRef as! AXValue, .cgPoint, &p), AXValueGetValue(sizeRef as! AXValue, .cgSize, &s),
        s.width > 0, s.height > 0, s.height < 400
      {
        return ["x": Double(p.x), "y": Double(p.y), "w": Double(s.width), "h": Double(s.height), "kind": "field"]
      }
    }
    return nil
  }

  private func paste(_ result: @escaping FlutterResult) {
    guard AXIsProcessTrusted() else {
      result(false)
      return
    }
    let send = {
      let src = CGEventSource(stateID: .combinedSessionState)
      let v: CGKeyCode = 9  // kVK_ANSI_V
      let down = CGEvent(keyboardEventSource: src, virtualKey: v, keyDown: true)
      down?.flags = .maskCommand
      let up = CGEvent(keyboardEventSource: src, virtualKey: v, keyDown: false)
      up?.flags = .maskCommand
      down?.post(tap: .cghidEventTap)
      up?.post(tap: .cghidEventTap)
      result(true)
    }
    if let app = target ?? lastOtherApp,
      NSWorkspace.shared.frontmostApplication?.processIdentifier != app.processIdentifier
    {
      app.activate(options: [])
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.3, execute: send)
    } else {
      DispatchQueue.main.asyncAfter(deadline: .now() + 0.05, execute: send)
    }
  }
}
