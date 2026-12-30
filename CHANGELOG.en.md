# Changelog

> Language / 语言: **English** | [简体中文](CHANGELOG.md)

## 1.1.0 — Unreleased (CEF 138 development build)

> Only the `patches/` source mirror and development-machine validation are updated; the public Release is still 1.0.3. The 1.1.0 release will follow full regression, release-script adaptation, and packaging.

### Kernel upgrade

- CEF `109.1.18` / Chromium `109.0.5414.120` upgraded to CEF `138.0.33` / Chromium `138.0.7204.169`: adapted string FrameId, V8 sandbox, `root_cache_path`, and related APIs; Windows hosts without a usable GPU (software rendering / compatibility self-relaunch switches), standard-handle compatibility (missing/invalid/non-inheritable stdin/stdout/stderr replaced with an inheritable `NUL` handle), and Chrome session-restore cleanup before startup.
- Desktop shell rebuilt together with `ascdocumentscore.dll`, `qtascdocumentscore.dll`, and `editors_helper.exe`; the runtime adds `bootstrap*.exe`, `dxcompiler.dll`, `dxil.dll`, `v8_context_snapshot.bin` and removes the old `snapshot_blob.bin`.

### Fixes

- Clicking File after printing no longer stays on the print panel: `Print.js` in five editors (document / spreadsheet / presentation / pdf / visio) clears the `printpreview` memory in `FileMenu.active` when the print panel is hidden.
- The bottom-left page indicator updates while scrolling: `sdkjs` emits `asc_onCurrentVisiblePage` from `OnCalculatePagesPlace` when the visible page changes; `Statusbar.js` listens and updates the label, and the Go-to-Page input defaults to the visible page.
- Taskbar/window preview icons now distinguish file types: doc/docx blue W, xls/xlsx green X, ppt/pptx red P, pdf/PDF form red PDF; updated when switching tabs.
- Explorer file icons: fixed portable/self-use `<ext>_auto_file` ProgIDs missing `DefaultIcon`, which fell back to the main application icon (doc 11 / docx 7 / xls 22 / xlsx 10 / ppt 1 / pptx 9 / pdf 5). `tools\fix_explorer_icons.py` locates the current install/runtime directory and fills in `DefaultIcon`; it only edits the auto_file keys under `HKCU\Software\Classes` and does not change UserChoice/default programs.

### Validation and boundaries

- On the development machine, the CEF 138 self-use copy has been verified for startup, printing, page indicator, window icons, and Explorer icons. Release-script adaptation for the CEF 138 file list, evaluation of `converter` and other companion binaries, full functional regression, and a clean Windows 10/11 VM acceptance are still pending. **1.1.0 installer/portable/source archives have not been generated yet.**

## 1.0.3 — 2026-12-29 (Security hardening release)

### Security and authentication

- The "Other tools" local service now uses a random per-deployment token: the installer (before it finishes) and the portable `SKYOFFICE.bat` launcher (on first run) execute `extra-tools\provision_token.py` to create `extra-tools\api-token.txt` and `editors\web-apps\apps\api\documents\oo_extra_token.js` for that deployment. The installer, portable zip, and source zip **contain neither token file**; upgrades and repeated launches keep an existing valid token and regenerate it only when missing or invalid.
- `extra_tools_server.py`: at startup it reads `api-token.txt` (32–128 hexadecimal characters) in the same directory and fails closed when it is missing or malformed. `/api/health`, `/api/options`, and every action endpoint require the `X-OO-Tools` request header with a constant-time token comparison; the legacy fixed `extra-tools` header is no longer valid. Responses accept only `null` / `file://` page origins; other web origins are rejected even when they carry the token.
- `extra_tools_server.py` validates a single `Host` header before handling any `OPTIONS` / `GET` / `POST`: only `127.0.0.1`, `localhost`, and `[::1]` are allowed, with the port strictly equal to the actual listening port (omitted only for default port 80). A missing or duplicate header, a wrong or non-canonical port, or a foreign host receives a bare 403 with no CORS or JSON, without reading the body, checking the token, or taking any action. This allowlist is defense in depth against DNS rebinding; it does not replace token validation or an OS sandbox.
- `oo_extra_ui.js`: reads `window.__OO_EXTRA_TOKEN__` from the runtime-generated `oo_extra_token.js` and attaches the authentication header automatically; when the token is missing it shows a readable message instead of polling without end.
- **Security boundary**: the deployment token blocks cross-site requests and blind invocation; it is **not an OS sandbox**. A malicious process running as the same user can still read the runtime token or operate on local files directly. Keep the service bound to loopback only, do not port-forward it, and do not use it on untrusted shared machines.

### Added and changed

- Added the runtime token provisioning script `extra-tools\provision_token.py` (auditable mirror `patches\extra-tools\provision_token.py`): idempotent, never prints the token, standard library only. `tools\stage_runtime.ps1` and `tools\release.ps1` exclude the token files while staging; `tools\verify_release.ps1` rejects archives that contain a token file and requires the provisioning script; `tools\verify_installer.ps1` checks that installation provisioned the token, that both files match, and that neither was shipped in the manifest.
- Kept `tools\set_extra_tools_token.ps1` for maintainers to provision or rotate a development runtime token. Added self-written source mirrors under `patches\extra-tools\` (`extra_tools_server.py`, `extra_tools.py`, `provision_token.py`) and the `test_extra_tools_auth.py` (7 tests) and `test_extra_tools_host.py` (12 tests) regression suites, 19 tests passing in total.
- Added the optional crash-dump diagnostic script `tools\enable_crash_dumps.ps1`: from an elevated shell it configures Windows Error Reporting LocalDumps for `DesktopEditors.exe` / `editors.exe`, writing Mini dumps by default to `%LOCALAPPDATA%\SKYOFFICE\crash-dumps`. `-Action Status` is a read-only check; `-Action Disable` restores the values captured before first use. It writes only the two image keys under HKLM, leaves other images' configuration and existing dumps alone. **Dumps may contain private data or tokens: analyze them locally and never commit or publish them directly.** It is a troubleshooting aid, not a crash fix, and does not guarantee coverage of every exit path. It ships in the 1.0.3 source package (`tools\*.ps1`), not in the installer or portable package. See section 5.6 of `DEVELOPMENT.en.md`.
- Added the isolated regression test `tools\tests\test_enable_crash_dumps.ps1` (50 assertions, passing in both PowerShell 7 and Windows PowerShell 5.1; temporary HKCU keys only, never real WER configuration; kept in the repository, not in the source package).
- Version bumped to **1.0.3**. Artifacts are `SKYOFFICE-Setup-1.0.3.exe`, `SKYOFFICE-1.0.3-win64.zip`, `SKYOFFICE-1.0.3-source.zip`, matching `.sha256` files, and `SHA256SUMS.txt`; 1.0.2 has been superseded.
- Application features are the same as 1.0.2 (app-local VC++ runtime, WPS-style shell, multi-window tabs, eye-comfort reading, bundled AI tools, and "Other tools").

## 1.0.2 — 2026-12-20 (Security rebuild; superseded by 1.0.3)

### Security and privacy

- Removed leftover build-machine user-directory paths, Windows account names, and host names from public documentation, validation records, and bundled notes.
- Added `tools\sanitize_binaries.py`. It processes only the four converter binaries compiled from this project's sources: `converter\DjVuFile.dll`, `converter\icuuc74.dll`, `converter\ooxmlsignature.dll`, and `converter\x2t.exe`. Absolute source paths under the build machine's user profile are redacted in place to the equal-length generic path `C:\build\skyoffice\src\…` (NUL-padded, with file size and offsets unchanged). Microsoft-signed VC++ runtime files and other signed third-party components are not rewritten.
- `tools\stage_runtime.ps1` and `tools\release.ps1` now run the sanitizer on the staged copy before hashing or packaging. `tools\verify_release.ps1` rechecks release documents, custom scripts, runtime reports, source-archive text, and the four self-built binaries in both narrow and wide character encodings. Machine and account markers are read from the environment at run time and are never embedded in the public script.
- Rebuilt the public Git history so it starts from a sanitized root commit and no longer carries private remnants in old commits. Old release artifacts and tags were withdrawn and removed. **Neither 1.0.0 nor 1.0.1 should be used or mirrored; the older entries below are retained only as a security-audit record.**

### Changed

- Version bumped to **1.0.2**. Artifacts are `SKYOFFICE-Setup-1.0.2.exe`, `SKYOFFICE-1.0.2-win64.zip`, `SKYOFFICE-1.0.2-source.zip`, matching `.sha256` files, and `SHA256SUMS.txt`. Checksums for older artifacts no longer apply.
- Application features are the same as 1.0.1, including the app-local VC++ runtime: installation needs no administrator rights, system-wide runtime, or online download.
- Clean Windows 10 x64 virtual-machine validation, the actual download/launch result, and remaining manual checks are documented in `VALIDATION.md` / `VALIDATION.en.md`.

## 1.0.1 — 2026-12-20 (Installer runtime fix) — WITHDRAWN

### Fixed

- Fixed `DesktopEditors.exe` failing to start after installation on a clean Windows 10/11 x64 machine without a separate VC++ runtime, reporting missing `MSVCP140.dll`, `VCRUNTIME140.dll`, and related files. Both the installer and portable archive now place the 12 unmodified runtime DLLs of Microsoft's official **Visual C++ 2015–2022 Redistributable (x64) 14.44.35211.0** next to `DesktopEditors.exe` for app-local loading. End users need no administrator rights, internet access, or separate VC++ runtime installation; the bundled copies do not write to system directories or the registry and do not overwrite a newer system runtime.

### Changed

- `tools\stage_runtime.ps1` copies and validates the official x64 runtime from repository `vendor\vc-runtime\x64`; `tools\release.ps1` verifies the version, file list, sizes, and SHA-256 values before packaging and refuses to build if any DLL is missing or stale; `tools\verify_release.ps1` and `tools\verify_installer.ps1` recheck hashes, versions, and Microsoft signatures of the bundled copies.
- Added `vendor\vc-runtime\`: source hash and extraction notes for Microsoft's official `vc_redist.x64.exe`, the [official runtime license](vendor/vc-runtime/LICENSE.rtf), [file manifest](vendor/vc-runtime/manifest.json), and 12 DLLs. License and attribution are also recorded in `THIRD-PARTY-NOTICES.md` / `THIRD-PARTY-NOTICES.en.md`.
- The release version was **1.0.1**, with artifacts named `SKYOFFICE-Setup-1.0.1.exe`, `SKYOFFICE-1.0.1-win64.zip`, and `SKYOFFICE-1.0.1-source.zip`. **That version was withdrawn because release documentation and self-built binaries still contained build-machine paths; it is superseded by 1.0.2.** The former `v1.0.0` commit, tag, and release artifacts are likewise no longer public.

### Known Issues

> This records only the state of the **withdrawn 1.0.1** at that time; it is not the current issue list. For current status see "Fixed and Hardened / Known Issues and Limitations" in the README. Later fixes and main-branch hardening are listed under the 1.0.3 entry at the top of this file.

- This patch only fixes packaging and installation of the bundled runtime; the application features and known issues listed under 1.0.0 are unchanged. The application itself is still not code-signed, and the complete Corresponding Source archive and public hosting channel remain outstanding; see `SOURCE-OFFER.md`.

## 1.0.0 — 2026-12-20 (First Public Candidate) — WITHDRAWN

Built and packaged from the upstream records of ONLYOFFICE Desktop Editors 10.0.0.

### Added

- **Chinese installer**: `SKYOFFICE-Setup-1.0.0.exe` (Inno Setup 6.7.4), per-user installation requiring no administrator rights, installed by default to `%LOCALAPPDATA%\Programs\SKYOFFICE`; displays the AGPLv3 license before installation, creates Start menu and optional desktop shortcuts (working directory set to the installation directory), and ships with Simplified Chinese install/uninstall interfaces and silent uninstall. The installer itself contains no online downloads, services, file associations, or bundled software; uninstalling preserves user data in `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors`.
- **Installer build and verification tools**: `installer\SKYOFFICE.iss`, `installer\ChineseSimplified.isl`, `tools\bootstrap_innosetup.ps1` (fetches Inno Setup at a pinned version and SHA-256), `tools\verify_installer.ps1` (real silent installation, shortcut/registry checks, per-file hashes, launch, silent uninstall, and cleanup verification; isolated acceptance testing using the separate test group `SKYOFFICE-Verify` and the `_is1` uninstall key).
- **Layered user and maintenance documentation**: `README.md` revised for end-user install/uninstall/privacy/known issues/licensing information; `DEVELOPMENT.md` added to describe repository structure, scope of changes, runtime assembly, tool scripts, release process, and maintenance checklist.
- **English documentation**: added complete English editions (`*.en.md`) of `README.md`, `DEVELOPMENT.md`, `CHANGELOG.md`, `SOURCE-OFFER.md`, `THIRD-PARTY-NOTICES.md`, and `VALIDATION.md`, with language-switch links at the top of each document; both languages ship in the portable archive, installer, and source archive.
- **WPS-style appearance**: added WPS light/dark themes (`theme-wps.json`, `theme-wps-dark.json`), unifying the native title bar, tab bar, and web editor color scheme.
- **Native tab bar enhancements**: supports single-row/two-row and left-aligned/centered layouts; height, width range, font size, and text color can be adjusted via `app\DesktopEditors\tabbar.conf`; supports dragging tabs out into separate windows and merging them (see Known Issues for boundary issues).
- **Eye-care green (text editor)**: eye-care green page canvas plus glow/vignette/1px hairline; printing or exporting to PDF automatically temporarily switches back to a white background and restores it afterward; spreadsheets, presentations, and PDFs do not offer page eye-care.
- **Custom start page and blank templates**: create new text/spreadsheet/presentation/PDF documents, open local files, recent documents; bilingual Chinese and English support.
- **Built-in official AI tools**: AI Tools 3.3.1, AI Agent, and aitools-bridge (taken from official addon 10.0.0.169); **no API Key is included** — you must configure your own model service.
- **Top bar "Other tools / 其余功能"**: embedded panel plus local tool service (`127.0.0.1:47893`), providing local tools such as export to image/PDF, output conversion (txt), image-to-text (OCR), text capture from screenshots, scan-style PDF, image-to-PDF, and PDF merge/split; the entry is shown only in the text/spreadsheet/presentation editors, not in PDF.
- **Bundled portable Python 3.12.14**: includes `tkinter`, Pillow, pypdf, python-docx, python-pptx, openpyxl, lxml, XlsxWriter, et_xmlfile, typing_extensions, etc., with no system Python required.
- **New license, source, and compliance documents**: `LICENSE`, `NOTICE`, `THIRD-PARTY-NOTICES.md`, `SOURCE-OFFER.md`, `VALIDATION.md`, `patches/` mirror of modified files, `patches/UPSTREAM.md`.
- **Release and maintenance tools**: `tools\stage_runtime.ps1` (generates a clean runtime), `tools\release.ps1` (packages the portable zip, installer, source archive, manifest, and checksums), `tools\verify_release.ps1` (self-checks portable/installer/source archive extraction), `tools\verify_installer.ps1` (real install/uninstall acceptance), `tools\collect_diag.ps1` (optional diagnostic bundle).
- **Portable launcher**: root-level `SKYOFFICE.bat` launches via relative paths, with no dependency on any development machine directory.

### Changed

- Product display name, window wordmark, and icon resources renamed to SKYOFFICE; redrew 3 SVG and 8 PNG logos; upstream copyright and official website links preserved.
- The branding rename affects only UI display and resources; the **user data directory `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors` was not modified** and is shared with the original version. For isolation, use a separate Windows account or move/back up that directory before launching.
- Release filenames standardized to `SKYOFFICE-1.0.0-win64.zip`, `SKYOFFICE-Setup-1.0.0.exe`, `SKYOFFICE-1.0.0-source.zip`, each with a `.sha256` sidecar, and `SHA256SUMS.txt` generated; the source archive now includes `DEVELOPMENT.md`, `installer/`, all release/verification scripts, and `BUILD-MANIFEST.json`.
- PDF routing reverted to the official implementation: real PDFs use the official `pdfeditor` (`doctype=pdf&isForm=false`), newly created PDFs use the official form editor (`doctype=pdf&isForm=true&filetype=pdf`); the experimental custom PDF routing/page colors/eye-care were withdrawn.
- Runtime details for the toolbar/theme/printing/logging: added `[PRINT]` diagnostic logging and `oo-log.txt` (enabled by default, disabled with `OO_LOG=0`); tool service logs are in `logs\extra-tools.log`.
- `updatesvc.exe` renamed to `updatesvc.exe.disabled`, disabling the official automatic update to prevent reverting to the official version.
- Print failure issue: the root cause was that `StartDoc` of `QPrinter::begin` returned error 183 when the runtime is located in a directory with a sandbox ACL; the clean build is distributed as a standalone folder and works when extracted to any ordinary writable directory. When it fails, the UI displays `Failed to start printing (error N).`.

### Removed / Cleaned Up

- Release runtime stripped of development logs, old exe backups (`*.bak`, `*.prev-*`), probe files, `__pycache__`, `.pyc`; no user data, personal paths, or any API Key included.
- Bundled Python trimmed of include/libs/Scripts, test, idlelib, ensurepip, venv, pydoc_data, turtledemo, pip, numpy, pandas, dateutil, six, tzdata, and other non-runtime-essential content to reduce size.

### Known Issues (inherited from the development build, not fixed in this cleanup)

> This is only a historical audit snapshot of the **withdrawn 1.0.0/1.0.1**. Problems such as swapped tabs or black windows during tab dragging were fixed later; do not treat this section as the current defect list. For current status see "Fixed and Hardened / Known Issues and Limitations" in the README.

- Newly created documents occasionally inherit the wrong theme color.
- Boundary behavior of dragging out/dragging back/merging tabs still needs more real-world retesting; the cause of occasional stackless crashes on exit in the old build has not been identified.
- Some interactions on the start page/recent documents (opening local files, recent documents, closing the last document to return to the start page) are incomplete.
- Some "Other tools" utilities are MVPs: they depend on local WPS COM, Windows OCR language packs, and `Windows.Data.Pdf`; batch processing, layout-preserving OCR, full photo scanning, screen recording, translation, etc. are not yet covered.
- No code signing; full clean Windows VM/GUI end-to-end testing was not completed in this round, see `VALIDATION.md`.
- Complete corresponding source archive and public hosting channel are not yet in place, see `SOURCE-OFFER.md`.
