# SKYOFFICE

> 语言 / Language: **简体中文** | [English](README.en.md)

SKYOFFICE 是一个面向 Windows 的桌面办公套件，基于 **ONLYOFFICE Desktop Editors 10.0.0** 修改而来，保留文字、表格、演示和 PDF 编辑器内核，并增强中文界面、标签交互、护眼阅读和本地文档辅助工具。

> **非官方声明**：SKYOFFICE 是 ONLYOFFICE Desktop Editors 的第三方修改版，不是 Ascensio System SIA 的官方产品，与 ONLYOFFICE 官方及金山办公（WPS）均不存在隶属、赞助、授权或背书关系。“ONLYOFFICE”与“WPS”是各自权利人的商标，本项目仅在说明来源与兼容性时提及。本修改版按 GNU AGPL v3 发布，详见[许可证与合规](#许可证与合规)。

![版本](https://img.shields.io/badge/version-1.0.2-blue) ![许可](https://img.shields.io/badge/license-AGPL--3.0--only-green) ![平台](https://img.shields.io/badge/platform-Windows%2010%2F11%20x64-lightgrey)

## 普通用户：下载与安装

发布目录里同一版本提供以下文件，普通用户只需要带 **Setup** 的安装程序：

| 文件 | 给谁用 | 说明 |
| --- | --- | --- |
| `SKYOFFICE-Setup-1.0.2.exe` | **普通用户（推荐）** | 中文安装向导，安装后从桌面或开始菜单直接启动 |
| `SKYOFFICE-Setup-1.0.2.exe.sha256` | 可选校验 | 安装程序的 SHA-256 校验值 |
| `SKYOFFICE-1.0.2-win64.zip` | 高级用户 / 便携备用 | 免安装压缩包，解压后运行 `SKYOFFICE.bat`；不是单文件程序 |
| `SKYOFFICE-1.0.2-source.zip` | 开发者 / 合规留存 | 修改文件镜像、自写脚本、打包与安装脚本；不是完整可编译源码树 |
| `SHA256SUMS.txt` | 可选校验 | 以上三个发布文件的 SHA-256 汇总 |

### 安装步骤

1. 下载 `SKYOFFICE-Setup-1.0.2.exe`。建议同时核对校验值：在 PowerShell 中运行 `Get-FileHash .\SKYOFFICE-Setup-1.0.2.exe -Algorithm SHA256`，结果应与同目录 `.exe.sha256` 或 `SHA256SUMS.txt` 中该文件的值一致。
2. 双击安装程序，按中文向导完成安装。安装程序目前**没有代码签名**；若 Windows 弹出“未知发布者”提示，请先确认文件来源可信，再选择继续。
3. 安装为**当前用户安装，不需要管理员权限**。默认装到 `%LOCALAPPDATA%\Programs\SKYOFFICE`；安装向导会显示 AGPLv3 许可证，开始菜单文件夹默认为“SKYOFFICE”（可更改），桌面快捷方式在向导中默认勾选创建。微软官方 Visual C++ 2015–2022 x64 运行库（`14.44.35211.0`，12 个 DLL）随包装在应用目录并由应用本地加载，**不需要单独安装 VC++ 运行库**，也不会改动系统目录或注册表。
4. 安装完成后可直接勾选启动，或双击桌面/开始菜单里的 **SKYOFFICE**。快捷方式已把工作目录设为安装目录，因此随包 Python 与本地工具不需要另装或配置。
5. 升级时下载新版安装程序直接运行即可（同一安装位置会更新程序，用户数据保留）。卸载见下文。

> 为什么不是单个 exe 就能运行？SKYOFFICE 的编辑器本体是 `DesktopEditors.exe`，还依赖同目录的 Qt/CEF 运行库、微软 VC++ 运行库、编辑器前端、插件和内置 Python。`SKYOFFICE-Setup-1.0.2.exe` 是安装包装器：双击安装后即可从快捷方式启动；离线的免安装备用是完整解压后的 zip。

### 卸载

- 打开“设置 → 应用 → 已安装的应用”，找到 **SKYOFFICE** 选择卸载；或从开始菜单的 **SKYOFFICE → 卸载 SKYOFFICE** 运行卸载器。
- 卸载会删除安装目录里的程序本体、卸载器、快捷方式及程序运行时生成的日志/缓存，并移除当前用户的卸载登记。
- **卸载不会删除用户数据**：设置、最近文档和恢复文件位于 `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors`（见下文）。如需彻底清除，请在确认已备份并关闭程序后手动删除该目录。

## 便携版（可选，高级用户）

如果不想安装，可使用 `SKYOFFICE-1.0.2-win64.zip`：

1. 将压缩包**完整解压**到任意可写文件夹（不要在压缩包预览窗口里直接运行）。
2. 双击解压目录根部的 **`SKYOFFICE.bat`** 启动，或执行 `SKYOFFICE.bat "D:\文档\报告.docx"` 直接打开文件。也可直接运行根目录的 `DesktopEditors.exe`，但必须保证工作目录是解压目录，否则内置工具可能找不到随包 Python。
3. 便携版不需要管理员权限，删除整个解压文件夹即可移除程序本体（用户数据仍需另行清理）。
4. 便携版与安装版的程序文件相互独立，但**共用同一份用户设置目录**，建议不要同时打开两个版本的编辑器。

## 系统要求

- Windows 10 / 11 x64（Windows 7/8 未测试，不保证可用）。
- 建议 4 GB 以上内存；安装后程序约占 1 GB 磁盘空间（另需安装包本身的空间）。
- 不需要另装 Python：运行时已内置 Python 3.12.14 及所需依赖。
- 可选依赖：“其余功能”的 Office 导出/转换需要本机安装可用的 **WPS Office**（COM `KWps.Application`）；OCR 需要 Windows 自带 OCR 与对应语言包（中文一般需 `zh-Hans-CN`）；PDF 渲染依赖 Windows 自带的 `Windows.Data.Pdf`。缺少这些依赖时，编辑器主体和其他功能仍可正常使用。

## 用户数据、日志与隐私

**用户数据在哪里**

沿用上游 ONLYOFFICE 的行为，用户配置、缓存、最近文档、恢复文件等写入：

```text
%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors\
  data\settings.xml      设置
  data\recents.xml       最近文档
  data\recover\          自动恢复文档
  data\cache\  data\fonts\  data\dictionaries\  data\sdkjs-plugins\
```

SKYOFFICE **没有修改**这组目录名，因此会与同一 Windows 账户下的原版 ONLYOFFICE Desktop Editors 共用用户数据。若要完全隔离，请使用单独的 Windows 用户账户，或在启动前备份并移走该目录。卸载或重置时手动删除该目录会丢失设置、最近记录和未另存的恢复文档，请先备份。

**日志在哪里**

- 安装版：`%LOCALAPPDATA%\Programs\SKYOFFICE\oo-log.txt`，本地工具服务日志在安装目录的 `logs\extra-tools.log`（若已启用工具）。
- 便携版：解压目录根部的 `oo-log.txt` 与 `logs\extra-tools.log`。
- 可通过环境变量 `OO_LOG=0` 关闭自建日志。日志可能包含本机路径、文档名等排障信息，分享前请自行脱敏。发布包中不包含任何开发期的历史日志。

**联网与密钥**

- 本修改版没有加入遥测、统计、账号系统或云端上传；文档在本机由编辑器处理。
- 发布包不含任何模型 API Key、账号凭据或开发者个人路径/日志。**1.0.2 安全重建**专门清除了旧文档与自编译转换器二进制中残留的构建机路径，并重建了公开 Git 历史；旧版 1.0.0 / 1.0.1 已撤回，请只使用本页 1.0.2 的产物与校验值。
- 联网只发生在你主动使用需要联网的上游功能时，例如：AI 工具向你自行配置的模型服务发送请求；Translator、YouTube、Photo Editor 等官方插件访问对应服务；你打开远程文档链接。`updatesvc.exe` 已禁用，所以不会自动获得上游或 SKYOFFICE 的在线更新。
- “其余功能”的本地服务只监听 `127.0.0.1:47893`，不主动访问外网。但它没有随机令牌，本机其他进程仍可访问；不要把端口映射到外部网络，也不要在不可信的多用户共享机器上使用。

## SKYOFFICE 1.0.2 带来什么

以下相对 ONLYOFFICE Desktop Editors 10.0.0 上游而言；更完整的改动清单、来源映射、文件路径和构建维护方法见 [`DEVELOPMENT.md`](DEVELOPMENT.md)。

- **品牌与界面**：产品显示名、窗口字标和图标改为 SKYOFFICE（可执行文件版本资源与“关于”中的上游版权署名保留）。
- **发布隐私清理（1.0.2）**：移除文档、源码包与验收报告中的构建机账号/路径信息；对四个自编译转换器二进制中的绝对源路径做等长改写（只替换为本项目的通用构建路径，不改官方签名 DLL）；仓库改为无旧历史的干净提交并重新发布全部产物。
- **WPS 风格主题与标签栏**：浅色/深色主题；原生标签栏支持单行/两行、居左/居中，可拖出为窗口或拖回合并；可用 `tabbar.conf` 调整标签栏高度、宽度、字号与文字颜色。
- **护眼绿（仅文字编辑器）**：文档页面护眼绿配光晕/暗角/细线；打印或导出 PDF 时自动临时切回白底，结束后恢复。表格、演示、PDF 不提供页面护眼。
- **起始页与中文适配**：自建起始页、空白模板、新建/打开文档入口与中英文双语界面。
- **内置官方 AI 工具**：AI Tools 3.3.1、AI Agent 与桥接组件（取自官方 addon），免去首次使用时的联网下载；不附带任何 API Key，需在“AI 工具 → 设置”中自行填写模型服务和密钥。
- **顶栏“其余功能 / Other tools”**：文字、表格、演示编辑器提供导出为图片/PDF、转换为 txt、图片转文字（OCR）、截图取字、扫描风格 PDF、图片转 PDF、PDF 合并/拆分等本地工具（具体以界面与可选依赖为准）。
- **PDF 走官方路线**：真实 PDF 使用官方 PDF 编辑器；新建 PDF 使用官方表单编辑器，保留原生标签与布局增强。
- **离线可用**：随包内置 Python 3.12.14 与依赖，免装 Python；禁用官方自动更新服务，避免被升级回官方版或破坏内置资源。

## 已知问题与限制

- **新建文档主题继承异常**：新建文档偶尔继承错误主题色（开发期已知，尚未修复）。
- **拖标签/合并边界**：拖出、拖回、合并历史上偶发不稳定，部分修复仍待更多真实使用复测；旧版本退出时偶发无栈崩溃原因未定位。
- **护眼范围**：仅文字编辑器可用；表格、演示、PDF 不提供页面护眼或页面颜色功能。
- **“其余功能”的外部依赖**：Office→图片/PDF/txt 依赖本机 WPS COM，OCR 依赖 Windows OCR 语言包，PDF 渲染依赖 `Windows.Data.Pdf`；缺少依赖时对应功能会提示错误。部分工具仍属早期版本，尚未覆盖批量处理、保留排版 OCR、完整拍照扫描、录屏、翻译等。
- **AI 功能**：需自备模型服务与 API Key，联网与费用由所选服务商决定；本包不含密钥。
- **起始页/最近文档**：部分交互（打开本地文件、最近文档、关闭最后一个文档回起始页）记录不完整，仍属薄弱点，遇到问题请保留日志反馈。
- **自动更新已禁用**：不会自动获得上游安全更新，请关注 ONLYOFFICE 上游安全公告与本项目发布页。
- **无代码签名**：安装程序和可执行文件均未签名，Windows SmartScreen 可能提示“未知发布者”；本项目不提供绕过系统安全提示的保证。
- **共享用户数据目录**：与官方 ONLYOFFICE 共用 `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors`，插件/设置互相影响的风险由使用者知悉。
- **验证范围**：见 [`VALIDATION.md`](VALIDATION.md)。打包、哈希、随包 Python、本地工具服务、安装/静默卸载已在开发机自动验证；1.0.2 另在全新的 Windows 10 x64 虚拟机中通过公开下载、校验、静默安装与首次启动验收。自动验收不等于所有编辑业务的完整 GUI 走查，人工测试范围与已知限制以验证记录为准。

## 许可证与合规

- **AGPLv3**：ONLYOFFICE Desktop Editors、sdkjs、web-apps、core、desktop-sdk、AI Tools/AI Agent 插件以及本修改版（包括 SKYOFFICE 新增的脚本、UI 与文档）整体按 **GNU Affero General Public License v3.0 only** 发布。完整许可证原文见根目录 [`LICENSE`](LICENSE)；上游各组件原有版权声明保留在源码/插件目录中。
- **商标**：AGPLv3 不授予商标权。“ONLYOFFICE”归 Ascensio System SIA 所有，“WPS”归金山办公所有；本项目仅在说明来源与兼容性时提及。
- **随包 Python 与第三方包**：Python 3.12.14（PSF-2.0）、Tcl/Tk 及各 pip 依赖使用各自许可证，并非 AGPL。许可证原文/元数据副本在 [`licenses/python/`](licenses/python/)，并保留在运行时 `extra-tools\python` 内。各包的 SPDX 标识、版本、作者与许可文件对应关系见 [`THIRD-PARTY-NOTICES.md`](THIRD-PARTY-NOTICES.md)。
- **官方插件**：运行时 `editors\sdkjs-plugins` 中保留的官方插件及其内置第三方库的许可证文件原样保留在各插件目录内。
- **对应源码**：见 [`SOURCE-OFFER.md`](SOURCE-OFFER.md)。每个正式版本都应在同一渠道附带 `SKYOFFICE-1.0.2-source.zip`（文档、脚本、安装脚本与 `patches/` 修改文件镜像）；该包**不是**完整上游源码树，正式公开分发前须按 `SOURCE-OFFER.md` 补齐完整对应源码或合规的书面要约。

**免责声明**：本软件按“现状”提供，不附带任何明示或默示担保（含适销性、特定用途适用性、不侵权）。使用本软件处理重要文档前请自行备份；因使用或无法使用本软件造成的损失，作者/贡献者在法律允许范围内不承担责任。完整条款以 `LICENSE` 为准。

## 开发者与维护者

构建环境、仓库结构、上游来源与修改文件镜像、`tools\` 脚本、安装程序打包与验证流程、发布新版本的步骤都在 [`DEVELOPMENT.md`](DEVELOPMENT.md)。发布验证记录见 [`VALIDATION.md`](VALIDATION.md)，版本变化见 [`CHANGELOG.md`](CHANGELOG.md)。

## 致谢

感谢 Ascensio System SIA 与 ONLYOFFICE 开源社区提供优秀的桌面办公套件、sdkjs、web-apps 与构建工具；感谢 Python、Pillow、pypdf、python-docx、python-pptx、openpyxl、lxml、XlsxWriter、Tcl/Tk 等开源项目的维护者；感谢 Inno Setup 的作者与中文翻译维护者。SKYOFFICE 只是站在这些成果之上的个人修改版，所有上游成果的版权与许可仍归各自作者所有。

---

SKYOFFICE 1.0.2 · 2026-12-20 · 基于 ONLYOFFICE Desktop Editors 10.0.0 · AGPL-3.0-only
