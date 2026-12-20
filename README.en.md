# SKYOFFICE

> Language / 语言: **English** | [简体中文](README.md)

SKYOFFICE is a Windows desktop office suite modified from **ONLYOFFICE Desktop Editors 10.0.0**. It retains the document, spreadsheet, presentation, and PDF editor cores, while enhancing the Chinese-language interface, tab interactions, eye-comfort reading, and local document assistance tools.

> **Unofficial statement**: SKYOFFICE is a third-party modification of ONLYOFFICE Desktop Editors, not an official product of Ascensio System SIA, and has no affiliation, sponsorship, authorization, or endorsement relationship with ONLYOFFICE official or Kingsoft Office (WPS). "ONLYOFFICE" and "WPS" are trademarks of their respective rights holders; this project mentions them only when explaining provenance and compatibility. This modified version is released under GNU AGPL v3; see [License and Compliance](#license-and-compliance).

![Version](https://img.shields.io/badge/version-1.0.2-blue) ![License](https://img.shields.io/badge/license-AGPL--3.0--only-green) ![Platform](https://img.shields.io/badge/platform-Windows%2010%2F11%20x64-lightgrey)

## For Regular Users: Download and Installation

The release directory provides the following files for the same version; regular users only need the installer with **Setup** in its name:

| File | Intended for | Description |
| --- | --- | --- |
| `SKYOFFICE-Setup-1.0.2.exe` | **Regular users (recommended)** | Chinese installation wizard; after installation, launch directly from the desktop or Start menu |
| `SKYOFFICE-Setup-1.0.2.exe.sha256` | Optional verification | SHA-256 checksum of the installer |
| `SKYOFFICE-1.0.2-win64.zip` | Advanced users / portable backup | Installation-free archive; after extracting, run `SKYOFFICE.bat`; not a single-file program |
| `SKYOFFICE-1.0.2-source.zip` | Developers / compliance retention | Mirror of modified files, self-written scripts, and packaging and installation scripts; not a complete compilable source tree |
| `SHA256SUMS.txt` | Optional verification | SHA-256 summary of the three release files above |

### Installation Steps

1. Download `SKYOFFICE-Setup-1.0.2.exe`. It is recommended to verify the checksum as well: in PowerShell run `Get-FileHash .\SKYOFFICE-Setup-1.0.2.exe -Algorithm SHA256`; the result should match the value for this file in the `.exe.sha256` or `SHA256SUMS.txt` in the same directory.
2. Double-click the installer and follow the Chinese wizard to complete the installation. The installer is currently **not code-signed**; if Windows shows an "Unknown publisher" warning, first confirm that the file comes from a trusted source, then choose to continue.
3. The installation is **per-current-user and does not require administrator privileges**. By default it installs to `%LOCALAPPDATA%\Programs\SKYOFFICE`; the installation wizard displays the AGPLv3 license, the Start menu folder defaults to "SKYOFFICE" (changeable), and the desktop shortcut is checked for creation by default in the wizard. Microsoft's official Visual C++ 2015–2022 x64 runtime (`14.44.35211.0`, 12 DLLs) is bundled in the application directory and loaded app-locally, so **no separate VC++ runtime installation is needed**; nothing is written to system directories or the registry.
4. After installation, you can choose to launch immediately, or double-click **SKYOFFICE** on the desktop or in the Start menu. The shortcut already sets the working directory to the installation directory, so the bundled Python and local tools need no separate installation or configuration.
5. To upgrade, simply download the new installer and run it (the program is updated in the same installation location and user data is preserved). See below for uninstallation.

> Why can't a single exe run on its own? The core editor of SKYOFFICE is `DesktopEditors.exe`, which also depends on the Qt/CEF runtime, Microsoft's VC++ runtime, editor front-end, plugins, and bundled Python in the same directory. `SKYOFFICE-Setup-1.0.2.exe` is an installation wrapper: after double-clicking to install, you can launch from the shortcut; the offline, installation-free backup is the fully extracted zip.

### Uninstallation

- Open "Settings → Apps → Installed apps", find **SKYOFFICE** and select Uninstall; or run the uninstaller from **SKYOFFICE → Uninstall SKYOFFICE** in the Start menu.
- Uninstallation removes the program files, uninstaller, shortcuts, and logs/cache generated at runtime from the installation directory, and removes the current user's uninstall registration.
- **Uninstallation does not delete user data**: settings, recent documents, and recovery files are located in `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors` (see below). To remove them completely, manually delete that directory after confirming you have backed up and closed the program.

## Portable Version (Optional, for Advanced Users)

If you do not want to install, you can use `SKYOFFICE-1.0.2-win64.zip`:

1. **Fully extract** the archive to any writable folder (do not run it directly from the archive preview window).
2. Double-click **`SKYOFFICE.bat`** at the root of the extracted folder to launch, or run `SKYOFFICE.bat "D:\文档\报告.docx"` to open a file directly. You can also run `DesktopEditors.exe` in the root directory directly, but you must ensure the working directory is the extraction folder, otherwise the built-in tools may not find the bundled Python.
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
- The release package contains no model API keys, account credentials, or developer personal paths/logs. The **1.0.2 security rebuild** specifically removed build-machine path remnants from old documents and from our own compiled converter binaries, and replaced the public Git history. Versions 1.0.0 and 1.0.1 have been withdrawn; use only the 1.0.2 artifacts and checksums on this page.
- Network access occurs only when you actively use upstream features that require it, for example: AI Tools sending requests to a model service you configured yourself; official plugins such as Translator, YouTube, and Photo Editor accessing their corresponding services; or you opening a remote document link. `updatesvc.exe` is disabled, so you will not automatically receive online updates from upstream or SKYOFFICE.
- The local service of "Other tools" listens only on `127.0.0.1:47893` and does not proactively access the external network. However, it has no random token, so other local processes can still access it; do not map the port to an external network, and do not use it on untrusted multi-user shared machines.

## What SKYOFFICE 1.0.2 Brings

The following is relative to upstream ONLYOFFICE Desktop Editors 10.0.0; for a more complete list of changes, source mapping, file paths, and build/maintenance methods, see [`DEVELOPMENT.md`](DEVELOPMENT.en.md).

- **Branding and interface**: the product display name, window wordmark, and icons are changed to SKYOFFICE (the executable version resources and the upstream copyright attribution in "About" are retained).
- **Release privacy cleanup (1.0.2)**: removed build-machine account/path information from documentation, source archives, and validation reports; rewrote absolute source paths in four self-built converter binaries in place with equal-length generic project build paths (official signed DLLs were not modified); replaced the repository with a clean history and republished every artifact.
- **WPS-style theme and tab bar**: light/dark themes; the native tab bar supports single/two rows and left-aligned/centered, can be dragged out into a window or dragged back to merge; `tabbar.conf` can be used to adjust the tab bar's height, width, font size, and text color.
- **Eye-comfort green (document editor only)**: the document page uses eye-comfort green with glow/vignette/fine lines; when printing or exporting to PDF it automatically switches back to a white background temporarily and restores afterward. Spreadsheets, presentations, and PDF do not offer page eye-comfort.
- **Start page and Chinese adaptation**: a custom start page, blank templates, new/open document entry points, and a bilingual Chinese-English interface.
- **Bundled official AI tools**: AI Tools 3.3.1, AI Agent, and bridge components (taken from the official addon), eliminating the need for a network download on first use; no API key is included; you must enter your model service and key yourself in "AI Tools → Settings".
- **Top-bar "Other tools"**: the document, spreadsheet, and presentation editors provide local tools such as export to image/PDF, convert to txt, image-to-text (OCR), text extraction from screenshots, scan-style PDF, image-to-PDF, and PDF merge/split (subject to the interface and optional dependencies).
- **PDF follows the official route**: real PDFs use the official PDF editor; new PDFs use the official form editor, retaining native tabs and layout enhancements.
- **Works offline**: Python 3.12.14 and dependencies are bundled, so no Python installation is needed; the official auto-update service is disabled to avoid being upgraded back to the official version or having bundled resources broken.

## Known Issues and Limitations

- **New document theme inheritance anomaly**: newly created documents occasionally inherit the wrong theme color (known during development, not yet fixed).
- **Tab dragging/merging edge cases**: dragging out, dragging back, and merging have been occasionally unstable historically; some fixes still await more real-world retesting; the cause of occasional stackless crashes on exit in old versions has not been identified.
- **Eye-comfort scope**: only available in the document editor; spreadsheets, presentations, and PDF do not offer page eye-comfort or page color features.
- **External dependencies of "Other tools"**: Office→image/PDF/txt relies on local WPS COM, OCR relies on the Windows OCR language pack, and PDF rendering relies on `Windows.Data.Pdf`; when dependencies are missing, the corresponding features show an error. Some tools are still at an early stage and do not yet cover batch processing, layout-preserving OCR, full photo scanning, screen recording, translation, etc.
- **AI features**: require you to provide your own model service and API key; networking and costs are determined by the chosen provider; this package contains no key.
- **Start page/recent documents**: logging for some interactions (opening local files, recent documents, returning to the start page after closing the last document) is still incomplete, and these interactions remain weak points; if you encounter problems, please keep the logs and provide feedback.
- **Auto-updates disabled**: you will not automatically receive upstream security updates; please follow ONLYOFFICE upstream security announcements and this project's release page.
- **No code signing**: neither the installer nor the executables are signed; Windows SmartScreen may show an "Unknown publisher" warning; this project provides no guarantee of bypassing system security prompts.
- **Shared user data directory**: shares `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors` with official ONLYOFFICE; users are aware of the risk of plugins/settings affecting each other.
- **Validation scope**: see [`VALIDATION.md`](VALIDATION.en.md). Packaging, hashing, bundled Python, local tool service, and installation/silent uninstallation have been automatically verified on the development machine; 1.0.2 was additionally verified in a clean Windows 10 x64 virtual machine by public download, checksum, silent installation, and first launch. Automated acceptance is not a complete GUI walkthrough of every editing feature; see the validation record for the manual-test scope and known limitations.

## License and Compliance

- **AGPLv3**: ONLYOFFICE Desktop Editors, sdkjs, web-apps, core, desktop-sdk, the AI Tools/AI Agent plugins, and this modified version (including the scripts, UI, and documentation added by SKYOFFICE) are released in their entirety under **GNU Affero General Public License v3.0 only**. The full license text is in the root directory [`LICENSE`](LICENSE); the original copyright notices of upstream components are retained in the source/plugin directories.
- **Trademarks**: AGPLv3 does not grant trademark rights. "ONLYOFFICE" is owned by Ascensio System SIA and "WPS" by Kingsoft Office; this project mentions them only when explaining provenance and compatibility.
- **Bundled Python and third-party packages**: Python 3.12.14 (PSF-2.0), Tcl/Tk, and the various pip dependencies use their respective licenses, not AGPL. Copies of the license texts/metadata are in [`licenses/python/`](licenses/python/) and are retained in the runtime `extra-tools\python`. The SPDX identifiers, versions, authors, and license-file correspondence of each package are in [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.en.md).
- **Official plugins**: the license files of the official plugins retained in the runtime `editors\sdkjs-plugins` and their bundled third-party libraries are preserved as-is in each plugin directory.
- **Corresponding source code**: see [`SOURCE-OFFER.md`](SOURCE-OFFER.en.md). Every official release should include `SKYOFFICE-1.0.2-source.zip` in the same channel (documentation, scripts, installation scripts, and a mirror of the `patches/` modified files); this package is **not** a complete upstream source tree; before official public distribution, the complete corresponding source code or a compliant written offer must be provided according to `SOURCE-OFFER.md`.

**Disclaimer**: This software is provided "as is", without any express or implied warranties (including merchantability, fitness for a particular purpose, and non-infringement). Please back up yourself before using this software to process important documents; to the extent permitted by law, the authors/contributors are not liable for losses arising from the use or inability to use this software. The full terms are governed by `LICENSE`.

## For Developers and Maintainers

The build environment, repository structure, upstream sources and modified-file mirror, `tools\` scripts, installer packaging and validation process, and steps for releasing a new version are all in [`DEVELOPMENT.md`](DEVELOPMENT.en.md). Release validation records are in [`VALIDATION.md`](VALIDATION.en.md), and version changes are in [`CHANGELOG.md`](CHANGELOG.en.md).

## Acknowledgements

Thanks to Ascensio System SIA and the ONLYOFFICE open-source community for providing an excellent desktop office suite, sdkjs, web-apps, and build tools; thanks to the maintainers of open-source projects such as Python, Pillow, pypdf, python-docx, python-pptx, openpyxl, lxml, XlsxWriter, and Tcl/Tk; and thanks to the author of Inno Setup and the maintainers of its Chinese translation. SKYOFFICE is merely a personal modification built on these achievements; the copyright and licenses of all upstream work remain with their respective authors.

---

SKYOFFICE 1.0.2 · 2026-12-20 · Based on ONLYOFFICE Desktop Editors 10.0.0 · AGPL-3.0-only
