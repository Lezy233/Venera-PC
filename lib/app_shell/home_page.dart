import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:flutter/material.dart';
import 'package:venera_next/components/scroll.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/design_system/breakpoints.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/favorites/favorites.dart';
import 'package:venera_next/features/local_comics/local_comics.dart';
import 'package:venera_next/features/follow_updates/follow_updates.dart';
import 'package:venera_next/features/image_favorites/image_favorites.dart';
import 'package:venera_next/features/search/search.dart';
import 'package:venera_next/features/sync/sync.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:venera_next/foundation/widget_utils.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with WorkspaceRefreshAction<HomePage> {
  /// Bumped by the shell's refresh control: every summary below is built anew
  /// and re-reads its own data — history, read later, local comics, follow
  /// updates, sources and image favorites — through its existing load path.
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    publishWorkspaceRefresh(refreshCurrentPage);
  }

  /// The shell's refresh control for the home page.
  Future<void> refreshCurrentPage() async {
    if (!mounted) return;
    setState(() => _generation++);
  }

  @override
  Widget build(BuildContext context) {
    final content = SmoothCustomScrollView(
      key: ValueKey('home-summaries-$_generation'),
      slivers: [
        SliverPadding(padding: EdgeInsets.only(top: context.padding.top)),
        const SearchEntry(),
        const SyncStatusSummary(),
        HistorySummary(
          manager: HistoryScope.read(context),
          favoriteChanges: FavoritesScope.read(context),
        ),
        const ReadLaterSummary(),
        const LocalComicsSummary(),
        const FollowUpdatesWidget(),
        ComicSourceSummary(manager: ComicSourceManager.current),
        const ImageFavoritesSummary(),
        SliverPadding(padding: EdgeInsets.only(top: context.padding.bottom)),
      ],
    );
    return !Breakpoints.isCompact(context)
        ? content.paddingHorizontal(AppSpacing.sm)
        : content;
  }
}
