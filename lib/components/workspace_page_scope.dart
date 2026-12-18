import 'package:flutter/material.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/foundation/workspace_record.dart';

/// Whether the desktop workspace shell around [context] already renders the
/// back/forward controls for this page, so the page MUST NOT draw a back
/// button of its own. See `design-spec.md` §7.1.
///
/// Two facts identify that shell, and both come from the tree instead of the
/// page guessing its own placement:
/// * the workspace marks the scope wrapping a tab's page area with
///   [DesktopChromeScope.providesPageBack], which covers every page pushed
///   into that tab — tracked workspace pages and plain auxiliary ones such as
///   history, local comics and favorite reordering alike;
/// * a page that owns a [WorkspacePageScope] is by construction the content
///   of a workspace route, so the shell owns its back whenever it is rendered
///   under any desktop chrome scope (hosts and tests that mount the page and
///   the scopes without the workspace's own shell wrapper).
///
/// Compact single-column navigation and modal routes are outside both: they
/// have no workspace scope and inherit the root chrome only, so they keep
/// their own back button.
bool shellProvidesPageBack(BuildContext context) =>
    DesktopChromeScope.providesPageBackOf(context) ||
    (WorkspacePageScope.read(context) != null &&
        DesktopChromeScope.maybeOf(context) != null);

/// One route's retained view state; never owns a business store or network cache.
class WorkspacePageBinding extends ChangeNotifier {
  WorkspacePageBinding(this.record, this.onChanged) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) _acceptsChanges = true;
    });
  }
  final WorkspaceRouteRecord record;
  final VoidCallback onChanged;
  final _captures = <String, Map<String, dynamic> Function()>{};
  final _focusTargets = <String, FocusNode>{};
  bool _active = false;
  bool _presentationActive = false;
  bool _acceptsChanges = false;
  bool _disposed = false;
  bool get active => _active;

  /// The foreground page may retain its chrome beneath a popup while its
  /// input and background work remain inactive.
  bool get presentationActive => _presentationActive;
  FocusNode? returnFocus;

  void setActive(bool value, {bool? presentationActive}) {
    final presentation = presentationActive ?? value;
    if (_active == value && _presentationActive == presentation) return;
    _active = value;
    _presentationActive = presentation;
    notifyListeners();
  }

  Map<String, dynamic> attach(
    String key,
    Map<String, dynamic> Function() capture,
  ) {
    _captures[key] = capture;
    final saved = record.view[key];
    return saved is Map ? Map<String, dynamic>.from(saved) : {};
  }

  void detach(String key) {
    final capture = _captures.remove(key);
    if (capture != null) record.view[key] = capture();
  }

  void capture() {
    for (final entry in _captures.entries) {
      record.view[entry.key] = entry.value();
    }
  }

  void changed() {
    capture();
    if (_acceptsChanges) onChanged();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void registerFocus(String key, FocusNode node) => _focusTargets[key] = node;
  void unregisterFocus(String key, FocusNode node) {
    if (identical(_focusTargets[key], node)) _focusTargets.remove(key);
  }

  void rememberFocus() {
    final node = FocusManager.instance.primaryFocus;
    if (node == null) return;
    // A shell popup may activate a tab before its own route releases focus.
    // Keep the last content target instead of remembering that transient menu.
    final context = node.context;
    if (context == null || !identical(WorkspacePageScope.read(context), this)) {
      return;
    }
    returnFocus = node;
    for (final entry in _focusTargets.entries) {
      if (entry.value.hasFocus) record.view['focus'] = entry.key;
    }
  }

  void restoreFocus() {
    final remembered = returnFocus;
    final node = remembered?.context != null
        ? remembered
        : _focusTargets[record.view['focus']];
    if (node?.context != null && node!.canRequestFocus) node.requestFocus();
  }
}

class WorkspacePageScope extends InheritedNotifier<WorkspacePageBinding> {
  const WorkspacePageScope({
    super.key,
    required WorkspacePageBinding binding,
    required super.child,
  }) : super(notifier: binding);
  static WorkspacePageBinding? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<WorkspacePageScope>()?.notifier;
  static WorkspacePageBinding? watch(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<WorkspacePageScope>()
      ?.notifier;
}

/// Pages opt into explicit, semantic view fields instead of widget serialization.
mixin WorkspaceViewState<W extends StatefulWidget> on State<W> {
  WorkspacePageBinding? _workspaceBinding;
  @protected
  WorkspacePageBinding? get workspaceBinding => _workspaceBinding;
  String get workspaceViewKey;
  Map<String, dynamic> captureWorkspaceView();
  void restoreWorkspaceView(Map<String, dynamic> saved);

  @protected
  void bindWorkspaceView() {
    final next = WorkspacePageScope.read(context);
    if (identical(next, _workspaceBinding)) return;
    _workspaceBinding?.detach(workspaceViewKey);
    _workspaceBinding = next;
    if (next != null) {
      restoreWorkspaceView(next.attach(workspaceViewKey, captureWorkspaceView));
    }
  }

  @override
  void setState(VoidCallback fn) {
    super.setState(fn);
    _workspaceBinding?.changed();
  }

  @override
  void dispose() {
    _workspaceBinding?.detach(workspaceViewKey);
    super.dispose();
  }
}
