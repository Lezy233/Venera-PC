# 构建与开发

English version: [build.en.md](build.en.md)

本文面向准备从源码构建、测试或维护 Venera-PC 的开发者。安装和使用说明请阅读仓库根目录的 [README](../../README.md)。

## 环境要求

- Flutter `3.47.7`
- Dart `>=3.8.0 <4.0.0`
- JDK `17`，用于 Android 构建
- Rust 工具链；Android 构建需要安装对应 Android targets
- 目标平台原生构建环境，例如 Android SDK / NDK、Xcode、Visual Studio 或 Linux GTK/WebKit 依赖
- Windows 本地构建需要开启系统“开发者模式”；PDF 导入依赖的 `pdfrx` native assets 会在构建时创建符号链接

先检查 Flutter 环境：

```bash
flutter doctor -v
flutter --version
```

## 获取依赖

克隆仓库后，使用仓库锁文件获取依赖：

```bash
git clone https://github.com/Lezy233/Venera-PC.git
cd Venera-PC
flutter pub get --enforce-lockfile
```

不要在不了解依赖影响的情况下删除或重新生成 `pubspec.lock`。

Git fork 的来源、固定 commit 和升级要求见[依赖治理](dependencies.zh.md)。

### 关键依赖锁定

项目依赖 `rhttp 0.15.1`，必须保持 `flutter_rust_bridge 2.11.1`。版本不匹配时，构建可能成功，但应用启动后无法联网，并提示：

```text
flutter_rust_bridge has not been initialized
```

在 PowerShell 中可以检查锁定版本：

```powershell
Select-String pubspec.lock -Pattern "flutter_rust_bridge" -Context 0,6
```

结果应包含：

```yaml
version: "2.11.1"
```

## 质量检查

提交代码前至少运行：

```bash
python .github/scripts/check_structure_imports.py
flutter analyze --no-pub
flutter test --no-pub
git diff --check
```

CI 会使用 `flutter test --coverage` 生成 `coverage/lcov.info`，在工作流摘要中显示行覆盖率，并上传报告产物。当前覆盖率用于建立可见基线，尚未设置统一硬阈值；涉及关键业务路径的改动仍必须增加针对性测试。

PR 还会运行 `依赖安全审查` 和 `PR 平台冒烟构建`。依赖审查会阻止引入高危或严重漏洞依赖；当改动涉及 Flutter 代码、原生平台目录、依赖、构建脚本或工作流时，平台工作流会执行 Windows Debug 构建与原生启动验证，文档等不影响构建的改动会跳过平台任务。Dart 格式检查只针对本次修改的 Dart 文件执行，避免历史格式差异阻塞后续贡献。`main` 分支要求 PR 通过代码分析、依赖审查和平台冒烟构建门禁，并禁止直接强推或删除分支。

涉及发布版本时再运行：

```bash
python .github/scripts/release_version.py --check
```

## 数据目录与调试隔离

Release 构建继续使用 `getApplicationSupportDirectory()` 返回的既有数据目录，bundle id、目录名与升级读取关系保持不变：

- macOS 沙盒：`~/Library/Containers/com.github.lezy233.veneranext/Data/Library/Application Support/com.github.lezy233.veneranext`
- macOS 非沙盒：`~/Library/Application Support/com.github.lezy233.veneranext`
- Windows：`%APPDATA%\com.github.lezy233\VeneraNext`
- Linux：系统数据目录下的应用目录，实际位置以启动日志为准

debug 与 profile 构建改用同一目录下的 `dev/` 子目录，不会读写 Release 数据，也不会自动复制或迁移旧数据。启动时会通过 `Log`（`Application data`）记录实际路径与构建模式：

```text
info Application data ... mode=debug dataPath=... cachePath=...
```

路径可在应用的日志页或数据目录下的 `logs.txt` 中查看；本文中的路径均以该日志为准。

### 清理本地调试数据

退出应用后删除日志中的 `dataPath`（即 `dev/` 目录）即可，Release 数据目录保持不变，下一次调试启动会从空目录开始：

```bash
rm -rf "<日志中的 dataPath>"
```

### 处理已被污染的共享目录

本版本不自动清理既有数据。机器上已有旧版调试数据、并希望 Release 首次启动为空时，先备份再手动删除一次（macOS 沙盒示例，非沙盒把容器路径换成 `~/Library/Application Support/com.github.lezy233.veneranext`）：

```bash
container="$HOME/Library/Containers/com.github.lezy233.veneranext"
cp -R "$container" "$HOME/venera-pc-data-backup"
rm -rf "$container"
```

Windows 对应备份并删除 `%APPDATA%\com.github.lezy233\VeneraNext`。

### 发布前检查

- 在全新 macOS 用户，或删除/隔离 `~/Library/Containers/com.github.lezy233.veneranext` 后首次启动 Release，确认没有标签、漫画源、历史与同步配置。
- 确认启动日志中的数据路径位于该干净目录。
- 构建流程会用 `check_release_artifacts.py` 扫描 macOS `.app`、Windows zip、AppImage、deb 与 rpm 载荷，命中任一受禁用户数据文件名（如 `appdata.json`、`cache.db`、`logs.txt`）或目录（`sources/`、`comic_source/`、`local/`、`window_placement/`）即失败。

## Android 本地构建

CI 不再构建 Android；如需本地构建，release 签名文件放置在：

```text
android/keystore.jks
android/key.properties
```

`android/key.properties` 示例：

```properties
storePassword=你的 store 密码
keyPassword=你的 key 密码
keyAlias=你的 key alias
storeFile=../keystore.jks
```

构建 APK：

```bash
flutter pub get --enforce-lockfile
flutter build apk --release
```

构建产物通常位于 `build/app/outputs/apk/release/`。

签名文件和密码属于敏感信息，不应提交到仓库。

## 桌面端与 iOS 构建

在对应操作系统和原生工具链就绪后执行：

```bash
flutter pub get --enforce-lockfile
flutter build windows
flutter build linux
flutter build macos
```

iOS 可先执行无签名构建验证：

```bash
flutter pub get --enforce-lockfile
flutter build ios --release --no-codesign
```

Windows 安装器、便携包和 winget manifest 的维护方法见 [Windows 分发](../distribution/windows.zh.md)。

## GitHub Actions 与发布版本

仓库工作流负责持续集成、手动构建、tag 发布和分发元数据维护。发布版本号统一维护在 `release.json`：

```json
{
  "version": "1.2.3",
  "build": 123
}
```

准备发布时先更新 `release.json`，再同步并校验相关文件：

```bash
python .github/scripts/release_version.py --write
python .github/scripts/release_version.py --check --tag v1.2.3
```

`pubspec.yaml`、发布 tag 和 `CHANGELOG.md` 版本章节必须与 `release.json` 一致。CI/CD 只覆盖 Windows、macOS、Linux 桌面平台：完整构建与 Release 只生成并发布桌面资产（DMG、Windows 安装包与便携包、DEB、RPM、Arch 包和 AppImage），不再构建或上传 Android/iOS 产物；移动端源码与本地构建能力保留在仓库中，但不再由 CI 构建、检查或发布。

`代码分析` 工作流会运行版本与结构检查、Python 脚本测试、修改文件的 Dart 格式检查、`flutter analyze`、完整 Dart 测试及覆盖率汇总。`依赖安全审查` 会检查 PR 新增或升级的依赖，`PR 平台冒烟构建` 会按改动范围验证 Windows 编译与启动。`完整构建` 在开始桌面多平台构建前会复用同一质量工作流；手动平台构建和 tag 发布则共同复用 `.github/workflows/build.yml`，避免两套构建定义产生差异。

Fastlane Supply 元数据校验与 AltStore 源自动更新工作流已停用，推送、PR 和 Release 不再触发它们；`fastlane/` 目录、AltStore 数据与更新脚本仍保留在仓库中。

AI Issue 检查默认关闭。仅在确认 `API_URL`、`API_KEY` 可用后，将仓库变量 `ENABLE_AI_ISSUE_CHECK` 设为 `true`；可通过 `ISSUE_CHECK_MODEL` 覆盖默认模型。该流程只发表评论和关闭建议，不会自动关闭 Issue。

不要把 Secrets、签名文件或实际密码写入代码、日志和文档示例。

## 构建问题排查

### 构建成功但应用无法联网

优先确认 `flutter_rust_bridge` 仍为 `2.11.1`，并确认依赖是通过当前仓库的 `pubspec.lock` 获取。不要通过盲目升级依赖解决初始化错误。

### 提示 `flutter_rust_bridge has not been initialized`

通常是依赖版本漂移。恢复仓库中的 `pubspec.lock`，确认 Flutter 版本符合要求，再运行：

```bash
flutter pub get --enforce-lockfile
```

### 提示 `Unable to satisfy pubspec.yaml using pubspec.lock`

通常是 Flutter/Dart 版本或包源环境不匹配。先核对本页要求的 Flutter 版本和 `flutter doctor -v` 输出，不要直接删除锁文件。

### macOS 构建失败：`NativeAssetsManifest.json references pdfium`

报错形如：

```text
Exception: The native assets specification at .../VeneraNext.app/Contents/Frameworks/App.framework/Resources/flutter_assets/NativeAssetsManifest.json references pdfium, which was not found in .../build/native_assets/macos/.
```

这是 `pdfrx` / `pdfium_dart` 的 native assets 构建缓存失效：Xcode 嵌入阶段需要 `build/native_assets/macos/pdfium.framework`，但旧缓存没有重新生成它。清除构建缓存后重新获取依赖即可：

```bash
flutter clean
flutter pub get --enforce-lockfile
flutter run -d macos
```

`pdfium` 的 native assets 由构建钩子生成，不要手动删除或替换 `build/native_assets/` 下的文件。清理后仍失败时，再用 `flutter run -d macos -v` 查看 Xcode 嵌入阶段的完整输出。

### Gradle 下载过慢

可以在本地临时切换 Gradle wrapper 镜像或配置网络代理，但环境相关地址不应提交到仓库。提交前应确认 `gradle-wrapper.properties` 没有混入本地镜像改动。
