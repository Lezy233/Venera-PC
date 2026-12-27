import 'package:flutter/material.dart';

import 'shapes.dart';
import 'tokens.dart';

/// The shared drag proxy of every [ReorderableListView] in the app
/// (`design-spec.md` §4 设计一致性不变式 ③).
///
/// The framework's default proxy wraps the dragged item in a rectangular
/// [Material] whose elevation animates 0 → 6: it paints an opaque block across
/// the whole row and drops the item's superellipse corners. This proxy keeps
/// the item itself and floats a superellipse plate behind it —
/// `contentSurfaceRaised` fill, 1px `shellBorder` and [AppShadows.floating]
/// fading in with the lift animation — so a lifted item reads as the same
/// block, lifted, and no `elevation > 0` [Material] ever appears: the item
/// only keeps a transparent [Material] ancestor, because the proxy is built in
/// the overlay above the page's own one.
///
/// [horizontalInset] / [verticalInset] shrink the plate inside the item's box,
/// so it can keep the resting geometry of an inset block (the vertical tab
/// list floats its plate at the row's `AppSpacing.sm` inset). [radius] follows
/// the item's own corner radius, [surfaceKey] lets a caller or a test find the
/// plate, and [clipChild] rounds an item that paints its own rectangular fill
/// to the plate's outline.
ReorderItemProxyDecorator appDragProxy({
  double horizontalInset = 0,
  double verticalInset = 0,
  double radius = AppRadius.md,
  Key? surfaceKey,
  bool clipChild = false,
}) {
  return (child, index, animation) => AnimatedBuilder(
    animation: animation,
    child: child,
    builder: (context, child) {
      final scheme = Theme.of(context).colorScheme;
      final lift = Curves.easeOut.transform(animation.value);
      // The proxy is built in the overlay, above the page's own Material, so
      // the item keeps a transparent one here instead of the framework's
      // elevating rectangular Material.
      final item = Material(type: MaterialType.transparency, child: child!);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: horizontalInset,
            right: horizontalInset,
            top: verticalInset,
            bottom: verticalInset,
            child: DecoratedBox(
              key: surfaceKey,
              decoration: appSurface(
                color: scheme.contentSurfaceRaised,
                radius: radius,
                side: BorderSide(
                  color: scheme.shellBorder,
                  width: AppSizes.hairline,
                ),
                shadows: _floatingShadows(scheme, lift),
              ),
            ),
          ),
          if (clipChild) appClipRRect(child: item, radius: radius) else item,
        ],
      );
    },
  );
}

/// [AppShadows.floating] scaled by the proxy's lift (0 = still resting on the
/// list, 1 = fully lifted), so the shadow grows in with the drag animation
/// instead of appearing at full strength on the first frame.
List<BoxShadow>? _floatingShadows(ColorScheme scheme, double lift) {
  if (lift <= 0) return null;
  return [
    for (final shadow in AppShadows.floating(scheme))
      BoxShadow(
        color: shadow.color.withValues(alpha: shadow.color.a * lift),
        blurRadius: shadow.blurRadius * lift,
        offset: shadow.offset * lift,
      ),
  ];
}
