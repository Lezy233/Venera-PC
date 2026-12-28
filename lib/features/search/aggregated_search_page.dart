import "package:flutter/material.dart";
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:shimmer_animation/shimmer_animation.dart';
import "package:venera_next/components/appbar.dart";
import "package:venera_next/components/gesture.dart";
import "package:venera_next/components/scroll.dart";
import "package:venera_next/features/comic_widgets/comic_widgets.dart";
import "package:venera_next/foundation/context.dart";
import "package:venera_next/features/comic_source/comic_source.dart";
import "package:venera_next/foundation/translations.dart";
import "package:venera_next/foundation/widget_utils.dart";

import "search_result_page.dart";
import 'search_profile.dart';
import 'package:venera_next/components/favorite_display.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/global_preference_store.dart';
import 'package:venera_next/foundation/appdata.dart';

class AggregatedSearchPage extends StatefulWidget {
  const AggregatedSearchPage({
    super.key,
    required this.keyword,
    this.profileId,
  });

  final String keyword;
  final String? profileId;

  @override
  State<AggregatedSearchPage> createState() => _AggregatedSearchPageState();
}

class _AggregatedSearchPageState extends State<AggregatedSearchPage>
    with
        WorkspaceViewState<AggregatedSearchPage>,
        WorkspaceRefreshAction<AggregatedSearchPage> {
  late List<({String sourceKey, List<String> options})> _targets;

  /// Bumped by the shell's refresh control: each source section starts over,
  /// re-requesting its results with the shimmer frame it already shows.
  int _generation = 0;
  ScrollController _workspaceScroll = ScrollController();
  final _workspaceFocus = FocusNode(debugLabel: 'aggregate-query');
  double _workspaceOffset = 0;
  late String _workspaceInput;
  @override
  String get workspaceViewKey => 'aggregate-search';
  @override
  Map<String, dynamic> captureWorkspaceView() => {
    'keyword': _keyword,
    'input': _workspaceInput,
    'profileId': widget.profileId,
    'scroll': _workspaceOffset,
    'sources': [
      for (final target in _targets)
        {'sourceKey': target.sourceKey, 'options': List.of(target.options)},
    ],
    'collapsed': [
      for (final target in _targets)
        if (_collapsed.contains(target.sourceKey)) target.sourceKey,
    ],
  };
  @override
  void restoreWorkspaceView(Map<String, dynamic> saved) {
    if (saved.isEmpty) return;
    _collapsed.clear();
    final collapsed = saved['collapsed'];
    if (collapsed is List) {
      _collapsed.addAll(collapsed.whereType<String>());
    }
    _keyword = saved['keyword'] as String? ?? _keyword;
    _workspaceInput = saved['input'] as String? ?? _keyword;
    controller.currentText = _workspaceInput;
    if (saved['sources'] is List) {
      _targets = [
        for (final raw in saved['sources'] as List)
          (
            sourceKey: (raw as Map)['sourceKey'] as String,
            options: (raw['options'] as List?)?.cast<String>().toList() ?? [],
          ),
      ];
    }
    _workspaceOffset = (saved['scroll'] as num?)?.toDouble() ?? 0;
    _workspaceScroll.dispose();
    _workspaceScroll = ScrollController(initialScrollOffset: _workspaceOffset)
      ..addListener(_workspaceScrolled);
  }

  void _workspaceScrolled() {
    if (_workspaceScroll.hasClients) {
      _workspaceOffset = _workspaceScroll.offset;
      workspaceBinding?.changed();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    bindWorkspaceView();
    workspaceBinding?.registerFocus('aggregate-query', _workspaceFocus);
    publishWorkspaceRefresh(refreshCurrentPage);
  }

  /// The shell's refresh control: requests every source section again. The
  /// keyword, the selected sources and the collapsed sections stay as they
  /// are, and the sections re-run their own loading frames.
  Future<void> refreshCurrentPage() async {
    if (!mounted) return;
    setState(() => _generation++);
  }

  @override
  void dispose() {
    appdata.settings.removeListener(_settingsChanged);
    workspaceBinding?.unregisterFocus('aggregate-query', _workspaceFocus);
    _workspaceFocus.dispose();
    _workspaceScroll.dispose();
    super.dispose();
  }

  late final List<ResolvedSearchProfileSource> sources;

  late final SearchBarController controller;

  var _keyword = "";
  final Set<String> _collapsed = <String>{};

  void _toggleSource(String sourceKey) {
    setState(() {
      if (!_collapsed.add(sourceKey)) {
        _collapsed.remove(sourceKey);
      }
    });
  }

  @override
  void initState() {
    appdata.settings.addListener(_settingsChanged);
    // null explicitly means legacy global settings. The search entry resolves
    // the default once when initialized; a user's Global choice stays global.
    final selected = widget.profileId == null
        ? null
        : SearchProfileManager.instance.byId(widget.profileId!);
    if (selected != null) {
      sources = SearchProfileManager.instance.resolve(selected);
    } else {
      sources = [
        for (final item in searchProfileSourcesFromGlobals())
          if (ComicSource.find(item.sourceKey) case final source?)
            ResolvedSearchProfileSource(source: source, options: item.options),
      ];
    }
    _targets = [
      for (final source in sources)
        (sourceKey: source.source.key, options: List.of(source.options)),
    ];
    _keyword = widget.keyword;
    _workspaceInput = widget.keyword;
    controller = SearchBarController(
      currentText: widget.keyword,
      onSearch: (text) {
        setState(() {
          _keyword = text;
          _workspaceInput = text;
        });
      },
    );
    super.initState();
    _workspaceScroll.addListener(_workspaceScrolled);
  }

  void _settingsChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return SmoothCustomScrollView(
      controller: _workspaceScroll,
      slivers: [
        SliverSearchBar(
          controller: controller,
          focusNode: _workspaceFocus,
          action: const FavoriteDisplayButton(
            preference: DiscoveryPreferences.searchDisplayMode,
            tooltip: 'Search display mode',
            includeColumns: false,
          ),
          onChanged: (value) {
            _workspaceInput = value;
            workspaceBinding?.changed();
          },
        ),
        SliverList(
          key: ValueKey('$_keyword#$_generation'),
          delegate: SliverChildBuilderDelegate((context, index) {
            final target = _targets[index];
            final source = ComicSource.find(target.sourceKey);
            if (source?.searchPageData == null) {
              return _UnavailableSearchResult(
                key: ValueKey(target.sourceKey),
                sourceKey: target.sourceKey,
                collapsed: _collapsed.contains(target.sourceKey),
                onToggle: () => _toggleSource(target.sourceKey),
              );
            }
            return _SliverSearchResult(
              key: ValueKey(target.sourceKey),
              source: source!,
              options: target.options,
              keyword: _keyword,
              collapsed: _collapsed.contains(target.sourceKey),
              onToggle: () => _toggleSource(target.sourceKey),
              listMode:
                  GlobalPreferenceStore(
                    appdata.settings,
                  ).read(DiscoveryPreferences.searchDisplayMode) ==
                  'list',
            );
          }, childCount: _targets.length),
        ),
      ],
    );
  }
}

class _SliverSearchResult extends StatefulWidget {
  const _SliverSearchResult({
    required this.source,
    required this.options,
    required this.keyword,
    required this.collapsed,
    required this.onToggle,
    required this.listMode,
    super.key,
  });

  final ComicSource source;
  final List<String> options;

  final String keyword;
  final bool collapsed;
  final VoidCallback onToggle;
  final bool listMode;

  @override
  State<_SliverSearchResult> createState() => _SliverSearchResultState();
}

class _SliverSearchResultState extends State<_SliverSearchResult>
    with AutomaticKeepAliveClientMixin {
  bool isLoading = true;

  static const _kComicHeight = 162.0;

  double get _comicWidth => _kComicHeight * 0.7;

  static const _kLeftPadding = 16.0;

  List<Comic>? comics;
  final selections = <Comic, bool>{};

  String? error;

  void load() async {
    try {
      final data = widget.source.searchPageData!;
      final res = data.loadPage != null
          ? await data.loadPage!(widget.keyword, 1, widget.options)
          : await data.loadNext!(widget.keyword, null, widget.options);
      if (!mounted) return;
      setState(() {
        if (res.error) {
          error = res.errorMessage ?? 'Unknown error'.tl;
        } else {
          comics = res.data;
        }
        isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        error = 'Unknown error'.tl;
        isLoading = false;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    load();
  }

  String get _statusSummary {
    if (isLoading) return 'Loading'.tl;
    if (error != null) return error!;
    if (comics == null || comics!.isEmpty) {
      return 'No search results found'.tl;
    }
    return comics!.length.toString();
  }

  Widget buildPlaceHolder() {
    return Container(
      height: _kComicHeight,
      width: _comicWidth,
      margin: const EdgeInsets.only(left: _kLeftPadding),
      decoration: appSurface(
        color: context.colorScheme.surfaceContainerLow,
        radius: 8,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (error != null && error!.startsWith("CloudflareException")) {
      error = "Cloudflare verification required".tl;
    }
    super.build(context);
    return Column(
      children: [
        _SourceSectionHeader(
          title: widget.source.name,
          collapsed: widget.collapsed,
          onToggle: widget.onToggle,
          summary: _statusSummary,
          onOpen: () {
            context.to(
              () => SearchResultPage(
                text: widget.keyword,
                sourceKey: widget.source.key,
                options: widget.options,
              ),
            );
          },
        ),
        if (!widget.collapsed)
          if (isLoading)
            SizedBox(
              height: _kComicHeight,
              width: double.infinity,
              child: Shimmer(
                child: LayoutBuilder(
                  builder: (context, constrains) {
                    var itemWidth = _comicWidth + _kLeftPadding;
                    var items = (constrains.maxWidth / itemWidth).ceil();
                    return Stack(
                      children: [
                        Positioned(
                          left: 0,
                          top: 0,
                          bottom: 0,
                          child: Row(
                            children: List.generate(
                              items,
                              (index) => buildPlaceHolder(),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            )
          else if (error != null || comics == null || comics!.isEmpty)
            SizedBox(
              height: _kComicHeight,
              child: Column(
                children: [
                  Row(
                    children: [
                      const Icon(Icons.error_outline),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          error ?? "No search results found".tl,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const Spacer(),
                ],
              ).paddingHorizontal(16),
            )
          else
            CustomScrollView(
              shrinkWrap: true,
              primary: false,
              physics: const NeverScrollableScrollPhysics(),
              slivers: [
                SliverGridComics(
                  comics: comics!,
                  selections: selections,
                  displayMode: widget.listMode
                      ? ComicTileDisplayMode.detailed
                      : ComicTileDisplayMode.gallery,
                ),
              ],
            ),
      ],
    ).paddingBottom(16);
  }

  @override
  bool get wantKeepAlive => true;
}

class _UnavailableSearchResult extends StatelessWidget {
  const _UnavailableSearchResult({
    required this.sourceKey,
    required this.collapsed,
    required this.onToggle,
    super.key,
  });

  final String sourceKey;
  final bool collapsed;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final message = 'Search source unavailable: @source'.tlParams({
      'source': sourceKey,
    });
    return Column(
      children: [
        _SourceSectionHeader(
          title: sourceKey,
          collapsed: collapsed,
          onToggle: onToggle,
          summary: message,
        ),
        if (!collapsed)
          Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Text(message),
          ),
      ],
    ).paddingBottom(16);
  }
}

class _SourceSectionHeader extends StatelessWidget {
  const _SourceSectionHeader({
    required this.title,
    required this.collapsed,
    required this.onToggle,
    this.onOpen,
    this.summary,
  });

  final String title;
  final bool collapsed;
  final VoidCallback onToggle;
  final VoidCallback? onOpen;
  final String? summary;

  @override
  Widget build(BuildContext context) {
    final titleTile = ListTile(
      mouseCursor: onOpen == null ? null : SystemMouseCursors.click,
      title: Row(
        children: [
          Expanded(
            child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          if (collapsed && summary != null)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
                child: Text(
                  summary!,
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppFontSize.bodySmall,
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
    return FocusTraversalGroup(
      child: Row(
        children: [
          Expanded(
            child: onOpen == null
                ? titleTile
                : ClickInkWell(onTap: onOpen, child: titleTile),
          ),
          Semantics(
            container: true,
            label: collapsed ? 'Expand'.tl : 'Collapse'.tl,
            button: true,
            expanded: !collapsed,
            onTap: onToggle,
            child: ExcludeSemantics(
              child: IconButton(
                tooltip: collapsed ? 'Expand'.tl : 'Collapse'.tl,
                onPressed: onToggle,
                icon: Icon(
                  collapsed ? Icons.chevron_right : Icons.expand_more,
                  size: AppSizes.shellIconSize,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
