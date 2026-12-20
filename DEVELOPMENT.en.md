# SKYOFFICE Development and Build Maintenance Guide

> Language / 语言: **English** | [简体中文](DEVELOPMENT.md)

This document is intended for maintainers who want to reproduce the build, modify the source code, or release a new version. Regular users only need to read [`README.en.md`](README.en.md).

## 1. Sources and Version Baseline

- **Upstream baseline**: ONLYOFFICE Desktop Editors **10.0.0** (Windows x64), including the Desktop Editors desktop shell, the sdkjs editor front end, the web-apps application interface, the desktop-sdk components, and the official AI Tools 3.3.1 / AI Agent plugins.
- **Modified-version identifier**: SKYOFFICE 1.0.2; the root `LICENSE` is AGPLv3, and upstream copyright notices and third-party licenses are retained in the corresponding components.
- **Trademark distinction**: SKYOFFICE is the name of the modified version; the brand wordmark and icons in the product interface have been replaced. The upstream "ONLYOFFICE" attribution, copyright notices, and license texts are not removed as a result of the renaming. There is no affiliation with or endorsement by official ONLYOFFICE or WPS.
- **Patch mirror**: `patches/` stores source/resource files modified or added relative to upstream (41 in desktop-apps, 3 in desktop-sdk, 4 in sdkjs, 14 in web-apps). `patches/nested/*.patch` are supplementary patches for binary or nested resource differences, and `patches/UPSTREAM.md` records the baseline provenance. **The mirror contains only the modified files, not the complete upstream source tree**; see `SOURCE-OFFER.md` for how the Complete Corresponding Source is provided.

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
├─ patches/                  Mirror of files modified relative to upstream and nested patches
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
- **desktop-sdk (3 files)**: `ChromiumBasedEditors/lib/src/cefview.cpp`, `lib/qt_wrapper/src/qcefview.cpp`, `lib/include/cefview.h`, mainly concerning PDF/CEF views and native tabs and layout.
- **sdkjs (4 files)**: `word/api.js`, `word/Drawing/DrawingDocument.js`, `word/Drawing/HtmlPage.js`, `common/Drawings/CommonController.js`, providing the eye-care page and temporary white background for printing/exporting in the text editor.
- **web-apps (14 files)**: `apps/common/main/lib/controller/Themes.js`, `util/utils.js`, `resources/themes/theme-wps*.json`, `themes.json`; `documenteditor/.../ViewTab.js`, etc.; styles/entry points for `spreadsheeteditor`, `presentationeditor`, and `pdfeditor`; `apps/api/documents/index.html`, `oo_extra_ui.js`, `oo_extras.js` (local-tools top bar and start-page scripts).
- **Custom runtime additions** (not from upstream; source located inside `app/DesktopEditors/` and included in the source zip):
  - `SKYOFFICE.bat` and `extra-tools\launch.cmd`;
  - `extra-tools\extra_tools_server.py`, `extra_tools.py`: the local HTTP service and tool implementations for the local AI/export/OCR/PDF tools;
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
| `tools\collect_diag.ps1` | Collect troubleshooting information into a specified directory | `pwsh -File tools\collect_diag.ps1 -OutputDir D:\diag` |

All scripts require **PowerShell 7+**. `.buildtools/` is ignored by git and only stores build tools downloaded locally (Inno Setup); it is not included in release artifacts.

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

1. **Pre-check**: confirm the version format, that key runtime files and documents are complete, that `vendor\vc-runtime\manifest.json` and its 12 official 14.44.35211.0 x64 DLLs match both the vendored copies and the staged app-local copies, that the runtime has no prohibited residue (`__pycache__`, historical logs/probes, `*.pyc/*.pyo/*.bak`, `*.prev-*`, `extra-tools\logs`), that the patch mirror has at least 62 modified files, that license materials and the installation script exist, and that `ISCC.exe` is available; read the git commit/tag/dirty state and write it into the manifest. The script itself does not abort on a dirty working tree, but a formal release must be committed and tagged first, and `verify_release.ps1` rejects a dirty manifest by default.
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
6. If a source package with the same name exists, verify its hash, manifest, key entries (including `DEVELOPMENT.md`, `installer/`, all tool scripts and `tools\sanitize_binaries.py`), and commit consistency, and run the same privacy scan over project-authored text inside the source archive;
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

## 6. Common Maintenance Tasks

### Modifying the Desktop Shell or Front End

1. In the corresponding upstream sub-repository (desktop-apps, desktop-sdk, sdkjs, web-apps), restore the development environment in the upstream way and apply `patches/` and `patches/nested/*.patch`.
2. Modify and compile: the Desktop shell requires the full upstream Windows MSVC/Qt/CEF build environment to produce `DesktopEditors.exe` and the related DLLs; sdkjs/web-apps use the upstream grunt/packaging flow to produce the bundles under `editors\sdkjs` and `editors\web-apps`.
3. Sync the latest changes back to the `patches/` mirror (include newly added files too), regenerate the nested patches, and update `patches/UPSTREAM.md` if the baseline changes.
4. Reassemble the clean runtime with `stage_runtime.ps1`, run `release.ps1` plus the two verification scripts, and verify the corresponding interactions on a real desktop.

### Modifying the "Other Tools" Utilities

The source is in `app\DesktopEditors\extra-tools\*.py/*.ps1` (and is included in the source zip and runtime). After modification, verify at least:

- Syntax/imports pass under the bundled Python (the smoke tests and `py_compile` in `verify_release.ps1`);
- The local service can start at `127.0.0.1:47893` and leaves no residue after exit; logs are anonymized;
- The corresponding feature can be triggered from the editor top bar, with readable prompts when WPS/Windows OCR is unavailable;
- Do not upload user documents to external services; AI tools use only model endpoints configured by the user.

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
