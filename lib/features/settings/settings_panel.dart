import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:venera_next/components/panel_host.dart';
import 'package:venera_next/components/pop_up_widget.dart';
import 'package:venera_next/design_system/breakpoints.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/theme.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/navigation_admission.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/widget_utils.dart';

/// Height budget of the floating panel on non-compact windows.
/// See `design-spec.md` §4.
const double _panelMaxHeightFactor = 0.8;

/// Identifies the panel's own surface (inside the barrier and the centering),
/// so tests can measure the panel rather than the full-window route area.
const Key surfaceKey = ValueKey('settings-panel-surface');

/// Opens third-level and deeper settings in the shared floating panel.
///
/// The panel replaces page navigation for these screens: on non-compact
/// windows it floats centered (width ≤ [AppSizes.settingsPanelWidth], height
/// ≤ [_panelMaxHeightFactor] of the window); on compact windows it fills the
/// window. It carries its own title bar with a close button, closes on Escape
/// and on a barrier tap, and keeps a nested navigator so panel-internal
/// navigation never touches the shell navigation stack.
/// See `design-spec.md` §4, §7.2.
Future<T?> showSettingsPanel<T>(
  BuildContext context, {
  required String title,
  required Widget Function() builder,
}) {
  if (!NavigationAdmission.allows(context)) return Future.value();
  return Navigator.of(context, rootNavigator: true).push(
    _SettingsPanelRoute<T>(
      title: title,
      builder: builder,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.normal,
      dismissLabel: 'Close'.tl,
    ),
  );
}

class _SettingsPanelRoute<T> extends PopupRoute<T> {
  _SettingsPanelRoute({
    required this.title,
    required this.builder,
    required this.duration,
    required this.dismissLabel,
  });

  final String title;

  final Widget Function() builder;

  final Duration duration;

  final String dismissLabel;

  @override
  Duration get transitionDuration => duration;

  @override
  Color? get barrierColor {
    // The barrier builds once the route is attached, so the navigator's
    // context carries the theme the panel dims the page with.
    final navigator = this.navigator;
    return navigator == null ? null : appBarrierColor(navigator.context);
  }

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => dismissLabel;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    // The page inside the panel resolves `leaveSettings` and its pop guards
    // against the panel route through this marker, like `PopUpWidget` does.
    return PopupIndicatorWidget(
      route: this,
      child: SettingsPanel(title: title, builder: builder),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeOutCubic)),
      child: child,
    );
  }
}

/// The host of third-level settings: centered floating panel on non-compact
/// windows, full-screen panel on compact ones. See `design-spec.md` §4, §7.2.
class SettingsPanel extends StatefulWidget {
  const SettingsPanel({super.key, required this.title, required this.builder});

  final String title;

  final Widget Function() builder;

  @override
  State<SettingsPanel> createState() => _SettingsPanelState();
}

class _SettingsPanelState extends State<SettingsPanel> {
  final _navigatorKey = GlobalKey<NavigatorState>();

  /// Closes the panel. A panel-internal page closes first so a deeper screen
  /// stays inside the panel instead of leaving it in one step.
  void _dismiss() {
    final nested = _navigatorKey.currentState;
    if (nested != null && nested.canPop()) {
      nested.maybePop();
      return;
    }
    ModalRoute.of(context)?.navigator?.maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final compact = Breakpoints.isCompact(context);
    final window = MediaQuery.sizeOf(context);
    final panel = _buildSurface(
      context,
      compact: compact,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _PanelHeader(title: widget.title, onClose: _dismiss),
          Flexible(child: _buildBody(context)),
        ],
      ),
    );
    if (compact) return SizedBox.expand(child: panel);
    return Center(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: math.min(
            AppSizes.settingsPanelWidth,
            window.width - AppSpacing.xl * 2,
          ),
          maxHeight: window.height * _panelMaxHeightFactor,
        ),
        child: panel,
      ),
    );
  }

  Widget _buildSurface(
    BuildContext context, {
    required bool compact,
    required Widget child,
  }) {
    final colors = Theme.of(context).colorScheme;
    final radius = compact
        ? BorderRadius.zero
        : BorderRadius.circular(AppRadius.lg);
    // The panel blocks pointer hits on its own surface so a click inside it
    // never reaches the barrier that dismisses the panel.
    final surface = Listener(
      key: surfaceKey,
      behavior: HitTestBehavior.opaque,
      // Settings surfaces never play the Material touch ripple (§2.3).
      child: Theme(
        data: Theme.of(context).copyWith(splashFactory: NoSplash.splashFactory),
        child: Material(
          color: colors.contentSurface,
          clipBehavior: Clip.antiAlias,
          shape: appSuperellipseFrom(
            radius,
            side: compact
                ? BorderSide.none
                : BorderSide(
                    color: colors.contentBorder,
                    width: AppSizes.hairline,
                  ),
          ),
          child: child,
        ),
      ),
    );
    if (compact) return surface;
    return DecoratedBox(
      decoration: appSurface(
        borderRadius: radius,
        shadows: AppShadows.floating(colors),
      ),
      child: surface,
    );
  }

  /// The panel viewport owns the scroll bar of the content it hosts, so the
  /// content is not wrapped in extra horizontal padding: each settings row
  /// keeps its own [AppSpacing.lg] inset and the bar hugs the panel edge.
  /// See `design-spec.md` §7.2.
  Widget _buildBody(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: MediaQuery.removePadding(
        // The header already accounts for the top inset (title bar, status
        // bar), so content starts directly below it.
        context: context,
        removeTop: true,
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): _dismiss,
          },
          child: Navigator(
            key: _navigatorKey,
            onGenerateRoute: (settings) {
              return PageRouteBuilder(
                settings: settings,
                transitionDuration: Duration.zero,
                reverseTransitionDuration: Duration.zero,
                pageBuilder: (context, animation, secondaryAnimation) {
                  // Panel-internal pushes are built outside this scope, so a
                  // deeper page keeps its own title bar and back button.
                  return PanelHostScope(child: widget.builder());
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _PanelHeader extends StatelessWidget {
  const _PanelHeader({required this.title, required this.onClose});

  final String title;

  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      height: AppSizes.navTopBarHeight + topInset,
      padding: EdgeInsets.only(
        top: topInset,
        left: AppSpacing.lg,
        right: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: colors.contentBorder,
            width: AppSizes.hairline,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: ts.s18.copyWith(fontWeight: FontWeight.w600),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          IconButton(
            tooltip: 'Close'.tl,
            icon: const Icon(Icons.close),
            onPressed: onClose,
          ),
        ],
      ),
    );
  }
}
