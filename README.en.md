<div align="center">
  <a href="README.md">简体中文</a> | <strong>English</strong>

  <br>
  <img src="assets/readme_logo.png" alt="Venera-PC" width="200" />

  # Venera-PC

  ![Flutter](https://img.shields.io/badge/Flutter-3.47.7-02569B?logo=flutter&logoColor=white&style=flat-square)
  [![Release](https://img.shields.io/github/v/release/Lezy233/Venera-PC?label=Release&color=10B981&style=flat-square)](https://github.com/Lezy233/Venera-PC/releases/latest)
  ![License](https://img.shields.io/badge/License-GPL--3.0-10B981?style=flat-square)
  <br>
  [![Downloads](https://img.shields.io/github/downloads/Lezy233/Venera-PC/total?style=flat-square&color=2ea44f&logo=github)](https://tooomm.github.io/github-release-stats/?user=Lezy233&repo=Venera-PC)
  [![Afdian](https://img.shields.io/badge/Afdian-Sponsor-ff69b4?style=flat-square)](https://ifdian.net/a/cyril)

</div>

<!-- featured-sponsors:start -->
<!-- featured-sponsors:end -->

---

## Introduction

[Venera-PC](https://github.com/Lezy233/Venera-PC) is a desktop comic reader for **Windows, Linux, and macOS**, built around a desktop workspace: a bookshelf sidebar that collapses, content opened side by side in multiple tabs, tabs reordered by dragging, and a hover preview when the sidebar is collapsed. The reader supports scroll across chapters, vertical wide-spread splitting, night dimming, and E-Ink refresh, and keeps frequent adjustments in a quick panel and reusable reading presets.

Discovery, Read Later, favorites and update tracking connect to local comic import, offline downloads, reading statistics, WebDAV app-data sync and an online library, customizable keyboard shortcuts, context-aware command-center search, and two-finger trackpad back/forward swipes.

Reading is powered by an open JavaScript extension interface that provides search, aggregate search, exploration pages, categories, rankings, and tag translation per source. Local reading, favorites, downloads, and source-dependent login, comments, and ratings remain available.

**Quick links:** [Install](#download-and-installation) · [Usage](#usage-guide) · [Write a source](doc/api/comic_source.en.md) · [JavaScript API](doc/api/js.en.md) · [Changelog](CHANGELOG.md)

> [!IMPORTANT]
> This repository only maintains the reader and the extension runtime. It does not provide, bundle, host, or recommend comic sources. Network sources must be configured legally by the user; content and source availability are determined by the corresponding extensions and sites.

---

## Highlights

### Desktop workspace

| Capability | Everyday experience |
|---|---|
| **Bookshelf workspace** | The bookshelf sidebar collapses and window controls merge into the workspace top bar. Narrow windows overlay the sidebar instead of resizing content, and restore the expanded preference and browsing state when the window widens again. |
| **Multi-stack tabs** | Bookshelf, search, details, and reader open in tabs, with background opening, back/forward, closing, and workspace snapshot restore. Each tab keeps its own state. |
| **Tab drag and reorder** | Drag a tab to reorder it without moving the window; the context menu offers Move left / Move right, disabled at the ends. Double-clicking blank space opens a new tab; double-clicking a tab only activates it. |
| **Sidebar hover preview** | With the sidebar collapsed, hovering the toggle temporarily reveals a preview with enter/leave delays and a grace period so it does not flicker. Escape closes it and restores focus without changing the collapsed preference. |
| **Trackpad gestures** | On macOS precision trackpads, horizontal two-finger swipes go back/forward across the whole content area, with a Firefox-style direction indicator; mostly vertical scrolls do not trigger it. |
| **Shortcuts and command center** | All keyboard bindings live in one registry and can be customized, cleared, or reset in settings; conflicting bindings are rejected, global keys do not fire while typing, and macOS menus match the settings page. The top-bar search field behaves consistently for global search, favorites filtering, and chapter filtering. |

### Reading experience

| Capability | Everyday experience |
|---|---|
| **Cross-chapter scroll** | The default reading mode. Near the end of a chapter the next one preloads so reading can continue downward while also scrolling back into the previous chapter; chapter separators and history follow the actual position. |
| **Split wide spreads** | In vertical and scroll modes, wide spreads are stacked in order with an option to swap the two halves; page count and progress semantics stay unchanged. |
| **Reader header and immersive reading** | Normal reading keeps the workspace tab row and adds a reader tool row; immersive reading hides the tabs. Tapping anywhere toggles the tools, a single 8px progress line stays at the bottom, and the chapter overlay exits level by level with Escape. |
| **Quick settings and reading presets** | The quick panel handles high-frequency adjustments in seconds while other settings jump to the full page. Nineteen mode, layout, and gesture settings can be saved as named presets with create, rename, update, delete, and failure recovery, bound across comic, device, and global scopes. |
| **Night dimming** | An independent in-reader toggle with 20%–100% brightness, available from both reading settings and the bottom quick panel, working alongside light and dark app themes. |
| **E-Ink refresh** | In gallery mode, the screen flashes after a configurable number of page turns for a configurable duration in black, white, or white-then-black styles to reduce ghosting. |
| **Author parsing blocklist** | Built-in entries are read-only, while user entries can be added, removed, and restored to defaults. Matching is normalized whole-word; when parsing an author from a title, a matched leading bracket group (such as `[遊戲CG]`) is skipped. |

### Discovery, organization, and local content

| Capability | Everyday experience |
|---|---|
| **Consistent search and details** | Search results default to a cover grid with a gallery/list switch and keep original aspect ratios; card taps follow one shared "open details / read directly" setting. |
| **Search profiles and shortcuts** | Save reusable multi-source search combinations, or save authors, tags, and source names as search shortcuts for reuse on the search page. |
| **Read Later and update tracking** | Manage "plan to read" and "following" lists separately; the home page shows the queue, update covers, and update hints. Tracking relies on valid update dates provided by the source. |
| **Favorites and filtering** | Local, series, and network sidebar sections collapse independently and remember their state; the favorites grid supports auto or 2–6 columns; image favorites can be browsed per comic. |
| **History and reading time** | History records reading position and foreground reading time, with totals, comic counts, and rankings on the history page and settings entry; detailed chapter/page progress display is optional. |
| **Local comic library** | Import image folders, CBZ/ZIP/7Z/CB7, PDF, and image-based EPUB, with chapter lists, natural ordering, batch PDF import, and CBZ export/restore. |
| **WebDAV library and archives** | Read NAS/WebDAV image folders online with directory cache, incremental sync, and metadata; local comics can be backed up as CBZ and restored. |
| **Data and desktop experience** | Atomic config writes with backup restore, sync status and error reporting, history cleanup, a headless command mode, plus a Windows installer, portable zip, and winget updates. |

### Core capabilities

- **Open extension interface**: JavaScript comic services with per-source search, aggregated search, exploration pages, categories, rankings, and tag translation.
- **Multiple reading modes**: gallery paging, in-chapter continuous scroll, zoom, and multi-image layouts, with keyboard, mouse, and touch controls; automatic reader mode selection is supported.
- **Favorites and offline reading**: local and network favorites, history, image favorites, and a download queue; downloaded chapters read offline.
- **Source-dependent interaction**: login, cookies, comments and replies, chapter comments, likes, and ratings depend on what each extension supports.
- **Cross-device use**: WebDAV app-data sync and import/export, plus a scriptable [headless command mode](doc/user/headless.en.md).

---

## Download and installation

### Windows

winget is recommended because the same package ID can be used for future upgrades:

```powershell
winget install --id CyrilPeng.VeneraNext --exact
winget upgrade --id CyrilPeng.VeneraNext --exact
```

You can also download `VeneraPC-xxx-windows-installer.exe` or the portable `VeneraPC-xxx-windows.zip` from the [latest stable release](https://github.com/Lezy233/Venera-PC/releases/latest). Portable builds are not managed by winget and must be updated manually. New winget versions may appear later than GitHub Releases because Microsoft reviews manifest updates; run `winget source update` before checking again.

See [Windows Distribution](doc/distribution/windows.en.md) for installer, portable build, and winget maintenance details.

### Linux

Download the package matching your distribution and architecture from the [latest stable release](https://github.com/Lezy233/Venera-PC/releases/latest):

| Distribution / format | Install or run |
|---|---|
| Debian / Ubuntu (DEB) | `sudo apt install ./venera-next_xxx_amd64.deb` (use `arm64` on ARM64) |
| Fedora and other distributions providing the required dependencies (RPM) | `sudo dnf install ./venera-next-xxx.x86_64.rpm` (use `aarch64` on ARM64) |
| Arch Linux (x86_64) | `sudo pacman -U ./venera-next-xxx-x86_64.pkg.tar.zst` |
| AppImage (x86_64 / ARM64) | Run `chmod +x VeneraPC-xxx-x86_64.AppImage`, then `./VeneraPC-xxx-x86_64.AppImage` (use the `aarch64` file on ARM64) |

Replace `xxx` with the actual version in the downloaded filename. Stable releases include RPM and AppImage packages for both x86_64 and ARM64. Use `uname -m` to check your architecture. Once installed, the app can be launched with either `venera-pc` or the compatible `venera-next` command.

Linux packages are built on Ubuntu 22.04 with a glibc 2.35 baseline. The current stable AppImage includes GTK 3 and WebKitGTK 4.1, so no separate GTK/WebKit installation is needed. It still requires host glibc 2.35 or newer and compatible OpenGL/EGL graphics drivers. See [Linux Installation and Distribution](doc/distribution/linux.en.md) for dependencies, FUSE troubleshooting, and distribution compatibility.

### macOS

Download `VeneraPC-xxx.dmg` from the [latest stable release](https://github.com/Lezy233/Venera-PC/releases/latest), open it, and drag `Venera-PC` into Applications.

---

## Quick start

1. Install the build for your platform from the [latest stable release](https://github.com/Lezy233/Venera-PC/releases/latest).
2. Pick a content source: open images, archives, or image documents via Local → Import; add a compatible extension for network reading; configure NAS folders under Settings → App → WebDAV Comic Library.
3. Choose a reading mode under Settings → Reader. Use the default scroll mode for long series, gallery for traditional page turning, and continuous mode for scrolling within the current chapter.
4. Adjust split spreads, night dimming, or E-Ink refresh for your device; enable per-device or per-comic settings when needed, or save a set of adjustments as a reading preset.
5. Tap Read/Continue or a specific chapter on the details page; add series to Read Later or a following favorites folder if you are not reading them yet.
6. Download chapters for offline reading; configure data sync, comic archives, or the online library for multi-device use.
7. On desktop, collapse the sidebar for hover previews, work across several tabs, drag tabs to reorder, and review or customize shortcuts in settings.

## Usage guide

### Workspace, tabs, and sidebar

- **Bookshelf workspace**: the sidebar collapses and merges window controls into the top bar. When the window narrows, the sidebar overlays content; widening it restores the previous expanded state and open pages without rebuilding content.
- **Tabs**: content opens in tabs with background opening, back/forward, closing, and workspace snapshot restore after restart; each tab keeps its own state.
- **Drag and context menu**: drag a tab to reorder; the context menu offers Move left / Move right, disabled at the ends. Double-click empty space to open a new tab and double-click a tab only to activate it.
- **Hover preview**: with the sidebar collapsed, hover the toggle to reveal a temporary preview with enter/leave delays and a grace period at the toggle. Escape closes it and returns focus to the previous control without changing the collapsed preference.
- **Mutually exclusive forms**: narrow-window overlay, pinned expansion, and hover preview do not interfere; immersive reading hides the tab row.

### Shortcuts, command center, and trackpad gestures

- **Shortcuts**: all bindings come from one registry and can be customized, cleared, or reset in settings; conflicting bindings are rejected. Global shortcuts do not fire while a text field has focus, and macOS app menus match the settings page.
- **Command center**: the top-bar search field works by context—global search, favorites filtering, and chapter filtering share the same type-to-filter feedback instead of behaving differently per page.
- **Trackpad gestures**: horizontal two-finger swipes on a macOS precision trackpad go back/forward anywhere in the content area. The threshold is 80 logical pixels; mostly vertical or clearly scaling gestures are ignored. Swipe right for back (indicator on the left) and left for forward (indicator on the right); releasing below the threshold returns to rest.

### Reading modes and progress

| Mode | Direction | Use case |
|---|---|---|
| Scroll | Top to bottom | Cross-chapter reading; adjacent chapters load near boundaries |
| Gallery | Left-to-right, right-to-left, top-to-bottom | Page by page, with multi-image layouts |
| Continuous | Left-to-right, right-to-left, top-to-bottom | Scroll within the current chapter while keeping chapter boundaries |

- **Preload**: scroll mode reuses the preload image count setting. Larger values may load later content earlier and use more network and memory.
- **Split spreads**: vertical continuous and scroll modes only; enable Swap split order when the order is wrong. Page counts still follow the original images.
- **Continue reading**: saves chapter, page, and chapter group; scroll mode records the chapter actually being read. Ascending/descending order on the details page only changes the chapter list display.
- **Setting scope**: reading settings fall back from comic-specific to device-specific to global; specific scopes must be enabled first.

### Quick settings, reading presets, and author blocklist

- **Quick settings**: open the quick panel while reading to adjust frequent settings; other settings jump to the full page. A selected reading preset persists across closing the panel, switching chapters, and re-entering the reader.
- **Reading presets**: nineteen mode, layout, and gesture settings can be saved as named shared presets, created from a snapshot of current settings, renamed, updated, or deleted, and bound for continuous editing across comic, device, and global scopes while preserving the original value on failure.
- **Author parsing blocklist**: skips fixed bracket groups when parsing an author from a title. Built-in entries are read-only; user entries can be added, removed, and restored to defaults. Matching is normalized whole-word, and an empty blocklist falls back to the existing rules.

### Nighttime and E-Ink reading

Choose light, dark, or system theme under Settings → Appearance; **night dimming** in the reader darkens the comic image further. When enabled, brightness is adjustable from 20%–100% in reading settings or the bottom quick panel; it affects in-app rendering and does not change system brightness.

E-Ink devices can use **gallery mode** with **E-Ink refresh** enabled: flash every 1–10 page turns for 100–1500 milliseconds in black, white, or white-then-black styles. This is an in-reader screen flash whose effect also depends on the device's own refresh strategy. Continuous and scroll modes do not trigger it.

### Comic details, Read Later, and update tracking

- **Details**: frequent actions and the download/read main buttons are placed on separate rows, with continue reading, chapter progress, and update hints grouped together; ascending/descending preference is remembered.
- **Read Later**: add or remove from the details page or local comic menu, and open the full list from the home page. Opening a comic does not remove it automatically; the list reuses an independent local favorites folder that can be renamed, deleted, and synced with app data.
- **Update tracking**: checks a chosen local favorites folder and shows covers and update counts on the home page. The default quick favorite can point to following; valid existing preferences and explicit opt-out are preserved. Long-pressing the favorite button on details adds quickly.
- **Update basis**: tracking depends on valid update dates provided by the source's details; new chapters alone do not guarantee detection. Update hints can be disabled in settings.
- **Authors and tags**: searchable authors and tags can be saved as search shortcuts and reused on the search page; this saves a query, not automatic following of everything by that author.

### Favorites, images, and reading statistics

Local favorites are managed by the app; network favorites come from source accounts and extensions. Local, series, and network sidebar sections collapse independently and remember state. The favorites cover grid supports auto or 2–6 columns and manual author ordering; image favorites can be browsed per comic.

The history page records reading position and foreground reading time, with cumulative time, read comic count, and rankings; reading statistics are also available from settings. History can be cleared by retention days. Active reading periods are finalized when leaving the reader or going to background. Enable detailed reading progress under Settings → Discovery to show current/total chapters and current chapter page/total pages.

### Local comics and offline downloads

| Content | Import and reading |
|---|---|
| Image folder | Single, batch, and chapter subfolders; optional cover; files sorted naturally |
| CBZ / ZIP / 7Z / CB7 | Extracted and imported into the local library; top-level folders and chapter subfolders supported |
| PDF | Multi-select import one by one with progress and cancel; pages converted to local JPEG, first page as cover |
| Image-based EPUB | Raster images extracted in spine order, preserving title, author, cover, and valid chapter navigation when possible |
| Network downloads | Downloaded chapters enter the local library for offline reading and later export or archive |

You can export CBZ, scan for downloaded content to restore, delete chapters, or migrate storage. PDF/EPUB imports use extra space; text EPUBs, directly drawn SVG pages, encrypted PDFs, and MOBI/AZW/AZW3 are not supported.

For folder examples, archive compatibility rules, and metadata templates see [Local comics, CBZ, and WebDAV library](doc/user/import_comic.en.md).

### Network comic extensions

Network content is provided by JavaScript extensions added by the user; search, exploration, categories, accounts, favorites, and comments vary by extension.

Add a compatible script URL or file on the comic source management page. To write your own extension, see [Developing comic sources](#developing-comic-sources) below.

### WebDAV data sync, archives, and online library

The three capabilities are configured separately:

| Capability | Entry under Settings → App | Purpose |
|---|---|---|
| App data sync | Data Sync | Syncs settings, favorites, history, cookies, and source files; excludes local comic images |
| Comic archive backup | Comic Archive Backup | Exports local comics as CBZ uploads or downloads archives back into the local library |
| Online comic library | WebDAV Comic Library | Reads remote image folders on demand with directory and image caching |

The online library supports plain image folders, chapter folders, and extracted folders of CBZ archives exported by Venera-PC. A valid `metadata.json` can provide title, author, tags, and chapter page ranges and mark comic roots in layered folders; invalid metadata falls back to plain folder detection.

The bookshelf shows cached content first, checks remote changes incrementally in the background, and supports manual sync and an automatic update interval. Remote CBZ/ZIP/7Z/CB7 archives cannot be previewed directly; extract them on the server or restore them through an archive for local reading. See [directory and metadata rules](doc/user/import_comic.en.md#webdav-comic-library).

## Developing comic sources

**Start here when writing a third-party extension:**

| Document | Contents |
|---|---|
| [Comic Source Guide](doc/api/comic_source.en.md) | Minimal example, search/details/chapter contracts, image requests, and optional capabilities |
| [Minimal source template](doc/examples/minimal_source.js) | Copyable JS file demonstrating the full loading flow with a fictional API |
| [JavaScript API](doc/api/js.en.md) | Network, HTML parsing, source storage, UI, image processing, and runtime limits |
| [Local Source Debugging](doc/development/source_debugging.en.md) | Import, edit, JS Evaluator, and logs |

Chinese editions: [漫画源编写指南](doc/api/comic_source.zh.md) · [JavaScript API](doc/api/js.zh.md) · [本地调试](doc/development/source_debugging.zh.md).

Venera-PC maintains Venera-compatible extension interfaces. Waterfall, split spreads, and night dimming are reader responsibilities. Extensions supply stable comic/chapter IDs, correctly ordered chapters and images, and valid update dates; they do not need separate rules for every reader mode.

## FAQ

### Does Venera-PC include comic sources?

No source or recommended catalog is bundled. Import local comics or configure a legal compatible extension or WebDAV library.

### Why are searches, images, or update indicators missing?

Check the extension, login/cookies, service availability, and network. Update tracking additionally requires a valid update date. Contact the relevant maintainer for site/content issues. Reader or extension-runtime problems reproducible independently of a particular site can be reported under the [contribution guidelines](CONTRIBUTING.en.md).

### How do I update on Windows?

Run `winget upgrade --id CyrilPeng.VeneraNext --exact`. Public-source availability may lag behind GitHub Release; try `winget source update` first. Portable installations require downloading and applying an update manually.

## Developer resources

- [Build and Development](doc/development/build.en.md): Flutter/Rust, locked dependencies, tests, and releases.
- [Contributing](CONTRIBUTING.en.md) · [Dependency Governance](doc/development/dependencies.en.md).
- [Windows Distribution](doc/distribution/windows.en.md) · [Linux Installation and Distribution](doc/distribution/linux.en.md) · [Headless Mode](doc/user/headless.en.md).
- [Security Policy](SECURITY.md) · [Code of Conduct](CODE_OF_CONDUCT.md) · [Documentation Index](doc/README.en.md).

---

## Statement

This repository maintains the Venera-PC comic reader itself. It **does not provide, bundle, host, or recommend any comic source and does not handle source-site content**.

Network reading uses extensions compatible with the JavaScript API. Users are responsible for configuring legal extensions. Search results, chapter loading, image availability, and content copyright depend on the corresponding source site and extension implementation.

**Do not submit issues about comic sources, source-site content, specific title availability, or copyright. Such reports will be closed.**

---

## Sponsors

Venera-PC is maintained as a personal-interest project and is not operated for profit. If it helps with your daily reading, you can support ongoing maintenance through [Afdian](https://ifdian.net/a/cyril).

Sponsorship status is synchronized periodically through the Afdian API. To request public acknowledgement, put `公开昵称：Your name` in the order remark. Orders without an explicit public name are not displayed.

See [SPONSORS.md](SPONSORS.md) for the sponsor list and display policy.

---

## Acknowledgements

Thanks to [Venera](https://github.com/venera-app/venera) for the reader and extension foundation, and [EhTagTranslation](https://github.com/EhTagTranslation/Database) for Chinese tag translations. Thanks also to all contributors and sponsors.

## License

This project is licensed under GPL-3.0.

---

## Community Links

- [LINUX DO](https://linux.do/)
