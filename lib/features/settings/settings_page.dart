import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:venera_next/components/gesture.dart';
import 'package:venera_next/components/floating_nav_scope.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:venera_next/design_system/breakpoints.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/widget_utils.dart';
import 'package:venera_next/features/settings/about.dart';
import 'package:venera_next/features/settings/appearance.dart';
import 'package:venera_next/features/settings/local_favorites.dart';
import 'package:venera_next/features/settings/network.dart';
import 'package:venera_next/features/settings/explore_settings.dart';
import 'package:venera_next/features/settings/app.dart';
import 'package:venera_next/features/settings/reader.dart';
import 'package:venera_next/features/settings/settings_catalog.dart';
import 'package:venera_next/features/settings/settings_jump.dart';
import 'package:venera_next/features/settings/settings_panel.dart';
import 'keyboard_shortcuts.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({this.initialPage = -1, super.key});

  final int initialPage;

  /// Opens a third-level or deeper settings screen in the shared floating
  /// panel instead of entering page navigation. The panel owns the title bar
  /// and the close action; the page it hosts drops its own chrome.
  /// See `design-spec.md` §4, §7.2.
  static Future<void> openEditor(
    BuildContext context, {
    required String title,
    required Widget Function() builder,
  }) => showSettingsPanel<void>(context, title: title, builder: builder);

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  int currentPage = -1;

  final _searchController = TextEditingController();

  final _searchFocus = FocusNode();

  /// One jump controller per category page: a request only ever reaches the
  /// page it names, so the page that is animating away keeps its own and
  /// cannot consume the reveal meant for the page coming in.
  final _jumps = <int, SettingsJumpController>{};

  String _query = '';

  List<SettingsSearchHit> _hits = const [];

  ColorScheme get colors => Theme.of(context).colorScheme;

  bool get enableTwoViews => !Breakpoints.isCompact(context);

  /// Categories are ordered by the task the user came for, not by where the
  /// setting happens to live. The list lives with the settings index it
  /// orders, so a result and its category cannot drift apart.
  /// `design-spec.md` §7.2.
  final categories = settingsCategoryTitles;

  final icons = <IconData>[
    Icons.book,
    Icons.dashboard,
    Icons.search,
    Icons.collections_bookmark_rounded,
    Icons.public,
    Icons.apps,
    Icons.keyboard,
    Icons.info,
  ];

  @override
  void initState() {
    // Category indexes changed when statistics/debug left the main list; drop
    // any stale initial index rather than opening a removed page.
    currentPage =
        widget.initialPage >= -1 && widget.initialPage < categories.length
        ? widget.initialPage
        : -1;
    super.initState();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocus.dispose();
    for (final jump in _jumps.values) {
      jump.dispose();
    }
    super.dispose();
  }

  SettingsJumpController _jumpFor(int page) =>
      _jumps.putIfAbsent(page, SettingsJumpController.new);

  @override
  Widget build(BuildContext context) {
    return Material(
      child: Focus(
        // Compact opens this page as its own route, so the page owns focus
        // and Ctrl+K works right away. In two-pane mode the shell owns focus;
        // any tap in the sidebar puts focus here first.
        autofocus: !enableTwoViews,
        onKeyEvent: _handleKey,
        child: buildBody(),
      ),
    );
  }

  KeyEventResult _handleKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.keyK) {
      return KeyEventResult.ignored;
    }
    final keyboard = HardwareKeyboard.instance;
    if (!keyboard.isControlPressed && !keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    _searchFocus.requestFocus();
    return KeyEventResult.handled;
  }

  /// In desktop two-pane mode always land on a category instead of a blank pane.
  int get _effectivePage =>
      enableTwoViews && currentPage == -1 ? 0 : currentPage;

  Widget buildBody() {
    if (enableTwoViews) {
      return Row(
        children: [
          SizedBox(
            width: AppSizes.settingsSidebarWidth,
            height: double.infinity,
            child: buildLeft(_effectivePage),
          ),
          Container(
            height: double.infinity,
            decoration: BoxDecoration(
              border: Border(
                left: BorderSide(
                  color: context.colorScheme.contentBorder,
                  width: AppSizes.hairline,
                ),
              ),
            ),
          ),
          Expanded(
            // The content pane starts after the category column and its 1px
            // divider, so its own headers lie past the folded floating
            // capsule's trailing edge and yield nothing on their leading side
            // (`design-spec.md` §4). The category column keeps its own yield.
            child: FloatingNavHorizontalOffset(
              offset: AppSizes.settingsSidebarWidth + AppSizes.hairline,
              child: AnimatedSwitcher(
                duration: AppMotion.normal,
                transitionBuilder: (child, animation) {
                  return LayoutBuilder(
                    builder: (context, constrains) {
                      return AnimatedBuilder(
                        animation: animation,
                        builder: (context, _) {
                          var width = constrains.maxWidth;
                          var value = animation.isForwardOrCompleted
                              ? 1 - animation.value
                              : 1;
                          var left = width * value;
                          return Stack(
                            children: [
                              Positioned(
                                top: 0,
                                bottom: 0,
                                left: left,
                                width: width,
                                child: child,
                              ),
                            ],
                          );
                        },
                      );
                    },
                  );
                },
                child: buildRight(_effectivePage),
              ),
            ),
          ),
        ],
      );
    } else {
      return buildLeft(_effectivePage);
    }
  }

  Widget buildLeft(int selectedPage) {
    return Material(
      child: Column(
        children: [
          SizedBox(height: MediaQuery.of(context).padding.top),
          SizedBox(
            height: AppSizes.settingsHeaderHeight,
            // The category column is a nested panel, not a page header; it
            // still shares the folded floating capsule's row, so while the
            // capsule is on screen the header gives its width on the leading
            // side and the title ellipsizes instead of sliding under the
            // capsule (`design-spec.md` §4, §7.2).
            child: Padding(
              padding: EdgeInsetsDirectional.only(
                start: FloatingNavScope.headerLeadingInsetOf(context),
              ),
              child: Row(
                children: [
                  const SizedBox(width: AppSpacing.sm),
                  // Two-pane settings never navigate back from the category
                  // column, and the desktop workspace shell already renders
                  // back/forward for its pages. Only the compact single column
                  // without that shell keeps its own back button.
                  // See `design-spec.md` §7.1, §7.2.
                  if (!enableTwoViews && !shellProvidesPageBack(context))
                    Tooltip(
                      message: "Back".tl,
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back),
                        onPressed: context.pop,
                      ),
                    ),
                  const SizedBox(width: AppSpacing.xl),
                  Expanded(
                    child: Text(
                      "Settings".tl,
                      style: ts.s20,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: _searchField(),
          ),
          const SizedBox(height: AppSpacing.xs),
          Expanded(
            child: _query.isEmpty
                ? buildCategories(selectedPage)
                : _searchResults(),
          ),
        ],
      ),
    );
  }

  /// The settings search field. See `design-spec.md` §7.2: it sits on top of
  /// the settings column and indexes titles, aliases and option values from
  /// the one shared description list in `settings_catalog.dart`.
  Widget _searchField() {
    final colors = context.colorScheme;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(AppRadius.md),
      borderSide: BorderSide(
        color: colors.contentBorder,
        width: AppSizes.hairline,
      ),
    );
    return Focus(
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          _clearSearch(unfocus: true);
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocus,
        onChanged: _onQueryChanged,
        style: ts.s14,
        cursorColor: colors.accent,
        decoration: InputDecoration(
          hintText: 'Search settings'.tl,
          hintStyle: ts.s14.withColor(colors.onSurfaceVariant),
          prefixIcon: const Icon(Icons.search, size: AppSizes.shellIconSize),
          prefixIconConstraints: const BoxConstraints(
            minWidth: AppSpacing.xl + AppSpacing.sm,
            minHeight: AppSpacing.xl + AppSpacing.sm,
          ),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  icon: const Icon(Icons.close, size: AppSizes.shellIconSize),
                  tooltip: 'Clear'.tl,
                  onPressed: _clearSearch,
                ),
          isDense: true,
          filled: true,
          fillColor: colors.contentSurfaceRaised,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.sm,
          ),
          border: border,
          enabledBorder: border,
          focusedBorder: border.copyWith(
            borderSide: BorderSide(
              color: colors.accent,
              width: AppSizes.hairline,
            ),
          ),
        ),
      ),
    );
  }

  void _onQueryChanged(String value) {
    setState(() {
      _query = value.trim();
      _hits = searchSettings(_query);
    });
  }

  void _clearSearch({bool unfocus = false}) {
    _searchController.clear();
    _onQueryChanged('');
    if (unfocus) _searchFocus.unfocus();
  }

  /// Search results replace the category list while a query is active: the
  /// row title, then the category it belongs to as the secondary line.
  Widget _searchResults() {
    if (_hits.isEmpty) {
      return Center(
        child: Text(
          'No settings found'.tl,
          style: ts.s14.withColor(colors.onSurfaceVariant),
        ),
      );
    }
    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: _hits.length,
      itemBuilder: (context, index) => _searchResult(_hits[index]),
    );
  }

  Widget _searchResult(SettingsSearchHit hit) {
    final entry = hit.entry;
    final category = settingsCategoryTitles[entry.page].tl;
    return ClickInkWell(
      onTap: () => _openHit(hit),
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minHeight: AppSizes.settingsCategoryHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                entry.titleKey.tl,
                style: ts.s14,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              Text(
                category,
                style: ts.s12.withColor(colors.onSurfaceVariant),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Opens the row a result points at. The query stays in the field so a wide
  /// window can keep walking the other results of the same search.
  void _openHit(SettingsSearchHit hit) {
    final entry = hit.entry;
    final title = entry.titleKey.tl;
    if (enableTwoViews) {
      final jump = _jumpFor(entry.page);
      setState(() => currentPage = entry.page);
      jump.request(title);
      return;
    }
    context.to(
      () => _SettingsDetailPage(pageIndex: entry.page, jumpTitle: title),
    );
  }

  Widget buildCategories(int selectedPage) {
    Widget buildItem(String name, int id) {
      final bool selected = id == selectedPage;
      final shape = appSuperellipse(radius: AppRadius.md);
      final reduceMotion = MediaQuery.disableAnimationsOf(context);

      // Inset rounded block (`design-spec.md` §1, §7.2): no full-width fill
      // and no leading selection bar.
      Widget content = SizedBox(
        key: ValueKey('settings-category-$id'),
        height: AppSizes.settingsCategoryHeight,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
          child: Row(
            children: [
              Icon(icons[id], size: AppSizes.navIconSize),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Text(
                  name,
                  style: ts.s16,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (selected && !enableTwoViews) const Icon(Icons.arrow_right),
            ],
          ),
        ),
      );

      return Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.xs,
        ),
        child: Material(
          color: selected
              ? colors.accentContainer.toOpacity(AppOpacity.selectedContainer)
              : Colors.transparent,
          animateColor: true,
          animationDuration: reduceMotion ? Duration.zero : AppMotion.fast,
          shape: shape,
          clipBehavior: Clip.antiAlias,
          child: ClickInkWell(
            customBorder: shape,
            hoverColor: colors.onSurface.withValues(alpha: AppOpacity.hover),
            focusColor: colors.accent.withValues(alpha: AppOpacity.hover),
            onTap: () {
              if (enableTwoViews) {
                // A plain category tap opens its page at the top; a search
                // result is what asks for a row to be revealed.
                _jumpFor(id).discardPending();
                setState(() => currentPage = id);
              } else {
                context.to(() => _SettingsDetailPage(pageIndex: id));
              }
            },
            child: content,
          ),
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.zero,
      itemCount: categories.length,
      itemBuilder: (context, index) => buildItem(categories[index].tl, index),
    );
  }

  Widget buildRight(int page) {
    if (page == -1) {
      return const SizedBox();
    }
    // The scope rides with the page key so the open animation still swaps the
    // whole pane, and a search result reveals a row in the page it switched to.
    return SettingsJumpScope(
      key: ValueKey(page),
      controller: _jumpFor(page),
      child: Navigator(
        key: ValueKey(page),
        onGenerateRoute: (settings) {
          return PageRouteBuilder(
            pageBuilder: (context, animation, secondaryAnimation) {
              return _buildSettingsContent(page);
            },
            transitionDuration: Duration.zero,
          );
        },
      ),
    );
  }

  Widget _buildSettingsContent(int pageIndex) {
    // Each page owns its scroll view so the viewport (and its scrollbar) spans
    // the whole right pane; the page caps and centers its own content instead
    // of this wrapper capping the viewport. See `design-spec.md` §7.2.
    return switch (pageIndex) {
      0 => const ReaderSettings(),
      1 => const AppearanceSettings(),
      2 => const ExploreSettings(),
      3 => const LocalFavoritesSettings(),
      4 => const NetworkSettings(),
      5 => const AppSettings(),
      6 => const KeyboardShortcutsSettings(),
      7 => const AboutSettings(),
      _ => throw UnimplementedError(),
    };
  }
}

/// The compact single-column detail page: one category page under its own
/// jump controller, so arriving from a search result still reveals the row.
class _SettingsDetailPage extends StatefulWidget {
  const _SettingsDetailPage({required this.pageIndex, this.jumpTitle});

  final int pageIndex;

  /// Title of the row to reveal once the page is built; `null` for a plain
  /// category tap.
  final String? jumpTitle;

  @override
  State<_SettingsDetailPage> createState() => _SettingsDetailPageState();
}

class _SettingsDetailPageState extends State<_SettingsDetailPage> {
  final _jump = SettingsJumpController();

  @override
  void initState() {
    super.initState();
    final title = widget.jumpTitle;
    if (title != null) _jump.request(title);
  }

  @override
  void dispose() {
    _jump.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      child: SettingsJumpScope(controller: _jump, child: _buildPage()),
    );
  }

  Widget _buildPage() {
    return switch (widget.pageIndex) {
      0 => const ReaderSettings(),
      1 => const AppearanceSettings(),
      2 => const ExploreSettings(),
      3 => const LocalFavoritesSettings(),
      4 => const NetworkSettings(),
      5 => const AppSettings(),
      6 => const KeyboardShortcutsSettings(),
      7 => const AboutSettings(),
      _ => throw UnimplementedError(),
    };
  }
}
