import Cocoa
import FlutterMacOS

@main
class AppDelegate: FlutterAppDelegate {
  private let directoryAccess = ScopedDirectoryAccess()
  private var directoryTerminationObserver: NSObjectProtocol?
  private var directoryPanel: NSOpenPanel?
  private var methodChannel: FlutterMethodChannel?

  /// The three standard window buttons the side tab bar's sidebar header owns
  /// (`design-spec.md` §4).
  ///
  /// Two-layer model: Flutter draws the only visible traffic-light dots (flat
  /// 12pt circles that move in the same frame as the sidebar), while the
  /// native AppKit standard buttons sit on top of them as a near-zero-alpha
  /// hit layer. `NSView.hitTest` does not look at `alphaValue`, so a button with
  /// `alphaValue = 0.001` stays unhidden and enabled: hovering the green dot
  /// still opens the native window-management menu (Move & Resize / Fill &
  /// Arrange / Full Screen / Move To ...) and clicking performs the native
  /// window action. The buttons are never disabled (`isEnabled = false`) or
  /// hidden while the overlay is active.
  private static let trafficLightButtons: [NSWindow.ButtonType] = [
    .closeButton,
    .miniaturizeButton,
    .zoomButton,
  ]

  /// Whether the standard window buttons should be on screen. In the top tab
  /// bar form they are visible with their native appearance; in the side tab
  /// bar form the visible dots are drawn by Flutter and only the translucent
  /// hit layer (overlay centers below) is used.
  private var trafficLightsVisible = true

  /// Window-content top-left center for each native button in close/minimize/
  /// zoom order. Empty means no overlay: the buttons keep AppKit's default
  /// frames and full opacity. Non-empty (always 3 centers) means the near-zero
  /// alpha hit layer is placed on the Flutter dots.
  private var trafficLightsOverlayCenters: [CGPoint] = []

  /// Native local frames captured before the first relocation of a placement
  /// cycle, used to restore AppKit's own placement when the overlay clears.
  /// Emptied after restore so a later cycle captures a fresh baseline.
  private var trafficLightsDefaultFrames: [NSWindow.ButtonType: CGRect] = [:]

  private var trafficLightsOverlayActive: Bool {
    !trafficLightsOverlayCenters.isEmpty
  }

  /// Observers that tell us AppKit has laid the titlebar out again. A resize,
  /// key/main change, screen change, deminiaturize or full-screen round trip
  /// can make AppKit reset the standard buttons, so both the hidden state and
  /// the overlay placement have to be re-applied afterwards. `didUpdate` is
  /// coalesced behind the same cheap check as the rest, and only affects the
  /// invisible hit layer, never the visible Flutter dots.
  private var trafficLightsObservers: [NSObjectProtocol] = []
  private var trafficLightsReapplyScheduled = false

  /// Last hover state sent to Dart over `trafficLightsHover`, used to avoid
  /// redundant channel calls. The Flutter dots animate darken + icons from
  /// this event while AppKit still owns the actual mouse clicks and the green
  /// button's native window-management menu.
  private var trafficLightsHoverSent = false

  /// Receives tracking-area enter/exit events from the three transparent
  /// standard buttons. Holds the set of currently entered button indices so
  /// moving directly between adjacent dots keeps hover active.
  private lazy var trafficLightsHoverTracker: TrafficLightHoverTracker = {
    let tracker = TrafficLightHoverTracker()
    tracker.onHoverChanged = { [weak self] hovered in
      self?.setTrafficLightsHover(hovered)
    }
    return tracker
  }()

  /// Tracking areas installed on the native standard buttons while the
  /// overlay hit layer is active. Kept alongside the owning button so removal
  /// only touches our own areas and is idempotent.
  private var trafficLightsTrackingAreas: [(button: NSButton, area: NSTrackingArea)] = []

  override func applicationDidFinishLaunching(_ notification: Notification) {
      directoryTerminationObserver = NotificationCenter.default.addObserver(
        forName: NSApplication.willTerminateNotification, object: nil, queue: .main
      ) { [weak self] _ in
        self?.directoryAccess.close()
        self?.removeTrafficLightsTracking()
        self?.teardownTrafficLightsObservers()
      }
      let controller: FlutterViewController = mainFlutterWindow?.contentViewController as! FlutterViewController
      let methodChannel = FlutterMethodChannel(name: "venera/method_channel", binaryMessenger: controller.engine.binaryMessenger)
      self.methodChannel = methodChannel

      methodChannel.setMethodCallHandler { (call, result) in
        switch call.method {
        case "setTrafficLightsState":
          guard let arguments = call.arguments as? [String: Any],
            let rawCenters = arguments["centers"]
          else {
            result(FlutterError(code: "INVALID_ARGUMENTS", message: "Expected {visible, centers} map", details: nil))
            return
          }
          let visible: Bool
          if let value = arguments["visible"] as? Bool {
            visible = value
          } else if let number = arguments["visible"] as? NSNumber {
            visible = number.boolValue
          } else {
            result(FlutterError(code: "INVALID_ARGUMENTS", message: "Expected boolean visible flag", details: nil))
            return
          }
          let centers: [CGPoint]?
          if rawCenters is NSNull {
            centers = nil
          } else if let items = rawCenters as? [Any], items.count == 3 {
            var parsed: [CGPoint] = []
            for item in items {
              guard let center = item as? [String: Any],
                let x = (center["x"] as? NSNumber)?.doubleValue,
                let y = (center["y"] as? NSNumber)?.doubleValue
              else {
                result(FlutterError(code: "INVALID_ARGUMENTS", message: "Expected null or 3 {x, y} centers", details: nil))
                return
              }
              parsed.append(CGPoint(x: x, y: y))
            }
            centers = parsed
          } else {
            result(FlutterError(code: "INVALID_ARGUMENTS", message: "Expected null or 3 {x, y} centers", details: nil))
            return
          }
          DispatchQueue.main.async {
            guard let window = self.mainFlutterWindow else {
              result(false)
              return
            }
            self.setTrafficLightsState(visible: visible, centers: centers, window: window)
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

  // MARK: - Native traffic lights hit layer

  /// Applies visibility and overlay placement together in one atomic call.
  ///
  /// Entering an overlay cycle (was empty, now non-empty) captures AppKit's
  /// default frames before the first move if no baseline exists yet. Leaving
  /// the overlay (was non-empty, now nil) restores those default frames and
  /// clears the recorded baseline so a later cycle captures again. The new
  /// visible flag and centers are written before a single
  /// [applyTrafficLightsState] pass that sets hidden, alpha and placement
  /// together, so no intermediate frame can show native buttons at alpha 1 or
  /// unplaced while visible is already true.
  private func setTrafficLightsState(visible: Bool, centers: [CGPoint]?, window: NSWindow) {
    let wasOverlayActive = trafficLightsOverlayActive
    let newCenters = centers ?? []
    let willBeOverlayActive = !newCenters.isEmpty
    if !wasOverlayActive && willBeOverlayActive && trafficLightsDefaultFrames.isEmpty {
      captureTrafficLightsDefaultFrames(window: window)
    }
    if wasOverlayActive && !willBeOverlayActive {
      restoreTrafficLightsDefaultFrames(window: window)
    }
    trafficLightsVisible = visible
    trafficLightsOverlayCenters = newCenters
    installTrafficLightsObservers(for: window)
    applyTrafficLightsState(window: window)
  }

  /// Single place that applies visibility, alpha and placement:
  /// - hidden unless [trafficLightsVisible] (top tab bar / folded capsule),
  /// - `alphaValue` 0.001 while the overlay is active (invisible pixels, still
  ///   hit-testable and enabled so the native hover menu and clicks fire),
  ///   otherwise 1,
  /// - when the overlay is active each button's bounds center is placed on its
  ///   matching dot center; with no overlay no frame is written at all.
  private func applyTrafficLightsState(window: NSWindow) {
    let overlayActive = trafficLightsOverlayActive
    let contentView = window.contentView
    for (index, type) in AppDelegate.trafficLightButtons.enumerated() {
      guard let button = window.standardWindowButton(type) else { continue }
      let hidden = !trafficLightsVisible
      if button.isHidden != hidden {
        button.isHidden = hidden
      }
      let alpha: CGFloat = overlayActive ? 0.001 : 1
      if button.alphaValue != alpha {
        button.alphaValue = alpha
      }
      guard overlayActive, index < trafficLightsOverlayCenters.count,
        let contentView = contentView
      else { continue }
      placeTrafficLight(
        button,
        atContentTopLeftCenter: trafficLightsOverlayCenters[index],
        window: window,
        contentView: contentView
      )
    }
    syncTrafficLightsTracking(window: window)
  }

  // MARK: - Native traffic lights hover reporting

  private func setTrafficLightsHover(_ hovered: Bool) {
    guard trafficLightsHoverSent != hovered else { return }
    trafficLightsHoverSent = hovered
    methodChannel?.invokeMethod("trafficLightsHover", arguments: hovered)
  }

  /// Installs tracking areas only while the native hit layer is actually
  /// usable: overlay active, buttons visible and the window is key. Otherwise
  /// removes them and reports hover off. Reinstalling is idempotent and frame
  /// re-application leaves existing areas attached (`.inVisibleRect` follows
  /// the button as AppKit moves it, including the full-screen titlebar).
  private func syncTrafficLightsTracking(window: NSWindow) {
    let shouldTrack = trafficLightsOverlayActive && trafficLightsVisible && window.isKeyWindow
    guard shouldTrack else {
      removeTrafficLightsTracking()
      return
    }
    guard trafficLightsTrackingAreas.count != AppDelegate.trafficLightButtons.count else {
      return
    }
    removeTrafficLightsTracking()
    installTrafficLightsTracking(window: window)
  }

  private func installTrafficLightsTracking(window: NSWindow) {
    guard trafficLightsTrackingAreas.isEmpty else { return }
    let tracker = trafficLightsHoverTracker
    for (index, type) in AppDelegate.trafficLightButtons.enumerated() {
      guard let button = window.standardWindowButton(type) else { continue }
      let area = NSTrackingArea(
        rect: .zero,
        options: [.mouseEnteredAndExited, .activeInKeyWindow, .inVisibleRect],
        owner: tracker,
        userInfo: ["index": index]
      )
      button.addTrackingArea(area)
      trafficLightsTrackingAreas.append((button: button, area: area))
    }
    guard trafficLightsTrackingAreas.count == AppDelegate.trafficLightButtons.count else {
      removeTrafficLightsTracking()
      return
    }
  }

  private func removeTrafficLightsTracking() {
    for entry in trafficLightsTrackingAreas {
      entry.button.removeTrackingArea(entry.area)
    }
    trafficLightsTrackingAreas.removeAll()
    trafficLightsHoverTracker.clear()
    setTrafficLightsHover(false)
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

  /// Records AppKit's own local frames before the first relocation of a
  /// placement cycle, so clearing the overlay can restore them exactly.
  private func captureTrafficLightsDefaultFrames(window: NSWindow) {
    var frames: [NSWindow.ButtonType: CGRect] = [:]
    for type in AppDelegate.trafficLightButtons {
      guard let button = window.standardWindowButton(type) else { return }
      frames[type] = button.frame
    }
    guard frames.count == AppDelegate.trafficLightButtons.count else { return }
    trafficLightsDefaultFrames = frames
  }

  private func restoreTrafficLightsDefaultFrames(window: NSWindow) {
    guard !trafficLightsDefaultFrames.isEmpty else { return }
    for (type, frame) in trafficLightsDefaultFrames {
      guard let button = window.standardWindowButton(type) else { continue }
      if button.frame != frame {
        button.frame = frame
      }
    }
    trafficLightsDefaultFrames.removeAll()
  }

  /// Places [button]'s bounds center on [center] (content top-left
  /// coordinates). The conversion goes through screen space so it also works
  /// while full screen, when AppKit hosts the standard buttons in a separate
  /// `NSToolbarFullScreenWindow`; each hop uses AppKit's own coordinate
  /// conversion, and the origin is derived from the destination minus the
  /// button's half-size. Frames are only written when a button is actually
  /// off target (>= 0.01pt), so a `didUpdate` storm cannot jitter or drift it.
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

  /// Re-applies visibility and overlay placement after anything that makes
  /// AppKit lay the titlebar out again: resize, generic window updates,
  /// becoming key/main, deminiaturize, moving to another display and the
  /// full-screen round trip. The work is deferred one runloop turn because the
  /// notification usually arrives before AppKit has finished its own layout,
  /// and coalesced so one turn never runs the layout pass more than once.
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
      NSWindow.didResignKeyNotification,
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
    guard (!trafficLightsOverlayCenters.isEmpty || !trafficLightsVisible),
      !trafficLightsReapplyScheduled
    else { return }
    trafficLightsReapplyScheduled = true
    DispatchQueue.main.async { [weak self] in
      guard let self = self else { return }
      self.trafficLightsReapplyScheduled = false
      guard let window = self.mainFlutterWindow else { return }
      self.applyTrafficLightsState(window: window)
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

/// Tracks which of the three transparent standard buttons currently contain
/// the pointer. `mouseEntered`/`mouseExited` are delivered by the tracking
/// areas installed in `syncTrafficLightsTracking`; the callback is weak on the
/// delegate side so no retain cycle is formed with the AppDelegate.
private final class TrafficLightHoverTracker: NSResponder {
  private var enteredIndices = Set<Int>()
  var onHoverChanged: ((Bool) -> Void)?

  private func index(of event: NSEvent) -> Int? {
    (event.trackingArea?.userInfo?["index"] as? NSNumber)?.intValue
  }

  override func mouseEntered(with event: NSEvent) {
    guard let index = index(of: event) else { return }
    let wasEmpty = enteredIndices.isEmpty
    enteredIndices.insert(index)
    if wasEmpty {
      onHoverChanged?(true)
    }
  }

  override func mouseExited(with event: NSEvent) {
    guard let index = index(of: event) else { return }
    let wasHovered = !enteredIndices.isEmpty
    enteredIndices.remove(index)
    if wasHovered && enteredIndices.isEmpty {
      onHoverChanged?(false)
    }
  }

  func clear() {
    enteredIndices.removeAll()
  }
}
