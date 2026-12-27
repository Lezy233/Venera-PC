import 'package:flutter/material.dart';

import 'tokens.dart';

/// Superellipse ("continuous corner") shapes.
///
/// See `design-spec.md` §1 and §2.2: every visible rounded container, button,
/// menu, panel, selected block and shadow-clipped surface MUST express its
/// corners with [RoundedSuperellipseBorder] instead of `RoundedRectangleBorder`
/// or `BoxDecoration(borderRadius:)`, which paint circular arcs. Only the
/// shape changes — the radius values still come from [AppRadius].
///
/// Note that [ShapeDecoration] takes a single [BorderSide] (`side`) rather
/// than a [BoxBorder]: a surface whose original `BoxDecoration` carried
/// per-edge borders (for example `Border(bottom: …)`) cannot move over without
/// changing what it paints, so those stay on [BoxDecoration].

/// A superellipse border with a uniform [radius] and an optional [side].
///
/// This is the shared entry point for every rounded corner in the app. The
/// radius is passed through untouched, so `AppRadius.*` values keep their
/// documented sizes.
RoundedSuperellipseBorder appSuperellipse({
  double radius = AppRadius.md,
  BorderSide side = BorderSide.none,
}) {
  return RoundedSuperellipseBorder(
    side: side,
    borderRadius: BorderRadius.circular(radius),
  );
}

/// A superellipse border built from an existing [BorderRadiusGeometry], so
/// widgets that keep a [BorderRadius] in their public API (including
/// asymmetric corners such as `BorderRadius.horizontal(left: …)`) still render
/// continuous corners.
RoundedSuperellipseBorder appSuperellipseFrom(
  BorderRadiusGeometry borderRadius, {
  BorderSide side = BorderSide.none,
}) {
  return RoundedSuperellipseBorder(side: side, borderRadius: borderRadius);
}

/// The capsule shape used for pills: [AppRadius.pill] saturates into a
/// superellipse capsule, matching the former
/// `BorderRadius.circular(AppRadius.pill)`.
RoundedSuperellipseBorder appPill({BorderSide side = BorderSide.none}) {
  return appSuperellipse(radius: AppRadius.pill, side: side);
}

/// Const-ready superellipse shapes for the [AppRadius] scale.
///
/// Use these where a `const` shape is needed (const constructors, default
/// arguments, test expectations); otherwise [appSuperellipse] is equivalent.
abstract final class AppShapes {
  static const RoundedSuperellipseBorder sm = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.sm)),
  );

  static const RoundedSuperellipseBorder md = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.md)),
  );

  static const RoundedSuperellipseBorder lg = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.lg)),
  );

  static const RoundedSuperellipseBorder pill = RoundedSuperellipseBorder(
    borderRadius: BorderRadius.all(Radius.circular(AppRadius.pill)),
  );
}

/// A [ShapeDecoration] with a superellipse outline.
///
/// Drop-in replacement for the former
/// `BoxDecoration(color:/gradient:, borderRadius:, border:, boxShadow:)`:
/// [side] replaces the (uniform) [BoxBorder], and [shadows] replaces
/// `boxShadow`. [color] and [gradient] are mutually exclusive, mirroring
/// [ShapeDecoration] itself, and neither is required when the decoration only
/// paints a border or a shadow.
ShapeDecoration appSurface({
  Color? color,
  Gradient? gradient,
  double radius = AppRadius.md,
  BorderRadiusGeometry? borderRadius,
  BorderSide side = BorderSide.none,
  List<BoxShadow>? shadows,
  DecorationImage? image,
}) {
  assert(
    color == null || gradient == null,
    'ShapeDecoration paints either a color or a gradient, not both.',
  );
  return ShapeDecoration(
    color: color,
    gradient: gradient,
    image: image,
    shadows: shadows,
    shape: appSuperellipseFrom(
      borderRadius ?? BorderRadius.circular(radius),
      side: side,
    ),
  );
}

/// Clips [child] to a superellipse with the given [radius] (= [AppRadius] by
/// default), replacing `ClipRRect`.
///
/// [borderRadius] overrides [radius] for asymmetric corners.
Widget appClipRRect({
  required Widget child,
  double radius = AppRadius.md,
  BorderRadiusGeometry? borderRadius,
  Clip clipBehavior = Clip.antiAlias,
}) {
  return ClipRSuperellipse(
    borderRadius: borderRadius ?? BorderRadius.circular(radius),
    clipBehavior: clipBehavior,
    child: child,
  );
}

/// A [ShapeBorderClipper] following the [RoundedSuperellipseBorder] outline,
/// for widgets that take a `CustomClipper<Path>` (for example [PhysicalShape]).
ShapeBorderClipper appShapeClipper({
  double radius = AppRadius.md,
  BorderRadiusGeometry? borderRadius,
}) {
  return ShapeBorderClipper(
    shape: appSuperellipseFrom(borderRadius ?? BorderRadius.circular(radius)),
  );
}

/// The superellipse outline of [rect] as a [Path].
///
/// For `CustomPainter`s that paint their own geometry (progress bars, scroll
/// indicators) and therefore cannot take a [ShapeDecoration]: the path comes
/// from [appSuperellipse], so the corners stay continuous rather than circular
/// (`design-spec.md` §1). See also [appSuperellipseCapPath].
Path appSuperellipsePath(Rect rect, {double radius = AppRadius.md}) {
  return appSuperellipse(radius: radius).getOuterPath(rect);
}

/// A superellipse outline rounded on one vertical edge only.
///
/// The desktop scroll indicator keeps its trailing edge flush with the
/// viewport, so only the [leading] edge (or the trailing one with
/// `leading: false`) carries the corner radius. Passing [rect.width] as the
/// radius fully rounds that end into a cap, matching the former `arcToPoint`
/// D-shape with continuous corners.
Path appSuperellipseCapPath(Rect rect, {bool leading = true}) {
  final radius = Radius.circular(rect.width);
  return appSuperellipseFrom(
    leading
        ? BorderRadius.horizontal(left: radius)
        : BorderRadius.horizontal(right: radius),
  ).getOuterPath(rect);
}
