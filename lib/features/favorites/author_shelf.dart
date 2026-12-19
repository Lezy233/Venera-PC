import 'package:flutter/material.dart';
import 'package:venera_next/components/menu.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/foundation/translations.dart';
import 'author_shelf_model.dart';
import 'favorite_models.dart';
import 'favorite_order.dart';

/// One favorite folder's matching members in the all-folder author view.
class FavoriteFolderGroup {
  const FavoriteFolderGroup(this.folder, this.items);
  final String folder;
  final List<FavoriteItem> items;
}

/// Groups folder-attributed members by their favorite folder, so a comic that
/// sits in several folders appears in every one of them. [folderOrder] keeps
/// the sidebar order; folders outside it keep their first-appearance order.
List<FavoriteFolderGroup> favoriteFolderGroups(
  Iterable<FavoriteItemWithFolderInfo> members, {
  Iterable<String> folderOrder = const [],
}) {
  final grouped = <String, List<FavoriteItem>>{};
  final seen = <String, Set<FavoriteIdentity>>{};
  for (final item in members) {
    final identities = seen.putIfAbsent(item.folder, () => {});
    if (!identities.add(favoriteIdentity(item))) continue;
    grouped.putIfAbsent(item.folder, () => []).add(item);
  }
  final order = folderOrder.toList();
  final known = order.toSet();
  return [
    for (final folder in order)
      if (grouped.containsKey(folder))
        FavoriteFolderGroup(folder, List.unmodifiable(grouped[folder]!)),
    for (final folder in grouped.keys)
      if (!known.contains(folder))
        FavoriteFolderGroup(folder, List.unmodifiable(grouped[folder]!)),
  ];
}

/// Vertical author groups for `authorManual`, and the favorite-folder groups
/// of the all folder under an author filter.
///
/// Every [AuthorShelfGroup] becomes an author header row (name + group size)
/// followed by the ordinary favorite card grid, so cards keep the shared
/// display settings, selection, menu, hover and workspace-drag semantics of
/// every other sort mode. There is no horizontal strip, no collapse/expand
/// state and no in-group drag reordering. When [folderGroups] is given, the
/// same shape is used per favorite folder instead.
class FavoriteFolderComics extends StatelessWidget {
  const FavoriteFolderComics({
    super.key,
    required this.comics,
    required this.members,
    required this.folder,
    required this.shelves,
    required this.aliases,
    required this.isCurrent,
    this.folderGroups,
    this.onOpenFolder,
    this.selections,
    this.onSelectionChanged,
    this.onClearSelection,
    this.menuBuilder,
    this.onTap,
    this.onLongPressed,
    this.useFavoriteDisplaySettings = true,
  });
  final List<FavoriteItem> comics;
  final List<FavoriteItem> members;
  final String folder;
  final bool shelves;
  final Map<String, String> aliases;

  /// All folder with an author filter: matching members per favorite folder.
  /// When given it replaces [shelves] and [members], and [comics] is only the
  /// flat union of the groups.
  final List<FavoriteFolderGroup>? folderGroups;

  /// Opens one favorite folder of a [folderGroups] group.
  final void Function(String folder)? onOpenFolder;

  /// Kept for the host page contract; grouping no longer depends on stored
  /// per-author shelf state, so nothing reads it.
  final bool Function() isCurrent;
  final Map<Comic, bool>? selections;
  final void Function(Comic, bool)? onSelectionChanged;
  final VoidCallback? onClearSelection;
  final List<MenuEntry> Function(Comic)? menuBuilder;
  final void Function(Comic, int)? onTap;
  final void Function(Comic, int)? onLongPressed;
  final bool useFavoriteDisplaySettings;

  @override
  Widget build(BuildContext context) {
    final byFolder = folderGroups;
    if (byFolder != null) {
      if (byFolder.isEmpty) {
        return const SliverToBoxAdapter(child: SizedBox.shrink());
      }
      return SliverMainAxisGroup(
        slivers: [
          for (final group in byFolder) ...[
            SliverToBoxAdapter(
              child: FavoriteFolderGroupHeader(
                folder: folder,
                group: group,
                onOpenFolder: onOpenFolder,
              ),
            ),
            SliverGridComics(
              key: ValueKey((
                'favorite-folder-group-grid',
                folder,
                group.folder,
              )),
              comics: group.items,
              selections: selections,
              onSelectionChanged: onSelectionChanged,
              onClearSelection: onClearSelection,
              menuBuilder: menuBuilder,
              onTap: onTap,
              onLongPressed: onLongPressed,
              useFavoriteDisplaySettings: useFavoriteDisplaySettings,
            ),
          ],
        ],
      );
    }
    if (!shelves) {
      return SliverGridComics(
        comics: comics,
        selections: selections,
        onSelectionChanged: onSelectionChanged,
        onClearSelection: onClearSelection,
        menuBuilder: menuBuilder,
        onTap: onTap,
        onLongPressed: onLongPressed,
        useFavoriteDisplaySettings: useFavoriteDisplaySettings,
      );
    }
    final groups = authorShelves(
      members,
      aliases: aliases,
      visible: comics
          .where((item) => isBlocked(item) == null)
          .map(favoriteIdentity)
          .toSet(),
    );
    if (groups.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }
    return SliverMainAxisGroup(
      slivers: [
        for (final group in groups) ...[
          SliverToBoxAdapter(
            child: AuthorGroupHeader(folder: folder, group: group),
          ),
          SliverGridComics(
            key: ValueKey(('author-shelf-grid', folder, group.author)),
            comics: group.items,
            selections: selections,
            onSelectionChanged: onSelectionChanged,
            onClearSelection: onClearSelection,
            menuBuilder: menuBuilder,
            onTap: onTap,
            onLongPressed: onLongPressed,
            useFavoriteDisplaySettings: useFavoriteDisplaySettings,
          ),
        ],
      ],
    );
  }
}

/// Single-row author header: display name (or the unnamed-author fallback)
/// plus the number of cards in the group below it.
class AuthorGroupHeader extends StatelessWidget {
  const AuthorGroupHeader({
    super.key,
    required this.folder,
    required this.group,
  });

  final String folder;
  final AuthorShelfGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label = group.author ?? 'Unnamed author'.tl;
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: AppSizes.hairline),
            const SizedBox(height: AppSpacing.md),
            Row(
              key: ValueKey(('author-shelf-header', folder, group.author)),
              children: [
                Expanded(
                  child: Text(
                    label,
                    key: ValueKey(('author-shelf-name', folder, group.author)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Container(
                  key: ValueKey(('author-shelf-count', folder, group.author)),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: appSurface(
                    color: theme.colorScheme.surfaceContainerHighest,
                    radius: AppRadius.pill,
                  ),
                  child: Text(
                    '${group.items.length}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// Single-row favorite-folder header for the all-folder author view: the
/// folder name, how many matching cards the group holds, and the way into
/// that folder (which keeps the active author filter).
class FavoriteFolderGroupHeader extends StatelessWidget {
  const FavoriteFolderGroupHeader({
    super.key,
    required this.folder,
    required this.group,
    this.onOpenFolder,
  });

  /// The page folder these keys are scoped to (the all-folder label).
  final String folder;
  final FavoriteFolderGroup group;
  final void Function(String value)? onOpenFolder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final open = onOpenFolder;
    return Semantics(
      header: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.lg,
          AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Divider(height: AppSizes.hairline),
            const SizedBox(height: AppSpacing.md),
            InkWell(
              key: ValueKey((
                'favorite-folder-group-header',
                folder,
                group.folder,
              )),
              onTap: open == null ? null : () => open(group.folder),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      group.folder,
                      key: ValueKey((
                        'favorite-folder-group-name',
                        folder,
                        group.folder,
                      )),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Container(
                    key: ValueKey((
                      'favorite-folder-group-count',
                      folder,
                      group.folder,
                    )),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                      vertical: AppSpacing.xs,
                    ),
                    decoration: appSurface(
                      color: theme.colorScheme.surfaceContainerHighest,
                      radius: AppRadius.pill,
                    ),
                    child: Text(
                      '${group.items.length}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  if (open != null) ...[
                    const SizedBox(width: AppSpacing.xs),
                    Icon(
                      Icons.chevron_right,
                      size: AppSizes.shellSearchIconSize,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
