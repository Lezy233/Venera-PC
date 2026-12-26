# Tasks

> 分支：`ui/desktop-defaults-refactor`（保留历史，不 merge/push）。每卡完成后提交 commit 并勾选对应任务。

## 1. 设置固定页

- [ ] 1.1 `DesktopWorkspace` 实现工作区级 `settingsOpen` 固定层：不再 `openCurrent` push 设置路由；标签栈/标题/历史/现场不改；点击标签/固定入口/新建退出固定页；再次点设置保持；壳层返回先关固定页；菜单/快捷键同一入口；旧记录 `settings` 路由恢复丢弃回退。补/改导航与恢复测试。
- [ ] 1.2 侧栏左下角设置按钮改 icon-only 方形按钮，与顶部固定入口同命中区/图标/颜色/hover/focus；保留 tooltip；设置固定页打开时选中态；键盘可聚焦激活。补外观/选中/键盘测试。
- [ ] 1.3 验证：相关测试 + `fvm flutter analyze --no-pub --fatal-infos --fatal-warnings` 0 + 改动文件 format + 全量 `tool/test.sh` 0 失败；更新 design-spec 设置页/侧栏条目（如适用）。
