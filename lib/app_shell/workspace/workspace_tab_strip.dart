import 'package:flutter/material.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'package:venera_next/routing/app_navigation.dart';
import 'package:venera_next/components/workspace_comic_drag.dart';
import 'package:window_manager/window_manager.dart';

final workspaceTabDragActive = ValueNotifier<bool>(false);
final workspaceTabPointerOver = ValueNotifier<bool>(false);

class WorkspaceWindowDragArea extends StatelessWidget {
  const WorkspaceWindowDragArea({
    super.key,
    required this.child,
    this.onDoubleTap,
  });
  final Widget child;

  /// Handles a double tap on the blank area. Passing this deliberately gives
  /// up [DragToMoveArea]'s double-tap-to-maximize: the title bar keeps window
  /// sizing through its controls and the system menu instead.
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([
      workspaceTabDragActive,
      workspaceTabPointerOver,
    ]),
    builder: (context, child) {
      if (workspaceTabDragActive.value) {
        return IgnorePointer(child: child);
      }
      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        // Pointer-over a tab suppresses only the window move; the double tap
        // must stay live so hovering a tab does not disable new-tab creation.
        onPanStart: workspaceTabPointerOver.value
            ? null
            : (details) => windowManager.startDragging(),
        onDoubleTap: onDoubleTap,
        child: child,
      );
    },
    child: child,
  );
}

String workspaceTitle(WorkspaceRouteRecord record) =>
    (record.arguments['title'] ??
            record.arguments['keyword'] ??
            switch (record.kind) {
              WorkspacePageKind.home => 'Home'.tl,
              WorkspacePageKind.favorites => 'Favorites'.tl,
              WorkspacePageKind.explore => 'Explore'.tl,
              WorkspacePageKind.categories => 'Categories'.tl,
              WorkspacePageKind.search => 'Search'.tl,
              WorkspacePageKind.searchResults => 'Search'.tl,
              WorkspacePageKind.aggregatedSearch => 'Search'.tl,
              WorkspacePageKind.comic => record.arguments['id'],
              WorkspacePageKind.reader => record.arguments['id'] ?? 'Reader'.tl,
              WorkspacePageKind.settings => 'Settings'.tl,
            })
        .toString();

class WorkspaceTabStrip extends StatelessWidget {
  const WorkspaceTabStrip({
    super.key,
    required this.record,
    required this.activate,
    required this.close,
    required this.newTab,
    required this.visited,
    required this.reorder,
    this.openBackground,
    this.openBackgroundAt,
    this.inline = false,
  });
  final WorkspaceRecord record;
  final ValueChanged<String> activate, close;
  final VoidCallback newTab;
  final Set<String> visited;
  final void Function(int oldIndex, int newIndex) reorder;
  final ValueChanged<WorkspaceRouteRecord>? openBackground;
  final void Function(int index, WorkspaceRouteRecord route)? openBackgroundAt;
  final bool inline;
  @override
  Widget build(BuildContext context) {
    final scale =
        MediaQuery.textScalerOf(context).scale(AppFontSize.body) /
        AppFontSize.body;
    return DragTarget<WorkspaceComicDrag>(
      onWillAcceptWithDetails: (details) =>
          openBackground != null && !details.data.cancelled,
      onAcceptWithDetails: (details) {
        if (details.data.cancelled) return;
        for (final route in details.data.routes) {
          openBackground?.call(route);
        }
      },
      builder: (context, candidates, rejected) => FocusTraversalGroup(
        // Tab order must follow the visual tab order even while the strip is
        // scrolled; reading-order sorting over clipped tabs is unstable.
        policy: WidgetOrderTraversalPolicy(),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.all(
              width: AppSizes.hairline,
              color: candidates.isNotEmpty
                  ? Theme.of(context).colorScheme.primary
                  : Theme.of(context).colorScheme.outline.withValues(alpha: 0),
            ),
          ),
          child: Material(
            color: Theme.of(context).colorScheme.shellSurface,
            child: Container(
              height: inline
                  ? AppSizes.titleBarHeight
                  : AppSizes.workspaceTabHeight * scale,
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: Theme.of(context).colorScheme.shellBorder,
                    width: inline ? 0 : AppSizes.hairline,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Background layer: dragging anywhere the tabs do not
                        // cover moves the window; a double tap creates a tab.
                        WorkspaceWindowDragArea(
                          onDoubleTap: newTab,
                          child: const SizedBox.expand(),
                        ),
                        // Foreground layer: only the tabs themselves (and the
                        // trailing append drop target) are hit-testable, so
                        // blank space falls through to the layer below. The
                        // hover region wraps the tab row, not the viewport:
                        // an opaque region over the viewport would swallow the
                        // background's blank-area taps.
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          hitTestBehavior: HitTestBehavior.deferToChild,
                          child: MouseRegion(
                            onEnter: (_) =>
                                workspaceTabPointerOver.value = true,
                            onExit: (_) =>
                                workspaceTabPointerOver.value = false,
                            child: Row(
                              children: [
                                for (
                                  var index = 0;
                                  index < record.tabs.length;
                                  index++
                                )
                                  _ComicDropTarget(
                                    index: index,
                                    openBackgroundAt: openBackgroundAt,
                                    child: _ReorderableTab(
                                      key: ValueKey(record.tabs[index].id),
                                      index: index,
                                      maxIndex: record.tabs.length - 1,
                                      reorder: reorder,
                                      child: _Tab(
                                        title: workspaceTitle(
                                          record.tabs[index].current,
                                        ),
                                        active:
                                            record.activeId ==
                                            record.tabs[index].id,
                                        activate: () =>
                                            activate(record.tabs[index].id),
                                        close: () =>
                                            close(record.tabs[index].id),
                                        scale: scale,
                                        inline: inline,
                                      ),
                                    ),
                                  ),
                                _ComicDropTarget(
                                  index: record.tabs.length,
                                  openBackgroundAt: openBackgroundAt,
                                  child: const SizedBox(width: 8),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  _AllTabsButton(
                    record: record,
                    activate: activate,
                    visited: visited,
                  ),
                  IconButton(
                    tooltip: 'New tab'.tl,
                    onPressed: newTab,
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Resolves the root-navigator context and the [RelativeRect] covering
/// [anchor]'s render box in the root overlay.
///
/// The tab strip lives above the app's Navigator, so menus cannot use the
/// local context directly. Callers show their menu through the returned root
/// context while keeping the standard popup route, items and keyboard
/// semantics.
({BuildContext context, RelativeRect position})? _menuAnchor(
  BuildContext anchor,
) {
  final navigator = appNavigation.rootNavigatorKey.currentState;
  final rootContext = navigator?.context;
  final box = anchor.findRenderObject() as RenderBox?;
  final overlay = navigator?.overlay?.context.findRenderObject() as RenderBox?;
  if (rootContext == null || box == null || !box.hasSize || overlay == null) {
    return null;
  }
  return (
    context: rootContext,
    position: RelativeRect.fromRect(
      Rect.fromPoints(
        box.localToGlobal(Offset.zero, ancestor: overlay),
        box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay),
      ),
      Offset.zero & overlay.size,
    ),
  );
}

/// Opens the "All N" tab list from the merged title bar.
class _AllTabsButton extends StatelessWidget {
  const _AllTabsButton({
    required this.record,
    required this.activate,
    required this.visited,
  });

  final WorkspaceRecord record;
  final ValueChanged<String> activate;
  final Set<String> visited;

  List<PopupMenuEntry<String>> _items() => [
    for (final tab in record.tabs)
      PopupMenuItem<String>(
        value: tab.id,
        child: ListTile(
          dense: true,
          selected: tab.id == record.activeId,
          leading: Icon(
            visited.contains(tab.id) ? Icons.tab : Icons.pending_outlined,
          ),
          title: Text(workspaceTitle(tab.current)),
        ),
      ),
  ];

  Future<void> _showMenu(BuildContext buttonContext) async {
    final anchor = _menuAnchor(buttonContext);
    if (anchor == null) return;
    final selected = await showMenu<String>(
      context: anchor.context,
      position: anchor.position,
      items: _items(),
    );
    if (selected != null) activate(selected);
  }

  @override
  Widget build(BuildContext context) => Tooltip(
    message: 'All tabs'.tl,
    child: Builder(
      builder: (buttonContext) => InkWell(
        onTap: () => _showMenu(buttonContext),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
          child: Text('All @count'.tlParams({'count': record.tabs.length})),
        ),
      ),
    ),
  );
}

class _ComicDropTarget extends StatelessWidget {
  const _ComicDropTarget({
    required this.index,
    this.openBackgroundAt,
    required this.child,
  });
  final int index;
  final void Function(int, WorkspaceRouteRecord)? openBackgroundAt;
  final Widget child;
  @override
  Widget build(BuildContext context) => DragTarget<WorkspaceComicDrag>(
    onWillAcceptWithDetails: (details) =>
        openBackgroundAt != null && !details.data.cancelled,
    onAcceptWithDetails: (details) {
      if (details.data.cancelled) return;
      for (final route in details.data.routes) {
        openBackgroundAt?.call(index, route);
      }
    },
    builder: (context, candidates, rejected) => Stack(
      clipBehavior: Clip.none,
      children: [
        child,
        if (candidates.isNotEmpty)
          Positioned(
            left: 0,
            top: 2,
            bottom: 2,
            child: Container(
              width: 3,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          ),
      ],
    ),
  );
}

class _ReorderableTab extends StatefulWidget {
  const _ReorderableTab({
    super.key,
    required this.index,
    required this.maxIndex,
    required this.reorder,
    required this.child,
  });
  final int index;
  final int maxIndex;
  final void Function(int, int) reorder;
  final Widget child;
  @override
  State<_ReorderableTab> createState() => _ReorderableTabState();
}

enum _TabMenuAction { moveLeft, moveRight }

class _ReorderableTabState extends State<_ReorderableTab> {
  bool dragging = false;
  double lastX = 0;

  /// Right-click entry point for reordering. It calls the same [reorder]
  /// callback as the long-press drag and never touches the drag notifier.
  Future<void> _showMenu() async {
    final anchor = _menuAnchor(context);
    if (anchor == null) return;
    final selected = await showMenu<_TabMenuAction>(
      context: anchor.context,
      position: anchor.position,
      items: [
        PopupMenuItem(
          value: _TabMenuAction.moveLeft,
          enabled: widget.index > 0,
          child: Text('Move left'.tl),
        ),
        PopupMenuItem(
          value: _TabMenuAction.moveRight,
          enabled: widget.index < widget.maxIndex,
          child: Text('Move right'.tl),
        ),
      ],
    );
    switch (selected) {
      case _TabMenuAction.moveLeft:
        widget.reorder(widget.index, widget.index - 1);
      case _TabMenuAction.moveRight:
        widget.reorder(widget.index, widget.index + 1);
      case null:
        break;
    }
  }

  void _beginDrag(Offset globalPosition) {
    dragging = true;
    lastX = globalPosition.dx;
    workspaceTabDragActive.value = true;
    setState(() {});
  }

  void _moveDrag(Offset globalPosition) {
    final delta = globalPosition.dx - lastX;
    if (delta > 72 && widget.index < widget.maxIndex) {
      widget.reorder(widget.index, widget.index + 1);
      lastX = globalPosition.dx;
    } else if (delta < -72 && widget.index > 0) {
      widget.reorder(widget.index, widget.index - 1);
      lastX = globalPosition.dx;
    }
  }

  void _endDrag() {
    if (!dragging) return;
    dragging = false;
    workspaceTabDragActive.value = false;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onSecondaryTapUp: (_) => _showMenu(),
    // Desktop pointers start reordering as soon as the drag clears the slop:
    // waiting for a long press loses the gesture to the window's own title-bar
    // drag on macOS, which is exactly the reported "dragging a tab moves the
    // window" behaviour.
    onHorizontalDragStart: (details) => _beginDrag(details.globalPosition),
    onHorizontalDragUpdate: (details) => _moveDrag(details.globalPosition),
    onHorizontalDragEnd: (_) => _endDrag(),
    onHorizontalDragCancel: _endDrag,
    onLongPressStart: (details) => _beginDrag(details.globalPosition),
    onLongPressMoveUpdate: (details) => _moveDrag(details.globalPosition),
    onLongPressEnd: (_) => _endDrag(),
    child: AnimatedOpacity(
      opacity: dragging ? .55 : 1,
      duration: AppMotion.fast,
      child: widget.child,
    ),
  );
}

class _Tab extends StatefulWidget {
  const _Tab({
    required this.title,
    required this.active,
    required this.activate,
    required this.close,
    required this.scale,
    required this.inline,
  });
  final String title;
  final bool active;
  final VoidCallback activate, close;
  final double scale;
  final bool inline;
  @override
  State<_Tab> createState() => _TabState();
}

class _TabState extends State<_Tab> {
  bool hover = false, focus = false;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final showClose = widget.active || hover || focus;
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: Focus(
        onFocusChange: (value) => setState(() => focus = value),
        child: Semantics(
          selected: widget.active,
          button: true,
          label: widget.title,
          child: Tooltip(
            message: widget.title,
            waitDuration: AppMotion.tooltipWait,
            child: Material(
              color: widget.active
                  ? scheme.accentContainer.withValues(alpha: .55)
                  : scheme.shellSurface,
              child: Container(
                decoration: BoxDecoration(
                  border: Border(
                    right: BorderSide(
                      color: scheme.outlineVariant.withValues(alpha: .45),
                      width: AppSizes.hairline,
                    ),
                  ),
                ),
                child: InkWell(
                  onTap: widget.activate,
                  child: SizedBox(
                    width: AppSizes.workspaceTabWidth * widget.scale,
                    child: Row(
                      children: [
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        ExcludeSemantics(
                          excluding: !showClose,
                          child: IgnorePointer(
                            ignoring: !showClose,
                            child: Opacity(
                              opacity: showClose ? 1 : 0,
                              child: SizedBox.square(
                                dimension: widget.inline
                                    ? AppSizes.titleBarHeight
                                    : AppSizes.workspaceTabHeight,
                                child: IconButton(
                                  tooltip: 'Close tab'.tl,
                                  onPressed: showClose ? widget.close : null,
                                  icon: const Icon(
                                    Icons.close,
                                    size: AppSizes.shellIconSize,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
