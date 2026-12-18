import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/widget_utils.dart';
import 'information_text.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';

/// Presentation for progress and actions. The content owner supplies commands.
class ReaderBottomBar extends StatelessWidget {
  const ReaderBottomBar({
    super.key,
    required this.label,
    required this.actions,
    required this.page,
    required this.maxPage,
    required this.reversed,
    required this.isOpen,
    required this.onPageChanged,
    required this.onPrevious,
    required this.onNext,
    this.progressIdentity,
    this.previousTooltip,
    this.nextTooltip,
  });
  static const height = 105.0;

  /// Hidden tools keep only this narrow layout rail, not a floating overlay.
  static const compactHeight = 8.0;

  final String label;
  final List<Widget> actions;
  final int page;
  final int maxPage;
  final bool reversed;
  final bool isOpen;
  final ValueChanged<int> onPageChanged;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final Object? progressIdentity;
  final String? previousTooltip, nextTooltip;

  @override
  Widget build(BuildContext context) {
    final barHeight = isOpen ? height : compactHeight;
    Widget child = SizedBox(
      height: barHeight,
      child: Column(
        children: [
          if (isOpen) const SizedBox(height: 8),
          Row(
            children: [
              const SizedBox(width: 8),
              if (isOpen)
                IconButton.filledTonal(
                  tooltip:
                      previousTooltip ??
                      MaterialLocalizations.of(context).previousPageTooltip,
                  onPressed: onPrevious,
                  icon: const Icon(Icons.first_page),
                ),
              Expanded(
                child: ReaderProgressSlider(
                  key: ValueKey(progressIdentity),
                  page: page,
                  maxPage: maxPage,
                  reversed: reversed,
                  compact: !isOpen,
                  onChanged: onPageChanged,
                ),
              ),
              if (isOpen)
                IconButton.filledTonal(
                  tooltip:
                      nextTooltip ??
                      MaterialLocalizations.of(context).nextPageTooltip,
                  onPressed: onNext,
                  icon: const Icon(Icons.last_page),
                ),
              const SizedBox(width: 8),
            ],
          ),
          Visibility(
            visible: isOpen,
            maintainState: true,
            child: LayoutBuilder(
              builder: (context, constrains) {
                final labelSize = TextPainter(
                  text: TextSpan(
                    text: label,
                    style: DefaultTextStyle.of(context).style,
                  ),
                  textDirection: Directionality.of(context),
                  textScaler: MediaQuery.textScalerOf(context),
                  maxLines: 1,
                )..layout();
                // Keep the existing 24px badge and 48px actions. When scaled
                // text cannot fit, use the same actions-only layout as phones.
                final small =
                    labelSize.height > 20 ||
                    constrains.maxWidth <
                        actions.length * 56 + labelSize.width + 32;
                labelSize.dispose();
                return Row(
                  children: [
                    if (!small) ...[
                      Container(
                        height: 24,
                        padding: const EdgeInsets.fromLTRB(6, 2, 6, 0),
                        decoration: appSurface(
                          color: Theme.of(
                            context,
                          ).colorScheme.tertiaryContainer,
                          radius: 8,
                        ),
                        child: Center(child: Text(label)),
                      ).paddingLeft(16),
                      const Spacer(),
                      for (var button in actions) button.paddingHorizontal(4),
                      const SizedBox(width: 4),
                    ] else
                      for (var button in actions)
                        Expanded(child: Center(child: button)),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );

    if (!isOpen) {
      // The compact desktop rail is intentionally flush with the viewport
      // edge. Safe-area insets belong to the expanded controls, not this
      // eight-pixel visual indicator.
      return child;
    }
    return Material(
      color: context.colorScheme.surface,
      child: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(
              color: context.colorScheme.outlineVariant,
              width: AppSizes.hairline,
            ),
          ),
        ),
        padding: EdgeInsets.only(bottom: context.padding.bottom),
        child: Padding(
          padding: EdgeInsets.only(
            left: context.padding.left,
            right: context.padding.right,
          ),
          child: child,
        ),
      ),
    );
  }
}

class ReaderProgressSlider extends StatelessWidget {
  const ReaderProgressSlider({
    super.key,
    required this.page,
    required this.maxPage,
    required this.reversed,
    required this.onChanged,
    this.compact = false,
    this.enabled = true,
  });
  final int page;
  final int maxPage;
  final bool reversed;
  final ValueChanged<int> onChanged;
  final bool compact;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final count = maxPage < 1 ? 1 : maxPage;
    final displayPage = page.clamp(1, count);
    final interactive = enabled && count > 1;
    if (compact) {
      return MergeSemantics(
        child: Semantics(
          label: 'Page'.tl,
          value: 'Page @page'.tlParams({'page': '$displayPage / $count'}),
          child: CallbackShortcuts(
            bindings: interactive
                ? {
                    const SingleActivator(LogicalKeyboardKey.home): () =>
                        onChanged(1),
                    const SingleActivator(LogicalKeyboardKey.end): () =>
                        onChanged(count),
                  }
                : const {},
            child: SizedBox(
              height: ReaderBottomBar.compactHeight,
              child: LayoutBuilder(
                builder: (context, constraints) => GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTapDown: interactive
                      ? (details) => onChanged(
                          _pageAt(
                            details.localPosition.dx,
                            constraints.maxWidth,
                            count,
                            reversed: reversed,
                          ),
                        )
                      : null,
                  onHorizontalDragUpdate: interactive
                      ? (details) => onChanged(
                          _pageAt(
                            details.localPosition.dx,
                            constraints.maxWidth,
                            count,
                            reversed: reversed,
                          ),
                        )
                      : null,
                  child: CustomPaint(
                    painter: _CompactProgressPainter(
                      progress: count <= 1
                          ? 0
                          : (displayPage - 1) / (count - 1),
                      reversed: reversed,
                      activeColor: Theme.of(context).colorScheme.primary,
                      inactiveColor: Theme.of(
                        context,
                      ).colorScheme.surfaceContainerHighest,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    return MergeSemantics(
      child: Semantics(
        label: 'Page'.tl,
        child: Directionality(
          // Reading direction is independent of the interface language.
          textDirection: reversed ? TextDirection.rtl : TextDirection.ltr,
          child: CallbackShortcuts(
            bindings: interactive
                ? {
                    const SingleActivator(LogicalKeyboardKey.home): () =>
                        onChanged(1),
                    const SingleActivator(LogicalKeyboardKey.end): () =>
                        onChanged(count),
                  }
                : const {},
            child: SizedBox(
              height: 48,
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: compact ? 8 : 6,
                  trackShape: compact
                      ? const RectangularSliderTrackShape()
                      : const RoundedRectSliderTrackShape(),
                  thumbShape: compact
                      ? SliderComponentShape.noThumb
                      : const RoundSliderThumbShape(enabledThumbRadius: 11),
                  overlayShape: compact
                      ? SliderComponentShape.noOverlay
                      : const RoundSliderOverlayShape(overlayRadius: 22),
                ),
                child: Slider(
                  padding: compact
                      ? EdgeInsets.zero
                      : const EdgeInsets.symmetric(horizontal: 24),
                  value: displayPage.toDouble(),
                  min: 1,
                  max: count.toDouble(),
                  divisions: count > 1 ? count - 1 : null,
                  onChanged: interactive
                      ? (value) => onChanged(value.round())
                      : null,
                  semanticFormatterCallback: (value) => 'Page @page'.tlParams({
                    'page': '${value.round()} / $count',
                  }),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

int _pageAt(double x, double width, int count, {required bool reversed}) {
  if (width <= 0 || count <= 1) return 1;
  final fraction = x.clamp(0, width) / width;
  final logicalFraction = reversed ? 1 - fraction : fraction;
  return (1 + (logicalFraction * (count - 1))).round().clamp(1, count);
}

class _CompactProgressPainter extends CustomPainter {
  const _CompactProgressPainter({
    required this.progress,
    required this.reversed,
    required this.activeColor,
    required this.inactiveColor,
  });
  final double progress;
  final bool reversed;
  final Color activeColor;
  final Color inactiveColor;
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2;
    final inactive = Paint()..color = inactiveColor;
    final active = Paint()..color = activeColor;
    canvas.drawRect(Rect.fromLTWH(0, y - 4, size.width, 8), inactive);
    final activeWidth = size.width * progress;
    final activeLeft = reversed ? size.width - activeWidth : 0.0;
    canvas.drawRect(Rect.fromLTWH(activeLeft, y - 4, activeWidth, 8), active);
  }

  @override
  bool shouldRepaint(covariant _CompactProgressPainter old) =>
      old.progress != progress ||
      old.reversed != reversed ||
      old.activeColor != activeColor ||
      old.inactiveColor != inactiveColor;
}

class ReaderPageInfo extends StatelessWidget {
  const ReaderPageInfo({
    super.key,
    required this.page,
    required this.maxPage,
    this.chapterTitle,
  });
  final int page, maxPage;
  final String? chapterTitle;
  @override
  Widget build(BuildContext context) {
    final chapter = chapterTitle;
    final pages = '$page/$maxPage';
    final shortTitle = chapter != null && chapter.characters.length > 8
        ? '${chapter.characters.take(8)}...'
        : chapter;
    return Semantics(
      label: chapter == null ? pages : '$chapter : $pages',
      excludeSemantics: true,
      child: Wrap(
        spacing: 4,
        alignment: WrapAlignment.end,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          if (shortTitle != null) ReaderInformationText(text: '$shortTitle :'),
          // A chapter title must never ellipsize the actual page numbers.
          ReaderInformationText(text: pages, maxLines: null),
        ],
      ),
    );
  }
}
