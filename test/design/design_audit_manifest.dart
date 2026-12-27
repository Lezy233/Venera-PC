import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shimmer_animation/shimmer_animation.dart';
import 'package:venera_next/app_shell/workspace/vertical_tab_list.dart';
import 'package:venera_next/app_shell/workspace/workspace_tab_strip.dart';
import 'package:venera_next/components/appbar.dart';
import 'package:venera_next/components/bookshelf_workspace.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/scroll.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/features/comic_details/comic_page.dart';
import 'package:venera_next/features/comic_source/comic_source.dart';
import 'package:venera_next/features/favorites/favorites_manager.dart';
import 'package:venera_next/features/favorites/favorites_scope.dart';
import 'package:venera_next/features/history/history.dart';
import 'package:venera_next/features/history/history_scope.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/res.dart';
import 'package:venera_next/foundation/workspace_record.dart';

import '../support/comic_source_fixture.dart';
import 'design_audit_harness.dart';

/// 审计清单：每个条目是一个代表性页面/组件，声明它覆盖的状态、视口与
/// `doc/design-audit-2026-12-27.md` 中的缺陷编号。
///
/// 新增页面或组件时只需在 [designAuditManifest] 末尾追加一个 [AuditEntry]：
/// 在 `run` 里用 `ctx.step(state, ...)` 渲染状态、`ctx.record(...)` 记录测量值、
/// `ctx.recordDefect(...)` 登记缺陷现状即可；矩阵测试会自动覆盖
/// `light/dark × 视口 × 状态` 并在设置 `DESIGN_AUDIT_OUT` 时输出 PNG。

/// 详情页数据源：加载被 [gate] 卡住，直到审计显式放行，
/// 这样 loading 与 loaded 两种状态可以在同一次运行里先后渲染。
class _AuditDetailsSource extends ComicSourceFixture {
  _AuditDetailsSource(this.gate) : super(key: 'design-audit-details');

  final Completer<void> gate;

  @override
  LoadComicFunc get loadComicInfo => (id) async {
    await gate.future;
    return Res(
      ComicDetails.fromJson({
        'title': 'Audit details',
        'cover': '',
        'description': 'Audit description',
        'chapters': {'ep-1': 'Episode 1'},
        'tags': <String, dynamic>{},
        'sourceKey': key,
        'comicId': id,
      }),
    );
  };
}

WorkspaceTabRecord _auditTab(String title) => WorkspaceTabRecord(
  routes: [
    WorkspaceRouteRecord(
      kind: WorkspacePageKind.home,
      arguments: {'title': title},
    ),
  ],
);

WorkspaceRecord _auditRecord(List<String> titles) {
  final tabs = [for (final title in titles) _auditTab(title)];
  return WorkspaceRecord(
    directory: '/design-audit',
    tabs: tabs,
    activeId: tabs.first.id,
    recent: [tabs.first.id],
  );
}

Widget _auditTabList(WorkspaceRecord record) => VerticalTabList(
  record: record,
  activate: record.activate,
  close: record.close,
  newTab: () {},
  onOpenSettings: () {},
  reorder: record.reorder,
);

/// 漫画详情：loading / loaded 两个状态共享同一水平帧（不变式 ①）。
Future<void> _auditComicDetails(AuditContext ctx) async {
  final tester = ctx.tester;
  final root = Directory.systemTemp.createTempSync('design-audit-details-');
  final oldData = App.dataPath;
  final oldCache = App.cachePath;
  final oldLanguage = appdata.settings['language'];
  App.dataPath = App.cachePath = root.path;
  appdata.settings['language'] = 'en-US';

  final gate = Completer<void>();
  final source = _AuditDetailsSource(gate);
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

  Widget page() => DesktopChromeScope(
    controller: chrome,
    providesPageBack: true,
    child: FavoritesScope(
      manager: favorites,
      child: HistoryScope(
        manager: history,
        child: ctx.app(
          // The shell paints `contentSurface` under every page, and the
          // loading placeholder takes its text style from that Material;
          // without it the audit frame would show the harness's transparent
          // backdrop and the framework's debug text style.
          home: Material(
            color: ctx.colorScheme.contentSurface,
            child: ComicPage(
              id: 'audit-1',
              sourceKey: source.key,
              cover: '',
              title: 'Audit details',
            ),
          ),
        ),
      ),
    ),
  );

  // 两个状态各自的内容帧（不含页面内边距）：loading 取占位根节点，
  // loaded 由内容列里的描述文本反推（去掉 AppSpacing.lg 内边距）。
  double? loadingFrameLeft;
  double? loadingFrameRight;
  double? loadedFrameLeft;
  double? loadedFrameRight;

  await ctx.step(AuditState.loading.id, () async {
    // 占位里的 Shimmer 是不停循环的动画，这里不能 settle。
    await ctx.pumpApp(page(), settle: false);
    await tester.pump();

    final placeholder = find.byType(Shimmer);
    expect(placeholder, findsOneWidget, reason: '详情页应渲染 loading 占位');
    final placeholderRect = ctx.rectOf(placeholder);
    loadingFrameLeft = placeholderRect.left;
    loadingFrameRight = placeholderRect.right;
    ctx.record('loadingPlaceholder', describeRect(placeholderRect));
    ctx.record('loadingHeader', describeRect(ctx.rectOf(find.byType(Appbar))));
    ctx.record('loadingCover', describeRect(ctx.rectOf(find.byType(Hero))));
    ctx.record('loadingFrameLeft', placeholderRect.left);
    ctx.record('loadingFrameRight', placeholderRect.right);
    expect(tester.takeException(), isNull);
  });

  await ctx.step(AuditState.loaded.id, () async {
    gate.complete();
    for (
      var attempt = 0;
      attempt < 10 && find.byType(SliverAppbar).evaluate().isEmpty;
      attempt++
    ) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    await tester.pumpAndSettle();

    final description = ctx.rectOf(find.text('Audit description'));
    loadedFrameLeft = description.left - AppSpacing.lg;
    loadedFrameRight = description.right + AppSpacing.lg;
    ctx.record('loadedDescription', describeRect(description));
    ctx.record('loadedFrameLeft', loadedFrameLeft);
    ctx.record('loadedFrameRight', loadedFrameRight);
    ctx.record(
      'loadedHeaderAction',
      describeRect(
        ctx.rectOf(
          find.descendant(
            of: find.byType(SliverAppbar),
            matching: find.byIcon(Icons.more_horiz),
          ),
        ),
      ),
    );

    // 不变式（design-spec §7.3）：宽视口下详情内容收进居中的 960 列，
    // 滚动视口保持整宽。
    final inset = detailsContentHorizontalInset(ctx.viewport.size.width);
    expect(description.left, inset + AppSpacing.lg);
    expect(description.right, ctx.viewport.size.width - inset - AppSpacing.lg);
    expect(
      ctx.rectOf(find.byType(SmoothCustomScrollView)).width,
      ctx.viewport.size.width,
    );
    expect(tester.takeException(), isNull);
  });

  if (loadingFrameLeft != null &&
      loadingFrameRight != null &&
      loadedFrameLeft != null &&
      loadedFrameRight != null) {
    final violated =
        loadingFrameLeft != loadedFrameLeft ||
        loadingFrameRight != loadedFrameRight;
    ctx.recordDefect(
      'D-02',
      violated: violated,
      detail:
          'loading 内容帧 [$loadingFrameLeft, $loadingFrameRight] vs '
          'loaded 内容帧 [$loadedFrameLeft, $loadedFrameRight]',
    );
  }
}

/// 侧栏悬浮面板 + 竖向标签列表：面板外 `AppSpacing.sm` 缝隙必须与内容区
/// 背景连续（不变式 ②）。
Future<void> _auditSidebar(AuditContext ctx) async {
  final tester = ctx.tester;
  final oldImplicit = Map<String, dynamic>.of(appdata.implicitData);
  appdata.implicitData['bookshelfExpanded'] = true;
  final record = _auditRecord(const ['One', 'Two', 'Three']);
  addTearDown(() async {
    await tester.pumpWidget(const SizedBox());
    appdata.implicitData = oldImplicit;
  });

  await ctx.step(AuditState.pinned.id, () async {
    await ctx.pumpApp(
      ctx.app(
        home: BookshelfWorkspace(
          showToolbar: false,
          navigation: _auditTabList(record),
          child: Builder(
            builder: (context) => ColoredBox(
              color: Theme.of(context).colorScheme.contentSurface,
              child: const SizedBox.expand(),
            ),
          ),
        ),
      ),
    );

    final panel = find.byKey(const ValueKey('bookshelf-sidebar-panel'));
    expect(panel, findsOneWidget, reason: '宽视口应渲染侧栏悬浮面板');
    expect(find.byType(VerticalTabList), findsOneWidget);
    final panelRect = ctx.rectOf(panel);
    ctx.record('panel', describeRect(panelRect));

    // 不变式（design-spec §1/§4）：侧栏是四面内嵌 AppSpacing.sm 的悬浮面板。
    expect(panelRect.left, AppSpacing.sm);
    expect(panelRect.top, AppSpacing.sm);
    expect(panelRect.width, AppSizes.bookshelfWidth - AppSpacing.sm * 2);

    final gap = await ctx.sampleColor(
      Offset(AppSpacing.sm / 2, ctx.viewport.size.height / 2),
    );
    final content = await ctx.sampleColor(
      Offset(ctx.viewport.size.width - 40, ctx.viewport.size.height / 2),
    );
    ctx.record('gapColor', describeColor(gap));
    ctx.record('contentColor', describeColor(content));
    ctx.record(
      'expectedContentSurface',
      describeColor(ctx.colorScheme.contentSurface),
    );
    expect(gap, isNotNull, reason: '缝隙像素应可采样');

    final expected = ctx.colorScheme.contentSurface;
    final continuous = gap != null && gap == expected;
    ctx.recordDefect(
      'D-01',
      violated: !continuous,
      detail:
          '缝隙像素 ${describeColor(gap)}，内容表面 ${describeColor(expected)}'
          '（${ctx.brightness.name}）',
    );
    expect(tester.takeException(), isNull);
  });
}

/// 竖向标签拖拽代理：拖起后的代理必须保持源条目的超椭圆形状与壳层表面
/// （不变式 ③）。
Future<void> _auditDragProxy(AuditContext ctx) async {
  final tester = ctx.tester;
  final record = _auditRecord(const ['One', 'Two', 'Three']);
  addTearDown(() async {
    workspaceTabDragActive.value = false;
    await tester.pumpWidget(const SizedBox());
  });

  final tabFinder = find.byKey(ValueKey(record.tabs.first.id));
  late TestGesture gesture;

  await ctx.step(AuditState.dragging.id, () async {
    await ctx.pumpApp(
      ctx.app(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(height: 520, child: _auditTabList(record)),
        ),
      ),
    );

    // 不变式：源条目本身已经是超椭圆块，代理必须与之保持一致。
    final itemMaterial = tester.widget<Material>(
      find.descendant(of: tabFinder, matching: find.byType(Material)).first,
    );
    expect(itemMaterial.shape, isA<RoundedSuperellipseBorder>());
    ctx.record('itemShape', itemMaterial.shape.runtimeType.toString());

    gesture = await tester.startGesture(tester.getCenter(tabFinder));
    await tester.pump();
    for (var step = 0; step < 10; step++) {
      await gesture.moveBy(const Offset(0, 6));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 120));

    final proxies = tester
        .widgetList<Material>(find.byType(Material))
        .where((material) => material.elevation > 0)
        .toList();
    ctx.record('proxyMaterialCount', proxies.length);
    ctx.record('proxyElevations', [
      for (final proxy in proxies) proxy.elevation,
    ]);
    ctx.record('proxyShapes', [
      for (final proxy in proxies)
        proxy.shape?.runtimeType.toString() ?? 'null(矩形默认)',
    ]);
    ctx.record('proxyColors', [
      for (final proxy in proxies) describeColor(proxy.color),
    ]);

    // 不变式：拖起后的代理自身就是一块超椭圆表面——`contentSurfaceRaised`
    // 底色 + `shellBorder` 描边，(design-spec §4 ③)。
    final surface = find.byKey(const ValueKey('vertical-tab-drag-proxy'));
    expect(surface, findsOneWidget, reason: '拖拽代理应渲染超椭圆浮起表面');
    final decoration = tester.widget<DecoratedBox>(surface).decoration;
    final plate = decoration is ShapeDecoration ? decoration : null;
    final shape = plate?.shape;
    final superellipse = shape is RoundedSuperellipseBorder ? shape : null;
    ctx.record('proxySurface', decoration.runtimeType.toString());
    ctx.record('proxySurfaceShape', shape?.runtimeType.toString() ?? 'null');
    ctx.record(
      'proxySurfaceBorderRadius',
      superellipse?.borderRadius.toString() ?? 'null',
    );
    ctx.record('proxySurfaceColor', describeColor(plate?.color));
    expect(superellipse, isNotNull, reason: '拖拽代理必须保留超椭圆形状，不得回落到默认矩形代理');
    expect(superellipse!.borderRadius, BorderRadius.circular(AppRadius.md));
    expect(superellipse.side.color, ctx.colorScheme.shellBorder);
    expect(plate?.color, ctx.colorScheme.contentSurfaceRaised);

    final rectangular = proxies.any((proxy) => proxy.shape == null);
    final defaultProxy = proxies.isEmpty
        ? '框架默认 elevation Material 代理 0 处'
        : '拖拽代理 Material shape=${proxies.map((proxy) => proxy.shape?.runtimeType.toString() ?? 'null(矩形默认)').join(',')}'
              '，elevation=${proxies.map((proxy) => proxy.elevation).join(',')}';
    ctx.recordDefect(
      'D-03',
      violated: rectangular,
      detail:
          '$defaultProxy；超椭圆浮起表面 ${shape?.runtimeType.toString() ?? 'null'}'
          '（${describeColor(plate?.color)}）',
    );
    expect(tester.takeException(), isNull);
  });

  await gesture.up();
  await tester.pumpAndSettle();
  expect(workspaceTabDragActive.value, isFalse);
}

/// 横向标签条拖拽代理：拖起后的代理必须保持超椭圆形状与壳层表面
/// （不变式 ③，A-09）。
Future<void> _auditHorizontalTabDragProxy(AuditContext ctx) async {
  final tester = ctx.tester;
  final record = _auditRecord(const ['One', 'Two', 'Three']);
  addTearDown(() async {
    workspaceTabDragActive.value = false;
    workspaceTabPointerOver.value = false;
    await tester.pumpWidget(const SizedBox());
  });

  final tabFinder = find.byKey(ValueKey(record.tabs.first.id));
  late TestGesture gesture;

  await ctx.step(AuditState.dragging.id, () async {
    await ctx.pumpApp(
      ctx.app(
        home: Align(
          alignment: Alignment.topLeft,
          child: WorkspaceTabStrip(
            record: record,
            activate: record.activate,
            close: record.close,
            newTab: () {},
            visited: {for (final tab in record.tabs) tab.id},
            reorder: record.reorder,
          ),
        ),
      ),
    );

    gesture = await tester.startGesture(tester.getCenter(tabFinder));
    await tester.pump();
    for (var step = 0; step < 10; step++) {
      await gesture.moveBy(const Offset(6, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump(const Duration(milliseconds: 120));

    final proxies = tester
        .widgetList<Material>(find.byType(Material))
        .where((material) => material.elevation > 0)
        .toList();
    ctx.record('proxyMaterialCount', proxies.length);
    ctx.record('proxyElevations', [
      for (final proxy in proxies) proxy.elevation,
    ]);
    ctx.record('proxyShapes', [
      for (final proxy in proxies)
        proxy.shape?.runtimeType.toString() ?? 'null(矩形默认)',
    ]);

    // 不变式：拖起后的代理自身就是一块超椭圆表面——`contentSurfaceRaised`
    // 底色 + `shellBorder` 描边（design-spec §4 ③），与竖向标签共用
    // `lib/design_system/drag_proxy.dart` 的同一代理。
    final surface = find.byKey(const ValueKey('workspace-tab-drag-proxy'));
    expect(surface, findsOneWidget, reason: '拖拽代理应渲染超椭圆浮起表面');
    final decoration = tester.widget<DecoratedBox>(surface).decoration;
    final plate = decoration is ShapeDecoration ? decoration : null;
    final shape = plate?.shape;
    final superellipse = shape is RoundedSuperellipseBorder ? shape : null;
    ctx.record('proxySurface', decoration.runtimeType.toString());
    ctx.record('proxySurfaceShape', shape?.runtimeType.toString() ?? 'null');
    ctx.record(
      'proxySurfaceBorderRadius',
      superellipse?.borderRadius.toString() ?? 'null',
    );
    ctx.record('proxySurfaceColor', describeColor(plate?.color));
    expect(superellipse, isNotNull, reason: '拖拽代理必须保留超椭圆形状，不得回落到默认矩形代理');
    expect(superellipse!.borderRadius, BorderRadius.circular(AppRadius.md));
    expect(superellipse.side.color, ctx.colorScheme.shellBorder);
    expect(plate?.color, ctx.colorScheme.contentSurfaceRaised);

    final rectangular = proxies.any((proxy) => proxy.shape == null);
    final defaultProxy = proxies.isEmpty
        ? '框架默认 elevation Material 代理 0 处'
        : '拖拽代理 Material shape=${proxies.map((proxy) => proxy.shape?.runtimeType.toString() ?? 'null(矩形默认)').join(',')}'
              '，elevation=${proxies.map((proxy) => proxy.elevation).join(',')}';
    ctx.recordDefect(
      'A-09',
      violated: rectangular || proxies.isNotEmpty,
      detail:
          '$defaultProxy；超椭圆浮起表面 ${shape?.runtimeType.toString() ?? 'null'}'
          '（${describeColor(plate?.color)}）',
    );
    expect(tester.takeException(), isNull);
  });

  await gesture.up();
  await tester.pumpAndSettle();
  expect(workspaceTabDragActive.value, isFalse);
}

/// 暗色 Tooltip：气泡必须走主题壳层表面，暗色下不得是默认白底（不变式 ③）。
Future<void> _auditTooltip(AuditContext ctx) async {
  final tester = ctx.tester;
  final record = _auditRecord(const ['One', 'Two', 'Three']);
  addTearDown(() => tester.pumpWidget(const SizedBox()));

  await ctx.step(AuditState.hover.id, () async {
    await ctx.pumpApp(
      ctx.app(
        home: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(height: 520, child: _auditTabList(record)),
        ),
      ),
    );

    final button = find.byKey(const ValueKey('vertical-tab-settings'));
    expect(button, findsOneWidget, reason: '侧栏左下角应渲染设置入口');
    final center = tester.getCenter(button);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: center);
    await tester.pump();
    await gesture.moveTo(center);
    await tester.pump(
      AppMotion.tooltipWait + const Duration(milliseconds: 400),
    );
    await tester.pumpAndSettle();

    final message = find.text('Settings', findRichText: true);
    expect(message, findsWidgets, reason: '悬停后应出现 Tooltip 气泡');
    final bubble = find
        .ancestor(of: message.first, matching: find.byType(DecoratedBox))
        .first;
    final decoration = tester.widget<DecoratedBox>(bubble).decoration;
    final rect = ctx.rectOf(bubble);
    final box = decoration is BoxDecoration ? decoration : null;
    final surface = decoration is ShapeDecoration ? decoration : null;
    final bubbleColor = box?.color ?? surface?.color;
    final shape = surface?.shape;
    final superellipse = shape is RoundedSuperellipseBorder ? shape : null;
    ctx.record('tooltipDecoration', decoration.runtimeType.toString());
    ctx.record('tooltipRect', describeRect(rect));
    ctx.record('tooltipColor', describeColor(bubbleColor));
    ctx.record('tooltipShape', shape?.runtimeType.toString() ?? 'null');
    ctx.record(
      'tooltipBorderRadius',
      (box?.borderRadius ?? superellipse?.borderRadius)?.toString(),
    );
    ctx.record(
      'tooltipSampledColor',
      describeColor(
        await ctx.sampleColor(Offset(rect.center.dx, rect.top + 2)),
      ),
    );

    // 不变式：气泡落在视口内，圆角是超椭圆而不是框架默认的圆弧圆角。
    expect(rect.top, greaterThanOrEqualTo(0));
    expect(rect.bottom, lessThanOrEqualTo(ctx.viewport.size.height));
    expect(
      superellipse,
      isNotNull,
      reason: 'Tooltip 气泡圆角必须是超椭圆（design-spec §4 ③）',
    );
    expect(superellipse!.side.color, ctx.colorScheme.shellBorder);

    final scheme = ctx.colorScheme;
    final shellTokens = <Color>{
      scheme.contentSurfaceHigh,
      scheme.contentSurfaceRaised,
      scheme.shellSurface,
    };
    final usesShellToken =
        bubbleColor != null && shellTokens.contains(bubbleColor);
    final lightInDark =
        ctx.brightness == Brightness.dark &&
        (bubbleColor?.computeLuminance() ?? 0) > 0.5;
    ctx.recordDefect(
      'D-04',
      violated: !usesShellToken || lightInDark,
      detail:
          '气泡底色 ${describeColor(bubbleColor)}'
          '（${ctx.brightness.name}，圆角 ${shape?.runtimeType.toString() ?? box?.borderRadius}）',
    );

    await gesture.removePointer();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}

/// 审计清单：追加条目即可扩大覆盖面。
const designAuditManifest = <AuditEntry>[
  AuditEntry(
    id: 'comic-details',
    title: '漫画详情 loading / loaded 布局帧',
    file: 'lib/features/comic_details/comic_page.dart',
    defectIds: <String>['D-02'],
    states: <AuditState>[AuditState.loading, AuditState.loaded],
    viewports: <AuditViewport>[AuditViewport.compact, AuditViewport.wide],
    run: _auditComicDetails,
  ),
  AuditEntry(
    id: 'sidebar-vertical-tabs',
    title: '侧栏悬浮面板 + 竖向标签列表',
    file: 'lib/components/bookshelf_workspace.dart',
    defectIds: <String>['D-01'],
    states: <AuditState>[AuditState.pinned],
    // compact 下侧栏是覆盖层，面板外是 ModalBarrier 遮罩而非窗口底色，
    // 与 D-01 的原生壳层缝隙不是同一现象，只在宽视口采样。
    viewports: <AuditViewport>[AuditViewport.wide],
    run: _auditSidebar,
  ),
  AuditEntry(
    id: 'vertical-tab-drag-proxy',
    title: '竖向标签拖拽代理',
    file: 'lib/app_shell/workspace/vertical_tab_list.dart',
    defectIds: <String>['D-03'],
    states: <AuditState>[AuditState.dragging],
    viewports: <AuditViewport>[AuditViewport.compact, AuditViewport.wide],
    run: _auditDragProxy,
  ),
  AuditEntry(
    id: 'horizontal-tab-drag-proxy',
    title: '横向标签条拖拽代理',
    file: 'lib/app_shell/workspace/workspace_tab_strip.dart',
    defectIds: <String>['A-09'],
    states: <AuditState>[AuditState.dragging],
    viewports: <AuditViewport>[AuditViewport.compact, AuditViewport.wide],
    run: _auditHorizontalTabDragProxy,
  ),
  AuditEntry(
    id: 'tooltip',
    title: '侧栏图标 Tooltip 气泡',
    file: 'lib/main.dart',
    defectIds: <String>['D-04'],
    states: <AuditState>[AuditState.hover],
    viewports: <AuditViewport>[AuditViewport.compact, AuditViewport.wide],
    run: _auditTooltip,
  ),
];
