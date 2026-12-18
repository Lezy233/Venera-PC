import 'package:flutter/widgets.dart';

/// A mounted settings row that a search result can scroll to.
///
/// Rows register themselves while they are mounted, so a jump reaches a row
/// that is already built; [SettingsScrollBody] seeks the viewport for a row
/// that the lazy sliver list has not built yet. See `design-spec.md` §7.2.
class SettingsRowTarget {
  const SettingsRowTarget({
    required this.title,
    required this.context,
    required this.onReveal,
  });

  /// The title the row currently shows, which is what a jump matches.
  final String title;

  /// The row's own element; only valid while the row is mounted.
  final BuildContext context;

  /// Runs the row's arrival highlight. The scroll itself is the page's job.
  final VoidCallback onReveal;
}

/// The rows of one settings page that are currently built, by title.
class SettingsRowRegistry {
  final _targets = <SettingsRowTarget>[];

  void add(SettingsRowTarget target) => _targets.add(target);

  void remove(SettingsRowTarget target) => _targets.remove(target);

  /// The first mounted row titled [title], or `null` while it is not built.
  SettingsRowTarget? find(String title) {
    for (final target in _targets) {
      if (target.title == title && target.context.mounted) return target;
    }
    return null;
  }

  void clear() => _targets.clear();
}

/// Scroll target shared by a settings page sidebar and the page it opened.
///
/// The sidebar only records which row the user picked; the page below the
/// [SettingsJumpScope] consumes it. See `design-spec.md` §7.2.
class SettingsJumpController extends ChangeNotifier {
  final rows = SettingsRowRegistry();

  String? _pendingTitle;

  /// The row waiting to be revealed, or `null` when nothing is pending.
  String? get pendingTitle => _pendingTitle;

  /// Asks the page to reveal the row titled [title].
  void request(String title) {
    _pendingTitle = title;
    notifyListeners();
  }

  /// Consumes the pending request. Every path that handles a request calls
  /// this, so a row that is hidden or absent only leaves the page unmoved.
  String? takePending() {
    final title = _pendingTitle;
    _pendingTitle = null;
    return title;
  }

  /// Drops a request nobody consumed, for a page the user left or reopened
  /// without searching: its rows are no longer what the request meant.
  void discardPending() => _pendingTitle = null;
}

/// Carries a [SettingsJumpController] from a settings page to its rows.
class SettingsJumpScope extends InheritedNotifier<SettingsJumpController> {
  const SettingsJumpScope({
    super.key,
    required SettingsJumpController controller,
    required super.child,
  }) : super(notifier: controller);

  /// The controller, registering a dependency so the widget rebuilds when a
  /// jump is requested.
  static SettingsJumpController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SettingsJumpScope>()?.notifier;

  /// The controller without a dependency: rows only need it to register
  /// themselves, and the page drives the reveal.
  static SettingsJumpController? read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SettingsJumpScope>()?.notifier;
}
