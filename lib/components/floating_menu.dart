import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';

/// One selectable row of a menu opened by [showFloatingMenu].
class FloatingMenuOption<T> {
  const FloatingMenuOption({required this.value, required this.label});

  final T value;

  final String label;
}

/// Opens an anchored menu that follows the floating surface rules in
/// `design-spec.md` §4: `AppRadius.lg`, a 1px `contentBorder`,
/// `contentSurfaceRaised` fill and `AppShadows.floating`. Option rows use an
/// inset `AppRadius.sm` highlight block with a check on the current choice, so
/// settings rows (`Select`) and the reading preset selector share one surface.
///
/// [anchor] is the trigger's rectangle in global coordinates; the menu opens
/// below it, aligns its leading edge with the trigger and flips above when the
/// window has no room below. It is at least as wide as the trigger and at most
/// [maxWidth] wide.
Future<T?> showFloatingMenu<T>({
  required BuildContext context,
  required Rect anchor,
  required List<FloatingMenuOption<T>> options,
  T? selected,
  double maxWidth = 320,
  String? semanticLabel,
}) {
  if (options.isEmpty) return Future<T?>.value();
  final navigator = Navigator.of(context, rootNavigator: true);
  final overlay = navigator.overlay;
  final overlayBox = overlay?.context.findRenderObject() as RenderBox?;
  if (overlay == null || overlayBox == null) return Future<T?>.value();
  final label = MaterialLocalizations.of(context).popupMenuLabel;
  return navigator.push<T>(
    _FloatingMenuRoute<T>(
      anchor: overlayBox.globalToLocal(anchor.topLeft) & anchor.size,
      options: List<FloatingMenuOption<T>>.unmodifiable(options),
      selected: selected,
      maxWidth: math.max(maxWidth, anchor.width),
      semanticLabel: semanticLabel ?? label,
      theme: InheritedTheme.capture(from: context, to: navigator.context),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppMotion.fast,
    ),
  );
}

/// One option row inside a [showFloatingMenu] surface. The selected row is an
/// inset `AppRadius.sm` `accentContainer` block with a check; hover and focus
/// use `AppOpacity.hover`. See `design-spec.md` §4.
class FloatingMenuItem extends StatelessWidget {
  const FloatingMenuItem({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.focusNode,
    this.autofocus = false,
  });

  final String label;

  final bool selected;

  final VoidCallback onTap;

  final FocusNode? focusNode;

  final bool autofocus;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = appSuperellipse(radius: AppRadius.sm);
    return Material(
      color: selected ? scheme.accentContainer : Colors.transparent,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        focusNode: focusNode,
        autofocus: autofocus,
        customBorder: shape,
        hoverColor: scheme.onSurface.withValues(alpha: AppOpacity.hover),
        focusColor: scheme.accent.withValues(alpha: AppOpacity.hover),
        onTap: onTap,
        child: Semantics(
          role: SemanticsRole.menuItemRadio,
          checked: selected,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.sm,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: AppSizes.shellIconSize,
                  child: selected
                      ? Icon(
                          Icons.check,
                          size: AppSizes.shellIconSize,
                          color: scheme.onAccentContainer,
                        )
                      : null,
                ),
                const SizedBox(width: AppSpacing.xs),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSize.body,
                      color: selected
                          ? scheme.onAccentContainer
                          : scheme.onSurface,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _FloatingMenuRoute<T> extends PopupRoute<T> {
  _FloatingMenuRoute({
    required this.anchor,
    required this.options,
    required this.selected,
    required this.maxWidth,
    required this.semanticLabel,
    required this.theme,
    required this.duration,
  });

  final Rect anchor;
  final List<FloatingMenuOption<T>> options;
  final T? selected;
  final double maxWidth;
  final String semanticLabel;
  final CapturedThemes theme;
  final Duration duration;

  @override
  Color? get barrierColor => null;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel =>
      MaterialLocalizations.of(navigator!.context).modalBarrierDismissLabel;

  @override
  Duration get transitionDuration => duration;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final media = MediaQuery.of(context);
    final insets = EdgeInsets.fromLTRB(
      math.max(media.padding.left, media.viewInsets.left) + AppSpacing.sm,
      math.max(media.padding.top, media.viewInsets.top) + AppSpacing.sm,
      math.max(media.padding.right, media.viewInsets.right) + AppSpacing.sm,
      math.max(media.padding.bottom, media.viewInsets.bottom) + AppSpacing.sm,
    );
    return theme.wrap(
      CustomSingleChildLayout(
        delegate: _FloatingMenuLayout(anchor, insets, maxWidth),
        child: _FloatingMenu<T>(
          options: options,
          selected: selected,
          semanticLabel: semanticLabel,
          onSelected: (value) {
            if (isCurrent) navigator?.pop(value);
          },
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(opacity: animation, child: child);
}

class _FloatingMenuLayout extends SingleChildLayoutDelegate {
  const _FloatingMenuLayout(this.anchor, this.insets, this.maxWidth);

  final Rect anchor;
  final EdgeInsets insets;
  final double maxWidth;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final availableWidth = math.max(
      0.0,
      constraints.maxWidth - insets.horizontal,
    );
    final widest = math.min(maxWidth, availableWidth);
    return BoxConstraints(
      minWidth: math.min(anchor.width, widest),
      maxWidth: widest,
      maxHeight: math.max(0.0, constraints.maxHeight - insets.vertical),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final minX = insets.left;
    final maxX = math.max(minX, size.width - insets.right - childSize.width);
    final minY = insets.top;
    final maxY = math.max(minY, size.height - insets.bottom - childSize.height);
    final below = anchor.bottom + AppSpacing.xs;
    final above = anchor.top - AppSpacing.xs - childSize.height;
    final dy = below <= maxY
        ? below
        : above >= minY
        ? above
        : below.clamp(minY, maxY);
    return Offset(anchor.left.clamp(minX, maxX), dy);
  }

  @override
  bool shouldRelayout(_FloatingMenuLayout oldDelegate) =>
      anchor != oldDelegate.anchor ||
      insets != oldDelegate.insets ||
      maxWidth != oldDelegate.maxWidth;
}

class _FloatingMenu<T> extends StatefulWidget {
  const _FloatingMenu({
    required this.options,
    required this.selected,
    required this.semanticLabel,
    required this.onSelected,
  });

  final List<FloatingMenuOption<T>> options;
  final T? selected;
  final String semanticLabel;
  final ValueChanged<T> onSelected;

  @override
  State<_FloatingMenu<T>> createState() => _FloatingMenuState<T>();
}

class _FloatingMenuState<T> extends State<_FloatingMenu<T>> {
  late final _focus = List.generate(
    widget.options.length,
    (_) => FocusNode(debugLabel: 'floating menu option'),
  );

  int get _selectedIndex =>
      widget.options.indexWhere((option) => option.value == widget.selected);

  @override
  void dispose() {
    for (final node in _focus) {
      node.dispose();
    }
    super.dispose();
  }

  void _move(int delta) {
    final current = _focus.indexWhere((node) => node.hasFocus);
    final next = (current < 0 ? 0 : current + delta).clamp(
      0,
      _focus.length - 1,
    );
    _focus[next].requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final selected = _selectedIndex;
    return Semantics(
      role: SemanticsRole.menu,
      scopesRoute: true,
      namesRoute: true,
      explicitChildNodes: true,
      label: widget.semanticLabel,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
        },
        child: DecoratedBox(
          key: const ValueKey('floating-menu'),
          decoration: appSurface(
            color: scheme.contentSurfaceRaised,
            radius: AppRadius.lg,
            side: BorderSide(
              color: scheme.contentBorder,
              width: AppSizes.hairline,
            ),
            shadows: AppShadows.floating(scheme),
          ),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var index = 0; index < widget.options.length; index++)
                    FloatingMenuItem(
                      key: ValueKey('floating-menu-option-$index'),
                      label: widget.options[index].label,
                      selected: index == selected,
                      autofocus: index == (selected < 0 ? 0 : selected),
                      focusNode: _focus[index],
                      onTap: () =>
                          widget.onSelected(widget.options[index].value),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
