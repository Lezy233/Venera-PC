import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/gesture.dart';
import 'package:venera_next/features/comic_source/models.dart';
import 'package:venera_next/features/comic_widgets/comic_tile.dart';

const _title = 'Superellipse card';
const _comic = Comic(
  _title,
  '',
  'superellipse-card',
  '',
  [],
  '',
  'source-a',
  null,
  null,
);

/// Every container that clips its child through a [ShapeDecoration], i.e. the
/// card surfaces whose visible corner is decided by the decoration shape.
List<ShapeDecoration> _clippedSurfaces(WidgetTester tester) => tester
    .widgetList<Container>(find.byType(Container))
    .where(
      (container) =>
          container.clipBehavior != Clip.none &&
          container.decoration is ShapeDecoration,
    )
    .map((container) => container.decoration! as ShapeDecoration)
    .toList();

RoundedSuperellipseBorder _superellipse(ShapeDecoration decoration) {
  expect(decoration.shape, isA<RoundedSuperellipseBorder>());
  return decoration.shape as RoundedSuperellipseBorder;
}

/// The card corner cut is a continuous superellipse, never a circular arc
/// (`design-spec.md` §1, §2.2): the cover surface clips through the
/// [RoundedSuperellipseBorder] outline and the tap target highlights with the
/// same shape.
void main() {
  tearDown(configureComicWidgets);

  testWidgets('gallery card clips its cover to a superellipse', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 120,
            height: 180,
            child: ComicTile(
              comic: _comic,
              displayMode: ComicTileDisplayMode.gallery,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final surfaces = _clippedSurfaces(tester);
    expect(surfaces, isNotEmpty);
    expect(
      surfaces.map((decoration) => _superellipse(decoration).borderRadius),
      contains(BorderRadius.circular(8)),
    );

    final ink = tester.widget<ClickInkWell>(find.byType(ClickInkWell).first);
    expect(ink.customBorder, isA<RoundedSuperellipseBorder>());
    expect(ink.borderRadius, isNull);
    expect(
      (ink.customBorder! as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(8),
    );
  });

  testWidgets('detailed card highlights and clips with a superellipse', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 375,
            height: 180,
            child: ComicTile(
              comic: _comic,
              displayMode: ComicTileDisplayMode.detailed,
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    final ink = tester.widget<ClickInkWell>(find.byType(ClickInkWell).first);
    expect(
      (ink.customBorder! as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(12),
    );

    final surfaces = _clippedSurfaces(tester);
    expect(surfaces, isNotEmpty);
    expect(
      surfaces.map((decoration) => _superellipse(decoration).borderRadius),
      contains(BorderRadius.circular(8)),
    );
  });

  testWidgets('simple card clips its cover to a superellipse', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(child: SimpleComicTile(comic: _comic, withTitle: true)),
        ),
      ),
    );
    await tester.pump();

    final surfaces = _clippedSurfaces(tester);
    expect(surfaces, hasLength(1));
    expect(
      _superellipse(surfaces.single).borderRadius,
      BorderRadius.circular(8),
    );

    // The hover elevation surface below the cover uses the same outline.
    final physical = tester.widget<PhysicalShape>(
      find.byType(PhysicalShape).first,
    );
    final clipper = physical.clipper as ShapeBorderClipper;
    expect(clipper.shape, isA<RoundedSuperellipseBorder>());
    expect(
      (clipper.shape as RoundedSuperellipseBorder).borderRadius,
      BorderRadius.circular(8),
    );
  });
}
