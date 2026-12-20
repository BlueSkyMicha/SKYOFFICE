# 第三方组件与许可证

> 语言 / Language: **简体中文** | [English](THIRD-PARTY-NOTICES.en.md)

SKYOFFICE 整体按 AGPL-3.0-only 发布，但下列随包组件来自其他项目，适用其各自许可证。我们尽量保留原始许可文本；本文件不改变任何原许可证的条款。

## 1. 上游 ONLYOFFICE 组件

| 组件 | 版本 / 记录 | 许可证 | 许可文本位置 |
| --- | --- | --- | --- |
| ONLYOFFICE Desktop Editors（desktop-apps）+ 运行时 | 10.0.0 修改版；记录提交 `332c190` | AGPL-3.0-only | 根目录 `LICENSE`；各源文件头部及运行时插件目录 |
| desktop-sdk | 记录提交 `ae6cf2a` | AGPL-3.0-only | 根目录 `LICENSE`，运行时插件自带 `LICENSE.txt` |
| sdkjs | 记录提交 `9d21388` | AGPL-3.0-only | 根目录 `LICENSE` |
| web-apps | 官方 10.0.0 构建产物树修改 | AGPL-3.0-only | 根目录 `LICENSE` |
| core / build_tools | 记录提交 `ed63e94d` / `5a1f4bf` | AGPL-3.0-only（构建工具按上游声明） | 上游仓库 |
| AI Tools 3.3.1 插件 `{9DC93CDB-B576-4F0C-B55E-FCC9C48DD007}` | 官方 addon 10.0.0.169 | AGPL-3.0-only + 插件内第三方许可 | `app\DesktopEditors\editors\sdkjs-plugins\...\LICENSE.txt` 等 |
| AI Agent 插件 `{9DC93CDB-B576-4F0C-B55E-FCC9C48DD777}` / `aitools-bridge` | 官方 addon 10.0.0.169 | AGPL-3.0-only | 同上及 `app\DesktopEditors\desktop-sdk-plugins\aitools-bridge\` |
| 官方其余插件（Photo Editor、OCR、Translator、Thesaurus、Highlight code、Encryption 等） | 随运行时保留 | 各自许可（多数 AGPL-3.0） | 各插件目录内 LICENSE / 第三方声明 |
| Microsoft Visual C++ 2015–2022 Redistributable (x64) 运行库（自 1.0.1 起随包，应用本地加载） | 14.44.35211.0；12 个未修改 DLL，取自官方 `vc_redist.x64.exe` 的 x64 CRT 载荷 | Microsoft Visual C++ Runtime 软件许可条款 | `vendor\vc-runtime\LICENSE.rtf`；来源、哈希与文件清单见 `vendor\vc-runtime\manifest.json`；DLL 位于运行根目录（`DesktopEditors.exe` 同目录） |

> 说明：插件目录名以运行时 `app\DesktopEditors\editors\sdkjs-plugins` 与 `app\DesktopEditors\desktop-sdk-plugins` 内实际名称为准。插件内置的 select2、prettier、js-beautify、highlight.js、GPT-3-Encoder、Monaco 等第三方库保留其原始许可文件，未作移除。

## 2. 随包 Python 3.12.14 及标准组件

| 组件 | 版本 | 许可证 | 许可材料 |
| --- | --- | --- | --- |
| Python | 3.12.14 | PSF-2.0 | `licenses/python/Python-3.12.14-LICENSE.txt`；运行时 `extra-tools\python\LICENSE.txt` |
| Tcl/Tk（含 tkinter 所需运行时） | 8.6（随 Python 3.12.14 发行版） | Tcl/Tk BSD 风格许可 | `licenses/python/Tcl-Tk-license.terms`；运行时 `extra-tools\python\tcl\tk8.6\license.terms` 等 |
| typing_extensions（lxml 等依赖） | 4.16.0 | PSF-2.0 | `licenses/python/typing_extensions-LICENSE`、`typing_extensions-METADATA.txt` |

Python 标准库中的 OSI 许可组件（如 pip 等如存在）按其自带许可；本包已裁剪 pip、test、ensurepip 等非运行必需内容，详见 `tools\stage_runtime.ps1`。

## 3. 随包 Python 第三方包

以下包为 `extra-tools` 本地服务直接使用或其运行依赖，许可证元数据副本在 `licenses/python/`：

| 包 | 版本 | 许可证（SPDX） | 用途 | 许可材料 |
| --- | --- | --- | --- | --- |
| Pillow | 12.3.0 | MIT-CMU | 图像处理、转换、扫描风格 PDF | `licenses/python/pillow-LICENSE`、`pillow-METADATA.txt` |
| pypdf | 6.21.4 | BSD-3-Clause | PDF 合并/拆分 | `licenses/python/pypdf-LICENSE`、`pypdf-METADATA.txt` |
| python-docx | 1.2.0 | MIT | 读取/生成 Word 辅助内容 | `licenses/python/python-docx-LICENSE`、`python-docx-METADATA.txt` |
| python-pptx | 1.0.2 | MIT | 演示文稿相关辅助功能 | `licenses/python/python_pptx-METADATA.txt`（许可声明见元数据及上游项目） |
| lxml | 6.1.3 | BSD-3-Clause | python-docx / python-pptx 的 XML 依赖 | `licenses/python/lxml-LICENSE.txt`、`lxml-LICENSES.txt`、`lxml-METADATA.txt` |
| XlsxWriter | 3.2.9 | BSD-2-Clause | python-pptx 依赖 | `licenses/python/xlsxwriter-METADATA.txt`（许可声明见元数据及上游项目） |
| openpyxl | 3.1.5 | MIT | 表格相关辅助功能 | `licenses/python/openpyxl-METADATA.txt` |
| et_xmlfile | 2.0.0 | MIT | openpyxl 依赖 | `licenses/python/et_xmlfile-METADATA.txt` |

上游项目主页（用于获取许可全文，如需要）：

- Pillow — https://python-pillow.org/ ；https://github.com/python-pillow/Pillow
- pypdf — https://github.com/py-pdf/pypdf
- python-docx — https://github.com/python-openxml/python-docx
- python-pptx — https://github.com/scanny/python-pptx
- lxml — https://lxml.de/ ；https://github.com/lxml/lxml
- XlsxWriter — https://github.com/jmcnamara/XlsxWriter
- openpyxl — https://foss.heptapod.net/openpyxl/openpyxl
- et_xmlfile — https://foss.heptapod.net/openpyxl/et_xmlfile
- typing_extensions — https://github.com/python/typing_extensions

运行时 `extra-tools\python\Lib\site-packages\*.dist-info` 中保留了每个包的完整 METADATA；`licenses\python\` 中的副本由本次打包时提取。

## 4. 未随包分发的可选外部组件

“其余功能”的 Office 导出/转换需要用户机器上另行安装的 **WPS Office**（金山办公），本项目不捆绑、不重新分发其任何文件，也不为其授权或可用性作保证。Windows OCR 与 PDF 渲染使用 Windows 系统组件，同样不随包分发。

## 5. 报告与更正

如发现许可文本缺失或归属标注不准确，请在项目发布页提交 issue，我们会在下一版本中补全。对于没有单独 LICENSE 文件的包（python-pptx、XlsxWriter、openpyxl、et_xmlfile），当前保留了带许可证元数据的 METADATA，并在上表给出上游主页；正式大规模发布前建议从这些上游仓库补齐原文放入 `licenses\python\`。
