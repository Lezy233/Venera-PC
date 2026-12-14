import Cocoa
import FlutterMacOS
import ObjectiveC

/// Gives the Flutter view a subclass whose `mouseDownCanMoveWindow` is `false`.
///
/// With `TitleBarStyle.hidden` the window uses `.fullSizeContentView`, so the
/// title-bar strip overlaps our own content (the workspace tab row). AppKit
/// treats a mouse-down on a non-opaque view in that strip as "move the window"
/// while still delivering the event to Flutter — which is why dragging a tab
/// moved the whole window even though Flutter reported the pointer down.
///
/// We cannot override the getter on the engine's class, and the property is
/// read-only, so the instance is re-classed into a generated subclass that only
/// overrides this one getter.
private func makeNonDraggableSubclass(of base: AnyClass) -> AnyClass? {
  let name = "VeneraNonDraggableFlutterView"
  if let existing = NSClassFromString(name) {
    return existing
  }
  guard let subclass = objc_allocateClassPair(base, name, 0) else {
    return nil
  }
  let selector = #selector(getter: NSView.mouseDownCanMoveWindow)
  let block: @convention(block) (AnyObject) -> Bool = { _ in false }
  let implementation = imp_implementationWithBlock(block)
  guard class_addMethod(subclass, selector, implementation, "B@:") else {
    objc_disposeClassPair(subclass)
    return nil
  }
  objc_registerClassPair(subclass)
  return subclass
}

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

    // Window moving stays available through the explicit drag regions in Dart
    // (title-bar blank area, traffic-light strip); a mouse-down on our own
    // widgets must never start a window drag.
    self.isMovableByWindowBackground = false
    // EXPERIMENT: the theme frame, not the view, is starting the window drag.
    // Turning the window itself non-movable is the only switch AppKit honours.
    self.isMovable = false
    if let dynamicSubclass = makeNonDraggableSubclass(
      of: type(of: flutterViewController.view)
    ) {
      object_setClass(flutterViewController.view, dynamicSubclass)
    }

    RegisterGeneratedPlugins(registry: flutterViewController)

    super.awakeFromNib()
  }
}
