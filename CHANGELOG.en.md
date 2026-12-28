# Changelog

> Language / 语言: **English** | [简体中文](CHANGELOG.md)

## Unreleased — compile-time gate for CEF debugging entry points (repository main only)

> The changes below exist only on the public repository main branch. They are **not included in the current 1.0.2 installer, portable archive, source archive, or tag**, and no release artifact or checksum has been rebuilt. This is hardening for the next desktop-source build; it reaches a binary only after CEF/the desktop shell is recompiled and packaged.

- Added the compile-time switch `OO_ENABLE_DEVTOOLS`, default `0`. The debug-only DevTools context-menu item and `F12` DevTools opener in `cefview.cpp`, together with the `--remote-debugging-port=8080` switch appended in debugging mode by `cefwrapper/client_app.h`, are now controlled by the same switch. A normal release build that does not define the macro omits all three debug entry points from the compiled code. Explicitly building with `-DOO_ENABLE_DEVTOOLS=1` retains the original debugging capabilities for a maintainer's local diagnosis. Non-entry behavior such as `file://` loading, closing DevTools on navigation, and `DebugMode` in the user agent is unchanged.
- Corrected risk assessment: in the same SDK, `GetDebugInfoSupport()` defaults to `false` and becomes true only when `--ascdesktop-support-debug-info` is passed explicitly on the command line or `ascdesktop-support-debug-info-keep=1` is set in `settings.xml`. A default release therefore does not enable the DevTools menu, `F12`, or the debugging port at all; this change is **defense in depth**, not a fix for an always-open default entry point. Gating only the two UI sites in `cefview.cpp`, as an earlier draft did, would still leave the debugging-mode remote port; this change gates it as well.
- Added the public self-written test `tools\test_devtools_gate.py` (no external dependencies). It checks that release builds omit the debug entry points and port literal, that explicit opt-in restores them, and that mirrors match the actual sources. Its 33 assertions using the built-in condition evaluator and 35 assertions using real MSVC preprocessing both pass; control runs against the unchanged original and a `cefview.cpp`-only variant are rejected. A full build and GUI acceptance have not yet been run; boundaries and usage are in section 5.7 of `DEVELOPMENT.en.md`.

## Unreleased — optional crash-dump diagnostic helper (repository main only)

> The addition below exists only on the public repository main branch and is **not included in the current 1.0.2 installer, portable archive, source archive, or tag**. It is a troubleshooting tool for exit crashes, not a crash fix.

- Added `tools\enable_crash_dumps.ps1`: from an elevated PowerShell it configures Windows Error Reporting LocalDumps for `DesktopEditors.exe` / `editors.exe`, writing Mini dumps by default to `%LOCALAPPDATA%\SKYOFFICE\crash-dumps`. `-Action Status` is a read-only check; `-Action Disable` restores the original values, registry types, and absence state captured before first use. It writes only the two image keys under HKLM, leaves other images' configuration and existing dumps alone. Dumps may contain private data or tokens: analyze them locally and never commit or publish them directly. See section 5.6 of `DEVELOPMENT.en.md`.
- Added the isolated regression test `tools\tests\test_enable_crash_dumps.ps1` (50 assertions, passing in both PowerShell 7 and Windows PowerShell 5.1; temporary HKCU keys only, never real WER configuration).

## Unreleased — minimal authentication hardening for the local tools service (repository main only)

> The changes below exist only on the public repository main branch. They are **not included in the current 1.0.2 installer, portable archive, source archive, or tag**, and those artifacts and checksums have not been rebuilt. Until a new release is cut, the 1.0.2 installation/usage notes and known limitations remain as stated for 1.0.2.

- `extra_tools_server.py`: at startup it reads a 32–128 character hexadecimal random token from `api-token.txt` in the same runtime directory; a missing or malformed file makes startup fail closed. `/api/health`, `/api/options`, and every action endpoint require the `X-OO-Tools` request header, with the token compared in constant time; the legacy fixed `extra-tools` header is no longer valid. Responses echo only a `null` or `file://` origin and reject other web origins even when a request carries the token.
- `oo_extra_ui.js`: reads `window.__OO_EXTRA_TOKEN__` from the runtime-generated `oo_extra_token.js` and attaches the authentication header automatically; when the token is missing it shows a readable message instead of polling without end. The generated token files/script are written only into the ignored runtime directory, never committed, and never placed in the source archive.
- Added `tools\set_extra_tools_token.ps1` to generate or retain a valid token for a given `-RuntimeDir` and synchronize the front-end runtime script. `tools\release.ps1` excludes the token from the source archive, and `tools\verify_release.ps1` reports an error if a token file appears in that archive.
- Added public self-written source mirrors under `patches\extra-tools\` and the `test_extra_tools_auth.py` (7 tests) and `test_extra_tools_host.py` (12 tests) regression suites, 19 tests passing in total.
- `extra_tools_server.py` now validates a single `Host` header before reading a request body, checking the token, or taking any action in `OPTIONS` / `GET` / `POST`. It allows only `127.0.0.1`, `localhost`, and `[::1]`, with the port strictly equal to the actual listening port (omitted only for the default port 80). A missing or duplicate header, a wrong or non-canonical port, or a foreign hostname receives a bare 403 with no CORS or JSON. This allowlist is defense in depth against DNS-rebinding-style browser bypasses; it does not replace token validation or an OS sandbox.
- **Security boundary**: the deployment token blocks cross-site requests and blind invocation; it is not an OS sandbox. A malicious process running as the same user can still read the runtime token or operate on local files directly. Keep the service bound to loopback only, do not port-forward it, and do not use it on untrusted shared machines.

## 1.0.2 — 2026-12-20 (Security rebuild; the only current release)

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

> This records only the state of the **withdrawn 1.0.1** at that time; it is not the current issue list. For current status see "Fixed and Hardened / Known Issues and Limitations" in the README. Later fixes and main-branch hardening are listed under the Unreleased entries at the top of this file.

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
