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

/// Vertical author groups for `authorManual`.
///
/// Every [AuthorShelfGroup] becomes an author header row (name + group size)
/// followed by the ordinary favorite card grid, so cards keep the shared
/// display settings, selection, menu, hover and workspace-drag semantics of
/// every other sort mode. There is no horizontal strip, no collapse/expand
/// state and no in-group drag reordering.
class FavoriteFolderComics extends StatelessWidget {
  const FavoriteFolderComics({
    super.key,
    required this.comics,
    required this.members,
    required this.folder,
    required this.shelves,
    required this.aliases,
    required this.isCurrent,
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
