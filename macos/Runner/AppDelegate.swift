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

  /// Whether the standard window buttons should be on screen. Visibility is
  /// stored separately from placement because the folded capsule only hides
  /// the buttons; it never moves them back to AppKit's default spot.
  private var trafficLightsVisible = true

  /// Target center of the *close* button in window content coordinates
  /// (origin top-left, y growing down), pushed by Dart's
  /// `setTrafficLightsCenter`. The other two buttons follow with the native
  /// relative offsets AppKit reported when the baseline was captured, so the
  /// system's own spacing between the buttons is preserved. `nil` puts the
  /// buttons back on AppKit's default centers.
  private var trafficLightsTarget: CGPoint?

  /// Native center of each standard button in window content top-left
  /// coordinates (origin top-left, y growing down), captured from AppKit's
  /// own placement before the first relocation. Target placement offsets the
  /// other buttons by the native delta from the close button so the system's
  /// own spacing survives across the main window and the full-screen titlebar
  /// window.
  private var trafficLightsDefaultCenters: [NSWindow.ButtonType: CGPoint] = [:]

  /// Native local frames captured with [trafficLightsDefaultCenters]:
  /// `nil` target restores these exact AppKit frames. Both the normal
  /// titlebar and the full-screen `NSToolbarFullScreenWindow` titlebar view
  /// use the same local button frames, so a local restore stays faithful even
  /// while AppKit hosts the titlebar in another window.
  private var trafficLightsDefaultFrames: [NSWindow.ButtonType: CGRect] = [:]

  /// Observers that tell us AppKit has laid the titlebar out again. A resize,
  /// key/main change, screen change, deminiaturize or full-screen round trip
  /// resets the standard buttons to AppKit's own placement, so the target has
  /// to be re-applied afterwards. `didUpdate` is coalesced behind the same
  /// cheap check as the rest, which never touches a frame that is already on
  /// target.
  private var trafficLightsObservers: [NSObjectProtocol] = []
  private var trafficLightsReapplyScheduled = false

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
            self.setTrafficLightsVisible(visible, window: window)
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

  private func setTrafficLightsVisible(_ visible: Bool, window: NSWindow) {
    trafficLightsVisible = visible
    syncTrafficLightsVisibility(window: window)
  }

  private func syncTrafficLightsVisibility(window: NSWindow) {
    for type in AppDelegate.trafficLightButtons {
      guard let button = window.standardWindowButton(type) else { continue }
      let hidden = !trafficLightsVisible
      if button.isHidden != hidden {
        button.isHidden = hidden
      }
    }
  }

  /// Applies [target] (close-button center in window content coordinates) or,
  /// for `nil`, hands the buttons back to AppKit's own layout.
  ///
  /// Visibility and placement stay independent: the folded capsule only stops
  /// drawing the buttons, it does not move them back to AppKit's default spot
  /// (the target is cleared separately when the sidebar header unmounts).
  private func setTrafficLightsCenter(_ target: CGPoint?, window: NSWindow) {
    let wasPositioned = trafficLightsTarget != nil
    trafficLightsTarget = target
    installTrafficLightsObservers(for: window)
    guard let target = target else {
      restoreTrafficLightsDefaultCenters(window: window)
      return
    }
    // Capture AppKit's own placement before the first move of each placement
    // cycle. While no target is active the buttons sit at AppKit's default
    // position, so recapturing here also refreshes the baseline after a
    // window restyle or a full-screen round trip.
    if !wasPositioned || trafficLightsDefaultCenters.count != AppDelegate.trafficLightButtons.count {
      captureTrafficLightsDefaultCenters(window: window)
    }
    applyTrafficLightsCenter(target, window: window)
  }

  /// Converts a content top-left point into screen coordinates through the
  /// main window. Screen space is the one coordinate system shared with the
  /// separate `NSToolbarFullScreenWindow` AppKit moves the standard buttons
  /// into while the window is full screen.
  private func screenPoint(
    forContentTopLeft point: CGPoint,
    window: NSWindow,
    contentView: NSView
  ) -> CGPoint {
    let bounds = contentView.bounds
    let local: CGPoint
    if contentView.isFlipped {
      local = CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y)
    } else {
      local = CGPoint(x: bounds.minX + point.x, y: bounds.maxY - point.y)
    }
    let windowBase = contentView.convert(local, to: nil)
    return window.convertPoint(toScreen: windowBase)
  }

  /// Converts a screen point back into the main content view's top-left
  /// coordinates (origin top-left, y growing down).
  private func contentTopLeftPoint(
    fromScreenPoint point: CGPoint,
    window: NSWindow,
    contentView: NSView
  ) -> CGPoint {
    let windowBase = window.convertPoint(fromScreen: point)
    let local = contentView.convert(windowBase, from: nil)
    let bounds = contentView.bounds
    if contentView.isFlipped {
      return CGPoint(x: local.x - bounds.minX, y: local.y - bounds.minY)
    }
    return CGPoint(x: local.x - bounds.minX, y: bounds.maxY - local.y)
  }

  /// Records where AppKit itself puts each standard button: both its content
  /// top-left center (used to keep the native relative offsets while moving
  /// the group) and its local frame (used to restore AppKit's own placement).
  /// This is only called while the buttons still have their native frames.
  private func captureTrafficLightsDefaultCenters(window: NSWindow) {
    guard let contentView = window.contentView else { return }
    var centers: [NSWindow.ButtonType: CGPoint] = [:]
    var frames: [NSWindow.ButtonType: CGRect] = [:]
    for type in AppDelegate.trafficLightButtons {
      guard let button = window.standardWindowButton(type),
        let buttonWindow = button.window
      else { return }
      let center = CGPoint(x: button.bounds.midX, y: button.bounds.midY)
      let centerWindow = button.convert(center, to: nil)
      let centerScreen = buttonWindow.convertPoint(toScreen: centerWindow)
      centers[type] = contentTopLeftPoint(
        fromScreenPoint: centerScreen,
        window: window,
        contentView: contentView
      )
      frames[type] = button.frame
    }
    guard centers.count == AppDelegate.trafficLightButtons.count,
      frames.count == AppDelegate.trafficLightButtons.count
    else { return }
    trafficLightsDefaultCenters = centers
    trafficLightsDefaultFrames = frames
  }

  private func restoreTrafficLightsDefaultCenters(window: NSWindow) {
    guard trafficLightsDefaultFrames.count == AppDelegate.trafficLightButtons.count else {
      return
    }
    for (type, frame) in trafficLightsDefaultFrames {
      guard let button = window.standardWindowButton(type) else { continue }
      if button.frame != frame {
        button.frame = frame
      }
    }
  }

  /// Moves the standard buttons so the close button's center lands on
  /// [target] while every button keeps its native offset from the close
  /// button. Frames are only written when a button is actually off target, so
  /// a `didUpdate` storm (for example mouse movement) cannot jitter or drift
  /// them.
  private func applyTrafficLightsCenter(_ target: CGPoint, window: NSWindow) {
    guard let contentView = window.contentView,
      let closeDefault = trafficLightsDefaultCenters[.closeButton]
    else { return }
    for type in AppDelegate.trafficLightButtons {
      guard let button = window.standardWindowButton(type),
        let defaultCenter = trafficLightsDefaultCenters[type]
      else { continue }
      let desired = CGPoint(
        x: target.x + defaultCenter.x - closeDefault.x,
        y: target.y + defaultCenter.y - closeDefault.y
      )
      placeTrafficLight(
        button,
        atContentTopLeftCenter: desired,
        window: window,
        contentView: contentView
      )
    }
  }

  /// Places [button]'s bounds center on [center] (content top-left
  /// coordinates). The conversion goes through screen space so it also works
  /// while full screen, when AppKit hosts the standard buttons in a separate
  /// `NSToolbarFullScreenWindow`; each hop uses AppKit's own coordinate
  /// conversion, and the origin is derived from the destination minus the
  /// button's half-size. Unlike offsetting by `bounds.mid` measured in button
  /// coordinates, this never adds the superview origin on top of a relative
  /// delta.
  private func placeTrafficLight(
    _ button: NSButton,
    atContentTopLeftCenter center: CGPoint,
    window: NSWindow,
    contentView: NSView
  ) {
    guard let superview = button.superview, let buttonWindow = button.window else { return }
    let centerScreen = screenPoint(
      forContentTopLeft: center,
      window: window,
      contentView: contentView
    )
    let centerInButtonWindow = buttonWindow.convertPoint(fromScreen: centerScreen)
    let centerLocal = superview.convert(centerInButtonWindow, from: nil)
    let bounds = button.bounds
    let desiredOrigin = CGPoint(
      x: centerLocal.x - (bounds.midX - bounds.minX),
      y: centerLocal.y - (bounds.midY - bounds.minY)
    )
    let frame = button.frame
    guard abs(frame.origin.x - desiredOrigin.x) >= 0.01
      || abs(frame.origin.y - desiredOrigin.y) >= 0.01
    else { return }
    button.frame = CGRect(origin: desiredOrigin, size: frame.size)
  }

  /// Re-applies the target after anything that makes AppKit lay the titlebar
  /// out again: resize, generic window updates, becoming key/main, deminiaturize,
  /// moving to another display and the full-screen round trip. The work is
  /// deferred one runloop turn because the notification usually arrives before
  /// AppKit has finished its own layout, and coalesced so one turn never runs
  /// the layout pass more than once.
  private func installTrafficLightsObservers(for window: NSWindow) {
    guard trafficLightsObservers.isEmpty else { return }
    let names: [Notification.Name] = [
      NSWindow.didResizeNotification,
      NSWindow.didUpdateNotification,
      NSWindow.didBecomeKeyNotification,
      NSWindow.didBecomeMainNotification,
      NSWindow.didChangeScreenNotification,
      NSWindow.didDeminiaturizeNotification,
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
    trafficLightsReapplyScheduled = false
  }

  private func scheduleTrafficLightsReapply() {
    guard trafficLightsTarget != nil, !trafficLightsReapplyScheduled else { return }
    trafficLightsReapplyScheduled = true
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.trafficLightsReapplyScheduled = false
      guard let window = self.mainFlutterWindow,
        let target = self.trafficLightsTarget
      else { return }
      self.syncTrafficLightsVisibility(window: window)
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
