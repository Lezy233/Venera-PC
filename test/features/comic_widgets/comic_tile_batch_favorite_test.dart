import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/menu.dart';
import 'package:venera_next/features/comic_source/models.dart';
import 'package:venera_next/features/comic_widgets/comic_tile.dart';

Comic _comic(String id) =>
    Comic('Title $id', '', id, '', const [], '', 'source-a', null, null);

void main() {
  tearDown(configureComicWidgets);

  for (final scenario in const [('grouped', true), ('single', false)]) {
    testWidgets(
      'context menu Add to favorites receives ${scenario.$1} target list',
      (tester) async {
        final c1 = _comic('c1');
        final c2 = _comic('c2');
        final c3 = _comic('c3');
        final group = scenario.$2 ? [c1, c2, c3] : <Comic>[c1];
        List<Comic>? received;
        configureComicWidgets(
          addFavorite: (context, comics, {isCurrent}) async {
            received = List<Comic>.of(comics);
          },
        );

        late BuildContext menuContext;
        final tile = ComicTile(comic: c1, selectedGroup: group, onTap: () {});
        await tester.pumpWidget(
          MaterialApp(
            home: ContextMenuRegion(
              identity: 'test',
              builder: (context, menus) => Scaffold(
                body: Builder(
                  builder: (inner) {
                    menuContext = inner;
                    return Center(
                      child: SizedBox(width: 240, height: 180, child: tile),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        tile.showMenu(const Offset(40, 40), menuContext);
        await tester.pumpAndSettle();
        expect(find.text('Add to favorites'), findsOneWidget);
        await tester.tap(find.text('Add to favorites'));
        await tester.pumpAndSettle();

        expect(received, isNotNull);
        expect(
          received!.map((c) => c.id).toList(),
          scenario.$2 ? ['c1', 'c2', 'c3'] : ['c1'],
        );
        expect(tester.takeException(), isNull);
      },
    );
  }
}
