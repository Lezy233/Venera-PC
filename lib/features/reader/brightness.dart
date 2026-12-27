import 'package:flutter/material.dart';
import 'package:venera_next/components/gesture.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/widget_utils.dart';

import 'brightness_policy.dart';

/// Presentation values live until their own save settles, independently of
/// the form that initiated them. The reader owns a shared instance for its
/// toolbar and settings sidebar; a later edit replaces only that field.
class ReaderBrightnessPreview extends ChangeNotifier {
  bool? _enabled;
  int? _brightness;
  bool? get enabled => _enabled;
  int? get brightness => _brightness;
  Object? _enabledToken, _brightnessToken;
  bool _disposed = false;

  VoidCallback previewEnabled(bool value) {
    final token = Object();
    if (_disposed) return () {};
    _enabledToken = token;
    _enabled = value;
    notifyListeners();
    return () {
      if (_disposed || !identical(_enabledToken, token)) return;
      _enabledToken = null;
      _enabled = null;
      notifyListeners();
    };
  }

  VoidCallback previewBrightness(int value) {
    final token = Object();
    if (_disposed) return () {};
    _brightnessToken = token;
    _brightness = normalizeReaderBrightness(value);
    notifyListeners();
    return () {
      if (_disposed || !identical(_brightnessToken, token)) return;
      _brightnessToken = null;
      _brightness = null;
      notifyListeners();
    };
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}

class ReaderBrightnessOverlay extends StatelessWidget {
  const ReaderBrightnessOverlay({
    super.key,
    required this.enabled,
    required this.brightness,
  });

  final bool enabled;
  final Object? brightness;

  @override
  Widget build(BuildContext context) {
    final opacity = readerBrightnessOverlayOpacity(
      enabled: enabled,
      brightness: brightness,
    );
    if (opacity == 0) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: SizedBox.expand(
        child: ColoredBox(
          color: Theme.of(context).colorScheme.scrim.withValues(alpha: opacity),
        ),
      ),
    );
  }
}

class ReaderBrightnessControl extends StatelessWidget {
  const ReaderBrightnessControl({
    super.key,
    required this.enabled,
    required this.brightness,
    required this.onEnabledChanged,
    required this.onBrightnessChanged,
    this.onBrightnessChangeEnd,
    this.compact = false,
  });

  final bool enabled;
  final Object? brightness;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<int> onBrightnessChanged;
  final ValueChanged<int>? onBrightnessChangeEnd;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final normalizedBrightness = normalizeReaderBrightness(brightness);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        compact
            ? SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('Night dimming'.tl),
                value: enabled,
                onChanged: onEnabledChanged,
              )
            : _NightDimmingRow(enabled: enabled, onChanged: onEnabledChanged),
        AnimatedSize(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          child: enabled
              ? ListTile(
                  contentPadding: compact ? EdgeInsets.zero : null,
                  title: Text('Reader brightness'.tl),
                  trailing: Text('$normalizedBrightness%'),
                  subtitle: Row(
                    children: [
                      const Icon(Icons.brightness_low, size: 20),
                      Expanded(
                        child: Slider(
                          min: readerBrightnessMin.toDouble(),
                          max: readerBrightnessMax.toDouble(),
                          divisions:
                              (readerBrightnessMax - readerBrightnessMin) ~/ 5,
                          value: normalizedBrightness.toDouble(),
                          onChanged: (value) {
                            onBrightnessChanged(value.round());
                          },
                          onChangeEnd: (value) {
                            onBrightnessChangeEnd?.call(value.round());
                          },
                        ),
                      ),
                      const Icon(Icons.brightness_high, size: 20),
                    ],
                  ),
                )
              : const SizedBox.shrink(),
        ),
      ],
    );
  }
}

/// The night-dimming switch of a settings row. `design-spec.md` §7.2: a
/// composite settings row keeps the control-column geometry of every other
/// settings row, so the switch hugs the same trailing edge as the [Switch]es
/// above and below it instead of the `SwitchListTile` inset. The tokens are
/// used directly; the settings feature is not imported back into the reader.
class _NightDimmingRow extends StatelessWidget {
  const _NightDimmingRow({required this.enabled, required this.onChanged});

  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final control = Switch(value: enabled, onChanged: onChanged);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stacked = constraints.maxWidth < AppSizes.settingsRowStackWidth;
        final row = ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSizes.settingsRowMinHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: AppSpacing.sm,
            ),
            child: stacked
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Night dimming'.tl, style: ts.s14),
                      const SizedBox(height: AppSpacing.sm),
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: control,
                      ),
                    ],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(child: Text('Night dimming'.tl, style: ts.s14)),
                      const SizedBox(width: AppSpacing.lg),
                      SizedBox(
                        width: AppSizes.settingsControlColumnWidth,
                        child: Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: control,
                        ),
                      ),
                    ],
                  ),
          ),
        );
        // Whole-row toggle like a `SwitchSetting` row. The switch keeps its
        // own tap, so a click on it never toggles twice.
        return ClickInkWell(onTap: () => onChanged(!enabled), child: row);
      },
    );
  }
}

/// Compact settings panel; persistence and preference scope belong to its host.
class ReaderBrightnessPanel extends StatelessWidget {
  const ReaderBrightnessPanel({
    super.key,
    required this.enabled,
    required this.brightness,
    required this.onEnabledChanged,
    required this.onBrightnessChanged,
    this.onBrightnessChangeEnd,
    this.status,
  });
  final bool enabled;
  final Object? brightness;
  final ValueChanged<bool> onEnabledChanged;
  final ValueChanged<int> onBrightnessChanged;
  final ValueChanged<int>? onBrightnessChangeEnd;
  final Widget? status;
  @override
  Widget build(BuildContext context) {
    final panelWidth =
        (MediaQuery.sizeOf(context).width -
                MediaQuery.paddingOf(context).left -
                MediaQuery.paddingOf(context).right -
                32)
            .clamp(0.0, 360.0);
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      // The compact panel floats above the reader page: flat Material plus the
      // shared superellipse shadow (`design-spec.md` §2.4).
      decoration: appSurface(radius: 8, shadows: AppShadows.floating(scheme)),
      child: Material(
        elevation: 0,
        color: scheme.surface,
        shape: appSuperellipse(radius: 8),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          width: panelWidth,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ReaderBrightnessControl(
                  compact: true,
                  enabled: enabled,
                  brightness: brightness,
                  onEnabledChanged: onEnabledChanged,
                  onBrightnessChanged: onBrightnessChanged,
                  onBrightnessChangeEnd: onBrightnessChangeEnd,
                ),
                ?status,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
