import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/features/favorites/favorite_filters.dart';
import 'package:venera_next/features/favorites/favorite_models.dart';
import 'package:venera_next/foundation/comic_type.dart';

const _title = '[風的工房][浪田] 委員長のヒ・ミ・ツ ～イッた回数がバレちゃう世界～ 委員長的小秘密';

FavoriteItem _wnacgItem(String storedAuthor) => FavoriteItem(
  id: 'i1',
  name: _title,
  coverPath: '',
  author: storedAuthor,
  type: ComicType('wnacg'.hashCode),
  tags: const [],
);

void main() {
  late Object? previousBlacklist;
  setUp(() {
    previousBlacklist = appdata.settings[AuthorPreferences.titleBlacklist.key];
  });
  tearDown(() {
    if (previousBlacklist == null) {
      appdata.settings[AuthorPreferences.titleBlacklist.key] = <String>[];
    } else {
      appdata.settings[AuthorPreferences.titleBlacklist.key] =
          previousBlacklist;
    }
  });

  test('favorites re-derives bracketed blacklisted author from title live', () {
    appdata.settings[AuthorPreferences.titleBlacklist.key] = ['[風的工房]'];
    for (final stored in ['風的工房', '浪田']) {
      expect(favoriteAuthorValues(_wnacgItem(stored)), ['浪田'], reason: stored);
    }
  });

  test(
    'user-maintained non-bracket author is not overwritten in favorites view',
    () {
      appdata.settings[AuthorPreferences.titleBlacklist.key] = ['風的工房'];
      expect(favoriteAuthorValues(_wnacgItem('我改的作者')), ['我改的作者']);
    },
  );

  test('favorites applies aliases on rule-derived author', () {
    appdata.settings[AuthorPreferences.titleBlacklist.key] = ['[風的工房]'];
    expect(
      favoriteAuthorValues(_wnacgItem('浪田'), aliases: const {'浪田': '浪田老师'}),
      ['浪田老师'],
    );
  });

  test(
    'rule source with unparseable title never falls back to stored uploader if blacklisted',
    () {
      appdata.settings[AuthorPreferences.titleBlacklist.key] = ['上传者甲'];
      final item = FavoriteItem(
        id: 'i2',
        name: '无括号标题',
        coverPath: '',
        author: '上传者甲',
        type: ComicType('wnacg'.hashCode),
        tags: const [],
      );
      expect(favoriteAuthorValues(item), isEmpty);
    },
  );

  test('non-rule sources keep stored author behavior unchanged', () {
    final item = FavoriteItem(
      id: 'i3',
      name: _title,
      coverPath: '',
      author: '普通作者',
      type: ComicType('other_source'.hashCode),
      tags: const [],
    );
    expect(favoriteAuthorValues(item), ['普通作者']);
  });
}
