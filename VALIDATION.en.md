# Validation Record

> Language / 语言: **English** | [简体中文](VALIDATION.md)

> Status: **SKYOFFICE 1.0.3 (security hardening release) is the current version.** The top of this record contains the automated acceptance results for 1.0.3; sections 1–4 are retained as the historical acceptance facts for the published 1.0.2 and are not rewritten. Final SHA-256 values are governed by `SHA256SUMS.txt`, the individual `.sha256` sidecars, and the generated `VERIFY-REPORT*.md` on the Release page; this document does not embed hashes that change with packaging.

> In development: `patches/` already contains the next version 1.1.0 (CEF 138 development build) changes; see §0.1 below for development-machine validation. The public Release is still 1.0.3, and 1.1.0 artifacts have not been packaged yet.

## 0.1 1.1.0 Development Validation (unreleased, 2026-12-30)

| Item | How it was run | Actual result |
| --- | --- | --- |
| CEF 138 self-use runtime startup | Launched the separate external copy via `启动 ONLYOFFICE.bat` / `启动 ONLYOFFICE（大字号）.bat` | Passed: main window and document tab created normally; fixed no-GPU compatibility self-relaunch and standard handles (missing/invalid/non-inheritable stdin/stdout/stderr replaced with an inheritable `NUL` handle) |
| Printing and File menu | Printed a 26-page document; stubbed `asc_Print` and inspected `FileMenu.active` via CDP | Passed: `EndPaint ok` / `print finished ok=1`; hiding the print panel cleared `printpreview`, and clicking File again returned to the default panel |
| Status-bar page number | Scrolled a 26-page document with the mouse wheel and read the bottom-left label | Passed: page number updated from page 4 to page 10 automatically without clicking |
| Window/taskbar icons | Opened docx / xlsx / pptx / pdf separately and read the dominant color of the 48×48 window icon | Passed: docx blue, xlsx green, pptx red, pdf red; opening a docx tab in the same window switched the icon to blue |
| Explorer file icons | Checked embedded icons in `DesktopEditors.exe` (indexes 5/7/9/10) and fixed `DefaultIcon` for `auto_file` ProgIDs | Passed: embedded icon colors are correct; `doc/docx/xls/xlsx/ppt/pptx/pdf` `auto_file` ProgIDs now have matching `DefaultIcon`; default opening programs (UserChoice) were not changed |
| Still pending | Full functional regression (export/PDF/multi-window tab drag/AI tools/English mode/eye comfort), evaluation of `converter` and other companion binaries, CEF 138 file-list adaptation in `release.ps1`/`verify_release.ps1`, packaging, and clean Win10/11 VM acceptance | **1.1.0 installer/portable/source archives have not been generated; the public Release is still 1.0.3** |

## 0. 1.0.3 Validation (2026-12-29)

1.0.3 adds, on top of 1.0.2, the local tools service authentication hardening (random per-deployment token, `X-OO-Tools` validation, `null` / `file://` origin restriction, strict `Host` validation), the provisioning script that generates the token per deployment, and the optional crash-dump diagnostic script. The release archives themselves contain no token file.

| Item | How It Was Executed | Actual Result |
| --- | --- | --- |
| Regression tests | `python patches\extra-tools\test_extra_tools_auth.py`; `python patches\extra-tools\test_extra_tools_host.py`; `pwsh -File tools\tests\test_enable_crash_dumps.ps1`; `node --check` on the front-end patch | Auth 7/7 and Host 12/12 (19 tests in total) passed; the WER script passed 50 assertions; the front-end JS syntax check passed |
| Token provisioning script | Ran `extra-tools\python\python.exe extra-tools\provision_token.py` in a temporary runtime directory, ran it again, then retried after writing an invalid token | Generated a 64-character hex token and a matching `oo_extra_token.js`; the repeat run kept the original token; an invalid file was regenerated; the output never printed the token |
| Clean tagged build | `pwsh -NoProfile -File tools\release.ps1 -Version 1.0.3` | Exit code 0; final manifest `version=1.0.3`, `gitTag=v1.0.3`, `gitDirty=false`, `fileCount=8771` (about 932.8 MiB uncompressed; exact bytes are in `build-manifest.json`); installer about 408.8 MB, portable zip about 483.5 MB, source zip 176 files about 2.6 MB |
| Independent release verification | `pwsh -NoProfile -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.3-win64.zip` | Passed: hashes of all three artifacts match; 8,771 / 8,771 files match the manifest size/SHA-256; neither the portable nor the source archive contains `api-token.txt` / `oo_extra_token.js`, and both include `provision_token.py`; the 12 bundled VC++ runtime DLLs match their hashes and valid Microsoft signatures; bundled Python 3.12.14 import and syntax smoke tests pass; the source-archive privacy scan passes |
| Real installer install/uninstall | `pwsh -NoProfile -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.3.exe` | Passed: silent install, shortcuts/working directory, uninstall registration, and 8,771 file hashes match; before installation finished a random token was provisioned, `api-token.txt` and `oo_extra_token.js` match, and neither is in the manifest; the launch smoke test passed; silent uninstall removed the installation directory including the token files; the installer remains `NotSigned` |
| Not yet completed | Revalidation on a fresh Windows 10/11 x64 virtual machine | 1.0.3 has only the development-machine automated acceptance; the Win10 VM result in section 3 covers 1.0.2 only. The 1.0.3 install, first launch, and "Other tools" token provisioning still need a VM retest |

Historical status calibration (2026-12-28, retained): sections 1–4 are the 1.0.2 acceptance record; the main-branch hardening had not yet been rebuilt at that time and is now released in 1.0.3 as shown in the table above.

## 1. Security and Privacy Rebuild

| Item | How It Was Executed | Actual Result |
| --- | --- | --- |
| Credential and secret review | Scanned Git-tracked files, release assets, installer outputs, and custom application scripts for high-confidence key formats, assigned passwords/tokens, and private-key files | No API keys, access tokens, passwords, private keys, or account recovery codes were found. The packaged AI features include no model API Key |
| Self-built binary path check | `python tools\sanitize_binaries.py app\DesktopEditors --check`, followed by a read-only recheck of the staged copies | The project-built `converter\DjVuFile.dll`, `converter\icuuc74.dll`, `converter\ooxmlsignature.dll`, and `converter\x2t.exe` contained 2, 1, 3, and 3 ASCII build-machine profile paths respectively; UTF-16 counts were 0. The three DLLs are project builds and x2t is a project-built executable. No Microsoft-signed DLL or signed upstream file is modified |
| Same-length redaction | `tools\stage_runtime.ps1` / `tools\release.ps1` run `tools\sanitize_binaries.py` on the staged copies, never on a possibly running development copy | Passed: matching profile source paths become the generic equal-length build prefix `C:\build\skyoffice\src\…`, retaining the source-relative tail and padding with NUL. Sizes and PE offsets are unchanged. A read-only check after redaction reports 0 ASCII and 0 UTF-16 path hits in all four files, exit code 0 |
| Documentation and script privacy cleanup | `tools\verify_release.ps1` scans the Chinese and English README, DEVELOPMENT, CHANGELOG, VALIDATION, third-party notices, source/license notes, launcher, custom tool scripts, runtime verification reports, and source-archive text | Passed: public docs contain no concrete build-machine profile paths, account names, or host names. Scripts use placeholders such as `%LOCALAPPDATA%` and `{app}` plus markers read from the environment at run time; no personal identifiers are embedded in public scripts |
| Public Git history | Rebuilt the sanitized working tree as a new orphan root commit containing only current content | Completed: the public branch no longer carries build-machine information in old commits. `v1.0.2` is the sole release tag for the current version; old tags, old commits, and old Releases were removed, and old zip/exe files are not reused |
| Old artifact handling | Deleted all 1.0.0/1.0.1 artifacts from the old `dist` directory and rebuilt | Completed: `dist` is generated solely by the 1.0.2 build. Old CHANGELOG entries remain only as a withdrawn-version security-audit record |

Signed third-party components (including the bundled VC++ runtime) are preserved as issued; no claim is made to modify their signatures or internal metadata. Source-path cleaning applies only to the four self-built files named above. If any of them is rebuilt and placed back into `app\DesktopEditors`, the next release must again let the release pipeline redact its staged copy.

## 2. Automated Release Verification (2026-12-20)

| Item | How It Was Executed | Actual Result |
| --- | --- | --- |
| Clean tagged build | `pwsh -NoProfile -File tools\release.ps1 -Version 1.0.3` | Exit code 0. Prechecks passed for the runtime manifest, patch mirror, licenses, and tools; 8,765 files, about 932.6 MiB uncompressed staged (exact byte count is recorded in the generated `build-manifest.json`). The working `app` copy is not modified in place. Version metadata comes from the tagged commit, and the final manifest records `gitDirty=false` |
| Installer and portable packages | The same release pipeline invokes Inno Setup 6.7.4, compresses the portable and source zips, and writes `SHA256SUMS.txt` plus sidecars | Installer about 408.8 MB, portable zip about 483.4 MB, source zip about 2.5 MB with 168 files; timings are in the release log |
| Independent verification | `pwsh -NoProfile -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.3-win64.zip` | Passed: sidecars and aggregate hashes for all three artifacts match; every extracted file matches `build-manifest.json` size/SHA-256; no historical logs, caches, backups, or other prohibited residue; bundled Python dependency import/syntax smoke tests pass; source-archive entries and privacy scan pass |
| Real installer install/uninstall | `pwsh -NoProfile -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.3.exe` (isolated test group, does not overwrite a user installation) | Passed: silent install, shortcuts/working directory, uninstall registration, per-file hashes, startup (an `oo-log.txt` is created in the install directory), silent uninstall, and cleanup all satisfy the script. The installer remains unsigned and is recorded as `NotSigned` |
| Packaged-copy binary recheck | After extracting the final zip/source archive, ran `sanitize_binaries.py --check` and checked size, SHA-256, file version, and Microsoft Authenticode for all 12 bundled VC++ DLLs | No residue in any of the four self-built binaries. All 12/12 runtime files match `vendor\vc-runtime\manifest.json` (14.44.35211.0 x64, valid signatures); official runtime hashes are unchanged |

## 3. Clean Windows 10 x64 Virtual-Machine Revalidation

Environment: an isolated Windows 10 x64 virtual machine with no system-wide VC++ runtime and no development tools or Python development environment, using only a normal local VM account. For final acceptance, the old installation directory was first confirmed absent, then `SKYOFFICE-Setup-1.0.2.exe` was downloaded directly from the public GitHub Release page (not through a local relay patch or a development path).

| Check | Actual Result |
| --- | --- |
| Public download and integrity | Downloaded from the public Release; inside the VM, `certutil -hashfile … SHA256` matched the Release `.sha256` / `SHA256SUMS.txt` exactly |
| Fresh silent installation | Confirmed `%LOCALAPPDATA%\Programs\SKYOFFICE` was absent before installation; `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART` installed successfully and recreated the Start Menu and desktop shortcuts |
| App-local runtime | After installation, `msvcp140.dll`, `vcruntime140.dll`, and the other bundled DLLs exist beside `DesktopEditors.exe`. The installer does not populate the previously missing system `System32` VC++ runtime, and the app needs neither administrator rights nor an online runtime install |
| First launch | Launched through the desktop shortcut created by the installer; the main window reached the SKYOFFICE start page (Document/Spreadsheet/Presentation/PDF creation entries, Open file, and recent-document area visible) with no missing-DLL dialog |
| Installed source and version | Desktop shortcut target and working directory point to the freshly installed 1.0.2. Neither installer nor application is code-signed, so Windows may show an unknown-publisher notice |

Background: 1.0.0 once failed on clean Win10 with missing `MSVCP140.dll`/`VCRUNTIME140.dll`. Version 1.0.1 fixed that by bundling the 12 official Microsoft VC++ DLLs app-locally. Version 1.0.2 keeps the same runtime approach, changes only privacy/history handling, and again passed the public-download-to-launch acceptance above.

## 4. Explicitly Not Yet Verified / Known Risks

- **Manual GUI business walkthrough**: the user still needs to test start-page stability, creating text/spreadsheet/presentation/PDF documents, opening/saving, eye-care toggle, print dialog, tab dragging, each "Other tools" button, and AI-tool configuration. Automated acceptance only proves installation, hashes/signatures, and first launch to a window; it does not mean every business feature passed.
- **Optional-dependency degradation**: error messages were not checked item by item on machines without WPS, the Windows OCR Chinese language pack, or fonts.
- **Antivirus / SmartScreen / code signing**: the SKYOFFICE installer and executables are still not Authenticode-signed, and security-product blocking or false positives were not tested. Microsoft signatures on the bundled VC++ DLLs do not change this.
- **Actual AI inference**: no model API Key is bundled; no external model was called, and networking, billing, or output quality were not validated.
- **Long-run stability**: no lengthy multi-document editing, large-file, or concurrent-printing stress tests. Known development issues such as theme inheritance, tab-drag edge cases, and occasional stackless exit crashes are not addressed in this version.
- **Complete AGPL Corresponding Source**: the work listed in `SOURCE-OFFER.md` to host the complete upstream source and build environment is still outstanding. The current source package is a modified-file mirror plus project additions, not a complete upstream source tree. Some third-party license texts also need to be completed before large-scale public distribution. This record is not legal advice.
- **Scope of privacy cleanup**: old history has been removed from the current public branch, but old copies already downloaded or mirrored by others cannot be recalled. Checksums and files for withdrawn 1.0.0/1.0.1 must not be used or redistributed.

## 5. Reproduce and Check

At the repository root on a clean commit (`git status --porcelain` empty and the release tag `v1.0.3` pointing to it):

```powershell
python tools\sanitize_binaries.py app\DesktopEditors --check   # a development copy from an old build may report and exit non-zero; release artifacts are redacted at staging
pwsh -NoProfile -File tools\release.ps1 -Version 1.0.3
pwsh -NoProfile -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.3-win64.zip
pwsh -NoProfile -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.3.exe
```

- The release directory should contain `SKYOFFICE-Setup-1.0.3.exe` (+ `.sha256`), `SKYOFFICE-1.0.3-win64.zip` (+ `.sha256`), `SKYOFFICE-1.0.3-source.zip` (+ `.sha256`), `SHA256SUMS.txt`, and `VERIFY-REPORT*.md`. Verify with `Get-FileHash <file> -Algorithm SHA256`.
- The release scripts require a working system `python` (used only to run the redactor, not to run the app). A running SKYOFFICE on the build machine may generate logs or interpreter bytecode under `app\DesktopEditors`, causing the precheck to refuse; clean those runtime artifacts first or use a never-launched clean runtime copy. **Never** package personal runtime logs.
- Real-installer verification writes a test shortcut and uninstall test entry for the current user and refuses to overwrite a real installation. For manual acceptance, use a separate Win10/11 x64 VM, back up `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors`, then follow the README to check editing, saving, printing, uninstall, and user-data retention.
