import Cocoa
import FlutterMacOS

class MainFlutterWindow: NSWindow {
  override func awakeFromNib() {
    let flutterViewController = FlutterViewController()
    let windowFrame = self.frame
    self.contentViewController = flutterViewController
    self.setFrame(windowFrame, display: true)

    // With a hidden title bar the window otherwise treats the title-bar strip
    // as a native drag surface, which steals the pointer from widgets living
    // there (workspace tabs). Window moving stays available through the
    // explicit DragToMoveArea / WorkspaceWindowDragArea regions.
    self.isMovableByWindowBackground = false

    #if DEBUG
    self.title = "Venera-PC-Dev"
    #else
    self.title = "Venera-PC"
    #endif

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
