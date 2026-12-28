import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/rendering.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/extensions.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/widget_utils.dart';
import 'package:venera_next/components/floating_nav_scope.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:window_manager/window_manager.dart';

import 'effects.dart';
import 'gesture.dart';
import 'scroll.dart';

/// Stacks a page header's interactive row above a window-drag background.
///
/// The [DragToMoveArea] fills the whole band, so every blank area drags the
/// window, while the row above is hit-tested first and keeps priority for
/// buttons, clickable titles and text fields (`design-spec.md` §4, §7.1).
///
/// The row is laid out inside the width the folded floating nav capsule
/// leaves, so title, page-owned leading buttons and actions all start after
/// the yield and stay on the capsule's row. Hosts without a capsule (expanded
/// sidebar, hover preview, top tab bar, immersive reading) yield nothing and
/// keep their current leading edge.
Widget _headerBand(BuildContext context, Widget row) {
  return Stack(
    fit: StackFit.expand,
    children: [
      const DragToMoveArea(
        key: FloatingNavScope.headerDragAreaKey,
        child: SizedBox.expand(),
      ),
      FloatingNavLeadingYield(
        key: FloatingNavScope.headerInsetKey,
        inset: FloatingNavScope.headerLeadingInsetOf(context),
        child: row,
      ),
    ],
  );
}

class Appbar extends StatefulWidget implements PreferredSizeWidget {
  const Appbar({
    required this.title,
    this.leading,
    this.actions,
    this.backgroundColor,
    this.style = AppbarStyle.blur,
    super.key,
  });

  final Widget title;

  final Widget? leading;

  final List<Widget>? actions;

  final Color? backgroundColor;

  final AppbarStyle style;

  @override
  State<Appbar> createState() => _AppbarState();

  @override
  Size get preferredSize => const Size.fromHeight(56);
}

class _AppbarState extends State<Appbar> {
  ScrollNotificationObserverState? _scrollNotificationObserver;
  bool _scrolledUnder = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _scrollNotificationObserver?.removeListener(_handleScrollNotification);
    _scrollNotificationObserver = ScrollNotificationObserver.maybeOf(context);
    _scrollNotificationObserver?.addListener(_handleScrollNotification);
  }

  @override
  void dispose() {
    if (_scrollNotificationObserver != null) {
      _scrollNotificationObserver!.removeListener(_handleScrollNotification);
      _scrollNotificationObserver = null;
    }
    super.dispose();
  }

  void _handleScrollNotification(ScrollNotification notification) {
    if (notification is ScrollUpdateNotification &&
        defaultScrollNotificationPredicate(notification)) {
      final bool oldScrolledUnder = _scrolledUnder;
      final ScrollMetrics metrics = notification.metrics;
      switch (metrics.axisDirection) {
        case AxisDirection.up:
          // Scroll view is reversed
          _scrolledUnder = metrics.extentAfter > 0;
        case AxisDirection.down:
          _scrolledUnder = metrics.extentBefore > 0;
        case AxisDirection.right:
        case AxisDirection.left:
          // Scrolled under is only supported in the vertical axis, and should
          // not be altered based on horizontal notifications of the same
          // predicate since it could be a 2D scroller.
          break;
      }

      if (_scrolledUnder != oldScrolledUnder) {
        setState(() {
          // React to a change in MaterialState.scrolledUnder
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    var content = Container(
      decoration: BoxDecoration(
        color:
            widget.backgroundColor ??
            context.colorScheme.surface.toOpacity(0.86),
      ),
      height: _kAppBarHeight + context.padding.top,
      child: _headerBand(
        context,
        Row(
          children: [
            const SizedBox(width: 8),
            // The desktop workspace shell already renders back/forward for its
            // page area, so the page keeps the slot empty instead of a second
            // back action. Compact and modal pages still get this one.
            // See `design-spec.md` §7.1.
            widget.leading ??
                (shellProvidesPageBack(context)
                    ? const SizedBox.shrink()
                    : Tooltip(
                        message: "Back".tl,
                        child: IconButton(
                          icon: const Icon(Icons.arrow_back),
                          onPressed: () => Navigator.maybePop(context),
                        ),
                      )),
            const SizedBox(width: 16),
            Expanded(
              // The title shrink-wraps, so the rest of the band stays a blank
              // window-drag area and a clickable title keeps its own hit box.
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: DefaultTextStyle(
                  style: DefaultTextStyle.of(
                    context,
                  ).style.copyWith(fontSize: 20),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  child: widget.title,
                ),
              ),
            ),
            ...?widget.actions,
            const SizedBox(width: 8),
          ],
        ).paddingTop(context.padding.top),
      ),
    );
    if (widget.style == AppbarStyle.shadow) {
      // Flat bar (`design-spec.md` §2.4): content scrolled under it is
      // separated by a 1px shell hairline, not by an elevation shadow.
      return Material(
        color: context.colorScheme.surface,
        elevation: 0,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: _scrolledUnder
                ? Border(
                    bottom: BorderSide(
                      color: context.colorScheme.shellBorder,
                      width: AppSizes.hairline,
                    ),
                  )
                : null,
          ),
          child: content,
        ),
      );
    } else {
      return BlurEffect(
        blur: _scrolledUnder ? 15 : 0,
        // Full-width app bar surface: no corner to round.
        borderRadius: BorderRadius.zero,
        child: content,
      );
    }
  }
}

enum AppbarStyle { blur, shadow }

class SliverAppbar extends StatelessWidget {
  const SliverAppbar({
    super.key,
    required this.title,
    this.leading,
    this.actions,
    this.radius = 0,
    this.style = AppbarStyle.blur,
  });

  final Widget? leading;

  final Widget title;

  final List<Widget>? actions;

  final double radius;

  final AppbarStyle style;

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _MySliverAppBarDelegate(
        leading: leading,
        title: title,
        actions: actions,
        topPadding: MediaQuery.of(context).padding.top,
        radius: radius,
        style: style,
      ),
    );
  }
}

const _kAppBarHeight = 52.0;

class _MySliverAppBarDelegate extends SliverPersistentHeaderDelegate {
  final Widget? leading;

  final Widget title;

  final List<Widget>? actions;

  final double topPadding;

  final double radius;

  final AppbarStyle style;

  _MySliverAppBarDelegate({
    this.leading,
    required this.title,
    this.actions,
    required this.topPadding,
    this.radius = 0,
    this.style = AppbarStyle.blur,
  });

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    var body = _headerBand(
      context,
      Row(
        children: [
          const SizedBox(width: 8),
          // A page inside the desktop workspace shell keeps the slot empty: the
          // shell's own back/forward is the one back action for the page area.
          // See `design-spec.md` §7.1.
          leading ??
              (Navigator.of(context).canPop() && !shellProvidesPageBack(context)
                  ? Tooltip(
                      message: "Back".tl,
                      child: IconButton(
                        icon: const Icon(Icons.arrow_back),
                        onPressed: () => Navigator.maybePop(context),
                      ),
                    )
                  : const SizedBox()),
          const SizedBox(width: 16),
          Expanded(
            // The title shrink-wraps, so the rest of the band stays a blank
            // window-drag area and a clickable title keeps its own hit box.
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: DefaultTextStyle(
                style: DefaultTextStyle.of(
                  context,
                ).style.copyWith(fontSize: 20),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                child: title,
              ),
            ),
          ),
          ...?actions,
          const SizedBox(width: 8),
        ],
      ).paddingTop(topPadding),
    );

    if (style == AppbarStyle.blur) {
      return SizedBox.expand(
        child: BlurEffect(
          blur: 15,
          // Follow the bar's own corner (`radius` defaults to a square bar).
          borderRadius: BorderRadius.circular(radius),
          child: Material(
            color: context.colorScheme.surface.toOpacity(0.86),
            elevation: 0,
            shape: appSuperellipse(radius: radius),
            child: body,
          ),
        ),
      );
    } else {
      // Flat bar (`design-spec.md` §2.4): once the header pins over scrolled
      // content a 1px shell hairline marks the boundary instead of a shadow.
      return SizedBox.expand(
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: shrinkOffset == 0
                ? null
                : Border(
                    bottom: BorderSide(
                      color: context.colorScheme.shellBorder,
                      width: AppSizes.hairline,
                    ),
                  ),
          ),
          child: Material(
            color: context.colorScheme.surface,
            elevation: 0,
            shape: appSuperellipse(radius: radius),
            child: body,
          ),
        ),
      );
    }
  }

  @override
  double get maxExtent => _kAppBarHeight + topPadding;

  @override
  double get minExtent => _kAppBarHeight + topPadding;

  @override
  bool shouldRebuild(SliverPersistentHeaderDelegate oldDelegate) {
    return oldDelegate is! _MySliverAppBarDelegate ||
        leading != oldDelegate.leading ||
        title != oldDelegate.title ||
        actions != oldDelegate.actions ||
        topPadding != oldDelegate.topPadding ||
        radius != oldDelegate.radius ||
        style != oldDelegate.style;
  }
}

class AppTabBar extends StatefulWidget {
  const AppTabBar({
    super.key,
    this.controller,
    required this.tabs,
    this.actionButton,
    this.withUnderLine = true,
    this.avoidFloatingNav = false,
  });

  final TabController? controller;

  final List<Tab> tabs;

  final Widget? actionButton;

  final bool withUnderLine;

  /// Whether this strip is the page's own top row, sharing the folded floating
  /// nav capsule's band (`design-spec.md` §4). A page whose first row is a tab
  /// bar sets this so its first tab is not covered by the capsule; the strip
  /// scrolls, so it always gives up the capsule's width.
  final bool avoidFloatingNav;

  @override
  State<AppTabBar> createState() => _AppTabBarState();
}

class _AppTabBarState extends State<AppTabBar> {
  TabController? _controller;
  Animation<double>? _animation;
  bool _active = true;
  bool _restoredIndex = false;
  Object? _pendingCenter;

  late List<GlobalKey> keys;

  static const _kTabHeight = 48.0;

  static const tabPadding = EdgeInsets.symmetric(horizontal: 6, vertical: 6);

  static const tabRadius = 8.0;

  _IndicatorPainter? painter;

  var scrollController = ScrollController();

  var tabBarKey = GlobalKey();

  var offsets = <double>[];

  @override
  void initState() {
    keys = widget.tabs.map((e) => GlobalKey()).toList();
    super.initState();
  }

  @override
  void dispose() {
    _pendingCenter = null;
    _animation?.removeListener(onTabChanged);
    scrollController.dispose();
    super.dispose();
  }

  @override
  void deactivate() {
    _active = false;
    _pendingCenter = null;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _active = true;
    _scheduleCenter();
  }

  void _bindController() {
    final next = widget.controller ?? DefaultTabController.of(context);
    if (identical(next, _controller)) return;
    _animation?.removeListener(onTabChanged);
    _pendingCenter = null;
    _controller = next;
    _animation = next.animation;
    previousIndex = null;
    offsets = [];
    _animation?.addListener(onTabChanged);
  }

  PageStorageBucket get bucket => PageStorage.of(context);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindController();
    if (!_restoredIndex) {
      _restoredIndex = true;
      final prevIndex = bucket.readState(context);
      if (prevIndex is int &&
          prevIndex != _controller!.index &&
          prevIndex >= 0 &&
          prevIndex < widget.tabs.length &&
          prevIndex < _controller!.length) {
        _controller!.index = prevIndex;
      }
    }
    initPainter();
    _scheduleCenter();
  }

  @override
  void didUpdateWidget(covariant AppTabBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (keys.length > widget.tabs.length) {
      keys.removeRange(widget.tabs.length, keys.length);
    }
    while (keys.length < widget.tabs.length) {
      keys.add(GlobalKey());
    }
    if (widget.controller != oldWidget.controller) {
      _bindController();
      initPainter();
      _scheduleCenter();
    }
  }

  void initPainter() {
    var old = painter;
    painter = _IndicatorPainter(
      controller: _controller!,
      color: context.colorScheme.primary,
      padding: tabPadding,
      radius: tabRadius,
    );
    if (old != null &&
        identical(old.controller, _controller) &&
        old.offsets != null &&
        old.itemHeight != null) {
      painter!.update(old.offsets!, old.itemHeight!);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation ?? _controller!,
      builder: buildTabBar,
    );
  }

  void _tabLayoutCallback(List<double> offsets, double itemHeight) {
    final changed = !listEquals(this.offsets, offsets);
    painter!.update(offsets, itemHeight);
    this.offsets = offsets;
    if (changed) _scheduleCenter();
  }

  void _scheduleCenter() {
    if (!_active || !mounted) return;
    final request = Object();
    final owner = _controller;
    _pendingCenter = request;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted ||
          !_active ||
          !identical(request, _pendingCenter) ||
          !identical(owner, _controller)) {
        return;
      }
      _pendingCenter = null;
      updateScrollOffset(owner!.index);
    });
  }

  Widget buildTabBar(BuildContext context, Widget? _) {
    var child = SmoothScrollProvider(
      controller: scrollController,
      builder: (context, controller, physics) {
        return SingleChildScrollView(
          key: const PageStorageKey('scroll'),
          scrollDirection: Axis.horizontal,
          padding: EdgeInsets.zero,
          controller: controller,
          physics: physics is BouncingScrollPhysics
              ? const ClampingScrollPhysics()
              : physics,
          child: CustomPaint(
            painter: painter,
            child: _TabRow(
              callback: _tabLayoutCallback,
              children: List.generate(widget.tabs.length, buildTab)
                ..addIfNotNull(widget.actionButton?.padding(tabPadding)),
            ),
          ).paddingHorizontal(4),
        );
      },
    );
    return Container(
      key: tabBarKey,
      height: _kTabHeight,
      width: double.infinity,
      decoration: widget.withUnderLine
          ? BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: context.colorScheme.outlineVariant,
                  width: 0.6,
                ),
              ),
            )
          : null,
      child: widget.tabs.isEmpty
          ? const SizedBox()
          : Padding(
              // Only a page-level strip yields: the container keeps its own
              // full-width surface and divider, and the scrolling row inside
              // starts after the capsule.
              padding: EdgeInsetsDirectional.only(
                start: widget.avoidFloatingNav
                    ? FloatingNavScope.headerLeadingInsetOf(context)
                    : 0,
              ),
              child: child,
            ),
    );
  }

  int? previousIndex;

  void onTabChanged() {
    if (!mounted || !_active) return;
    final int i = _controller!.index;
    if (i == previousIndex) {
      return;
    }
    _scheduleCenter();
    previousIndex = i;
    bucket.writeState(context, i);
  }

  void updateScrollOffset(int i) {
    if (i < 0 ||
        i >= widget.tabs.length ||
        i + 1 >= offsets.length ||
        scrollController.positions.length != 1 ||
        !scrollController.position.hasContentDimensions) {
      return;
    }
    // try to scroll to center the tab
    final tabBarBox = tabBarKey.currentContext?.findRenderObject();
    if (tabBarBox is! RenderBox || !tabBarBox.hasSize) return;
    final double tabLeft = offsets[i];
    final double tabRight = offsets[i + 1];
    final double tabWidth = tabRight - tabLeft;
    final double tabCenter = tabLeft + tabWidth / 2;
    final double tabBarWidth = tabBarBox.size.width;
    double scrollOffset = tabCenter - tabBarWidth / 2;
    scrollOffset = scrollOffset.clamp(
      0.0,
      scrollController.position.maxScrollExtent,
    );
    if (scrollOffset == scrollController.offset) return;
    scrollController.animateTo(
      scrollOffset,
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeInOut,
    );
  }

  void onTabClicked(int i) {
    _controller!.animateTo(i);
  }

  Widget buildTab(int i) {
    return ClickInkWell(
      onTap: () => onTabClicked(i),
      customBorder: appSuperellipse(radius: tabRadius),
      child: KeyedSubtree(
        key: keys[i],
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: DefaultTextStyle(
            style: DefaultTextStyle.of(context).style.copyWith(
              color: i == _animation?.value.round()
                  ? context.colorScheme.primary
                  : context.colorScheme.onSurface,
              fontWeight: FontWeight.w500,
            ),
            child: widget.tabs[i],
          ),
        ),
      ),
    ).padding(tabPadding);
  }
}

typedef _TabRenderCallback =
    void Function(List<double> offsets, double itemHeight);

class _TabRow extends Row {
  const _TabRow({required this.callback, required super.children});

  final _TabRenderCallback callback;

  @override
  RenderFlex createRenderObject(BuildContext context) {
    return _RenderTabFlex(
      direction: Axis.horizontal,
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.start,
      crossAxisAlignment: CrossAxisAlignment.center,
      textDirection: Directionality.of(context),
      verticalDirection: VerticalDirection.down,
      callback: callback,
    );
  }

  @override
  void updateRenderObject(BuildContext context, _RenderTabFlex renderObject) {
    super.updateRenderObject(context, renderObject);
    renderObject.callback = callback;
  }
}

class _RenderTabFlex extends RenderFlex {
  _RenderTabFlex({
    required super.direction,
    required super.mainAxisSize,
    required super.mainAxisAlignment,
    required super.crossAxisAlignment,
    required TextDirection super.textDirection,
    required super.verticalDirection,
    required this.callback,
  });

  _TabRenderCallback callback;

  @override
  void performLayout() {
    super.performLayout();
    RenderBox? child = firstChild;
    final List<double> xOffsets = <double>[];
    while (child != null) {
      final FlexParentData childParentData =
          child.parentData! as FlexParentData;
      xOffsets.add(childParentData.offset.dx);
      assert(child.parentData == childParentData);
      child = childParentData.nextSibling;
    }
    xOffsets.add(size.width);
    callback(xOffsets, firstChild!.size.height);
  }
}

class _IndicatorPainter extends CustomPainter {
  _IndicatorPainter({
    required this.controller,
    required this.color,
    required this.padding,
    this.radius = 4.0,
  }) : super(repaint: controller.animation);

  final TabController controller;
  final Color color;
  final EdgeInsets padding;
  final double radius;

  List<double>? offsets;
  double? itemHeight;
  Rect? _currentRect;

  void update(List<double> offsets, double itemHeight) {
    this.offsets = offsets;
    this.itemHeight = itemHeight;
  }

  int get maxTabIndex => offsets!.length - 2;

  Rect indicatorRect(Size tabBarSize, int tabIndex) {
    assert(offsets != null);
    assert(offsets!.isNotEmpty);
    assert(tabIndex >= 0);
    assert(tabIndex <= maxTabIndex);
    var (tabLeft, tabRight) = (offsets![tabIndex], offsets![tabIndex + 1]);

    const horizontalPadding = 12.0;

    var rect = Rect.fromLTWH(
      tabLeft + padding.left + horizontalPadding,
      _AppTabBarState._kTabHeight - 3.6,
      tabRight - tabLeft - padding.horizontal - horizontalPadding * 2,
      3,
    );

    return rect;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (offsets == null || itemHeight == null) {
      return;
    }
    final double index = controller.index.toDouble();
    final double value = controller.animation!.value;
    final bool ltr = index > value;
    final int from = (ltr ? value.floor() : value.ceil()).clamp(0, maxTabIndex);
    final int to = (ltr ? from + 1 : from - 1).clamp(0, maxTabIndex);
    final Rect fromRect = indicatorRect(size, from);
    final Rect toRect = indicatorRect(size, to);
    _currentRect = Rect.lerp(fromRect, toRect, (value - from).abs());
    final Paint paint = Paint()..color = color;
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(radius)),
    );
    shape.paintInterior(canvas, _currentRect!, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) {
    return oldDelegate is! _IndicatorPainter ||
        controller != oldDelegate.controller ||
        color != oldDelegate.color ||
        padding != oldDelegate.padding ||
        radius != oldDelegate.radius;
  }
}

class TabViewBody extends StatefulWidget {
  /// Create a tab view body, which will show the child at the current tab index.
  const TabViewBody({super.key, required this.children, this.controller});

  final List<Widget> children;

  final TabController? controller;

  @override
  State<TabViewBody> createState() => _TabViewBodyState();
}

class _TabViewBodyState extends State<TabViewBody> {
  TabController? _controller;
  bool _active = true;

  int _currentIndex = 0;

  void updateIndex() {
    if (mounted && _active && _controller!.index != _currentIndex) {
      setState(() {
        _currentIndex = _controller!.index;
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _bindController();
  }

  void _bindController() {
    final next = widget.controller ?? DefaultTabController.of(context);
    if (!identical(next, _controller)) {
      _controller?.removeListener(updateIndex);
      _controller = next;
      next.addListener(updateIndex);
    }
    _currentIndex = next.index;
  }

  @override
  void didUpdateWidget(covariant TabViewBody oldWidget) {
    super.didUpdateWidget(oldWidget);
    _bindController();
  }

  @override
  void deactivate() {
    _active = false;
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    _active = true;
    _currentIndex = _controller!.index;
  }

  @override
  void dispose() {
    _controller?.removeListener(updateIndex);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return widget.children.isEmpty
        ? const SizedBox.shrink()
        : widget.children[_currentIndex];
  }
}

class SearchBarController {
  _SearchBarMixin? _state;

  final void Function(String text)? onSearch;

  String currentText;

  void setText(String text) {
    _state?.setText(text);
  }

  String get text => _state?.getText() ?? '';

  set text(String text) {
    setText(text);
  }

  SearchBarController({this.onSearch, this.currentText = ''});
}

abstract mixin class _SearchBarMixin {
  void setText(String text);

  String getText();
}

/// Each field owns its editing resource; an external controller targets only
/// its latest attached field. Retiring an older field cannot detach a newer one.
mixin _SearchBarBinding<W extends StatefulWidget> on State<W>
    implements _SearchBarMixin {
  late final TextEditingController _editingController;
  late SearchBarController _controller;
  SearchBarController get searchController;

  @override
  void initState() {
    super.initState();
    _controller = searchController;
    _editingController = TextEditingController(text: _controller.currentText);
    _controller._state = this;
  }

  @override
  void didUpdateWidget(covariant W oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = searchController;
    if (identical(next, _controller)) return;
    if (identical(_controller._state, this)) _controller._state = null;
    _controller = next;
    _editingController.text = next.currentText;
    next._state = this;
  }

  @override
  void dispose() {
    if (identical(_controller._state, this)) _controller._state = null;
    _editingController.dispose();
    super.dispose();
  }

  @override
  void setText(String text) => _editingController.text = text;

  @override
  String getText() => _editingController.text;
}

class SliverSearchBar extends StatefulWidget {
  const SliverSearchBar({
    super.key,
    required this.controller,
    this.onChanged,
    this.action,
    this.focusNode,
  });

  final SearchBarController controller;

  final void Function(String)? onChanged;

  final Widget? action;

  final FocusNode? focusNode;

  @override
  State<SliverSearchBar> createState() => _SliverSearchBarState();
}

class _SliverSearchBarState extends State<SliverSearchBar>
    with _SearchBarBinding<SliverSearchBar> {
  @override
  SearchBarController get searchController => widget.controller;

  @override
  Widget build(BuildContext context) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _SliverSearchBarDelegate(
        editingController: _editingController,
        controller: _controller,
        topPadding: MediaQuery.of(context).padding.top,
        onChanged: widget.onChanged,
        action: widget.action,
        focusNode: widget.focusNode,
      ),
    );
  }
}

class _SliverSearchBarDelegate extends SliverPersistentHeaderDelegate {
  final TextEditingController editingController;

  final SearchBarController controller;

  final double topPadding;

  final void Function(String)? onChanged;

  final Widget? action;

  final FocusNode? focusNode;

  const _SliverSearchBarDelegate({
    required this.editingController,
    required this.controller,
    required this.topPadding,
    this.onChanged,
    this.action,
    this.focusNode,
  });

  static const _kAppBarHeight = 52.0;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Container(
      height: _kAppBarHeight + topPadding,
      width: double.infinity,
      padding: EdgeInsets.only(top: topPadding),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: _headerBand(
        context,
        Row(
          children: [
            const SizedBox(width: 8),
            // A page inside the desktop workspace shell keeps the slot empty:
            // the shell owns page back/forward (`design-spec.md` §7.1).
            if (!shellProvidesPageBack(context)) const BackButton(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: TextField(
                  focusNode: focusNode,
                  controller: editingController,
                  decoration: InputDecoration(
                    hintText: "Search".tl,
                    border: InputBorder.none,
                  ),
                  onSubmitted: (text) {
                    controller.onSearch?.call(text);
                  },
                  onChanged: onChanged,
                ),
              ),
            ),
            ListenableBuilder(
              listenable: editingController,
              builder: (context, child) {
                return editingController.text.isEmpty
                    ? const SizedBox()
                    : IconButton(
                        iconSize: 20,
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          editingController.clear();
                          onChanged?.call("");
                        },
                      );
              },
            ),
            ?action,
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }

  @override
  double get maxExtent => _kAppBarHeight + topPadding;

  @override
  double get minExtent => _kAppBarHeight + topPadding;

  @override
  bool shouldRebuild(covariant SliverPersistentHeaderDelegate oldDelegate) {
    return oldDelegate is! _SliverSearchBarDelegate ||
        editingController != oldDelegate.editingController ||
        controller != oldDelegate.controller ||
        topPadding != oldDelegate.topPadding ||
        onChanged != oldDelegate.onChanged ||
        action != oldDelegate.action ||
        focusNode != oldDelegate.focusNode;
  }
}

class AppSearchBar extends StatefulWidget {
  const AppSearchBar({super.key, required this.controller, this.action});

  final SearchBarController controller;

  final Widget? action;

  @override
  State<AppSearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<AppSearchBar>
    with _SearchBarBinding<AppSearchBar> {
  @override
  SearchBarController get searchController => widget.controller;

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    return Container(
      height: _kAppBarHeight + topPadding,
      width: double.infinity,
      padding: EdgeInsets.only(top: topPadding),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: _headerBand(
        context,
        Row(
          children: [
            const SizedBox(width: 8),
            // A page inside the desktop workspace shell keeps the slot empty:
            // the shell owns page back/forward (`design-spec.md` §7.1).
            if (!shellProvidesPageBack(context)) const BackButton(),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: TextField(
                  controller: _editingController,
                  decoration: InputDecoration(
                    hintText: "Search".tl,
                    border: InputBorder.none,
                  ),
                  onSubmitted: (text) {
                    _controller.onSearch?.call(text);
                  },
                ),
              ),
            ),
            ListenableBuilder(
              listenable: _editingController,
              builder: (context, child) {
                return _editingController.text.isEmpty
                    ? const SizedBox()
                    : IconButton(
                        iconSize: 20,
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _editingController.clear();
                        },
                      );
              },
            ),
            if (widget.action != null) widget.action!,
            const SizedBox(width: 8),
          ],
        ),
      ),
    );
  }
}

class TabActionButton extends StatelessWidget {
  const TabActionButton({
    super.key,
    required this.icon,
    required this.text,
    required this.onPressed,
  });

  final Icon icon;

  final String text;

  final void Function() onPressed;

  static const _kTabHeight = 46.0;

  @override
  Widget build(BuildContext context) {
    return ClickInkWell(
      onTap: onPressed,
      customBorder: appSuperellipse(radius: 8),
      child: Container(
        height: _kTabHeight,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: IconTheme(
          data: IconThemeData(size: 20, color: context.colorScheme.primary),
          child: Row(
            children: [
              icon,
              const SizedBox(width: 8),
              Text(text, style: ts.withColor(context.colorScheme.primary)),
            ],
          ),
        ),
      ),
    );
  }
}
