import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'dart:math';
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/floating_nav_scope.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:venera_next/components/appbar.dart';
import 'package:venera_next/components/settings_save_state.dart';
import 'package:venera_next/components/sidebar_resize_handle.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/global_preference_store.dart';
import 'package:venera_next/foundation/log.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/widget_utils.dart';
import 'package:venera_next/features/favorites/favorites_constants.dart';
import 'package:venera_next/features/favorites/favorites_header_controls.dart';
import 'package:venera_next/features/favorites/local_favorites_page.dart';
import 'package:venera_next/features/favorites/local_favorite_series_page.dart';
import 'package:venera_next/features/favorites/network_favorites_page.dart';
import 'package:venera_next/features/favorites/side_bar.dart';
import 'package:venera_next/features/favorites/sidebar_sections.dart';

const _kLeftBarMinWidth = 160.0;

const _kLeftBarMaxWidth = 420.0;

class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends SettingsSaveState<FavoritesPage>
    with
        WorkspaceViewState<FavoritesPage>,
        WorkspaceRefreshAction<FavoritesPage> {
  @override
  String get workspaceViewKey => 'favorites';
  @override
  Map<String, dynamic> captureWorkspaceView() => {
    'folder': folder,
    'seriesId': seriesId,
    'network': isNetwork,
    'sidebarCollapsed': leftBarCollapsed,
    'sidebarWidth': _leftBarWidth,
  };
  @override
  void restoreWorkspaceView(Map<String, dynamic> saved) {
    if (saved.isEmpty) return;
    final name = saved['folder'];
    final network = saved['network'] == true;
    folder =
        name is String &&
            (network || FavoritesScope.read(context).existsFolder(name))
        ? name
        : null;
    isNetwork = network;
    final series = saved['seriesId'];
    seriesId =
        series is String &&
            FavoritesScope.read(context).seriesById(series) != null
        ? series
        : null;
    if (saved['sidebarCollapsed'] is bool) {
      leftBarCollapsed = saved['sidebarCollapsed'] as bool;
    }
    final width = saved['sidebarWidth'];
    if (width is num && width.isFinite) {
      _leftBarWidth = width.toDouble().clamp(
        _kLeftBarMinWidth,
        _kLeftBarMaxWidth,
      );
    }
  }

  Route<void>? _folderSelector;
  late final FavoriteSidebarSections _sections;
  final _sectionFeedback = ValueNotifier<int>(0);
  bool _sideTabBar = false;
  bool _sideSelectorOpen = false;

  bool _readSideTabBar() =>
      GlobalPreferenceStore(
        appdata.settings,
      ).read(WorkspacePreferences.tabBarPosition) ==
      WorkspacePreferences.tabBarPositionSide;

  void _onSettingsChanged() {
    if (!mounted) return;
    final next = _readSideTabBar();
    if (next == _sideTabBar) return;
    setState(() {
      _sideTabBar = next;
      _sideSelectorOpen = next;
    });
  }

  void _openSideSelector() {
    if (_sideSelectorOpen) return;
    setState(() => _sideSelectorOpen = true);
  }

  void _closeSideSelector() {
    if (!_sideSelectorOpen) return;
    setState(() => _sideSelectorOpen = false);
  }

  /// Narrow layouts only: the side tab bar keeps its in-page overlay while the
  /// top tab bar pushes the modal selector. Wide layouts keep the folder bar
  /// inside the page instead (`design-spec.md` §7.5).
  void _openFolderSelector() =>
      _sideTabBar ? _openSideSelector() : showFolderSelector();

  @override
  Future<void> retrySettingsSave() async {
    final retried = super.retrySettingsSave();
    if (mounted) _sectionFeedback.value++;
    await retried;
    if (mounted) _sectionFeedback.value++;
  }

  void _setSection(FavoriteSidebarSection section, bool expanded) {
    if (!acceptsSettingsChanges || _sections.expanded(section) == expanded) {
      return;
    }
    _sections.setExpanded(section, expanded);
    final snapshot = Map<String, bool>.of(_sections.value);
    final saved = saveSetting(
      FavoriteSidebarSections.storageKey,
      () => appdata.updateImplicit(
        (draft) => FavoriteSidebarSections.merge(draft, snapshot),
      ),
      showSavedFeedback: false,
    );
    _sectionFeedback.value++;
    unawaited(
      saved.whenComplete(() {
        if (mounted) _sectionFeedback.value++;
      }),
    );
  }

  String? folder;
  String? seriesId;

  bool isNetwork = false;

  FolderList? folderList;

  late double _leftBarWidth;

  bool leftBarCollapsed = false;

  bool _resizingLeftBar = false;

  DesktopChromeController? _chrome;
  late final VoidCallback _toggleLeftCallback = _toggleFolderBar;

  void setFolder(bool isNetwork, String? folder) {
    if (!acceptsSettingsChanges) return;
    setState(() {
      this.isNetwork = isNetwork;
      this.folder = folder;
      seriesId = null;
    });
    folderList?.update();
    saveSetting(
      'favoriteFolder',
      () => appdata.updateImplicit((draft) {
        draft['favoriteFolder'] = {'name': folder, 'isNetwork': isNetwork};
      }),
    );
  }

  void setSeries(String? id) {
    if (!acceptsSettingsChanges) return;
    setState(() {
      seriesId = id;
      folder = null;
      isNetwork = false;
    });
    saveSetting(
      'favoriteSeries',
      () => appdata.updateImplicit((draft) => draft['favoriteSeries'] = id),
    );
  }

  @override
  void initState() {
    _sideTabBar = _readSideTabBar();
    _sideSelectorOpen = _sideTabBar;
    appdata.settings.addListener(_onSettingsChanged);
    _sections = FavoriteSidebarSections(
      appdata.implicitData[FavoriteSidebarSections.storageKey],
    );
    var data = appdata.implicitData['favoriteFolder'];
    if (data != null) {
      folder = data['name'];
      isNetwork = data['isNetwork'] ?? false;
    }
    if (folder != null &&
        !isNetwork &&
        !FavoritesScope.read(context).existsFolder(folder!)) {
      folder = null;
    }
    final storedSeries = appdata.implicitData['favoriteSeries'];
    if (storedSeries is String &&
        FavoritesScope.read(context).seriesById(storedSeries) != null) {
      seriesId = storedSeries;
    }
    final preferences = GlobalPreferenceStore(appdata.settings);
    _leftBarWidth = preferences
        .read(LayoutPreferences.favoritesSidebarWidth)
        .toDouble();
    leftBarCollapsed = preferences.read(
      LayoutPreferences.favoritesSidebarCollapsed,
    );
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    bindWorkspaceView();
    _chrome = DesktopChromeScope.maybeRead(context);
    // build schedules the complete chrome sync after dependency/layout changes.
    publishWorkspaceRefresh(refreshCurrentPage);
  }

  /// Bumped by the shell's refresh control: the visible body is built anew, so
  /// local favorites query their folder again and network favorites request
  /// theirs again. The selected folder/series, the sidebar layout and the
  /// workspace record stay as they are.
  int _bodyGeneration = 0;

  /// The shell's refresh control for the favorites page.
  Future<void> refreshCurrentPage() async {
    if (!mounted) return;
    folderList?.update();
    setState(() => _bodyGeneration++);
  }

  void _syncChrome() {
    final chrome = _chrome;
    if (chrome == null) return;
    // favoritesActive is owned by MainPage: it depends on the selected tab and
    // the inner navigator's route stack, not on this page's mount lifecycle.
    chrome.setLeftSidebar(
      available: context.width > favoritesTwoPanelChangeWidth,
      expanded: !leftBarCollapsed,
      toggle: _toggleLeftCallback,
    );
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncChrome();
    });
    // `design-spec.md` §7.5: wide layouts keep the folder bar as a
    // page-internal panel in both tab-bar positions; only narrow windows fall
    // back to the overlay selector.
    final twoPanel = context.width > favoritesTwoPanelChangeWidth;
    // The narrow sidebar form slides the page tree out and opens the overlay
    // selector instead, so it is the only layout that drops the tree.
    final keepTree = twoPanel || !_sideTabBar;
    final sideSelectorWidth = !twoPanel && _sideTabBar && _sideSelectorOpen
        ? min(300.0, context.width - 16)
        : 0.0;
    final leftBarOffset = !twoPanel
        ? -_leftBarWidth
        : (leftBarCollapsed ? -_leftBarWidth : 0.0);
    final bodyLeft = sideSelectorWidth > 0
        ? sideSelectorWidth
        : (twoPanel && !leftBarCollapsed ? _leftBarWidth : 0.0);
    final body = protectSettings(
      Column(
        children: [
          Expanded(
            child: IconTheme(
              data: IconThemeData(
                color: Theme.of(context).colorScheme.secondary,
              ),
              child: Stack(
                children: [
                  if (keepTree)
                    AnimatedPositioned(
                      key: const ValueKey('favorites-sidebar-tree'),
                      left: leftBarOffset,
                      top: 0,
                      bottom: 0,
                      duration: _resizingLeftBar
                          ? Duration.zero
                          : const Duration(milliseconds: 200),
                      child: FavoritesFolderSidebar(
                        sections: _sections,
                        onSectionChanged: _setSection,
                        selectedFolder: folder,
                        selectedSeries: seriesId,
                        isNetworkSelected: isNetwork,
                        onFolderSelected: setFolder,
                        onSeriesSelected: setSeries,
                        onFolderListReady: (list) {
                          folderList = list;
                        },
                      ).fixWidth(_leftBarWidth),
                    ),
                  Positioned(
                    key: const ValueKey('favorites-body'),
                    top: 0,
                    left: bodyLeft,
                    right: 0,
                    bottom: 0,
                    // The content starts after the expanded folder bar or the
                    // narrow overlay selector, so its own header lies past the
                    // folded floating capsule and yields nothing; folding the
                    // bar back to the leading edge restores the full yield
                    // (`design-spec.md` §4).
                    child: FloatingNavHorizontalOffset(
                      offset: bodyLeft,
                      child: KeyedSubtree(
                        key: ValueKey('favorites-body-$_bodyGeneration'),
                        child: buildBody(),
                      ),
                    ),
                  ),
                  if (twoPanel)
                    Positioned(
                      key: const ValueKey('favorites-sidebar-resize'),
                      left: leftBarCollapsed
                          ? 0
                          : _leftBarWidth - SidebarResizeHandle.width / 2,
                      top: 0,
                      bottom: 0,
                      width: SidebarResizeHandle.width,
                      child: SidebarResizeHandle(
                        expanded: !leftBarCollapsed,
                        onDrag: _resizeLeftBar,
                        onDragEnd: _finishLeftBarResize,
                      ),
                    ),
                  if (!twoPanel && _sideTabBar && _sideSelectorOpen)
                    Positioned(
                      key: const ValueKey('favorites-side-selector'),
                      left: 0,
                      top: 0,
                      bottom: 0,
                      width: sideSelectorWidth,
                      child: Material(
                        child: AnimatedBuilder(
                          animation: _sectionFeedback,
                          builder: (context, _) => withSettingsSaveFeedback(
                            FavoritesFolderSidebar(
                              withAppbar: true,
                              sections: _sections,
                              onSectionChanged: _setSection,
                              selectedFolder: folder,
                              selectedSeries: seriesId,
                              isNetworkSelected: isNetwork,
                              onFolderSelected: setFolder,
                              onSeriesSelected: setSeries,
                              onFolderListReady: (list) {
                                folderList = list;
                              },
                              onSelected: _closeSideSelector,
                              onClose: _closeSideSelector,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
    return withSettingsSaveFeedback(body);
  }

  /// Shell menus and shortcuts reach the folder bar through
  /// [DesktopChromeController.toggleLeftSidebar]: wide layouts fold the
  /// page-internal bar, narrow windows open the overlay selector instead.
  void _toggleFolderBar() {
    if (context.width > favoritesTwoPanelChangeWidth) {
      _toggleLeftBar();
    } else {
      _openFolderSelector();
    }
  }

  void _toggleLeftBar() {
    setState(() => leftBarCollapsed = !leftBarCollapsed);
    _persistLeftBar();
  }

  void _resizeLeftBar(double delta) {
    setState(() {
      _resizingLeftBar = true;
      if (leftBarCollapsed) {
        if (delta <= 0) return;
        leftBarCollapsed = false;
        _leftBarWidth = _kLeftBarMinWidth;
        return;
      }
      final next = _leftBarWidth + delta;
      if (next < _kLeftBarMinWidth) {
        leftBarCollapsed = true;
        _leftBarWidth = _kLeftBarMinWidth;
        return;
      }
      _leftBarWidth = next.clamp(_kLeftBarMinWidth, _kLeftBarMaxWidth);
    });
  }

  void _finishLeftBarResize() {
    if (_resizingLeftBar) {
      setState(() => _resizingLeftBar = false);
    }
    _persistLeftBar();
  }

  void _persistLeftBar() {
    final width = _leftBarWidth;
    final collapsed = leftBarCollapsed;
    unawaited(
      appdata
          .updateSettings((draft) {
            final store = GlobalPreferenceStore(draft);
            store.write(LayoutPreferences.favoritesSidebarWidth, width);
            store.write(LayoutPreferences.favoritesSidebarCollapsed, collapsed);
          })
          .then<void>(
            (_) {},
            onError: (Object error, StackTrace stack) {
              Log.error('Favorites sidebar settings', error, stack);
            },
          ),
    );
  }

  void showFolderSelector() {
    if (!acceptsSettingsChanges || _folderSelector != null) return;
    final origin = ModalRoute.of(context);
    final navigator = Navigator.of(context, rootNavigator: true);
    final route = PageRouteBuilder<void>(
      barrierDismissible: true,
      fullscreenDialog: true,
      opaque: false,
      barrierColor: context.colorScheme.scrim.toOpacity(0.36),
      pageBuilder: (context, animation, secondary) {
        return Align(
          alignment: Alignment.centerLeft,
          child: Material(
            child: SizedBox(
              width: min(300, context.width - 16),
              child: AnimatedBuilder(
                animation: _sectionFeedback,
                builder: (context, _) => withSettingsSaveFeedback(
                  FavoritesFolderSidebar(
                    withAppbar: true,
                    sections: _sections,
                    onSectionChanged: _setSection,
                    selectedFolder: folder,
                    selectedSeries: seriesId,
                    isNetworkSelected: isNetwork,
                    onFolderSelected: (network, name) {
                      if (mounted &&
                          identical(ModalRoute.of(this.context), origin)) {
                        setFolder(network, name);
                      }
                    },
                    onSeriesSelected: setSeries,
                    onFolderListReady: (list) {
                      folderList = list;
                    },
                    onSelected: () {
                      if (context.mounted &&
                          ModalRoute.of(context)?.isCurrent == true) {
                        Navigator.of(context).maybePop();
                      }
                    },
                  ),
                ),
              ),
            ),
          ),
        );
      },
      transitionsBuilder: (context, animation, secondary, child) {
        var offset = Tween<Offset>(
          begin: const Offset(-1, 0),
          end: const Offset(0, 0),
        );
        return SlideTransition(
          position: offset.animate(
            CurvedAnimation(parent: animation, curve: Curves.fastOutSlowIn),
          ),
          child: child,
        );
      },
    );
    _folderSelector = route;
    navigator.push(route).whenComplete(() {
      if (identical(_folderSelector, route)) _folderSelector = null;
    });
  }

  @override
  void dispose() {
    appdata.settings.removeListener(_onSettingsChanged);
    // MainPage watches the tab and route stack; only the page-owned sidebar
    // registration is cleared here.
    _chrome?.setLeftSidebar(available: false, expanded: true);
    final route = _folderSelector;
    _folderSelector = null;
    scheduleMicrotask(() {
      final navigator = route?.navigator;
      if (navigator?.mounted == true && route!.isActive) {
        navigator!.removeRoute(route);
      }
    });
    _sections.dispose();
    _sectionFeedback.dispose();
    super.dispose();
  }

  Widget buildBody() {
    if (seriesId != null) {
      return LocalFavoriteSeriesPage(
        seriesId: seriesId!,
        key: PageStorageKey('series_$seriesId'),
        showFolders: showFolderSelector,
      );
    }
    if (folder == null) {
      return CustomScrollView(
        slivers: [
          SliverAppbar(
            leading: FavoritesFolderBarSwitch(
              key: const ValueKey('favorites-folder-bar-switch'),
              expanded: !leftBarCollapsed,
              onToggle: _toggleLeftBar,
              onOpenSelector: _openFolderSelector,
            ),
            title: GestureDetector(
              onTap: context.width <= favoritesTwoPanelChangeWidth
                  ? _openFolderSelector
                  : null,
              child: Text("Unselected".tl),
            ),
            actions: [
              // Without a folder there is no view/filter panel to toggle.
              const FavoritesViewFilterSwitch(
                key: ValueKey('favorites-view-filter-switch'),
                wide: false,
                active: false,
                panelOpen: false,
                tooltip: 'No sidebar on this page',
                onPressed: null,
              ),
            ],
          ),
        ],
      );
    }
    if (!isNetwork) {
      return LocalFavoritesPage(
        folder: folder!,
        key: PageStorageKey("local_$folder"),
        showFolders: _openFolderSelector,
        folderBarExpanded: !leftBarCollapsed,
        toggleFolderBar: _toggleLeftBar,
        onFolderSelected: setFolder,
        updateFolderList: () {
          folderList?.updateFolders();
        },
      );
    } else {
      var favoriteData = getFavoriteDataOrNull(folder!);
      if (favoriteData == null) {
        folder = null;
        return buildBody();
      } else {
        return NetworkFavoritePage(
          favoriteData,
          key: PageStorageKey("network_$folder"),
          showFolders: _openFolderSelector,
        );
      }
    }
  }
}
