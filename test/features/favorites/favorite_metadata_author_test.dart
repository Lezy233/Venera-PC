import 'package:flutter_test/flutter_test.dart';
import 'package:venera_next/features/comic_source/comic_source_api.dart';
import 'package:venera_next/features/favorites/favorite_metadata_update.dart';
import 'package:venera_next/features/favorites/favorite_models.dart';
import 'package:venera_next/foundation/comic_type.dart';
import 'package:venera_next/foundation/res.dart';

const _uploader = '上传者昵称';

FavoriteItem _item({required String author}) => FavoriteItem.withTime(
  id: 'wnacg-1',
  name: '旧标题',
  author: author,
  type: ComicType.fromKey('wnacg'),
  tags: ['分類:同人'],
  coverPath: 'old cover',
  time: 'legacy: untouched',
);

ComicDetails _info({
  required String title,
  String? uploader = _uploader,
  String sourceKey = 'wnacg',
}) => ComicDetails.fromJson({
  'title': title,
  'cover': 'new cover',
  'sourceKey': sourceKey,
  'comicId': 'wnacg-1',
  'tags': <String, dynamic>{
    '分類': ['同人'],
  },
  'uploader': uploader,
});

Future<FavoriteItem> _refresh(ComicDetails info, {String? author}) async {
  final original = _item(author: author ?? _uploader);
  late FavoriteItem written;
  final update = FavoriteMetadataUpdate(
    comics: [original],
    load: (_) async => Res(info),
    save: (item) async => written = item,
    checkActive: () {},
  );
  final result = await update.run();
  expect(result.failures, isEmpty);
  return written;
}

void main() {
  test('stored uploader is replaced by the author from the title', () async {
    final written = await _refresh(
      _info(title: '[云呑めお] 魅恶ちる先生の诱惑 [中国翻译] [无修正] [DL版]'),
    );
    expect(written.author, '云呑めお');
    expect(written.name, '[云呑めお] 魅恶ちる先生の诱惑 [中国翻译] [无修正] [DL版]');
    expect(written.tags, ['分類:同人']);
    expect(written.time, 'legacy: untouched');
  });

  test('a title without an author keeps the stored value', () async {
    final written = await _refresh(_info(title: '亜人ハーレム'));
    expect(written.author, _uploader);
    expect(written.tags, ['分類:同人']);
  });

  test('a user maintained author is never overwritten', () async {
    final written = await _refresh(
      _info(title: '[云呑めお] 魅恶ちる先生の诱惑'),
      author: '我改的作者',
    );
    expect(written.author, '我改的作者');
  });

  test('a stored author equal to another uploader is kept', () async {
    final written = await _refresh(
      _info(title: '[云呑めお] 魅恶ちる先生の诱惑', uploader: '别的上传者'),
    );
    expect(written.author, _uploader);
  });

  test('a different source keeps the stored value', () async {
    final written = await _refresh(
      _info(title: '[云呑めお] 魅恶ちる先生の诱惑', sourceKey: 'other'),
    );
    expect(written.author, _uploader);
  });

  test('a source without an uploader keeps the stored value', () async {
    final written = await _refresh(
      _info(title: '[云呑めお] 魅恶ちる先生の诱惑', uploader: null),
    );
    expect(written.author, _uploader);
  });

  test('the correction is idempotent', () async {
    final first = await _refresh(_info(title: '[云呑めお] 魅恶ちる先生の诱惑'));
    expect(first.author, '云呑めお');

    late FavoriteItem second;
    final update = FavoriteMetadataUpdate(
      comics: [first],
      load: (_) async => Res(_info(title: '[云呑めお] 魅恶ちる先生の诱惑')),
      save: (item) async => second = item,
      checkActive: () {},
    );
    await update.run();
    expect(second.author, '云呑めお');
  });
}
