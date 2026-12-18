import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:venera_next/components/appbar.dart';
import 'package:venera_next/components/gesture.dart';
import 'package:venera_next/design_system/tokens.dart';
import 'package:venera_next/foundation/app.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/context.dart';
import 'package:venera_next/foundation/shortcuts/shortcut_registry.dart';
import 'package:venera_next/foundation/shortcuts/shortcut_store.dart';
import 'package:venera_next/foundation/translations.dart';
import 'package:venera_next/foundation/widget_utils.dart';
import 'setting_components.dart';

class KeyboardShortcutsSettings extends StatefulWidget {
  const KeyboardShortcutsSettings({super.key});
  @override
  State<KeyboardShortcutsSettings> createState() =>
      _KeyboardShortcutsSettingsState();
}

class _KeyboardShortcutsSettingsState extends State<KeyboardShortcutsSettings> {
  final _store = const ShortcutStore();
  final _focus = FocusNode();
  String? _capturing;
  String? _replacing;
  String? _error;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    appdata.settings.addListener(_refresh);
    _focus.addListener(_captureFocusChanged);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _captureFocusChanged() {
    if (!mounted || _focus.hasFocus || _capturing == null) return;
    setState(() {
      _capturing = null;
      _error = null;
    });
    if (identical(shortcutCaptureOwner.value, this)) {
      shortcutCaptureOwner.value = null;
    }
  }

  @override
  void dispose() {
    appdata.settings.removeListener(_refresh);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (identical(shortcutCaptureOwner.value, this)) {
        shortcutCaptureOwner.value = null;
      }
    });
    _focus.removeListener(_captureFocusChanged);
    _focus.dispose();
    super.dispose();
  }

  void _capture(String id, [String? replacing]) {
    setState(() {
      _capturing = id;
      _replacing = replacing;
      _error = null;
    });
    shortcutCaptureOwner.value = this;
    _focus.requestFocus();
  }

  Future<void> _edit(Future<ShortcutAction?> Function() change) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final conflict = await change();
      if (!mounted) return;
      setState(() {
        if (conflict == null) {
          _capturing = null;
          _error = null;
          if (identical(shortcutCaptureOwner.value, this)) {
            shortcutCaptureOwner.value = null;
          }
        } else {
          _error = 'Already used by “@action”'.tlParams({
            'action': conflict.titleKey.tl,
          });
        }
      });
    } catch (error) {
      if (mounted) context.showMessage(message: '${'Error'.tl}: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  KeyEventResult _key(FocusNode node, KeyEvent event) {
    final id = _capturing;
    if (id == null) return KeyEventResult.ignored;
    if (event.logicalKey == LogicalKeyboardKey.escape) {
      if (event is KeyDownEvent) {
        setState(() {
          _capturing = null;
          _error = null;
          if (identical(shortcutCaptureOwner.value, this)) {
            shortcutCaptureOwner.value = null;
          }
        });
      }
      return KeyEventResult.handled;
    }
    if (event is KeyDownEvent &&
        !_busy &&
        !ShortcutCodec.isModifier(event.logicalKey)) {
      final binding = ShortcutCodec.capture(event);
      final replacing = _replacing;
      unawaited(
        _edit(
          () => replacing == null
              ? _store.add(id, binding)
              : _store.replace(id, replacing, binding),
        ),
      );
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final effective = _store.effective;
    final defaults = {
      for (final action in shortcutActions)
        action.id: action.bindingsForPlatform(macOS: App.isMacOS),
    };
    bool isDefault(String id) =>
        _sameShortcutSet(effective[id]!, defaults[id]!);
    final anyChanged = shortcutActions.any((a) => !isDefault(a.id));
    return Focus(
      focusNode: _focus,
      onKeyEvent: _key,
      child: Material(
        child: SettingsScrollBody(
          slivers: [
            SliverAppbar(
              title: Text('Keyboard shortcuts'.tl),
              actions: [
                TextButton(
                  onPressed: _busy || !anyChanged
                      ? null
                      : () => _edit(() async {
                          await _store.reset();
                          return null;
                        }),
                  child: Text('Reset all shortcuts'.tl),
                ),
              ],
            ),
            for (final group in ShortcutContext.values) ...[
              SettingPartTitle(
                title:
                    (group == ShortcutContext.global
                            ? 'Global shortcuts'
                            : 'Reader shortcuts')
                        .tl,
                icon: group == ShortcutContext.global
                    ? Icons.keyboard
                    : Icons.menu_book,
              ),
              SettingGroup(
                children: [
                  for (final action in shortcutActions.where(
                    (a) => a.context == group,
                  ))
                    SettingsJumpAnchor(
                      title: action.titleKey.tl,
                      child: _ShortcutRow(
                        key: ValueKey(action.id),
                        action: action,
                        bindings: effective[action.id]!,
                        busy: _busy,
                        atDefault: isDefault(action.id),
                        capturing: _capturing == action.id,
                        error: _capturing == action.id ? _error : null,
                        onCapture: (replacing) =>
                            _capture(action.id, replacing),
                        onRemove: (code) =>
                            _edit(() => _store.remove(action.id, code)),
                        onReset: () => _edit(() async {
                          await _store.reset(action.id);
                          return null;
                        }),
                      ),
                    ),
                ],
              ).toSliver(),
            ],
          ],
        ),
      ),
    );
  }
}

bool _sameShortcutSet(List<SingleActivator> a, List<SingleActivator> b) {
  final left = a.map(ShortcutCodec.encode).toSet();
  final right = b.map(ShortcutCodec.encode).toSet();
  return left.length == right.length && left.containsAll(right);
}

/// One shortcut action on a single settings row: the action name on the left,
/// the keycap chips, the `+` button and the reset icon on the right.
/// See `design-spec.md` §7.2.
///
/// The chips keep [ValueKey]s of their own so a test and the capture state can
/// address one binding; a hint line (capture prompt and conflict) only appears
/// while this row is capturing.
class _ShortcutRow extends StatelessWidget {
  const _ShortcutRow({
    super.key,
    required this.action,
    required this.bindings,
    required this.busy,
    required this.atDefault,
    required this.capturing,
    required this.error,
    required this.onCapture,
    required this.onRemove,
    required this.onReset,
  });

  final ShortcutAction action;

  final List<SingleActivator> bindings;

  final bool busy;

  /// Whether the effective bindings match the platform default set, in which
  /// case resetting has nothing to restore and stays disabled.
  final bool atDefault;

  final bool capturing;

  final String? error;

  /// Start capture; a non-null code replaces that binding instead of adding.
  final ValueChanged<String?> onCapture;

  final ValueChanged<String> onRemove;

  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final title = action.titleKey.tl;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minHeight: AppSizes.settingsRowMinHeight,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.sm,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Tooltip(
                    message: title,
                    child: Text(
                      title,
                      style: ts.s14,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.md),
                Flexible(
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: bindings.isEmpty
                        ? Text(
                            'No shortcut'.tl,
                            style: ts.s12.withColor(colors.onSurfaceVariant),
                          )
                        : Wrap(
                            alignment: WrapAlignment.end,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            spacing: AppSpacing.xs,
                            runSpacing: AppSpacing.xs,
                            children: [
                              for (final binding in bindings)
                                _ShortcutKeycap(
                                  key: ValueKey(
                                    'shortcut-binding-${action.id}-${ShortcutCodec.encode(binding)}',
                                  ),
                                  label: ShortcutCodec.format(
                                    binding,
                                    macOS: App.isMacOS,
                                  ),
                                  onReplace: busy
                                      ? null
                                      : () => onCapture(
                                          ShortcutCodec.encode(binding),
                                        ),
                                  onRemove: busy
                                      ? null
                                      : () => onRemove(
                                          ShortcutCodec.encode(binding),
                                        ),
                                ),
                            ],
                          ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                IconButton(
                  key: ValueKey('shortcut-add-${action.id}'),
                  tooltip: 'Add shortcut'.tl,
                  visualDensity: VisualDensity.compact,
                  iconSize: 20,
                  icon: const Icon(Icons.add),
                  onPressed: busy ? null : () => onCapture(null),
                ),
                IconButton(
                  tooltip: 'Reset shortcut'.tl,
                  visualDensity: VisualDensity.compact,
                  iconSize: 20,
                  icon: const Icon(Icons.restore),
                  onPressed: busy || atDefault ? null : onReset,
                ),
              ],
            ),
            if (capturing) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Press a new shortcut…'.tl,
                style: ts.s12.withColor(colors.onSurfaceVariant),
              ),
              if (error != null)
                Text(error!, style: ts.s12.withColor(colors.error)),
            ],
          ],
        ),
      ),
    );
  }
}

/// A keycap-shaped chip: the formatted chord replaces the binding on click,
/// the trailing cross removes it. Both carry their own tooltip.
class _ShortcutKeycap extends StatelessWidget {
  const _ShortcutKeycap({
    super.key,
    required this.label,
    required this.onReplace,
    required this.onRemove,
  });

  final String label;

  final VoidCallback? onReplace;

  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(AppRadius.pill);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.contentSurfaceHigh,
        borderRadius: radius,
        border: Border.all(
          color: colors.contentBorder,
          width: AppSizes.hairline,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // A keycap never pushes the row out: a chord wider than the space
          // left for it ellipsizes instead.
          Flexible(
            child: ClickInkWell(
              onTap: onReplace,
              borderRadius: radius,
              splashFactory: NoSplash.splashFactory,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs,
                ),
                child: Text(
                  label,
                  style: ts.s12,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ),
          Tooltip(
            message: 'Remove shortcut'.tl,
            child: ClickInkWell(
              onTap: onRemove,
              borderRadius: radius,
              splashFactory: NoSplash.splashFactory,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.xs,
                  AppSpacing.xs,
                  AppSpacing.sm,
                  AppSpacing.xs,
                ),
                child: Icon(
                  Icons.close,
                  size: 16,
                  color: onRemove == null
                      ? colors.disabledForeground
                      : colors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
