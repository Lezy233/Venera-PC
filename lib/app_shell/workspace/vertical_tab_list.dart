import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:venera_next/components/workspace_comic_drag.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';

/// The vertical tab list shown in the bookshelf sidebar when the tab bar
/// position is `side`.
///
/// Fixed entries are plain buttons: they never join [WorkspaceRecord.tabs],
/// cannot be dragged or closed, and every click opens a fresh root tab. The
/// ordinary tabs below share the same record and callbacks as
/// [WorkspaceTabStrip].
class VerticalTabList extends StatelessWidget {
  const VerticalTabList({
    super.key,
    required this.record,
    required this.activate,
    required this.close,
    required this.newTab,
    required this.onOpenSettings,
    required this.reorder,
    this.visited = const <String>{},
    this.openBackground,
  });

  final WorkspaceRecord record;
  final ValueChanged<String> activate, close;
  final VoidCallback newTab;
  final VoidCallback onOpenSettings;
  final Set<String> visited;
  final void Function(int oldIndex, int newIndex) reorder;
  final void Function(WorkspaceRouteRecord route, {bool activateNow})?
  openBackground;

  static const _fixedEntries = <(WorkspacePageKind, IconData, String)>[
    (WorkspacePageKind.search, Icons.search, 'Search'),
    (WorkspacePageKind.home, Icons.home_outlined, 'Home'),
    (WorkspacePageKind.favorites, Icons.local_activity_outlined, 'Favorites'),
    (WorkspacePageKind.explore, Icons.explore_outlined, 'Explore'),
    (WorkspacePageKind.categories, Icons.category_outlined, 'Categories'),
  ];

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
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
              color: scheme.shellSurface,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _newTabButton(context),
                  Divider(
                    height: AppSizes.hairline,
                    thickness: AppSizes.hairline,
                    color: scheme.shellBorder,
                  ),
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
                          onDoubleTap: newTab,
                          child: const SizedBox.expand(),
                        ),
                        Align(
                          alignment: Alignment.topCenter,
                          child: ReorderableListView.builder(
                            shrinkWrap: true,
                            scrollDirection: Axis.vertical,
                            buildDefaultDragHandles: false,
                            padding: EdgeInsets.zero,
                            itemCount: record.tabs.length,
                            // ignore: deprecated_member_use
                            onReorder: (oldIndex, newIndex) {
                              final target = newIndex > oldIndex
                                  ? newIndex - 1
                                  : newIndex;
                              reorder(oldIndex, target);
                            },
                            itemBuilder: (context, index) {
                              final tab = record.tabs[index];
                              return Listener(
                                key: ValueKey(tab.id),
                                onPointerDown: (event) {
                                  if (event.buttons & kPrimaryButton == 0) {
                                    return;
                                  }
                                  workspaceTabDragActive.value = true;
                                },
                                onPointerUp: (_) =>
                                    workspaceTabDragActive.value = false,
                                onPointerCancel: (_) =>
                                    workspaceTabDragActive.value = false,
                                child: ReorderableDragStartListener(
                                  index: index,
                                  child: _VerticalTab(
                                    title: workspaceTitle(tab.current),
                                    active: record.activeId == tab.id,
                                    activate: () => activate(tab.id),
                                    close: () => close(tab.id),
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

  Widget _newTabButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Tooltip(
          message: 'New tab'.tl,
          child: TextButton.icon(
            key: const ValueKey('vertical-tab-new'),
            onPressed: newTab,
            icon: const Icon(Icons.add, size: AppSizes.shellIconSize),
            label: Text('New tab'.tl),
          ),
        ),
      ),
    );
  }

  Widget _settingsButton(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
      child: Align(
        alignment: Alignment.centerLeft,
        child: Tooltip(
          message: 'Settings'.tl,
          child: TextButton.icon(
            key: const ValueKey('vertical-tab-settings'),
            onPressed: onOpenSettings,
            icon: const Icon(
              Icons.settings_outlined,
              size: AppSizes.shellIconSize,
            ),
            label: Text('Settings'.tl),
          ),
        ),
      ),
    );
  }

  Widget _fixedEntryBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: SizedBox(
        height: AppSizes.bookshelfItemHeight,
        child: Row(
          children: [
            for (final (kind, icon, label) in _fixedEntries)
              Expanded(
                child: IconButton(
                  key: ValueKey('vertical-tab-entry-${kind.name}'),
                  tooltip: label.tl,
                  color: scheme.shellForeground,
                  onPressed: openBackground == null
                      ? null
                      : () => openBackground!(
                          WorkspaceRouteRecord(kind: kind),
                          activateNow: true,
                        ),
                  icon: Icon(icon, size: AppSizes.shellIconSize),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _VerticalTab extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: active,
      button: true,
      label: title,
      child: Material(
        color: active
            ? scheme.accentContainer.withValues(alpha: .55)
            : scheme.shellSurface,
        child: Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: scheme.outlineVariant.withValues(alpha: .45),
                width: AppSizes.hairline,
              ),
            ),
          ),
          child: InkWell(
            onTap: activate,
            child: SizedBox(
              height: AppSizes.workspaceTabHeight * scale,
              child: Row(
                children: [
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: Tooltip(
                      message: title,
                      waitDuration: AppMotion.tooltipWait,
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xs),
                  SizedBox.square(
                    dimension: AppSizes.workspaceTabHeight * scale,
                    child: IconButton(
                      tooltip: 'Close tab'.tl,
                      onPressed: close,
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
    );
  }
}
