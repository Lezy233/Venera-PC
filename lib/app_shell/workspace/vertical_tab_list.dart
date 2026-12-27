import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:venera_next/components/workspace_comic_drag.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'package:venera_next/foundation/workspace_tab_drag.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';

/// Horizontal inset of a vertical tab block inside its row. The drag proxy
/// floats its surface at the same inset, so a lifted tab keeps the resting
/// tab's geometry (`design-spec.md` §4 设计一致性不变式 ③).
const double _tabHorizontalInset = AppSpacing.sm;

/// Decorates the drag proxy of one vertical tab (`design-spec.md` §4 设计一致性
/// 不变式 ③).
///
/// The framework's default proxy wraps the dragged item in a rectangular
/// [Material] whose elevation animates 0 → 6: it paints an opaque block across
/// the whole row and drops the tab's superellipse corners. Here the item keeps
/// its own superellipse surface and an inset superellipse plate floats behind
/// it — `contentSurfaceRaised` fill, 1px `shellBorder` and
/// [AppShadows.floating] fading in with the lift animation — so a lifted tab
/// reads as the same block, lifted.
Widget _tabDragProxy(Widget child, int index, Animation<double> animation) {
  return AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final scheme = Theme.of(context).colorScheme;
      final lift = Curves.easeOut.transform(animation.value);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: _tabHorizontalInset,
            right: _tabHorizontalInset,
            top: 0,
            bottom: 0,
            child: DecoratedBox(
              key: const ValueKey('vertical-tab-drag-proxy'),
              decoration: appSurface(
                color: scheme.contentSurfaceRaised,
                radius: AppRadius.md,
                side: BorderSide(
                  color: scheme.shellBorder,
                  width: AppSizes.hairline,
                ),
                shadows: _floatingShadows(scheme, lift),
              ),
            ),
          ),
          child!,
        ],
      );
    },
  );
}

/// [AppShadows.floating] scaled by the proxy's lift (0 = still resting on the
/// list, 1 = fully lifted), so the shadow grows in with the drag animation
/// instead of appearing at full strength on the first frame.
List<BoxShadow>? _floatingShadows(ColorScheme scheme, double lift) {
  if (lift <= 0) return null;
  return [
    for (final shadow in AppShadows.floating(scheme))
      BoxShadow(
        color: shadow.color.withValues(alpha: shadow.color.a * lift),
        blurRadius: shadow.blurRadius * lift,
        offset: shadow.offset * lift,
      ),
  ];
}

/// The vertical tab list shown in the bookshelf sidebar when the tab bar
/// position is `side`.
///
/// Fixed entries are plain buttons: they never join [WorkspaceRecord.tabs],
/// cannot be dragged or closed, and every click opens a fresh root tab. The
/// ordinary tabs below share the same record and callbacks as
/// [WorkspaceTabStrip].
class VerticalTabList extends StatefulWidget {
  const VerticalTabList({
    super.key,
    required this.record,
    required this.activate,
    required this.close,
    required this.newTab,
    required this.onOpenSettings,
    required this.reorder,
    this.settingsOpen = false,
    this.visited = const <String>{},
    this.openBackground,
  });

  final WorkspaceRecord record;
  final ValueChanged<String> activate, close;
  final VoidCallback newTab;
  final VoidCallback onOpenSettings;

  /// Whether the workspace settings fixed page is open, which shows the
  /// settings button in its selected state.
  final bool settingsOpen;
  final Set<String> visited;
  final void Function(int oldIndex, int newIndex) reorder;
  final void Function(WorkspaceRouteRecord route, {bool activateNow})?
  openBackground;

  @override
  State<VerticalTabList> createState() => _VerticalTabListState();
}

class _VerticalTabListState extends State<VerticalTabList> {
  static const _fixedEntries = <(WorkspacePageKind, IconData, String)>[
    (WorkspacePageKind.search, Icons.search, 'Search'),
    (WorkspacePageKind.home, Icons.home_outlined, 'Home'),
    (WorkspacePageKind.favorites, Icons.local_activity_outlined, 'Favorites'),
    (WorkspacePageKind.explore, Icons.explore_outlined, 'Explore'),
    (WorkspacePageKind.categories, Icons.category_outlined, 'Categories'),
  ];

  /// The framework's drop animation lasts 250 ms before `onReorder` runs.
  /// This fallback only covers paths that never call `onReorder` (a press with
  /// no movement, a cancelled pointer, a no-op reorder) and deliberately waits
  /// past that animation so a held drag is never released early.
  static const _dropSettleFallback = Duration(milliseconds: 300);

  Timer? _dragReleaseTimer;
  bool _holdingDrag = false;
  Offset? _dropPosition;

  @override
  void dispose() {
    _dragReleaseTimer?.cancel();
    _dragReleaseTimer = null;
    if (_holdingDrag) {
      _holdingDrag = false;
      final position = _dropPosition;
      _dropPosition = null;
      scheduleMicrotask(() {
        if (!workspaceTabDragActive.value) return;
        workspaceTabDragReleasePosition.value = position;
        workspaceTabDragActive.value = false;
      });
    }
    super.dispose();
  }

  void _handlePointerDown(PointerDownEvent event) {
    if (event.buttons & kPrimaryButton == 0) return;
    _dragReleaseTimer?.cancel();
    _dragReleaseTimer = null;
    _holdingDrag = true;
    _dropPosition = event.position;
    workspaceTabDragReleasePosition.value = null;
    workspaceTabDragActive.value = true;
  }

  void _handlePointerMove(PointerMoveEvent event) {
    if (_holdingDrag) _dropPosition = event.position;
  }

  void _handlePointerUp(PointerUpEvent event) {
    if (!_holdingDrag) return;
    _dropPosition = event.position;
    _scheduleFallbackRelease();
  }

  void _handlePointerCancel(PointerCancelEvent event) {
    if (!_holdingDrag) return;
    _dropPosition = event.position;
    _scheduleFallbackRelease();
  }

  void _scheduleFallbackRelease() {
    _dragReleaseTimer?.cancel();
    _dragReleaseTimer = Timer(_dropSettleFallback, () {
      _dragReleaseTimer = null;
      _releaseDragHold();
    });
  }

  void _releaseDragHold() {
    if (!_holdingDrag) return;
    _holdingDrag = false;
    _dragReleaseTimer?.cancel();
    _dragReleaseTimer = null;
    final position = _dropPosition;
    _dropPosition = null;
    workspaceTabDragReleasePosition.value = position;
    workspaceTabDragActive.value = false;
  }

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final scheme = Theme.of(context).colorScheme;
    final scale =
        MediaQuery.textScalerOf(context).scale(AppFontSize.body) /
        AppFontSize.body;
    return DragTarget<WorkspaceComicDrag>(
      onWillAcceptWithDetails: (details) =>
          widget.openBackground != null && !details.data.cancelled,
      onAcceptWithDetails: (details) {
        if (details.data.cancelled) return;
        for (final route in details.data.routes) {
          widget.openBackground?.call(route);
        }
      },
      builder: (context, candidates, rejected) => FocusTraversalGroup(
        policy: WidgetOrderTraversalPolicy(),
        child: SizedBox(
          width: AppSizes.bookshelfWidth,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(
                width: AppSizes.hairline,
                color: candidates.isNotEmpty
                    ? scheme.primary
                    : scheme.outline.withValues(alpha: 0),
              ),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _fixedEntryBar(context),
                  Divider(
                    height: AppSizes.hairline,
                    thickness: AppSizes.hairline,
                    color: scheme.shellBorder,
                  ),
                  Expanded(
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        // Blank space below the tabs double-taps to a new tab.
                        GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onDoubleTap: widget.newTab,
                          child: const SizedBox.expand(),
                        ),
                        Align(
                          alignment: Alignment.topCenter,
                          child: ReorderableListView.builder(
                            shrinkWrap: true,
                            scrollDirection: Axis.vertical,
                            buildDefaultDragHandles: false,
                            padding: EdgeInsets.zero,
                            // Keep the tab's superellipse surface and shell
                            // tokens while it is lifted instead of the
                            // framework's rectangular default proxy.
                            proxyDecorator: _tabDragProxy,
                            itemCount: record.tabs.length,
                            // ignore: deprecated_member_use
                            onReorder: (oldIndex, newIndex) {
                              final target = newIndex > oldIndex
                                  ? newIndex - 1
                                  : newIndex;
                              try {
                                widget.reorder(oldIndex, target);
                              } finally {
                                // Release only after the reorder callback has
                                // run; the drop animation has already finished.
                                _releaseDragHold();
                              }
                            },
                            itemBuilder: (context, index) {
                              final tab = record.tabs[index];
                              return Listener(
                                key: ValueKey(tab.id),
                                onPointerDown: _handlePointerDown,
                                onPointerMove: _handlePointerMove,
                                onPointerUp: _handlePointerUp,
                                onPointerCancel: _handlePointerCancel,
                                child: ReorderableDragStartListener(
                                  index: index,
                                  child: _VerticalTab(
                                    title: workspaceTitle(tab.current),
                                    active: record.activeId == tab.id,
                                    activate: () => widget.activate(tab.id),
                                    close: () => widget.close(tab.id),
                                    scale: scale,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: AppSizes.hairline,
                    thickness: AppSizes.hairline,
                    color: scheme.shellBorder,
                  ),
                  _settingsButton(context),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The settings entry in the bottom-left corner. It is the same square icon
  /// button as the five fixed entries at the top — no text label — and shows
  /// the selected accent block while the settings fixed page is open.
  /// See `design-spec.md` §4 and `openspec/changes/fixed-settings-page`.
  Widget _settingsButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox.square(
          dimension: AppSizes.bookshelfItemHeight,
          child: _sidebarIconButton(
            context,
            key: const ValueKey('vertical-tab-settings'),
            tooltip: 'Settings'.tl,
            icon: Icons.settings_outlined,
            selected: widget.settingsOpen,
            onPressed: widget.onOpenSettings,
          ),
        ),
      ),
    );
  }

  Widget _fixedEntryBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: SizedBox(
        height: AppSizes.bookshelfItemHeight,
        child: Row(
          children: [
            for (final (kind, icon, label) in _fixedEntries)
              Expanded(
                child: _sidebarIconButton(
                  context,
                  key: ValueKey('vertical-tab-entry-${kind.name}'),
                  tooltip: label.tl,
                  icon: icon,
                  onPressed: widget.openBackground == null
                      ? null
                      : () => widget.openBackground!(
                          WorkspaceRouteRecord(kind: kind),
                          activateNow: true,
                        ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// One sidebar icon entry: the five fixed entries and the settings button
  /// share this builder, so hit area, icon size, foreground color, hover/focus
  /// feedback and the selected accent block cannot drift apart between them.
  Widget _sidebarIconButton(
    BuildContext context, {
    required Key key,
    required String tooltip,
    required IconData icon,
    bool? selected,
    required VoidCallback? onPressed,
  }) {
    final scheme = Theme.of(context).colorScheme;
    return IconButton(
      key: key,
      tooltip: tooltip,
      color: scheme.shellForeground,
      isSelected: selected,
      style: IconButton.styleFrom(
        backgroundColor: (selected ?? false)
            ? scheme.accentContainer.withValues(
                alpha: AppOpacity.selectedContainer,
              )
            : null,
        shape: appSuperellipse(radius: AppRadius.md),
      ),
      onPressed: onPressed,
      icon: Icon(icon, size: AppSizes.shellIconSize),
    );
  }
}

class _VerticalTab extends StatefulWidget {
  const _VerticalTab({
    required this.title,
    required this.active,
    required this.activate,
    required this.close,
    required this.scale,
  });

  final String title;
  final bool active;
  final VoidCallback activate, close;
  final double scale;

  @override
  State<_VerticalTab> createState() => _VerticalTabState();
}

class _VerticalTabState extends State<_VerticalTab> {
  final FocusNode _focusNode = FocusNode(debugLabel: 'vertical tab');
  bool _hovered = false;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    _focusNode.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    _focusNode.removeListener(_handleFocusChange);
    _focusNode.dispose();
    super.dispose();
  }

  void _handleFocusChange() {
    if (_focusNode.hasFocus != _focused) {
      setState(() => _focused = _focusNode.hasFocus);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final active = widget.active;
    final radius = BorderRadius.circular(AppRadius.md);
    final base = active
        ? scheme.accentContainer.withValues(alpha: AppOpacity.selectedContainer)
        : Colors.transparent;
    final color = _hovered && !active
        ? Color.alphaBlend(
            scheme.onSurface.withValues(alpha: AppOpacity.hover),
            base,
          )
        : base;
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _tabHorizontalInset),
      child: Semantics(
        selected: active,
        button: true,
        label: widget.title,
        child: MouseRegion(
          onEnter: (_) => _setHovered(true),
          onExit: (_) => _setHovered(false),
          child: Material(
            color: color,
            animateColor: true,
            animationDuration: reduceMotion ? Duration.zero : AppMotion.fast,
            shape: appSuperellipseFrom(radius),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              focusNode: _focusNode,
              onTap: widget.activate,
              customBorder: appSuperellipseFrom(radius),
              hoverColor: Colors.transparent,
              focusColor: Colors.transparent,
              highlightColor: Colors.transparent,
              child: DecoratedBox(
                decoration: appSurface(
                  borderRadius: radius,
                  side: BorderSide(
                    width: AppSizes.hairline,
                    color: _focused ? scheme.accent : Colors.transparent,
                  ),
                ),
                child: SizedBox(
                  height: AppSizes.workspaceTabHeight * widget.scale,
                  child: Row(
                    children: [
                      const SizedBox(width: AppSpacing.md),
                      Expanded(
                        child: Tooltip(
                          message: widget.title,
                          waitDuration: AppMotion.tooltipWait,
                          child: Text(
                            widget.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xs),
                      SizedBox.square(
                        dimension: AppSizes.workspaceTabHeight * widget.scale,
                        child: IconButton(
                          tooltip: 'Close tab'.tl,
                          onPressed: widget.close,
                          icon: const Icon(
                            Icons.close,
                            size: AppSizes.shellIconSize,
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
    );
  }

  void _setHovered(bool value) {
    if (value != _hovered) setState(() => _hovered = value);
  }
}
