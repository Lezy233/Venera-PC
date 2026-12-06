# Tasks

> 纯 Dart 逻辑 + 数据契约，无新 UI 文案。环境：`export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`，Flutter 用 fvm 3.47.7（`.fvmrc`）。

## 1. 现状核查与样本采集

- [x] 1.1 核对误归属链路：`grep -n "uploader" lib/features/comic_details/actions.dart` 与 `lib/features/comic_source/models.dart`，确认 `_toFavoriteItem()` 的 `comic.uploader` 回退确实会把上传者写入 `author`；确认 `findAuthor()` 只读 author 命名空间标签。把行号与结论写入交付说明。验收点：结论可复现，指向具体代码行。
  - 备注：`actions.dart:101` `author: comic.findAuthor() ?? comic.subTitle ?? comic.uploader ?? ''` 是全仓库唯一 uploader→author 回退（`grep -rn uploader lib/features/comic_details/` 仅此一处非展示用途）；`models.dart:271-278` `findAuthor()` 只遍历 `isAuthorNamespace()`（`models.dart:308-321`：author/authors/artist/artists/作者/画师），对 wnacg 恒为 null，故回退必然命中 uploader。
- [x] 1.2 采集真实标题样本：从本机历史/收藏或实际来源请求中取 ≥10 条 `wnacg` 标题，必须包含「首括号为作者」「首括号为元数据」「无括号」「多括号前缀」四类各至少 1 条，存入测试数据或交付说明。验收点：四类均有样本，来源标注为真实数据。
  - 备注：本机 dev 数据目录 `local_favorite.db`/`history.db` 为空（0 行），故改用**实际来源请求**：2026-12-06 直连 `https://www.wnacg.link/` 重定向后的 `https://www.wnacg.site/` 首页 + `/albums-index-page-{2,3,5}.html` 抓取 `div.title > a` 共 113 条真实标题（脚本与选择器取自 `wnacg.js` 的 `parseComic`）；选取 12 条覆盖四类并登记在 `test/features/comic_source/source_author_rules_test.dart` 与 `delivery.md` §2（真实抓取样本标注抓取日期与页面）。
- [x] 1.3 确认来源 key 的真实取值（本机已安装脚本 `comic_source/wnacg.js` → key 为 `wnacg`），并确认 `ComicDetails.sourceKey` 在收藏/详情/更新检查三处都可用。验收点：记录 key 值与三处调用点，避免用来源显示名（「紳士漫畫」）做键。
  - 备注：key = `wnacg`（脚本 `~/Projects/Venera-Next-sources/wnacg.js:8` `key = "wnacg"`，显示名 `name = "紳士漫畫"` 不作键）；`ComicDetails.sourceKey`（`models.dart:162`）由 `normalizeComicSourceComicDetails()`（`normalization.dart:120`）统一注入，三处调用点均持有 `ComicDetails`：收藏 `actions.dart:95-106`（`comic.sourceKey`）、详情 `comic_page.dart:379`（同一 `comic`）、更新检查 `follow_updates_manager.dart:71` 与元数据刷新 `favorite_metadata_update.dart:195`（`info.sourceKey`，来自 `loadComicInfo` → `source_comic_parser.dart:26-36`）。

## 2. 实现

- [x] 2.1 新增 `lib/features/comic_source/source_author_rules.dart`：`deriveSourceAuthor(sourceKey, title)` + 纯函数规则注册表，只注册 `wnacg`；实现开头括号组解析、黑名单、长度与空白校验。验收点：函数无 IO、无全局状态，未注册来源直接返回 `null`。
  - 备注：新增 `lib/features/comic_source/source_author_rules.dart`（`AuthorFromTitle` typedef、`sourceAuthorRules = {'wnacg': authorFromWnacgTitle}`、`deriveSourceAuthor`）；仅扫描标题开头连续括号组（`[]`/`［］`/`【】`），元数据精确集 + 关键词集双重黑名单，非注册来源直接返回 `null`；无 IO、无可变全局状态（仅有 `final` 正则常量）。
- [x] 2.2 改造 `ComicDetails.findAuthor()`：作者标签 > 已注册来源标题规则 > `null`。验收点：既有标签路径行为不变；无标签时仅对注册来源新增解析。
  - 备注：`models.dart` 拆分 `findAuthorTag()`（原标签扫描逻辑原样保存）与 `findAuthor() = findAuthorTag() ?? deriveSourceAuthor(sourceKey, title)`；标签存在时行为与改前完全一致，标签缺失时仅注册来源（`wnacg`）新增解析。
- [x] 2.3 删除 `_toFavoriteItem()` 中 `comic.uploader` 作为作者的回退（保留 `findAuthor() ?? subTitle ?? ''` 的空作者结果）。验收点：全仓库检索 `author` 赋值处不再出现 `uploader`；`grep -n "uploader" lib/features/comic_details/actions.dart` 只剩上传者展示相关用途。
  - 备注：`actions.dart` 的 `_toFavoriteItem()` 改为 `favoriteItemFromComic(comic)`，组装逻辑抽到同文件顶层公开函数 `favoriteItemFromComic()`（`author: comic.findAuthor() ?? comic.subTitle ?? ''`），便于单测锁定“不得回退 uploader”；`grep -rn uploader lib/features/comic_details/` 现在只剩 `comic_page.dart:800-804` 的上传者信息区展示（actions.dart 内仅注释提及）；`grep -rn "author:.*uploader" lib/` 无命中。
- [x] 2.4 既有收藏纠偏（仅当实现需要）：在 `favorite_metadata_update` 增加「旧 author == 本次 uploader 且解析作者非空」的替换分支，幂等且不触发额外请求。验收点：不满足条件时字段零变化；补充说明为何不在 `follow_updates_manager` 做同样替换（已无 uploader 回退）。
  - 备注：`favorite_metadata_update.dart` 抽出 `_author(item, info)`：声明作者（标签/副标题）优先 → 仅当 `findAuthor()` 非空、`info.uploader` 非空、`item.author == uploader`、`ComicType.fromKey(info.sourceKey) == item.type` 四条同时成立才替换，其余一律保留 `item.author`（幂等，复用本次已读 `info`，零额外请求）。**不在 `follow_updates_manager` 做同样替换**：该路径本来就没有 uploader 回退（改为标签作者后才写入），无错值可纠；且文件夹级“检查更新”会一次重写大量条目，属于 spec 禁止的批量重写，故只把它的取值方式固定为 `findAuthorTag()`（仅来源声明值），把标题规则留在用户单条触发的元数据刷新里。

## 3. 回归测试

- [x] 3.1 表驱动单元测试覆盖 1.2 的四类样本：作者解析正确、元数据不误判、无括号留空、未注册来源为空。验收点：每个样本一行断言；新增黑名单条目必须同时新增用例。
  - 备注：`test/features/comic_source/source_author_rules_test.dart` 25 例（表驱动：7 条作者样本、2 条元数据样本、4 条无括号样本、2 条多括号样本，另有全/半角与方头括号、非开头括号、畸形括号、翻译/版本元数据、未注册来源、`findAuthor` 标签优先/上传者不参与）；黑名单每个条目都有 `translation and version metadata never become authors` 同时覆盖。
- [x] 3.2 收藏项 author 断言：`findAuthor()` 为空且来源只给 `uploader` 时，`FavoriteItem.author` 为空（不是上传者）；标签优先用例单独一条。验收点：把回退加回去该用例必须失败。
  - 备注：`test/features/comic_details/favorite_item_author_test.dart` 6 例，直接断言 `favoriteItemFromComic()`：uploader→`author` 为空（把 `?? comic.uploader` 加回去必失败）、标题规则供作者、标签优先单独一条、未注册来源留空、副标题回退保留、身份/标签映射不变。
- [x] 3.3 更新检查断言：来源返回 `uploader` 与可解析标题时，收藏条目作者按 2.4 条件更新；不可解析或作者与上传者不同则保持原值。验收点：两个方向各一条用例。
  - 备注：`test/features/favorites/favorite_metadata_author_test.dart` 7 例覆盖两个方向（写入：旧值==uploader 且标题可解析 → 换为解析作者且其它字段/时间不变；保留：标题不可解析、用户作者!=uploader、旧值==其他 uploader、来源 key 不同、无 uploader），另有幂等用例；另在 `test/features/follow_updates/follow_updates_test.dart` 新增 1 例锁定“文件夹级检查不从标题推导作者”。
- [x] 3.4 既有保护回归：`test/features/favorites/` 与 `test/features/comic_source/` 中与作者、收藏元数据、来源解析相关的测试全绿，零新增 skip。验收点：命令与计数写入交付说明。
  - 备注：按「作者/收藏元数据/来源解析」精确选文件：`favorite_metadata_update_test` + `favorite_models_test` + `creator_platform_names_test` + `author_shelf_model_test` + `favorite_filters_test` + `source_parser_test` + `chapter_position_test` → **52 通过 / 0 skip**；`test/features/follow_updates` + `comic_details/{favorite_lifecycle,comic_details_page,action_button}_test` → **61 通过 / 0 skip**。整目录跑时的 6 例失败为 `flutter_qjs` 原生库在本机不可加载的环境基线问题（与作者解析无关），已写入 `delivery.md` §4。

## 4. 自检与交付

- [x] 4.1 `fvm flutter analyze --fatal-infos --fatal-warnings` 保持基线 0 项（先在 `tool/code_audit` 执行 `dart pub get --enforce-lockfile`）。验收点：0 项。
  - 备注：`fvm` 3.47.7 安装目录为空（`fvm flutter` 报 3.47.7 未安装、离线安装失败），改用同版本 homebrew Flutter 3.47.7；`tool/code_audit` 已 `dart pub get --enforce-lockfile`；全仓库 `flutter analyze --fatal-infos --fatal-warnings` → **No issues found! (0 项)**。
- [x] 4.2 `git diff --check` 干净；`pubspec.lock` 零差异；`assets/init.js` 与已安装来源脚本零改动。验收点：三项均为空/零差异。
  - 备注：`git diff --check` 无输出；`git status --short pubspec.lock pubspec.yaml assets/init.js` 无输出（多个 `flutter test/analyze` 触发的 `pub get` 未改写 `pubspec.lock`）；已安装来源脚本在仓库外（`~/Projects/Venera-Next-sources/`），本 change 未写入。
- [x] 4.3 编写 `delivery.md`：链路结论与行号、样本清单、改动文件、命令与计数、纠正边界与局限（真实来源抓取需联网，owner 实机验收）。验收点：含以上五节。
  - 备注：已写 `openspec/changes/source-author-from-title/delivery.md`，§1 链路与行号、§2 样本清单（真实抓取来源与四类）、§3 改动文件、§4 命令与计数（含环境基线失败说明）、§5 纠正边界、`follow_updates` 取舍、待裁定残留（`[遊戲CG][NEKOPARA After][有碼]`）与保守取舍。

## 5. 真实数据验收（待 owner）

> executor 不勾选本节：需要 owner 在本机 GUI + 真实 `wnacg` 来源上实机验收（本机 dev 数据目录无已安装来源脚本、无历史/收藏）。

- [x] 5.1 在真实 `wnacg` 来源打开一部标题带作者前缀的漫画：详情副标题显示作者；收藏后创作者区域显示作者而不是上传者；上传者仍在信息区单独显示。验收点：三条同时成立。
  - 备注：owner 实机验收通过 2026-12-07
- [x] 5.2 对已存在错误作者的收藏条目触发元数据刷新，确认按 2.4 条件自愈；再取一条标题无作者前缀的条目，确认其作者不被改成其它值。验收点：两条互不干扰，无批量重写痕迹。
  - 备注：owner 实机验收通过 2026-12-07
