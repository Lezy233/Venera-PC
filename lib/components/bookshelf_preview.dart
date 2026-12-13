import 'package:flutter/foundation.dart';

/// True while the pointer is over one of the bookshelf toggles.
///
/// Written by `DesktopBookshelfToggle` (merged top bar) and by the local
/// toolbar toggle in `BookshelfWorkspace`, read by `BookshelfWorkspace` to
/// decide whether the collapsed bookshelf preview is visible.
final ValueNotifier<bool> bookshelfPreviewPointer = ValueNotifier<bool>(false);

/// True while one of the bookshelf toggles holds keyboard focus.
final ValueNotifier<bool> bookshelfPreviewFocus = ValueNotifier<bool>(false);

// The two toggles live in different hosts and a toggle can be torn down for a
// frame while `chrome.setBookshelf()` is re-registered without arguments.
// Claims are tracked per owner so a disappearing trigger releases only its own
// hover/focus instead of clearing another live toggle's state.
final Set<Object> _pointerOwners = <Object>{};
final Set<Object> _focusOwners = <Object>{};

/// Reports whether [owner] currently has the pointer over its toggle.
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

/// Drops every claim held by [owner].
///
/// Cleanup convention: this never disposes the global notifiers. Trigger
/// widgets call it from `dispose` (and when the toggle leaves the tree) so an
/// unmounted switch cannot strand the preview open.
void clearBookshelfPreviewClaims(Object owner) {
  setBookshelfPreviewPointer(owner, active: false);
  setBookshelfPreviewFocus(owner, active: false);
}

/// Resets all preview state. Intended for tests that share the process-wide
/// singletons between cases.
@visibleForTesting
void resetBookshelfPreview() {
  _pointerOwners.clear();
  _focusOwners.clear();
  bookshelfPreviewPointer.value = false;
  bookshelfPreviewFocus.value = false;
}
