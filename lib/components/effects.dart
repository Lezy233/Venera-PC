import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';

class BlurEffect extends StatelessWidget {
  final Widget child;

  final double blur;

  final BorderRadius? borderRadius;

  const BlurEffect({
    required this.child,
    this.borderRadius,
    this.blur = 15,
    super.key,
  });

  @override
  Widget build(BuildContext context) {
    return appClipRRect(
      // Shared components default to `AppRadius.md`; full-width callers whose
      // surface carries no corner (app bars, full-bleed viewers) pass
      // `BorderRadius.zero` explicitly (`design-spec.md` §1, §2.2).
      borderRadius: borderRadius ?? BorderRadius.circular(AppRadius.md),
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(
          sigmaX: blur,
          sigmaY: blur,
          tileMode: ui.TileMode.mirror,
        ),
        child: child,
      ),
    );
  }
}
