# Spec Delta

## Purpose

对 `settings/navigation` 的增量修订：分类按用户任务重排为 8 个固定分类，并补充设置搜索、设置行布局与控件语义、分组面板与滚动视口规则。

## MODIFIED Requirements

### Requirement: 分类归属一致

设置主分类 MUST 按用户任务划分为固定 8 个并保持顺序：Reading（阅读）、Appearance & Layout（外观与布局）、Explore & Search（发现与搜索）、Favorites（收藏）、Network（网络）、App & Data（应用与数据）、Keyboard shortcuts（快捷键）、About & Advanced（关于与高级）。工作区布局类偏好（标签栏位置、关闭标签后、应用启动）MUST 归入 Appearance & Layout 的 Layout 分区；应用级行为与数据（初始页面、章节顺序、语言、缓存与导入导出、远程存储）归入 App & Data；阅读器相关设置归入 Reading；编辑/发现与搜索相关偏好归入 Explore & Search；收藏偏好归入 Favorites；代理与 DNS 归入 Network；「快捷键」继续作为独立主分类直接可见（owner 2026-10-22 裁决）；调试、日志等高级入口归入 About & Advanced。

#### Scenario: 查找启动页设置

- **WHEN** 用户想修改应用启动时打开的页面
- **THEN** 该设置（「初始页面」等启动行为）位于 App & Data 分类下

#### Scenario: 查找标签栏位置设置

- **WHEN** 用户想修改「标签栏位置」「关闭标签后」「应用启动」
- **THEN** 这些设置位于 Appearance & Layout 分类的 Layout 分区下

#### Scenario: 查找键位设置

- **WHEN** 用户想在设置中修改快捷键
- **THEN** 「快捷键」作为独立分类直接出现在设置主分类列表中

#### Scenario: 分类顺序

- **WHEN** 用户打开设置页左栏
- **THEN** 8 个分类按 Reading / Appearance & Layout / Explore & Search / Favorites / Network / App & Data / Keyboard shortcuts / About & Advanced 的顺序显示

#### Scenario: 浏览分类内容

- **WHEN** 用户打开「发现与搜索」分类
- **THEN** 其中不出现与发现/搜索无关的 App 级数据或外观设置

### Requirement: 非设置内容不占主导航

统计页面 MUST NOT 作为设置分类占据主导航格子；Debug 工具 MUST NOT 对普通用户直接可见。

#### Scenario: 普通用户视角

- **WHEN** 普通用户打开设置
- **THEN** 主导航 MUST NOT 出现 Debug 分类；阅读统计 MUST NOT 出现在设置分类列表中

#### Scenario: 访问调试工具

- **WHEN** 用户需要访问 Debug 工具
- **THEN** MUST 通过 About & Advanced 分类下的「高级」入口（或等价显式入口）到达

## ADDED Requirements

### Requirement: 设置搜索

设置左栏顶部 MUST 提供搜索框（`.tl` key `Search settings`，带搜索图标与清除按钮，Ctrl/Cmd+K 聚焦，Esc 清空并失焦）。输入非空时结果列表 MUST 替换分类列表；匹配大小写不敏感、多词要求全部命中，覆盖标题翻译、别名 keywords、选项文案与分类名；标题命中优先于别名/选项/分类命中；空结果显示 `No settings found`。点击结果 MUST 切换到所属分类页并滚动到目标设置行且短暂高亮（减少动画时零时长）；compact 下进入对应详情页。搜索索引 MUST 来自 `lib/features/settings/settings_catalog.dart` 统一描述清单（含 `page / titleKey / keywords / optionKeys`），并由覆盖守卫测试保证源文件中每个字面量设置行标题都已登记；不得手写第二份索引。

#### Scenario: 中文别名命中

- **WHEN** 用户在设置搜索框输入「标签栏」
- **THEN** 结果包含 Tab bar position，点击后切到 Appearance & Layout 并滚动高亮该行

#### Scenario: 选项值命中

- **WHEN** 用户搜索某选项文案（例如「详细」或「紧凑」）
- **THEN** 对应设置项出现在结果中

#### Scenario: 无结果

- **WHEN** 用户输入不匹配任何设置的关键词
- **THEN** 左栏显示 `No settings found`

#### Scenario: 清单覆盖守卫

- **WHEN** 新增一个设置行但忘记在 settings_catalog 登记
- **THEN** 覆盖守卫测试失败并指出缺失标题

### Requirement: 设置行布局与控件语义

设置详情页内容 MUST 居中限宽 `AppSizes.settingsContentMaxWidth`（800）；设置行 MUST 使用 `SettingRow`：左侧弹性标签列与右侧固定 `AppSizes.settingsControlColumnWidth`（260）宽的控件列相邻，所有控件右缘对齐同一控件列右缘（Switch/下拉/按钮贴右、分段控件占满列宽），窄于 `AppSizes.settingsRowStackWidth`（480）时上下堆叠。控件按语义选择：开关语义 → Switch；2–3 个短标签互斥枚举（2 项每标签 ≤12 字符、3 项每标签 ≤6 字符）→ 分段控件（所有分段可见、单击生效）；4+ 选项或长标签 → 下拉；数值 → Slider + 可读数值；文本 → 输入框 + 动作按钮。复合设置行（如 `ReaderBrightnessControl`）MUST 复用同一控件列几何，不得因混用 `SwitchTile` 默认内边距与相邻开关错位。面板内列表行（阅读模式方案管理）的名称与操作组 MUST 在同一水平线。

#### Scenario: 控件右缘对齐

- **WHEN** 同一页面混排开关、分段控件与下拉
- **THEN** 所有控件的右缘落在同一控件列右边界上，开关不再有居中和靠右两种位置

#### Scenario: 三选项分段控件

- **WHEN** 某设置项有 3 个短标签互斥选项（如 左边/底部/右边）
- **THEN** 以分段控件呈现，三个选项同时可见，单击即写入

#### Scenario: 长标签回退下拉

- **WHEN** 某设置项有 4+ 选项或标签超出长度预算
- **THEN** 以圆角浮层下拉呈现

#### Scenario: 夜间调光对齐

- **WHEN** 用户在阅读设置中查看「夜间调光」开关
- **THEN** 该开关右缘与同组 SettingRow 的开关右缘一致

#### Scenario: 方案管理单行

- **WHEN** 用户打开「管理方案…」浮动面板
- **THEN** 每个方案行的拖拽手柄、名称、上移/下移/应用/更多按钮位于同一水平线

### Requirement: 分组面板与滚动视口

同一分组的设置行 MUST 放在 `SettingGroup` 面板内：`contentSurfaceRaised` 底色、圆角 `AppRadius.lg`、1px `contentBorder`、组内行间 1px 分隔线、相邻分组面板间距 `AppSpacing.xl`；分组标题去掉整条底线，仅作为面板名称。设置页滚动视图 MUST 占满右栏视口，限宽 800 只约束滚动内容并居中，滚动条 MUST 贴在设置面板视口最右侧边缘。

#### Scenario: 分组面板

- **WHEN** 用户查看任一设置分类页
- **THEN** 每组设置行被圆角面板包裹并有组内分隔线，组与组之间间距一致

#### Scenario: 滚动条贴右缘

- **WHEN** 用户在 1200 宽窗口中滚动设置详情页
- **THEN** 滚动视图宽度等于右栏宽度，内容居中限宽 800，滚动条位于右栏最右侧
