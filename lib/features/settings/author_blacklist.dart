import 'package:flutter/material.dart';
import 'package:venera_next/components/message.dart';
import 'package:venera_next/components/pop_up_widget.dart';
import 'package:venera_next/components/settings_save_state.dart';
import 'package:venera_next/features/comic_source/source_author_rules.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/global_preference_store.dart';
import 'package:venera_next/foundation/preferences.dart';
import 'package:venera_next/foundation/translations.dart';

List<String> _readUserBlacklist() => GlobalPreferenceStore(
  appdata.settings,
).read(AuthorPreferences.titleBlacklist).toList();

Future<void> _saveUserBlacklist(
  List<String> Function(List<String> current) change,
) => appdata.updateSettings((draft) {
  final store = GlobalPreferenceStore(draft);
  final current = store.read(AuthorPreferences.titleBlacklist).toList();
  store.write(AuthorPreferences.titleBlacklist, change(current));
});

Future<void> _addUserBlacklistTerm(String raw) {
  final term = normalizeAuthorMetadataTerm(raw);
  if (term.isEmpty) return Future.value();
  return _saveUserBlacklist((current) {
    if (!current.contains(term)) current.add(term);
    return current;
  });
}

Future<void> _removeUserBlacklistTerm(String term) =>
    _saveUserBlacklist((current) {
      final normalized = normalizeAuthorMetadataTerm(term);
      current.removeWhere(
        (entry) => normalizeAuthorMetadataTerm(entry) == normalized,
      );
      return current;
    });

Future<void> _restoreDefaultBlacklist() => _saveUserBlacklist((_) => []);

class AuthorBlacklistSettings extends StatefulWidget {
  const AuthorBlacklistSettings({super.key});

  @override
  State<AuthorBlacklistSettings> createState() =>
      _AuthorBlacklistSettingsState();
}

class _AuthorBlacklistSettingsState
    extends SettingsSaveState<AuthorBlacklistSettings> {
  @override
  void initState() {
    super.initState();
    appdata.settings.addListener(_refresh);
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  void _add() {
    if (!acceptsSettingsChanges) return;
    showDialog<void>(
      context: context,
      builder: (_) => const _AddAuthorBlacklistDialog(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final terms = _readUserBlacklist();
    return withSettingsSaveFeedback(
      protectSettings(
        PopUpWidgetScaffold(
          title: 'Author title blacklist'.tl,
          onBack: leaveSettings,
          tailing: [
            TextButton.icon(
              onPressed: _add,
              icon: const Icon(Icons.add),
              label: Text('Add'.tl),
            ),
          ],
          body: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _SectionTitle(title: 'Custom'.tl),
                if (terms.isEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                    child: Text('No custom entries'.tl),
                  )
                else
                  for (final term in terms)
                    ListTile(
                      title: Text(term),
                      trailing: IconButton(
                        tooltip: 'Delete'.tl,
                        icon: const Icon(Icons.close),
                        onPressed: () => saveSetting(
                          ('delete', term),
                          () => _removeUserBlacklistTerm(term),
                        ),
                      ),
                    ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: TextButton.icon(
                      onPressed: terms.isEmpty
                          ? null
                          : () => saveSetting(
                              'restore-defaults',
                              _restoreDefaultBlacklist,
                            ),
                      icon: const Icon(Icons.restore),
                      label: Text('Restore defaults'.tl),
                    ),
                  ),
                ),
                const Divider(height: 1),
                _SectionTitle(title: 'Built-in'.tl),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                  child: Text(
                    'Read-only built-in terms used when deriving an author from a title.'
                        .tl,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ),
                for (final term in builtInAuthorBlacklistEntries)
                  ListTile(
                    dense: true,
                    enabled: false,
                    title: Text(term),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    appdata.settings.removeListener(_refresh);
    super.dispose();
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.title});
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
    child: Text(title, style: Theme.of(context).textTheme.titleSmall),
  );
}

class _AddAuthorBlacklistDialog extends StatefulWidget {
  const _AddAuthorBlacklistDialog();

  @override
  State<_AddAuthorBlacklistDialog> createState() =>
      _AddAuthorBlacklistDialogState();
}

class _AddAuthorBlacklistDialogState
    extends SettingsSaveState<_AddAuthorBlacklistDialog> {
  final _controller = TextEditingController();
  String? _error;

  Future<void> _add() async {
    if (!acceptsSettingsChanges || savingSettings || hasSettingsSaveError) {
      return;
    }
    final raw = _controller.text;
    final term = normalizeAuthorMetadataTerm(raw);
    if (term.isEmpty) {
      setState(() => _error = 'Enter a term'.tl);
      return;
    }
    if (_readUserBlacklist().contains(term)) {
      setState(() => _error = 'Term already exists'.tl);
      return;
    }
    await saveSetting(
      ('add', term),
      () => _addUserBlacklistTerm(raw),
      onSaved: () => WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) leaveSettings();
      }),
    );
  }

  @override
  Widget build(BuildContext context) => protectSettings(
    ContentDialog(
      title: 'Add to blacklist'.tl,
      content: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: TextField(
          controller: _controller,
          enabled: !savingSettings && !hasSettingsSaveError,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            labelText: 'Term'.tl,
            errorText: _error,
          ),
          onChanged: (_) {
            if (_error != null) setState(() => _error = null);
          },
        ),
      ),
      actions: [
        settingsSaveStatus,
        FilledButton(
          onPressed: savingSettings || hasSettingsSaveError ? null : _add,
          child: Text('Add'.tl),
        ),
      ],
    ),
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
