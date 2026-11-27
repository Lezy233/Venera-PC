# Delivery — dev-release-data-isolation

状态：**owner 已于 2026-11-27 验收通过（tasks 12/12）并归档**，见 §9；architect 复核与自检结果见 §3、§8。

## 1. 诊断结论（tasks 1.1 / 1.2）

- 已发布 `v1.19.0` 的三类产物均不含用户数据（见 §4）。
- macOS DMG 实包核对：`7z x` 解出 `VeneraPC.app` + `Applications` 链接；`.app` 内 116 个文件，仅 `Contents/{_CodeSignature,Frameworks,Info.plist,MacOS,PkgInfo,Resources}`；按受禁名搜索 0 命中。
- `Info.plist`：`CFBundleIdentifier = com.github.lezy233.veneranext`、`CFBundleName = VeneraPC`。Release 与调试构建共用该 bundle id，故共用同一 Application Support / 沙盒容器。
- `getApplicationSupportDirectory()` 实际路径：
  - macOS 沙盒：`~/Library/Containers/com.github.lezy233.veneranext/Data/Library/Application Support/com.github.lezy233.veneranext`
  - macOS 非沙盒：`~/Library/Application Support/com.github.lezy233.veneranext`
  - Windows：`%APPDATA%\com.github.lezy233\VeneraNext`
  - Linux（本次实测，`XDG_DATA_HOME` 隔离）：`<XDG_DATA_HOME>/com.github.lezy233.veneranext`
- 兼容边界：Release 路径、bundle id、目录名、升级读取关系不变；不迁移、不删除、不新增重置入口。

## 2. 改动文件

| 文件 | 改动 |
|------|------|
| `lib/foundation/app.dart` | 新增 `resolveAppDataPath(basePath, {isRelease})` 与 `prepareAppDataPath(...)`；`App.init` 以 `kReleaseMode` 选择路径并为非 Release 创建 `dev/`；`buildMode` 与启动日志 |
| `test/foundation/app_data_path_test.dart` | 新增 6 项路径解析/目录创建测试 |
| `.github/scripts/check_release_artifacts.py` | 新增产物洁净性扫描（`--app` / `--zip` / `--dir`） |
| `.github/scripts/tests/test_release_artifacts.py` | 新增 9 项脚本单测 |
| `.github/scripts/tests/test_release_artifact_workflow.py` | 新增 4 项工作流静态测试（锁三平台检查） |
| `.github/workflows/build.yml` | macOS 扫描 `.app`、Windows 扫描 zip、Linux x64/ARM64 解包扫描 AppImage |
| `doc/development/build.zh.md` / `.en.md` | 数据目录、日志定位、`dev/` 清理、被污染目录手动处理、发布前检查 |
| `openspec/BACKLOG.md` | 已知债务新增「发布前干净环境首启验收」 |

未改：`pubspec.yaml`、`pubspec.lock`、bundle id / application id、数据格式、同步协议、正式 specs、proposal/design/spec delta。

## 3. 自检结果

| 检查 | 命令 | 结果 |
|------|------|------|
| Dart 新增测试 | `fvm flutter test --no-pub test/foundation/app_data_path_test.dart` | 6 通过 / 0 失败 / 0 skip |
| analyze（lib） | `fvm flutter analyze --no-pub lib` | 0 项 |
| analyze（test） | `fvm flutter analyze --no-pub test` | 0 项 |
| Python 全量脚本测试 | `python3 -m unittest discover -s .github/scripts/tests -p "test_*.py"` | 177 通过 / 0 失败 / 10 skip（基线 164/0/10，新增 13） |
| 空白检查 | `git diff --check` | 通过 |

说明：整库 `fvm flutter analyze --fatal-infos --fatal-warnings` 在本机出现 12 条 `path_does_not_exist`，全部指向被 `.gitignore` 忽略的 `tmp/dmg/**`（历史 DMG 解包遗留，非仓库内容、非本 change）；`lib` 与 `test` 分别分析均为 0。

## 4. 产物洁净性回归（当前 1.19.0 实包，tasks 5.2）

| 产物 | 大小 | 命令 | 结果 |
|------|------|------|------|
| `VeneraPC-1.19.0-windows.zip` | 26,855,279 B | `check_release_artifacts.py --zip` | clean，退出 0 |
| `VeneraPC-1.19.0+235-x86_64.AppImage` | 118,106,616 B | `--appimage-extract` 后 `--dir` | clean，退出 0 |
| `VeneraPC-1.19.0+235.dmg` | 51,955,127 B | `7z x` 解出 `.app` 后 `--app` | clean，退出 0；受禁名 0 命中 |

## 5. 真实 debug 启动验证（tasks 5.2）

构建：`fvm flutter build linux --debug --no-pub` 成功。

隔离环境：`HOME=/tmp/ddi-home XDG_DATA_HOME=/tmp/ddi-xdg-data XDG_CACHE_HOME=/tmp/ddi-xdg-cache DISPLAY=:2`，`timeout 20–30` 启动 `build/linux/x64/debug/bundle/venera-pc`。

- 日志（`<dataPath>/logs.txt`）：

  ```text
  info Application data ...
  mode=debug dataPath=/tmp/ddi-xdg-data/com.github.lezy233.veneranext/dev cachePath=/tmp/ddi-xdg-cache/com.github.lezy233.veneranext
  ```

- 首次启动后数据仅落在 `.../veneranext/dev/`（`appdata.json`、`implicitData.json`、`cache.db`、`history.db`、`local.db`、`local_favorite.db`、`cookie.db`、`comic_source/`、`local/`、`window_placement/`）。
- 在父目录放置 Release 侧哨兵 `appdata.json`，记录 SHA-256 与 mtime 后再次启动 debug：
  - SHA-256 仍为 `256db8c9…2fed73`；
  - mtime 仍为 `1795784143`；
  - 父目录只有该哨兵与 `dev/`，无其他写入。
- 局限：这是 Linux 上以「同一父目录 + Release 侧哨兵」模拟 Release 数据，不是 macOS Release 构建本身；macOS 首启仍按 §6 执行。

## 6. 干净环境首启验收步骤（tasks 5.1，待发布前执行）

1. 新建 macOS 用户，或把 `~/Library/Containers/com.github.lezy233.veneranext` 移出（可先 `cp -R` 备份）。
2. 启动 Release：确认工作区无自带标签、无漫画源、无历史、无同步配置。
3. 打开日志页或 `dev` 之外的 `logs.txt`，确认 `mode=release` 且 `dataPath` 不含 `dev`、位于该用户/容器内。
4. 截图只留 `/tmp`，不入库；文字记录路径与结果。

该清单已写入 `doc/development/build.zh.md` / `.en.md` 的「发布前检查」，并登记到 `openspec/BACKLOG.md` 已知债务。**本机为 Linux，未执行 macOS 首启，5.1 保持未勾选。**

## 7. 已知局限

- 既有共享数据不会被自动清理；已被调试数据污染的机器需按文档备份后手动删除一次。
- 产物检查只按明确文件名/目录名匹配；改名后的用户数据文件无法识别，新增同名合法资源需显式评审。
- 本 change 未在 macOS / Windows 上做本地构建验证，工作流步骤由静态测试锁定，实际执行留给 CI 与发布验收。

## 8. 扫描器缺口修复（architect 复核后追加，2026-11-27）

### 8.1 缺口

architect 复核发现：§5 记录的 Linux debug 实际数据含 `cache.db`、`cookie.db`、`local_favorite.db`、`logs.txt`、`comic_source/`、`local/`、`window_placement/`，而初版脚本只拒绝 `appdata.json`、`implicitData.json`、`syncdata.json`、`sources/`、`history.db`、`favorites.db`、`local.db`；把前几项放进目录后脚本仍判 clean。

### 8.2 最终名单（`FORBIDDEN_FILES` / `FORBIDDEN_DIRECTORIES`）

- 文件：`appdata.json`、`implicitData.json`、`syncdata.json`、`history.db`、`favorites.db`、`local.db`、`cache.db`、`cookie.db`、`local_favorite.db`、`logs.txt`（新增 4 项）。
- 目录：`sources`、`comic_source`、`local`、`window_placement`（新增 3 项，保留 `sources`）。

来源：`lib/foundation/app.dart` 与数据层现有文件名 + 一次真实 debug 启动实际写出的数据目录。`--app`/`--zip`/`--dir` 其余逻辑（zip 隐式目录、缺失产物失败、命中打印路径并退出 1）未变。

### 8.3 单测新增

| 用例 | 断言 |
|------|------|
| `test_every_forbidden_directory_name_is_rejected` | 逐个植入 `FORBIDDEN_DIRECTORIES` 成员（内含文件），退出 1 |
| `test_real_user_data_snapshot_is_rejected` | 同时放 `cache.db`、`cookie.db`、`local_favorite.db`、`logs.txt`、`comic_source/x.js`、`local/x`、`window_placement/x`，退出 1 且 violations 逐项命中 |
| `test_clean_app_resource_directory_passes` | `Contents/Resources/Assets.car`、`AppIcon.icns`、`App.framework/.../flutter_assets/assets/logo.png` 返回 0，不误报 |
| `test_zip_with_new_user_data_names_fails` | zip 内含 `logs.txt`、`comic_source/example.js` 时退出 1 |
| `test_linux_scans_deb_and_rpm_payloads_for_both_architectures` | 两个 Linux job 均含 `dpkg-deb -x`、`rpm2cpio`、`--dir`、`check_release_artifacts.py`、`::error::` |

`test_every_forbidden_file_name_is_rejected` 自动覆盖新增文件名，已随名单自动通过。

### 8.4 deb/rpm 载荷步骤与一处误报处理（需 architect 确认口径）

`Build_Linux_x64` / `Build_Linux_ARM64` 在 AppImage 检查之后各新增一步「检查 Linux deb/rpm 载荷不含用户数据」：deb 用 `dpkg-deb -x`、rpm 用 `rpm2cpio | cpio -idm --quiet` 解包到 `mktemp -d`；找不到包或解包失败均 `::error::` 并退出 1，不静默跳过；`cpio` 已加入两个 job 的 apt 安装列表。

**误报与处理**：对 1.19.0 真实 deb 扫整包时，脚本命中 `/tmp/.../usr/local` 并退出 1——`debian/build.py` 的 `INSTALL_PATH = "usr/local/lib/venera-next"`（为升级兼容保留）使 FHS 的 `usr/local` 与受禁数据目录名 `local` 同名。按任务约束未删除 `local` 名单项，改为把 deb/rpm 的 `--dir` 指向安装载荷（deb `usr/local/lib/venera-next`、rpm `opt/venera-next`），与 macOS/AppImage/zip 的整包扫描口径不同，仅影响 Linux 包的系统目录部分（`usr/bin`、`usr/share` 启动器/图标）。如 architect 要求恢复整包扫描，需给脚本加 FHS `usr/local` 例外并同步 spec。

### 8.5 真实产物回归（本次复跑）

| 产物 | 命令 | 结果 |
|------|------|------|
| `VeneraPC-1.19.0+235.dmg`（重新下载，51,955,127 B） | `7z x` → `--app /tmp/ddi2-dmg/VeneraPC.app` | clean，**退出 0**；`find` 确认无 `comic_source`/`local`/`window_placement`/`cache.db`/`cookie.db`/`local_favorite.db`/`logs.txt` |
| `venera-next_1.19.0_amd64.deb`（19,762,196 B） | `dpkg-deb -x` → `--dir .../usr/local/lib/venera-next` | clean，退出 0 |
| `venera-next-1.19.0-235.x86_64.rpm`（24,247,284 B） | 本机无 `rpm2cpio`，改用 `7z x` 解出 cpio 载荷再解包 → `--dir .../opt/venera-next` | clean，退出 0；CI 走 `rpm2cpio \| cpio` |
| `VeneraPC-1.19.0-windows.zip`、`+235-x86_64.AppImage` | 同 §4 | clean，退出 0 |

解包目录全部位于 `/tmp`（`/tmp/ddi2-dmg`、`/tmp/ddi2-deb`、`/tmp/ddi2-rpm`），未进仓库 `tmp/`，避免 `dart analyze` 的 `path_does_not_exist` 假阳性。

### 8.6 修复后自检

| 检查 | 命令 | 结果 |
|------|------|------|
| Python 全量脚本测试 | `python3 -m unittest discover -s .github/scripts/tests -p "test_*.py"` | 182 通过 / 0 失败 / 10 skip（本 change 前 177/0/10，再 +5） |
| Dart 路径单测 | `fvm flutter test --no-pub test/foundation/app_data_path_test.dart` | 6 通过 / 0 失败 / 0 skip |
| analyze | `fvm dart analyze --fatal-infos --fatal-warnings .` | 0 问题 |
| 空白检查 | `git diff --check` | 通过 |

5.1 的 macOS 干净环境首启由 owner 执行，见 §9。

## 9. 验收记录（5.1）

- 2026-11-27 owner 在 macOS 干净环境首启 1.19.0 Release，按 tasks 5.1 的检查项确认：无标签、无漫画源、无历史与同步配置，验收通过。
- 启动日志的数据路径落在该干净环境的数据目录（定位方法见 `doc/development/build.zh.md` / `.en.md` 的「数据目录与调试隔离」）。
- 证据按仓库规则不入库：界面截图为 `.gitignore` 忽略项，由 owner 保留；文字结论记录于本节与 tasks.md 5.1 备注。
- 归档：owner 验收后执行 `openspec archive dev-release-data-isolation`，`foundation/data-directory-isolation` 与 `distribution/release-artifact-hygiene` 两个 delta 合并进正式 specs。
