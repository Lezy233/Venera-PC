import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/message.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/comic_widgets/comic_widgets.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/res.dart';
import 'package:venera_next/routing/app_navigation.dart';

Future<List<int>> _pumpPagingComicList(
  WidgetTester tester, {
  ValueChanged<int>? onPageChanged,
}) async {
  const comic = Comic(
    'Cat Eye',
    '',
    'cat-eye',
    null,
    null,
    '',
    'webdav_library',
    null,
    null,
  );
  final oldListMode = appdata.settings['comicListDisplayMode'];
  final oldDisplayMode = appdata.settings['comicDisplayMode'];
  final oldBlockedWords = appdata.settings['blockedWords'];
  final oldFavoriteStatus = appdata.settings['showFavoriteStatusOnTile'];
  final oldHistoryStatus = appdata.settings['showHistoryStatusOnTile'];
  final oldUpdateStatus = appdata.settings['showUpdateStatusOnTile'];
  final oldLanguage = appdata.settings['language'];

  appdata.settings['comicListDisplayMode'] = 'paging';
  appdata.settings['comicDisplayMode'] = 'brief';
  appdata.settings['blockedWords'] = <String>[];
  appdata.settings['showFavoriteStatusOnTile'] = false;
  appdata.settings['showHistoryStatusOnTile'] = false;
  appdata.settings['showUpdateStatusOnTile'] = false;
  appdata.settings['language'] = 'en-US';
  addTearDown(() {
    appdata.settings['comicListDisplayMode'] = oldListMode;
    appdata.settings['comicDisplayMode'] = oldDisplayMode;
    appdata.settings['blockedWords'] = oldBlockedWords;
    appdata.settings['showFavoriteStatusOnTile'] = oldFavoriteStatus;
    appdata.settings['showHistoryStatusOnTile'] = oldHistoryStatus;
    appdata.settings['showUpdateStatusOnTile'] = oldUpdateStatus;
    appdata.settings['language'] = oldLanguage;
  });

  final requestedPages = <int>[];
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: appNavigation.rootNavigatorKey,
      builder: (context, child) => OverlayWidget(child!),
      home: Scaffold(
        body: PageStorage(
          bucket: PageStorageBucket(),
          child: ComicList(
            enablePageStorage: true,
            onPageChanged: onPageChanged,
            loadPage: (page) async {
              requestedPages.add(page);
              return Res(List<Comic>.unmodifiable([comic]), subData: 5);
            },
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  await tester.pump();

  expect(find.text('Page 1 / 5'), findsOneWidget);
  return requestedPages;
}

Future<void> _openJumpToPageDialog(WidgetTester tester) async {
  await tester.tap(find.text('Page 1 / 5'));
  await tester.pumpAndSettle();
  expect(find.byType(ContentDialog), findsOneWidget);
}

EditableTextState _jumpInputState(WidgetTester tester) {
  return tester.state<EditableTextState>(
    find.descendant(
      of: find.byType(TextField),
      matching: find.byType(EditableText),
    ),
  );
}

void _expectJumpInputFocused(WidgetTester tester) {
  final editable = _jumpInputState(tester);
  expect(
    tester.binding.focusManager.primaryFocus,
    same(editable.widget.focusNode),
  );
  expect(editable.widget.focusNode.hasFocus, isTrue);
}

List<String> _captureMessages() {
  final messages = <String>[];
  registerShowMessageHandler((context, message) {
    messages.add(message);
    showToast(context: context, message: message);
  });
  addTearDown(() => registerShowMessageHandler((_, _) {}));
  return messages;
}

void main() {
  testWidgets('ComicList stores mutable page data from unmodifiable results', (
    tester,
  ) async {
    final key = GlobalKey<ComicListState>();
    const comic = Comic(
      'Cat Eye',
      '',
      'cat-eye',
      null,
      null,
      '',
      'webdav_library',
      null,
      null,
    );
    final oldListMode = appdata.settings['comicListDisplayMode'];
    final oldDisplayMode = appdata.settings['comicDisplayMode'];
    final oldBlockedWords = appdata.settings['blockedWords'];
    final oldFavoriteStatus = appdata.settings['showFavoriteStatusOnTile'];
    final oldHistoryStatus = appdata.settings['showHistoryStatusOnTile'];
    final oldUpdateStatus = appdata.settings['showUpdateStatusOnTile'];

    appdata.settings['comicListDisplayMode'] = 'paging';
    appdata.settings['comicDisplayMode'] = 'brief';
    appdata.settings['blockedWords'] = <String>[];
    appdata.settings['showFavoriteStatusOnTile'] = false;
    appdata.settings['showHistoryStatusOnTile'] = false;
    appdata.settings['showUpdateStatusOnTile'] = false;
    addTearDown(() {
      appdata.settings['comicListDisplayMode'] = oldListMode;
      appdata.settings['comicDisplayMode'] = oldDisplayMode;
      appdata.settings['blockedWords'] = oldBlockedWords;
      appdata.settings['showFavoriteStatusOnTile'] = oldFavoriteStatus;
      appdata.settings['showHistoryStatusOnTile'] = oldHistoryStatus;
      appdata.settings['showUpdateStatusOnTile'] = oldUpdateStatus;
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PageStorage(
            bucket: PageStorageBucket(),
            child: ComicList(
              key: key,
              enablePageStorage: true,
              loadPage: (_) async =>
                  Res(List<Comic>.unmodifiable([comic]), subData: 1),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.text('Cat Eye'), findsOneWidget);
    expect(() => key.currentState!.remove(comic), returnsNormally);
    await tester.pump();
    expect(find.text('Cat Eye'), findsNothing);
  });

  testWidgets('jump-to-page dialog focuses input and submits on Enter', (
    tester,
  ) async {
    final requestedPages = await _pumpPagingComicList(tester);
    await _openJumpToPageDialog(tester);

    _expectJumpInputFocused(tester);

    final input = tester.widget<TextField>(find.byType(TextField));
    expect(input.keyboardType, TextInputType.number);
    expect(input.textInputAction, TextInputAction.go);
    await tester.enterText(find.byType(TextField), '1a2!');
    expect(_jumpInputState(tester).widget.controller.text, '12');

    await tester.enterText(find.byType(TextField), '3');
    await tester.testTextInput.receiveAction(TextInputAction.go);
    await tester.pumpAndSettle();

    expect(find.byType(ContentDialog), findsNothing);
    expect(find.text('Page 3 / 5'), findsOneWidget);
    expect(requestedPages, [1, 3]);
  });

  testWidgets(
    'jump-to-page rejects empty, zero and out-of-range input without losing focus',
    (tester) async {
      final messages = _captureMessages();
      final requestedPages = await _pumpPagingComicList(tester);
      await _openJumpToPageDialog(tester);
      _expectJumpInputFocused(tester);

      const invalidValues = ['', '0', '6'];
      for (var index = 0; index < invalidValues.length; index++) {
        await tester.enterText(find.byType(TextField), invalidValues[index]);
        await tester.testTextInput.receiveAction(TextInputAction.go);
        await tester.pump();

        expect(messages.length, index + 1);
        expect(messages.last, 'Invalid page');
        expect(find.text('Invalid page'), findsOneWidget);
        expect(find.byType(ContentDialog), findsOneWidget);
        _expectJumpInputFocused(tester);
        expect(find.text('Page 1 / 5'), findsOneWidget);
        expect(requestedPages, [1]);

        tester
            .state<OverlayWidgetState>(find.byType(OverlayWidget))
            .removeAll();
        await tester.pump();
      }

      await tester.enterText(find.byType(TextField), '2');
      await tester.testTextInput.receiveAction(TextInputAction.go);
      await tester.pumpAndSettle();

      expect(find.byType(ContentDialog), findsNothing);
      expect(find.text('Page 2 / 5'), findsOneWidget);
      expect(requestedPages, [1, 2]);
    },
  );

  testWidgets('jump-to-page button and Enter reach the same page state', (
    tester,
  ) async {
    Future<
      ({
        List<int> requestedPages,
        List<int> changedPages,
        bool dialogClosed,
        String? pageLabel,
      })
    >
    submit(bool useEnter) async {
      final changedPages = <int>[];
      final requestedPages = await _pumpPagingComicList(
        tester,
        onPageChanged: changedPages.add,
      );
      await _openJumpToPageDialog(tester);
      await tester.enterText(find.byType(TextField), '3');
      if (useEnter) {
        await tester.testTextInput.receiveAction(TextInputAction.go);
      } else {
        await tester.tap(find.text('Jump'));
      }
      await tester.pumpAndSettle();

      return (
        requestedPages: List.of(requestedPages),
        changedPages: changedPages,
        dialogClosed: find.byType(ContentDialog).evaluate().isEmpty,
        pageLabel: tester.widget<Text>(find.text('Page 3 / 5')).data,
      );
    }

    final buttonResult = await submit(false);
    await tester.pumpWidget(const SizedBox());
    final enterResult = await submit(true);

    expect(buttonResult.requestedPages, [1, 3]);
    expect(buttonResult.changedPages, [3]);
    expect(buttonResult.dialogClosed, isTrue);
    expect(buttonResult.pageLabel, 'Page 3 / 5');
    expect(enterResult.requestedPages, buttonResult.requestedPages);
    expect(enterResult.changedPages, buttonResult.changedPages);
    expect(enterResult.dialogClosed, buttonResult.dialogClosed);
    expect(enterResult.pageLabel, buttonResult.pageLabel);
  });
}
