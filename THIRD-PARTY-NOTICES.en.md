# Third-Party Components and Licenses

> Language / 语言: **English** | [简体中文](THIRD-PARTY-NOTICES.md)

SKYOFFICE as a whole is released under AGPL-3.0-only, but the following bundled components come from other projects and are subject to their respective licenses. We have tried to preserve the original license texts; this document does not change the terms of any original license.

## 1. Upstream ONLYOFFICE Components

| Component | Version / Record | License | Location of License Text |
| --- | --- | --- | --- |
| ONLYOFFICE Desktop Editors (desktop-apps) + runtime | Modified 10.0.0; recorded commit `332c190` | AGPL-3.0-only | Root `LICENSE`; headers of source files and runtime plugin directories |
| desktop-sdk | Recorded commit `ae6cf2a` | AGPL-3.0-only | Root `LICENSE`; runtime plugins include their own `LICENSE.txt` |
| sdkjs | Recorded commit `9d21388` | AGPL-3.0-only | Root `LICENSE` |
| web-apps | Modified from the official 10.0.0 build output tree | AGPL-3.0-only | Root `LICENSE` |
| core / build_tools | Recorded commits `ed63e94d` / `5a1f4bf` | AGPL-3.0-only (build tools per upstream declaration) | Upstream repositories |
| AI Tools 3.3.1 plugin `{9DC93CDB-B576-4F0C-B55E-FCC9C48DD007}` | Official addon 10.0.0.169 | AGPL-3.0-only + third-party licenses inside the plugin | `app\DesktopEditors\editors\sdkjs-plugins\...\LICENSE.txt`, etc. |
| AI Agent plugin `{9DC93CDB-B576-4F0C-B55E-FCC9C48DD777}` / `aitools-bridge` | Official addon 10.0.0.169 | AGPL-3.0-only | Same as above and `app\DesktopEditors\desktop-sdk-plugins\aitools-bridge\` |
| Other official plugins (Photo Editor, OCR, Translator, Thesaurus, Highlight code, Encryption, etc.) | Retained with the runtime | Their respective licenses (mostly AGPL-3.0) | LICENSE / third-party notices within each plugin directory |
| Microsoft Visual C++ 2015–2022 Redistributable (x64) runtime DLLs (bundled app-local since 1.0.1) | 14.44.35211.0; 12 unmodified DLLs from the x64 CRT payload of Microsoft's official `vc_redist.x64.exe` | Microsoft Visual C++ Runtime software license terms | `vendor\vc-runtime\LICENSE.rtf`; provenance, hashes, and file list in `vendor\vc-runtime\manifest.json`; DLLs sit in the runtime root next to `DesktopEditors.exe` |

> Note: Plugin directory names are as actually found in the runtime at `app\DesktopEditors\editors\sdkjs-plugins` and `app\DesktopEditors\desktop-sdk-plugins`. Third-party libraries bundled inside plugins, such as select2, prettier, js-beautify, highlight.js, GPT-3-Encoder, and Monaco, retain their original license files, which have not been removed.

## 2. Bundled Python 3.12.14 and Standard Components

| Component | Version | License | License Materials |
| --- | --- | --- | --- |
| Python | 3.12.14 | PSF-2.0 | `licenses/python/Python-3.12.14-LICENSE.txt`; runtime `extra-tools\python\LICENSE.txt` |
| Tcl/Tk (including the runtime required by tkinter) | 8.6 (distributed with Python 3.12.14) | Tcl/Tk BSD-style license | `licenses/python/Tcl-Tk-license.terms`; runtime `extra-tools\python\tcl\tk8.6\license.terms`, etc. |
| typing_extensions (a dependency of lxml and others) | 4.16.0 | PSF-2.0 | `licenses/python/typing_extensions-LICENSE`, `typing_extensions-METADATA.txt` |

OSI-licensed components in the Python standard library (such as pip, if present) are subject to their own licenses; non-runtime-essential content such as pip, test, and ensurepip has been trimmed from this package; see `tools\stage_runtime.ps1` for details.

## 3. Bundled Python Third-Party Packages

The following packages are used directly by the `extra-tools` local service or are its runtime dependencies; copies of the license metadata are in `licenses/python/`:

| Package | Version | License (SPDX) | Purpose | License Materials |
| --- | --- | --- | --- | --- |
| Pillow | 12.3.0 | MIT-CMU | Image processing, conversion, scan-style PDF | `licenses/python/pillow-LICENSE`, `pillow-METADATA.txt` |
| pypdf | 6.21.4 | BSD-3-Clause | PDF merge/split | `licenses/python/pypdf-LICENSE`, `pypdf-METADATA.txt` |
| python-docx | 1.2.0 | MIT | Reading/generating Word helper content | `licenses/python/python-docx-LICENSE`, `python-docx-METADATA.txt` |
| python-pptx | 1.0.2 | MIT | Presentation-related helper functions | `licenses/python/python_pptx-METADATA.txt` (license notice in the metadata and upstream project) |
| lxml | 6.1.3 | BSD-3-Clause | XML dependency of python-docx / python-pptx | `licenses/python/lxml-LICENSE.txt`, `lxml-LICENSES.txt`, `lxml-METADATA.txt` |
| XlsxWriter | 3.2.9 | BSD-2-Clause | Dependency of python-pptx | `licenses/python/xlsxwriter-METADATA.txt` (license notice in the metadata and upstream project) |
| openpyxl | 3.1.5 | MIT | Spreadsheet-related helper functions | `licenses/python/openpyxl-METADATA.txt` |
| et_xmlfile | 2.0.0 | MIT | Dependency of openpyxl | `licenses/python/et_xmlfile-METADATA.txt` |

Upstream project homepages (for obtaining the full license texts, if needed):

- Pillow — https://python-pillow.org/ ; https://github.com/python-pillow/Pillow
- pypdf — https://github.com/py-pdf/pypdf
- python-docx — https://github.com/python-openxml/python-docx
- python-pptx — https://github.com/scanny/python-pptx
- lxml — https://lxml.de/ ; https://github.com/lxml/lxml
- XlsxWriter — https://github.com/jmcnamara/XlsxWriter
- openpyxl — https://foss.heptapod.net/openpyxl/openpyxl
- et_xmlfile — https://foss.heptapod.net/openpyxl/et_xmlfile
- typing_extensions — https://github.com/python/typing_extensions

The runtime `extra-tools\python\Lib\site-packages\*.dist-info` retains the full METADATA for each package; the copies in `licenses\python\` were extracted during this packaging.

## 4. Optional External Components Not Distributed with the Package

The "other features" for Office export/conversion require **WPS Office** (Kingsoft Office) to be installed separately on the user's machine; this project does not bundle or redistribute any of its files, nor does it warrant its authorization or availability. Windows OCR and PDF rendering use Windows system components and are likewise not distributed with the package.

## 5. Reporting and Corrections

If you find any missing license text or inaccurate attribution, please submit an issue on the project's release page, and we will complete it in the next version. For packages without a separate LICENSE file (python-pptx, XlsxWriter, openpyxl, et_xmlfile), METADATA with license information is currently retained, and their upstream homepages are given in the table above; before an official large-scale release, it is recommended to obtain the original texts from these upstream repositories and place them in `licenses\python\`.
