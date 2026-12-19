import 'dart:io';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/app_shell/global_shortcuts.dart';
import 'package:venera_next/app_shell/main_page.dart';
import 'package:venera_next/app_shell/workspace/desktop_workspace.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';
import 'package:venera_next/components/scroll.dart';
import 'package:venera_next/components/window_frame.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/features/favorites/favorite_order.dart';
import 'package:venera_next/features/favorites/favorites.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/favorites/local_favorites_page.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/comic_type.dart';
import 'package:venera_next/foundation/opencc.dart';
import 'package:venera_next/foundation/workspace_record.dart';
import 'package:venera_next/foundation/res.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/routing/app_navigation.dart';
import '../components/sidebar_presentation_test.dart' show settleSidebarWork;
import '../support/comic_card_actions.dart';
import '../support/comic_source_fixture.dart';

class _Source extends ComicSourceFixture {
  _Source({required super.key});
  final requests = <String>[];
  @override
  LoadComicFunc get loadComicInfo => (id) async {
    requests.add(id);
    return const Res.error('Background details must stay unrequested');
  };
}

typedef _Layout = ({
  String name,
  double width,
  String language,
  Brightness brightness,
  double textScale,
  bool reduceMotion,
});

const _layouts = <_Layout>[
  (
    name: 'compact',
    width: 600,
    language: 'zh-TW',
    brightness: Brightness.dark,
    textScale: 1.5,
    reduceMotion: true,
  ),
  (
    name: 'medium',
    width: 1000,
    language: 'zh-CN',
    brightness: Brightness.light,
    textScale: 1.5,
    reduceMotion: true,
  ),
  (
    name: 'wide',
    width: 1400,
    language: 'en-US',
    brightness: Brightness.light,
    textScale: 1,
    reduceMotion: false,
  ),
];

void main() {
  App.dataPath = App.cachePath = Directory.systemTemp.path;
  for (final layout in _layouts) {
    testWidgets(
      'author groups ${layout.name} keep the card drag to workspace tabs',
      (tester) async {
        final root = Directory.systemTemp.createTempSync('author-view-tabs-');
        final oldPath = App.dataPath, oldCache = App.cachePath;
        final oldSettings = Map<String, dynamic>.from(
          appdata.toJson()['settings'] as Map,
        );
        final oldImplicit = appdata.implicitData;
        final oldMain = appNavigation.mainNavigatorKey;
        App.dataPath = App.cachePath = root.path;
        appdata.implicitData = {
          'favoriteFolder': {'name': 'Handle', 'isNetwork': false},
        };
        appdata.settings['language'] = layout.language;
        appdata.settings['reduceMotion'] = layout.reduceMotion;
        appdata.settings['blockedWords'] = <String>[];
        appdata.settings['onClickFavorite'] = 'viewDetail';
        appdata.settings['favoritesFilterPanelOpen'] = false;
        appdata.settings['workspaceTabBarPosition'] = 'top';
        appdata.settings['favoritesDisplayMode'] = 'gallery';
        appdata.settings['workspaceStartup'] = 'restore';
        final favorites = LocalFavoritesManager.independent();
        final history = HistoryManager.create();
        final chrome = DesktopChromeController();
        final sources = [_Source(key: 'handle-a'), _Source(key: 'handle-b')];
        configureComicSourceRegistry(
          all: () => sources,
          find: (key) => sources.where((s) => s.key == key).firstOrNull,
          fromIntKey: (key) =>
              sources.where((s) => s.key.hashCode == key).firstOrNull,
          isEmpty: () => false,
        );
        configureComicWidgets(
          favoriteDisplayStateResolver: () => const ComicFavoriteDisplayState(
            isGallery: true,
            galleryColumns: 4,
          ),
        );
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          const MethodChannel('window_manager'),
          (_) async => false,
        );
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(layout.width, 900);
        addTearDown(() async {
          await tester.pumpWidget(const SizedBox());
          await settleSidebarWork(tester, () async {
            await appdata.writeImplicitData();
            await favorites.closeAndWait();
            history.close();
          });
          chrome.dispose();
          configureComicWidgets();
          configureComicSourceRegistry(
            all: () => [],
            find: (_) => null,
            fromIntKey: (_) => null,
            isEmpty: () => true,
          );
          oldSettings.forEach((k, v) => appdata.settings[k] = v);
          appdata.implicitData = oldImplicit;
          appNavigation.mainNavigatorKey = oldMain;
          App.dataPath = oldPath;
          App.cachePath = oldCache;
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            const MethodChannel('window_manager'),
            null,
          );
          root.deleteSync(recursive: true);
        });
        await tester.runAsync(() async {
          await OpenCC.init();
          await AppTranslation.init();
          await favorites.init();
          await history.init();
          await favorites.createFolder('Handle');
          for (final source in sources) {
            await favorites.addComic(
              'Handle',
              FavoriteItem(
                id: 'shared',
                name: 'Shared ${source.key}',
                coverPath: '',
                author: '',
                type: ComicType.fromKey(source.key),
                tags: const ['author:Alpha', 'author:Beta'],
              ),
            );
          }
          for (final author in ['Alpha', 'Beta']) {
            await favorites.addComic(
              'Handle',
              FavoriteItem(
                id: author,
                name: 'Tail $author',
                coverPath: '',
                author: author,
                type: ComicType.fromKey(sources.first.key),
                tags: const [],
              ),
            );
          }
          await favorites.setOrderScopeMode(
            const FavoriteOrderScope.folder('Handle'),
            'authorManual',
          );
          await favorites.debugWaitForHashedIdsRefresh();
        });
        await tester.pumpWidget(
          FavoritesScope(
            manager: favorites,
            child: HistoryScope(
              manager: history,
              child: MaterialApp(
                navigatorKey: appNavigation.rootNavigatorKey,
                theme: ThemeData(brightness: layout.brightness),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(layout.textScale),
                    disableAnimations: layout.reduceMotion,
                  ),
                  child: DesktopChromeScope(
                    controller: chrome,
                    child: GlobalShortcuts(
                      chrome: chrome,
                      child: WindowFrame(child!),
                    ),
                  ),
                ),
                home: const MainPage(),
              ),
            ),
          ),
        );
        Future<void> settle() async {
          for (var i = 0; i < 3; i++) {
            await tester.pump(const Duration(milliseconds: 400));
            await settleSidebarWork(tester, () => appdata.writeImplicitData());
            await settleSidebarWork(
              tester,
              () => tester
                  .state<DesktopWorkspaceState>(find.byType(DesktopWorkspace))
                  .waitForSettingsSave(),
            );
          }
          await tester.pumpAndSettle(
            const Duration(milliseconds: 100),
            EnginePhase.sendSemanticsUpdate,
            const Duration(seconds: 3),
          );
        }

        await settle();
        expect(tester.takeException(), isNull);
        Finder group(String author) => find.byKey(
          ValueKey<(String, String, String?)>((
            'author-shelf-grid',
            'Handle',
            author,
          )),
        );
        Finder card(String author, String source) => find.descendant(
          of: group(author),
          matching: find.byWidgetPredicate(
            (w) =>
                w is ComicTile &&
                w.comic.id == 'shared' &&
                w.comic.sourceKey == source,
          ),
        );
        final host = tester.state<DesktopWorkspaceState>(
          find.byType(DesktopWorkspace),
        );
        final active = host.record.activeId;
        final page = tester.state(find.byType(LocalFavoritesPage));
        final membership = favorites
            .getFolderComics('Handle')
            .map((c) => (c.id, c.sourceKey))
            .toList();
        final businessScroll = find
            .descendant(
              of: find.byType(SmoothCustomScrollView).first,
              matching: find.byType(Scrollable),
            )
            .first;

        // The removed header affordances are really absent.
        expect(
          find.byKey(
            const ValueKey<(String, String, String?)>((
              'author-selection-handle',
              'Handle',
              'Beta',
            )),
          ),
          findsNothing,
        );
        expect(
          find.byKey(
            const ValueKey<(String, String, String?)>((
              'author-shelf-arrow',
              'Handle',
              'Beta',
            )),
          ),
          findsNothing,
        );
        expect(find.byTooltip('Drag selected comics to tabs'), findsNothing);

        Future<void> dragCardToTabs(Finder source) async {
          await tester.scrollUntilVisible(
            source,
            -250,
            scrollable: businessScroll,
          );
          await settle();
          final controller = tester
              .widget<SmoothCustomScrollView>(
                find.byType(SmoothCustomScrollView).first,
              )
              .controller!;
          final offset = controller.offset;
          final gesture = await tester.startGesture(
            tester.getCenter(source),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump();
          await gesture.moveBy(const Offset(0, -30));
          await tester.pump();
          await gesture.moveTo(
            tester.getCenter(find.byType(WorkspaceTabStrip)),
          );
          await tester.pump();
          await gesture.up();
          await gesture.removePointer();
          await settle();
          expect(
            controller.offset,
            offset,
            reason: 'a workspace drop must not scroll the favorites page',
          );
        }

        List<(Object?, Object?)> comicTabs() => host.record.tabs
            .where((t) => t.current.kind == WorkspacePageKind.comic)
            .map(
              (t) =>
                  (t.current.arguments['id'], t.current.arguments['sourceKey']),
            )
            .toList();

        // A plain card drag opens exactly that card in a background tab.
        await dragCardToTabs(card('Alpha', sources.first.key));
        expect(host.record.tabs.length, 2);
        expect(comicTabs(), [('shared', sources.first.key)]);

        // A multi-selection drops every selected identity, never a reorder.
        await tester.scrollUntilVisible(
          card('Alpha', sources.first.key),
          -250,
          scrollable: businessScroll,
        );
        await settle();
        await toggleComicCheckbox(tester, card('Alpha', sources[0].key));
        await settle();
        await toggleComicCheckbox(tester, card('Alpha', sources[1].key));
        await settle();
        for (final author in ['Alpha', 'Beta']) {
          for (final source in sources) {
            expect(
              tester.widget<ComicTile>(card(author, source.key)).selected,
              isTrue,
              reason: 'the same identity is selected in every group',
            );
          }
        }
        final tabsBefore = comicTabs();
        await dragCardToTabs(card('Beta', sources[1].key));
        expect(host.record.tabs.length, 4);
        expect(
          comicTabs(),
          unorderedEquals([
            ...tabsBefore,
            ('shared', sources[0].key),
            ('shared', sources[1].key),
          ]),
        );
        expect(host.record.activeId, active);
        expect(tester.state(find.byType(LocalFavoritesPage)), same(page));

        // The drag never reorders a group or rewrites the folder.
        expect(favorites.authorShelfOrders('Handle'), isEmpty);
        expect(favorites.shelfState('Handle', 'Alpha').name, 'normal');
        expect(
          favorites.getFolderComics('Handle').map((c) => (c.id, c.sourceKey)),
          membership,
        );
        expect(sources.every((s) => s.requests.isEmpty), isTrue);

        // Escape still leaves the multi-selection through the ordinary card.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle();
        expect(
          tester.widget<ComicTile>(card('Alpha', sources.first.key)).selected,
          isFalse,
        );
        expect(host.record.tabs.length, 4);
        expect(sources.every((s) => s.requests.isEmpty), isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  }
}
