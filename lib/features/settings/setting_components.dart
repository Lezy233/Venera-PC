import 'dart:async';
import 'dart:math' as math;
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/global_preference_store.dart';
import 'package:venera_next/foundation/preferences.dart';
import 'package:venera_next/foundation/reader_presets.dart';
import 'setting_field.dart';
import 'settings_jump.dart';
import 'settings_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_reorderable_grid_view/widgets/reorderable_builder.dart';
import 'package:venera_next/components/button.dart';
import 'package:venera_next/components/gesture.dart';
import 'package:venera_next/components/scroll.dart';
import 'package:venera_next/components/settings_save_state.dart';
import 'package:venera_next/components/message.dart';
import 'package:venera_next/components/pop_up_widget.dart';
import 'package:venera_next/components/select.dart';
import 'package:venera_next/design_system/shapes.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/widget_utils.dart';

const _savingIndicator = SizedBox.square(
  dimension: 18,
  child: CircularProgressIndicator(strokeWidth: 2),
);

/// Leading inset that centers settings content capped at
/// [AppSizes.settingsContentMaxWidth] inside a settings pane [width] wide.
/// Scroll views that cannot be built from slivers (for example a
/// `ReorderableListView`) apply it as horizontal padding so their viewport
/// still spans the whole pane.
double settingsContentHorizontalInset(double width) =>
    math.max(0, (width - AppSizes.settingsContentMaxWidth) / 2);

/// Root scroll view of a settings page: the viewport spans the whole settings
/// pane and only its content is centered and capped at
/// [AppSizes.settingsContentMaxWidth]. See `design-spec.md` §7.2.
///
/// The scrollbar belongs to the pane's viewport, so it must sit on the pane's
/// trailing edge instead of shrinking to the width of the centered content.
///
/// The page also owns the reveal of a settings search result: it consumes the
/// pending title of its [SettingsJumpScope], scrolls the matching row into
/// view and lets that row mark itself. A row the page renders under a
/// condition is simply not found, and the page stays where it is.
class SettingsScrollBody extends StatefulWidget {
  const SettingsScrollBody({
    super.key,
    required this.slivers,
    this.controller,
    this.cacheExtent,
  });

  final List<Widget> slivers;

  final ScrollController? controller;

  final double? cacheExtent;

  @override
  State<SettingsScrollBody> createState() => _SettingsScrollBodyState();
}

class _SettingsScrollBodyState extends State<SettingsScrollBody> {
  /// How far past the built rows the reveal walks before giving up. Groups
  /// hold their rows together, so one viewport per step reaches a long page's
  /// last row.
  static const _maxSeekSteps = 40;

  /// Retries while the viewport of a freshly opened page is still attaching.
  static const _maxAttachRetries = 3;

  ScrollController? _ownController;

  SettingsJumpController? _jump;

  bool _revealScheduled = false;

  bool _revealing = false;

  int _attachRetries = 0;

  ScrollController get _scrollController =>
      widget.controller ?? (_ownController ??= ScrollController());

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final jump = SettingsJumpScope.maybeOf(context);
    if (identical(jump, _jump)) return;
    _jump?.removeListener(_onJumpRequested);
    _jump = jump;
    jump?.addListener(_onJumpRequested);
    if (jump?.pendingTitle != null) _scheduleReveal();
  }

  @override
  void dispose() {
    _jump?.removeListener(_onJumpRequested);
    _ownController?.dispose();
    super.dispose();
  }

  void _onJumpRequested() => _scheduleReveal();

  void _scheduleReveal() {
    if (_revealScheduled) return;
    _revealScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _revealScheduled = false;
      unawaited(_reveal());
    });
  }

  bool get _reduceMotion =>
      MediaQuery.disableAnimationsOf(context) ||
      GlobalPreferenceStore(
        appdata.settings,
      ).read(AppearancePreferences.reduceMotion);

  Future<void> _reveal() async {
    final jump = _jump;
    if (jump == null || _revealing) return;
    final title = jump.pendingTitle;
    if (title == null) return;
    if (!_scrollController.hasClients) {
      if (_attachRetries++ < _maxAttachRetries) _scheduleReveal();
      return;
    }
    _attachRetries = 0;
    _revealing = true;
    final duration = _reduceMotion ? Duration.zero : AppMotion.normal;
    try {
      final target = await _findRow(jump, title);
      // Whether the row was hidden by a condition or never rendered, the jump
      // is over: the page stays open instead of reporting a failure.
      jump.takePending();
      if (target == null) return;
      // Mark the row as it enters view so the marker and the scroll read as
      // one arrival rather than two steps.
      target.onReveal();
      if (!target.context.mounted) return;
      await Scrollable.ensureVisible(
        target.context,
        alignment: 0.15,
        duration: duration,
        curve: Curves.easeOutCubic,
      );
    } finally {
      _revealing = false;
    }
    if (mounted && jump.pendingTitle != null) _scheduleReveal();
  }

  /// The row titled [title], seeking down the lazy sliver list when the row
  /// is past the build cache. Content that is not built has no element yet,
  /// so the only way to reach it is to bring it into the cache first.
  Future<SettingsRowTarget?> _findRow(
    SettingsJumpController jump,
    String title,
  ) async {
    var target = jump.rows.find(title);
    if (target != null) return target;
    final controller = _scrollController;
    final start = controller.position.pixels;
    for (var step = 0; step < _maxSeekSteps; step++) {
      final position = controller.position;
      final next = math.min(
        position.pixels + position.viewportDimension * 0.9,
        position.maxScrollExtent,
      );
      if (next <= position.pixels) break;
      controller.jumpTo(next);
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return null;
      target = jump.rows.find(title);
      if (target != null) return target;
    }
    // Nothing to reveal: leave the page at the offset the user had.
    if (controller.hasClients) controller.jumpTo(start);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return SmoothCustomScrollView(
      controller: _scrollController,
      cacheExtent: widget.cacheExtent,
      slivers: [
        SliverLayoutBuilder(
          builder: (context, constraints) {
            final inset = settingsContentHorizontalInset(
              constraints.crossAxisExtent,
            );
            return SliverPadding(
              padding: EdgeInsets.symmetric(horizontal: inset),
              sliver: SliverMainAxisGroup(slivers: widget.slivers),
            );
          },
        ),
      ],
    );
  }
}

/// One settings row: a label column and a control column.
/// See `design-spec.md` §7.2.
///
/// The label column is elastic and the control column keeps a fixed
/// [AppSizes.settingsControlColumnWidth] width, so every control shares one
/// trailing edge instead of sitting wherever the label happens to end:
/// switches, dropdowns and saving indicators hug the right edge of the
/// control column, and a segmented control fills it. When the row itself is
/// narrower than [AppSizes.settingsRowStackWidth] the columns stack
/// vertically so the title keeps its full width and the control keeps its own
/// row, starting at the row's leading padding.
///
/// A slider needs more room than the fixed column, so [fullWidthControl]
/// spends a second line on it: the label line carries [value] at its trailing
/// edge and the control fills the width below it.
class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.title,
    this.subtitle,
    this.help,
    this.control,
    this.value,
    this.fullWidthControl = false,
    this.onTap,
  });

  final String title;

  final String? subtitle;

  /// Long-form explanation; renders a help icon that opens a dialog.
  final String? help;

  /// The control rendered in the right column.
  final Widget? control;

  /// Readable value of the control, shown at the trailing edge of the label
  /// line when [fullWidthControl] leaves no control column to hold it.
  final String? value;

  /// Gives the control its own full-width line below the label instead of the
  /// fixed control column. See `design-spec.md` §7.2 (values are a slider plus
  /// a readable number).
  final bool fullWidthControl;

  /// Makes the whole row activate the control.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final control = this.control;
    return _SettingsRowShell(
      title: title,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final stacked = constraints.maxWidth < AppSizes.settingsRowStackWidth;
          final label = _label(context);
          final row = ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSizes.settingsRowMinHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.lg,
                vertical: AppSpacing.sm,
              ),
              child: fullWidthControl && control != null
                  ? _fullWidthControl(label, control)
                  : stacked || control == null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        label,
                        if (control != null) ...[
                          const SizedBox(height: AppSpacing.sm),
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: control,
                          ),
                        ],
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(child: label),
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
          if (onTap == null) return row;
          return ClickInkWell(onTap: onTap, child: row);
        },
      ),
    );
  }

  Widget _fullWidthControl(Widget label, Widget control) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: label),
          if (value != null) ...[
            const SizedBox(width: AppSpacing.lg),
            Text(value!, style: ts.s12),
          ],
        ],
      ),
      const SizedBox(height: AppSpacing.xs),
      control,
    ],
  );

  Widget _label(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Flexible(child: Text(title, style: ts.s14)),
            if (help != null) ...[
              const SizedBox(width: AppSpacing.xs),
              Tooltip(
                message: "Help".tl,
                child: Button.icon(
                  size: 18,
                  icon: const Icon(Icons.help_outline),
                  onPressed: () => _showHelp(context, help!),
                ),
              ),
            ],
          ],
        ),
        if (subtitle != null) ...[
          const SizedBox(height: AppSpacing.xs),
          Text(subtitle!, style: ts.s12.withColor(colors.onSurfaceVariant)),
        ],
      ],
    );
  }
}

/// Registers a settings row that is not a [SettingRow] — a `ListTile`, a
/// `SwitchListTile` — with the settings search jump, so a result can scroll
/// to it and mark it the same way. It draws nothing until the row is
/// revealed. See `design-spec.md` §7.2.
class SettingsJumpAnchor extends StatelessWidget {
  const SettingsJumpAnchor({
    super.key,
    required this.title,
    required this.child,
  });

  /// The title the row shows; a search result jumps to it.
  final String title;

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      _SettingsRowShell(title: title, child: child);
}

/// Makes one row findable by a settings search result: registers the row with
/// the enclosing [SettingsJumpScope] while it is mounted and marks it when
/// the page reveals it. The scroll itself belongs to the page.
class _SettingsRowShell extends StatefulWidget {
  const _SettingsRowShell({required this.title, required this.child});

  final String title;

  final Widget child;

  @override
  State<_SettingsRowShell> createState() => _SettingsRowShellState();
}

class _SettingsRowShellState extends State<_SettingsRowShell>
    with SingleTickerProviderStateMixin {
  /// How long the arrival marker lasts before the row is back to normal.
  static const _markDuration = Duration(milliseconds: 1200);

  /// 1 → 0 over [_markDuration]: the row carries the marker at its first
  /// frame and is back to the plain surface by the time the user reads it.
  late final AnimationController _mark = AnimationController(
    vsync: this,
    duration: _markDuration,
  );

  SettingsJumpController? _jump;

  SettingsRowTarget? _target;

  Timer? _markTimer;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attach(SettingsJumpScope.read(context));
  }

  @override
  void didUpdateWidget(_SettingsRowShell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.title != widget.title) _attach(_jump, force: true);
  }

  @override
  void dispose() {
    _markTimer?.cancel();
    _detach();
    _mark.dispose();
    super.dispose();
  }

  void _attach(SettingsJumpController? jump, {bool force = false}) {
    if (!force && identical(jump, _jump)) return;
    _detach();
    _jump = jump;
    if (jump == null) return;
    final target = SettingsRowTarget(
      title: widget.title,
      context: context,
      onReveal: _reveal,
    );
    _target = target;
    jump.rows.add(target);
  }

  void _detach() {
    final target = _target;
    if (target != null) _jump?.rows.remove(target);
    _target = null;
  }

  /// A settings search result jumped to this row: mark it briefly. The marker
  /// is a flat `accentContainer` wash, so nothing moves or pulses.
  void _reveal() {
    if (!mounted) return;
    _markTimer?.cancel();
    _markTimer = null;
    _mark.value = 1;
    if (_reduceMotion) {
      // No fade: hold the marker and drop it, so reduced motion sees a still
      // marker instead of a fade.
      _markTimer = Timer(_markDuration, () {
        if (mounted) _mark.value = 0;
      });
      return;
    }
    _mark.animateTo(0, curve: Curves.easeOutCubic);
  }

  bool get _reduceMotion =>
      MediaQuery.disableAnimationsOf(context) ||
      GlobalPreferenceStore(
        appdata.settings,
      ).read(AppearancePreferences.reduceMotion);

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _mark,
      builder: (context, child) {
        final mark = _mark.value;
        if (mark == 0) return child!;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.accentContainer.toOpacity(
              AppOpacity.selectedContainer * mark,
            ),
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

void _showHelp(BuildContext context, String help) {
  showDialog(
    context: context,
    builder: (context) {
      return ContentDialog(
        title: "Help".tl,
        content: Text(help).paddingHorizontal(16).fixWidth(double.infinity),
        actions: [Button.filled(onPressed: context.pop, child: Text("OK".tl))],
      );
    },
  );
}

/// A group of settings rows inside one raised panel.
/// See `design-spec.md` §7.2.
///
/// The panel is `contentSurfaceRaised` with an [AppRadius.lg] corner and a
/// 1px `contentBorder`; rows keep their own [SettingRow] padding and are
/// separated by a 1px line. Consecutive groups are [AppSpacing.xl] apart: the
/// group above leaves `AppSpacing.lg` below its panel and the one below
/// leaves `AppSpacing.sm` above its own. Wrapped in `.toSliver()` it slots
/// into the sliver list of a settings page, whose [SettingsScrollBody] still
/// owns the width cap and the scrollbar.
class SettingGroup extends StatelessWidget {
  const SettingGroup({super.key, required this.children});

  /// The rows of this group, stacked top to bottom.
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      // 16 + 8: two panels that touch are AppSpacing.xl apart, and the first
      // panel of a page still clears the app bar above it.
      padding: const EdgeInsets.only(top: AppSpacing.sm, bottom: AppSpacing.lg),
      // A Material rather than a painted box: rows that still paint ink (a
      // ListTile, a row's hover highlight) splash on the panel itself instead
      // of on the page behind it.
      child: Material(
        color: colors.contentSurfaceRaised,
        clipBehavior: Clip.antiAlias,
        shape: appSuperellipse(
          radius: AppRadius.lg,
          side: BorderSide(
            color: colors.contentBorder,
            width: AppSizes.hairline,
          ),
        ),
        child: SettingRowList(children: children),
      ),
    );
  }
}

/// Rows stacked vertically with a 1px line between neighbours: the interior
/// of a [SettingGroup]. A widget that renders several rows of its own (a
/// scoped preference block, a reorderable list of rows) uses this directly so
/// its rows keep the group's separators.
class SettingRowList extends StatelessWidget {
  const SettingRowList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0)
            Divider(
              height: AppSizes.hairline,
              thickness: AppSizes.hairline,
              indent: AppSpacing.lg,
              endIndent: AppSpacing.lg,
              color: colors.contentBorder,
            ),
          children[i],
        ],
      ],
    );
  }
}

/// Label rune budget per segment count. The control column is
/// [AppSizes.settingsControlColumnWidth] wide, so two segments hold about
/// 12 latin characters each and three segments about 6. A label over its
/// budget falls back to the dropdown, which shows the full value on tap
/// instead of truncating the segment.
const _segmentedLabelMaxRunes = <int, int>{2: 12, 3: 6};

/// Whether [options] are few enough and short enough to stay visible as
/// segments. See `design-spec.md` §7.2: 2–3 short labels use a segmented
/// control, 4+ choices or long labels use the dropdown.
bool _fitsSegmentedControl(Map<String, String> options) {
  final maxRunes = _segmentedLabelMaxRunes[options.length];
  if (maxRunes == null) return false;
  return options.values.every((label) => label.runes.length <= maxRunes);
}

/// Two or three short, mutually exclusive values rendered as always-visible
/// segments. See `design-spec.md` §7.2 (control chosen by semantics, not
/// history). The segments share the width they are given, so the control
/// fills the settings row's control column.
class _SettingSegmentedControl extends StatelessWidget {
  const _SettingSegmentedControl({
    required this.options,
    required this.value,
    required this.onSelected,
  });

  final Map<String, String> options;

  final String? value;

  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.xs),
      decoration: appSurface(
        color: colors.contentSurfaceRaised,
        side: BorderSide(color: colors.contentBorder),
        radius: AppRadius.md,
      ),
      child: Row(
        children: [
          for (final entry in options.entries)
            Expanded(child: _buildSegment(context, entry.key, entry.value)),
        ],
      ),
    );
  }

  Widget _buildSegment(BuildContext context, String key, String label) {
    final colors = Theme.of(context).colorScheme;
    final selected = key == value;
    return ClickInkWell(
      customBorder: appSuperellipse(radius: AppRadius.sm),
      onTap: () => onSelected(key),
      child: AnimatedContainer(
        duration: AppMotion.fast,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.md,
          vertical: AppSpacing.xs,
        ),
        decoration: appSurface(
          color: selected ? colors.accentContainer : Colors.transparent,
          radius: AppRadius.sm,
        ),
        child: AnimatedDefaultTextStyle(
          duration: AppMotion.fast,
          style: ts.s14
              .withColor(
                selected ? colors.onAccentContainer : colors.onSurfaceVariant,
              )
              .copyWith(
                fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              ),
          child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      ),
    );
  }
}

/// Own the actual save until it finishes, including during forced unmount.
/// Each edit joins appdata's queue immediately; a later successful snapshot
/// includes earlier edits and can repair an earlier persistence failure.
abstract class _SettingState<W extends StatefulWidget, T>
    extends SettingsSaveState<W> {
  final fields = SettingFieldStore(
    readSettings: () => appdata.settings,
    updateSettings: (change) => appdata.updateSettings(change),
  );
  SettingField<T> get field;
  VoidCallback? get onSaved;
  int _revision = 0;
  T? _preview;
  SettingField<T>? _previewField;
  bool get saving => savingSettings;
  T? get currentValue =>
      _preview != null && _previewField?.matches(field) == true
      ? _preview!
      : fields.read(field);
  Future<void> change(T value) async {
    if (!acceptsSettingsChanges) return;
    final target = field;
    final readerOwner = ReaderPresetStore(
      scope: target.scope,
      comicId: target.comicId,
      sourceKey: target.sourceKey,
    ).capture();
    final selected = appdata.settings.readerPresetId(readerOwner.selectionKey);
    final presetField = readerPresetPreferences.any((p) => p.key == target.key);
    final revision = ++_revision;
    setState(() {
      _preview = value;
      _previewField = target;
    });
    await saveSetting(
      (
        target.key,
        target.comicId,
        target.sourceKey,
        target.scope,
        target.preference,
      ),
      () => fields.save(target, value),
      onSaved: () => onSaved?.call(),
      requireCurrentForFeedback: presetField,
      isCurrent: () =>
          revision == _revision &&
          target.matches(field) &&
          (!presetField ||
              readerOwner.isCurrent &&
                  appdata.settings.readerPresetId(readerOwner.selectionKey) ==
                      selected),
    );
    if (revision == _revision) _preview = null;
    if (mounted) setState(() {});
  }

  Widget withSaveStatus(Widget child) => protectSettings(
    Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        child,
        if (hasSettingsSaveError)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: settingsSaveStatus,
          ),
      ],
    ),
  );
}

class SwitchSetting extends StatefulWidget {
  const SwitchSetting({
    super.key,
    required this.title,
    this.preference,
    required this.settingKey,
    this.onChanged,
    this.subtitle,
    this.comicId,
    this.comicSource,
    this.useDeviceSettings = false,
  });

  factory SwitchSetting.preference({
    Key? key,
    required String title,
    required Preference<bool> preference,
    VoidCallback? onChanged,
    String? subtitle,
  }) => SwitchSetting(
    key: key,
    title: title,
    settingKey: preference.key,
    preference: preference,
    onChanged: onChanged,
    subtitle: subtitle,
  );

  factory SwitchSetting.reader({
    Key? key,
    required String title,
    required Preference<bool> preference,
    VoidCallback? onChanged,
    String? comicId,
    String? comicSource,
    bool useDeviceSettings = false,
    String? subtitle,
  }) => SwitchSetting(
    key: key,
    title: title,
    settingKey: preference.key,
    preference: preference,
    onChanged: onChanged,
    comicId: comicId,
    comicSource: comicSource,
    useDeviceSettings: useDeviceSettings,
    subtitle: subtitle,
  );

  final Preference<bool>? preference;

  final String title;

  final String settingKey;

  final VoidCallback? onChanged;

  final String? subtitle;

  final String? comicId;

  final String? comicSource;

  final bool useDeviceSettings;

  @override
  State<SwitchSetting> createState() => _SwitchSettingState();
}

class _SwitchSettingState extends _SettingState<SwitchSetting, bool> {
  @override
  SettingField<bool> get field => SettingField.reader(
    key: widget.settingKey,
    preference: widget.preference,
    comicId: widget.comicId,
    sourceKey: widget.comicSource,
    useDeviceSettings: widget.useDeviceSettings,
  );
  @override
  VoidCallback? get onSaved => widget.onChanged;

  @override
  Widget build(BuildContext context) {
    final value = currentValue ?? false;
    return withSaveStatus(
      SettingRow(
        title: widget.title,
        subtitle: widget.subtitle,
        onTap: saving ? null : () => unawaited(change(!value)),
        control: saving
            ? _savingIndicator
            : Switch(value: value, onChanged: change),
      ),
    );
  }
}

class SelectSetting extends StatefulWidget {
  const SelectSetting({
    super.key,
    required this.title,
    this.preference,
    required this.settingKey,
    required this.optionTranslation,
    this.onChanged,
    this.help,
    this.comicId,
    this.comicSource,
    this.useDeviceSettings = false,
  });

  factory SelectSetting.preference({
    Key? key,
    required String title,
    required Preference<String?> preference,
    VoidCallback? onChanged,
    required Map<String, String> optionTranslation,
    String? help,
  }) => SelectSetting(
    key: key,
    title: title,
    settingKey: preference.key,
    preference: preference,
    onChanged: onChanged,
    optionTranslation: optionTranslation,
    help: help,
  );

  factory SelectSetting.reader({
    Key? key,
    required String title,
    required Preference<String?> preference,
    VoidCallback? onChanged,
    String? comicId,
    String? comicSource,
    bool useDeviceSettings = false,
    required Map<String, String> optionTranslation,
    String? help,
  }) => SelectSetting(
    key: key,
    title: title,
    settingKey: preference.key,
    preference: preference,
    onChanged: onChanged,
    comicId: comicId,
    comicSource: comicSource,
    useDeviceSettings: useDeviceSettings,
    optionTranslation: optionTranslation,
    help: help,
  );

  final Preference<String?>? preference;

  final String title;

  final String settingKey;

  final Map<String, String> optionTranslation;

  final VoidCallback? onChanged;

  final String? help;

  final String? comicId;

  final String? comicSource;

  final bool useDeviceSettings;

  @override
  State<SelectSetting> createState() => _SelectSettingState();
}

class _SelectSettingState extends _SettingState<SelectSetting, String?> {
  @override
  SettingField<String?> get field => SettingField.reader(
    key: widget.settingKey,
    preference: widget.preference,
    comicId: widget.comicId,
    sourceKey: widget.comicSource,
    useDeviceSettings: widget.useDeviceSettings,
  );
  @override
  VoidCallback? get onSaved => widget.onChanged;

  void _select(String? selected) {
    if (selected == null) return;
    if (!widget.optionTranslation.containsKey(selected)) return;
    unawaited(change(selected));
  }

  @override
  Widget build(BuildContext context) {
    final options = Map<String, String>.of(widget.optionTranslation);
    final value = currentValue;
    final Widget control;
    if (saving) {
      control = _savingIndicator;
    } else if (_fitsSegmentedControl(options)) {
      // Two or three short, mutually exclusive values: every segment stays
      // visible and a single click picks one.
      control = _SettingSegmentedControl(
        options: options,
        value: value,
        onSelected: _select,
      );
    } else {
      final target = field;
      control = Select(
        current: options[value] ?? "None".tl,
        values: options.values.toList(),
        minWidth: 64,
        onTap: (index) {
          if (mounted &&
              target.matches(field) &&
              index >= 0 &&
              index < options.length) {
            _select(options.keys.elementAt(index));
          }
        },
      );
    }
    return withSaveStatus(
      SettingRow(title: widget.title, help: widget.help, control: control),
    );
  }
}

class SliderSetting extends StatefulWidget {
  const SliderSetting({
    super.key,
    required this.title,
    this.preference,
    required this.settingsIndex,
    required this.interval,
    required this.min,
    required this.max,
    this.onChanged,
    this.comicId,
    this.comicSource,
    this.useDeviceSettings = false,
    this.valueFormatter,
  });

  factory SliderSetting.preference({
    Key? key,
    required String title,
    required NumericPreference preference,
    VoidCallback? onChanged,
    String Function(double)? valueFormatter,
  }) => SliderSetting(
    key: key,
    title: title,
    settingsIndex: preference.key,
    preference: preference,
    onChanged: onChanged,
    valueFormatter: valueFormatter,
    interval: preference.step,
    min: preference.min,
    max: preference.max,
  );

  factory SliderSetting.reader({
    Key? key,
    required String title,
    required NumericPreference preference,
    VoidCallback? onChanged,
    String? comicId,
    String? comicSource,
    bool useDeviceSettings = false,
    String Function(double)? valueFormatter,
  }) => SliderSetting(
    key: key,
    title: title,
    settingsIndex: preference.key,
    preference: preference,
    onChanged: onChanged,
    comicId: comicId,
    comicSource: comicSource,
    useDeviceSettings: useDeviceSettings,
    valueFormatter: valueFormatter,
    interval: preference.step,
    min: preference.min,
    max: preference.max,
  );

  final Preference<num>? preference;

  final String title;

  final String settingsIndex;

  final double interval;

  final double min;

  final double max;

  final VoidCallback? onChanged;

  final String? comicId;

  final String? comicSource;

  final bool useDeviceSettings;

  final String Function(double value)? valueFormatter;

  @override
  State<SliderSetting> createState() => _SliderSettingState();
}

class _SliderSettingState extends _SettingState<SliderSetting, num> {
  @override
  SettingField<num> get field => SettingField.reader(
    key: widget.settingsIndex,
    preference: widget.preference,
    comicId: widget.comicId,
    sourceKey: widget.comicSource,
    useDeviceSettings: widget.useDeviceSettings,
  );
  @override
  VoidCallback? get onSaved => widget.onChanged;

  @override
  Widget build(BuildContext context) {
    final value = currentValue!.toDouble();
    return withSaveStatus(
      SettingRow(
        title: widget.title,
        // A slider needs the full width, so the readable value takes the
        // trailing edge of the label line instead of a control column.
        value: widget.valueFormatter?.call(value) ?? value.toString(),
        fullWidthControl: true,
        control: Slider(
          value: value,
          onChanged: change,
          divisions: ((widget.max - widget.min) / widget.interval).toInt(),
          min: widget.min,
          max: widget.max,
        ),
      ),
    );
  }
}

class PopupWindowSetting extends StatelessWidget {
  const PopupWindowSetting({
    super.key,
    required this.title,
    required this.builder,
  });

  final Widget Function() builder;

  final String title;

  @override
  Widget build(BuildContext context) {
    return SettingRow(
      title: title,
      control: const Icon(Icons.arrow_right),
      onTap: () {
        SettingsPage.openEditor(context, title: title, builder: builder);
      },
    );
  }
}

class MultiPagesFilter extends StatefulWidget {
  const MultiPagesFilter({
    super.key,
    required this.title,
    required this.preference,
    required this.pages,
  });

  final String title;

  final Preference<List<String>?> preference;

  // key - name
  final Map<String, String> pages;

  @override
  State<MultiPagesFilter> createState() => _MultiPagesFilterState();
}

class _MultiPagesFilterState
    extends _SettingState<MultiPagesFilter, List<String>?> {
  @override
  SettingField<List<String>?> get field =>
      SettingField(key: widget.preference.key, preference: widget.preference);
  @override
  VoidCallback? get onSaved => null;

  late List<String> keys;

  @override
  void initState() {
    keys = List<String>.from(fields.read<List<String>?>(field) ?? const []);
    keys.remove("");
    super.initState();
  }

  @override
  void dispose() {
    scrollController.dispose();
    super.dispose();
  }

  var reorderWidgetKey = UniqueKey();
  var scrollController = ScrollController();
  final _key = GlobalKey();

  @override
  Widget build(BuildContext context) {
    var tiles = keys.map((e) => buildItem(e)).toList();

    var view = ReorderableBuilder<String>(
      key: reorderWidgetKey,
      scrollController: scrollController,
      longPressDelay: App.isDesktop
          ? const Duration(milliseconds: 100)
          : const Duration(milliseconds: 500),
      dragChildBoxDecoration: BoxDecoration(
        // E-13: the third-party `dragChildBoxDecoration` is locked to
        // `BoxDecoration?`, so the proxy keeps a plain box; only the shadow
        // color comes from the theme (`design-spec.md` §2.6).
        color: Theme.of(context).colorScheme.surfaceContainer,
        boxShadow: [
          BoxShadow(
            color: Theme.of(context).colorScheme.shadow.withValues(alpha: 0.12),
            blurRadius: 5,
            offset: const Offset(0, 2),
            spreadRadius: 2,
          ),
        ],
      ),
      onReorder: (reorderFunc) {
        setState(() {
          keys = List.from(reorderFunc(keys));
        });
        updateSetting();
      },
      children: tiles,
      builder: (children) {
        return GridView(
          key: _key,
          controller: scrollController,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 1,
            mainAxisExtent: 48,
          ),
          children: children,
        );
      },
    );

    return withSettingsSaveFeedback(
      protectSettings(
        PopUpWidgetScaffold(
          title: widget.title,
          onBack: leaveSettings,
          tailing: [
            if (keys.length < widget.pages.length)
              TextButton.icon(
                label: Text("Add".tl),
                icon: const Icon(Icons.add),
                onPressed: showAddDialog,
              ),
          ],
          body: view,
        ),
      ),
    );
  }

  Widget buildItem(String key) {
    Widget removeButton = Padding(
      padding: const EdgeInsets.only(right: 8),
      child: IconButton(
        onPressed: () {
          setState(() {
            keys.remove(key);
          });
          updateSetting();
        },
        icon: const Icon(Icons.delete_outline),
      ),
    );

    return ListTile(
      title: Text(widget.pages[key] ?? "(Invalid) $key"),
      key: Key(key),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [removeButton, const Icon(Icons.drag_handle)],
      ),
    );
  }

  void showAddDialog() {
    var canAdd = <String, String>{};
    widget.pages.forEach((key, value) {
      if (!keys.contains(key)) {
        canAdd[key] = value;
      }
    });
    var selected = <String>[];
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return ContentDialog(
              title: "Add".tl,
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: canAdd.entries
                    .map(
                      (e) => CheckboxListTile(
                        value: selected.contains(e.key),
                        title: Text(e.value),
                        key: Key(e.key),
                        onChanged: (value) {
                          setState(() {
                            if (value!) {
                              selected.add(e.key);
                            } else {
                              selected.remove(e.key);
                            }
                          });
                        },
                      ),
                    )
                    .toList(),
              ),
              actions: [
                if (selected.length < canAdd.length)
                  TextButton(
                    child: Text("Select All".tl),
                    onPressed: () {
                      setState(() {
                        selected = canAdd.keys.toList();
                      });
                    },
                  )
                else
                  TextButton(
                    child: Text("Deselect All".tl),
                    onPressed: () {
                      setState(() {
                        selected.clear();
                      });
                    },
                  ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: selected.isNotEmpty
                      ? () {
                          if (!mounted) return;
                          this.setState(() {
                            keys.addAll(selected);
                          });
                          updateSetting();
                          Navigator.pop(context);
                        }
                      : null,
                  child: Text("Add".tl),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void updateSetting() {
    unawaited(change(List<String>.of(keys)));
  }
}

class CallbackSetting extends StatelessWidget {
  const CallbackSetting({
    super.key,
    required this.title,
    required this.callback,
    required this.actionTitle,
    this.subtitle,
  });

  final String title;

  final String? subtitle;

  final VoidCallback callback;

  final String actionTitle;

  @override
  Widget build(BuildContext context) {
    return SettingRow(
      title: title,
      subtitle: subtitle,
      control: Button.normal(
        onPressed: callback,
        child: Text(actionTitle),
      ).fixHeight(28),
      onTap: callback,
    );
  }
}

class SettingPartTitle extends StatelessWidget {
  const SettingPartTitle({super.key, required this.title, required this.icon});

  final String title;

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    // The panel of the group below carries the separation; the title only
    // names it, so no rule is drawn across the settings column. The group
    // above leaves `AppSpacing.lg` below its panel, so `AppSpacing.sm` here
    // keeps the title [AppSpacing.xl] away from that panel and close to its
    // own. See `design-spec.md` §7.2.
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          0,
        ),
        child: Row(
          children: [
            Icon(icon, size: 24),
            const SizedBox(width: AppSpacing.sm),
            Flexible(child: Text(title, style: ts.s18)),
          ],
        ),
      ),
    );
  }
}
