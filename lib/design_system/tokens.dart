import 'package:flutter/material.dart';

/// Spacing scale on a 4px base. See `design-spec.md` §2.1.
///
/// Use these values for padding, margins and gaps. Fixed component sizes
/// (bar heights, rail widths) belong to [AppSizes].
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
}

/// Corner radii. See `design-spec.md` §2.2.
abstract final class AppRadius {
  static const double sm = 4;
  static const double md = 8;
  static const double lg = 12;
  static const double pill = 999;
}

/// Motion durations. See `design-spec.md` §2.3.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 160);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration emphasized = Duration(milliseconds: 250);
  static const Duration slow = Duration(milliseconds: 350);
  static const Duration tooltipWait = Duration(milliseconds: 600);
}

/// Opacity values for interaction states. See `design-spec.md` §2.6.
abstract final class AppOpacity {
  static const double disabled = 0.38;
  static const double hover = 0.08;
  static const double pressed = 0.12;
  static const double selectedContainer = 0.36;
}

/// Shadow recipes. Flat is the default; only genuinely floating surfaces get
/// a shadow. See `design-spec.md` §2.4.
abstract final class AppShadows {
  static List<BoxShadow> floating(ColorScheme scheme, {bool focused = true}) =>
      [
        BoxShadow(
          color: scheme.shadow.withValues(alpha: focused ? 0.24 : 0.12),
          blurRadius: AppSpacing.lg,
          offset: const Offset(0, AppSpacing.xs),
        ),
      ];
}

/// Font sizes matching the existing `ts.s10` … `ts.s20` scale.
/// See `design-spec.md` §2.5.
abstract final class AppFontSize {
  static const double caption = 10;
  static const double bodySmall = 12;
  static const double body = 14;
  static const double bodyLarge = 16;
  static const double title = 18;
  static const double titleLarge = 20;
}

/// Fixed shell and layout component sizes. See `design-spec.md` §2.7.
abstract final class AppSizes {
  static const double readerCompactProgressHeight = 56;
  static const double comicPreviewWidth = 640;
  static const double comicSelectionHandleSize = 44;
  static const double comicPreviewCoverHeight = 200;

  /// Width of the bookshelf sidebar column. The floating panel keeps an
  /// [AppSpacing.sm] inset on both sides, so the panel itself is 240 wide —
  /// exactly what the macOS side tab bar header needs on its one row: the
  /// [macTrafficLightsWidth] native button slot, one [AppSpacing.md] gap and
  /// the four [navControlWidth] navigation controls. See `design-spec.md` §4.
  static const double bookshelfWidth = 256;
  static const double sidebarEdgeHotZoneWidth = 16;
  static const double workspaceToolbarHeight = 48;
  static const double workspaceTabWidth = 216;
  static const double workspaceTabHeight = 44;
  static const double bookshelfItemHeight = 44;
  static const double comfortableCoverWidth = 184;
  static const double compactCoverWidth = 144;
  static const double coverAspectRatio = 0.68;
  static const double titleBarHeight = 36;
  static const double hairline = 1;
  static const double windowControlWidth = 46;
  static const double windowControlIconSize = 10;
  static const double windowButtonsWidth = windowControlWidth * 3;
  static const double shellIconSize = 18;
  static const double shellSearchIconSize = 16;

  /// Width the macOS sidebar header reserves on its leading side for the
  /// native standard window buttons that AppKit moves into the panel. One
  /// `AppSpacing.md` gap follows it, so the navigation controls start inside
  /// the panel at its right edge. See `design-spec.md` §4, §7.1.
  static const double macTrafficLightsWidth = 68;
  static const double shellControlSize = 30;

  /// Diameter of a macOS native standard window button (close / minimize /
  /// zoom) as AppKit draws it. The sidebar header positions the buttons by
  /// this radius: [AppSizes.trafficLightLeadingInset] plus half of this is the
  /// distance from the window edges to the buttons' centres.
  /// See `design-spec.md` §4.
  static const double trafficLightSize = 12;

  /// Distance from the sidebar panel's top and leading edges to the nearest
  /// edge of the native macOS traffic lights. The native buttons stay outside
  /// the panel's own frames, so this gap (plus the panel's `AppSpacing.sm`
  /// inset) is what Dart asks AppKit to reproduce.
  /// See `design-spec.md` §4.
  static const double trafficLightLeadingInset = 12;

  /// Height of the floating sidebar-switch / back / forward / refresh capsule
  /// that stays in the content's top-left corner while the side tab bar's
  /// sidebar surface is folded. See `design-spec.md` §4, §7.1.
  static const double floatingNavHeight = 36;

  /// Hit width every sidebar switch / back / forward / refresh control gets,
  /// both in the sidebar header and in the folded floating nav capsule.
  /// See `design-spec.md` §4, §7.1.
  static const double navControlWidth = 40;

  /// Width of the folded floating nav capsule: one [navControlWidth] per
  /// sidebar switch / back / forward / refresh control plus the capsule's
  /// [AppSpacing.xs] padding on each side.
  /// See `design-spec.md` §4, §7.1.
  static const double floatingNavWidth =
      navControlWidth * 4 + AppSpacing.xs * 2;

  /// Leading inset a page header yields while the floating nav capsule is on
  /// screen: [floatingNavWidth] plus one [AppSpacing.sm] gap.
  /// See `design-spec.md` §4, §7.1.
  static const double floatingNavLeadingInset =
      floatingNavWidth + AppSpacing.sm;
  static const double navTopBarHeight = 48;
  static const double navBottomBarHeight = 58;
  static const double navSideRailWidth = 48;
  static const double navItemSize = 48;
  static const double navBottomIndicatorWidth = 64;
  static const double navBottomIndicatorHeight = 28;
  static const double navBottomIndicatorMinWidth = 32;
  static const double navIconSize = 24;
  static const double commandCenterWidth = 320;
  static const double commandCenterHeight = 26;
  static const double settingsSidebarWidth = 280;
  static const double settingsCategoryHeight = 46;
  static const double settingsHeaderHeight = 56;
  static const double settingsSelectedIndicatorWidth = 2;
  static const double settingsContentMaxWidth = 800;

  /// Maximum width of the comic detail content column. The scroll viewport
  /// keeps the whole pane so the scrollbar stays on its trailing edge; only
  /// the content inside is centered and capped. See `design-spec.md` §7.3.
  static const double detailsContentMaxWidth = 960;

  /// Maximum width of the floating panel that hosts third-level and deeper
  /// settings on non-compact windows. See `design-spec.md` §4.
  static const double settingsPanelWidth = 640;

  /// Minimum height of a single settings row (label + control).
  static const double settingsRowMinHeight = 48;

  /// Fixed width of a settings row's control column. Every control aligns its
  /// trailing edge to this column; a segmented control fills it.
  /// See `design-spec.md` §7.2.
  static const double settingsControlColumnWidth = 260;

  /// Row width below which a settings row stacks its label and control
  /// vertically instead of giving the control a fixed column. A two-segment
  /// control needs roughly 200px, so under this width the label column would
  /// be squeezed.
  static const double settingsRowStackWidth = 480;
  static const double authIconSize = 36;
}

/// Semantic color roles layered on top of [ColorScheme].
///
/// The scheme remains the single source of color; these aliases name the
/// shell/content/accent intent so shell widgets do not pick raw shades.
extension AppColorRoles on ColorScheme {
  Color get shellSurface => surface;

  Color get shellSurfaceHover => surfaceContainerHigh;

  Color get shellBorder => outlineVariant;

  Color get shellForeground => onSurface;

  Color get shellForegroundMuted => onSurfaceVariant;

  Color get disabledForeground =>
      onSurface.withValues(alpha: AppOpacity.disabled);

  Color get contentSurface => surface;

  Color get contentSurfaceRaised => surfaceContainerLow;

  /// Surface of the floating nav capsule that sits above the content while
  /// the sidebar is folded — one step above [contentSurfaceRaised] so the
  /// capsule reads as floating over the page. See `design-spec.md` §4.
  Color get contentSurfaceHigh => surfaceContainerHigh;

  Color get contentBorder => outlineVariant;

  Color get accent => primary;

  Color get accentContainer => primaryContainer;

  Color get onAccentContainer => onPrimaryContainer;

  Color get danger => error;

  Color get onDanger => onError;
}
