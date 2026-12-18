# design-system/desktop-shell Specification

## Purpose
桌面外壳规范：窗口框架、顶栏、命令中心、侧栏的布局、密度与交互规则，浅色极简语言在壳层的唯一定义来源（阅读器全屏场景同样跟随本规范的主题规则，不设例外）。

## Requirements

### Requirement: 外壳结构一致

桌面端窗口 MUST 由统一的外壳组件构成（自定义标题栏 + 顶栏 + 导航侧栏 + 内容区），各页面 MUST NOT 自行实现第二套窗口级框架。侧边标签栏模式下的 macOS 与 Linux 是既有外壳的平台适配例外：隐藏独立顶栏并把后退/前进/侧栏开关收进侧边栏顶部（见 `workspace/vertical-tabs`）；Windows 保持上述结构。

#### Scenario: 任意页面

- **WHEN** 用户在桌面端浏览任意页面
- **THEN** 窗口控件、顶栏、导航的位置与行为一致，无页面私造的标题栏

#### Scenario: 侧边模式的平台例外

- **WHEN** 用户在 macOS 或 Linux 上把标签栏位置设为侧边
- **THEN** 独立顶栏隐藏，侧边栏顶部承载后退、前进与侧栏开关，且没有页面另造窗口级框架

### Requirement: 命令中心行为

顶栏搜索框（命令中心）MUST 显示与当前上下文匹配的提示语（已实现：全局搜索/搜索收藏/搜索章节），且在窗口宽度低于展开断点时隐藏。

#### Scenario: 上下文切换

- **WHEN** 用户从收藏页切换到阅读器
- **THEN** 命令中心提示语随之变化，无需用户猜测当前搜索目标

### Requirement: 侧栏控件状态可见

侧栏开关按钮在不可用页面 MUST 显示为禁用态而不是消失，且禁用时有 tooltip 说明原因。

#### Scenario: 非收藏页

- **WHEN** 用户在非收藏页查看顶栏侧栏开关
- **THEN** 按钮可见但置灰，tooltip 说明"仅收藏页可用"

### Requirement: 装饰克制

壳层 MUST NOT 使用移动端装饰（如列表选中项尾随箭头图标）；强调色使用遵循 token 系统。

#### Scenario: 设置分类选中态

- **WHEN** 用户在桌面端选中一个设置分类
- **THEN** 选中态为底色+左侧边条（现状保留），无尾随箭头

### Requirement: Linux 窗口不携带客户端装饰缩放边

Linux 桌面外壳 MUST NOT 挂载 GTK 标题栏或客户端装饰（CSD）缩放边距：窗口 MUST 以自绘 Flutter 外壳呈现无边框内容，GTK 层 MUST 使用 `gtk_window_set_title` 而非 `gtk_window_set_titlebar`/GtkHeaderBar，并保持 `gtk_window_set_decorated(window, FALSE)`。应用自身的 `VirtualWindowFrame` MUST NOT 使用 `DragToResizeArea` 或任何边缘缩放手柄（`windowManager.startResizing` 等），窗口四条边缘 MUST NOT 出现缩放光标。在 niri 等支持 window-initiated resize 的合成器下，拖拽窗口左右边缘 MUST NOT 改变窗口宽高；左边缘的侧栏悬停热区 MUST 完整落在应用内容上（不被缩放边占据）。窗口标题、窗口按钮与拖动区 MUST 保持既有行为；niri 自身 `Mod`+右键拖动的交互缩放不受影响。

#### Scenario: 应用内边缘无缩放手柄

- **WHEN** 用户把指针移到窗口边缘或按住左键拖动边缘（在应用窗口内容范围内）
- **THEN** 不出现缩放手柄或缩放光标，窗口尺寸不变，指针事件按内容区处理

#### Scenario: niri 拖窗口边缘不缩放

- **WHEN** 用户在 niri 下把指针移到窗口左/右边缘并按下拖动
- **THEN** 窗口宽高不变，不出现窗口缩放；指针事件仍按内容区处理

#### Scenario: 左边缘热区命中

- **WHEN** 侧栏收起且指针移到窗口左边缘 16px 热区内
- **THEN** 悬停预览按既有延迟显示，不被 GTK CSD 缩放边拦截

#### Scenario: 窗口标题与按钮不回退

- **WHEN** Linux 窗口显示在任务栏/切换器中或使用右上角窗口按钮
- **THEN** 窗口标题与最小化/最大化/关闭按钮行为与改动前一致
