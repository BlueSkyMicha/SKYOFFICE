# SKYOFFICE Development and Build Maintenance Guide

> Language / 语言: **English** | [简体中文](DEVELOPMENT.md)

This document is intended for maintainers who want to reproduce the build, modify the source code, or release a new version. Regular users only need to read [`README.en.md`](README.en.md).

## 1. Sources and Version Baseline

- **Upstream baseline**: ONLYOFFICE Desktop Editors **10.0.0** (Windows x64), including the Desktop Editors desktop shell, the sdkjs editor front end, the web-apps application interface, the desktop-sdk components, and the official AI Tools 3.3.1 / AI Agent plugins.
- **Modified-version identifier**: SKYOFFICE 1.0.2 (the current release artifacts); the root `LICENSE` is AGPLv3, and upstream copyright notices and third-party licenses are retained in the corresponding components. Public repository main additionally contains minimal authentication hardening for the local tools service that has not yet been rebuilt into the 1.0.2 artifacts; see the "Unreleased" entry in `CHANGELOG.md`.
- **Trademark distinction**: SKYOFFICE is the name of the modified version; the brand wordmark and icons in the product interface have been replaced. The upstream "ONLYOFFICE" attribution, copyright notices, and license texts are not removed as a result of the renaming. There is no affiliation with or endorsement by official ONLYOFFICE or WPS.
- **Patch mirror**: `patches/` stores source/resource files modified or added relative to upstream (41 in desktop-apps, 4 in desktop-sdk, 4 in sdkjs, 14 in web-apps: 63 upstream mirror files in total; `desktop-sdk`'s `cefwrapper/client_app.h` is the debugging-entry gate added on repository main and is not in the 1.0.2 source archive). `patches/nested/*.patch` are supplementary patches for binary or nested resource differences, and `patches/UPSTREAM.md` records the baseline provenance. `patches/extra-tools/` separately holds auditable source mirrors and tests for the self-written local tools service (not upstream modifications). **The mirror contains only the modified files, not the complete upstream source tree**; see `SOURCE-OFFER.md` for how the Complete Corresponding Source is provided.

## 2. Repository Structure

```text
.
├─ README.md                 Installation, usage, limitations, and compliance notes for regular users
├─ DEVELOPMENT.md            This file
├─ CHANGELOG.md              Version changes
├─ VALIDATION.md             Automated verification records for each release and manual to-dos
├─ LICENSE                   Full AGPLv3 text
├─ NOTICE                    Modification notice, upstream attribution, and unofficial disclaimer
├─ SOURCE-OFFER.md           AGPL Corresponding Source offer (must read before release)
├─ THIRD-PARTY-NOTICES.md    Version/license mapping for bundled Python and third-party packages
├─ *.en.md                   Complete English versions of the six Markdown guides above (e.g. README.en.md)
├─ SKYOFFICE.bat             Launcher at the portable/runtime root
├─ app/DesktopEditors/       Fully assembled Windows x64 runtime (~8,700+ files, about 930 MB)
├─ licenses/python/          Original licenses/metadata for Python and pip dependencies
├─ patches/                  Upstream modified-file mirrors, self-written local tools source, and nested patches
├─ vendor/vc-runtime/        Official Microsoft VC++ 2015–2022 x64 runtime: 12 DLLs, provenance manifest, original license
├─ installer/
│  ├─ SKYOFFICE.iss          Inno Setup installation script
│  └─ ChineseSimplified.isl  Official Simplified Chinese language file saved with the script (fixed hash)
├─ tools/                    Build cleaning, release, and verification scripts
└─ dist/                     Release output directory (packaging artifacts are not committed to git)
```

`app/DesktopEditors/` is a **directly runnable, assembled result**, not a git submodule. Its desktop executables come from upstream compilation, and the front end uses bundles compiled with the upstream toolchain; this repository does not contain the complete C++/JS toolchain, nor does it promise that all upstream components can be recompiled from scratch using only this repository.

## 3. Overview of Modification Scope

All of the following paths are relative to `patches/`:

- **Desktop shell (desktop-apps, 41 files)**
  - `desktop-apps/win-linux/src/cascapplicationmanagerwrapper.cpp/.h`: startup, single-instance handling, custom pages/ports, launch arguments, and cleanup.
  - `desktop-apps/win-linux/src/windows/ceditorwindow.cpp`, `cmainwindow.cpp/.h`, `cwindowbase.cpp/.h`, `cmainwindowimpl.cpp`: windows, title bar, themes, tab bar host, start page, and main window layout.
  - `desktop-apps/win-linux/src/components/ctabbar.cpp/.h`, `asctabwidget.cpp/.h`, `ctabundockevent.h`, `documentmanager.h`: WPS-style tab bar, single/two rows, centering, tear-off/merge.
  - `desktop-apps/win-linux/src/cthemes.cpp`, `res/styles/*.json`, `res/styles/tabbar.qss`: light/dark themes, tab styles, and eye-care theme.
  - `desktop-apps/win-linux/src/ceditortools.cpp/.h`, `platform_win/taskdialogtheme.cpp`, `clogger.cpp/.h`, `cupdatemanager.cpp`, `main.cpp`, etc.: the top-bar "Other Tools", logging, update disabling, and so on.
  - `desktop-apps/win-linux/res/icons/*`: SKYOFFICE icons and wordmark.
  - Among these, `oo_ccomptr_shim.h` belongs to the compilation compatibility layer; whether it actually takes part in the current binary build is subject to the release build records.
- **desktop-sdk (4 files)**: `ChromiumBasedEditors/lib/src/cefview.cpp`, `lib/src/cefwrapper/client_app.h`, `lib/qt_wrapper/src/qcefview.cpp`, `lib/include/cefview.h`, mainly concerning PDF/CEF views, native tabs and layout, and the compile-time gate for CEF debugging entry points (`client_app.h`'s debugging-exit gate exists only on repository main; see section 5.7).
- **sdkjs (4 files)**: `word/api.js`, `word/Drawing/DrawingDocument.js`, `word/Drawing/HtmlPage.js`, `common/Drawings/CommonController.js`, providing the eye-care page and temporary white background for printing/exporting in the text editor.
- **web-apps (14 files)**: `apps/common/main/lib/controller/Themes.js`, `util/utils.js`, `resources/themes/theme-wps*.json`, `themes.json`; `documenteditor/.../ViewTab.js`, etc.; styles/entry points for `spreadsheeteditor`, `presentationeditor`, and `pdfeditor`; `apps/api/documents/index.html`, `oo_extra_ui.js`, `oo_extras.js` (local-tools top bar and start-page scripts).
- **Custom runtime additions** (not from upstream; auditable source mirrors are under `patches/extra-tools/`, the runtime is inside `app/DesktopEditors/`, and these additions are included in the source zip):
  - `SKYOFFICE.bat` and `extra-tools\launch.cmd`;
  - `extra-tools\extra_tools_server.py`, `extra_tools.py`: the local HTTP service and tool implementations for the local AI/export/OCR/PDF tools; the public mirrors are `patches/extra-tools/extra_tools_server.py` and `extra_tools.py`, with the regression tests `test_extra_tools_auth.py` and `test_extra_tools_host.py`;
  - `extra-tools\ocr_win.ps1`, `office_export.ps1`, `pdf_render.ps1`: bridges for Windows OCR, WPS COM export, and `Windows.Data.Pdf` rendering;
  - `extra-tools\tabbar.conf`: tab bar appearance configuration;
  - Start-page-related HTML/JS/CSS/images, brand icons, and other static assets.

> For changes down to the level of individual functions, refer directly to the patch files and nested `.patch` files. When making changes, keep "upstream source → patch mirror → compiled runtime" consistent; do not only modify the already-compiled/bound files in `app/` and forget to update `patches/`.

## 4. Runtime Assembly

`tools/stage_runtime.ps1` organizes the runtime on the development machine into a **clean, distributable** `app/DesktopEditors` (or a specified destination):

```powershell
pwsh -File tools\stage_runtime.ps1 `
  -SourceRuntime 'D:\path\to\upstream-desktop-editors' `
  -PythonHome    'D:\path\to\extra-tools\python' `
  -Destination   'C:\path\to\SKYOFFICE\app\DesktopEditors' `
  -Force
```

Parameter descriptions:

- `-SourceRuntime` (required): the upstream Desktop Editors runtime directory that has already been modified and compiled (containing `DesktopEditors.exe`).
- `-PythonHome` (required): the distribution directory of the embedded Python 3.12.14, which must contain `python.exe` and `Lib\site-packages`.
- `-Destination`: defaults to `app\DesktopEditors`; the old destination is cleared first.
- `-VcRuntimeDir`: optional, defaults to `vendor\vc-runtime\x64`; every file must match the official 14.44.35211.0 x64 manifest in `vendor\vc-runtime\manifest.json` (size and SHA-256).
- `-Force`: allows overwriting when the destination already exists.

The script does six things:

1. **Copy the runtime (excluding sensitive/temporary items)**: the source directory must be a runnable Desktop Editors runtime that already contains all modifications, custom scripts, and static assets; the script copies everything with `robocopy /E`, then excludes directories named `logs` and `__pycache__`, as well as `editors.exe.bak`, `editors.exe.prev-*`, `oo-log.txt`, `oo-boot-probe.txt`, `python-path.txt`, `*.pyc`, and `*.pyo`. It does not compile source code, nor does it automatically synthesize a runtime from `patches/`.
2. **Copy the app-local VC++ runtime**: first validate that `vendor\vc-runtime\manifest.json` describes the official `14.44.35211.0` x64 12-DLL CRT set and that every vendored DLL matches its size/SHA-256; then copy the DLLs to the runtime root next to `DesktopEditors.exe`. This needs no administrator, runs no VC++ installer, and writes nothing to system directories or the registry; never substitute DLLs from the build machine's `System32`.
3. **Copy and trim the embedded Python**: copy `-PythonHome` (containing `python.exe`, `pythonw.exe`, `Lib\site-packages\PIL`) to `extra-tools\python`, excluding `__pycache__`/bytecode, and trim the parts not used by the custom tools: `include`, `libs`, `Scripts`; the standard-library modules `test`, `idlelib`, `ensurepip`, `venv`, `pydoc_data`, `turtledemo`; and `numpy`, `pandas`, `dateutil`, `six`, `tzdata`, `pip` in site-packages. Retain the standard-library modules actually needed by the custom tools—`tkinter`, `Pillow`, `pypdf`, `python-docx` (including `lxml`, `typing_extensions`), `python-pptx` (including `XlsxWriter`), `openpyxl` (including `et_xmlfile`)—and their license files.
4. **Write the bundled configuration**: generate a BOM-less `extra-tools\python-path.txt` (with the fixed content `extra-tools\python\pythonw.exe`) and `extra-tools\launch.cmd` (launches via the relative path `%~dp0python\python.exe`; falls back to the system `python` if not found). The `.py`/`.ps1`/`.cmd`/static assets that the scripts depend on and the root `SKYOFFICE.bat` must already be included in `-SourceRuntime`.
5. **Sanitize the self-built binaries**: run `tools\sanitize_binaries.py`, which only inspects/rewrites this project's compiled `converter\DjVuFile.dll`, `converter\icuuc74.dll`, `converter\ooxmlsignature.dll`, and `converter\x2t.exe`. Absolute source paths under a user profile are replaced in place with equal-length generic paths `C:\build\skyoffice\src\…` padded with NUL, preserving file size and offsets. Official signed DLLs (including the bundled VC++ runtime) are never rewritten. A working `python` command is required or the script aborts.
6. **Self-check and statistics**: confirm that the output does not contain `editors.exe.bak`, `oo-log.txt`, `oo-boot-probe.txt`, `logs\extra-tools.log`, `logs\screenshot_ocr.png`, `editors.exe.prev-*`, `*.pyc`, or `__pycache__`, recheck the SHA-256 of the 12 VC++ DLLs in the runtime root, and report the file count and total size.

**Cleanliness requirements**: `app\DesktopEditors` must not contain `oo-log.txt`, `oo-boot-probe.txt`, `logs\`, old `*.log` files, personal configuration, API keys, scripts containing developer usernames, or absolute paths. Logs are generated only when the custom tools run; if any program inside `app` has been launched before release, be sure to clean up the generated artifacts before packaging.

## 5. Tool Scripts

| Script | Purpose | Common invocation |
| --- | --- | --- |
| `tools\stage_runtime.ps1` | Assemble a clean runtime from the development runtime | See previous section |
| `tools\sanitize_binaries.py` | Redact build-machine paths from the four self-built converter binaries; `--check` is read-only | `python tools\sanitize_binaries.py app\DesktopEditors --check` |
| `tools\bootstrap_innosetup.ps1` | Download and verify the official Inno Setup 6.7.4 to `.buildtools\InnoSetup-6.7.4` | `pwsh -File tools\bootstrap_innosetup.ps1` |
| `tools\release.ps1` | One-click generation of release artifacts | `pwsh -File tools\release.ps1 -Version 1.0.2` |
| `tools\verify_release.ps1` | Verify the portable zip, manifest, cleanliness, bundled Python, and source package | `pwsh -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.2-win64.zip` |
| `tools\verify_installer.ps1` | Silently install/launch/uninstall to actually verify the installer | `pwsh -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.2.exe` |
| `tools\set_extra_tools_token.ps1` | Generate a random local-tools service token for a runtime and synchronize the front-end token script; writes only ignored runtime files and never prints the token | `pwsh -File tools\set_extra_tools_token.ps1 -RuntimeDir app\DesktopEditors` |
| `tools\collect_diag.ps1` | Collect troubleshooting information into a specified directory | `pwsh -File tools\collect_diag.ps1 -OutputDir D:\diag` |
| `tools\enable_crash_dumps.ps1` | Crash diagnostics (elevated): configure WER LocalDumps for `DesktopEditors.exe` / `editors.exe`, Mini dumps by default; inspect or restore prior settings | `pwsh -File tools\enable_crash_dumps.ps1 -Action Status`; see 5.6 to enable |

The build, release, and verification scripts require **PowerShell 7+**; `tools\enable_crash_dumps.ps1` uses only built-in Windows interfaces and works in both Windows PowerShell 5.1 and PowerShell 7+. `.buildtools/` is ignored by git and only stores build tools downloaded locally (Inno Setup); it is not included in release artifacts.

### 5.1 Preparing Inno Setup

```powershell
pwsh -File tools\bootstrap_innosetup.ps1
```

- The version is pinned to **6.7.4**; download `innosetup-6.7.4.exe` from the official address and verify the fixed SHA-256 of both the downloaded file and `installer\ChineseSimplified.isl`.
- Silently install to `.buildtools\InnoSetup-6.7.4` (current user, no icons created); skip if `ISCC.exe` already exists.
- The script uses `curl.exe` (bundled with Windows 10/11), falling back to `Invoke-WebRequest` if unavailable. If network access is restricted, you can manually download the official installer to `.buildtools\downloads\innosetup-6.7.4.exe` and rerun.
- You can also specify the installation location with `-InstallDir`, or supply your own Inno Setup 6.7.4 and call `ISCC.exe` directly. `release.ps1` preferentially uses the `ISCC.exe` pointed to by the environment variable `ISCC_PATH`; if it is not set, it searches in order: `.buildtools\InnoSetup-6.7.4\ISCC.exe`, `%LOCALAPPDATA%\Programs\Inno Setup 6\ISCC.exe`, and `Inno Setup 6\ISCC.exe` under Program Files.

### 5.2 Release Procedure (Maintainers)

Before release, confirm: `app\DesktopEditors` is the latest clean runtime; `README.md`, `DEVELOPMENT.md`, `CHANGELOG.md`, `SOURCE-OFFER.md`, `THIRD-PARTY-NOTICES.md`, `VALIDATION.md`, their English counterparts (`*.en.md`), `NOTICE`, and `licenses\python\` are up to date; workspace changes have been committed and tagged with a version tag.

```powershell
# At the repository root, PowerShell 7
pwsh -File tools\bootstrap_innosetup.ps1
pwsh -File tools\release.ps1 -Version 1.0.2

# Verify portable package + source package + hashes + cleanliness + bundled Python
pwsh -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.2-win64.zip

# Verify the installer (real silent install, file hashes, shortcuts/registry, launch, uninstall cleanup)
pwsh -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.2.exe
```

The seven stages of `release.ps1`:

1. **Pre-check**: confirm the version format, that key runtime files and documents are complete, that `vendor\vc-runtime\manifest.json` and its 12 official 14.44.35211.0 x64 DLLs match both the vendored copies and the staged app-local copies, that the runtime has no prohibited residue (`__pycache__`, historical logs/probes, `*.pyc/*.pyo/*.bak`, `*.prev-*`, `extra-tools\logs`), that the patch mirror has at least 62 modified files (public main currently has 63 upstream mirror files plus 8 self-written tool mirror files; the lower bound of 62 remains so the published 1.0.2 source archive can still be verified), that license materials and the installation script exist, and that `ISCC.exe` is available; read the git commit/tag/dirty state and write it into the manifest. The script itself does not abort on a dirty working tree, but a formal release must be committed and tagged first, and `verify_release.ps1` rejects a dirty manifest by default.
2. **Stage and sanitize the runtime**: use `robocopy` (without `/MIR`) to copy `app\DesktopEditors` to `dist\stage\<name>`, then add the fourteen repository documents (the six Markdown guides in Chinese and English, plus `NOTICE` and `LICENSE`), the root `SKYOFFICE.bat`, `patches\`, `licenses\`, and `vendor\` (VC++ runtime provenance/license; the portable version does not include `tools\`, `installer\`, or `.buildtools\`). Before generating the manifest it runs `tools\sanitize_binaries.py` on the staged copy, so a running development copy can stay untouched while the four self-built binaries entering the zip/installer carry no build-machine profile path.
3. **Generate the manifest**: compute the size and SHA-256 of each file and write them into the staged `build-manifest.json` (file count, total bytes, gitCommit, gitTag, gitDirty, builtAtUtc, etc.).
4. **Generate the portable zip**: `dist\SKYOFFICE-1.0.2-win64.zip` → a same-named `.sha256`.
5. **Compile the installer**: call `ISCC.exe`, passing `/DAppVersion`, `/DVersionInfoVersion`, `/DStageDir`, `/DOutputDir`, and `/DOutputBaseFilename`, producing `dist\SKYOFFICE-Setup-1.0.2.exe` → `.exe.sha256`. The portable staging directory is deleted after compression/compilation.
6. **Generate the source zip**: `dist\SKYOFFICE-1.0.2-source.zip` contains the documents, `.gitignore`, `SKYOFFICE.bat`, the `.ps1`/`.py` files under `tools/`, `patches/`, `licenses/`, `installer/` (including the ISS and the Chinese language file), `vendor\vc-runtime\` (official DLLs, license, manifest), `BUILD-MANIFEST.json`, and the custom runtime additions under `runtime-extras/`; it does **not** include the complete upstream source tree.
7. **Write the verification summary**: `dist\SHA256SUMS.txt` lists the SHA-256 values of the installer, portable zip, and source zip.

### 5.3 Installer Design (`installer\SKYOFFICE.iss`)

- **Form**: Inno Setup 6.7.4 with a Simplified Chinese wizard; the installer is an "installation wrapper" that unpacks the compressed runtime and installs it into the user directory. It is not a single-file portable exe.
- **Privileges and location**: `PrivilegesRequired=lowest`, `ArchitecturesAllowed=x64compatible`, `ArchitecturesInstallIn64BitMode=x64compatible`, `MinVersion=10.0`; the default is `{localappdata}\Programs\SKYOFFICE` (current user, no administrator required). `AppId` is a fixed GUID that subsequent versions must reuse.
- **Installed content**: `{#StageDir}\*` all runtime files (including the manifest, licenses, and documents); before installation, the repository-root `LICENSE` is displayed (AGPLv3; in the script `LicenseFile=..\LICENSE`, relative to the script directory, which also holds when invoked via `/D`).
- **Shortcuts**: the Start menu `SKYOFFICE` folder contains the main program, README, and uninstall; the additional task `desktopicon` is checked by default to create a desktop shortcut; all shortcuts use `WorkingDir={app}` to ensure the bundled Python and relative paths work.
- **Disabled by default**: no HKLM writes, no file-association/protocol registration, no services/scheduled tasks installed, no bundling of other software, no automatic updates enabled, and no online downloads.
- **Upgrade**: the same `AppId` and default directory allow a direct overwriting install; `AppVersion`/`VersionInfoVersion` are injected with the version by `release.ps1`.
- **Uninstall**: includes `unins000.exe`; removes the installation directory, Start menu/desktop shortcuts, uninstall registration, and the automatically generated runtime files `oo-log.txt`, `oo-boot-probe.txt`, `logs\`, `extra-tools\logs\`, and `__pycache__`. It does **not** remove user data/settings/recovery files in `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors`; to clear them, follow the README and handle them manually. If the user is running the program at the same time, the uninstaller follows Inno's default behavior.
- **Signing**: there is currently no Authenticode code signature; `verify_installer.ps1` faithfully records the signing status as NotSigned, and Windows may show "未知发布者" ("Unknown publisher").
- **Language file**: `installer\ChineseSimplified.isl` is an unmodified copy of the official Simplified Chinese translation; its fixed SHA-256 is verified in `bootstrap_innosetup.ps1`—do not change it casually.

### 5.4 Verification Scripts

`verify_release.ps1` (portable and source packages):

1. Compare the `*.sha256` of the portable zip; if `-SkipInstaller` is not passed, also verify the sidecar of `SKYOFFICE-Setup-<ver>.exe` and the three filenames and hashes in `SHA256SUMS.txt`;
2. Extract to an isolated temporary directory;
3. Check the size and SHA-256 of each file against `build-manifest.json`;
4. Check for required files, branding/license materials, and no prohibited residue such as credentials or historical logs; privacy checks cover both languages of the documentation, custom scripts, runtime reports (when present), and source-archive text, and scan the four self-built binaries for absolute profile paths as narrow and wide strings. Machine/account names are read dynamically from the environment, so the public script embeds no personal identifiers;
5. Use the bundled Python to run import and syntax smoke tests on dependencies (Pillow, pypdf, python-docx, python-pptx, openpyxl, lxml, xlsxwriter, tkinter, etc.);
6. If a source package with the same name exists, verify its hash, manifest, key entries (including `DEVELOPMENT.md`, `installer/`, all tool scripts and `tools\sanitize_binaries.py`), and commit consistency, run the same privacy scan over project-authored text inside the source archive, and reject any runtime token files `api-token.txt` / `oo_extra_token.js` that leaked into that archive;
7. Final checks and summary.
   - `-AllowDirty` is only for development rehearsals and should not be used for formal releases.

`verify_installer.ps1` (real installation/uninstallation):

1. Verify the installer hash sidecar and record the Authenticode status; if a real SKYOFFICE installation/shortcut/default directory already exists on the system, refuse to run so as not to damage the user's installation.
2. Silently install in an isolated temporary directory: `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /CURRENTUSER /DIR=<temp> /GROUP=SKYOFFICE-Verify /TASKS=desktopicon /LOG=<log>`.
3. Verify the targets, arguments, and `WorkingDirectory` of the Start menu/desktop shortcuts, as well as DisplayName/DisplayVersion/UninstallString in `HKCU\...\Uninstall\{AppId}_is1`; Inno Setup appends `_is1` to the uninstall key. The installation script must keep the Start menu group options page (`DisableProgramGroupPage=no`), otherwise Inno Setup ignores `/GROUP`.
4. Verify the SHA-256 of each file against the installed `build-manifest.json` (allowing installer-generated artifacts such as `unins*.exe/dat/msg`); check for no prohibited residue.
5. Launch the installed `DesktopEditors.exe` (by default pointing `LOCALAPPDATA`/`APPDATA` to an isolated profile to avoid writing to real user directories), wait for the process/log/main window to appear, and terminate only test processes inside the installation directory.
6. Silently uninstall and wait for the directory, shortcuts, and uninstall-registration entry to be cleared; on failure, keep the logs and directory for troubleshooting; on success, clean up the test directory.
7. `-SkipLaunch` skips step 5. The script never uninstalls/reinstalls a real user installation.

**Note**: the launch smoke test of `verify_installer.ps1` only verifies that the installed program can start; it does not represent full GUI functional acceptance. Before going public, it is still recommended to retest the installation wizard, Start menu, main-interface editing and saving, AI tools, and uninstallation on a fresh Windows virtual machine according to the manual checklist in `VALIDATION.md`.

### 5.5 Diagnostic Collection

`tools\collect_diag.ps1 -OutputDir D:\diag [-AppDir <runtime>]` collects logs (`oo-log.txt`, `logs\extra-tools.log`), key configuration, and version information into a specified directory; nothing is sent out by default. Before sending it to a maintainer, anonymize paths and document names yourself.

### 5.6 Crash dumps (diagnostics only)

`tools\enable_crash_dumps.ps1` lets Windows Error Reporting (WER) write a user-mode dump when `DesktopEditors.exe` or `editors.exe` hits an unhandled native exception, so a debugger can recover the crash call stack. It is a diagnostic aid, not a fix, and it does not guarantee coverage of every exit path (paths that bypass WER produce no dump). The script writes only the two image-name keys under `HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps`; enabling or restoring therefore needs an elevated PowerShell. `-Action Status` is read-only, writes no registry values, and leaves existing configuration for other images untouched. Do not switch to HKCU: WER does not read LocalDumps there.

From an elevated PowerShell run `pwsh -File tools\enable_crash_dumps.ps1`: `-DumpType 1` (Mini) and `-DumpCount 5` are the defaults, with dumps in `%LOCALAPPDATA%\SKYOFFICE\crash-dumps`. Mini is normally enough for native stacks; request `-DumpType 2` (Full) only when necessary, since it can be large and contains more process memory. Before the first change, the script saves each original value, its registry type (REG_SZ / REG_EXPAND_SZ / REG_DWORD, etc.), and absence state in the same key. Re-running Enable updates settings without overwriting the original backup. `-Action Disable` restores original values and types, removes managed values that were originally absent, and preserves other settings; it never deletes existing `.dmp` files.

After enabling, fully exit and restart SKYOFFICE, reproduce one crash or abnormal exit, then inspect the dump directory. **Dumps can contain document contents, local paths, credentials, tokens, and other sensitive process memory**: analyze them locally with WinDbg or Visual Studio, review them for private data before sharing, and never commit them to git. The default folder is outside the repository; if you pass `-DumpFolder` inside the repository, add it to `.gitignore` first. For the official semantics see <https://learn.microsoft.com/en-us/windows/win32/wer/collecting-user-mode-dumps>.

The isolated regression test never touches real WER configuration: `pwsh -NoProfile -File tools\tests\test_enable_crash_dumps.ps1` (50 assertions; also runs in Windows PowerShell 5.1). It uses only temporary HKCU keys and a system temporary directory to verify enabling, re-enabling, restoration of original values/types, rejection of corrupt backups/foreign markers, and atomic preflight, then cleans everything up.

### 5.7 Compile-time gate for CEF debugging entry points (repository main only)

`patches/desktop-sdk/ChromiumBasedEditors/lib/src/cefview.cpp` and `patches/desktop-sdk/ChromiumBasedEditors/lib/src/cefwrapper/client_app.h` share one compile-time macro, `OO_ENABLE_DEVTOOLS` (default `0` when undefined), to gate debugging entry points: the debug-only DevTools context-menu item and `F12` opener in `cefview.cpp`, and the `--remote-debugging-port=8080` switch that `client_app.h` appends to the CEF command line in debugging mode. A normal release does not define the macro, so these entry points do not take part in compilation; a maintainer explicitly building with `-DOO_ENABLE_DEVTOOLS=1` restores them for local diagnosis. Existing behavior such as `file://` loading, closing DevTools on switch/unload, and `DebugMode` in the user agent is not redefined here as a new security boundary.

Understand the precondition first: `GetDebugInfoSupport()` in the same SDK returns `false` by default and becomes true only when `--ascdesktop-support-debug-info` is passed explicitly or `ascdesktop-support-debug-info-keep` is set to `1` in `settings.xml`. A default release therefore never enables debugging mode, and the DevTools menu, `F12`, and debugging port are all off. This is defense in depth that reduces exposure if debugging mode is misused or left enabled; it is not a fix for a default-on remote debugging service. `OO_ENABLE_DEVTOOLS=1` is a deliberate maintainer-only opt-in and must not be used for public releases. These changes on repository main have not yet been through a full desktop-shell rebuild: only source-level gating and preprocessing are verified. The 1.0.2 binary does not contain them, and known limitations such as the application still not being code-signed remain.

After changing either file, update the patch mirrors and run `python tools\test_devtools_gate.py`: by default it checks the `patches\` mirrors; `--view` and `--client-app` can point it at the actual sources. When a C/C++ preprocessor is available on PATH (for example MSVC `cl` after loading `vcvars64.bat`) it also verifies real release/debug preprocessing; otherwise it uses the built-in condition evaluator. The unchanged original and a version that gates only `cefview.cpp` are both rejected. Current results are 33 passing assertions with the built-in evaluator and 35 passing assertions with real MSVC preprocessing.

## 6. Common Maintenance Tasks

### Maintaining the Multi-Window Architecture: High-Risk Areas and Troubleshooting Checklist

Multi-window support is the deepest change SKYOFFICE makes to the desktop shell, and the easiest area to regress. For the user-facing behavior see [`README.en.md`](README.en.md#the-multi-window-lifecycle-key-feature); this section is for maintainers changing the C++ shell. Paths below are relative to the restored upstream source tree, and their patches live under `patches/desktop-apps/win-linux/src/`.

**First, understand the implementation as it is — not an imagined “complete rewrite”**

- A process still has one `CAscApplicationManagerWrapper`. It registers all real `CMainWindow` instances in `m_vecMainWindows`; each window owns its own `CAscTabWidget`/`CTabBar`. The actual document view lives in `CTabPanel` (wrapping `QCefView`/`CCefView`).
- The legacy `m_pMainWindow` / `mainWindow()` still appears in many compatibility paths, generally meaning the first/default window; `activeMainWindow()` is not guaranteed to be whichever arbitrary window is truly active. New code must not use it to find “the window that sent this event” or “the window to close.”
- `CDocumentManager` (`patches/.../components/documentmanager.h`) is a header-only registry/query singleton that tracks `panel → host window`. It is enabled by default and becomes a no-op with `OO_DOCMGR=0`. It is **not** a document owner and does not destroy, migrate, or close anything. Do not move lifecycle decisions into it while leaving its registrations stale.
- The legacy `CEditorWindow` family (`m_vecEditors`) still coexists with `CMainWindow`. Normal tab tear-off and main-window merge use `CMainWindow`, but old paths, independent editor windows, and exit checks still encounter `m_vecEditors`; `onMainWindowClose()` exits only when `mainWindows().empty() && m_vecEditors.empty()`.

**1. Creating windows: the start-page base is mandatory**

- A real new main window must go through `createMainWindow(rect, /*bWithStartPanel*/ true)`; torn-out windows also must pass `true`. Omitting the start-page base leaves `m_pMainWidget` null, which can crash or show a black window in `attachEditor()`'s deferred layout or when switching back to the home page.
- After creation, `registerMainWindow()` adds the window to the registry; connect `aboutToClose` to `onMainWindowClose()` and `destroyed` to `unregisterMainWindow()`. Do not create a separate top-level widget that merely looks like a main window and manually insert it into the list without wiring the signals.
- Theme is per-window state. A torn-out window inherits `uiTheme` from the **source window**; do not use global `themes().current()` as the per-window state. Use the source window's available rectangle shifted by `(50,50)` rather than derived maximized geometry.

**2. Finding the host: stop treating the first window as everything**

- Locate cross-window targets with `mainWindowForHandle()`, `mainWindowForView(viewId)`, and `mainWindowForPanel(panel)`. The close queue resolves the actual window from `onQueueCloseWindow()`'s `handle`; `onMainWindowClose()` uses the signal's `sender()` and only falls back if absent.
- When adding CEF callbacks, theme changes, or window-action routing, first establish which window owns the `viewId`/`panel`/`handle` in hand. Old `mainWindow()->...` single-window assumptions are the most common source of cross-window side effects, closing the wrong window, or theme mistakes. If you touch such a legacy path, regression-test with multiple windows, not only the first one.
- `mainWindowForPanel()` is not a single `parentWidget()` hop: the `CTabPanel` sits inside a wrapper in the tab stack, so it walks the parent chain to the owning `CAscTabWidget` and then checks the registry. Outer tab wrappers can be replaced or destroyed; do not cache their raw pointers long-term.

**3. Tear-off: synchronous dispatch, reentrancy, and index skew**

- The chain is `CTabBar::tabUndock` → the `CAscTabWidget` slot → `CTabUndockEvent` → the wrapper's `event()`. Before dispatch, the slot must save old state and pre-claim the dragged tab's index/pin/drop state; `CTabBarPrivate::undockDispatching` blocks tab-bar mouse events while the synchronous dispatch runs. `createMainWindow → attachEditor → show → bringToTop → captureMouse` triggers `LayoutRequest`/event processing. Historically, reentrancy here undocked the same tab twice, reused stale indices, and desynchronized the tab bar from the page stack, producing misplaced tabs or an entirely black window/page.
- If you change event filtering or how `tabUndock` dispatches, preserve the reentrancy guard or redesign all state for a truly asynchronous scheme: the current code relies on success/failure branches taken immediately after synchronous dispatch. Every exit path of `undockDispatching` must reset it; an early return that skips the reset swallows all subsequent drags.
- Before tear-off, check the single-tab case (`source->tabWidget()->count() <= 1` is ignored) and panel ownership (`mainWindowForPanel(panel)` having an owner other than the source rejects the event). Two windows referencing one `CTabPanel`/CEF view leads to double deletion and ghost tabs.
- During release/placement, do not “move the tab back to its old index.” Historically, optimized Release builds behaved differently from debug builds: once a neighboring tab occupied the old slot, moving the dragged wrapper there overlapped them. The fix places it at the recorded **final slot** and realigns the `CAscTabWidget` page stack with `CTabBar`.
- Move the same `CTabPanel`, never create a new view. During migration, tell CEF the host is a tab (`SetParentWidgetInfo {widgetType:"tab", captionHeight:0}`), then send `window:features {skiptoparea:0, singlewindow:false}` after attaching. Omitting these can leave the page laid out for an independent window or the wrong caption area. After showing the new window, call `QCoreApplication::sendPostedEvents(nullptr, QEvent::LayoutRequest)` before reading `tabRect` or computing the grab offset; otherwise layout is incomplete, `tabRect` is invalid, and the tab appears to jump or lose the pointer.
- Only the emptied wrapper shell should receive `deleteLater()`. Never directly `delete` the widget/panel currently being processed inside the synchronous `tabUndock` stack. Any change to `captureMouse()`, geometry, or raise ordering needs real-mouse retesting.

**4. Drag-back merge: the 200 ms timer, drop position, and failure branches**

- Merge is driven by main-window movement: `CMainWindow::event(QEvent::Move)` → `editorWindowMoving(handle, global position)` → `Drop::validate_drop`. `drop_handle` / `drop_timer` are static, so only one merge gesture should exist at a time. Clear the previous timer/handle when a new drag starts, and guard against window destruction (`QPointer` or explicit null checks); do not let a timer callback hit a dangling pointer.
- Read the target filters as a set: visible, not minimized, not the source, pointer within the tab bar's droppable region (`canPinTabAtPoint`), and not covered by another window. Relaxing only one (for example, widening hit areas for a drop preview) produces “it looks droppable but isn't” or merges through another window.
- `drop_timeout = 200ms`; pointer movement resets the comparison/timer, and releasing the left button early also triggers immediately. Changing it is not merely a feel tweak: too short merges while the user is passing by, too long delays release. Retest quick drags, hovering, cancellation, and mouse release whenever you change it.
- Drop position maps the global pointer onto the target `CTabBar`, then uses `tabIndexAt` and the hovered `tabRect`'s midpoint to choose before/after. **`tabIndexAt` may return -1 in gaps or blank space; the current fallback appends at the end.** That is a known boundary, not a promise of free placement between tabs. A precise insertion indicator/position scheme must change hit testing, insertion index, and painting together, and update the Chinese and English README wording.
- `pinMainWindowToTab(source, target)` first hides the source, then repeatedly takes `widget(0)`, finds its `CTabPanel`, calls `removeWidget(wrapper)`, sets CEF's host info to tab, and calls `target->attachEditor(panel, insert_pos)`, incrementing the position. All tabs keep their source order. For each successful panel, send `window:features` and the target window's `uiTheme`. Do not delete the wrapper before finding its panel, and do not collapse `insert_pos` to `-1` and lose the drop position.
- Failure handling: if an `attachEditor` call fails, only the **currently failing panel** is reattached to the source and the source is shown again. Previously moved panels are not rolled back — this is not a transaction. If true atomic rollback is ever required, design an inverse operation for tabs added to the target without creating two hosts for one CEF view; do not simply loop and attach again.
- After success, raise the target and focus it later using a `QPointer<CMainWindow>` guard around `QTimer::singleShot(100, ...)`. Close an emptied source with `QTimer::singleShot(0, source->close())`, never synchronous `delete source` inside the move loop, which can tear down the Qt signal stack or state still in use. If the source still has documents (including after a partial failure), show it again; do not hide or close it unconditionally.
- `Drop` still contains the `CEditorWindow` → `pinWindowToTab()` legacy branch. When refactoring merge, do not rewrite only the `CMainWindow` branch and break/remove the legacy branch; exit checks still consider `m_vecEditors`.

**5. Closing and exit: queues, asynchronous CEF confirmation, and ordering**

- `CMainWindow::closeEvent()` must not directly delete the window or `accept()`: it enqueues `{CLOSE_QUEUE_WIN_TYPE_MAIN, size_t(this)}` in `closeQueue` and calls `ignore()`. `onQueueCloseWindow()` resolves the **actual clicked window** via `mainWindowForHandle(t.handle)` and calls that window's `close()`. Bypassing the queue breaks mutual exclusion/reentrancy protection with legacy editor-window closing and can confuse `launchAppClose()` about remaining windows.
- `CMainWindow::close()` first sets `m_isCloseAll=true`. An empty window hides and emits `aboutToClose`; a multi-document window may first ask “More than one document is open. Close the window anyway?” depending on user settings. It then walks tabs **from the end backward**, skipping closed/processed ones and calling `trySaveDocument()` on the rest. Cancel must call `AscAppManager::cancelClose()` and return immediately; later tabs must not be touched. Already closed tabs are not restored by a later Cancel — that is the actual asynchronous semantics, not an atomic close-all. Do not describe it to users as all-or-nothing.
- When one tab is finally allowed to close, `onEditorAllowedClose(uid)` finds it only inside that `CMainWindow`, removes the wrapper, calls `deleteLater()`, removes the tab-bar item, updates title/statistics, and emits `aboutToClose()` only when `m_pTabs->count()==0 && m_isCloseAll`. **Closing the last ordinary tab must not trigger whole-window close or process exit.** Missing the `m_isCloseAll` check or forgetting the tab-bar removal causes ghost tabs/index drift.
- `onMainWindowClose()` takes the actual main window from `sender()`, unregisters it, and calls `deleteLater()`. Only when `mainWindows().empty() && m_vecEditors.empty()` does it call `launchAppClose()`; otherwise it logs the remaining count and keeps running. Do not turn it into “closing any window exits the app,” and never use `mainWindow()` to delete a different window by mistake.
- Exit remains a known risk: historical records show access violation `0xc0000005` when closing the last main window and `0xe06d7363` during window closing/tab switching, with no dump/call stack. Later normal exits did not reproduce reliably, so treat it as unresolved. `launchAppClose()` may emit `aboutToQuit` and asynchronously run `QTimer::singleShot(0, DestroyCefView(-1))`. Before changing destruction order of windows or CEF views, test: close the first window while keeping a second; close a non-first window; cancel an unsaved document; multi-tab first and secondary windows; last-window exit. Prefer reproducing with symbols/dumps; one successful exit is not proof of a fix.
- This path is full of `deleteLater()`, `PROCESSEVENTS()`, asynchronous CEF callbacks, and `closeQueue`. Before touching `sender`, tabs, or panels in close/closed callbacks, confirm the objects still exist. Do not add synchronous `delete` of a main window or view.

**6. Themes, window state, and host registration**

- Each window's theme is held in `CMainWindow::uiTheme`. Tear-off inherits the source window; on merge, each moved panel receives the target's `uitheme:changed`, and `window:features` must also update it to tab mode. Do not broadcast theme changes to every window as a “simplification”; that destroys per-window themes.
- Known unresolved issue: the global `CThemes` singleton still remembers the last switched theme, so newly created documents inside a window can inherit the wrong theme. That is separate from host migration during tear-off/merge. If themes are refactored later, preserve per-window semantics and separately retest new-document creation.
- In the current code, `CDocumentManager::bindHost(window)` reconciles registrations after moving tabs, tab reorder/swap, and tab-count changes. A new move path that omits it can make `[DM]` records stale or diagnostics report the wrong host. Entries reference panels/hosts as raw values; deleting a panel must reach `unregisterDocument`. Treat the manager as diagnostics, never as the sole basis for lifecycle decisions.
- Per-window state (geometry, theme, start page, tab settings) follows `CMainWindow`. Before moving/reading state through a global singleton, ask whether it belongs to the document or the window: editing state belongs to `CTabPanel`/the CEF view; decoration belongs to `CMainWindow`.

**7. How to test changes, and which log lines to read**

- Multi-window behavior lives entirely in the C++/Qt shell. Changing front-end JS or only replacing compiled artifacts under `app/` cannot fix these bugs. Change desktop-apps sources in upstream tree, refresh the `patches/` mirror, rebuild, and republish following the general maintenance workflow below. There is no automated UI drag test; install/launch smoke tests do not cover drag regression.
- Manually cover at least: Windows 10/11 x64; single-tab and 2/3/4+-tab windows; tearing out first, middle, and last tabs; maximized/restored/normal source windows; different light/dark themes in source and target; resting a window over a target tab bar for about 200ms, releasing early, dropping on left/right halves and gaps/end; different DPI or multiple monitors; four or more consecutive tear-off+merge cycles; multi-tab source inserted as a group in the right order; moving merged tabs back; immediately editing a merged document. Separately test closing: Cancel on an unsaved prompt; Cancel during multi-tab whole-window close; closing the first while keeping a second; closing the last to exit; legacy `CEditorWindow` still works.
- Relevant markers in the runtime `oo-log.txt`: `[TAB] undock`, `[MW] undock ignored/…`, `[DROP] validate/matched/covered/callback merge/merge result`, `[DM]` (host mismatches/registration), `[CLOSE] queue main window / main window aboutToClose / closed, remaining / last main window closed -> quit`, and `[CRASH]`. For a black window, first check whether the tab bar and page stack stayed in the same order around `[TAB]`/`[DROP]`, then look for new code that processes synchronous events or deletes objects early.
- Incident history (around 2026-12-17): after repeated real drags, tabs went out of order and windows turned black. Root causes included optimized Release placing the moved tab back at its old slot over a neighboring tab, and `CTabBar` reentrancy during synchronous undock using the wrong index. Fixes are in the current patches, but manual retesting is not closed and the old exit crashes still lack stacks. After touching this area, update `VALIDATION.md` with the actual scope of manual testing; do not write simply “verified.”

### Modifying the Desktop Shell or Front End

1. In the corresponding upstream sub-repository (desktop-apps, desktop-sdk, sdkjs, web-apps), restore the development environment in the upstream way and apply `patches/` and `patches/nested/*.patch`.
2. Modify and compile: the Desktop shell requires the full upstream Windows MSVC/Qt/CEF build environment to produce `DesktopEditors.exe` and the related DLLs; sdkjs/web-apps use the upstream grunt/packaging flow to produce the bundles under `editors\sdkjs` and `editors\web-apps`.
3. Sync the latest changes back to the `patches/` mirror (include newly added files too), regenerate the nested patches, and update `patches/UPSTREAM.md` if the baseline changes.
4. Reassemble the clean runtime with `stage_runtime.ps1`, run `release.ps1` plus the two verification scripts, and verify the corresponding interactions on a real desktop.

### Modifying the "Other Tools" Utilities

The auditable source mirrors in the public repository are under `patches\extra-tools\*.py` (the front-end patch mirror is `patches\web-apps\apps\api\documents\oo_extra_ui.js`); after assembly the runtime files are `app\DesktopEditors\extra-tools\*.py/*.ps1` and are included in the source zip and runtime. Keep both copies in sync, rebuild the runtime, and verify at least:

- Syntax/imports pass under the bundled Python (the smoke tests and `py_compile` in `verify_release.ps1`);
- The local service can start at `127.0.0.1:47893` and leaves no residue after exit; logs are anonymized;
- The corresponding feature can be triggered from the editor top bar, with readable prompts when WPS/Windows OCR is unavailable;
- Do not upload user documents to external services; AI tools use only model endpoints configured by the user.
- **Local-service authentication contract**: `extra_tools_server.py` must read `api-token.txt` in the same directory at startup (32–128 hexadecimal characters) and fail closed if it is missing or invalid. `/api/health`, `/api/options`, and every action endpoint must validate `X-OO-Tools` using a constant-time comparison and accept only `null` / `file://` page origins (never arbitrary local web pages). Do not restore the old unauthenticated endpoints or the old fixed request header. Before handling any `OPTIONS` / `GET` / `POST`, validate a single `Host` header as well: allow only `127.0.0.1`, `localhost`, and `[::1]`, with the port strictly equal to the actual listening port (omitted only for default port 80). A missing or duplicate header, wrong port, non-canonical port, or foreign host must receive a bare 403 with no CORS or JSON, without reading the body, checking the token, or taking any action. The Host allowlist is defense in depth against DNS rebinding; it must not replace token validation.
- After assembling the runtime, run `pwsh -File tools\set_extra_tools_token.ps1 -RuntimeDir app\DesktopEditors`. It generates or retains `extra-tools\api-token.txt` and `editors\web-apps\apps\api\documents\oo_extra_token.js` only inside the ignored runtime directory and never prints the token; `-Force` rotates it. These two files must never be committed or copied into the source archive; `release.ps1` and `verify_release.ps1` guard against that.
- From the mirror directory, run `python patches\extra-tools\test_extra_tools_auth.py` to confirm the 7 authentication regressions: health requires a token; `null`/`file://` origins are allowed; HTTP origins are rejected even with a valid token; CORS preflight is origin-limited; POST checks the token before any action; a valid token reaches a harmless route; and malformed token files fail closed. Then run `python patches\extra-tools\test_extra_tools_host.py` for the 12 Host regressions: local IPv4 / `localhost` / `[::1]` with the correct port is allowed; default port 80 may be omitted; cross-origin and rebinding hostnames are refused even with a valid token; duplicate, missing, wrong-port, and look-alike hosts are rejected before any action; and the refusal is a bare 403 with no CORS. Both suites together pass all 19 tests. **The token is not an OS sandbox**: it only reduces cross-site and blind-invocation risk and cannot defend against a malicious same-user process that can read the runtime files or access local resources directly.

### Modifying the Installation or Release Scripts

- After modifying `installer\SKYOFFICE.iss`, do at least one trial compile and a full `verify_installer.ps1` run; any new staging-stage files must be added synchronously to the staging manifest of `release.ps1` and the expected items of `verify_release.ps1`.
- `release.ps1` and `verify_release.ps1` are coupled to the file-name conventions: `SKYOFFICE-Setup-<ver>.exe`, `SKYOFFICE-<ver>-win64.zip`, `SKYOFFICE-<ver>-source.zip`, `*.sha256`, `SHA256SUMS.txt`; changing the naming requires updating the verification scripts, README, and CHANGELOG in sync.
- Do not commit `.buildtools/`, `dist/stage/`, or test installation directories into git.

## 7. Release Checklist

- [ ] `git status` is clean, changes are in the target commit, and the tag points to that commit.
- [ ] `app\DesktopEditors` has no logs/temporary files/personal paths/keys; `LICENSE`, `NOTICE`, `THIRD-PARTY-NOTICES.md`, and `licenses\python\` are up to date.
- [ ] `patches/` matches the actual runtime modifications; the baseline in `patches\UPSTREAM.md` is accurate.
- [ ] The source-provision commitment in `SOURCE-OFFER.md` is fulfilled: the Complete Corresponding Source (including the upstream tree and build scripts) or a compliant written offer can be downloaded from the same channel; the current source zip is only a modified mirror and **cannot by itself satisfy the AGPL requirement for Complete Corresponding Source**.
- [ ] Update the version numbers, file names, and known issues in `CHANGELOG.md` and `DOCS`/README; keep the Chinese and English documents (`*.md` and `*.en.md`) in sync, with working language-switch and cross-document links.
- [ ] Run `bootstrap_innosetup.ps1`, `release.ps1`, `verify_release.ps1`, and `verify_installer.ps1` in a clean environment, and write the results into `VALIDATION.md` and `VALIDATION.en.md`.
- [ ] Perform one manual acceptance run on a fresh Windows 10/11 x64 virtual machine (see `VALIDATION.md`): installation wizard, license display, desktop/Start menu launch, opening and saving DOCX/XLSX/PPTX/PDF, eye-care printing, AI tools, local tools, uninstallation, and user-data retention.
- [ ] Upload the installer, portable zip, source zip, two sidecars, and `SHA256SUMS.txt` from `dist`; do not bring test logs or personal files into the release.

## 8. Licensing and Compliance Reminders

- This repository as a whole is released under **AGPL-3.0-only**; the newly added Python scripts, PowerShell tools, installation scripts, and documentation are likewise governed by the AGPL (unless a file explicitly states otherwise).
- Third-party Python packages, Tcl/Tk, and third-party libraries inside the official AI Tools plugins each have their own licenses, detailed in `THIRD-PARTY-NOTICES.md`, `licenses\python\`, and the license files inside the runtime plugin directories; do not remove these notices.
- The copyright notices of upstream ONLYOFFICE and the official plugins must be retained; replacing the branding with SKYOFFICE does not grant upstream trademark authorization, nor may it imply official endorsement.
- Before distributing externally (especially for a fee or as a network service), read `LICENSE` and `SOURCE-OFFER.md` to ensure that the Corresponding Source provision and installation information obligations are met. This document does not constitute legal advice; for commercial or compliance questions, consult a professional lawyer and the upstream rights holders.

---

Last updated: 2026-12-20 (SKYOFFICE 1.0.2)
