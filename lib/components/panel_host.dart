import 'package:flutter/widgets.dart';

/// Marks the content a floating panel host renders as its entry page.
///
/// Third-level and deeper settings no longer enter page navigation; they open
/// in a centered floating panel (`design-spec.md` §4, §7.2). The panel header
/// owns the title and the close action, so the page hosted as the panel's
/// entry drops its own chrome (title bar, back button) and keeps only its body
/// and its own actions.
///
/// Pages pushed *inside* the panel are panel-internal navigation: they are
/// built outside this scope and keep their own title bar and back button.
class PanelHostScope extends InheritedWidget {
  const PanelHostScope({super.key, required super.child});

  static bool isPanelEntry(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PanelHostScope>() != null;

  @override
  bool updateShouldNotify(covariant PanelHostScope oldWidget) => false;
}
