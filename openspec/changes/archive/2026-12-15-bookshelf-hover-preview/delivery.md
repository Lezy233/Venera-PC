# 交付说明

## 1. 现有链路与三形态结论（tasks 1.1–1.3）

| 项 | 结论 |
|---|---|
| 三种形态 | 固定展开（`:249` + `:158`）、compact overlay（`:237`/`:249`）、收起不渲染：`:249` 条件为假时 `widget.navigation` 完全不构建 |
| `expanded` 来源 | `bookshelf_workspace.dart:47`（`!= false`，默认 true），保存路径 `_toggle` `:97–:116` → `saveSetting` → `appdata.updateImplicit` |
| 两条开关路径 | 顶栏 `desktop_top_bar.dart:78` → `chrome.toggleBookshelf` → `_toggleBookshelf`（`desktop_chrome.dart:83`）；自带工具栏 `:184–:188`。两条都落到同一 `_toggle` |
| 现状缺口 | 两条路径此前都**无 hover 上报、无焦点处理**（两文件零 `MouseRegion` 命中） |
| 搜索入口 | `navigation_bar.dart:323–331` → `chrome.openGlobalSearch()` |
| 焦点遍历 | `FocusTraversalGroup` 置于预览 `Positioned` 内、`Material` 外；不复用 `overlayFocus`（它带 closedLoop/parentScope 与 compact 的 Escape 语义） |
| 隐患 | `chrome.setBookshelf()` 无参调用会清空 toggle 并复位 true，顶栏开关会短暂变成 `SizedBox.shrink`；`MouseRegion` 随子树消失不派发 `onExit`，静止指针会把预览「卡」在打开态 |

## 2. 改动文件

| 文件 | 内容 |
|---|---|
| `lib/components/bookshelf_preview.dart`（新增） | `Set<Object>` 记账指针/焦点 claim，汇总成两个 notifier；`clearBookshelfPreviewClaims(owner)` 只清自己的 claim |
| `lib/components/desktop_top_bar.dart` | 顶栏开关接 `MouseRegion` + `Focus`；开关短暂卸载时 post-frame 补清自己的 claim（若同帧已重新注册则不清） |
| `lib/components/bookshelf_workspace.dart` | 预览层 `Positioned`（`AppSizes.bookshelfWidth` + 右侧 hairline `shellBorder` + `AppShadows.floating`，内容复用 `widget.navigation`，无 `ModalBarrier`）；进入/离开延迟 `AppMotion.fast` + 宽限期；Escape 关闭并回焦；预览内搜索走既有入口并关闭；三形态提前返回 |

## 3. 关键取舍

1. **claim 记账而非裸 bool**：两处开关共用一份预览状态，裸 bool 会在「一处卸载」时误清另一处仍在悬停的状态。`Set<Object>` + 按 owner 清理解决了这一点。
2. **Escape 的「焦点落点抑制」标记**：Escape 关闭后焦点按需求回到开关，而「焦点在开关」正是预览的显示条件之一——没有抑制标记就会关掉即重开。标记仅在焦点仍停在开关时生效，主动移开或重新悬停即解除。
3. **点击关闭用指针按下→抬起（≤ `kTouchSlop`）判定**：预览内容复用 `widget.navigation`（与固定侧栏同一实例），不能改 `navigation_bar.dart` 加回调；滚动拖拽已被 slop 排除。副作用：点击面板空白也关闭；键盘 Enter 激活导航项**不会**关闭（Escape 可关）。
4. **可见性由防抖决定**：2.3 的「claim 即渲染」上移为渲染守卫，测试必须 `pump(AppMotion.fast)` 驱动。

## 4. 命令与计数

- `fvm flutter analyze --fatal-infos --fatal-warnings` → **No issues found（0 项）**
- `test/app_shell` 全目录 → **128 通过 / 0 失败 / 0 跳过**（首轮 `workspace_local_reader_route_test` 偶发失败 1 次，单跑与复跑均通过，属既有 flaky）
- 新增 `test/app_shell/bookshelf_hover_preview_test.dart` → **9 通过**
- 保护回归：`bookshelf_workspace` 1 + `bookshelf_matrix` 25 + `desktop_top_bar` 5 + `sidebar_presentation` 15 + `bookshelf_density` 1 + `bookshelf_density_isolation` 2 = **49 通过 / 0 失败 / 0 跳过**
- `git diff --check` 干净；`pubspec.lock` 零差异；新增用户可见文案 0 条

## 5. 局限

- 真实指针手感（斜向移动是否闪烁、宽限期体感）只能实机验收（tasks 5.1–5.3），自动化只覆盖时间边界。
- 「点击面板空白也关闭」是第 3 条取舍的副作用；若 owner 认为不该关，需要把点击关闭改成只认「搜索/导航项」，那要动 `navigation_bar.dart` 的接口，另立 change。
- 键盘 Enter 激活导航项不关闭预览，与点击行为不一致；这是为了让 Enter 的既有语义不被劫持，已在 tasks 5.2 里交给 owner 判断。
