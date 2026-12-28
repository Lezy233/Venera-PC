import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';

/// The superellipse shape layer (`design-spec.md` §1, §2.2): the radius values
/// stay on the [AppRadius] scale, only the shape changes.
void main() {
  group('appSuperellipse', () {
    test('carries the AppRadius value and no side by default', () {
      final shape = appSuperellipse();
      expect(shape, isA<RoundedSuperellipseBorder>());
      expect(shape.borderRadius, BorderRadius.circular(AppRadius.md));
      expect(shape.side, BorderSide.none);
    });

    test('keeps an explicit radius and uniform side', () {
      final shape = appSuperellipse(
        radius: AppRadius.lg,
        side: const BorderSide(color: Color(0xFF112233), width: 0.5),
      );
      expect(shape.borderRadius, BorderRadius.circular(AppRadius.lg));
      expect(
        shape.side,
        const BorderSide(color: Color(0xFF112233), width: 0.5),
      );
    });

    test('appSuperellipseFrom keeps asymmetric corners', () {
      const corners = BorderRadius.horizontal(left: Radius.circular(16));
      expect(appSuperellipseFrom(corners).borderRadius, corners);
    });

    test('appPill saturates with the pill radius', () {
      expect(appPill().borderRadius, BorderRadius.circular(AppRadius.pill));
    });

    test('AppShapes exposes the token scale as const shapes', () {
      expect(AppShapes.sm.borderRadius, BorderRadius.circular(AppRadius.sm));
      expect(AppShapes.md.borderRadius, BorderRadius.circular(AppRadius.md));
      expect(AppShapes.lg.borderRadius, BorderRadius.circular(AppRadius.lg));
      expect(
        AppShapes.pill.borderRadius,
        BorderRadius.circular(AppRadius.pill),
      );
    });
  });

  group('appSurface', () {
    test('builds a ShapeDecoration with superellipse outline', () {
      final decoration = appSurface(
        color: const Color(0xFF445566),
        radius: AppRadius.lg,
        side: const BorderSide(color: Color(0xFF778899), width: 1),
        shadows: const [BoxShadow(color: Color(0x22000000), blurRadius: 4)],
      );
      expect(decoration, isA<ShapeDecoration>());
      expect(decoration.color, const Color(0xFF445566));
      expect(decoration.gradient, isNull);
      expect(
        decoration.shape,
        appSuperellipse(
          radius: AppRadius.lg,
          side: const BorderSide(color: Color(0xFF778899), width: 1),
        ),
      );
      expect(decoration.shadows, hasLength(1));
    });

    test('accepts a gradient instead of a color', () {
      const gradient = LinearGradient(
        colors: [Color(0xFF111111), Color(0xFF222222)],
      );
      final decoration = appSurface(gradient: gradient, radius: AppRadius.md);
      expect(decoration.gradient, gradient);
      expect(decoration.color, isNull);
    });

    test('lerps towards another superellipse surface', () {
      final a = appSurface(color: const Color(0xFF000000), radius: 0);
      final b = appSurface(color: const Color(0xFFFFFFFF), radius: 12);
      final mid = ShapeDecoration.lerp(a, b, 0.5)!;
      final shape = mid.shape as RoundedSuperellipseBorder;
      expect(shape.borderRadius, BorderRadius.circular(6));
      expect(mid.color, isNotNull);
    });
  });

  testWidgets('appClipRRect clips with a superellipse, not an RRect', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox(width: 40, height: 40, child: _ClipProbe()),
        ),
      ),
    );
    final clip = tester.widget<ClipRSuperellipse>(
      find.byType(ClipRSuperellipse),
    );
    expect(clip.borderRadius, BorderRadius.circular(AppRadius.lg));
    // No circular-arc clip survives the migration.
    expect(find.byType(ClipRRect), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('appShapeClipper clips to the superellipse outline', () {
    final clipper = appShapeClipper(radius: AppRadius.md);
    expect(clipper.shape, appSuperellipse(radius: AppRadius.md));
    final path = clipper.getClip(const Size(40, 40));
    expect(path.contains(const Offset(20, 20)), isTrue);
    expect(path.contains(const Offset(0.5, 0.5)), isFalse);
  });

  group('appSuperellipsePath', () {
    test('traces the same superellipse outline as a ShapeBorder', () {
      const rect = Rect.fromLTWH(0, 0, 120, 12);
      final path = appSuperellipsePath(rect, radius: AppRadius.pill);
      expect(path.getBounds(), rect);
      expect(path.contains(rect.center), isTrue);
      // A pill end rounds the corner away, unlike a sharp rectangle.
      expect(path.contains(const Offset(0.5, 0.5)), isFalse);
      expect(path.contains(const Offset(60, 11.5)), isTrue);
    });

    test('tolerates an empty rect', () {
      expect(appSuperellipsePath(Rect.zero), isA<Path>());
      expect(appSuperellipsePath(Rect.zero).getBounds(), Rect.zero);
    });
  });

  group('appSuperellipseCapPath', () {
    const rect = Rect.fromLTWH(0, 0, 18, 36);

    test('rounds only the leading edge and keeps the trailing edge square', () {
      final path = appSuperellipseCapPath(rect);
      expect(path.getBounds(), rect);
      expect(path.contains(rect.center), isTrue);
      // Leading cap: the top-left corner is rounded away.
      expect(path.contains(const Offset(0.5, 0.5)), isFalse);
      expect(path.contains(const Offset(1, 18)), isTrue);
      // Trailing edge stays flush: both right corners are square.
      expect(path.contains(const Offset(17, 1)), isTrue);
      expect(path.contains(const Offset(17, 35)), isTrue);
    });

    test('mirrors the cap when the trailing edge is rounded', () {
      final path = appSuperellipseCapPath(rect, leading: false);
      expect(path.getBounds(), rect);
      expect(path.contains(const Offset(17, 1)), isFalse);
      expect(path.contains(const Offset(1, 1)), isTrue);
      expect(path.contains(const Offset(1, 35)), isTrue);
    });

    test('tolerates an empty rect', () {
      expect(appSuperellipseCapPath(Rect.zero).getBounds(), Rect.zero);
    });
  });
}

class _ClipProbe extends StatelessWidget {
  const _ClipProbe();

  @override
  Widget build(BuildContext context) {
    return appClipRRect(
      radius: AppRadius.lg,
      child: const ColoredBox(color: Color(0xFF334455)),
    );
  }
}
