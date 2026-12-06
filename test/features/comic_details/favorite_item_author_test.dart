import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/features/comic_details/actions.dart';
import 'package:venera_next/features/comic_source/comic_source_api.dart';
import 'package:venera_next/foundation/comic_type.dart';

ComicDetails _comic({
  required String title,
  String? uploader,
  Map<String, dynamic> tags = const {},
  String sourceKey = 'wnacg',
  String? subtitle,
}) => ComicDetails.fromJson({
  'title': title,
  'subtitle': subtitle,
  'cover': 'cover',
  'tags': tags,
  'sourceKey': sourceKey,
  'comicId': '1',
  'uploader': uploader,
});

void main() {
  test('the uploader never becomes the favorite author', () {
    final item = favoriteItemFromComic(
      _comic(title: '亜人ハーレム', uploader: '上传者昵称'),
    );
    expect(item.author, '');
  });

  test('a registered title rule supplies the author', () {
    final item = favoriteItemFromComic(
      _comic(title: '[云呑めお] 魅恶ちる先生の诱惑 [中国翻译] [无修正] [DL版]', uploader: '上传者昵称'),
    );
    expect(item.author, '云呑めお');
  });

  test('an author tag wins over the title rule', () {
    final item = favoriteItemFromComic(
      _comic(
        title: '[云呑めお] 魅恶ちる先生の诱惑',
        uploader: '上传者昵称',
        tags: {
          '作者': ['标签作者'],
        },
      ),
    );
    expect(item.author, '标签作者');
  });

  test('an unregistered source keeps the empty author', () {
    final item = favoriteItemFromComic(
      _comic(title: '[云呑めお] 魅恶ちる先生の诱惑', uploader: '上传者昵称', sourceKey: 'other'),
    );
    expect(item.author, '');
  });

  test('the subtitle fallback is preserved', () {
    final item = favoriteItemFromComic(
      _comic(title: '亜人ハーレム', subtitle: '副标题', uploader: '上传者昵称'),
    );
    expect(item.author, '副标题');
  });

  test('favorite identity and tags are unchanged', () {
    final item = favoriteItemFromComic(
      _comic(
        title: '[べろせ] 夜のがっこう鬼ごっこ！！',
        tags: {
          '分類': ['同人'],
          '標籤': ['百合', '学園'],
        },
      ),
    );
    expect(item.id, '1');
    expect(item.name, '[べろせ] 夜のがっこう鬼ごっこ！！');
    expect(item.type, ComicType.fromKey('wnacg'));
    expect(item.tags, ['分類:同人', '標籤:百合', '標籤:学園']);
    expect(item.author, 'べろせ');
  });
}
