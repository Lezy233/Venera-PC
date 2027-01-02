import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/navigation_bar.dart';
import 'package:venera_next/components/settings_save_state.dart';
import 'package:venera_next/components/window_frame.dart';
import 'package:venera_next/components/window_selection_task.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/global_preference_store.dart';
import 'package:venera_next/foundation/log.dart';
import 'package:venera_next/foundation/app_page_route.dart';
import 'package:venera_next/foundation/navigation_admission.dart';
import 'package:venera_next/foundation/selection_operation.dart';
import 'package:venera_next/foundation/trackpad_swipe.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/features/settings/settings.dart';
import 'package:venera_next/routing/app_navigation.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'workspace_store.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'workspace_pages.dart';
import 'workspace_tab_strip.dart';
import 'vertical_tab_list.dart';
import 'package:venera_next/components/workspace_navigation_scope.dart';

/// The desktop shell has one visible content stack, with retained siblings.
class DesktopWorkspace extends StatefulWidget {
  const DesktopWorkspace({super.key});
  @override
  State<DesktopWorkspace> createState() => DesktopWorkspaceState();
  static DesktopWorkspaceState? of(BuildContext context) =>
      context.findAncestorStateOfType<DesktopWorkspaceState>();
}

class DesktopWorkspaceState extends SettingsSaveState<DesktopWorkspace> {
  late final WorkspaceStore store;
  late final WorkspaceRecord record;
  final _tabs = <String, _RuntimeTab>{};
  final _shellKey = GlobalKey<NaviPaneState>();
  final _unusedNavigator = GlobalKey<NavigatorState>();
  final _unusedObserver = NaviObserver();

  /// Nested navigator of the settings fixed page: compact settings pushes
  /// their category page inside the fixed layer, never into a tab.
  final _settingsNavigator = GlobalKey<NavigatorState>();

  /// Whether the settings fixed page covers the tab area. Session-only: it is
  /// never written to a [WorkspaceTabRecord] and never persisted.
  bool _settingsOpen = false;
  bool get settingsOpen => _settingsOpen;
  DesktopChromeController? _chrome;
  DesktopChromeController? _boundChrome;
  late final ValueChanged<int> _navigateCallback = _navigateRoot;
  late final VoidCallback _backCallback = back;
  late final VoidCallback _workspaceBackHandler = back;
  late final VoidCallback _openSettings = openSettings;
  late final VoidCallback _openSearch = _showSearch;
  late final WidgetBuilder _workspaceTabsBuilder = _buildWorkspaceTabs;
  late final WidgetBuilder _sideTitleBarBuilder = _buildSideTitleBar;
  Widget _buildSideTitleBar(BuildContext _) => WorkspaceWindowDragArea(
    onDoubleTap: newTab,
    child: const SizedBox.expand(),
  );
  Widget _buildWorkspaceTabs(BuildContext _) => WorkspaceTabStrip(
    record: record,
    openBackground: openBackground,
    openBackgroundAt: openBackgroundAt,
    activate: activateTab,
    close: close,
    newTab: newTab,
    visited: {
      for (final tab in _tabs.values)
        if (tab.mountedOnce) tab.record.id,
    },
    reorder: reorderTab,
    inline: true,
  );
  // Mirrors WorkspacePreferences.tabBarPosition until initState reads the store.
  String _tabBarPosition = WorkspacePreferences.tabBarPositionSide;
  String get tabBarPosition => _tabBarPosition;
  bool get hasSideTabBar =>
      _tabBarPosition == WorkspacePreferences.tabBarPositionSide;

  /// Settings is a workspace-level fixed page: it covers the tab stack
  /// instead of entering a tab's route history, so the active tab keeps its
  /// title, its stack and its live view state. The sidebar button, the
  /// `Settings…` menu entry and `app.openSettings` all come through here.
  /// See `openspec/changes/fixed-settings-page` and `design-spec.md` §4.
  void openSettings() {
    if (_settingsOpen) return;
    final tab = _tabs[record.activeId];
    tab?.bindings[tab.activeRouteRecord?.id]?.rememberFocus();
    setState(() => _settingsOpen = true);
    _scheduleSync();
  }

  /// Closes the fixed page without touching the tab stack underneath it.
  void _dismissSettings() {
    if (!_settingsOpen) return;
    setState(() => _settingsOpen = false);
    _scheduleSync();
  }

  /// Closes the fixed page and hands focus back to the tab page it covered.
  void _closeSettings() {
    if (!_settingsOpen) return;
    _dismissSettings();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _settingsOpen) return;
      final tab = _tabs[record.activeId];
      tab?.bindings[tab.activeRouteRecord?.id]?.restoreFocus();
    });
  }

  /// True while a modal route — a settings floating panel or a dialog — sits
  /// on the root navigator above the workspace. The shell back never reaches
  /// under it; the panel owns its own Escape/close handling.
  bool get _modalAboveWorkspace =>
      appNavigation.rootNavigatorKey.currentState?.canPop() ?? false;

  void _showSearch() =>
      openCurrent(WorkspaceRouteRecord(kind: WorkspacePageKind.search));
  late final DesktopWorkspaceActions _workspaceActions =
      DesktopWorkspaceActions(
        newTab: newTab,
        closeTab: () =>
            record.activeId == null ? null : close(record.activeId!),
        nextTab: () => _cycle(1),
        previousTab: () => _cycle(-1),
        back: back,
        forward: forward,
        refresh: refresh,
        canRefresh: () => _chrome?.canRefresh ?? false,
      );

  /// Whether a refresh is already running: a second call while the first one
  /// has not settled is ignored (`openspec/changes/workspace-refresh-action`).
  bool _refreshing = false;
  bool _refreshPublishScheduled = false;

  /// The active tab's topmost route reload action. Settings is a workspace
  /// fixed page rather than a tab route, so while it covers the stack the page
  /// underneath is not the visible one and offers no refresh; a popup route on
  /// the tab's navigator leaves the tab without a topmost tracked route.
  Future<void> Function()? get _activeRefreshHandler {
    if (_settingsOpen || !mounted) return null;
    final tab = _tabs[record.activeId];
    if (tab == null) return null;
    final page = tab.activeRouteRecord;
    if (page == null) return null;
    return tab.bindings[page.id]?.refresh;
  }

  /// Reloads the active tab's topmost page through that page's own loading
  /// path. Refreshing is not navigation: the tab's route stack, its
  /// forward/back history, the tab order, titles, the active tab and the
  /// saved workspace record all stay as they are, and no tab is closed or
  /// opened. A call while a refresh is still running is ignored.
  Future<void> refresh() async {
    if (_refreshing) return;
    final handler = _activeRefreshHandler;
    if (handler == null) return;
    _refreshing = true;
    _publishRefresh();
    try {
      await handler();
    } catch (error, stack) {
      Log.error('Workspace refresh', error, stack);
    } finally {
      _refreshing = false;
      _publishRefresh();
    }
  }

  /// Publishes the refresh availability of the active tab's topmost route to
  /// the shell controls (sidebar header and folded capsule both read it).
  void _publishRefresh() {
    final chrome = _chrome;
    if (chrome == null) return;
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      // Page registrations land while the page builds; publish after the frame
      // instead of marking the shell dirty mid-build.
      if (_refreshPublishScheduled) return;
      _refreshPublishScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _refreshPublishScheduled = false;
        if (mounted) _publishRefresh();
      });
      return;
    }
    final handler = _activeRefreshHandler;
    chrome.setRefresh(
      refresh: handler == null ? null : refresh,
      canRefresh: handler != null && !_refreshing,
    );
  }

  void _cycle(int direction) {
    if (record.tabs.isEmpty) return;
    final index = record.tabs.indexWhere((tab) => tab.id == record.activeId);
    activateTab(record.tabs[(index + direction) % record.tabs.length].id);
  }

  void _queryCurrent(String query) {
    final local = _tabs[record.activeId]?.chrome;
    local?.searchController.text = query;
    local?.updateSearchQuery(query);
  }

  WindowFrameController? _frame;
  Timer? _saveTimer;
  int _saveRevision = 0;
  bool _syncScheduled = false;
  String? recoveryMessage;
  Object? closeError;
  String? _failedClose;

  @override
  void initState() {
    super.initState();
    appNavigation.workspaceBack = _workspaceBackHandler;
    _tabBarPosition = GlobalPreferenceStore(
      appdata.settings,
    ).read(WorkspacePreferences.tabBarPosition);
    appdata.settings.addListener(_onSettingsChanged);
    store = WorkspaceStore(App.dataPath);
    WorkspaceRecord? restored;
    if (GlobalPreferenceStore(
          appdata.settings,
        ).read(WorkspacePreferences.startup) !=
        'fresh') {
      try {
        restored = store.read();
        if (restored == null) {
          recoveryMessage = 'No saved workspace. Opened favorites.'.tl;
        }
      } on FormatException {
        recoveryMessage =
            'The saved workspace could not be restored. Opened favorites.'.tl;
      }
    }
    if (restored == null) {
      final first = WorkspaceTabRecord(
        routes: [WorkspaceRouteRecord(kind: WorkspacePageKind.favorites)],
      );
      restored = WorkspaceRecord(
        directory: store.directory,
        tabs: [first],
        activeId: first.id,
        recent: [first.id],
      );
    }
    record = restored;
    // Older shells pushed settings into a tab's route stack. Settings is now a
    // workspace fixed page, so a restored `settings` route is dropped and the
    // tab returns to its nearest restorable parent page; a stack that only
    // held settings falls back to the favorites root.
    // See `openspec/changes/fixed-settings-page`.
    for (final tab in record.tabs) {
      tab.routes.removeWhere(
        (route) => route.kind == WorkspacePageKind.settings,
      );
      if (tab.routes.isEmpty) {
        tab.routes.add(WorkspaceRouteRecord(kind: WorkspacePageKind.favorites));
      }
    }
    if (record.tabs.any((tab) => tab.restoreParent)) {
      recoveryMessage =
          'Temporary pages were not restored. Returned to their previous pages.'
              .tl;
      for (final tab in record.tabs) {
        tab.restoreParent = false;
      }
      // Consume the marker reliably, even if the user does not navigate.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _changed();
      });
    }
    for (final tab in record.tabs) {
      _tabs[tab.id] = _RuntimeTab(tab, this);
    }
    final active = _tabs[record.activeId];
    if (active != null) {
      active.mountedOnce = true;
      appNavigation.mainNavigatorKey = active.navigator;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final next = DesktopChromeScope.maybeOf(context);
    if (!identical(next, _chrome)) {
      _chrome = next;
      _scheduleSync();
    }
    final frame = context
        .getInheritedWidgetOfExactType<WindowFrameController>();
    if (_frame?.addExitTask != frame?.addExitTask) {
      _frame?.removeExitTask(_flush);
      _frame = frame;
      frame?.addExitTask(_flush);
    }
  }

  void _onSettingsChanged() {
    if (!mounted) return;
    final next = GlobalPreferenceStore(
      appdata.settings,
    ).read(WorkspacePreferences.tabBarPosition);
    if (next == _tabBarPosition) return;
    _tabBarPosition = next;
    _scheduleSync();
  }

  void _scheduleSync() {
    if (_syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted) return;
      _syncChrome();
      setState(() {});
    });
  }

  void _syncChrome() {
    final chrome = _chrome;
    if (chrome == null) return;
    final tab = _tabs[record.activeId];
    final local = tab?.chrome;
    // The settings fixed page is not a tab page: while it covers the stack the
    // favorites page underneath is not the visible one, so its shell controls
    // and its search target stay off.
    final favorites =
        !_settingsOpen &&
        tab?.record.current.kind == WorkspacePageKind.favorites;
    local?.setFavoritesActive(favorites);
    if (!identical(_boundChrome, chrome)) {
      _boundChrome?.setWorkspaceActions(null);
      _boundChrome?.clearGlobalActions();
      _boundChrome = chrome;
      chrome.bindGlobalActions(
        openSettings: _openSettings,
        openSearch: _openSearch,
        navigate: _navigateCallback,
        back: _backCallback,
      );
      chrome.setWorkspaceActions(_workspaceActions);
    }
    final navigationKinds = [
      WorkspacePageKind.home,
      WorkspacePageKind.favorites,
      WorkspacePageKind.explore,
      WorkspacePageKind.categories,
    ];
    final root = tab?.record.routes
        .where((route) => navigationKinds.contains(route.kind))
        .lastOrNull;
    final shell = _shellKey.currentState;
    if (root != null && shell != null) {
      shell.currentPage = navigationKinds.indexOf(root.kind);
    }
    chrome.setFavoritesActive(favorites);
    chrome.setLeftSidebar(
      available: local?.leftAvailable ?? false,
      expanded: local?.leftExpanded ?? true,
      toggle: local?.toggleLeftSidebar,
    );
    chrome.setRightSidebar(
      available: local?.rightAvailable ?? false,
      expanded: local?.rightExpanded ?? false,
      toggle: local?.toggleRightSidebar,
    );
    chrome.setFavoritesSearchQuery(tab == null ? null : _queryCurrent);
    // Reader actions feed the chrome row visibility, so publish the current
    // route's actions before deciding whether the workspace tab row is shown.
    DesktopChromeScope.setReaderActions(
      chrome,
      tab?.presentationRouteRecord == null ? null : local?.readerActions,
    );
    chrome.setSideTabBar(hasSideTabBar);
    final horizontalTabs = !hasSideTabBar;
    chrome.setWorkspaceTabs(
      visible: horizontalTabs ? chrome.readerActions?.immersive != true : true,
      builder: horizontalTabs ? _workspaceTabsBuilder : _sideTitleBarBuilder,
    );
    if (tab != null) appNavigation.mainNavigatorKey = tab.navigator;
    _refreshNavigationAvailability();
    _publishRefresh();
  }

  /// Recomputes Back/Forward availability from the active tab only. It is
  /// called after route mutations ([_changed]/[_scheduleSync]) and on tab
  /// activation so the shell never shows a hidden tab's state.
  void _refreshNavigationAvailability() {
    final chrome = _chrome;
    if (chrome == null) return;
    final tab = _tabs[record.activeId];
    chrome.setNavigationAvailability(
      // The fixed settings page closes on the shell back, so it is something
      // to go back from even when the tab sits on its root page.
      canGoBack:
          _settingsOpen || (tab?.navigator.currentState?.canPop() ?? false),
      canForward: tab?.forward.isNotEmpty ?? false,
    );
  }

  /// Trackpad swipes only start when the active tab can navigate, no modal is
  /// open and no tab is being dragged.
  bool _trackpadSwipeEnabled() {
    final chrome = _chrome;
    // The settings fixed page is not a tab route: a swipe may not navigate the
    // stack it covers.
    if (_settingsOpen) return false;
    if (chrome == null || !(chrome.canGoBack || chrome.canForward)) {
      return false;
    }
    if (workspaceTabDragActive.value) return false;
    final tab = _tabs[record.activeId];
    final navigator = tab?.navigator.currentState;
    if (tab == null || navigator == null) return false;
    // Dialogs cover the workspace; never start navigation underneath one.
    final host = ModalRoute.of(navigator.context);
    if (host != null && !host.isCurrent) return false;
    // Popup routes on this tab's own navigator cover its pages as well.
    if (tab.liveRoutes.isNotEmpty && tab.liveRoutes.last is! AppPageRoute) {
      return false;
    }
    return NavigationAdmission.allows(navigator.context);
  }

  /// The reader (and its gallery/zoom surfaces) keeps horizontal pan-zoom for
  /// itself, so it is excluded from navigation swipes.
  bool _trackpadSwipeBlockedByRoute() =>
      _tabs[record.activeId]?.activeRouteRecord?.kind ==
      WorkspacePageKind.reader;

  void _navigateRoot(int index) {
    final kind = [
      WorkspacePageKind.home,
      WorkspacePageKind.favorites,
      WorkspacePageKind.explore,
      WorkspacePageKind.categories,
    ][index];
    openCurrent(WorkspaceRouteRecord(kind: kind));
  }

  void _capture() {
    for (final tab in _tabs.values) {
      for (final binding in tab.bindings.values) {
        binding.capture();
      }
    }
  }

  void _changed() {
    if (!mounted) return;
    _chrome?.refreshWorkspaceTabs();
    _scheduleSync();
    _saveTimer?.cancel();
    final revision = ++_saveRevision;
    _saveTimer = Timer(AppMotion.normal, () async {
      // A newly activated route registers its view during the next frame.
      // Freeze after that frame, including when a busy frame outlasts debounce.
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted ||
          revision != _saveRevision ||
          !acceptsSettingsChanges ||
          !store.isCurrent) {
        return;
      }
      _capture();
      unawaited(
        saveSetting(
          WorkspaceStore.key,
          store.assignment(record),
          showSavedFeedback: false,
          isCurrent: () => store.isCurrent,
        ),
      );
    });
  }

  Future<void> _flush() async {
    _saveTimer?.cancel();
    _saveRevision++;
    _capture();
    await store.assignment(record)();
  }

  void activateTab(String id, {bool rememberPrevious = true}) {
    if (!acceptsSettingsChanges || !_tabs.containsKey(id)) return;
    final previous = _tabs[record.activeId];
    if (rememberPrevious) {
      previous?.bindings[previous.record.current.id]?.rememberFocus();
    }
    // Activating a tab — including the fixed entries and "new tab", which all
    // end up here — leaves the settings fixed page for the tab's own page.
    _settingsOpen = false;
    _capture();
    record.activate(id);
    final tab = _tabs[id]!;
    tab.mountedOnce = true;
    appNavigation.mainNavigatorKey = tab.navigator;
    _refreshNavigationAvailability();
    for (final item in _tabs.values) {
      item.updateActivity(item == tab);
    }
    final chrome = _chrome;
    if (chrome != null &&
        chrome.searchController.text != tab.chrome.searchController.text) {
      chrome.searchController.text = tab.chrome.searchController.text;
    }
    // Activate the subtree in this frame before the post-frame focus return.
    // Chrome synchronization itself runs after layout and cannot do this work.
    setState(() {});
    _changed();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && record.activeId == id) {
        tab.bindings[tab.activeRouteRecord?.id]?.restoreFocus();
      }
    });
  }

  void newTab() => openBackground(
    WorkspaceRouteRecord(kind: WorkspacePageKind.favorites),
    activateNow: true,
  );
  void reorderTab(int oldIndex, int newIndex) {
    record.reorder(oldIndex, newIndex);
    _changed();
    setState(() {});
  }

  void openBackground(WorkspaceRouteRecord page, {bool activateNow = false}) {
    if (!acceptsSettingsChanges) return;
    final tab = WorkspaceTabRecord(routes: [page]);
    record.add(tab, background: true);
    _tabs[tab.id] = _RuntimeTab(tab, this);
    if (activateNow) {
      activateTab(tab.id);
    } else {
      _changed();
    }
  }

  void openBackgroundAt(int index, WorkspaceRouteRecord page) {
    final before = record.tabs.length;
    openBackground(page);
    if (record.tabs.length == before) return;
    record.reorder(record.tabs.length - 1, index);
    _changed();
    setState(() {});
  }

  void openCurrent(WorkspaceRouteRecord page) {
    // Navigating the shell leaves the settings fixed page first.
    _dismissSettings();
    final tab = _tabs[record.activeId];
    if (tab == null) {
      openBackground(page, activateNow: true);
      return;
    }
    final navigator = tab.navigator.currentState;
    if (navigator == null || !NavigationAdmission.allows(navigator.context)) {
      return;
    }
    navigator.push(tab.route(page));
  }

  void back() {
    if (_settingsOpen) {
      // A settings floating panel or a dialog owns the topmost surface; the
      // shell back neither closes it nor the page underneath it.
      if (_modalAboveWorkspace) return;
      final settings = _settingsNavigator.currentState;
      if (settings != null && settings.canPop()) {
        // Compact settings host their category page inside the fixed layer.
        unawaited(settings.maybePop());
        return;
      }
      _closeSettings();
      return;
    }
    final tab = _tabs[record.activeId];
    final navigator = tab?.navigator.currentState;
    if (tab == null ||
        navigator == null ||
        !NavigationAdmission.allows(navigator.context) ||
        !navigator.canPop()) {
      return;
    }
    // Only a pop caused by this back() may seed the forward stack. The
    // observer consumes the marker in didPop and the frame-end callback clears
    // it when a PopScope rejects the pop (no didPop happens).
    tab.pendingBack = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      tab.pendingBack = false;
    });
    unawaited(
      navigator.maybePop().then((popped) {
        if (!popped) tab.pendingBack = false;
      }),
    );
  }

  void forward() {
    final tab = _tabs[record.activeId];
    if (tab == null || tab.forward.isEmpty) return;
    final navigator = tab.navigator.currentState;
    if (navigator == null || !NavigationAdmission.allows(navigator.context)) {
      return;
    }
    final target = tab.forward.last;
    // Forward navigates the tab stack, so it leaves the settings fixed page.
    _dismissSettings();
    // The push below is the only one allowed to keep the forward stack.
    tab.pushingForward = true;
    try {
      navigator.push(tab.route(target));
      tab.forward.removeLast();
    } finally {
      tab.pushingForward = false;
    }
    _changed();
    _refreshNavigationAvailability();
  }

  Future<void> close(String id) async {
    final tab = _tabs[id];
    if (tab == null || !acceptsSettingsChanges || tab.closing) return;
    tab.closing = true;
    try {
      await tab.tasks.closeAndWait();
      if (!mounted) return;
      _capture();
      final wasActive = record.activeId == id;
      record.close(
        id,
        target: GlobalPreferenceStore(
          appdata.settings,
        ).read(WorkspacePreferences.closeTarget),
      );
      // Closing a tab discards its session-only forward history.
      tab.forward.clear();
      tab.pendingBack = false;
      _tabs.remove(id);
      // Unmount the removed subtree in the next frame before its owned
      // chrome/bindings are released by the post-frame callback below.
      setState(() {});
      if (_failedClose == id) {
        _failedClose = null;
        closeError = null;
      }
      if (wasActive && record.activeId != null) {
        // The model already chose the destination. Its stored focus belongs
        // to that stack; the current native focus still belongs to the tab
        // being removed and must not overwrite it.
        activateTab(record.activeId!, rememberPrevious: false);
      }
      _changed();
      WidgetsBinding.instance.addPostFrameCallback((_) => tab.dispose());
    } catch (error) {
      if (mounted) {
        setState(() {
          closeError = error;
          _failedClose = id;
        });
      }
    } finally {
      tab.closing = false;
    }
  }

  /// The workspace-level settings page rendered above the tab stack. It owns a
  /// nested navigator so compact settings pushes stay inside the fixed page
  /// instead of leaving the shell; third-level panels still go to the root
  /// navigator through [SettingsPage.openEditor].
  Widget _buildSettingsPage(BuildContext context) {
    final tab = _tabs[record.activeId];
    final page = Material(
      color: Theme.of(context).colorScheme.contentSurface,
      child: Navigator(
        key: _settingsNavigator,
        routeTraversalEdgeBehavior: TraversalEdgeBehavior.parentScope,
        onGenerateRoute: (settings) => AppPageRoute(
          settings: settings,
          builder: (_) => const SettingsPage(),
        ),
      ),
    );
    final chrome = tab?.chrome ?? _chrome;
    if (chrome == null) return page;
    // Like every tab page, the settings page sits under the shell's page-back
    // scope, so compact settings keep their single back source. See
    // `design-spec.md` §7.1 and exception E-12.
    return DesktopChromeScope(
      controller: chrome,
      providesPageBack: true,
      child: page,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Workspace feedback/empty states sit outside the individual page routes.
    // Give them the same Material typography as the surrounding shell.
    final content = TrackpadSwipeDetector(
      enabled: _trackpadSwipeEnabled,
      isReaderRoute: _trackpadSwipeBlockedByRoute,
      onBack: back,
      onForward: forward,
      child: Material(
        // The workspace root keeps one continuous content background under the
        // pages and the sidebar panel's inset gap; the top bar paints the
        // shell surface on top of it (`design-spec.md` §4 不变式 ②).
        color: Theme.of(context).colorScheme.contentSurface,
        child: Column(
          children: [
            if (recoveryMessage != null)
              Row(
                children: [
                  Expanded(child: Text(recoveryMessage!)),
                  IconButton(
                    tooltip: 'Dismiss'.tl,
                    onPressed: () => setState(() => recoveryMessage = null),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            if (closeError != null)
              Row(
                children: [
                  Expanded(child: Text('Could not close tab. Try again.'.tl)),
                  TextButton(
                    onPressed: () => close(_failedClose!),
                    child: Text('Retry'.tl),
                  ),
                ],
              ),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    // The tab pages stay mounted under the settings fixed page
                    // so scroll, selection and saved view state survive it;
                    // only interaction is withheld while it covers them.
                    child: IgnorePointer(
                      ignoring: _settingsOpen,
                      child: ExcludeFocus(
                        excluding: _settingsOpen,
                        child: Stack(
                          children: [
                            for (final tab in _tabs.values)
                              if (tab.mountedOnce)
                                Positioned.fill(
                                  key: ValueKey(tab.record.id),
                                  child: Offstage(
                                    offstage: tab.record.id != record.activeId,
                                    child: TickerMode(
                                      enabled: tab.record.id == record.activeId,
                                      child: ExcludeFocus(
                                        excluding:
                                            tab.record.id != record.activeId,
                                        child: SelectionTasksScope(
                                          registry: tab.tasks,
                                          child: DesktopChromeScope(
                                            controller: tab.chrome,
                                            // The workspace top bar (or the
                                            // vertical sidebar header) owns
                                            // back/forward for the pages of
                                            // this tab, so they drop their own
                                            // back button.
                                            // See `design-spec.md` §7.1.
                                            providesPageBack: true,
                                            child: HeroControllerScope(
                                              controller: tab.heroes,
                                              child: Navigator(
                                                key: tab.navigator,
                                                observers: [tab.observer],
                                                routeTraversalEdgeBehavior:
                                                    TraversalEdgeBehavior
                                                        .parentScope,
                                                onGenerateInitialRoutes:
                                                    (_, _) => [
                                                      for (final route
                                                          in List<
                                                            WorkspaceRouteRecord
                                                          >.of(
                                                            tab.record.routes,
                                                          ))
                                                        tab.route(route),
                                                    ],
                                                onGenerateRoute: (_) => null,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            if (record.activeId == null)
                              Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text('No tabs open'.tl),
                                    TextButton(
                                      onPressed: newTab,
                                      child: Text('Open favorites'.tl),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  if (_settingsOpen)
                    Positioned.fill(
                      key: const ValueKey('workspace-settings-page'),
                      child: _buildSettingsPage(context),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
    return WorkspaceNavigationScope(
      openBackground: openBackground,
      child: NaviPane(
        bookshelf: true,
        key: _shellKey,
        initialPage: 1,
        observer: _unusedObserver,
        navigatorKey: _unusedNavigator,
        onWorkspaceNavigate: _navigateRoot,
        sideNavigation: hasSideTabBar
            ? VerticalTabList(
                record: record,
                activate: activateTab,
                close: close,
                newTab: newTab,
                onOpenSettings: _openSettings,
                settingsOpen: _settingsOpen,
                visited: {
                  for (final tab in _tabs.values)
                    if (tab.mountedOnce) tab.record.id,
                },
                reorder: reorderTab,
                openBackground: openBackground,
              )
            : null,
        paneItems: [
          for (final pair in [
            ('Home', Icons.home_outlined),
            ('Favorites', Icons.local_activity_outlined),
            ('Explore', Icons.explore_outlined),
            ('Categories', Icons.category_outlined),
          ])
            PaneItemEntry(
              label: pair.$1.tl,
              icon: pair.$2,
              activeIcon: pair.$2,
            ),
        ],
        paneActions: [
          PaneActionEntry(
            label: 'Settings'.tl,
            icon: Icons.settings_outlined,
            onTap: _openSettings,
          ),
        ],
        pageBuilder: (_) => const SizedBox(),
        workspace: withSettingsSaveFailureFeedback(content),
      ),
    );
  }

  @override
  void dispose() {
    if (identical(appNavigation.workspaceBack, _workspaceBackHandler)) {
      appNavigation.workspaceBack = null;
    }
    appdata.settings.removeListener(_onSettingsChanged);
    _saveTimer?.cancel();
    _frame?.removeExitTask(_flush);
    for (final tab in _tabs.values) {
      tab.chrome.removeListener(_scheduleSync);
    }
    final detached = List<_RuntimeTab>.of(_tabs.values);
    _chrome?.setFavoritesActive(false);
    _chrome?.setLeftSidebar(available: false, expanded: true);
    _chrome?.setRightSidebar(available: false, expanded: false);
    _chrome?.setFavoritesSearchQuery(null);
    _chrome?.setNavigationAvailability(canGoBack: false, canForward: false);
    _chrome?.setRefresh(refresh: null);
    _chrome?.setSideTabBar(false);
    _chrome?.setWorkspaceTabs(builder: null, visible: false);
    DesktopChromeScope.setReaderActions(_chrome, null);
    _chrome?.setWorkspaceActions(null);
    _chrome?.clearGlobalActions();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final tab in detached) {
        tab.dispose();
      }
    });
    super.dispose();
  }
}

class _RuntimeTab {
  _RuntimeTab(this.record, this.owner) {
    observer = _WorkspaceObserver(this);
    chrome.addListener(owner._scheduleSync);
  }
  final WorkspaceTabRecord record;
  final DesktopWorkspaceState owner;
  final navigator = GlobalKey<NavigatorState>();
  final chrome = DesktopChromeController();
  final tasks = SelectionTaskRegistry();
  final heroes = MaterialApp.createMaterialHeroController();
  final bindings = <String, WorkspacePageBinding>{};
  final tracked = <Route<dynamic>, WorkspaceRouteRecord>{};
  final liveRoutes = <Route<dynamic>>[];
  final auxiliaryRoutes = <Route<dynamic>>{};

  /// Session-only forward history; never written to [WorkspaceTabRecord].
  final forward = <WorkspaceRouteRecord>[];

  /// Set by [DesktopWorkspaceState.back] so only that pop seeds [forward].
  bool pendingBack = false;

  /// True while [DesktopWorkspaceState.forward] pushes its own route.
  bool pushingForward = false;
  WorkspaceRouteRecord? get activeRouteRecord =>
      liveRoutes.isEmpty ? null : tracked[liveRoutes.last];
  WorkspaceRouteRecord? get presentationRouteRecord =>
      tracked[liveRoutes.whereType<PageRoute<dynamic>>().lastOrNull];
  late final _WorkspaceObserver observer;
  bool mountedOnce = false, closing = false;
  WorkspacePageBinding binding(WorkspaceRouteRecord record) =>
      bindings.putIfAbsent(
        record.id,
        () => WorkspacePageBinding(
          record,
          owner._changed,
          onRefreshChanged: owner._scheduleSync,
        ),
      );
  Route<dynamic> route(WorkspaceRouteRecord record) => AppPageRoute(
    settings: RouteSettings(arguments: record),
    builder: (_) => buildWorkspacePage(record),
  );
  void updateActivity(bool active) {
    final current = activeRouteRecord;
    record.restoreParent =
        liveRoutes.isNotEmpty && auxiliaryRoutes.contains(liveRoutes.last);
    for (final entry in bindings.entries) {
      entry.value.setActive(
        active && entry.key == current?.id,
        presentationActive: active && entry.key == presentationRouteRecord?.id,
      );
    }
  }

  void dispose() {
    chrome.removeListener(owner._scheduleSync);
    for (final binding in bindings.values) {
      binding.dispose();
    }
    chrome.dispose();
    heroes.dispose();
  }
}

class _WorkspaceObserver extends NavigatorObserver {
  _WorkspaceObserver(this.tab);
  final _RuntimeTab tab;
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    // Any navigation other than forward()'s own push invalidates the stack.
    if (!tab.pushingForward) {
      tab.forward.clear();
    }
    tab.bindings[tab.activeRouteRecord?.id]?.rememberFocus();
    tab.liveRoutes.add(route);
    _observe(route);
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    // Replacement rewrites the stack; there is no route to go forward to.
    tab.forward.clear();
    tab.bindings[tab.activeRouteRecord?.id]?.rememberFocus();
    final index = tab.liveRoutes.indexOf(oldRoute!);
    if (index < 0 || newRoute == null) return;
    tab.liveRoutes[index] = newRoute;
    tab.auxiliaryRoutes.remove(oldRoute);
    final previous = tab.tracked.remove(oldRoute);
    if (previous != null) {
      tab.bindings[previous.id]?.setActive(false);
      tab.record.routes.removeWhere((r) => r.id == previous.id);
    }
    _observe(newRoute);
  }

  void _observe(Route<dynamic> route) {
    if (route is! AppPageRoute) {
      tab.updateActivity(tab.owner.record.activeId == tab.record.id);
      return;
    }
    // Suspend before building the incoming route; its builder must run only
    // in the real route context, never speculatively from this observer.
    if (identical(tab.liveRoutes.last, route)) {
      for (final binding in tab.bindings.values) {
        binding.setActive(false);
      }
    }
    final args = route.settings.arguments;
    if (args is WorkspaceRouteRecord) {
      _track(route, args);
    } else {
      route.workspaceWrapper = (child) {
        final record = describeWorkspacePage(child);
        if (record == null) {
          if (isWorkspaceAuxiliaryPage(child)) tab.auxiliaryRoutes.add(route);
          tab.updateActivity(tab.owner.record.activeId == tab.record.id);
          tab.owner._changed();
          return child;
        }
        _track(route, record);
        return route.workspaceWrapper!(child);
      };
    }
  }

  void _track(AppPageRoute route, WorkspaceRouteRecord record) {
    final added = !tab.record.routes.any((r) => r.id == record.id);
    if (added) {
      // Replacement can occur below the visible route. Keep its exact stack
      // position rather than appending it as a new current page.
      final index = tab.liveRoutes.indexOf(route);
      final before = tab.liveRoutes
          .take(index)
          .where(tab.tracked.containsKey)
          .length;
      tab.record.routes.insert(before, record);
    }
    tab.tracked[route] = record;
    final binding = tab.binding(record);
    route.workspaceWrapper = (child) =>
        _DeferredPage(binding: binding, child: child);
    tab.updateActivity(tab.owner.record.activeId == tab.record.id);
    if (added) {
      tab.owner._changed();
    } else {
      tab.owner._scheduleSync();
    }
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _remove(route, fromPop: true);
  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      _remove(route, fromPop: false);
  void _remove(Route<dynamic> route, {required bool fromPop}) {
    tab.liveRoutes.remove(route);
    tab.auxiliaryRoutes.remove(route);
    final record = tab.tracked.remove(route);
    final wasPendingBack = tab.pendingBack;
    if (wasPendingBack) tab.pendingBack = false;
    if (fromPop) {
      if (record != null) {
        if (wasPendingBack) {
          // The page this back() just left is the forward target.
          tab.forward.add(record);
        } else {
          // Programmatic pops (e.g. popUntil) are not user back navigation.
          tab.forward.clear();
        }
      }
      // Auxiliary/temporary routes have no tracked record: they never seed or
      // clear the forward stack.
    } else {
      // didRemove never seeds forward and invalidates the retained targets.
      tab.forward.clear();
    }
    if (record != null) {
      tab.record.routes.removeWhere((r) => r.id == record.id);
    }
    if (tab.record.routes.isEmpty) return;
    tab.updateActivity(tab.owner.record.activeId == tab.record.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (tab.owner.mounted) {
        tab.bindings[tab.activeRouteRecord?.id]?.restoreFocus();
      }
    });
    tab.owner._changed();
  }
}

class _DeferredPage extends StatefulWidget {
  const _DeferredPage({required this.binding, required this.child});
  final WorkspacePageBinding binding;
  final Widget child;
  @override
  State<_DeferredPage> createState() => _DeferredPageState();
}

class _DeferredPageState extends State<_DeferredPage> {
  bool built = false;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.binding,
    builder: (context, _) {
      built = built || widget.binding.active;
      return WorkspacePageScope(
        binding: widget.binding,
        child: built ? widget.child : const SizedBox(),
      );
    },
  );
}
