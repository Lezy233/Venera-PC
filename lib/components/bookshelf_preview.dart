import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/material.dart';

/// True while the pointer is over the window's left-edge hot zone.
///
/// Written by `BookshelfWorkspace`'s edge hover region, read by
/// `BookshelfWorkspace` to decide whether the collapsed bookshelf preview is
/// visible. Hovering a sidebar toggle no longer claims the pointer.
final ValueNotifier<bool> bookshelfPreviewPointer = ValueNotifier<bool>(false);

/// True while one of the bookshelf toggles holds keyboard focus.
final ValueNotifier<bool> bookshelfPreviewFocus = ValueNotifier<bool>(false);

// The two toggles live in different hosts and a toggle can be torn down for a
// frame while `chrome.setBookshelf()` is re-registered without arguments.
// Claims are tracked per owner so a disappearing trigger releases only its own
// hover/focus instead of clearing another live toggle's state.
final Set<Object> _pointerOwners = <Object>{};
final Set<Object> _focusOwners = <Object>{};

// Focus nodes of the live toggles, used to hand focus back to the switch after
// Escape closes a keyboard-triggered preview. Entries are dropped when their
// owner is disposed; a node that is no longer mounted is skipped on request.
final Map<Object, FocusNode> _triggerFocusNodes = <Object, FocusNode>{};

/// Called when a toggle asks the preview layer to close itself.
///
/// Returns true when a visible preview was actually closed, so the caller only
/// consumes Escape when it belongs to the preview.
typedef BookshelfPreviewDismissRequest = bool Function();

BookshelfPreviewDismissRequest? _dismissRequest;

/// Reports whether [owner] currently has the pointer over its preview trigger.
void setBookshelfPreviewPointer(Object owner, {required bool active}) {
  if (active) {
    _pointerOwners.add(owner);
  } else {
    _pointerOwners.remove(owner);
  }
  bookshelfPreviewPointer.value = _pointerOwners.isNotEmpty;
}

/// Reports whether [owner]'s toggle currently holds keyboard focus.
void setBookshelfPreviewFocus(Object owner, {required bool active}) {
  if (active) {
    _focusOwners.add(owner);
  } else {
    _focusOwners.remove(owner);
  }
  bookshelfPreviewFocus.value = _focusOwners.isNotEmpty;
}

/// Registers [owner]'s toggle focus node so Escape can return focus to it.
///
/// Call from the trigger's `initState`; [clearBookshelfPreviewClaims] drops the
/// entry together with the hover/focus claims.
void registerBookshelfPreviewTriggerFocus(Object owner, FocusNode node) {
  _triggerFocusNodes[owner] = node;
}

/// Moves focus back to a mounted toggle, preferring the most recent one.
///
/// Returns the node that took focus, or null when no toggle is mounted.
FocusNode? focusBookshelfPreviewTrigger() {
  for (final node in _triggerFocusNodes.values.toList().reversed) {
    if (node.context == null) continue;
    node.requestFocus();
    return node;
  }
  return null;
}

/// Installs the preview layer's dismiss handler (at most one preview at a time).
void registerBookshelfPreviewDismissRequest(
  BookshelfPreviewDismissRequest? request,
) {
  _dismissRequest = request;
}

/// Asks the preview layer to close. Returns true when something closed.
bool dismissBookshelfPreview() => _dismissRequest?.call() ?? false;

/// Drops every claim held by [owner].
///
/// Cleanup convention: this never disposes the global notifiers. Trigger
/// widgets call it from `dispose` (and when the toggle leaves the tree) so an
/// unmounted switch cannot strand the preview open.
void clearBookshelfPreviewClaims(Object owner) {
  _triggerFocusNodes.remove(owner);
  setBookshelfPreviewPointer(owner, active: false);
  setBookshelfPreviewFocus(owner, active: false);
}

/// Resets all preview state. Intended for tests that share the process-wide
/// singletons between cases.
@visibleForTesting
void resetBookshelfPreview() {
  _pointerOwners.clear();
  _focusOwners.clear();
  _triggerFocusNodes.clear();
  _dismissRequest = null;
  bookshelfPreviewPointer.value = false;
  bookshelfPreviewFocus.value = false;
}

/// Closes the preview when its content is activated by the pointer.
///
/// The preview re-renders `widget.navigation`, which is also used by the fixed
/// sidebar, so the preview cannot hook the individual Search/navigation
/// entries. It can observe the pointer though: a press and release that stay
/// within [kTouchSlop] is a click on an entry (or on the panel background),
/// while a drag (scrolling the navigation list) is left alone. The listener
/// runs after the tapped entry's own callback, so navigation/global search is
/// already dispatched when the preview closes.
class BookshelfPreviewActivationDismiss extends StatefulWidget {
  const BookshelfPreviewActivationDismiss({
    super.key,
    required this.onActivated,
    required this.child,
  });

  /// Called after a click on the preview content.
  final VoidCallback onActivated;
  final Widget child;

  @override
  State<BookshelfPreviewActivationDismiss> createState() =>
      _BookshelfPreviewActivationDismissState();
}

class _BookshelfPreviewActivationDismissState
    extends State<BookshelfPreviewActivationDismiss> {
  Offset? _downPosition;

  void _handlePointerDown(PointerDownEvent event) {
    _downPosition = event.position;
  }

  void _handlePointerUp(PointerUpEvent event) {
    final down = _downPosition;
    _downPosition = null;
    if (down == null) return;
    if ((event.position - down).distance > kTouchSlop) return;
    widget.onActivated();
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    _downPosition = null;
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _handlePointerDown,
      onPointerUp: _handlePointerUp,
      onPointerCancel: _handlePointerCancel,
      child: widget.child,
    );
  }
}
