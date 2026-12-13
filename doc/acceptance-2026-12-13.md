# 2026-12-13 验收清单（macOS 实机）

> 所有代码改动已提交在 `dev` 分支，HEAD `3fc7872`，工作区干净。
> 本文档随仓库提交，macOS 上 `git pull` 后可直接照着点。
> 每项都标了「对应看板卡」与「不通过时怎么办」。验收结论回传给我后，我负责勾 `tasks.md`、写 `delivery.md`、归档 change。

## 0. 准备

```bash
git switch dev && git pull
fvm flutter pub get
fvm flutter run -d macos        # 或 fvm flutter build macos && open build/macos/Build/Products/Debug/*.app
```

- 验收的是 **debug 构建**（窗口标题 `Venera-PC-Dev`），数据目录是 `~/Library/Application Support/com.github.lezy233.veneranext/dev/`。
- ⚠️ dev 数据目录里**可能没有任何漫画源**。跳页验收需要至少一个能返回多页结果的搜索源；没有就先在「设置 → 搜索源 → 添加」里装一个。
- 我这边 Linux 走查用的是离线桩源（`MockPaging`，12 条/页、共 5 页）。macOS 上建议直接用真实源，结论更硬。

---

## 1. 跳页对话框（change: `jump-to-page-keyboard`，tasks 5.1 / 5.2）

**对应看板卡**：`T0:G1`

| # | 步骤 | 期望 |
|---|---|---|
| 1.1 | 搜索出多页结果 → 点页码区（`第 1 / 5 页`）打开「跳转到页面」 | 对话框打开后**光标已在输入框**，不用先点一下 |
| 1.2 | 直接敲 `3` → 按 Enter | 跳到第 3 页，对话框关闭 |
| 1.3 | 再打开，输入 `2` → 点「跳转」按钮 | 与 Enter 等价：跳到第 2 页并关闭 |
| 1.4 | 再打开，输入 `0` → 提交 | 对话框**不关闭**、页码不变、输入保留，**屏幕上出现「无效页码」提示**（见 §2，这条是本次新修的） |
| 1.5 | 输入 `9`（超过最大页）→ 提交 | 同上：不跳转、有提示、可继续改成合法值再提交 |
| 1.6 | 把窗口拖窄（≤900 逻辑像素）+ 系统「文本大小」调到 150% 后重复 1.1 | 对话框完整显示，标题、`页面` 标签、「跳转」按钮都不裁切 |

**不通过时**：把截图 + 窗口宽度 + 缩放值一起给我，我按 `delivery.md` §六 的格式补记，不勾 5.1/5.2。

---

## 2. Toast 可见性（change: `toast-overlay-visibility`，tasks 5.1–5.3）

**对应看板卡**：`toast-overlay-visibility 立项（原 DEFECT 卡）`

背景：这条缺陷是在 Linux 走查时发现的——toast 被正确布局（坐标、尺寸、配色都对）但**从未被绘制**，被路由内容盖住。修复方式是把 toast entry 插进根 Overlay。

| # | 步骤 | 期望 |
|---|---|---|
| 2.1 | 走 §1.4（非法页码提交） | 「无效页码」提示出现在窗口底部居中，约 2 秒后消失，**不被对话框遮罩盖住** |
| 2.2 | 随便触发一条页面级提示（例如「设置 → 关于 → 检查更新」，无更新时会提示） | 同样位置、同样样式出现 |
| 2.3 | 提示显示期间，点击它覆盖区域的控件 | 点击照常生效（toast 不拦截指针） |
| 2.4 | 提示出现时输入框保持聚焦（§1.4 场景） | 主焦点仍在输入框，不被打断 |

**不通过时**：截图 + 是否有异常日志（`设置 → 关于 → 日志 → 打开`）。

---

## 3. 跳过首页（change: `reader-skip-first-page-selection`，tasks 5.1 / 5.2）

**对应看板卡**：`T1:R1`、`T1:R3`、`T1:R4`、`T1:R5`

| # | 步骤 | 期望 |
|---|---|---|
| 3.1 | 阅读器内打开设置面板 → 每屏页数设为 2 →「跳过首页」选「是」→ 关闭面板 | 首屏变成单独一张图，后续按 2 张配对 |
| 3.2 | 重新打开面板 | 该行回显「是」，不回弹 |
| 3.3 | 完全退出应用再启动，重进阅读器 | 值仍是「是」 |
| 3.4 | 切换到另一套阅读方案再切回来 | 值不串、不丢 |
| 3.5 | 检查入口是否还找得到 | 旧开关已从「阅读器设置」移除，该偏好现在**只在阅读模式设置里**（每屏页数 > 1 时出现）。若你觉得「找不到入口」，告诉我，我放宽出现条件 |

---

## 4. 导航历史（change: `workspace-navigation-history`，tasks 5.1 / 5.3 可测，5.2 待 N7）

**对应看板卡**：`T2:N3`、`T2:N4`、`T2:N5`、`T2:N6`、`T2:N9`、`T2:N10`

| # | 步骤 | 期望 |
|---|---|---|
| 4.1 | 搜索 → 打开详情 → 顶栏「←」→ 再点新出现的「→」 | 后退回搜索、前进回详情，页面现场（滚动位置/关键词）不丢 |
| 4.2 | 在根部（刚打开收藏）时看两个按钮 | Back 与 Forward 都置灰但**仍在原位占位**，不是消失 |
| 4.3 | 后退一次后看 Forward | 变可用；再打开一个新页面后 Forward 重新置灰 |
| 4.4 | 菜单「导航」里的 Back / Go forward | 与按钮状态一致，不可用时是禁用项而不是消失 |
| 4.5 | `Alt+←` / `Alt+→` | 分别触发后退 / 前进；输入框聚焦时**不触发** |
| 4.6 | 多标签：标签 A 后退一次 → 切到标签 B → 切回 A | A 的 Forward 状态还在，B 不受影响（不串） |

**5.2 触控板手势暂时不可测**：`trackpad_swipe.dart`（N7）还没实现，因为缺 macOS pan-zoom 证据，见 §5。

---

## 5. 阻塞项：需要一份 macOS 触控板数据（N2b）

这是唯一卡住 `workspace-navigation-history` 收尾的东西。**不用跑完整测试，只要一段日志。**

在 macOS 上临时改一处（改完记得 `git checkout -- lib/main.dart` 还原）：

```dart
// lib/main.dart 顶部
import 'package:flutter/gestures.dart';

// init() 里，WidgetsFlutterBinding.ensureInitialized(); 之后
GestureBinding.instance.pointerRouter.addGlobalRoute((event) {
  if (event is PointerScrollEvent) {
    debugPrint('[evt] scroll dx=${event.scrollDelta.dx} dy=${event.scrollDelta.dy}');
  } else if (event is PointerPanZoomStartEvent) {
    debugPrint('[evt] panzoom-start');
  } else if (event is PointerPanZoomUpdateEvent) {
    debugPrint('[evt] panzoom-update pan=${event.pan} scale=${event.scale}');
  } else if (event is PointerPanZoomEndEvent) {
    debugPrint('[evt] panzoom-end');
  }
});
```

然后 `fvm flutter run -d macos`，做四个动作，把控制台里 `[evt]` 开头的行贴给我：

1. 两指在触控板上**左右滑**（分别向左、向右各一次）
2. 两指**上下滚动**一次
3. 在阅读器里**双指缩放**图片一次
4. 在 gallery 横向翻页一次

我要的是：`pan` 的典型值、`scale` 是否为 1、以及普通滚动到底走 `PointerScrollEvent` 还是 pan-zoom。拿到后 N7 的 80px 阈值和 `scale != 1` 取消条件就能定稿，N7 → N8 → N11 一路推完。

**如果你不想跑**：那就把 2.7 降级为「只验负向约束（`PointerScrollEvent` 不得触发导航），阈值与取消条件标 macOS 待验」，我照样能把 change 推完，但 spec 里那两条会带「未验证」标签。

---

## 6. 现在**不要**验收的部分

- `bookshelf-hover-preview`（24 项）、`workspace-tab-management`（21 项）：一行代码都没动，只有规格。
- `workspace-navigation-history` 的 N7（手势组件）、N8（词条 + delivery）、N11（门禁收尾）：等 §5 的数据。
- `reader-skip-first-page-selection` 的 R2：`Select` 定位问题在 1.3 判定「未能复现」，按 change 契约不动代码，保持暂停。

---

## 7. 结论怎么回传

按编号回：`1.1 通过`、`2.1 失败 + 截图`这种粒度就行。我会：

1. 勾 `tasks.md` 对应项（只有 owner 确认过的才勾）
2. 写各 change 的 `delivery.md`（含证据、命令与计数、局限）
3. `openspec archive` 归档已收完的 change，并同步 `ROADMAP.md`
4. 把看板卡从「待验收」移到「完成」

---

## 附：本轮已完成的自动化门禁（不需要你复验）

- `fvm flutter analyze --fatal-infos --fatal-warnings` → **0 项**
- `test/app_shell` → **112 通过 / 0 失败**
- `test/components`（排除两个 js 原生库用例）→ **269 通过 / 0 失败**
- `test/features/settings` 相关 → **321 通过 / 9 跳过 / 0 失败**
- `test/foundation/shortcuts` → **5 通过**
- 已知环境缺口：`js_input_native_ownership_test.dart` 与 `js_ui_callback_native_test.dart` 需要 `libflutter_qjs_plugin.so`，本机不存在，属既有环境问题，与本轮改动无关。

---

## 8. 追加：触控板手势（nav-history tasks 5.2）

手势组件（`lib/foundation/trackpad_swipe.dart`）已实现，规则按你回传的 pan-zoom 数据定稿。**这条只能 macOS 触控板验。**

| # | 步骤 | 期望 |
|---|---|---|
| 8.1 | 在非阅读器页面，指针停在**窗口左边缘 24 像素内**，两指右滑 | 后退一次 |
| 8.2 | 指针停在**右边缘 24 像素内**，两指左滑 | 前进一次 |
| 8.3 | 指针停在**窗口中间**，同样两指右滑 | **不触发**导航（这是刻意的：中间区域要留给内容） |
| 8.4 | 阅读器内两指左右滑（任何位置，含边缘） | **不触发**导航——阅读器自己用 pan-zoom |
| 8.5 | gallery 横向翻页时两指滑动 | 只翻页，**不触发**前进/后退 |
| 8.6 | 双指上下滚动、双指捏合缩放 | 都不触发导航 |
| 8.7 | 一次滑动只触发一次 | 不会连跳两页 |

如果 8.1/8.2 在边缘也不灵，是阈值（80px）或边缘判定（24px）需要调，把实际手感告我；8.3 若你觉得太难用，我们可以改成「整个非阅读器页面都认，但提高阈值」，只是那样 gallery 之外的横向滚动控件会有冲突风险。

---

## 9. 悬停预览（change: `bookshelf-hover-preview`，tasks 5.1–5.3）

| # | 步骤 | 期望 |
|---|---|---|
| 9.1 | 收起侧栏 → 指针移到顶栏的侧栏开关上停住 | 约 160ms 后侧栏以浮层出现；内容区**没有**被推挤（左边距不变） |
| 9.2 | 指针从开关斜向移进浮层 | 不闪烁、不消失（有宽限期） |
| 9.3 | 指针移出浮层 | 延迟后自动收起；重新悬停开关能再次出现 |
| 9.4 | 浮层里点「搜索」 | 直接进全局搜索，浮层关闭 |
| 9.5 | 键盘：Tab 到开关 | 浮层出现且焦点仍在开关；Tab 可进面板；Escape 关闭且焦点回开关，**不会**立刻重开 |
| 9.6 | 已展开侧栏 / compact 窗口 / 沉浸阅读三种情况悬停开关 | 都不出现多余浮层；点击开关仍是原来的固定展开 |

⚠️ 两个已知取舍（delivery 里已记）：**点面板空白也会关闭预览**；**键盘 Enter 激活导航项不会关闭**（Escape 可以）。觉得不合手感就说，那要动 `navigation_bar.dart` 接口，另立 change。

## 10. 标签管理（change: `workspace-tab-management`，tasks 5.1–5.3）

| # | 步骤 | 期望 |
|---|---|---|
| 10.1 | 多个标签时，右键第一个标签 | 菜单里「向左移动」为禁用；右键最后一个，「向右移动」禁用 |
| 10.2 | 右键中间的标签 →「向右移动」 | **顺序真的变化**（此前右移是空操作，这次修好了）；切过去现场还在 |
| 10.3 | 长按标签拖动 | 左右拖都能换位（左拖原来能用，右拖原来不动） |
| 10.4 | 双击标签行**空白处** | 新建一个标签并激活 |
| 10.5 | 双击**标签本体** | 只激活该标签，不新建 |
| 10.6 | 在空白处按住拖动 | 窗口跟着移动 |
| 10.7 | 标签多到溢出时 | 「新建标签」按钮仍在 |
| 10.8 | 重启应用 | 标签顺序与当前标签保持 |

⚠️ 一处刻意取舍：**双击标签行空白不再最大化窗口**（那块区域现在归窗口拖动与双击新建）。不接受的话说一声。
