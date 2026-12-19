import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private let directoryAccess = ScopedDirectoryAccess()
  private var directoryTerminationObserver: NSObjectProtocol?
  private var directoryPanel: NSOpenPanel?

  /// The three standard window buttons the side tab bar's sidebar header owns
  /// (`design-spec.md` §4). AppKit keeps drawing them — flat native colours and
  /// the zoom button's Move & Resize / Fill & Arrange / Enter Full Screen menu
  /// are lost as soon as Flutter draws its own dots — so this file only ever
  /// shows/hides them and translates their frames.
  private static let trafficLightButtons: [NSWindow.ButtonType] = [
    .closeButton,
    .miniaturizeButton,
    .zoomButton,
  ]

  /// Target center of the *close* button in window content coordinates (origin
  /// top-left, y growing down), pushed by Dart's `setTrafficLightsCenter`. The
  /// other two buttons follow by the same delta, so the native 20pt spacing
  /// between the button centers is preserved. `nil` leaves the buttons where
  /// AppKit put them.
  private var trafficLightsTarget: CGPoint?

  /// Frame each button had in its own superview before the first relocation:
  /// the reference AppKit's default layout is restored from.
  private var trafficLightsDefaultFrames: [NSWindow.ButtonType: CGRect] = [:]

  /// Observers that make AppKit lay the titlebar out again (or move the window
  /// to another display / full screen state). Each one re-applies the target on
  /// the next runloop turn; without them the buttons snap back to AppKit's
  /// default position on the first resize, key change or full-screen round
  /// trip.
  private var trafficLightsObservers: [NSObjectProtocol] = []

  override func applicationDidFinishLaunching(_ notification: Notification) {
      directoryTerminationObserver = NotificationCenter.default.addObserver(
        forName: NSApplication.willTerminateNotification, object: nil, queue: .main
      ) { [weak self] _ in
        self?.directoryAccess.close()
        self?.teardownTrafficLightsObservers()
      }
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
            for type in AppDelegate.trafficLightButtons {
              window.standardWindowButton(type)?.isHidden = !visible
            }
            // Visibility and placement stay independent: the folded capsule
            // only stops drawing the buttons, it does not move them back to
            // AppKit's default spot (the target is cleared separately when the
            // sidebar header unmounts).
            result(true)
          }
        case "setTrafficLightsCenter":
          let target: CGPoint?
          if call.arguments == nil || call.arguments is NSNull {
            target = nil
          } else if let arguments = call.arguments as? [String: Any],
            let x = (arguments["x"] as? NSNumber)?.doubleValue,
            let y = (arguments["y"] as? NSNumber)?.doubleValue {
            target = CGPoint(x: x, y: y)
          } else {
            result(FlutterError(code: "invalid_arguments", message: "Expected a {x, y} center or null", details: nil))
            return
          }
          DispatchQueue.main.async {
            guard let window = self.mainFlutterWindow else {
              result(false)
              return
            }
            self.setTrafficLightsCenter(target, window: window)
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

  // MARK: - Native traffic lights placement

  /// Records the frame AppKit gives each standard button before the first
  /// relocation; that is what `setTrafficLightsCenter(nil)` restores.
  private func refreshTrafficLightsBaseline(window: NSWindow) {
    for type in AppDelegate.trafficLightButtons {
      guard let button = window.standardWindowButton(type) else { continue }
      trafficLightsDefaultFrames[type] = button.frame
    }
  }

  /// Applies [target] (close-button center in window content coordinates) or,
  /// for `nil`, hands the buttons back to AppKit's own layout.
  private func setTrafficLightsCenter(_ target: CGPoint?, window: NSWindow) {
    trafficLightsTarget = target
    installTrafficLightsObservers(for: window)
    guard let target = target else {
      // Clearing the request restores the recorded default placement. The
      // baseline is refreshed again by the observers below while no target is
      // active, so a later full-screen or titlebar layout change cannot leave a
      // stale reference behind.
      for (type, frame) in trafficLightsDefaultFrames {
        window.standardWindowButton(type)?.frame = frame
      }
      return
    }
    applyTrafficLightsCenter(target, window: window)
  }

  /// Moves the three standard buttons so the close button's center lands on
  /// [target], keeping their native relative placement: every button shifts by
  /// the same *window* delta, so the system's own 20pt center spacing survives.
  ///
  /// All conversions go through AppKit instead of hand-written sign flips,
  /// which is what makes this work for flipped and unflipped views alike:
  ///
  /// 1. the target (content coordinates, origin top-left, y down) becomes a
  ///    window point through `contentView` (accounting for `isFlipped`);
  /// 2. the close button's current center becomes a window point through the
  ///    button itself;
  /// 3. `delta = targetWindow - closeCenterWindow` is the shift every button
  ///    needs in window space;
  /// 4. each button's desired window center is converted back into *its own*
  ///    superview, and its frame is moved so its bounds center lands there.
  private func applyTrafficLightsCenter(_ target: CGPoint, window: NSWindow) {
    guard let contentView = window.contentView else { return }
    let buttons = AppDelegate.trafficLightButtons.compactMap {
      window.standardWindowButton($0)
    }
    guard buttons.count == AppDelegate.trafficLightButtons.count,
      let closeButton = buttons.first
    else { return }

    // Only the first relocation records the baseline: later ones would record
    // the already moved frames (`setTrafficLightsCenter(nil)` and the observers
    // keep the baseline fresh while no target is active).
    if trafficLightsDefaultFrames.isEmpty {
      refreshTrafficLightsBaseline(window: window)
    }

    let contentPoint = contentView.isFlipped
      ? target
      : CGPoint(x: target.x, y: contentView.bounds.height - target.y)
    let targetWindow = contentView.convert(contentPoint, to: nil)

    let closeCenter = CGPoint(
      x: closeButton.bounds.midX,
      y: closeButton.bounds.midY
    )
    let closeCenterWindow = closeButton.convert(closeCenter, to: nil)
    let delta = CGPoint(
      x: targetWindow.x - closeCenterWindow.x,
      y: targetWindow.y - closeCenterWindow.y
    )
    // Already in place. Stopping here is also what keeps the re-apply below
    // from looping: moving a frame triggers another `didUpdateNotification`,
    // whose re-apply then measures a sub-0.5pt delta and returns.
    guard abs(delta.x) >= 0.5 || abs(delta.y) >= 0.5 else { return }

    for button in buttons {
      guard let superview = button.superview else { continue }
      let center = CGPoint(x: button.bounds.midX, y: button.bounds.midY)
      let currentWindow = button.convert(center, to: nil)
      let desiredWindow = CGPoint(
        x: currentWindow.x + delta.x,
        y: currentWindow.y + delta.y
      )
      // Back into the button's own superview, whatever its orientation is, and
      // translate the frame so the bounds center lands on that point.
      let desiredLocal = superview.convert(desiredWindow, from: nil)
      button.frame = button.frame.offsetBy(
        dx: desiredLocal.x - center.x,
        dy: desiredLocal.y - center.y
      )
    }
  }

  /// Re-applies the target after anything that makes AppKit lay the titlebar
  /// out again: resize, generic window updates, becoming key, moving to another
  /// display and the full-screen round trip. The work is deferred one runloop
  /// turn because the notification usually arrives before AppKit has finished
  /// its own layout.
  private func installTrafficLightsObservers(for window: NSWindow) {
    guard trafficLightsObservers.isEmpty else { return }
    let names: [Notification.Name] = [
      NSWindow.didResizeNotification,
      NSWindow.didUpdateNotification,
      NSWindow.didBecomeKeyNotification,
      NSWindow.didChangeScreenNotification,
      NSWindow.didEnterFullScreenNotification,
      NSWindow.didExitFullScreenNotification,
    ]
    for name in names {
      let observer = NotificationCenter.default.addObserver(
        forName: name, object: window, queue: .main
      ) { [weak self] _ in self?.scheduleTrafficLightsReapply() }
      trafficLightsObservers.append(observer)
    }
  }

  private func teardownTrafficLightsObservers() {
    for observer in trafficLightsObservers {
      NotificationCenter.default.removeObserver(observer)
    }
    trafficLightsObservers.removeAll()
  }

  private func scheduleTrafficLightsReapply() {
    DispatchQueue.main.async { [weak self] in
      guard let self = self, let window = self.mainFlutterWindow else { return }
      guard let target = self.trafficLightsTarget else {
        // No target: AppKit owns the layout, so refresh the default baseline
        // instead of fighting it. A full-screen round trip or a titlebar
        // change then leaves a usable reference for the next restore.
        self.refreshTrafficLightsBaseline(window: window)
        return
      }
      self.applyTrafficLightsCenter(target, window: window)
    }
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
