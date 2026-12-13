# Tasks

> 环境：`export https_proxy=http://127.0.0.1:7897 http_proxy=http://127.0.0.1:7897`，Flutter 用 fvm 3.47.7（`.fvmrc`）。
> 分支：全部改动只在 `dev` 上做，不 merge / 不 rebase / 不 push。

## 1. 定位与证据

- [x] 1.1 复现并取证：在 `message.dart` 临时加 `debugPrint` 探针，确认 `state`/`overlay` 均非空、`_ToastStack` 构建 `toasts=1`、`_ToastOverlay` 布局在 `(333,889) 96x35`；用 300 帧 `grim` 连拍证明该区域零像素变化；日志无异常。探针已 `git checkout` 还原。验收点：证据可复述到具体坐标与帧数（见 design §1.2）。
- [ ] 1.2 确认绘制层级：在探针里打印 toast element 的祖先链，确认 `Navigator` 是否出现在 toast 之上（即 toast 是否位于路由子树内）。验收点：给出「有/无 Navigator 祖先」的明确结论，作为方案 A/B 的选择依据。
- [ ] 1.3 确认根 Overlay 可用性：在普通页面与对话框两种 context 下分别打印 `Navigator.of(context, rootNavigator: true).overlay != null`。验收点：两条来源都有结论。

## 2. 实现

- [ ] 2.1 `showToast` 改为优先插入根 Overlay：`Navigator.of(context, rootNavigator: true).overlay`，取不到时退回 `OverlayWidgetState.overlayKey`，两者皆无则静默返回。验收点：`lib/main.dart` 零改动。
- [ ] 2.2 entry 生命周期收敛到 `OverlayWidgetState`：2 秒计时、多条堆叠、`dispose` 时移除；重复移除不得抛异常。验收点：连续触发 3 条后全部按时消失，页面销毁无异常日志。
- [ ] 2.3 定位改用视口尺寸兜底：toast 的 bottom 偏移以 `MediaQuery.size` 为准，不依赖宿主 Overlay 的局部尺寸。验收点：窄窗（≤900 宽）与全屏下 toast 均完整可见。
- [ ] 2.4 非拦截：toast 外层包 `IgnorePointer`，显示期间指针事件穿透到底层控件；不抢焦点、不阻断 Escape。验收点：三条各一条断言。

## 3. 测试

- [ ] 3.1 结构断言：toast 的宿主 `Overlay` 是根导航器的 `Overlay`，且不在页面 `Scaffold` 子树内；element 树中**只有一个** `Navigator` 祖先（即根导航器）。验收点：三条断言同时成立。（原写法「零个 Navigator 祖先」与方案 B 互斥——`Overlay` 本身就是 `Navigator` 的子节点，2026-12-13 实施时由 agent 指出并改判。）
- [ ] 3.2 视口断言：`tester.getRect(toast)` 的 left/right/bottom 均在视口内。验收点：一条用例，阈值取视口矩形。
- [ ] 3.3 两条来源：普通页面 `context.showMessage` 与 `showDialog` 内 `context.showMessage` 各一条用例。验收点：两条都能找到 toast 文本。
- [ ] 3.4 生命周期：`pump(2s)` 后消失；连续两条纵向堆叠且顺序正确。验收点：两条时间/顺序用例。
- [ ] 3.5 非拦截：toast 显示期间点击其覆盖区域的按钮，回调仍被触发。验收点：点击计数 +1。
- [ ] 3.6 保护回归：`test/components/` 下与 message / toast 相关的既有用例全绿，零新增 skip。验收点：命令与计数写入交付说明。

## 4. 自检与交付

- [ ] 4.1 `fvm flutter analyze --fatal-infos --fatal-warnings` 保持 0 项（先在 `tool/code_audit` 执行 `dart pub get --enforce-lockfile`）。验收点：0 项。
- [ ] 4.2 `git diff --check` 干净；`pubspec.lock` 零差异；`lib/main.dart` 零差异（方案 B 下）。验收点：三项确认。
- [ ] 4.3 全量 `fvm flutter test` 作为回归（本 change 影响所有消息调用点）。验收点：通过数、失败数、skip 数写入交付说明。
- [ ] 4.4 编写 `delivery.md`：证据（坐标 + 帧数）、方案取舍、改动文件、命令与计数、局限。验收点：含以上五节。

## 5. 真实入口验收（待 owner）

- [ ] 5.1 niri-stage 内走查：搜索 → 跳页对话框 → 输入 `0` → 提交 → **屏幕上出现「无效页码」toast**，2 秒后消失；截图取证。
- [ ] 5.2 同一 stage 内再验一条页面来源的消息（如设置页触发的提示），确认同样可见。
- [ ] 5.3 确认 toast 显示期间点击底层控件仍然生效，且键盘焦点未被抢走。
