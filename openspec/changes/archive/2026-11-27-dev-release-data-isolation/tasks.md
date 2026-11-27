# Tasks

## 1. 诊断与契约确认

- [x] 1.1 记录已发布 1.19.0 macOS DMG 的包内扫描结果（仅 `.app`/assets/插件资源，无用户数据），并确认 dev/release 共用 bundle id `com.github.lezy233.veneranext` 与同一 Application Support/沙盒容器；核对 `getApplicationSupportDirectory()` 在沙盒与非沙盒下的实际路径并写入交付说明。备注：7z 解开 1.19.0 DMG，`.app` 内 116 文件、受禁名 0 命中，Info.plist 的 `CFBundleIdentifier=com.github.lezy233.veneranext`；沙盒/非沙盒/Windows/Linux 路径与 Linux 实测 `XDG_DATA_HOME` 路径见 delivery.md §1。
- [x] 1.2 明确 release 数据目录保持不变的兼容边界：不迁移、不改 bundle id、不新增重置入口；把本文档与任务作为验收依据。备注：Release 仍走 `getApplicationSupportDirectory()`；未改 bundle id、目录名、数据格式与同步路径，见 delivery.md §1。

## 2. 调试数据隔离

- [x] 2.1 在数据目录解析处引入可测试的纯函数（basePath + isRelease → release 原路径 / debug-profile 的 `dev/` 子目录），`App.init` 用 `kReleaseMode` 选择并确保目录存在；不复制、不迁移、不删除任何既有数据。备注：`lib/foundation/app.dart` 新增 `resolveAppDataPath`/`prepareAppDataPath`，仅非 Release 创建 `dev/`；Windows 旧目录迁移在 Release 路径保持原行为，debug 不写入 Release 目录。
- [x] 2.2 增加路径选择单测：release 返回原路径；debug/profile 返回 `dev/`；两者互不影响；补测 `dev/` 自动创建。运行相关测试并确认现有全量测试不因测试进程落入 `dev/` 而回归。备注：`test/foundation/app_data_path_test.dart` 6 通过 0 失败 0 skip；现有测试均自行设置 `App.dataPath`，无一调用 `App.init()`，不会被 `dev/` 影响。

## 3. 路径可观测与文档

- [x] 3.1 启动日志记录实际 `dataPath`、`cachePath` 与构建模式（release/debug/profile）；确认不输出凭证或用户内容。备注：`Log.info('Application data', 'mode=… dataPath=… cachePath=…')`；真实 debug 启动日志实测见 delivery.md §5，仅路径与模式。
- [x] 3.2 在开发/发布文档中补充：如何从日志定位数据路径、macOS 沙盒与非沙盒路径、如何备份并清理本地 `dev/` 测试数据、已有共享数据需手动清理一次。备注：`doc/development/build.zh.md` 与 `.en.md` 新增「数据目录与调试隔离 / Data Directory and Debug Isolation」（含清理命令与发布前检查）。

## 4. 发布产物洁净性检查

- [x] 4.1 新增 `.github/scripts/check_release_artifacts.py`：支持 `--app <dir>`、`--zip <file>`、`--dir <dir>`，拒绝文件 `appdata.json`、`implicitData.json`、`syncdata.json`、`history.db`、`favorites.db`、`local.db`、`cache.db`、`cookie.db`、`local_favorite.db`、`logs.txt` 与目录 `sources/`、`comic_source/`、`local/`、`window_placement/`，命中打印路径并退出 1。备注：zip 检查覆盖隐式目录条目；缺失路径或参数错误同样返回非零。architect 复核发现原名单漏了真实调试数据文件名（`cache.db`/`cookie.db`/`local_favorite.db`/`logs.txt`/`comic_source/`/`local/`/`window_placement/`），2026-11-27 已补齐，见 delivery.md §8。
- [x] 4.2 为检查脚本补单元测试：干净目录/zip 通过；植入任一受禁文件/目录失败；真实调试数据目录快照失败；干净 App 资源目录不误报；zip 内命中失败；空目录不误报。备注：`test_release_artifacts.py` 13 项通过（初版 9 项 + 新增 4 项）：10 个受禁文件名逐一拒绝、4 个受禁目录名逐一拒绝、真实调试数据快照（`cache.db`/`cookie.db`/`local_favorite.db`/`logs.txt`/`comic_source/`/`local/`/`window_placement/`）逐项命中、`Assets.car`/`App.framework` 资源不误报、zip 新增受禁名命中、无目录条目的 `sources/` 命中、缺失产物失败。
- [x] 4.3 接入 `build.yml`：macOS 检查 `.app`，Windows 检查 zip，Linux 在 AppImage、deb、rpm 生成后分别解包检查；新增工作流静态测试锁定各平台都存在检查步骤与脚本路径。备注：`test_release_artifact_workflow.py` 5 项通过；macOS 用 `--app`，Windows 用 `--zip`，x64/ARM64 均 `--appimage-extract` + `--dir`，并新增 `dpkg-deb -x` / `rpm2cpio | cpio -idm` 解包后 `--dir` 扫描安装载荷（失败显式 `::error::` + 退出 1）；deb 按 `debian/build.py` 装到 FHS `/usr/local`，因此只扫 `usr/local/lib/venera-next`（rpm 为 `opt/venera-next`），避免 `local/` 误报，见 delivery.md §8.4。

## 5. 发布清单与验证

- [x] 5.1 更新发布检查清单：在全新 macOS 用户或清理后的容器中首启 Release，确认无标签、漫画源、历史、同步配置；记录实际启动日志路径与截图/文字证据（截图不入库）。备注：清单已写入 `doc/development/build.zh.md`/`.en.md`「发布前检查」并登记 BACKLOG 已知债务；owner 于 2026-11-27 在 macOS 干净环境首启 1.19.0 Release 验收通过——无标签、漫画源、历史与同步配置，启动日志数据路径落在该干净目录；证据按仓库规则不入库（截图由 owner 保留），文字证据见 delivery.md §9。
- [x] 5.2 用当前 1.19.0 产物回归洁净性脚本（应全部通过）；用一次真实 debug 启动验证写入 `dev/`、Release 数据目录 mtime/hash 不变；记录命令与结果。备注：Windows zip / AppImage / DMG 解包 `.app` 均 clean（delivery.md §4）；Linux debug 实跑写入 `<base>/dev/`，父目录 Release 侧哨兵 hash 与 mtime 不变（§5）。
- [x] 5.3 编写 delivery.md：列出 bundle id/路径结论、改动文件、测试命令与计数、产物扫描结果、干净环境验收步骤、已知局限（既有数据不自动清理）；architect 复核、owner 验收后再提交归档。备注：`openspec/changes/dev-release-data-isolation/delivery.md` 已写；实现未提交，等待复核与验收。

## Workflow follow-up

- owner 验收通过后归档，并把两个新 capability 同步到正式 specs。
- 下一版本发布前必须按 5.1 在干净用户/容器执行一次首启验收；若发现新数据来源，先停下排查而不是清理用户数据。
