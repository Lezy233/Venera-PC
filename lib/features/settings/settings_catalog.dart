import 'package:venera_next/foundation/shortcuts/shortcut_registry.dart';
import 'package:venera_next/foundation/translations.dart';

/// Category titles in the order the settings sidebar lists them. The index of
/// a title here is the `page` index of the entries in [settingsCatalog].
const settingsCategoryTitles = <String>[
  'Reading',
  'Appearance & Layout',
  'Explore & Search',
  'Favorites',
  'Network',
  'App & Data',
  'Keyboard shortcuts',
  'About & Advanced',
];

/// Named page indexes of [SettingsEntry.page], so the catalog below reads as
/// categories instead of numbers.
abstract final class SettingsPageIndex {
  static const int reading = 0;
  static const int appearance = 1;
  static const int explore = 2;
  static const int favorites = 3;
  static const int network = 4;
  static const int app = 5;
  static const int shortcuts = 6;
  static const int about = 7;
}

/// One setting the search can offer, and the one description of it.
///
/// See `design-spec.md` §7.2: the settings search index MUST come from one
/// shared description list, so every searchable row is described here and
/// nowhere else.
class SettingsEntry {
  const SettingsEntry({
    required this.page,
    required this.titleKey,
    required this.keywords,
    this.optionKeys = const [],
  });

  /// Index of the category page that owns the row, see [settingsCategoryTitles].
  final int page;

  /// Source key of the row title: the English string used with `.tl`, and the
  /// value the page matches when it scrolls to and highlights the row.
  final String titleKey;

  /// Aliases in both languages, so a query finds the row by the words a user
  /// would try instead of the words the row happens to use.
  final List<String> keywords;

  /// Source keys of the option labels the row offers, so searching a value
  /// such as 「紧凑」finds the setting that can be set to it.
  final List<String> optionKeys;
}

/// Every searchable setting, in sidebar order and then in page order.
///
/// Rows whose title is a literal in one of the eight category pages MUST be
/// listed here; `test/features/settings/settings_catalog_test.dart` scans those
/// pages and fails when a row is missing. Rows the pages render from a shared
/// registry (`shortcutActions`) are appended from that registry instead of
/// being repeated here.
final List<SettingsEntry> settingsCatalog = List.unmodifiable(<SettingsEntry>[
  // ---------------------------------------------------------------- Reading
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Manage presets…',
    keywords: ['阅读方案', '閱讀方案', '预设', '預設', 'preset', 'profiles'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Thumbnails',
    keywords: ['缩略图', '縮圖', 'thumbnail strip', 'thumbnail bar'],
    optionKeys: ['Expanded', 'Collapsed'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Edge mode',
    keywords: ['边缘模式', '邊緣模式', '缩略图模式', 'thumbnail edge', 'floating'],
    optionKeys: ['Floating', 'Fixed'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Edge position',
    keywords: ['边缘位置', '邊緣位置', '缩略图位置', 'thumbnail position'],
    optionKeys: ['Left', 'Bottom', 'Right'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Scroll direction',
    keywords: ['滚动方向', '捲動方向', '方向', 'direction'],
    optionKeys: ['Right to left', 'Left to right'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Page animation',
    keywords: ['翻页动画', '翻頁動畫', '过渡', '轉場', 'transition'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Show Page Number',
    keywords: ['页码', '頁碼', 'page number'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Show image pixel dimensions',
    keywords: ['图片尺寸', '解析度', '像素', 'pixel', 'dimensions'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Show Chapter Comments',
    keywords: ['章节评论', '章節評論', '评论', 'comments'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Show Comments at Chapter End',
    keywords: ['章末评论', '章节末尾', '章節末尾', 'comments at end'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Auto page turning interval (gallery)',
    keywords: ['自动翻页', '自動翻頁', '翻页间隔', 'auto page turn', 'interval'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Automatic scrolling (continuous and waterfall)',
    keywords: ['自动滚动', '自動捲動', '自动阅读', 'auto scroll'],
    optionKeys: ['Smooth scrolling', 'Step scrolling'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Automatic scroll speed',
    keywords: ['滚动速度', '捲動速度', 'scroll speed'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Scroll steps per second',
    keywords: ['滚动步数', '滚动频率', 'steps per second'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Distance per scroll step',
    keywords: ['滚动距离', '步长', 'scroll distance'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Continue automatically to the next chapter',
    keywords: ['自动下一章', '自動下一章', '自动续读', 'next chapter'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Skip unavailable images during automatic reading',
    keywords: ['跳过图片', '跳過圖片', '加载失败', 'skip image'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Wait for loading images (seconds)',
    keywords: ['等待加载', '等待圖片', '加载等待', 'wait images'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Keep screen on during automatic reading',
    keywords: ['保持屏幕常亮', '常亮', '螢幕恆亮', 'keep screen on'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Tap to turn Pages',
    keywords: ['点击翻页', '點擊翻頁', '轻点翻页', 'tap to turn'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Reverse tap to turn Pages',
    keywords: ['反向翻页', '反向點擊', '反转翻页', 'reverse tap'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Mouse scroll speed',
    keywords: ['鼠标滚动速度', '滑鼠捲動', '滚轮速度', 'mouse scroll'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Double tap to zoom',
    keywords: ['双击缩放', '雙擊縮放', '放大', 'double tap', 'zoom'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Long press action',
    keywords: ['长按', '長按', '长按操作', 'long press'],
    optionKeys: ['Zoom image', 'Start or stop automatic reading', 'No action'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Long press zoom position',
    keywords: ['长按缩放位置', '缩放位置', 'zoom position'],
    optionKeys: ['Press position', 'Screen center'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Turn page by volume keys',
    keywords: ['音量键翻页', '音量鍵', '音量键', 'volume keys'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Quick collect image',
    keywords: ['快速收藏图片', '图片收集', '快收图', 'collect image'],
    optionKeys: ['Not enable', 'Double Tap', 'Swipe'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'The number of pic in screen for landscape (Only Gallery Mode)',
    keywords: ['横屏图片数量', '橫向圖片', '横屏', 'landscape'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'The number of pic in screen for portrait (Only Gallery Mode)',
    keywords: ['竖屏图片数量', '直向圖片', '竖屏', 'portrait'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Limit image width',
    keywords: ['限制图片宽度', '图片宽度', 'image width'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Shrink strip comics (margin per side)',
    keywords: ['条漫', '條漫', '边距', '縮排', 'strip comic', 'margin'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Split dual pages',
    keywords: ['双页分割', '雙頁', '分屏', '双页', 'split dual page'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Swap split dual page order',
    keywords: ['双页顺序', '交换顺序', '順序交換', 'swap dual page'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'E-Ink display refresh',
    keywords: ['墨水屏', '电子墨水', '刷新', 'e-ink', 'refresh'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Refresh flash duration',
    keywords: ['刷新闪光时长', '闪烁', '閃爍', 'flash duration'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Refresh interval',
    keywords: ['刷新间隔', '刷新間隔', 'refresh interval'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Refresh flash style',
    keywords: ['刷新风格', '闪烁样式', '閃爍樣式', 'flash style'],
    optionKeys: ['Black', 'White', 'White then black'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Custom Image Processing',
    keywords: ['自定义图片处理', '自訂圖片處理', '图片处理', '脚本', 'script'],
  ),
  // `Enable` is the script switch inside the Custom Image Processing panel, so
  // the jump lands on the Reading page and opens nothing by itself.
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Enable',
    keywords: ['启用', '開啟', '自定义图片处理', 'custom image processing', 'script'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.reading,
    titleKey: 'Number of images preloaded',
    keywords: ['预加载', '預載', '预载图片', 'preload', 'images'],
  ),

  // ------------------------------------------------- Appearance & Layout
  const SettingsEntry(
    page: SettingsPageIndex.appearance,
    titleKey: 'Reduce motion',
    keywords: ['动画', '動畫', '过渡', '動效', 'animation', 'motion'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.appearance,
    titleKey: 'Theme Mode',
    keywords: ['主题模式', '主題模式', '深色', '浅色', 'dark mode', 'theme'],
    optionKeys: ['System', 'Light', 'Dark'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.appearance,
    titleKey: 'Theme Color',
    keywords: ['主题色', '主題色', '配色', '取色', 'color scheme', 'accent'],
    optionKeys: ['System', 'Red', 'Pink', 'Purple', 'Green', 'Orange', 'Blue'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.appearance,
    titleKey: 'After closing a tab',
    keywords: ['关闭标签后', '關閉分頁後', '关闭标签页', 'tab close'],
    optionKeys: ['Most recently viewed', 'Right tab', 'Left tab'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.appearance,
    titleKey: 'Application startup',
    keywords: ['启动', '啟動', '启动时', 'startup', 'launch'],
    optionKeys: ['Restore last tabs', 'Open favorites'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.appearance,
    titleKey: 'Tab bar position',
    keywords: [
      '标签栏',
      '标签页',
      '标签栏位置',
      '纵向',
      '侧边栏',
      'tab bar',
      'sidebar',
      'vertical tabs',
    ],
    optionKeys: ['Top', 'Side'],
  ),

  // ----------------------------------------------------- Explore & Search
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Display mode of comic tile',
    keywords: ['漫画卡片显示模式', '卡片显示', '卡片', 'comic tile', 'card'],
    optionKeys: ['Detailed', 'Brief'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Size of comic tile',
    keywords: ['卡片大小', '封面大小', '卡片尺寸', 'tile size', 'scale'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Explore Pages',
    keywords: ['探索页', '探索頁', '探索页签', 'explore pages'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Category Pages',
    keywords: ['分类页', '分類頁', '分类页签', 'category pages'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Network Favorite Pages',
    keywords: ['网络收藏页', '網路收藏頁', '收藏页签', 'favorite pages'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Search Sources',
    keywords: ['搜索来源', '搜尋來源', '搜索源', 'search sources'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Search profiles',
    keywords: ['搜索方案', '搜尋方案', '搜索预设', 'search profiles'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Author title blacklist',
    keywords: ['作者屏蔽', '作者黑名单', '作者黑名單', 'author blacklist'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Show favorite status on comic tile',
    keywords: ['收藏状态', '收藏標記', '已收藏标记', 'favorite status', 'badge'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Show history on comic tile',
    keywords: ['阅读历史', '閱讀歷史', '历史标记', 'history'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Show detailed reading progress',
    keywords: ['阅读进度', '閱讀進度', '进度', 'reading progress'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Show update status on comic tile',
    keywords: ['更新状态', '更新標記', '有更新', 'update status'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Keyword blocking',
    keywords: ['关键词屏蔽', '關鍵字封鎖', '屏蔽', 'blocking'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Comment keyword blocking',
    keywords: ['评论关键词屏蔽', '评论屏蔽', '留言屏蔽', 'comment keyword'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Default Search Target',
    keywords: ['默认搜索目标', '搜尋目標', '聚合搜索', 'search target'],
    optionKeys: ['Aggregated'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Auto Language Filters',
    keywords: ['语言过滤', '語言篩選', '语言筛选', 'language filter'],
    optionKeys: ['None', 'Chinese', 'English', 'Japanese'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Display mode of comic list',
    keywords: ['列表显示模式', '列表', '连续滚动', 'comic list', 'paging'],
    optionKeys: ['Paging', 'Continuous'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.explore,
    titleKey: 'Comic detail mode',
    keywords: ['详情模式', '詳情模式', '信息优先', 'detail mode'],
    optionKeys: ['Information first', 'Reading first'],
  ),

  // ------------------------------------------------------------ Favorites
  const SettingsEntry(
    page: SettingsPageIndex.favorites,
    titleKey: 'Favorite density',
    keywords: ['收藏密度', '密度', '收藏间距', 'density', 'spacing'],
    optionKeys: ['Comfortable', 'Compact'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.favorites,
    titleKey: 'Show local favorites before network favorites',
    keywords: ['本地收藏优先', '本地收藏', 'local favorites', 'sort order'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.favorites,
    titleKey: 'Auto close favorite panel after operation',
    keywords: ['自动关闭收藏面板', '收藏面板', 'favorite panel', 'auto close'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.favorites,
    titleKey: 'Add new favorite to',
    keywords: ['新收藏添加位置', '添加位置', '开头', '末尾', 'add favorite'],
    optionKeys: ['Start', 'End'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.favorites,
    titleKey: 'Move favorite after reading',
    keywords: ['阅读后移动收藏', '自动移动', '移动到末尾', 'move favorite'],
    optionKeys: ['None', 'End', 'Start'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.favorites,
    titleKey: 'Quick Favorite',
    keywords: ['快速收藏', '快捷收藏', '收藏夹', 'quick favorite', 'folder'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.favorites,
    titleKey: 'Delete all unavailable local favorite items',
    keywords: ['删除无效收藏', '清理收藏', '清理失效', 'delete invalid'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.favorites,
    titleKey: 'Click favorite',
    keywords: ['点击收藏', '點擊最愛', '收藏点击行为', 'click favorite'],
    optionKeys: ['View Detail', 'Read'],
  ),

  // -------------------------------------------------------------- Network
  const SettingsEntry(
    page: SettingsPageIndex.network,
    titleKey: 'Proxy',
    keywords: ['代理', '代理服务器', 'proxy'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.network,
    titleKey: 'DNS Overrides',
    keywords: ['dns 覆盖', '域名解析', 'hosts', 'dns override'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.network,
    titleKey: 'Download Threads',
    keywords: ['下载线程', '下載執行緒', '线程数', 'download threads'],
  ),
  // The DNS override switches live in the DNS Overrides panel; jumping lands
  // on the Network page.
  const SettingsEntry(
    page: SettingsPageIndex.network,
    titleKey: 'Enable DNS Overrides',
    keywords: ['启用 dns', 'dns 覆盖', 'dns override', 'toggle'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.network,
    titleKey: 'Server Name Indication',
    keywords: ['sni', 'tls', '服务器名称', '伺服器名稱'],
  ),

  // ----------------------------------------------------------- App & Data
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Cache Limit',
    keywords: ['缓存限制', '快取限制', '缓存上限', 'cache limit'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Clear Cache',
    keywords: ['清除缓存', '清除快取', '清理缓存', 'clear cache'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Auto Clear History',
    keywords: ['自动清理历史记录', '历史记录', '歷史紀錄', 'history retention'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Export App Data',
    keywords: ['导出数据', '匯出資料', '备份', 'export', 'backup'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Import App Data',
    keywords: ['导入数据', '匯入資料', '恢复数据', 'import', 'restore'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Remote Storage',
    keywords: ['远程存储', '遠端儲存', 'webdav', 'remote storage', 'sync'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Storage Path for local comics',
    keywords: ['本地漫画存储路径', '儲存路徑', '存储路径', 'storage path'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Set New Storage Path',
    keywords: ['设置存储路径', '更改存储路径', 'storage path', 'set path'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Recover Local Storage',
    keywords: ['恢复存储', '修復儲存', 'storage recovery'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Initial Page',
    keywords: ['初始页', '起始页', '启动页面', 'initial page'],
    optionKeys: [
      'Home Page',
      'Favorites Page',
      'Explore Page',
      'Categories Page',
    ],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Reverse default chapter order',
    keywords: ['章节倒序', '章節順序', '章节顺序', 'chapter order'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Authorization Required',
    keywords: ['身份验证', '身分驗證', '生物识别', 'biometrics', 'authorization'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.app,
    titleKey: 'Language',
    keywords: ['语言', '語言', '语言设置', 'locale', 'language'],
    optionKeys: ['System', '简体中文', '繁體中文', 'English'],
  ),

  // ---------------------------------------------------- Keyboard shortcuts
  const SettingsEntry(
    page: SettingsPageIndex.shortcuts,
    titleKey: 'Keyboard shortcuts',
    keywords: ['快捷键', '快捷鍵', '键位', '键盘', 'shortcut', 'keybinding'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.shortcuts,
    titleKey: 'Reset all shortcuts',
    keywords: ['重置快捷键', '重設快捷鍵', '恢复默认键位', 'reset shortcuts'],
  ),

  // ------------------------------------------------------- About & Advanced
  const SettingsEntry(
    page: SettingsPageIndex.about,
    titleKey: 'Check for updates',
    keywords: ['检查更新', '檢查更新', '新版本', 'check update'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.about,
    titleKey: 'Changelog',
    keywords: ['更新日志', '更新日誌', '版本记录', 'changelog'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.about,
    titleKey: 'Check for updates on startup',
    keywords: ['启动时检查更新', '啟動檢查', '自动检查更新', 'update on startup'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.about,
    titleKey: 'Sponsors',
    keywords: ['赞助', '贊助', '支持', 'sponsor'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.about,
    titleKey: 'Github',
    keywords: ['仓库', '儲存庫', '源码', 'source', 'repository'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.about,
    titleKey: 'Debug',
    keywords: ['调试', '除錯', '排查', 'debug', 'javascript'],
  ),
  const SettingsEntry(
    page: SettingsPageIndex.about,
    titleKey: 'Logs',
    keywords: ['日志', '日誌', '应用日志', 'logs'],
  ),
  // The shortcut rows are generated from the shared action registry, so they
  // are indexed from it: one entry per action, on the shortcuts page.
  for (final action in shortcutActions)
    SettingsEntry(
      page: SettingsPageIndex.shortcuts,
      titleKey: action.titleKey,
      keywords: const ['快捷键', '快捷鍵', '键位', 'shortcut'],
    ),
]);

/// One catalog entry that matched a query, with the rank the query gave it.
class SettingsSearchHit {
  const SettingsSearchHit({required this.entry, required this.inTitle});

  final SettingsEntry entry;

  /// Whether the query matched the row title itself; those hits rank above
  /// hits that only matched an alias, an option value or the category name.
  final bool inTitle;
}

/// Settings matching [query], best first.
///
/// Matching is case-insensitive and every whitespace-separated word must
/// appear somewhere in the entry: the row title, one of its aliases, one of
/// its option labels or the name of its category. Chinese queries need no
/// segmentation because any of those fields is matched as a substring.
List<SettingsSearchHit> searchSettings(String query) {
  final words = query
      .toLowerCase()
      .split(RegExp(r'\s+'))
      .where((word) => word.isNotEmpty)
      .toList();
  if (words.isEmpty) return const [];
  final hits = <SettingsSearchHit>[];
  for (final entry in settingsCatalog) {
    final title = entry.titleKey.tl.toLowerCase();
    final category = settingsCategoryTitles[entry.page].tl.toLowerCase();
    final fields = <String>[
      title,
      category,
      for (final keyword in entry.keywords) keyword.toLowerCase(),
      for (final option in entry.optionKeys) option.tl.toLowerCase(),
    ];
    if (!words.every((word) => fields.any((f) => f.contains(word)))) continue;
    hits.add(
      SettingsSearchHit(entry: entry, inTitle: words.every(title.contains)),
    );
  }
  // Title matches float to the top; everything else keeps the catalog order,
  // which is the order the pages themselves present the rows in.
  return [
    ...hits.where((hit) => hit.inTitle),
    ...hits.where((hit) => !hit.inTitle),
  ];
}
