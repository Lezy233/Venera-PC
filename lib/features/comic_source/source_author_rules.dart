/// Rules that derive an author from a comic title for sources which declare no
/// author tag at all.
///
/// A rule is a pure function of the title: no IO, no network, no global state.
/// Rules must stay conservative — returning `null` (an empty author) is always
/// better than guessing. A source gets a rule only by being registered here,
/// and every registration must ship real title samples plus counter-example
/// tests.
library;

/// Derives an author from a comic title, or `null` when the title carries none.
typedef AuthorFromTitle = String? Function(String title);

/// Sources allowed to derive an author from the title.
///
/// `wnacg` returns neither an author tag nor a subtitle; its uploader is not an
/// author. The source itself must not be changed (it is user data), so the
/// extraction lives here where it can be tested.
const Map<String, AuthorFromTitle> sourceAuthorRules = {
  'wnacg': authorFromWnacgTitle,
};

/// The author declared by the registered rule of [sourceKey].
///
/// Returns `null` for unregistered sources: their behavior must not change.
String? deriveSourceAuthor(String sourceKey, String title) {
  final rule = sourceAuthorRules[sourceKey];
  if (rule == null) return null;
  return rule(title);
}

/// Longest accepted author name. Longer bracket groups are not authors.
const int _maxAuthorLength = 40;

const Map<String, String> _closingBrackets = {'[': ']', '［': '］', '【': '】'};

/// Bracket groups that are version/translation metadata, never an author.
///
/// Keys are lowercased with all whitespace removed.
const Set<String> _metadataGroups = {
  '無修正',
  '无修正',
  '無碼',
  '无码',
  '有碼',
  '有码',
  '中国翻译',
  '中國翻譯',
  '中国翻訳',
  '中文',
  '中文版',
  '汉化',
  '漢化',
  '汉化版',
  '漢化版',
  '翻译',
  '翻譯',
  '翻訳',
  '全彩',
  '漫画',
  '漫畫',
  '同人',
  '修正',
  'モザイク',
  'オリジナル',
  'original',
  'dl',
  'dl版',
  'cg',
};

/// Terms that mark a bracket group as metadata wherever they appear.
const List<String> _metadataTerms = [
  '翻译',
  '翻譯',
  '翻訳',
  '汉化',
  '漢化',
  '嵌字',
  '無修正',
  '无修正',
  '無碼',
  '无码',
  '有碼',
  '有码',
  'モザイク',
  '全彩',
  'dl版',
  'オリジナル',
  '漫画',
  '漫畫',
  '同人',
  'cg',
];

final _whitespace = RegExp(r'\s+');
final _digitsOnly = RegExp(r'^[0-9０-９]+$');

/// Author of a `wnacg` (紳士漫畫) title, which prefixes the author in brackets.
///
/// Only leading bracket groups are considered, so trailing markers such as
/// `[中国翻译] [无修正] [DL版]` never participate. The first leading group that
/// is neither metadata nor malformed wins; when nothing is trustworthy the
/// result is `null`.
String? authorFromWnacgTitle(String title) {
  for (final group in _leadingBracketGroups(title)) {
    final candidate = group.trim();
    if (!_isAuthorCandidate(candidate)) continue;
    return candidate;
  }
  return null;
}

/// The contiguous bracket groups at the start of [title], in order.
///
/// Scanning stops at the first character that is not an opening bracket, so a
/// bracket in the middle or at the end of the title is ignored.
List<String> _leadingBracketGroups(String title) {
  final groups = <String>[];
  var index = 0;
  while (index < title.length) {
    while (index < title.length && title[index].trim().isEmpty) {
      index++;
    }
    if (index >= title.length) break;
    final closing = _closingBrackets[title[index]];
    if (closing == null) break;
    final end = title.indexOf(closing, index + 1);
    if (end < 0) break;
    groups.add(title.substring(index + 1, end));
    index = end + 1;
  }
  return groups;
}

bool _isAuthorCandidate(String candidate) {
  if (candidate.isEmpty) return false;
  if (candidate.length > _maxAuthorLength) return false;
  if (_digitsOnly.hasMatch(candidate)) return false;
  if (_closingBrackets.keys.any((bracket) => candidate.contains(bracket))) {
    return false;
  }
  if (_closingBrackets.values.any((bracket) => candidate.contains(bracket))) {
    return false;
  }
  return !_isMetadata(candidate);
}

bool _isMetadata(String candidate) {
  final key = candidate.toLowerCase().replaceAll(_whitespace, '');
  if (_metadataGroups.contains(key)) return true;
  return _metadataTerms.any(key.contains);
}
