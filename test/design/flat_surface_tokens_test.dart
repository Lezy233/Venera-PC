import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/components/menu.dart';
import 'package:venera_next/components/message.dart';
import 'package:venera_next/components/pop_up_widget.dart';
import 'package:venera_next/design_system/theme.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/reader/brightness.dart';
import 'package:venera_next/features/reader/chapter_navigation_button.dart';
import 'package:venera_next/features/settings/logs.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/log.dart';

/// Regression coverage for the two audit defects this change closes
/// (`doc/design-audit-2026-12-27.md` A-06 / A-10):
///
/// * floating surfaces (anchored menu, toast, reader brightness panel, chapter
///   navigation button, content dialog) are flat `Material(elevation: 0)` over
///   `AppShadows.floating`, never a framework elevation (`design-spec.md`
///   §2.4);
/// * dimming layers follow the active theme through `ColorScheme.scrim`
///   instead of a bare `Colors.black54`, and log badges pair a container with
///   its own "on" role (`design-spec.md` §2.6).
void main() {
  ColorScheme schemeOf(Brightness brightness, {Color? scrim}) {
    final scheme = ColorScheme.fromSeed(
      seedColor: Colors.indigo,
      brightness: brightness,
    );
    return scrim == null ? scheme : scheme.copyWith(scrim: scrim);
  }

  /// Every rendered [Material] that still asks the framework for a shadow.
  Iterable<Material> elevatedMaterials(WidgetTester tester) => tester
      .widgetList<Material>(find.byType(Material))
      .where((material) => material.elevation > 0);

  /// Whether the tree paints the shared `AppShadows.floating` recipe on a
  /// superellipse surface.
  bool paintsFloatingShadow(WidgetTester tester, ColorScheme scheme) {
    final expected = AppShadows.floating(scheme);
    for (final box in tester.widgetList<DecoratedBox>(
      find.byType(DecoratedBox),
    )) {
      final decoration = box.decoration;
      if (decoration is! ShapeDecoration) continue;
      final shadows = decoration.shadows;
      if (shadows == null || shadows.length != expected.length) continue;
      var same = true;
      for (var i = 0; i < shadows.length; i++) {
        if (shadows[i] != expected[i]) {
          same = false;
          break;
        }
      }
      if (same) return true;
    }
    return false;
  }

  group('A-10 barrier and scrim colors', () {
    for (final brightness in Brightness.values) {
      testWidgets('${brightness.name} modal barrier uses the scheme scrim', (
        tester,
      ) async {
        // A scrim that differs from black proves the barrier is themed rather
        // than a hard-coded `Colors.black54`.
        const scrim = Color(0xFF201510);
        final scheme = schemeOf(brightness, scrim: scrim);
        late BuildContext context;
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(colorScheme: scheme),
            home: Scaffold(
              body: Builder(
                builder: (value) {
                  context = value;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        );

        final barrier = appBarrierColor(context);
        expect(barrier, scrim.withValues(alpha: appBarrierOpacity));
        expect(appBarrierOpacity, 0.54);
        expect(barrier, isNot(Colors.black54));
      });
    }

    testWidgets('a pop-up panel dims the page with the theme scrim', (
      tester,
    ) async {
      const scrim = Color(0xFF201510);
      final scheme = schemeOf(Brightness.dark, scrim: scrim);
      late BuildContext pageContext;
      late BuildContext panelContext;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme),
          home: Scaffold(
            body: Builder(
              builder: (value) {
                pageContext = value;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      showPopUpWidget<void>(
        pageContext,
        Builder(
          builder: (value) {
            panelContext = value;
            return const SizedBox.shrink();
          },
        ),
      );
      await tester.pumpAndSettle();
      expect(panelContext, isNotNull);

      // The panel hosts its own navigator, so the barrier belongs to the
      // pop-up route around it.
      final route = ModalRoute.of(
        tester.element(find.byType(PopupIndicatorWidget)),
      )!;
      expect(route.barrierColor, scrim.withValues(alpha: appBarrierOpacity));
      expect(route.barrierColor, isNot(Colors.black54));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('log badges pair each container with its own "on" role', (
      tester,
    ) async {
      App.dataPath = App.cachePath = Directory.systemTemp.path;
      final previousPath = App.dataPath;
      final previousCache = App.cachePath;
      App.dataPath = App.cachePath = Directory.systemTemp
          .createTempSync('log-badges-')
          .path;
      final muted = Log.isMuted;
      final saved = List<LogItem>.of(Log.logs);
      Log.clear();
      Log.error('err title', 'err body');
      Log.warning('warn title', 'warn body');
      Log.info('info title', 'info body');
      addTearDown(() {
        Log.clear();
        saved.forEach(Log.logs.add);
        Log.isMuted = muted;
        Directory(App.dataPath).deleteSync(recursive: true);
        App.dataPath = previousPath;
        App.cachePath = previousCache;
      });

      final scheme = schemeOf(Brightness.light);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme),
          home: const LogsPage(),
        ),
      );
      await tester.pumpAndSettle();

      Color? labelColor(String level) => tester
          .widget<Text>(
            find.descendant(
              of: find.byType(LogsPage),
              matching: find.text(level),
            ),
          )
          .style
          ?.color;
      expect(labelColor('error'), scheme.onError);
      expect(labelColor('warning'), scheme.onErrorContainer);
      expect(labelColor('info'), scheme.onPrimaryContainer);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });
  });

  group('A-06 floating surfaces stay flat', () {
    testWidgets('anchored menu paints the floating shadow, not an elevation', (
      tester,
    ) async {
      final scheme = schemeOf(Brightness.light);
      final owner = GlobalKey<_MenuOwnerState>();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme),
          home: Scaffold(body: _MenuOwner(key: owner)),
        ),
      );
      owner.currentState!.open();
      await tester.pumpAndSettle();
      expect(find.text('Action 0'), findsOneWidget);

      expect(elevatedMaterials(tester), isEmpty);
      expect(paintsFloatingShadow(tester, scheme), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('toast paints the floating shadow, not an elevation', (
      tester,
    ) async {
      final scheme = schemeOf(Brightness.dark);
      late BuildContext pageContext;
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme),
          builder: (context, child) =>
              OverlayWidget(child ?? const SizedBox.shrink()),
          home: Scaffold(
            body: Builder(
              builder: (value) {
                pageContext = value;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      showToast(message: 'Flat toast', context: pageContext);
      await tester.pump();
      expect(find.text('Flat toast'), findsOneWidget);

      expect(elevatedMaterials(tester), isEmpty);
      expect(paintsFloatingShadow(tester, scheme), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('reader brightness panel paints the floating shadow', (
      tester,
    ) async {
      final scheme = schemeOf(Brightness.light);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme),
          home: Scaffold(
            body: Center(
              child: ReaderBrightnessPanel(
                enabled: true,
                brightness: 50,
                onEnabledChanged: (_) {},
                onBrightnessChanged: (_) {},
              ),
            ),
          ),
        ),
      );

      expect(elevatedMaterials(tester), isEmpty);
      expect(paintsFloatingShadow(tester, scheme), isTrue);
    });

    testWidgets('chapter navigation button paints the floating shadow', (
      tester,
    ) async {
      final scheme = schemeOf(Brightness.dark);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme),
          home: const Scaffold(
            body: Stack(
              fit: StackFit.expand,
              children: [ReaderChapterNavigationButton(action: null)],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(elevatedMaterials(tester), isEmpty);
      expect(paintsFloatingShadow(tester, scheme), isTrue);
    });

    testWidgets('content dialog surface and shadow come from the theme', (
      tester,
    ) async {
      final scheme = schemeOf(Brightness.light);
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(colorScheme: scheme),
          home: const Scaffold(
            body: ContentDialog(content: Text('dialog body')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('dialog body'), findsOneWidget);
      expect(tester.widget<Dialog>(find.byType(Dialog)).elevation, 0);
      expect(elevatedMaterials(tester), isEmpty);
      expect(paintsFloatingShadow(tester, scheme), isTrue);

      final surface = tester
          .widgetList<Material>(
            find.descendant(
              of: find.byType(Dialog),
              matching: find.byType(Material),
            ),
          )
          .where((material) => material.color == scheme.surface);
      expect(surface, isNotEmpty);
    });
  });
}

class _MenuOwner extends StatefulWidget {
  const _MenuOwner({super.key});

  @override
  State<_MenuOwner> createState() => _MenuOwnerState();
}

class _MenuOwnerState extends State<_MenuOwner> with ContextMenuOwner {
  @override
  Object get contextMenuIdentity => widget;

  ContextMenuHandle? open() => contextMenus.show(
    context,
    const Offset(100, 100),
    [MenuEntry(text: 'Action 0', onClick: () {})],
  );

  @override
  Widget build(BuildContext context) => const SizedBox.expand();
}
