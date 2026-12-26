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
  WorkspacePageBinding(this.record, this.onChanged, {this.onRefreshChanged}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_disposed) _acceptsChanges = true;
    });
  }
  final WorkspaceRouteRecord record;
  final VoidCallback onChanged;

  /// Called when this route's refresh action is published or withdrawn. It is
  /// deliberately lighter than [onChanged]: refreshing a page is not a change
  /// to the workspace record, so the owner only re-publishes shell state.
  final VoidCallback? onRefreshChanged;
  final _captures = <String, Map<String, dynamic> Function()>{};
  final _focusTargets = <String, FocusNode>{};
  bool _active = false;
  bool _presentationActive = false;
  bool _acceptsChanges = false;
  bool _disposed = false;

  Future<void> Function()? _refresh;
  bool get active => _active;

  /// The reload action this route exposes to the shell's refresh control;
  /// `null` keeps the control disabled. Only the active tab's topmost route is
  /// consulted, so a covered route keeps its registration without being able
  /// to answer the shell's refresh.
  Future<void> Function()? get refresh => _refresh;

  void setRefreshHandler(Future<void> Function()? handler) {
    if (_refresh == handler) return;
    _refresh = handler;
    onRefreshChanged?.call();
  }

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

/// Publishes the page's own reload as the shell's refresh action
/// (`openspec/changes/workspace-refresh-action`).
///
/// The registration lives on the [WorkspacePageBinding] of the route the page
/// belongs to. The shell only consults the active tab's topmost route, so a
/// page covered by another route — or living in a background tab — keeps its
/// registration without answering the refresh control, and the registration
/// disappears when the page is disposed or its route leaves the stack.
///
/// Refreshing is not navigation: nothing here touches the route stack, the
/// history, the tab order or the workspace record.
mixin WorkspaceRefreshAction<T extends StatefulWidget> on State<T> {
  WorkspacePageBinding? _refreshBinding;
  Future<void> Function()? _publishedRefresh;

  /// Publishes [handler] as this route's refresh action; `null` (or never
  /// publishing) keeps the shell's refresh control disabled on this page.
  @protected
  void publishWorkspaceRefresh(Future<void> Function()? handler) {
    final binding = _refreshBinding ?? WorkspacePageScope.read(context);
    if (!identical(binding, _refreshBinding)) {
      _withdrawRefresh();
      _refreshBinding = binding;
    }
    _publishedRefresh = handler;
    binding?.setRefreshHandler(handler);
  }

  /// Withdraws only this page's own registration: the binding may already be
  /// answering for a nested page that published after it.
  void _withdrawRefresh() {
    final binding = _refreshBinding;
    final handler = _publishedRefresh;
    if (binding == null || handler == null) return;
    if (binding.refresh == handler) binding.setRefreshHandler(null);
  }

  @override
  void dispose() {
    _withdrawRefresh();
    _refreshBinding = null;
    _publishedRefresh = null;
    super.dispose();
  }
}
