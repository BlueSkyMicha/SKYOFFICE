# SKYOFFICE

> Language / 语言: **English** | [简体中文](README.md)

SKYOFFICE is a desktop office suite for Windows 10/11 x64, modified from **ONLYOFFICE Desktop Editors 10.0.0**. It retains all four local editor cores — Document, Spreadsheet, Presentation, and PDF. It is neither a from-scratch office suite nor a simple logo swap: this fork focuses on a WPS-inspired shell that feels familiar to Chinese-speaking users, a genuinely usable multi-window tab workflow, eye-comfort reading, and bundled local document utilities.

> **Unofficial statement**: SKYOFFICE is a third-party modification of ONLYOFFICE Desktop Editors, not an official product of Ascensio System SIA, and has no affiliation, sponsorship, authorization, or endorsement relationship with ONLYOFFICE official or Kingsoft Office (WPS). "ONLYOFFICE" and "WPS" are trademarks of their respective rights holders; this project mentions them only when explaining provenance and compatibility. This modified version is released under GNU AGPL v3; see [License and Compliance](#license-and-compliance).

![Version](https://img.shields.io/badge/version-1.0.3-blue) ![License](https://img.shields.io/badge/license-AGPL--3.0--only-green) ![Platform](https://img.shields.io/badge/platform-Windows%2010%2F11%20x64-lightgrey)

## Start Here: How SKYOFFICE Differs from Official ONLYOFFICE

This comparison uses **official ONLYOFFICE Desktop Editors 10.0.0 for Windows x64**, the baseline this fork modifies. It lists the experiences this fork adds or deliberately changes; it is not a general review of other official releases.

| Improvement you will notice | Official 10.0.0 baseline | SKYOFFICE |
| --- | --- | --- |
| **Multi-window workflow (the core shell change in this project)** | The desktop shell is built around a single main window; tearing off a tab produces a separate single-document `CEditorWindow` without the full main-window tab-bar experience | Every top-level window with a tab bar is a real `CMainWindow`: a document tab can be torn out into a full new main window, and a whole window can be dragged back onto another window's tab bar to merge. Unsaved editing state stays in the same document view — nothing is recreated or reopened. See [The multi-window lifecycle](#the-multi-window-lifecycle-key-feature) for the full walkthrough |
| **Closer to WPS in look and top-bar layout** | Native ONLYOFFICE appearance and layout | A WPS-inspired dark/light shell, Chinese Ribbon, and Microsoft YaHei; a taller, brighter native tab bar with "WPS single row / default two rows" and "tabs left / centered"; `tabbar.conf` adjusts height, width, font size, and text color |
| **Eye-comfort reading (Document Editor only)** | No equivalent green-paper mode | One-click eye-comfort green for document pages with a soft glow, vignette, and fine border; body text color is unchanged; printing or exporting to PDF temporarily switches to white paper and restores the green view afterward |
| **Chinese-friendly start page** | Official start/portal interface | A built-in start page for creating DOCX/XLSX/PPTX/PDF files, opening local files, and recent documents; the interface and custom tools are available in Chinese and English |
| **Local document tools, ready out of the box** | Depends on official built-in features | A new top-bar "Other tools / 其余功能" menu: export as images/PDF, convert to TXT, image-to-text OCR, text capture from screenshots, scan-style PDF, image-to-PDF, PDF merge/split, and more. Some tools need local WPS Office, Windows OCR, or `Windows.Data.Pdf` |
| **Setup friction for AI tools** | Official AI add-ons follow upstream installation/distribution | Bundles official AI Tools 3.3.1, AI Agent, and bridge components, so the plug-ins do not have to be downloaded on first use. **No API key is included**; you still configure your own model service and key |

Version 1.0.2 is a **security rebuild**: it removes local machine paths/account remnants from earlier documentation, build records, and validation reports, replaces the public Git history, and bundles the app-local Visual C++ runtime so no separate VC++ installation is needed. **1.0.3** ships the main-branch hardening of the "Other tools" local service (a per-deployment random token, `X-OO-Tools` validation, and strict `Host` validation) together with the optional crash-dump diagnostic script; the release archives themselves contain no token. The upstream auto-update service is disabled, so get fork updates from this repository's Releases and follow upstream security advisories yourself. For the full list, see [Complete list of improvements over official 10.0.0](#complete-list-of-improvements-over-official-1000) below.

> **In development (1.1.0 / CEF 138)**: `patches/` in this repository already carries the next version's development changes and development-machine validation notes (CEF 138 kernel upgrade, print menu, status-bar page number, per-format window/Explorer icons). The public Release and installers are still **1.0.3**; 1.1.0 artifacts will follow full regression, release-script adaptation, and packaging. See "1.1.0 — Unreleased" at the top of [CHANGELOG.en.md](CHANGELOG.en.md).

## The Multi-Window Lifecycle (Key Feature)

This release turns the old "one main window owns every document" shell into real multi-window editing. **Tearing off a tab does not start another editor, and merging a window back does not copy or reopen a document.** The object being moved from window to window is the same already-loaded document tab panel, `CTabPanel`, containing the same CEF document view. The walkthrough below follows its complete lifecycle from creation through tear-off, merge, repeated moves, and closing.

### 1. Who owns what

| Object | What it is | Lifecycle |
| --- | --- | --- |
| `CMainWindow` | A real top-level main window with its own title bar, tab bar, tab stack, window state, and UI theme | The first one is created at startup; a new one is created on tear-off; it is unregistered and destroyed when closed |
| `CAscTabWidget` / `CTabBar` | That window's tab stack and draggable tab strip | One per window; never shared across windows |
| `CTabPanel` | The Qt container for one opened document; it wraps that document's CEF editor UI | **This is what actually moves.** Changing windows only changes which main window owns it; it is not rebuilt or reloaded |
| CEF document view | The live editor for the document, including front-end state, unsaved content, and undo history | It travels with `CTabPanel`, so editing state remains in the same view after tear-off or merge |
| Start page | Entry points for New, Open, and Recent documents | Created with every main window, including torn-out ones; it simply is not what you keep looking at once a document is open |

In one sentence: **a document lives in its `CTabPanel`; a main window is just the container it is docked in. Dragging changes which window's tab stack holds it — not the document itself.**

### 2. Startup: the first main window

At launch, SKYOFFICE creates a first `CMainWindow` with a start page and an empty tab stack. Opening a document adds a tab backed by its own `CTabPanel`/CEF view to that window's tab stack. Dragging a tab within the same window only changes tab order; it does not create a window.

### 3. Tear-off: a tab becomes a new main window

1. In a window with **at least two tabs**, press a document tab and drag it outward.
2. The shell creates a complete new `CMainWindow`, offset `(50, 50)` down and right from the source window. It has its own full tab bar and start-page base; its theme is first inherited from the **source window**, rather than randomly picking another window's theme.
3. The dragged `CTabPanel`, with its document view inside, moves from the source window's tab stack to the new window's tab stack. The tab keeps following the pointer so you can finish dragging it where you want.
4. The original window keeps its remaining tabs and keeps working. If the source window had only one tab, it **does not** split into an empty window or duplicate the document; it stays a single window.
5. The document is not closed, saved as a new copy, or re-read from disk: typed-but-unsaved content, scroll position, and editing state stay in the same document view.

```text
Before tear-off: Window A [Doc 1][Doc 2][Doc 3]
After tear-off:  Window A [Doc 1][Doc 3]        Window B [Doc 2]   <- full tab bar, can open/receive more tabs
                                                start-page base remains, theme inherited from Window A
```

### 4. Drag back to merge: bring the whole window onto another tab bar

Merging is not "drag one tab onto a tab in another window." It works by **moving the entire source main window** close to the target window:

1. Drag the source window by its title bar or frame and move the pointer onto the target window's tab bar.
2. The shell confirms the merge when the pointer rests over that tab bar for about `200 ms` without moving, or earlier if you release the left mouse button.
3. **Insertion point:** over the left half of a target tab inserts before it; over the right half inserts after it. Over a gap or blank area of the tab bar, the current fallback is to append at the end. There is no dedicated drop-position indicator yet.
4. All tabs of the source window are inserted as a group at that position, preserving their original order. For example, dropping `[Doc 2][Doc 4]` over the right half of "Doc 1" in `[Doc 1][Doc 3]` gives `[Doc 1][Doc 2][Doc 4][Doc 3]`.
5. Merged documents keep the same CEF views — they are not reopened — and then follow the **target window's** theme. The target window is raised and focused.
6. If every document left the source window, only an empty shell remains. It closes automatically on the next event-loop turn and is unregistered; this does not close the documents now living in the target window. If documents remain in the source, it is shown again and continues working.

```text
Before merge                                      After releasing the button, or hovering for about 200 ms
Window B [Doc 2][Doc 4]  ──move whole window──▶   Window A [Doc 1][Doc 2][Doc 4][Doc 3]
Window A [Doc 1][Doc 3]  ◀──target tab bar        Window B: empty shell closes automatically; app stays running
(the pointer is over the right half of "Doc 1" in Window A)
```

### 5. Moving back and forth, and who owns which state

- The same document can be torn out and merged back repeatedly across any number of main windows. It is always the original `CTabPanel` and original CEF view, so changing windows does not reload the document.
- **Unsaved content and editing state belong to the document view** and follow the tab. **Window size, position, and UI theme belong to the window.** After a merge, theme follows the target window; the global theme singleton can still make a newly created document inside a window inherit the wrong theme, which is a separate known issue.
- Moving between windows is purely the local C++/Qt shell moving Qt containers. It needs no network and writes no document content anywhere else.

### 6. Closing a tab, closing a main window, and quitting are three different things

| What you do | What happens | What does not happen |
| --- | --- | --- |
| Click a tab's close button | Only that document's own save/confirmation flow runs; when closing is allowed, only that tab and panel are removed from its window | Other tabs in the same window and other main windows are unaffected |
| Close the **last ordinary tab** | The document closes through its normal flow. This is not a whole-window close, so the main window and app do not quit just for that reason | The process does not exit and other windows are not touched |
| Click a main window's × / Alt+F4 | That window's tabs go through save/confirm one by one. If all are allowed, only **that window's** tabs/panels are removed and the window is unregistered. Choosing Cancel partway stops this close: documents not yet processed remain, and ones already closed are not restored | **Unclosed documents are not automatically handed off to another main window.** Other main windows keep running normally |
| Close the last remaining main window | Only when the registry has no other main windows and no legacy editor windows does the application exit | Closing one of several windows does not exit the whole application |

In short: **tear-off and merge only move documents between windows and preserve their editing state; closing a main window closes every document in that window through its confirmation flow.** They are different paths. A multi-tab window may first ask whether you really want to close it, or ask about each unsaved document. As with any editor, save important work regularly.

### 7. Current verification status and limits

- Tear-off, drag-back merge, and per-window closing are implemented and shipped. The historical out-of-order-tab/black-window bugs during dragging have been fixed and deployed, but **real-mouse tear-off/merge regression is still subject to retesting on your machine**; automated install smoke tests are not a substitute for manual drag acceptance.
- Known limits: a single-tab window cannot be split into two; dropping on a gap in the tab bar falls back to the end, without a drop indicator; if a move is interrupted by an error, not all tabs are guaranteed to roll back as one unit.
- Earlier logs recorded stackless crashes during exit; no single root cause has been established, so we cannot promise they will never recur in every environment. If you see misplaced tabs, a black window, or abnormal closing, keep `oo-log.txt` from the install directory (`[TAB]`, `[MW]`, `[DROP]`, `[DM]`, `[CLOSE]`, and `[CRASH]` are the relevant markers) and describe the steps. **Maintainers changing this area should first read "Maintaining the Multi-Window Architecture: High-Risk Areas and Troubleshooting Checklist" in [`DEVELOPMENT.en.md`](DEVELOPMENT.en.md).**

## For Regular Users: Download and Installation

The release directory provides the following files for the same version; regular users only need the installer with **Setup** in its name:

| File | Intended for | Description |
| --- | --- | --- |
| `SKYOFFICE-Setup-1.0.3.exe` | **Regular users (recommended)** | Chinese installation wizard; after installation, launch directly from the desktop or Start menu |
| `SKYOFFICE-Setup-1.0.3.exe.sha256` | Optional verification | SHA-256 checksum of the installer |
| `SKYOFFICE-1.0.3-win64.zip` | Advanced users / portable backup | Installation-free archive; after extracting, run `SKYOFFICE.bat`; not a single-file program |
| `SKYOFFICE-1.0.3-source.zip` | Developers / compliance retention | Mirror of modified files, self-written scripts, and packaging and installation scripts; not a complete compilable source tree |
| `SHA256SUMS.txt` | Optional verification | SHA-256 summary of the three release files above |

### Installation Steps

1. Download `SKYOFFICE-Setup-1.0.3.exe`. It is recommended to verify the checksum as well: in PowerShell run `Get-FileHash .\SKYOFFICE-Setup-1.0.3.exe -Algorithm SHA256`; the result should match the value for this file in the `.exe.sha256` or `SHA256SUMS.txt` in the same directory.
2. Double-click the installer and follow the Chinese wizard to complete the installation. The installer is currently **not code-signed**; if Windows shows an "Unknown publisher" warning, first confirm that the file comes from a trusted source, then choose to continue.
3. The installation is **per-current-user and does not require administrator privileges**. By default it installs to `%LOCALAPPDATA%\Programs\SKYOFFICE`; the installation wizard displays the AGPLv3 license, the Start menu folder defaults to "SKYOFFICE" (changeable), and the desktop shortcut is checked for creation by default in the wizard. Microsoft's official Visual C++ 2015–2022 x64 runtime (`14.44.35211.0`, 12 DLLs) is bundled in the application directory and loaded app-locally, so **no separate VC++ runtime installation is needed**; nothing is written to system directories or the registry.
4. After installation, you can choose to launch immediately, or double-click **SKYOFFICE** on the desktop or in the Start menu. The shortcut already sets the working directory to the installation directory, so the bundled Python and local tools need no separate installation or configuration.
5. Before installation finishes, the installer uses the bundled Python to generate a random local-tools token for this installation (`extra-tools\api-token.txt` and `editors\web-apps\apps\api\documents\oo_extra_token.js`); no network access or manual configuration is needed, and the release archives themselves contain no token.
6. To upgrade, simply download the new installer and run it (the program is updated in the same installation location and user data is preserved; an existing valid token is kept). See below for uninstallation.

> Why can't a single exe run on its own? The core editor of SKYOFFICE is `DesktopEditors.exe`, which also depends on the Qt/CEF runtime, Microsoft's VC++ runtime, editor front-end, plugins, and bundled Python in the same directory. `SKYOFFICE-Setup-1.0.3.exe` is an installation wrapper: after double-clicking to install, you can launch from the shortcut; the offline, installation-free backup is the fully extracted zip.

### Uninstallation

- Open "Settings → Apps → Installed apps", find **SKYOFFICE** and select Uninstall; or run the uninstaller from **SKYOFFICE → Uninstall SKYOFFICE** in the Start menu.
- Uninstallation removes the program files, uninstaller, shortcuts, and logs/cache generated at runtime from the installation directory, and removes the current user's uninstall registration.
- **Uninstallation does not delete user data**: settings, recent documents, and recovery files are located in `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors` (see below). To remove them completely, manually delete that directory after confirming you have backed up and closed the program.

## Portable Version (Optional, for Advanced Users)

If you do not want to install, you can use `SKYOFFICE-1.0.3-win64.zip`:

1. **Fully extract** the archive to any writable folder (do not run it directly from the archive preview window).
2. Double-click **`SKYOFFICE.bat`** at the root of the extracted folder to launch, or run `SKYOFFICE.bat "D:\文档\报告.docx"` to open a file directly. The first launch through `SKYOFFICE.bat` also provisions the per-deployment random local-tools token. You can also run `DesktopEditors.exe` in the root directory directly, but you must ensure the working directory is the extraction folder, otherwise the built-in tools may not find the bundled Python (running the exe directly does not provision the token, so "Other tools" will report a missing token; launch once through `SKYOFFICE.bat` to fix it).
3. The portable version does not require administrator privileges; deleting the entire extracted folder removes the program files (user data still needs to be cleaned up separately).
4. The program files of the portable and installed versions are independent of each other, but they **share the same user settings directory**; it is recommended not to open both versions of the editor at the same time.

## System Requirements

- Windows 10 / 11 x64 (Windows 7/8 has not been tested and is not guaranteed to work).
- 4 GB or more RAM is recommended; after installation the program occupies about 1 GB of disk space (plus space for the installer itself).
- No separate Python installation is needed: the runtime bundles Python 3.12.14 and the required dependencies.
- Optional dependencies: the Office export/conversion of "Other tools" requires a working **WPS Office** installed locally (COM `KWps.Application`); OCR requires Windows' built-in OCR and the corresponding language pack (Chinese generally requires `zh-Hans-CN`); PDF rendering relies on Windows' built-in `Windows.Data.Pdf`. When these dependencies are missing, the main editor and other features still work normally.

## User Data, Logs, and Privacy

**Where user data is stored**

Following upstream ONLYOFFICE behavior, user configuration, cache, recent documents, recovery files, etc. are written to:

```text
%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors\
  data\settings.xml      settings
  data\recents.xml       recent documents
  data\recover\          auto-recovery documents
  data\cache\  data\fonts\  data\dictionaries\  data\sdkjs-plugins\
```

SKYOFFICE has **not modified** this set of directory names, so it shares user data with the original ONLYOFFICE Desktop Editors under the same Windows account. For complete isolation, use a separate Windows user account, or back up and move this directory before launching. Manually deleting this directory when uninstalling or resetting will lose settings, recent records, and unsaved recovery documents; please back up first.

**Where logs are stored**

- Installed version: `%LOCALAPPDATA%\Programs\SKYOFFICE\oo-log.txt`; the local tool service log is in `logs\extra-tools.log` in the installation directory (if tools are enabled).
- Portable version: `oo-log.txt` and `logs\extra-tools.log` at the root of the extraction directory.
- Self-generated logging can be disabled via the environment variable `OO_LOG=0`. Logs may contain troubleshooting information such as local paths and document names; please redact them yourself before sharing. The release package contains no development-time historical logs.

**Networking and keys**

- This modified version has no telemetry, analytics, account system, or cloud upload; documents are processed locally by the editor.
- The release package contains no model API keys, account credentials, or developer personal paths/logs. The **1.0.2 security rebuild** specifically removed build-machine path remnants from old documents and from our own compiled converter binaries, and replaced the public Git history. Versions 1.0.0 and 1.0.1 have been withdrawn and 1.0.2 has been superseded by 1.0.3; use only the 1.0.3 artifacts and checksums on this page.
- Network access occurs only when you actively use upstream features that require it, for example: AI Tools sending requests to a model service you configured yourself; official plugins such as Translator, YouTube, and Photo Editor accessing their corresponding services; or you opening a remote document link. `updatesvc.exe` is disabled, so you will not automatically receive online updates from upstream or SKYOFFICE.
- The local service of "Other tools" listens only on `127.0.0.1:47893` and does not proactively access the external network. **Since 1.0.3 it uses a random per-deployment token**: the installer (before it finishes) and the portable `SKYOFFICE.bat` launcher (on first run) provision it for that deployment (`extra-tools\api-token.txt` and `oo_extra_token.js`); the release archives themselves contain no token. The server requires the `X-OO-Tools` token for health, options, and every action endpoint and accepts only `null` / `file://` page origins; the old fixed request header is no longer valid. The server also requires a single `Host` header and accepts only `127.0.0.1` / `localhost` / `[::1]` with a port strictly equal to the listening port (omitted only for default port 80); a missing or duplicate header, a wrong port, or a foreign host is refused with a bare 403 before any action. This is defense in depth against DNS rebinding, not the primary control. The token reduces cross-site request and blind-invocation risk. It is **not an OS sandbox** and cannot stop a malicious same-user local process that can read the same runtime files; still do not expose the port or use it on untrusted multi-user shared machines.

## Complete List of Improvements over Official 10.0.0

The following is relative to upstream ONLYOFFICE Desktop Editors 10.0.0; for a more complete list of changes, source mapping, file paths, and build/maintenance methods, see [`DEVELOPMENT.md`](DEVELOPMENT.en.md).

- **Branding and interface**: the product display name, window wordmark, and icons are changed to SKYOFFICE (the executable version resources and the upstream copyright attribution in "About" are retained).
- **Local tools service hardening (1.0.3)**: random per-deployment token, `X-OO-Tools` validation, `null` / `file://` origin restriction, and strict `Host` validation; the token is provisioned per deployment at install or first launch and is not distributed in the archives.
- **Release privacy cleanup (1.0.2)**: removed build-machine account/path information from documentation, source archives, and validation reports; rewrote absolute source paths in four self-built converter binaries in place with equal-length generic project build paths (official signed DLLs were not modified); replaced the repository with a clean history and republished every artifact.
- **Multi-window document workflow** (see [The Multi-Window Lifecycle](#the-multi-window-lifecycle-key-feature) above): every top-level window is a full `CMainWindow`; tearing out a tab creates a new main window with a complete tab bar, dragging that window back onto a target tab bar merges it, the empty shell closes automatically, and other windows keep working. Compared with the official baseline's detached single-document `CEditorWindow`, this makes multiple windows a first-class workflow.
- **WPS-style theme and tab bar**: light/dark themes; the native tab bar supports single/two rows and left-aligned/centered; `tabbar.conf` can be used to adjust the tab bar's height, width, font size, and text color.
- **Eye-comfort green (document editor only)**: the document page uses eye-comfort green with glow/vignette/fine lines; when printing or exporting to PDF it automatically switches back to a white background temporarily and restores afterward. Spreadsheets, presentations, and PDF do not offer page eye-comfort.
- **Start page and Chinese adaptation**: a custom start page, blank templates, new/open document entry points, and a bilingual Chinese-English interface.
- **Bundled official AI tools**: AI Tools 3.3.1, AI Agent, and bridge components (taken from the official addon), eliminating the need for a network download on first use; no API key is included; you must enter your model service and key yourself in "AI Tools → Settings".
- **Top-bar "Other tools"**: the document, spreadsheet, and presentation editors provide local tools such as export to image/PDF, convert to txt, image-to-text (OCR), text extraction from screenshots, scan-style PDF, image-to-PDF, and PDF merge/split (subject to the interface and optional dependencies).
- **PDF follows the official route**: real PDFs use the official PDF editor; new PDFs use the official form editor, retaining native tabs and layout enhancements.
- **Works offline**: Python 3.12.14 and dependencies are bundled, so no Python installation is needed; the official auto-update service is disabled to avoid being upgraded back to the official version or having bundled resources broken.

## Fixed and Hardened

The status below is as of **2026-12-30**. "Fixed" is used only for results already present in code or published artifacts; items marked "next version" are in the `patches/` source mirror and verified on the development machine, but are not part of the 1.0.3 artifacts yet.

| Former problem | Current status | Included in |
| --- | --- | --- |
| First launch on a clean Windows 10/11 x64 reported missing `MSVCP140.dll`, `VCRUNTIME140.dll`, etc. | **Fixed**: the application directory ships 12 Microsoft-signed Visual C++ runtime DLLs, loaded application-locally, with no administrator rights or separate system runtime installation required. Re-verified by downloading and checksumming the public release, then reinstalling in a clean Win10 x64 virtual machine and launching from the desktop shortcut to the start page | 1.0.2 installer and portable package |
| Old documents, validation reports, source archives, and self-built converter binaries retained build-machine paths or accounts | **Fixed and rebuilt**: four self-built binaries were redacted in place with equal-length paths, runtime reports and documentation were cleaned, public Git history was rebuilt, and withdrawn artifacts were removed | 1.0.2 |
| Multi-main-window drag-reordering caused swapped or overlapping tabs, or a synchronous undock re-entry produced a black page/window | **Fixed**: a tab release returns to the final slot, `undockDispatching` prevents re-entry, the index is reserved before undocking, and the host is rebound after reordering. The fixes are in the current patch and runtime. For real-mouse coverage and remaining boundaries, see above | Current patch (included in the 1.0.2 runtime) |
| "Other tools" local HTTP service had no real authentication and could be called cross-site or blindly | **Fixed**: the installer and portable launcher provision a random token per deployment, every endpoint validates `X-OO-Tools`, only `null` / `file://` origins are accepted, and `Host` is strictly checked before any action; the old fixed request header is rejected. The archives contain no token. The token is not an OS sandbox | 1.0.3 installer and portable package |
| Occasional stackless exit crashes lacked a local diagnostic aid | **Optional diagnostic tool provided**: `tools\enable_crash_dumps.ps1` reversibly enables WER LocalDumps and writes dumps locally only; it does not fix the crash itself | 1.0.3 source package (not shipped in the installer or portable package) |
| Clicking File after printing stayed on the print settings panel | **Fixed (next version)**: `Print.js` in five editors clears the `printpreview` memory in `FileMenu.active` when the print panel is hidden | `patches/` (1.1.0 development, unreleased) |
| The bottom-left status-bar page number did not follow scrolling until clicked | **Fixed (next version)**: `sdkjs` emits `asc_onCurrentVisiblePage` from the layout/scroll pass; `Statusbar.js` listens and updates the label | `patches/` (1.1.0 development, unreleased) |
| Taskbar preview/window icons and Explorer file icons ignored the file type and all showed the main application icon | **Fixed (next version)**: window icons distinguish doc blue / sheet green / ppt and pdf red; `auto_file` ProgIDs get their matching `DefaultIcon` | `patches/` (1.1.0 development, unreleased) |

## Known Issues and Limitations

The list below contains only items that remain unresolved, still need retesting, or are deliberate trade-offs as of **2026-12-29**. Fixed items are not repeated here.

- **New document theme inheritance anomaly**: newly created documents occasionally inherit the wrong theme color; the root cause in the global theme singleton remains and is not yet fixed.
- **Remaining tab drag/merge boundaries**: a single-tab window cannot be split into two; when a whole-window merge lands on a gap or blank area, the tabs are appended to the target's end without a drop indicator; if moving tabs aborts with an exception, rollback of all tabs as one unit is not guaranteed. Historical tab swapping and black-window bugs are fixed (see the table above), but an installation/startup smoke test is not a substitute for a real-mouse regression. If misplacement occurs, keep logs and report it.
- **Occasional stackless crashes during exit remain undiagnosed**: old logs showed `0xc0000005` after closing the last main window and `0xe06d7363` while closing a window or switching pages; these did not reproduce reliably later and no dump or call stack was captured, so they cannot be considered fixed. Public main also provides an optional [`tools\enable_crash_dumps.ps1`](tools/enable_crash_dumps.ps1) to help capture dumps locally; it is only a diagnostic aid and does not guarantee coverage of every exit path; the script is included in the 1.0.3 source package and is not shipped in the installer or portable package. For day-to-day crashes, keep the installation's `oo-log.txt` where possible and describe the steps that triggered it.
- **Eye-comfort scope**: only available in the document editor; spreadsheets, presentations, and PDF do not offer page eye-comfort or page color features.
- **External dependencies of "Other tools"**: Office→image/PDF/txt relies on local WPS COM, OCR relies on the Windows OCR language pack, and PDF rendering relies on `Windows.Data.Pdf`; when dependencies are missing, the corresponding features show an error. Some tools are still at an early stage and do not yet cover batch processing, layout-preserving OCR, full photo scanning, screen recording, translation, etc.
- **AI features**: require you to provide your own model service and API key; networking and costs are determined by the chosen provider; this package contains no key.
- **Auto-updates disabled**: you will not automatically receive upstream security updates; please follow ONLYOFFICE upstream security announcements and this project's release page.
- **No code signing**: neither the installer nor the executables are signed; Windows SmartScreen may show an "Unknown publisher" warning; this project provides no guarantee of bypassing system security prompts.
- **Shared user data directory**: shares `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors` with official ONLYOFFICE; users are aware of the risk of plugins/settings affecting each other.
- **Validation scope**: see [`VALIDATION.md`](VALIDATION.en.md). Packaging, hashing, bundled Python, local tool service authentication and Host validation, install-time token provisioning, and installation/silent uninstallation have been automatically verified on the development machine; 1.0.3 has not yet been re-tested in a clean Windows 10 x64 virtual machine (the 1.0.2 virtual-machine acceptance covers 1.0.2 only). Edge interactions such as the start page/recent documents, all editing workflows, the real-mouse drag matrix, and long-running stability have not yet completed systematic manual regression; automated acceptance does not mean every feature passed.

## License and Compliance

- **AGPLv3**: ONLYOFFICE Desktop Editors, sdkjs, web-apps, core, desktop-sdk, the AI Tools/AI Agent plugins, and this modified version (including the scripts, UI, and documentation added by SKYOFFICE) are released in their entirety under **GNU Affero General Public License v3.0 only**. The full license text is in the root directory [`LICENSE`](LICENSE); the original copyright notices of upstream components are retained in the source/plugin directories.
- **Trademarks**: AGPLv3 does not grant trademark rights. "ONLYOFFICE" is owned by Ascensio System SIA and "WPS" by Kingsoft Office; this project mentions them only when explaining provenance and compatibility.
- **Bundled Python and third-party packages**: Python 3.12.14 (PSF-2.0), Tcl/Tk, and the various pip dependencies use their respective licenses, not AGPL. Copies of the license texts/metadata are in [`licenses/python/`](licenses/python/) and are retained in the runtime `extra-tools\python`. The SPDX identifiers, versions, authors, and license-file correspondence of each package are in [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.en.md).
- **Official plugins**: the license files of the official plugins retained in the runtime `editors\sdkjs-plugins` and their bundled third-party libraries are preserved as-is in each plugin directory.
- **Corresponding source code**: see [`SOURCE-OFFER.md`](SOURCE-OFFER.en.md). Every official release should include `SKYOFFICE-1.0.3-source.zip` in the same channel (documentation, scripts, installation scripts, and a mirror of the `patches/` modified files); this package is **not** a complete upstream source tree; before official public distribution, the complete corresponding source code or a compliant written offer must be provided according to `SOURCE-OFFER.md`.

**Disclaimer**: This software is provided "as is", without any express or implied warranties (including merchantability, fitness for a particular purpose, and non-infringement). Please back up yourself before using this software to process important documents; to the extent permitted by law, the authors/contributors are not liable for losses arising from the use or inability to use this software. The full terms are governed by `LICENSE`.

## For Developers and Maintainers

The build environment, repository structure, upstream sources and modified-file mirror, `tools\` scripts, installer packaging and validation process, and steps for releasing a new version are all in [`DEVELOPMENT.md`](DEVELOPMENT.en.md). Release validation records are in [`VALIDATION.md`](VALIDATION.en.md), and version changes are in [`CHANGELOG.md`](CHANGELOG.en.md).

## Acknowledgements

Thanks to Ascensio System SIA and the ONLYOFFICE open-source community for providing an excellent desktop office suite, sdkjs, web-apps, and build tools; thanks to the maintainers of open-source projects such as Python, Pillow, pypdf, python-docx, python-pptx, openpyxl, lxml, XlsxWriter, and Tcl/Tk; and thanks to the author of Inno Setup and the maintainers of its Chinese translation. SKYOFFICE is merely a personal modification built on these achievements; the copyright and licenses of all upstream work remain with their respective authors.

---

SKYOFFICE 1.0.3 · 2026-12-29 · Based on ONLYOFFICE Desktop Editors 10.0.0 · AGPL-3.0-only
