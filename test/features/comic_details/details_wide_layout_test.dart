import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/scroll.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/comic_details/comic_page.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/res.dart';
import 'package:venera_next/components/appbar.dart';

import '../../support/comic_source_fixture.dart';

class _DetailsSource extends ComicSourceFixture {
  _DetailsSource() : super(key: 'details-wide-fixture');

  @override
  LoadComicFunc get loadComicInfo =>
      (id) async => Res(
        ComicDetails.fromJson({
          'title': 'Wide details',
          'cover': '',
          'description': 'Fixture description',
          'chapters': {'ep-1': 'Episode 1', 'ep-2': 'Episode 2'},
          'tags': <String, dynamic>{},
          'sourceKey': key,
          'comicId': id,
        }),
      );
}

void main() {
  // `App.dataPath` is late: give it a baseline before the tests swap it.
  App.dataPath = App.cachePath = Directory.systemTemp.path;

  test('centers the capped detail content inside a wide viewport', () {
    expect(
      detailsContentHorizontalInset(AppSizes.detailsContentMaxWidth + 400),
      200,
    );
    expect(detailsContentHorizontalInset(AppSizes.detailsContentMaxWidth), 0);
    expect(detailsContentHorizontalInset(700), 0);
  });

  for (final (viewport, contentLeft, contentRight) in [
    (1400.0, 220.0 + 16, 1400.0 - 220.0 - 16),
    (700.0, 16.0, 700.0 - 16.0),
  ]) {
    testWidgets('detail content spans ${viewport.toInt()} wide viewport in a '
        '${(contentRight - contentLeft + 32).toInt()} column', (tester) async {
      final root = Directory.systemTemp.createTempSync('details-wide-');
      final oldData = App.dataPath, oldCache = App.cachePath;
      final oldLanguage = appdata.settings['language'];
      App.dataPath = App.cachePath = root.path;
      appdata.settings['language'] = 'en-US';
      final source = _DetailsSource();
      final favorites = LocalFavoritesManager.independent();
      final history = HistoryManager.create();
      final chrome = DesktopChromeController();
      configureComicSourceRegistry(
        all: () => [source],
        find: (key) => key == source.key ? source : null,
        fromIntKey: (key) => key == source.key.hashCode ? source : null,
        isEmpty: () => false,
      );
      addTearDown(() async {
        await tester.pumpWidget(const SizedBox());
        await tester.runAsync(() async {
          favorites.close();
          history.close();
        });
        chrome.dispose();
        configureComicSourceRegistry(
          all: () => [],
          find: (_) => null,
          fromIntKey: (_) => null,
          isEmpty: () => true,
        );
        App.dataPath = oldData;
        App.cachePath = oldCache;
        appdata.settings['language'] = oldLanguage;
        root.deleteSync(recursive: true);
      });
      await tester.runAsync(() async {
        await favorites.init();
        await history.init();
      });
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = Size(viewport, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        DesktopChromeScope(
          controller: chrome,
          providesPageBack: true,
          child: FavoritesScope(
            manager: favorites,
            child: HistoryScope(
              manager: history,
              child: MaterialApp(
                home: ComicPage(
                  id: 'book-1',
                  sourceKey: source.key,
                  cover: '',
                  title: 'Wide details',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // The scroll viewport keeps the whole pane, so a scrollbar stays on
      // the pane's trailing edge. See `design-spec.md` §7.3.
      expect(
        tester.getSize(find.byType(SmoothCustomScrollView)).width,
        viewport,
      );
      // The app bar is part of the capped content column too, and inside the
      // workspace shell it draws no back button of its own.
      expect(find.byType(SliverAppbar), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
      final description = tester.getRect(find.text('Fixture description'));
      expect(description.left, contentLeft);
      expect(description.right, contentRight);
      expect(tester.takeException(), isNull);
    });
  }
}
