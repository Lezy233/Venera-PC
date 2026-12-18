import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/widget_utils.dart';

import 'consts.dart';
import 'floating_menu.dart';
import 'gesture.dart';

class Select extends StatelessWidget {
  const Select({
    super.key,
    required this.current,
    required this.values,
    this.onTap,
    this.minWidth,
  });

  final String? current;

  final List<String> values;

  final void Function(int index)? onTap;

  final double? minWidth;

  @override
  Widget build(BuildContext context) {
    final colorScheme = context.colorScheme;
    final textMinWidth = math.max(0.0, (minWidth ?? 96) - 34);
    return Container(
      decoration: appSurface(
        color: colorScheme.surfaceContainerHigh,
        side: BorderSide(color: colorScheme.outline),
        radius: AppRadius.sm,
      ),
      child: ClickInkWell(
        customBorder: appSuperellipse(radius: AppRadius.sm),
        onTap: onTap == null
            ? null
            : () async {
                final renderBox = context.findRenderObject() as RenderBox;
                final selected = await showFloatingMenu<int>(
                  context: context,
                  anchor: renderBox.localToGlobal(Offset.zero) & renderBox.size,
                  options: [
                    for (var index = 0; index < values.length; index++)
                      FloatingMenuOption(value: index, label: values[index]),
                  ],
                  selected: current == null ? null : values.indexOf(current!),
                  maxWidth: 280,
                );
                if (selected != null) onTap?.call(selected);
              },
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minWidth: textMinWidth,
                  maxWidth: 180,
                ),
                child: Text(
                  current ?? ' ',
                  style: const TextStyle(fontSize: 13),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
            Icon(
              Icons.arrow_drop_down,
              size: 18,
              color: colorScheme.onSurfaceVariant,
            ),
          ],
        ).padding(const EdgeInsets.fromLTRB(10, 5, 4, 5)),
      ),
    );
  }
}

/// One choice of a [SelectField].
class SelectFieldOption<T> {
  const SelectFieldOption({required this.value, required this.label});

  final T value;

  final String label;
}

/// A labelled dropdown field: the current choice sits inside a
/// `contentSurfaceRaised` container with a 1px `contentBorder` and
/// `AppRadius.md`, and the choices open in [showFloatingMenu] — the same
/// floating surface [Select] uses. See `design-spec.md` §4.
class SelectField<T> extends StatelessWidget {
  const SelectField({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  /// Field label shown above the current value.
  final String label;

  final T value;

  final List<SelectFieldOption<T>> options;

  /// Null disables the field, e.g. while a save or its recovery is pending.
  final ValueChanged<T>? onChanged;

  String get _currentLabel {
    for (final option in options) {
      if (option.value == value) return option.label;
    }
    return '';
  }

  Future<void> _open(BuildContext context) async {
    final box = context.findRenderObject() as RenderBox?;
    if (box == null) return;
    final selected = await showFloatingMenu<T>(
      context: context,
      anchor: box.localToGlobal(Offset.zero) & box.size,
      options: [
        for (final option in options)
          FloatingMenuOption(value: option.value, label: option.label),
      ],
      selected: value,
    );
    if (selected != null) onChanged?.call(selected);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shape = appSuperellipse(
      radius: AppRadius.md,
      side: BorderSide(color: scheme.contentBorder, width: AppSizes.hairline),
    );
    final enabled = onChanged != null;
    final current = _currentLabel;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      value: current,
      child: Material(
        color: scheme.contentSurfaceRaised,
        shape: shape,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? () => _open(context) : null,
          customBorder: shape,
          hoverColor: scheme.onSurface.withValues(alpha: AppOpacity.hover),
          focusColor: scheme.accent.withValues(alpha: AppOpacity.hover),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.md,
              AppSpacing.sm,
              AppSpacing.sm,
              AppSpacing.sm,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: AppFontSize.bodySmall,
                          color: enabled
                              ? scheme.onSurfaceVariant
                              : scheme.disabledForeground,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        current,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: AppFontSize.body,
                          color: enabled
                              ? scheme.onSurface
                              : scheme.disabledForeground,
                        ),
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.arrow_drop_down,
                  size: AppSizes.shellIconSize,
                  color: enabled
                      ? scheme.onSurfaceVariant
                      : scheme.disabledForeground,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class FilterChipFixedWidth extends StatefulWidget {
  const FilterChipFixedWidth({
    required this.label,
    required this.selected,
    required this.onSelected,
    super.key,
  });

  final Widget label;

  final bool selected;

  final void Function(bool) onSelected;

  @override
  State<FilterChipFixedWidth> createState() => _FilterChipFixedWidthState();
}

class _FilterChipFixedWidthState extends State<FilterChipFixedWidth> {
  bool get selected => widget.selected;

  double? labelWidth;

  double? labelHeight;

  var key = GlobalKey();

  @override
  void initState() {
    Future.microtask(measureSize);
    super.initState();
  }

  void measureSize() {
    final RenderBox renderBox =
        key.currentContext!.findRenderObject() as RenderBox;
    labelWidth = renderBox.size.width;
    labelHeight = renderBox.size.height;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      textStyle: Theme.of(context).textTheme.labelLarge,
      child: ClickInkWell(
        onTap: () => widget.onSelected(true),
        customBorder: appSuperellipse(radius: AppRadius.md),
        child: AnimatedContainer(
          duration: fastAnimationDuration,
          decoration: appSurface(
            side: BorderSide(color: Theme.of(context).colorScheme.outline),
            radius: AppRadius.md,
            color: selected
                ? Theme.of(context).colorScheme.primaryContainer
                : null,
          ),
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: labelWidth == null ? firstBuild() : buildContent(),
        ),
      ),
    );
  }

  Widget firstBuild() {
    return Center(
      child: SizedBox(key: key, child: widget.label),
    );
  }

  Widget buildContent() {
    const iconSize = 18.0;
    const gap = 4.0;
    return SizedBox(
      width: iconSize + labelWidth! + gap,
      height: math.max(iconSize, labelHeight!),
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: fastAnimationDuration,
            left: selected ? (iconSize + gap) : (iconSize + gap) / 2,
            child: widget.label,
          ),
          if (selected)
            Positioned(
              left: 0,
              top: 0,
              bottom: 0,
              right: labelWidth! + gap,
              child: const AnimatedCheckIcon(size: iconSize).toCenter(),
            ),
        ],
      ),
    );
  }
}

class AnimatedCheckWidget extends AnimatedWidget {
  const AnimatedCheckWidget({
    super.key,
    required Animation<double> animation,
    this.size,
  }) : super(listenable: animation);

  final double? size;

  @override
  Widget build(BuildContext context) {
    var iconSize = size ?? IconTheme.of(context).size ?? 25;
    final animation = listenable as Animation<double>;
    return SizedBox(
      width: iconSize,
      height: iconSize,
      child: Align(
        alignment: Alignment.centerLeft,
        child: FractionallySizedBox(
          widthFactor: animation.value,
          child: ClipRRect(
            child: Icon(
              Icons.check,
              size: iconSize,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ),
    );
  }
}

class AnimatedCheckIcon extends StatefulWidget {
  const AnimatedCheckIcon({this.size, super.key});

  final double? size;

  @override
  State<AnimatedCheckIcon> createState() => _AnimatedCheckIconState();
}

class _AnimatedCheckIconState extends State<AnimatedCheckIcon>
    with SingleTickerProviderStateMixin {
  late Animation<double> animation;
  late AnimationController controller;

  @override
  void initState() {
    controller = AnimationController(
      vsync: this,
      duration: fastAnimationDuration,
    );
    animation = Tween<double>(begin: 0, end: 1).animate(controller)
      ..addListener(() {
        setState(() {});
      });
    controller.forward();
    super.initState();
  }

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedCheckWidget(animation: animation, size: widget.size);
  }
}

class OptionChip extends StatelessWidget {
  const OptionChip({
    super.key,
    required this.text,
    required this.isSelected,
    required this.onTap,
  });

  final String text;

  final bool isSelected;

  final void Function() onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: fastAnimationDuration,
      decoration: appSurface(
        color: isSelected
            ? context.colorScheme.secondaryContainer
            : context.colorScheme.surface,
        side: isSelected
            ? BorderSide(color: context.colorScheme.secondaryContainer)
            : BorderSide(color: context.colorScheme.outline),
        radius: AppRadius.md,
      ),
      child: Material(
        color: Colors.transparent,
        child: ClickInkWell(
          customBorder: appSuperellipse(radius: AppRadius.md),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            child: Text(text),
          ),
        ),
      ),
    );
  }
}
