import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/design_system/theme.dart';
import 'package:venera_next/design_system/tokens.dart';

/// A tooltip is a shell overlay like the anchored menus, so it must use the
/// shell surface tokens and superellipse corners in both themes instead of the
/// framework's `Colors.white.withOpacity(0.9)` dark bubble
/// (`design-spec.md` §4 设计一致性不变式 ③).
void main() {
  ColorScheme schemeOf(Brightness brightness) =>
      ColorScheme.fromSeed(seedColor: Colors.blue, brightness: brightness);

  for (final brightness in Brightness.values) {
    final scheme = schemeOf(brightness);

    test(
      'the ${brightness.name} tooltip theme uses the shell surface tokens',
      () {
        final theme = appTooltipTheme(scheme: scheme);
        final decoration = theme.decoration as ShapeDecoration;
        expect(decoration.color, scheme.contentSurfaceHigh);
        expect(decoration.shape, isA<RoundedSuperellipseBorder>());
        final shape = decoration.shape as RoundedSuperellipseBorder;
        expect(shape.borderRadius, BorderRadius.circular(AppRadius.sm));
        expect(
          shape.side,
          BorderSide(color: scheme.shellBorder, width: AppSizes.hairline),
        );
        expect(decoration.shadows, AppShadows.floating(scheme));
        expect(theme.textStyle?.color, scheme.shellForeground);
        expect(
          theme.padding,
          const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xs,
          ),
        );
      },
    );

    testWidgets('a ${brightness.name} tooltip bubble renders the shell '
        'surface', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: scheme,
            tooltipTheme: appTooltipTheme(scheme: scheme),
          ),
          home: const Scaffold(
            body: Center(
              child: Tooltip(
                message: 'Shell hint',
                child: Icon(Icons.info_outline),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(location: Offset.zero);
      await tester.pump();
      await mouse.moveTo(tester.getCenter(find.byIcon(Icons.info_outline)));
      await tester.pump();
      await tester.pumpAndSettle();

      final message = find.text('Shell hint', findRichText: true);
      expect(message, findsOneWidget, reason: '悬停后应出现 Tooltip 气泡');
      final bubble = find
          .ancestor(of: message, matching: find.byType(DecoratedBox))
          .first;
      final decoration =
          tester.widget<DecoratedBox>(bubble).decoration as ShapeDecoration;
      expect(decoration.color, scheme.contentSurfaceHigh);
      expect(decoration.shape, isA<RoundedSuperellipseBorder>());
      if (brightness == Brightness.dark) {
        // No white default bubble in the dark theme.
        expect(decoration.color!.computeLuminance(), lessThan(0.5));
      }
      expect(tester.takeException(), isNull);
    });
  }
}
