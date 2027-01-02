import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/features/comic_source/comic_source_api.dart';
import 'package:venera_next/features/comic_source/source_author_rules.dart';
import 'package:venera_next/foundation/appdata.dart';
import 'package:venera_next/foundation/application_preferences.dart';
import 'package:venera_next/foundation/global_preference_store.dart';
import 'package:venera_next/foundation/reader_preference_settings.dart';

class _Settings implements ReaderPreferenceSettings {
  final values = <String, Object?>{};
  @override
  Object? operator [](String key) => values[key];
  @override
  void operator []=(String key, Object? value) => values[key] = value;
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Real `wnacg` (紳士漫畫) titles, sampled from
/// `https://www.wnacg.site/` and `/albums-index-page-{2,3,5}.html` on
/// 2026-12-06 through the selectors of the source script's `parseComic`.
const _authorFirstSamples = <String, String>{
  '[アマタニハルカ] 罰カノ2〜ムッツリ広瀬ちゃんの逆襲〜 [中国翻訳]': 'アマタニハルカ',
  '[上藤政樹] 精霊特捜フェアリィセイバーW 魔羅蜜教の淫謀': '上藤政樹',
  '[春待氷柱 (名宵)] 神絵師と神レイヤーがオフパコする話｜神画师和神coser线下约炮的故事 [中国翻訳] [DL版]': '春待氷柱 (名宵)',
  '[云呑めお] 魅恶ちる先生の诱惑 [中国翻译] [无修正] [DL版]': '云呑めお',
  '[志乃武丹英] 女装義兄の女体化計画 [BLUE氪个人翻译] [DL版]': '志乃武丹英',
  '[Machi]白兔': 'Machi',
  '[リボシカ] フェルンたちは少し怪しい村に来てしまい…。(葬送のフリーレン) [中国翻译]': 'リボシカ',
};

/// Titles whose leading bracket is metadata, not an author.
const _metadataFirstSamples = <String>[
  '[無修正] 逆流茶会百合CG大合集',
  '[有碼] NEKOPARA After',
];

/// Titles with no leading bracket group at all.
const _plainSamples = <String>[
  '亜人ハーレム',
  'WEEKLY快楽天 2026 No.45',
  'G-エッヂ Vol.081',
  'Arty Huang (Arty亞緹) - 鏈鋸人 瑪奇瑪',
];

/// Several leading bracket groups: only the first names the author.
const _multiGroupSamples = <String, String>{
  '[ほたる][オリジナル]引きこもり陰キャ女子、ちんぽでスクールカースト下剋上': 'ほたる',
  '[べろせ][夜のがっこう鬼ごっこ！！]': 'べろせ',
};

void main() {
  group('wnacg title rule', () {
    for (final entry in _authorFirstSamples.entries) {
      test('author from leading bracket: ${entry.value}', () {
        expect(authorFromWnacgTitle(entry.key), entry.value);
      });
    }

    for (final title in _metadataFirstSamples) {
      test('metadata bracket is not an author: $title', () {
        expect(authorFromWnacgTitle(title), isNull);
      });
    }

    for (final title in _plainSamples) {
      test('title without leading bracket has no author: $title', () {
        expect(authorFromWnacgTitle(title), isNull);
      });
    }

    for (final entry in _multiGroupSamples.entries) {
      test('first bracket group wins: ${entry.value}', () {
        expect(authorFromWnacgTitle(entry.key), entry.value);
      });
    }

    test('full width and corner brackets are leading bracket groups', () {
      expect(authorFromWnacgTitle('［云呑めお］ 魅恶ちる先生の诱惑'), '云呑めお');
      expect(
        authorFromWnacgTitle('【Chizuru】2026 9.23 安土 Azuchi [AI generated]'),
        'Chizuru',
      );
    });

    test('only title-leading brackets participate', () {
      expect(authorFromWnacgTitle('女装義兄の女体化計画 [志乃武丹英]'), isNull);
      expect(authorFromWnacgTitle('(C108) [ドットエイト (さわやか鮫肌)] ビカラちゃん'), isNull);
    });

    test('malformed bracket groups are not authors', () {
      expect(authorFromWnacgTitle('[] タイトル'), isNull);
      expect(authorFromWnacgTitle('[1234] タイトル'), isNull);
      expect(authorFromWnacgTitle('[${'長' * 41}] タイトル'), isNull);
      expect(authorFromWnacgTitle('[作者 タイトル'), isNull);
    });

    test('translation and version metadata never become authors', () {
      for (final group in [
        '中国翻译',
        '無修正',
        'DL版',
        '全彩',
        '汉化',
        'オリジナル',
        '某某汉化组',
      ]) {
        expect(authorFromWnacgTitle('[$group] タイトル'), isNull, reason: group);
      }
    });

    test('user blacklist skips the first leading bracket group', () {
      expect(
        authorFromWnacgTitle(
          '[遊戲CG][NEKOPARA After][有碼]',
          userBlacklist: const ['遊戲cg'],
        ),
        'NEKOPARA After',
      );
    });
  });

  group('user metadata blacklist', () {
    final key = AuthorPreferences.titleBlacklist.key;

    test('stored blacklist takes effect immediately and removal restores', () {
      final previous = appdata.settings[key];
      addTearDown(() => appdata.settings[key] = previous);
      const title = '[發布組][NEKOPARA After][有碼]';
      appdata.settings[key] = <String>[];
      expect(authorFromWnacgTitle(title), '發布組');

      appdata.settings[key] = <String>['發布組'];
      expect(authorFromWnacgTitle(title), 'NEKOPARA After');

      appdata.settings[key] = <String>[];
      expect(authorFromWnacgTitle(title), '發布組');
    });

    test('requested sample resolves to the work name via user blacklist', () {
      final previous = appdata.settings[key];
      addTearDown(() => appdata.settings[key] = previous);
      appdata.settings[key] = <String>['遊戲cg'];
      expect(
        authorFromWnacgTitle('[遊戲CG][NEKOPARA After][有碼]'),
        'NEKOPARA After',
      );
    });

    test('empty user blacklist falls back to built-in behavior', () {
      final previous = appdata.settings[key];
      addTearDown(() => appdata.settings[key] = previous);
      appdata.settings[key] = <String>[];
      expect(authorFromWnacgTitle('[云呑めお] 魅恶ちる先生の诱惑'), '云呑めお');
      expect(authorFromWnacgTitle('[有碼] NEKOPARA After'), isNull);
      expect(
        authorFromWnacgTitle('[遊戲CG][NEKOPARA After][有碼]'),
        'NEKOPARA After',
      );
    });

    test('case and full-width/half-width spaces are normalized', () {
      expect(
        authorFromWnacgTitle(
          '[Studio ABC][NEKOPARA After]',
          userBlacklist: const ['  studio abc  '],
        ),
        'NEKOPARA After',
      );
      expect(
        authorFromWnacgTitle(
          '[Studio\u3000ABC][NEKOPARA After]',
          userBlacklist: const ['studio abc'],
        ),
        'NEKOPARA After',
      );
      expect(
        authorFromWnacgTitle(
          '[Studio abc][NEKOPARA After]',
          userBlacklist: const ['STUDIO\u3000ABC'],
        ),
        'NEKOPARA After',
      );
    });

    test('preference normalizes and deduplicates before saving', () {
      final settings = _Settings();
      final store = GlobalPreferenceStore(settings);
      store.write(AuthorPreferences.titleBlacklist, [
        '  Studio  ABC ',
        'studioabc',
        '遊戲\u3000CG',
        '',
        '   ',
      ]);
      expect(settings.values[key], ['studioabc', '遊戲cg']);
      expect(applicationPreferenceDefaults[key], isEmpty);
    });

    test('built-in entries are exposed read-only', () {
      final entries = builtInAuthorBlacklistEntries;
      expect(entries, containsAll(['cg', '無修正', 'オリジナル']));
      expect(() => entries.add('x'), throwsUnsupportedError);
    });
  });

  group('registered source rules', () {
    test('only registered sources derive an author from the title', () {
      expect(deriveSourceAuthor('wnacg', '[べろせ] タイトル'), 'べろせ');
      expect(deriveSourceAuthor('other', '[べろせ] タイトル'), isNull);
      expect(deriveSourceAuthor('local', '[べろせ] タイトル'), isNull);
    });

    test('registration is limited to wnacg', () {
      expect(sourceAuthorRules.keys, ['wnacg']);
    });
  });

  group('ComicDetails.findAuthor', () {
    ComicDetails details(Map<String, dynamic> tags, String title) =>
        ComicDetails.fromJson({
          'title': title,
          'cover': '',
          'tags': tags,
          'sourceKey': 'wnacg',
          'comicId': '1',
        });

    test('author tag wins over the title rule', () {
      final comic = details({
        '作者': ['标签作者'],
      }, '[云呑めお] 魅恶ちる先生の诱惑');
      expect(comic.findAuthorTag(), '标签作者');
      expect(comic.findAuthor(), '标签作者');
    });

    test('title rule fills in when the source declares no author', () {
      expect(details({}, '[云呑めお] 魅恶ちる先生の诱惑').findAuthor(), '云呑めお');
      expect(details({}, '亜人ハーレム').findAuthor(), isNull);
    });

    test('unregistered sources keep the previous behavior', () {
      final comic = ComicDetails.fromJson({
        'title': '[云呑めお] 魅恶ちる先生の诱惑',
        'cover': '',
        'tags': <String, dynamic>{},
        'sourceKey': 'other',
        'comicId': '1',
      });
      expect(comic.findAuthor(), isNull);
    });

    test('the uploader is never consulted', () {
      final comic = ComicDetails.fromJson({
        'title': '亜人ハーレム',
        'cover': '',
        'tags': <String, dynamic>{},
        'sourceKey': 'wnacg',
        'comicId': '1',
        'uploader': '上传者昵称',
      });
      expect(comic.uploader, '上传者昵称');
      expect(comic.findAuthor(), isNull);
    });
  });

  group('T10:2 bracketed user blacklist normalization', () {
    const title = '[風的工房][浪田] 委員長のヒ・ミ・ツ ～イッた回数がバレちゃう世界～ 委員長的小秘密';
    test('bracketed and plain blacklist both yield 浪田', () {
      for (final entry in ['風的工房', '[風的工房]', '［風的工房］', '【風的工房】']) {
        expect(
          authorFromWnacgTitle(title, userBlacklist: [entry]),
          '浪田',
          reason: entry,
        );
        expect(
          authorFromWnacgTitle(title, userBlacklist: [entry, '【風的工房】', '【未知】']),
          isNot(equals('')),
        );
      }
      expect(
        authorFromWnacgTitle(title, userBlacklist: ['[風的工房]', '[浪田]']),
        isNull,
      );
    });
  });
}
