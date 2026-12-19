# Tasks

> 分支：`ui/desktop-defaults-refactor`（不 merge/push）。每卡完成后提交一个 commit 并勾选对应任务。

## 1. 作者分栏简化

- [x] 1.1 `author_shelf.dart` 重写为纵向分组：作者头（名称 + 数量）+ 普通卡片网格（沿用收藏显示模式/列数）；移除横向卷轴、三态/折叠展开、平台名称内联展开、栏内拖动/跨栏拖动与相关手势；保留多选/点击/菜单/hover 与多作者去重语义；平台名称能力保留在筛选面板。
  - 备注：`FavoriteFolderComics` 现在返回 `SliverMainAxisGroup`（作者头 `AuthorGroupHeader` + `SliverGridComics`），分组仍走 `authorShelves()`（别名/多作者去重/未知作者置末），不再读写 `authorShelfStates`/`authorShelfOrders`；`AuthorShelfState`、移动 API 与数据表原样保留（模型/仓库测试继续通过）；平台名称仅剩筛选栏/弹窗 `_platformNames`。
- [x] 1.2 外部拖动（拖漫画到标签栏新建等）在作者分组模式下不被拦截；相关 `author_shelf_*`/handle 测试按新行为更新，保留业务保护断言；补作者头布局、无横向滚动/无拖动排序、卡片分组测试。
  - 备注：卡片回到普通 `ComicTile`（`ComicSelectionDrag`/`Draggable<WorkspaceComicDrag>`），长按拖动不再重排也不再拦截；旧三态/横滚/栏内拖动/selection handle 断言全部删除，`author_shelf_{ui,layout,drag,hover,independence}` 与 `workspace_author_handle` 按新规格重写（保留多选、右键菜单、点击打开、hover、多作者去重、未知作者组、拖到标签栏新建背景标签、Escape 退出多选）。

## 2. 全部文件夹作者筛选

- [ ] 2.1 「全部」文件夹的创作者筛选可用（别名/规范名匹配不变）；选中作者后结果按收藏夹分组（文件夹名 + 数量），可进入对应文件夹并保留作者筛选；清除筛选恢复普通全部视图；补 widget/单元测试覆盖跨文件夹、多文件夹同漫画、清除筛选与进入文件夹。

## 3. 验证

- [ ] 3.1 analyze 0 项、format 干净、全量 `tool/test.sh` 0 失败；归档前核对全部任务勾选。
