import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private let directoryAccess = ScopedDirectoryAccess()
  private var directoryTerminationObserver: NSObjectProtocol?
  private var directoryPanel: NSOpenPanel?
  // Native traffic light placement (`design-spec.md` §4, §7.1): the sidebar
  // header asks for the window buttons' vertical center while it owns the
  // navigation controls. AppKit lays the buttons out on its own schedule (for
  // example on resize), so the request is remembered and re-applied.
  private var trafficLightsDefaultTopInset: CGFloat?
  private var trafficLightsTargetTopInset: CGFloat?
  private var trafficLightsLayoutObserver: NSObjectProtocol?

  override func applicationDidFinishLaunching(_ notification: Notification) {
      directoryTerminationObserver = NotificationCenter.default.addObserver(
        forName: NSApplication.willTerminateNotification, object: nil, queue: .main
      ) { [weak self] _ in self?.directoryAccess.close() }
      let controller: FlutterViewController = mainFlutterWindow?.contentViewController as! FlutterViewController
      let methodChannel = FlutterMethodChannel(name: "venera/method_channel", binaryMessenger: controller.engine.binaryMessenger)

      methodChannel.setMethodCallHandler { (call, result) in
        switch call.method {
        case "setTrafficLightsVisible":
          let visible: Bool
          if let value = call.arguments as? Bool {
            visible = value
          } else if let number = call.arguments as? NSNumber {
            visible = number.boolValue
          } else {
            result(FlutterError(code: "invalid_arguments", message: "Expected a boolean visibility flag", details: nil))
            return
          }
          DispatchQueue.main.async {
            guard let window = self.mainFlutterWindow else {
              result(false)
              return
            }
            let buttons: [NSWindow.ButtonType] = [
              .closeButton,
              .miniaturizeButton,
              .zoomButton,
            ]
            for type in buttons {
              window.standardWindowButton(type)?.isHidden = !visible
            }
            result(true)
          }
        case "setTrafficLightsVerticalCenter":
          guard let arguments = call.arguments as? [String: Any] else {
            result(FlutterError(code: "invalid_arguments", message: "Expected a vertical center argument map", details: nil))
            return
          }
          let center = (arguments["centerY"] as? NSNumber).map { CGFloat(truncating: $0) }
          DispatchQueue.main.async {
            guard let window = self.mainFlutterWindow else {
              result(false)
              return
            }
            self.alignTrafficLights(center: center, in: window)
            result(true)
          }
        case "getProxy":
            if let proxySettings = CFNetworkCopySystemProxySettings()?.takeUnretainedValue() as NSDictionary? {
                if let httpProxy = proxySettings[kCFNetworkProxiesHTTPProxy] as? String,
                   let httpPort = proxySettings[kCFNetworkProxiesHTTPPort] as? Int {
                    let proxyConfig = "\(httpProxy):\(httpPort)"
                    result(proxyConfig)
                } else if let socksProxy = proxySettings[kCFNetworkProxiesSOCKSProxy] as? String,
                          let socksPort = proxySettings[kCFNetworkProxiesSOCKSPort] as? Int {
                    let proxyConfig = "\(socksProxy):\(socksPort)"
                    result(proxyConfig)
                } else {
                    result("")
                }
            } else {
                result("")
            }
        case "getDirectoryPath":
          self.getDirectoryPath(result: result)
        case "restoreDirectoryAccess":
          result(self.directoryAccess.restorePersisted())
        case "releaseDirectoryAccess", "retainDirectoryAccessForSession":
          guard let token = call.arguments as? String else {
            result(FlutterError(code: "invalid_arguments", message: "Missing directory token", details: nil))
            return
          }
          do {
            if call.method == "releaseDirectoryAccess" { self.directoryAccess.release(token) }
            else { try self.directoryAccess.retainForSession(token) }
            result(nil)
          } catch {
            result(FlutterError(code: "directory_access", message: String(describing: error), details: nil))
          }
        default:
          result(FlutterMethodNotImplemented)
        }
      }

      let clipboardChannel = FlutterMethodChannel(name: "venera/clipboard", binaryMessenger: controller.engine.binaryMessenger)

      clipboardChannel.setMethodCallHandler { (call, result) in
        switch call.method {
        case "writeImageToClipboard":
          guard let arguments = call.arguments as? [String: Any],
            let data = arguments["data"] as? FlutterStandardTypedData else {
            result(FlutterError(code: "INVALID_ARGUMENTS", message: "Invalid arguments", details: nil))
            return
          }

          guard let image = NSImage(data: data.data) else {
            result(FlutterError(code: "INVALID_IMAGE", message: "Could not create image from data", details: nil))
            return
          }

          let pasteboard = NSPasteboard.general
          pasteboard.clearContents()
          pasteboard.writeObjects([image])
          result(true)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }

  /// Moves the standard window buttons so their vertical center sits [center]
  /// logical points below the top of the window content. `nil` returns them to
  /// the position AppKit gave them.
  ///
  /// The Flutter sidebar header lives in a floating panel inset by the design
  /// system's small spacing, so its controls sit below the native title bar
  /// strip; without this the traffic lights and the header controls are not on
  /// one horizontal center line (`design-spec.md` §4, §7.1).
  private func alignTrafficLights(center: CGFloat?, in window: NSWindow) {
    if let observer = trafficLightsLayoutObserver {
      NotificationCenter.default.removeObserver(observer)
      trafficLightsLayoutObserver = nil
    }
    trafficLightsTargetTopInset = center
    if center != nil {
      // AppKit repositions the standard buttons on window layout changes; the
      // remembered request is re-applied so the alignment survives them.
      trafficLightsLayoutObserver = NotificationCenter.default.addObserver(
        forName: NSWindow.didResizeNotification, object: window, queue: .main
      ) { [weak self] _ in
        guard let self = self,
              let window = self.mainFlutterWindow,
              let target = self.trafficLightsTargetTopInset else { return }
        self.moveTrafficLights(center: target, in: window)
      }
    }
    moveTrafficLights(center: center, in: window)
  }

  private func moveTrafficLights(center: CGFloat?, in window: NSWindow) {
    guard let content = window.contentView, content.bounds.height > 0,
          let close = window.standardWindowButton(.closeButton) else { return }
    let buttons = [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton]
      .compactMap { window.standardWindowButton($0) }
    guard !buttons.isEmpty else { return }
    let currentCenter = close.convert(
      CGPoint(x: close.bounds.midX, y: close.bounds.midY), to: nil
    )
    let currentTopInset = contentTopInset(of: currentCenter, in: content)
    let targetTopInset: CGFloat
    if let center = center {
      if trafficLightsDefaultTopInset == nil {
        trafficLightsDefaultTopInset = currentTopInset
      }
      targetTopInset = center
    } else {
      guard let base = trafficLightsDefaultTopInset else { return }
      targetTopInset = base
      trafficLightsDefaultTopInset = nil
    }
    // Window coordinates grow upwards; a control further below the content's
    // top edge sits lower in window coordinates.
    let deltaY = currentTopInset - targetTopInset
    guard abs(deltaY) > 0.01 else { return }
    for button in buttons {
      guard let superview = button.superview else { continue }
      let origin = superview.convert(CGPoint.zero, to: nil)
      let unit = superview.convert(CGPoint(x: 0, y: 1), to: nil)
      let direction: CGFloat = unit.y >= origin.y ? 1 : -1
      button.frame.origin.y += deltaY * direction
    }
  }

  /// Distance in points from the top edge of [content] down to [point], which
  /// is expressed in the window's own (bottom-left origin) coordinates.
  private func contentTopInset(of point: CGPoint, in content: NSView) -> CGFloat {
    let local = content.convert(point, from: nil)
    return content.isFlipped ? local.y : content.bounds.height - local.y
  }

  private func getDirectoryPath(result: @escaping FlutterResult) {
      guard directoryPanel == nil else {
          result(FlutterError(code: "picker_busy", message: "Directory picker is already open", details: nil))
          return
      }
      let panel = NSOpenPanel()
      directoryPanel = panel
      panel.canChooseDirectories = true
      panel.canChooseFiles = false
      panel.allowsMultipleSelection = false
      panel.begin { [weak self] response in
          guard let self = self else {
              result(FlutterError(code: "picker_closed", message: "Directory picker owner closed", details: nil))
              return
          }
          self.directoryPanel = nil
          guard response == .OK, let url = panel.urls.first else { result(nil); return }
          do { result(try self.directoryAccess.acquire(url)) }
          catch { result(FlutterError(code: "directory_access", message: String(describing: error), details: nil)) }
      }
  }

  override func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
    return true
  }

  override func applicationSupportsSecureRestorableState(_ app: NSApplication) -> Bool {
    return true
  }
}
