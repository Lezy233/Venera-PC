import 'package:flutter/material.dart';
import 'package:venera_next/components/panel_host.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/theme.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/routing/app_navigation.dart';
import 'package:venera_next/foundation/app_page_route.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/translations.dart';

class PopUpWidget<T> extends PopupRoute<T> {
  PopUpWidget(this.widget, {this.onDispose, this.canDismiss});

  final Widget widget;
  final VoidCallback? onDispose;
  final bool Function()? canDismiss;

  @override
  void dispose() {
    try {
      onDispose?.call();
    } finally {
      super.dispose();
    }
  }

  @override
  Color? get barrierColor {
    // The barrier builds once the route is attached, so the navigator's
    // context carries the theme the panel dims the page with.
    final navigator = this.navigator;
    return navigator == null ? null : appBarrierColor(navigator.context);
  }

  @override
  bool get barrierDismissible => canDismiss?.call() ?? true;

  @override
  RoutePopDisposition get popDisposition => canDismiss?.call() == false
      ? RoutePopDisposition.doNotPop
      : super.popDisposition;

  @override
  String? get barrierLabel => "exit";

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    var height = MediaQuery.of(context).size.height * 0.9;
    bool showPopUp = MediaQuery.of(context).size.width > 500;
    Widget body = PopupIndicatorWidget(
      route: this,
      child: Container(
        // The page inside owns the panel surface, so the dark-mode edge
        // highlight paints over it (`design-spec.md` §2.4) with the 1px shell
        // hairline instead of a white glow.
        decoration: showPopUp ? appSurface(radius: AppRadius.lg) : null,
        foregroundDecoration: showPopUp && context.isDarkMode
            ? appSurface(
                radius: AppRadius.lg,
                side: BorderSide(
                  color: context.colorScheme.shellBorder,
                  width: AppSizes.hairline,
                ),
              )
            : null,
        clipBehavior: showPopUp ? Clip.antiAlias : Clip.none,
        width: showPopUp ? 500 : double.infinity,
        height: showPopUp ? height : double.infinity,
        child: ClipRect(
          child: Navigator(
            onGenerateRoute: (settings) =>
                MaterialPageRoute(builder: (context) => widget),
          ),
        ),
      ),
    );
    if (App.isIOS) {
      body = IOSBackGestureDetector(
        enabledCallback: () => popDisposition != RoutePopDisposition.doNotPop,
        gestureWidth: 20.0,
        onStartPopGesture: () =>
            IOSBackGestureController(controller!, navigator!, route: this),
        child: body,
      );
    }
    if (showPopUp) {
      return MediaQuery.removePadding(
        removeTop: true,
        context: context,
        child: Center(child: body),
      );
    }
    return body;
  }

  @override
  Duration get transitionDuration => const Duration(milliseconds: 350);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: animation.drive(
        Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.ease)),
      ),
      child: child,
    );
  }
}

class PopupIndicatorWidget extends InheritedWidget {
  const PopupIndicatorWidget({super.key, required super.child, this.route});

  final ModalRoute<dynamic>? route;

  @override
  bool updateShouldNotify(covariant PopupIndicatorWidget oldWidget) =>
      !identical(route, oldWidget.route);

  static PopupIndicatorWidget? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<PopupIndicatorWidget>();
  }
}

Future<T> showPopUpWidget<T>(BuildContext context, Widget widget) async {
  return await Navigator.of(
    context,
    rootNavigator: true,
  ).push(PopUpWidget(widget));
}

class PopUpWidgetScaffold extends StatefulWidget {
  const PopUpWidgetScaffold({
    required this.title,
    required this.body,
    this.tailing,
    this.onBack,
    super.key,
  });

  final Widget body;
  final List<Widget>? tailing;
  final String title;
  final VoidCallback? onBack;

  @override
  State<PopUpWidgetScaffold> createState() => _PopUpWidgetScaffoldState();
}

class _PopUpWidgetScaffoldState extends State<PopUpWidgetScaffold> {
  bool top = true;

  @override
  Widget build(BuildContext context) {
    if (PanelHostScope.isPanelEntry(context)) {
      return _buildPanelEntry(context);
    }
    return Material(
      child: Column(
        children: [
          Container(
            height: 56 + context.padding.top,
            padding: EdgeInsets.only(top: context.padding.top),
            width: double.infinity,
            decoration: BoxDecoration(
              color: top
                  ? null
                  : Theme.of(context).colorScheme.surfaceTint.withAlpha(20),
            ),
            child: Row(
              children: [
                const SizedBox(width: 8),
                Tooltip(
                  message: "Back".tl,
                  child: IconButton(
                    icon: const Icon(Icons.arrow_back_sharp),
                    onPressed:
                        widget.onBack ??
                        () => context.canPop()
                            ? context.pop()
                            : appNavigation.pop(),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Text(
                    widget.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (widget.tailing != null) ...widget.tailing!,
                const SizedBox(width: 8),
              ],
            ),
          ),
          NotificationListener<ScrollNotification>(
            onNotification: (notifications) {
              if (notifications.metrics.axisDirection != AxisDirection.down) {
                return false;
              }
              if (notifications.metrics.pixels ==
                      notifications.metrics.minScrollExtent &&
                  !top) {
                setState(() {
                  top = true;
                });
              } else if (notifications.metrics.pixels !=
                      notifications.metrics.minScrollExtent &&
                  top) {
                setState(() {
                  top = false;
                });
              }
              return false;
            },
            child: MediaQuery.removePadding(
              removeTop: true,
              context: context,
              child: Expanded(child: widget.body),
            ),
          ),
          SizedBox(
            height:
                MediaQuery.of(context).viewInsets.bottom -
                        0.05 * MediaQuery.of(context).size.height >
                    0
                ? MediaQuery.of(context).viewInsets.bottom -
                      0.05 * MediaQuery.of(context).size.height
                : 0,
          ),
        ],
      ),
    );
  }

  /// Floating settings panels own the title bar and the close action, so a
  /// page hosted there keeps only its body and its own actions. The panel
  /// viewport also owns the scroll bar, which must stay on its edge.
  /// See `design-spec.md` §4, §7.2.
  Widget _buildPanelEntry(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.tailing != null)
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: widget.tailing!,
            ),
          ),
        Flexible(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: widget.body,
          ),
        ),
      ],
    );
  }
}
