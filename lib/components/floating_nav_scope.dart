import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:venera_next/design_system/tokens.dart';

/// Publishes whether the folded floating nav capsule currently overlays the
/// content area (`design-spec.md` §4, §7.1).
///
/// `BookshelfWorkspace` wraps the workspace content with this scope, and a page
/// header reads it to yield the part of [AppSizes.floatingNavLeadingInset] the
/// capsule actually covers on its leading side while the capsule is on screen
/// (or morphing into/out of view). The capsule no longer reserves a top band of
/// its own, so the header and the capsule share one horizontal row.
///
/// The signal is deliberately independent of `shellProvidesPageBack`: the
/// shell may own page back while the capsule is hidden (expanded sidebar,
/// hover preview, top tab bar, immersive reading), and a header then keeps its
/// current leading edge. Hosts without a workspace simply have no scope and
/// read `false` / `0`.
class FloatingNavScope extends InheritedWidget {
  const FloatingNavScope({
    super.key,
    required this.visible,
    double? capsuleProgress,
    required super.child,
  }) : capsuleProgress = capsuleProgress ?? (visible ? 1.0 : 0.0);

  /// Whether the capsule sits in the content's top-left corner in steady
  /// state. Kept as a boolean for existing steady-state consumers; morphing
  /// progress lives in [capsuleProgress].
  final bool visible;

  /// Capsule appearance progress in `[0, 1]`: `1` when the folded capsule is
  /// fully present, `0` when no capsule overlays the content, and a continuous
  /// value in between while the sidebar or hover preview morphs between the
  /// full panel and the capsule.
  final double capsuleProgress;

  /// Leading slot a page header yields while the capsule is visible.
  static const ValueKey<String> headerInsetKey = ValueKey(
    'floating-nav-header-inset',
  );

  /// Window-drag background layer of a page header.
  static const ValueKey<String> headerDragAreaKey = ValueKey(
    'floating-nav-header-drag-area',
  );

  /// Window-drag background of the capsule's own blank area.
  static const ValueKey<String> capsuleDragAreaKey = ValueKey(
    'floating-nav-drag-area',
  );

  /// Tracks the scope, so a header rebuilds when the capsule appears or
  /// leaves. Reading without a scope yields `false`.
  static bool visibleOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FloatingNavScope>()?.visible ??
      false;

  /// Continuous capsule appearance progress (`0..1`); `0` outside any scope.
  static double capsuleProgressOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<FloatingNavScope>()
          ?.capsuleProgress ??
      0;

  /// Leading width a page header yields: how much of the capsule's current
  /// scaled band (`AppSizes.floatingNavLeadingInset * capsuleProgress`) the
  /// header's own leading edge still overlaps, and `0` once the capsule is
  /// gone.
  ///
  /// The yield is computed from the horizontal overlap, so a header that
  /// already starts past the capsule's trailing edge — the settings content
  /// pane after its category column, the favorites content after an expanded
  /// folder bar or the narrow folder selector — yields nothing instead of
  /// leaving a blank gap. A header that does not publish an offset (see
  /// [FloatingNavHorizontalOffset]) starts at the content's leading edge and
  /// yields the scaled inset.
  static double headerLeadingInsetOf(BuildContext context) {
    final progress = capsuleProgressOf(context);
    if (progress <= 0) return 0;
    final offset = FloatingNavHorizontalOffset.of(context);
    return math.max(0.0, AppSizes.floatingNavLeadingInset * progress - offset);
  }

  /// Top inset a nested panel yields while the capsule overlays the content:
  /// the capsule's band plus one [AppSpacing.sm] margin above and below
  /// (52px at full appearance), scaled by [capsuleProgress] during morph.
  ///
  /// A page header yields width on its leading side instead, but a narrow
  /// nested panel — the settings category column, the favorites folder bar,
  /// the narrow folder selector — cannot spare the capsule's width without
  /// squeezing its own row, so it steps its content below the capsule.
  static double panelTopInsetOf(BuildContext context) =>
      (AppSizes.floatingNavHeight + AppSpacing.sm * 2) *
      capsuleProgressOf(context);

  @override
  bool updateShouldNotify(FloatingNavScope oldWidget) =>
      oldWidget.visible != visible ||
      oldWidget.capsuleProgress != capsuleProgress;
}

/// Publishes how far a page header's own leading edge sits from the content
/// area's leading edge, so the folded capsule's yield follows the actual
/// horizontal overlap (`design-spec.md` §4).
///
/// The capsule covers `[0, floatingNavLeadingInset]` of the content's leading
/// edge, so a header inside a pane that already starts past that band — the
/// settings content pane behind the category column, the favorites content
/// behind an expanded folder bar — must yield nothing. Hosts without this
/// scope read an offset of `0`, which keeps the full-inset yield everywhere
/// else.
class FloatingNavHorizontalOffset extends InheritedWidget {
  const FloatingNavHorizontalOffset({
    super.key,
    required this.offset,
    required super.child,
  });

  /// Distance from the content area's leading edge to the pane this scope
  /// wraps, in logical pixels.
  final double offset;

  /// The offset announced by the nearest ancestor; `0` outside any scope.
  static double of(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<FloatingNavHorizontalOffset>()
          ?.offset ??
      0;

  @override
  bool updateShouldNotify(FloatingNavHorizontalOffset oldWidget) =>
      oldWidget.offset != offset;
}

/// Leading yield a page header gives the folded floating nav capsule
/// (`design-spec.md` §4, §7.1).
///
/// The capsule is an overlay that shares the header's row, so the header row
/// is laid out inside the width left by [inset] and painted after it. A header
/// whose own row cannot afford the whole yield — a narrow nested panel, a very
/// wide row of actions — keeps the width it needs and yields only the rest, so
/// a page header never overflows because of the capsule.
class FloatingNavLeadingYield extends SingleChildRenderObjectWidget {
  const FloatingNavLeadingYield({
    super.key,
    required this.inset,
    required super.child,
  });

  /// Requested leading yield; `0` while no capsule is on screen.
  final double inset;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderFloatingNavLeadingYield(inset);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderFloatingNavLeadingYield renderObject,
  ) => renderObject.inset = inset;
}

class RenderFloatingNavLeadingYield extends RenderBox
    with RenderObjectWithChildMixin<RenderBox> {
  RenderFloatingNavLeadingYield(this._inset);

  double _inset;
  double _yielded = 0;

  double get inset => _inset;
  set inset(double value) {
    if (_inset == value) return;
    _inset = value;
    markNeedsLayout();
  }

  /// Leading width actually yielded after the row keeps its own minimum width.
  double get yieldedWidth => _yielded;

  @override
  void performLayout() {
    final child = this.child!;
    final available = constraints.maxWidth;
    var yielded = 0.0;
    if (_inset > 0 && constraints.hasBoundedWidth) {
      final needed = _minimumRowWidth(child);
      yielded = math.min(_inset, math.max(0.0, available - needed));
    }
    final rowWidth = constraints.hasBoundedWidth
        ? math.max(0.0, available - yielded)
        : available;
    child.layout(
      constraints.copyWith(minWidth: rowWidth, maxWidth: rowWidth),
      parentUsesSize: true,
    );
    _yielded = yielded;
    size = constraints.constrain(
      Size(child.size.width + yielded, child.size.height),
    );
  }

  /// The narrowest width the header row can take while keeping its own
  /// content readable; `0` when the row cannot report one, so the yield stays
  /// as requested.
  double _minimumRowWidth(RenderBox child) {
    final extent = constraints.hasBoundedHeight ? constraints.maxHeight : 0.0;
    try {
      return child.getMinIntrinsicWidth(extent);
    } on Object {
      return 0;
    }
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final childSize = child?.getDryLayout(constraints) ?? Size.zero;
    return constraints.constrain(
      Size(childSize.width + _inset, childSize.height),
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) =>
      (child?.getMinIntrinsicWidth(height) ?? 0) + _inset;

  @override
  double computeMaxIntrinsicWidth(double height) =>
      (child?.getMaxIntrinsicWidth(height) ?? 0) + _inset;

  @override
  double computeMinIntrinsicHeight(double width) =>
      child?.getMinIntrinsicHeight(width) ?? 0;

  @override
  double computeMaxIntrinsicHeight(double width) =>
      child?.getMaxIntrinsicHeight(width) ?? 0;

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    context.paintChild(child, offset + Offset(_yielded, 0));
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    final child = this.child;
    if (child == null) return false;
    return result.addWithPaintOffset(
      offset: Offset(_yielded, 0),
      position: position,
      hitTest: (result, transformed) =>
          child.hitTest(result, position: transformed),
    );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    transform.translateByDouble(_yielded, 0, 0, 1);
  }
}
