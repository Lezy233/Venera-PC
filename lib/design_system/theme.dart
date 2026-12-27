import 'package:flutter/material.dart';

import 'shapes.dart';
import 'tokens.dart';

/// Theme fragments the shell shares with its audit harness.
///
/// `test/design/design_audit_matrix_test.dart` renders representative pages
/// with the same tokens the app builds its [ThemeData] from, so a surface that
/// only looks right because the app theme happens to style it must be styled
/// here rather than in `lib/main.dart`.

/// Tooltip surface for the whole app (`design-spec.md` §4 设计一致性不变式 ③).
///
/// Without this the framework falls back to `Colors.white.withOpacity(0.9)`
/// in the dark theme, i.e. a white bubble over a dark shell, drawn with the
/// circular `BorderRadius.circular(4)` default. The bubble is a temporary
/// overlay like the anchored menus, so it uses the same shell surface tokens,
/// superellipse corners and floating shadow.
///
/// [fontFamily] / [fontFamilyFallback] mirror the surrounding [ThemeData] so a
/// tooltip is never rendered in the platform fallback font.
TooltipThemeData appTooltipTheme({
  required ColorScheme scheme,
  String? fontFamily,
  List<String>? fontFamilyFallback,
}) {
  return TooltipThemeData(
    decoration: appSurface(
      color: scheme.contentSurfaceHigh,
      radius: AppRadius.sm,
      side: BorderSide(color: scheme.shellBorder, width: AppSizes.hairline),
      shadows: AppShadows.floating(scheme),
    ),
    textStyle: TextStyle(
      color: scheme.shellForeground,
      fontSize: AppFontSize.bodySmall,
      fontFamily: fontFamily,
      fontFamilyFallback: fontFamilyFallback,
    ),
    padding: const EdgeInsets.symmetric(
      horizontal: AppSpacing.sm,
      vertical: AppSpacing.xs,
    ),
  );
}
