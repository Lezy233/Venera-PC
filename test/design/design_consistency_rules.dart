import 'design_consistency_scanner.dart';

/// Decidable design-consistency rules and the explicit allowlist of existing
/// matches (`design-spec.md` v0.12 §1, §2, §2.4, §4, §8 and the
/// `design-system/design-consistency` spec delta).
///
/// The gate deliberately does NOT clean the repository: every existing match
/// is either
///
/// * a registered `design-spec.md` exception (E-05 / E-13 / E-14),
/// * a radius that is only *fed into* a superellipse helper
///   (`appSuperellipseFrom` / `appSurface` / `appClipRRect`), or
/// * a defect logged in `doc/design-audit-2026-12-27.md` and owned by a
///   follow-up change.
///
/// New matches always fail — including a second match in a file that is
/// already allowlisted, because every allowance carries its baseline count.

/// Rules that match a single stretch of code.
final designLineRules = <DesignLineRule>[
  DesignLineRule(
    id: 'raw_circular_radius',
    description: '圆弧圆角（Radius.circular / BorderRadius.circular）',
    pattern: RegExp(r'(?:^|[^A-Za-z0-9_$])(?:BorderRadius|Radius)\.circular\('),
    hint:
        '圆角形状必须是超椭圆：改用 appSuperellipse / appSuperellipseFrom / '
        'appSurface / appClipRRect（lib/design_system/shapes.dart）。',
  ),
  DesignLineRule(
    id: 'rounded_rectangle_border',
    description: 'RoundedRectangleBorder 绘制圆弧圆角',
    pattern: RegExp(r'(?:^|[^A-Za-z0-9_$])RoundedRectangleBorder\('),
    hint: '改用 RoundedSuperellipseBorder / appSuperellipseFrom。',
  ),
  DesignLineRule(
    id: 'raw_rrect_clip',
    description: 'ClipRRect 圆角裁剪',
    pattern: RegExp(r'(?:^|[^A-Za-z0-9_$])ClipRRect\('),
    hint: '改用 appClipRRect（ClipRSuperellipse）。',
  ),
  DesignLineRule(
    id: 'elevation_shadow_nonzero',
    description: '非零 elevation（Material / PhysicalModel 默认阴影）',
    pattern: RegExp(
      r'(?:^|[^A-Za-z0-9_$])elevation:\s*[1-9][0-9]*(?:\.[0-9]+)?',
    ),
    hint:
        '默认平面（design-spec §2.4）：真正浮起的容器用 AppShadows.floating + '
        '超椭圆表面，拖拽代理用显式 proxyDecorator。',
  ),
  DesignLineRule(
    id: 'elevation_shadow_unresolved',
    description: 'elevation 取值来自变量或条件表达式',
    pattern: RegExp(r'(?:^|[^A-Za-z0-9_$])elevation:\s*[A-Za-z_$]'),
    hint: '确认阴影来源；拖拽代理不得依赖框架默认 Material elevation。',
  ),
  DesignLineRule(
    id: 'bare_black_white_color',
    description: '裸 Colors.black / Colors.white（含 black54、black12 等变体）',
    pattern: RegExp(r'(?:^|[^A-Za-z0-9_$])Colors\.(?:black|white)[0-9]{0,2}\b'),
    hint: '颜色走 ColorScheme 语义角色 / AppColorRoles（design-spec §2）。',
  ),
  DesignLineRule(
    id: 'hardcoded_color_literal',
    description: '硬编码颜色字面量 Color(0xAARRGGBB) / Color.fromARGB(字面量)',
    pattern: RegExp(
      r'(?:^|[^A-Za-z0-9_$])(?:Color\(0x[0-9A-Fa-f]{6,8}\)'
      r'|Color\.fromARGB\(\s*[0-9]'
      r'|Color\.fromRGBO\(\s*[0-9])',
    ),
    hint: '禁止硬编码颜色（design-spec §2）。',
  ),
];

/// Rules that inspect a whole constructor call.
final designCallRules = <DesignCallRule>[
  DesignCallRule(
    id: 'reorderable_missing_proxy_decorator',
    description: 'ReorderableListView 未显式 proxyDecorator（框架默认矩形 Material 代理）',
    callPattern: RegExp(
      r'(?:^|[^A-Za-z0-9_$])ReorderableListView(?:\.builder)?\(',
    ),
    requiredArguments: <String>['proxyDecorator'],
    hint:
        '提供 proxyDecorator，保留源条目的超椭圆形状与壳层表面'
        '（design-spec §4 设计一致性不变式 ③）。',
  ),
  DesignCallRule(
    id: 'reorderable_builder_missing_drag_decoration',
    description: '第三方 ReorderableBuilder 未显式拖拽代理装饰',
    callPattern: RegExp(r'(?:^|[^A-Za-z0-9_$])ReorderableBuilder<[^>]*>\('),
    requiredArguments: <String>['dragChildBoxDecoration', 'proxyDecorator'],
    hint: '显式提供 dragChildBoxDecoration / proxyDecorator。',
  ),
  DesignCallRule(
    id: 'box_decoration_border_radius',
    description: 'BoxDecoration(borderRadius:) 自行绘制圆弧圆角',
    callPattern: RegExp(r'(?:^|[^A-Za-z0-9_$])BoxDecoration\('),
    forbiddenArguments: <String>['borderRadius'],
    hint: '改用 appSurface（ShapeDecoration + 超椭圆）。',
  ),
  DesignCallRule(
    id: 'theme_missing_tooltip_theme',
    description: 'ThemeData 未设置 tooltipTheme（暗色走框架默认白底气泡）',
    callPattern: RegExp(r'(?:^|[^A-Za-z0-9_$])ThemeData\('),
    requiredArguments: <String>['tooltipTheme'],
    hint:
        '在 ThemeData 设置 tooltipTheme（壳层表面 token + 超椭圆），'
        '暗色不得出现默认白底气泡。',
  ),
];

/// Existing matches, each with the reason it is tolerated.
///
/// `maxMatches` is the recorded baseline; a file that gains a match fails the
/// gate, and a file that loses one fails the staleness test so the entry is
/// removed together with the fix. Defect ids (`D-*` / `A-*` / `N-*`) refer to
/// `doc/design-audit-2026-12-27.md`.
const designAllowances = <DesignAllowance>[
  // ---- raw_circular_radius -------------------------------------------------
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/design_system/shapes.dart',
    maxMatches: 8,
    reason:
        '超椭圆辅助函数自身：RoundedSuperellipseBorder 的 borderRadius 参数类型就是 '
        'BorderRadiusGeometry，这里是把圆弧半径转成超椭圆的唯一入口（design-spec §1）。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/app_shell/workspace/vertical_tab_list.dart',
    maxMatches: 1,
    reason:
        '标签块的 radius 变量只作为 appSuperellipseFrom / appSurface 的入参，'
        '不直接绘制圆弧。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/components/appbar.dart',
    maxMatches: 2,
    reason:
        '一处喂给 BlurEffect→appClipRRect，另一处是 RoundedSuperellipseBorder 的 '
        'borderRadius 入参，均为超椭圆绘制。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/components/button.dart',
    maxMatches: 1,
    reason: 'HoverBox.borderRadius 是 BorderRadius 类型的公共 API 默认值，最终由超椭圆辅助函数绘制。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/components/desktop_top_bar.dart',
    maxMatches: 2,
    reason: 'E-14：命令中心搜索框用 OutlineInputBorder，Flutter InputBorder 没有超椭圆变体。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/components/effects.dart',
    maxMatches: 1,
    reason: 'BlurEffect 的默认值直接传给 appClipRRect（超椭圆裁剪）。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/components/flyout.dart',
    maxMatches: 1,
    reason: '传给 BlurEffect→appClipRRect，浮层本体用 appSuperellipse。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/components/scroll.dart',
    maxMatches: 2,
    reason:
        '滚动指示器 CustomPainter 用 arcToPoint 画圆弧端头（Canvas 路径无超椭圆 API）；'
        '已登记 A-03，只登记不返工。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/components/side_bar.dart',
    maxMatches: 1,
    reason: '作为 appSurface(borderRadius:) 的入参；off-scale 16 已由 E-05 登记。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/features/comic_widgets/comic_tile.dart',
    maxMatches: 1,
    reason: 'ShapeDecoration(shape: RoundedSuperellipseBorder(...)) 的入参，仍是超椭圆。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/features/favorites/comic_reorder_page.dart',
    maxMatches: 1,
    reason: 'E-13：第三方 dragChildBoxDecoration 类型锁定为 BoxDecoration?，无法传超椭圆。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/features/favorites/local_favorites_page.dart',
    maxMatches: 1,
    reason: 'E-14：OutlineInputBorder 保留圆弧；off-scale 6 另登记为 A-04。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/features/image_favorites/image_favorites_gallery_page.dart',
    maxMatches: 3,
    reason:
        '两处是 appSuperellipseFrom 的入参；一处是 Scrollbar.radius（Flutter API 只接受 Radius）。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/features/image_favorites/image_favorites_page.dart',
    maxMatches: 1,
    reason: 'Scrollbar.radius 只接受 Radius，无超椭圆变体。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/features/reader/chapter_swipe_indicator.dart',
    maxMatches: 2,
    reason: 'RRect.fromLTRBR + drawRRect 画进度条圆角；已登记 A-02，只登记不返工。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/features/settings/keyboard_shortcuts.dart',
    maxMatches: 1,
    reason: '键位胶囊 BoxDecoration(borderRadius:) 是真实圆弧；已登记 A-01，待迁移 appSurface。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/features/settings/settings_page.dart',
    maxMatches: 1,
    reason: 'E-14：设置搜索框用 OutlineInputBorder，Flutter InputBorder 没有超椭圆变体。',
  ),
  DesignAllowance(
    ruleId: 'raw_circular_radius',
    path: 'lib/features/settings/settings_panel.dart',
    maxMatches: 1,
    reason: 'radius 变量只喂给 appSuperellipseFrom / appSurface（面板表面为超椭圆）。',
  ),

  // ---- rounded_rectangle_border -------------------------------------------
  DesignAllowance(
    ruleId: 'rounded_rectangle_border',
    path: 'lib/features/comic_details/archive_download_dialog.dart',
    maxMatches: 2,
    reason: '归档下载对话框 ExpansionTile 的 shape/collapsedShape 仍为圆弧；已登记 A-05。',
  ),

  // ---- raw_rrect_clip ------------------------------------------------------
  DesignAllowance(
    ruleId: 'raw_rrect_clip',
    path: 'lib/components/select.dart',
    maxMatches: 1,
    reason: '该 ClipRRect 未传 borderRadius，只做矩形裁剪，不产生圆弧。',
  ),

  // ---- box_decoration_border_radius ---------------------------------------
  DesignAllowance(
    ruleId: 'box_decoration_border_radius',
    path: 'lib/features/favorites/comic_reorder_page.dart',
    maxMatches: 1,
    reason: 'E-13：第三方拖拽代理类型锁定为 BoxDecoration?。',
  ),
  DesignAllowance(
    ruleId: 'box_decoration_border_radius',
    path: 'lib/features/settings/keyboard_shortcuts.dart',
    maxMatches: 1,
    reason: '键位胶囊自行绘制圆角；已登记 A-01，待迁移 appSurface。',
  ),

  // ---- elevation_shadow_nonzero -------------------------------------------
  DesignAllowance(
    ruleId: 'elevation_shadow_nonzero',
    path: 'lib/components/menu.dart',
    maxMatches: 1,
    reason: '菜单浮层 Material(elevation: 8)；已登记 A-06（应改 AppShadows.floating）。',
  ),
  DesignAllowance(
    ruleId: 'elevation_shadow_nonzero',
    path: 'lib/components/message.dart',
    maxMatches: 2,
    reason: 'Toast 的 elevation: 2；已登记 A-06。',
  ),
  DesignAllowance(
    ruleId: 'elevation_shadow_nonzero',
    path: 'lib/features/reader/brightness.dart',
    maxMatches: 1,
    reason: '阅读器亮度面板 elevation: 8；已登记 A-06。',
  ),
  DesignAllowance(
    ruleId: 'elevation_shadow_nonzero',
    path: 'lib/foundation/app_page_route.dart',
    maxMatches: 1,
    reason: '路由转场 PhysicalModel(elevation: 6)；已登记 A-06。',
  ),

  // ---- elevation_shadow_unresolved ----------------------------------------
  DesignAllowance(
    ruleId: 'elevation_shadow_unresolved',
    path: 'lib/components/appbar.dart',
    maxMatches: 2,
    reason: '滚动后条件阴影（_scrolledUnder ? 2 : 0）；已登记 A-06。',
  ),
  DesignAllowance(
    ruleId: 'elevation_shadow_unresolved',
    path: 'lib/components/gesture.dart',
    maxMatches: 1,
    reason:
        'PhysicalShape + appShapeClipper 的 hover 浮起：形状是超椭圆、阴影来自 Tween，'
        '不是框架默认矩形代理，保留。',
  ),
  DesignAllowance(
    ruleId: 'elevation_shadow_unresolved',
    path: 'lib/features/reader/chapter_navigation_button.dart',
    maxMatches: 1,
    reason: '章节导航按钮 visible ? 2 : 0 条件阴影；已登记 A-06。',
  ),

  // ---- bare_black_white_color ---------------------------------------------
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/components/async_confirm_dialog.dart',
    maxMatches: 1,
    reason: '对话框遮罩回退值 Colors.black54（DialogTheme 缺省时的兜底）；E-02/E-03 迁移范围。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/components/button.dart',
    maxMatches: 1,
    reason: '按钮 hover 阴影色 Colors.black.toOpacity(0.1)；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/components/flyout.dart',
    maxMatches: 1,
    reason: '浮层遮罩 Colors.black.toOpacity(...)；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/components/input_dialog.dart',
    maxMatches: 1,
    reason: '对话框遮罩回退值 Colors.black54；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/components/pop_up_widget.dart',
    maxMatches: 2,
    reason:
        '面板遮罩 Colors.black54（E-07 同一类别）与分隔高光 Colors.white.withAlpha(50)；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/components/select_dialog.dart',
    maxMatches: 1,
    reason: '对话框遮罩回退值 Colors.black54；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/components/side_bar.dart',
    maxMatches: 2,
    reason: '侧栏遮罩 Colors.black54 与深色阴影 Colors.white.withAlpha(50)；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/comic_details/archive_download_dialog.dart',
    maxMatches: 1,
    reason: '对话框遮罩回退值 Colors.black54；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/comic_details/comic_page.dart',
    maxMatches: 1,
    reason:
        '详情 loading 占位的 Shimmer 高亮色 Colors.white / Colors.grey.shade700；已登记 A-08。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/comic_details/favorite.dart',
    maxMatches: 2,
    reason: '收藏按钮 hover 色用 Color.lerp 压暗到 Colors.black；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/comic_widgets/comic_tile.dart',
    maxMatches: 10,
    reason: '封面图之上的角标/文字必须用纯白才可读（图片内容不属于主题表面）；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/favorites/favorite_actions.dart',
    maxMatches: 2,
    reason: '对话框遮罩回退值 Colors.black54；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/favorites/favorite_metadata_dialog.dart',
    maxMatches: 1,
    reason: '对话框遮罩回退值 Colors.black54；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/favorites/favorites_page.dart',
    maxMatches: 1,
    reason: '多选模式遮罩 Colors.black.toOpacity(0.36)；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/favorites/folder_order_dialog.dart',
    maxMatches: 1,
    reason: '对话框遮罩回退值 Colors.black54；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/reader/brightness.dart',
    maxMatches: 1,
    reason: '亮度遮罩语义就是「压暗到黑」，与主题表面无关；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/reader/eink_refresh.dart',
    maxMatches: 4,
    reason: '墨水屏硬件刷新必须纯黑/纯白（硬件语义，非主题色）；建议登记为 design-spec 例外，见 A-07。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/reader/image_selection.dart',
    maxMatches: 1,
    reason: '选区遮罩 Colors.black.withAlpha(50)；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/settings/logs.dart',
    maxMatches: 2,
    reason: '日志级别着色（白/黑高亮），属内容区历史实现；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/settings/setting_components.dart',
    maxMatches: 1,
    reason: '第三方 ReorderableBuilder 拖拽代理阴影 Colors.black12；已登记 A-10。',
  ),
  DesignAllowance(
    ruleId: 'bare_black_white_color',
    path: 'lib/features/settings/settings_panel.dart',
    maxMatches: 1,
    reason: 'E-07：面板遮罩 Colors.black54 已登记为 design-spec 例外。',
  ),

  // ---- reorderable_missing_proxy_decorator ---------------------------------
  // `lib/app_shell/workspace/vertical_tab_list.dart` used to carry D-03 (default
  // rectangular drag proxy); T7:E 1.4 fixed it with a custom `proxyDecorator`,
  // so its allowance is gone — a second `ReorderableListView` added there now
  // fails the gate.
  DesignAllowance(
    ruleId: 'reorderable_missing_proxy_decorator',
    path: 'lib/app_shell/workspace/workspace_tab_strip.dart',
    maxMatches: 1,
    reason: '横向标签条同一缺陷；已登记 A-09（1.4 审计范围）。',
  ),
  DesignAllowance(
    ruleId: 'reorderable_missing_proxy_decorator',
    path: 'lib/features/favorites/folder_order_dialog.dart',
    maxMatches: 1,
    reason: '收藏文件夹排序对话框同一缺陷；已登记 A-09。',
  ),
  DesignAllowance(
    ruleId: 'reorderable_missing_proxy_decorator',
    path: 'lib/features/settings/reader_presets.dart',
    maxMatches: 1,
    reason: '阅读模式方案排序同一缺陷；已登记 A-09。',
  ),

  // ---- theme_missing_tooltip_theme ----------------------------------------
  // `lib/main.dart` used to carry D-04 (dark tooltips fell back to the
  // framework's white bubble); T7:E 1.4 sets `tooltipTheme` from
  // `appTooltipTheme` (`lib/design_system/theme.dart`), so any new `ThemeData`
  // without a tooltip surface now fails the gate.
];
