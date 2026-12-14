import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    #if DEBUG
    self.title = "Venera-PC-Dev"
    #else
    self.title = "Venera-PC"
    #endif

    // The hidden title bar puts our own tab strip under AppKit's title-bar
    // strip, where a mouse-down would start a window drag *in addition to*
    // reaching Flutter — dragging a workspace tab moved the whole window.
    // `isMovableByWindowBackground` and `mouseDownCanMoveWindow` do not cover
    // that strip; only disabling the window's own movability does.
    //
    // Window moving stays available because the Dart drag regions call
    // `windowManager.startDragging()`, which goes through `performDrag(with:)`
    // and does not depend on `isMovable`.
    self.isMovableByWindowBackground = false
    self.isMovable = false

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
