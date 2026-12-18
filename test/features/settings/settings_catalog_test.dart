import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/features/settings/settings_catalog.dart';

/// Source files of the eight category pages, in [settingsCategoryTitles]
/// order. A new settings row is a literal here, so forgetting to describe it
/// in [settingsCatalog] fails this test instead of silently dropping the row
/// out of the settings search.
const _pageFiles = <String>[
  'lib/features/settings/reader.dart',
  'lib/features/settings/appearance.dart',
  'lib/features/settings/explore_settings.dart',
  'lib/features/settings/local_favorites.dart',
  'lib/features/settings/network.dart',
  'lib/features/settings/app.dart',
  'lib/features/settings/keyboard_shortcuts.dart',
  'lib/features/settings/about.dart',
];

/// Rows that are deliberately not in [settingsCatalog], with the reason.
///
/// Empty today: every row the scan finds carries a literal title that the
/// catalog describes. Add a title here only when it cannot be described —
/// a dynamic title the scan reads as a literal, or a row that is not a user
/// setting (a readout, a one-off action inside a panel) — and say why.
const _nonCatalogTitles = <String>{};

/// The five row widgets a category page declares a setting with.
final _rowCall = RegExp(
  r'\b(SwitchSetting|SelectSetting|SliderSetting|CallbackSetting|'
  r'PopupWindowSetting)(\.(?:preference|reader))?\s*\(',
);

const _identifier =
    r'abcdefghijklmnopqrstuvwxyz'
    r'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789_$';

/// Titles of every setting row [source] declares, in source order. Rows whose
/// title is not a literal (`null`) are dropped.
List<String> _literalTitles(String source) {
  final titles = <String>[];
  for (final match in _rowCall.allMatches(source)) {
    final args = _arguments(source, match.end - 1);
    if (args == null) continue;
    final title = _titleArgument(args);
    if (title != null) titles.add(title);
  }
  return titles;
}

/// The argument text of the call whose `(` is at [open], or `null` when the
/// parenthesis is unbalanced.
String? _arguments(String source, int open) {
  var depth = 0;
  for (var i = open; i < source.length; i++) {
    final char = source[i];
    if (char == '"' || char == "'") {
      i = _stringEnd(source, i);
      continue;
    }
    if (char == '/' && i + 1 < source.length) {
      if (source[i + 1] == '/') {
        i = source.indexOf('\n', i);
        if (i < 0) return null;
        continue;
      }
      if (source[i + 1] == '*') {
        i = source.indexOf('*/', i + 2);
        if (i < 0) return null;
        i++;
        continue;
      }
    }
    if (char == '(' || char == '{' || char == '[') {
      depth++;
      continue;
    }
    if (char == ')' || char == '}' || char == ']') {
      depth--;
      if (depth == 0) return char == ')' ? source.substring(open + 1, i) : null;
      if (depth < 0) return null;
    }
  }
  return null;
}

/// The index of the closing quote of the string literal opening at [open].
int _stringEnd(String source, int open) {
  final quote = source[open];
  var i = open + 1;
  while (i < source.length) {
    if (source[i] == r'\') {
      i += 2;
      continue;
    }
    if (source[i] == quote) return i;
    i++;
  }
  return source.length - 1;
}

/// The `title:` argument of a row call, when it is a string literal. `null`
/// means the title is computed (or absent) and needs an explicit decision.
String? _titleArgument(String args) {
  const key = 'title:';
  var depth = 0;
  for (var i = 0; i < args.length; i++) {
    final char = args[i];
    if (char == '"' || char == "'") {
      i = _stringEnd(args, i);
      continue;
    }
    if (char == '(' || char == '{' || char == '[') {
      depth++;
      continue;
    }
    if (char == ')' || char == '}' || char == ']') {
      depth--;
      continue;
    }
    if (depth != 0 || !args.startsWith(key, i)) continue;
    if (i > 0 && _identifier.contains(args[i - 1])) continue;
    var start = i + key.length;
    while (start < args.length && args[start].trim().isEmpty) {
      start++;
    }
    if (start >= args.length) return null;
    final quote = args[start];
    if (quote != '"' && quote != "'") return null;
    // A literal title may be followed by `.tl`; the source key is the literal.
    return args.substring(start + 1, _stringEnd(args, start));
  }
  return null;
}

void main() {
  final catalog = settingsCatalog;

  group('settingsCatalog', () {
    test('describes every row the eight category pages declare', () {
      final catalogTitles = catalog.map((entry) => entry.titleKey).toSet();
      final missing = <String>[];
      for (final file in _pageFiles) {
        final source = File(file).readAsStringSync();
        for (final title in _literalTitles(source)) {
          if (catalogTitles.contains(title)) continue;
          if (_nonCatalogTitles.contains(title)) continue;
          missing.add('$file: $title');
        }
      }
      expect(
        missing,
        isEmpty,
        reason:
            'These rows have no settingsCatalog entry, so the settings search '
            'cannot find them. Add an entry with at least two alias keywords '
            'and the option keys of a Select row.',
      );
    });

    test('the scan reads the rows of the pages that declare them', () {
      int count(String page) =>
          _literalTitles(File(page).readAsStringSync()).length;
      // A scanner that stopped matching would make the coverage test vacuous.
      var total = 0;
      for (final file in _pageFiles) {
        final rows = count(file);
        total += rows;
        if (file.endsWith('keyboard_shortcuts.dart')) {
          // That page renders its rows from the action registry, so it
          // declares none of these row widgets itself.
          expect(rows, 0);
        } else {
          expect(rows, greaterThan(0), reason: '$file declares no row');
        }
      }
      expect(total, greaterThan(60));
    });

    test('every entry has a page, a title key and at least two aliases', () {
      for (final entry in catalog) {
        expect(
          entry.page,
          inInclusiveRange(0, settingsCategoryTitles.length - 1),
          reason: '${entry.titleKey} points outside the category list',
        );
        expect(entry.titleKey, isNotEmpty);
        expect(
          entry.keywords.length,
          greaterThanOrEqualTo(2),
          reason: '${entry.titleKey} needs at least two alias keywords',
        );
        for (final keyword in entry.keywords) {
          expect(keyword.trim(), isNotEmpty);
        }
      }
    });

    test('every category has entries and no row is described twice', () {
      final seen = <String>{};
      for (final entry in catalog) {
        expect(
          seen.add('${entry.page}/${entry.titleKey}'),
          isTrue,
          reason: '${entry.titleKey} is described twice',
        );
      }
      for (var page = 0; page < settingsCategoryTitles.length; page++) {
        expect(
          catalog.where((entry) => entry.page == page),
          isNotEmpty,
          reason: '${settingsCategoryTitles[page]} has no searchable row',
        );
      }
    });

    test('the shortcut rows come from the shared action registry', () {
      final shortcuts = catalog.where(
        (entry) => entry.page == SettingsPageIndex.shortcuts,
      );
      // The page itself, its reset action and one row per shortcut action.
      expect(shortcuts.length, greaterThan(10));
      expect(
        shortcuts.map((entry) => entry.titleKey),
        contains('New tab'),
        reason: 'shortcut rows are indexed from shortcutActions',
      );
    });
  });

  group('searchSettings', () {
    test('matches titles, aliases, option values and category names', () {
      List<String> titles(String query) =>
          searchSettings(query).map((hit) => hit.entry.titleKey).toList();

      expect(titles('tab bar position'), contains('Tab bar position'));
      expect(titles('标签栏'), contains('Tab bar position'));
      expect(titles('sidebar'), contains('Tab bar position'));
      expect(titles('reduce motion'), contains('Reduce motion'));
      expect(titles('Compact'), contains('Favorite density'));
      expect(titles('appearance'), isNotEmpty);
      // Every word of a multi-word query has to match.
      expect(titles('tab zzz'), isEmpty);
      expect(titles('compact favorite'), contains('Favorite density'));
      expect(titles('tab position'), contains('Tab bar position'));
      expect(titles('   '), isEmpty);
    });

    test('ranks title matches above alias matches', () {
      final hits = searchSettings('shortcut');
      expect(hits, isNotEmpty);
      final firstAliasOnly = hits.indexWhere((hit) => !hit.inTitle);
      if (firstAliasOnly >= 0) {
        expect(hits.take(firstAliasOnly).every((hit) => hit.inTitle), isTrue);
        expect(hits.skip(firstAliasOnly).every((hit) => !hit.inTitle), isTrue);
      }
    });
  });
}
