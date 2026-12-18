# Spec Delta

## Purpose

对 `settings/inplace-editing` 的增量修订：设置就地页面导航最多两层，第三层起改为居中浮动面板（owner 2026-12-18 裁决），取代原「宽屏就地编辑」条款。

## REMOVED Requirements

### Requirement: 宽屏就地编辑

**Reason**: owner 2026-12-18 决定设置页面导航最多两层；第三层及更深的编辑界面不再在右栏就地展开，改为居中浮动面板。

**Migration**: 由下方 `第三层设置浮动面板` 取代；二级分类页内容仍在右栏显示，三级入口一律打开浮动面板。

## MODIFIED Requirements

### Requirement: 状态与保存反馈

无论宿主是居中浮动面板还是 compact 全屏面板，编辑界面 MUST 显示与既有弹窗版相同的保存状态与校验反馈；保存进行中关闭面板 MUST 等待或阻止丢失未完成写入。

#### Scenario: 校验失败

- **WHEN** 代理端口输入非法
- **THEN** 面板内联显示校验错误，与既有文案一致

#### Scenario: 保存中关闭

- **WHEN** 用户在面板内修改设置后立即按 Esc 或点关闭
- **THEN** 面板按既有保存等待规则关闭，不丢失已接受的写入

## ADDED Requirements

### Requirement: 第三层设置浮动面板

设置三级及更深的入口（管理方案、探索/分类/网络收藏页面、搜索源、搜索方案、作者解析黑名单、关键词/评论关键词屏蔽、代理、DNS 覆盖、更新日志、赞助、调试、日志、远程存储设置、自定义图像处理等）MUST 以浮动面板呈现，MUST NOT 在右栏 push 新页面。宽屏面板 MUST 居中、宽 ≤ `AppSizes.settingsPanelWidth`（640）、高 ≤ 窗口 80%、圆角 `AppRadius.lg`、1px `contentBorder`、`contentSurfaceRaised` 底色、`AppShadows.floating`；带标题区与关闭按钮；点击遮罩或按 Esc 关闭；减少动画时零时长。compact 下 MUST 全屏显示。面板内 MUST 允许自身嵌套导航（如方案管理进入编辑），返回只发生在面板内、不触碰外壳导航栈。面板入口页 MUST 剥离自身外层标题栏与返回按钮（`PanelHostScope` 标记），不得出现双标题或双返回；面板内容区独立滚动且滚动条贴面板右边缘。

#### Scenario: 桌面打开三级入口

- **WHEN** 用户在桌面设置「阅读」页点击「管理方案…」
- **THEN** 出现居中浮动面板（宽 ≤640、高 ≤80%），右栏导航栈没有新增可 pop 的页面

#### Scenario: Esc 与遮罩关闭

- **WHEN** 浮动面板打开时按 Esc 或点击面板外遮罩
- **THEN** 面板关闭并回到原设置页

#### Scenario: 面板内导航留在面板内

- **WHEN** 用户在面板内进入下一层（如调试 → 日志）
- **THEN** 返回只撤销面板内这一层，面板本身与外壳导航栈不变

#### Scenario: 窄屏全屏面板

- **WHEN** 窗口处于 compact 形态打开三级入口
- **THEN** 面板全屏显示并带标题与关闭按钮

#### Scenario: 无双标题与双返回

- **WHEN** 面板宿主的入口页原本自带标题栏或返回按钮
- **THEN** 这些外层 chrome 被剥离，只保留面板标题区与关闭按钮
