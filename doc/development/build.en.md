# Build and Development

Default Chinese version: [build.zh.md](build.zh.md)

This guide is for developers building, testing, or maintaining Venera-PC from source. For installation and usage, see the root [README](../../README.md).

## Prerequisites

- Flutter `3.47.7`
- Dart `>=3.8.0 <4.0.0`
- JDK `17` for Android builds
- A Rust toolchain; Android builds require the corresponding Android targets
- Native tooling for the target platform, such as Android SDK / NDK, Xcode, Visual Studio, or Linux GTK/WebKit dependencies
- Windows local builds require Developer Mode because the `pdfrx` native assets used by PDF import create symbolic links during the build

Check the Flutter environment first:

```bash
flutter doctor -v
flutter --version
```

## Dependencies

Clone the repository and resolve dependencies from its lock file:

```bash
git clone https://github.com/Lezy233/Venera-PC.git
cd Venera-PC
flutter pub get --enforce-lockfile
```

Do not delete or regenerate `pubspec.lock` without understanding the dependency changes.

See [Dependency Governance](dependencies.en.md) for Git fork provenance, pinned commits, and upgrade requirements.

### Critical Version Pin

The project uses `rhttp 0.15.1` and must keep `flutter_rust_bridge 2.11.1`. With an incompatible version, a build may succeed while the resulting application cannot access the network and reports:

```text
flutter_rust_bridge has not been initialized
```

Check the pinned version in PowerShell:

```powershell
Select-String pubspec.lock -Pattern "flutter_rust_bridge" -Context 0,6
```

The result must include:

```yaml
version: "2.11.1"
```

## Quality Checks

Run at least the following before submitting code:

```bash
python .github/scripts/check_structure_imports.py
flutter analyze --no-pub
flutter test --no-pub
git diff --check
```

CI runs `flutter test --coverage`, publishes line coverage in the workflow summary, and uploads `coverage/lcov.info`. Coverage is currently a visible baseline rather than a repository-wide hard threshold. Changes to critical behavior still require focused tests.

Pull requests also run `依赖安全审查` and `PR 平台冒烟构建`. Dependency review blocks newly introduced dependencies with high or critical vulnerabilities. Changes to Flutter code, native platform directories, dependencies, build scripts, or workflows run a Windows Debug build with the native startup verification; documentation-only changes skip the platform job. Dart formatting is checked only for Dart files changed by the current PR, so historical formatting differences do not block new contributions. The `main` branch requires code analysis, dependency review, and the platform smoke-build gate to pass, and direct force-pushes or branch deletion are disabled.

For release-related changes, also run:

```bash
python .github/scripts/release_version.py --check
```

## Data Directory and Debug Isolation

Release builds keep using the existing directory returned by `getApplicationSupportDirectory()`. The bundle id, directory name, and upgrade read path stay unchanged:

- macOS sandbox: `~/Library/Containers/com.github.lezy233.veneranext/Data/Library/Application Support/com.github.lezy233.veneranext`
- macOS non-sandbox: `~/Library/Application Support/com.github.lezy233.veneranext`
- Windows: `%APPDATA%\com.github.lezy233\VeneraNext`
- Linux: the application directory under the system data directory; use the startup log for the actual path

debug and profile builds use the `dev/` child directory instead. They never read or write Release data and never copy or migrate existing data automatically. Startup logs the resolved paths and build mode through `Log` (`Application data`):

```text
info Application data ... mode=debug dataPath=... cachePath=...
```

The paths are visible in the in-app log page or `logs.txt` in the data directory; every path in this document follows that log.

### Cleaning Local Debug Data

Quit the app, then delete the logged `dataPath` (the `dev/` directory). Release data stays untouched, and the next debug launch starts from an empty directory:

```bash
rm -rf "<dataPath from the log>"
```

### Handling an Already Polluted Shared Directory

This version does not clean existing data automatically. If the machine has old debug data and Release must start empty, back it up and delete it once (macOS sandbox example; for non-sandbox use `~/Library/Application Support/com.github.lezy233.veneranext`):

```bash
container="$HOME/Library/Containers/com.github.lezy233.veneranext"
cp -R "$container" "$HOME/venera-pc-data-backup"
rm -rf "$container"
```

On Windows, back up and delete `%APPDATA%\com.github.lezy233\VeneraNext`.

### Pre-Release Checks

- Start a Release build for the first time in a new macOS user, or after deleting/isolating `~/Library/Containers/com.github.lezy233.veneranext`, and confirm there are no tabs, comic sources, history, or sync configuration.
- Confirm the startup log reports a data path inside that clean directory.
- The build workflow scans the macOS `.app`, Windows zip, AppImage, deb, and rpm payload with `check_release_artifacts.py` and fails on any forbidden user data file (for example `appdata.json`, `cache.db`, `logs.txt`) or directory (`sources/`, `comic_source/`, `local/`, `window_placement/`).

## Local Android Build

CI no longer builds Android. For a local build, place release signing files at:

```text
android/keystore.jks
android/key.properties
```

Example `android/key.properties`:

```properties
storePassword=your store password
keyPassword=your key password
keyAlias=your key alias
storeFile=../keystore.jks
```

Build the APK:

```bash
flutter pub get --enforce-lockfile
flutter build apk --release
```

Artifacts are normally written to `build/app/outputs/apk/release/`.

Signing files and passwords are sensitive and must not be committed.

## Desktop and iOS Builds

With the native toolchain installed on the corresponding operating system, run:

```bash
flutter pub get --enforce-lockfile
flutter build windows
flutter build linux
flutter build macos
```

Use a no-codesign build to validate iOS first:

```bash
flutter pub get --enforce-lockfile
flutter build ios --release --no-codesign
```

For Windows installer, portable package, and winget manifest maintenance, see [Windows Distribution](../distribution/windows.en.md).

## GitHub Actions and Release Versions

Repository workflows handle continuous integration, manual builds, tag releases, and distribution metadata. The release version is maintained centrally in `release.json`:

```json
{
  "version": "1.2.3",
  "build": 123
}
```

Before a release, update `release.json`, then synchronize and validate related files:

```bash
python .github/scripts/release_version.py --write
python .github/scripts/release_version.py --check --tag v1.2.3
```

`pubspec.yaml`, the release tag, and the version section in `CHANGELOG.md` must match `release.json`. CI/CD covers only the Windows, macOS, and Linux desktop platforms: the full build and Release produce and publish desktop assets only (DMG, Windows installer and portable package, DEB, RPM, Arch package, and AppImage) and no longer build or upload Android/iOS artifacts. Mobile source code and local build capability remain in the repository but are no longer built, checked, or published by CI.

The `代码分析` workflow runs version and structure checks, Python script tests, formatting checks for changed Dart files, `flutter analyze`, the full Dart test suite, and coverage reporting. `依赖安全审查` checks dependencies added or upgraded by a pull request, while `PR 平台冒烟构建` verifies Windows compilation and startup when the changed files can affect platform builds. Before starting multi-platform desktop builds, `完整构建` reuses the same quality workflow. Manual platform builds and tag releases both reuse `.github/workflows/build.yml` so their build definitions cannot drift apart.

The Fastlane Supply metadata validation and AltStore source update workflows have been disabled and are no longer triggered by pushes, PRs, or releases. The `fastlane/` directory, AltStore data, and the update script remain in the repository.

AI issue checking is disabled by default. After confirming that `API_URL` and `API_KEY` work, set the repository variable `ENABLE_AI_ISSUE_CHECK` to `true`; `ISSUE_CHECK_MODEL` can override the default model. The workflow posts summaries and close recommendations only and never closes an issue automatically.

Never put Secrets, signing files, or real passwords in code, logs, or documentation examples.

## Troubleshooting

### The Build Succeeds but the App Has No Network Access

First confirm that `flutter_rust_bridge` is still `2.11.1` and that dependencies were resolved from the current repository `pubspec.lock`. Do not blindly upgrade dependencies to address initialization failures.

### `flutter_rust_bridge has not been initialized`

This usually means dependency versions have drifted. Restore the repository `pubspec.lock`, confirm the required Flutter version, and run:

```bash
flutter pub get --enforce-lockfile
```

### `Unable to satisfy pubspec.yaml using pubspec.lock`

The Flutter/Dart version or package-source environment usually does not match. Check the Flutter version required by this guide and the output of `flutter doctor -v`; do not immediately delete the lock file.

### macOS build fails with `NativeAssetsManifest.json references pdfium`

The error looks like:

```text
Exception: The native assets specification at .../VeneraNext.app/Contents/Frameworks/App.framework/Resources/flutter_assets/NativeAssetsManifest.json references pdfium, which was not found in .../build/native_assets/macos/.
```

This is a stale native-assets build cache from `pdfrx` / `pdfium_dart`: the Xcode embed phase expects `build/native_assets/macos/pdfium.framework`, but the cached build never regenerated it. Clear the build cache and resolve dependencies again:

```bash
flutter clean
flutter pub get --enforce-lockfile
flutter run -d macos
```

PDFium native assets are produced by a build hook. Do not delete or replace files under `build/native_assets/` by hand. If the failure persists after cleaning, run `flutter run -d macos -v` to inspect the full Xcode embed phase output.

### Slow Gradle Downloads

You may temporarily use a local Gradle wrapper mirror or configure a network proxy. Environment-specific URLs must not be committed. Before submitting changes, verify that `gradle-wrapper.properties` does not contain local mirror edits.
