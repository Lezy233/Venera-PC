import 'package:flutter/material.dart';
import 'package:venera_next/components/desktop_chrome.dart';
import 'package:venera_next/components/floating_nav_scope.dart';
import 'package:venera_next/components/workspace_page_scope.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/widget_utils.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:window_manager/window_manager.dart';

class ReaderTopBar extends StatelessWidget {
  const ReaderTopBar({
    super.key,
    required this.title,
    this.chapterTitle,
    required this.actions,
    required this.onBack,
  });
  final String title;
  final String? chapterTitle;
  final List<Widget> actions;
  final VoidCallback onBack;

  /// Whether the desktop shell around this bar already renders the page's back
  /// control: the merged workspace row, the sidebar header or the folded
  /// floating nav capsule (`design-spec.md` §7.1). Immersive reading hides
  /// every shell surface, so the reader keeps its own back then (§7.4).
  bool _shellOwnsBack(BuildContext context) =>
      shellProvidesPageBack(context) &&
      DesktopChromeScope.maybeOf(context)?.readerActions?.immersive != true;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.colorScheme.surface,
      child: Container(
        padding: EdgeInsets.only(top: context.padding.top),
        decoration: BoxDecoration(
          color: context.colorScheme.surface.toOpacity(0.92),
          border: Border(
            bottom: BorderSide(
              color: context.colorScheme.outlineVariant,
              width: AppSizes.hairline,
            ),
          ),
        ),
        child: Padding(
          padding: EdgeInsets.only(
            left: context.padding.left,
            right: context.padding.right,
          ),
          // The blank band of the tool row drags the window, exactly like an
          // `Appbar`: the drag layer fills the row and the interactive row
          // above is hit-tested first, so the back button, the title and the
          // tools keep priority (`design-spec.md` §4, §7.1).
          child: Stack(
            fit: StackFit.expand,
            children: [
              const DragToMoveArea(
                key: FloatingNavScope.headerDragAreaKey,
                child: SizedBox.expand(),
              ),
              // While the folded capsule overlays the content, the tool row
              // shares its horizontal band and yields the capsule's width on
              // the leading side; the title and the trailing tools keep their
              // place (`design-spec.md` §4).
              FloatingNavLeadingYield(
                key: FloatingNavScope.headerInsetKey,
                inset: FloatingNavScope.headerLeadingInsetOf(context),
                child: Row(
                  children: [
                    const SizedBox(width: 8),
                    if (!_shellOwnsBack(context)) ...[
                      BackButton(onPressed: onBack),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      // The title shrink-wraps, so the rest of the band stays
                      // a blank window-drag area.
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: chapterTitle == null
                            ? Text(
                                title,
                                style: ts.s18,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    title,
                                    style: ts.s16,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    chapterTitle!,
                                    style: ts.s12,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ],
                              ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ...actions,
                    const SizedBox(width: 8),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
