# SKYOFFICE 开发与构建维护指南

> 语言 / Language: **简体中文** | [English](DEVELOPMENT.en.md)

本文件面向想复现构建、修改源码或发布新版本的维护者。普通用户只需阅读 [`README.md`](README.md)。

## 1. 来源与版本基线

- **上游基线**：ONLYOFFICE Desktop Editors **10.0.0**（Windows x64），包含 Desktop Editors 桌面壳、sdkjs 编辑器前端、web-apps 应用界面、desktop-sdk 组件，以及官方 AI Tools 3.3.1 / AI Agent 插件。
- **修改版标识**：SKYOFFICE 1.0.2；根目录 `LICENSE` 为 AGPLv3，上游版权与第三方许可保留在对应组件中。
- **商标区分**：SKYOFFICE 是修改版名称，产品界面中的品牌字标和图标已替换；上游“ONLYOFFICE”署名、版权声明和许可证原文不因改名而删除。与 ONLYOFFICE 官方及 WPS 均无隶属或背书关系。
- **补丁镜像**：`patches/` 保存相对上游修改或新增的源码/资源文件（desktop-apps 41 个、desktop-sdk 3 个、sdkjs 4 个、web-apps 14 个）。`patches/nested/*.patch` 是二进制或嵌套资源差异的补充补丁，`patches/UPSTREAM.md` 记录基线来源。**镜像只是修改文件，不是完整上游源码树**；完整对应源码的提供方式见 `SOURCE-OFFER.md`。

## 2. 仓库结构

```text
.
├─ README.md                 面向普通用户的安装、使用、限制与合规说明
├─ DEVELOPMENT.md            本文件
├─ CHANGELOG.md              版本变化
├─ VALIDATION.md             各次发布的自动验证记录与人工待办
├─ LICENSE                   AGPLv3 全文
├─ NOTICE                    修改声明、上游署名与非官方声明
├─ SOURCE-OFFER.md           AGPL 对应源码提供说明（发布前必须阅读）
├─ THIRD-PARTY-NOTICES.md    随包 Python 与第三方包的版本/许可对应表
├─ *.en.md                   上述六份 Markdown 文档的完整英文版本（如 README.en.md）
├─ SKYOFFICE.bat             便携版/运行时根目录启动器
├─ app/DesktopEditors/       组装完成的 Windows x64 运行时（约 8700+ 文件、930 MB 左右）
├─ licenses/python/          Python 与 pip 依赖的许可证/元数据原件
├─ patches/                  相对上游的修改文件镜像与嵌套补丁
├─ vendor/vc-runtime/        官方 Microsoft VC++ 2015–2022 x64 运行库 12 个 DLL、来源清单与许可原文
├─ installer/
│  ├─ SKYOFFICE.iss          Inno Setup 安装脚本
│  └─ ChineseSimplified.isl  随脚本保存的官方简体中文语言文件（固定哈希）
├─ tools/                    构建清理、发布、校验脚本
└─ dist/                     发布物输出目录（打包产物不提交 git）
```

`app/DesktopEditors/` 是**可直接运行的组装结果**，不是 git 子模块。它的桌面可执行文件来自上游编译，前端使用上游工具链编译后的 bundle；本仓库不包含完整 C++/JS 工具链，也不承诺仅凭本仓库就能从零重编译所有上游组件。

## 3. 修改范围总览

以下路径均相对 `patches/`：

- **Desktop 壳（desktop-apps，41 个文件）**
  - `desktop-apps/win-linux/src/cascapplicationmanagerwrapper.cpp/.h`：启动、单实例、自建页面/端口、启动参数与清理。
  - `desktop-apps/win-linux/src/windows/ceditorwindow.cpp`、`cmainwindow.cpp/.h`、`cwindowbase.cpp/.h`、`cmainwindowimpl.cpp`：窗口、标题栏、主题、标签栏宿主、起始页与主窗口布局。
  - `desktop-apps/win-linux/src/components/ctabbar.cpp/.h`、`asctabwidget.cpp/.h`、`ctabundockevent.h`、`documentmanager.h`：WPS 风格标签栏、单行/两行、居中、拖出/合并。
  - `desktop-apps/win-linux/src/cthemes.cpp`、`res/styles/*.json`、`res/styles/tabbar.qss`：浅色/深色主题、标签样式、护眼主题。
  - `desktop-apps/win-linux/src/ceditortools.cpp/.h`、`platform_win/taskdialogtheme.cpp`、`clogger.cpp/.h`、`cupdatemanager.cpp`、`main.cpp` 等：顶栏“其余功能”、日志、更新禁用等。
  - `desktop-apps/win-linux/res/icons/*`：SKYOFFICE 图标与字标。
  - 其中 `oo_ccomptr_shim.h` 属于编译兼容层；实际是否参与当前二进制编译以发布构建记录为准。
- **desktop-sdk（3 个文件）**：`ChromiumBasedEditors/lib/src/cefview.cpp`、`lib/qt_wrapper/src/qcefview.cpp`、`lib/include/cefview.h`，主要涉及 PDF/CEF 视图与原生标签、布局。
- **sdkjs（4 个文件）**：`word/api.js`、`word/Drawing/DrawingDocument.js`、`word/Drawing/HtmlPage.js`、`common/Drawings/CommonController.js`，提供文字编辑器的护眼页面与打印/导出临时白底。
- **web-apps（14 个文件）**：`apps/common/main/lib/controller/Themes.js`、`util/utils.js`、`resources/themes/theme-wps*.json`、`themes.json`；`documenteditor/.../ViewTab.js` 等；`spreadsheeteditor`、`presentationeditor`、`pdfeditor` 的样式/入口；`apps/api/documents/index.html`、`oo_extra_ui.js`、`oo_extras.js`（本地工具顶栏与起始页脚本）。
- **自写运行时新增**（不来自上游，源码位于 `app/DesktopEditors/` 内，并纳入 source zip）：
  - `SKYOFFICE.bat` 与 `extra-tools\launch.cmd`；
  - `extra-tools\extra_tools_server.py`、`extra_tools.py`：本地 AI/导出/OCR/PDF 工具的本地 HTTP 服务与工具实现；
  - `extra-tools\ocr_win.ps1`、`office_export.ps1`、`pdf_render.ps1`：Windows OCR、WPS COM 导出、`Windows.Data.Pdf` 渲染桥接；
  - `extra-tools\tabbar.conf`：标签栏外观配置；
  - 起始页相关 HTML/JS/CSS/图片、品牌图标等静态资源。

> 详细到每个函数的改动说明请直接看补丁文件与嵌套 `.patch`。修改时请保持“上游源码 → 补丁镜像 → 编译后的运行时”一致，不要只改 `app/` 中已编译绑定而忘记更新 `patches/`。

## 4. 运行时组装

`tools/stage_runtime.ps1` 把开发机上的运行时整理成**干净、可分发**的 `app/DesktopEditors`（或指定目标）：

```powershell
pwsh -File tools\stage_runtime.ps1 `
  -SourceRuntime 'D:\path\to\upstream-desktop-editors' `
  -PythonHome    'D:\path\to\extra-tools\python' `
  -Destination   'C:\path\to\SKYOFFICE\app\DesktopEditors' `
  -Force
```

参数说明：

- `-SourceRuntime`（必填）：已完成修改和编译的上游 Desktop Editors 运行时目录（含 `DesktopEditors.exe`）。
- `-PythonHome`（必填）：内嵌 Python 3.12.14 的发行目录，需含 `python.exe` 及 `Lib\site-packages`。
- `-Destination`：默认 `app\DesktopEditors`；会先清空旧目标。
- `-VcRuntimeDir`：可选，默认 `vendor\vc-runtime\x64`；必须与 `vendor\vc-runtime\manifest.json` 的官方 14.44.35211.0 x64 清单逐文件一致。
- `-Force`：允许目标已存在时覆盖。

脚本做六件事：

1. **复制运行时（排除敏感/临时项）**：源目录必须是已经包含全部修改、自写脚本与静态资源且可运行的 Desktop Editors 运行时；脚本用 `robocopy /E` 整体复制，再排除名为 `logs`、`__pycache__` 的目录，以及 `editors.exe.bak`、`editors.exe.prev-*`、`oo-log.txt`、`oo-boot-probe.txt`、`python-path.txt`、`*.pyc`、`*.pyo`。它不做源码编译，也不会自动从 `patches/` 合成运行时。
2. **复制应用本地 VC++ 运行库**：先验证 `vendor\vc-runtime\manifest.json` 是官方 `14.44.35211.0` x64 的 12 个 CRT DLL 且哈希/大小一致，再把它们复制到运行时根目录（与 `DesktopEditors.exe` 同目录）。这不需要管理员权限、不运行 VC++ 安装器、不写系统目录/注册表；不要用开发机 `System32` 的 DLL 代替。
3. **复制并裁剪内嵌 Python**：把 `-PythonHome`（含 `python.exe`、`pythonw.exe`、`Lib\site-packages\PIL`）复制到 `extra-tools\python`，排除 `__pycache__`/字节码，并裁剪自写工具不用的部分：`include`、`libs`、`Scripts`；标准库 `test`、`idlelib`、`ensurepip`、`venv`、`pydoc_data`、`turtledemo`；site-packages 中的 `numpy`、`pandas`、`dateutil`、`six`、`tzdata`、`pip`。保留自写工具实际需要的标准库 `tkinter`、`Pillow`、`pypdf`、`python-docx`（含 `lxml`、`typing_extensions`）、`python-pptx`（含 `XlsxWriter`）、`openpyxl`（含 `et_xmlfile`）及其许可证文件。
4. **写入随包配置**：生成无 BOM 的 `extra-tools\python-path.txt`（内容固定为 `extra-tools\python\pythonw.exe`）和 `extra-tools\launch.cmd`（用 `%~dp0python\python.exe` 相对路径启动；找不到时回退系统 `python`）。脚本依赖的 `.py`/`.ps1`/`.cmd`/静态资源与根目录 `SKYOFFICE.bat` 需已包含在 `-SourceRuntime` 中。
5. **脱敏自编译二进制**：调用 `tools\sanitize_binaries.py`，只检查/改写本项目从源码编译出的 `converter\DjVuFile.dll`、`converter\icuuc74.dll`、`converter\ooxmlsignature.dll`、`converter\x2t.exe`。其中的绝对用户目录源路径会被等长替换为通用构建路径 `C:\build\skyoffice\src\…` 并以 NUL 补齐；文件大小与偏移不变，官方签名 DLL（含随包 VC++ 运行库）绝不改写。脚本要求系统 `python` 可用，否则中止。
6. **自检与统计**：确认输出中不存在 `editors.exe.bak`、`oo-log.txt`、`oo-boot-probe.txt`、`logs\extra-tools.log`、`logs\screenshot_ocr.png`、`editors.exe.prev-*`、`*.pyc`、`__pycache__`，复核应用根目录 12 个 VC++ DLL 的哈希，并输出文件数与总大小。

**干净性要求**：`app\DesktopEditors` 不得包含 `oo-log.txt`、`oo-boot-probe.txt`、`logs\`、旧版 `*.log`、个人配置、API Key、带开发者用户名的脚本或绝对路径。自建工具运行时才生成日志，发布前若启动过 `app` 内程序，务必清理生成物再打包。

## 5. 工具脚本

| 脚本 | 用途 | 常用调用 |
| --- | --- | --- |
| `tools\stage_runtime.ps1` | 从开发运行时组装干净运行时 | 见上节 |
| `tools\sanitize_binaries.py` | 脱敏四个自编译转换器二进制中的构建机路径；`--check` 只读复核 | `python tools\sanitize_binaries.py app\DesktopEditors --check` |
| `tools\bootstrap_innosetup.ps1` | 下载并校验官方 Inno Setup 6.7.4 到 `.buildtools\InnoSetup-6.7.4` | `pwsh -File tools\bootstrap_innosetup.ps1` |
| `tools\release.ps1` | 一键生成发布物 | `pwsh -File tools\release.ps1 -Version 1.0.2` |
| `tools\verify_release.ps1` | 校验便携 zip、清单、干净性、随包 Python 与源码包 | `pwsh -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.2-win64.zip` |
| `tools\verify_installer.ps1` | 静默安装/启动/卸载真实校验安装程序 | `pwsh -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.2.exe` |
| `tools\collect_diag.ps1` | 收集排障信息到指定目录 | `pwsh -File tools\collect_diag.ps1 -OutputDir D:\diag` |

所有脚本要求 **PowerShell 7+**。`.buildtools/` 被 git 忽略，只保存本机下载的构建工具（Inno Setup），不纳入发布物。

### 5.1 准备 Inno Setup

```powershell
pwsh -File tools\bootstrap_innosetup.ps1
```

- 版本固定为 **6.7.4**；从官方地址下载 `innosetup-6.7.4.exe`，同时校验下载文件与 `installer\ChineseSimplified.isl` 的固定 SHA-256。
- 静默安装到 `.buildtools\InnoSetup-6.7.4`（当前用户，不建图标），已存在 `ISCC.exe` 时跳过。
- 脚本使用 `curl.exe`（Windows 10/11 自带），不可用时回退 `Invoke-WebRequest`。若网络受限，可手动下载官方安装包放到 `.buildtools\downloads\innosetup-6.7.4.exe` 后重跑。
- 也可用 `-InstallDir` 指定安装位置，或自备 Inno Setup 6.7.4 并直接调用 `ISCC.exe`。`release.ps1` 会优先使用环境变量 `ISCC_PATH` 指向的 `ISCC.exe`；未设置时依次查找 `.buildtools\InnoSetup-6.7.4\ISCC.exe`、`%LOCALAPPDATA%\Programs\Inno Setup 6\ISCC.exe`、Program Files 下的 `Inno Setup 6\ISCC.exe`。

### 5.2 发布流程（维护者）

发布前确认：`app\DesktopEditors` 为最新干净运行时；`README.md`、`DEVELOPMENT.md`、`CHANGELOG.md`、`SOURCE-OFFER.md`、`THIRD-PARTY-NOTICES.md`、`VALIDATION.md` 及各自对应的 `.en.md` 英文版本、`NOTICE`、`licenses\python\` 已更新；工作区改动已提交并打版本 tag。

```powershell
# 在仓库根目录，PowerShell 7
pwsh -File tools\bootstrap_innosetup.ps1
pwsh -File tools\release.ps1 -Version 1.0.2

# 校验便携包 + 源码包 + 哈希 + 干净性 + 随包 Python
pwsh -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.2-win64.zip

# 校验安装包（真实静默安装、文件哈希、快捷方式/注册表、启动、卸载清理）
pwsh -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.2.exe
```

`release.ps1` 的 7 个阶段：

1. **预检**：确认版本格式、运行时关键文件与文档齐全、`vendor\vc-runtime\manifest.json` 及其 12 个官方 14.44.35211.0 x64 DLL 与仓库副本、暂存运行时根目录副本的大小/哈希一致、运行时无禁止残留（`__pycache__`、历史日志/探针、`*.pyc/*.pyo/*.bak`、`*.prev-*`、`extra-tools\logs`）、补丁镜像至少 62 个修改文件、许可材料与安装脚本存在、`ISCC.exe` 可用；读取 git commit/tag/dirty 并写入清单。脚本本身不会因工作树 dirty 中止，正式发布须先提交并打 tag，`verify_release.ps1` 默认会拒绝 dirty 清单。
2. **暂存运行时并脱敏**：用 `robocopy`（不 `/MIR`）复制 `app\DesktopEditors` 到 `dist\stage\<name>`，再放入十四份仓库文档（六份 Markdown 的中英文版本，另加 `NOTICE`、`LICENSE`）、根目录 `SKYOFFICE.bat`、`patches\`、`licenses\` 与 `vendor\`（VC++ 运行库来源清单/许可；便携版不包含 `tools\`、`installer\` 或 `.buildtools\`）。生成清单前对暂存副本运行 `tools\sanitize_binaries.py`，因此运行中的开发副本可以保持原样，而进入 zip/安装程序的四个自编译二进制已经不含构建机用户目录路径。
3. **生成清单**：逐文件计算大小与 SHA-256，写入暂存的 `build-manifest.json`（文件数、总字节、gitCommit、gitTag、gitDirty、builtAtUtc 等）。
4. **生成便携 zip**：`dist\SKYOFFICE-1.0.2-win64.zip` → 同名 `.sha256`。
5. **编译安装程序**：调用 `ISCC.exe`，传入 `/DAppVersion`、`/DVersionInfoVersion`、`/DStageDir`、`/DOutputDir`、`/DOutputBaseFilename`，产出 `dist\SKYOFFICE-Setup-1.0.2.exe` → `.exe.sha256`。便携暂存目录在压缩/编译后删除。
6. **生成源码 zip**：`dist\SKYOFFICE-1.0.2-source.zip` 包含文档、`.gitignore`、`SKYOFFICE.bat`、`tools/` 下的 `.ps1`/`.py`、`patches/`、`licenses/`、`installer/`（含 ISS 与中文语言文件）、`vendor\vc-runtime\`（官方 DLL、许可与清单）、`BUILD-MANIFEST.json` 以及 `runtime-extras/` 下的自写运行时新增；**不包含**完整上游源码树。
7. **写校验汇总**：`dist\SHA256SUMS.txt` 列出安装程序、便携 zip、源码 zip 三项 SHA-256。

### 5.3 安装程序设计（`installer\SKYOFFICE.iss`）

- **形态**：Inno Setup 6.7.4，简体中文向导；安装程序是“安装包装器”，把压缩的运行时解压安装到用户目录。它不是单文件绿色 exe。
- **权限与位置**：`PrivilegesRequired=lowest`、`ArchitecturesAllowed=x64compatible`、`ArchitecturesInstallIn64BitMode=x64compatible`、`MinVersion=10.0`；默认 `{localappdata}\Programs\SKYOFFICE`（当前用户，无需管理员）。`AppId` 固定 GUID，后续版本必须沿用。
- **安装内容**：`{#StageDir}\*` 全部运行时文件（含清单、许可证、文档）；安装前显示仓库根 `LICENSE`（AGPLv3，脚本内 `LicenseFile=..\LICENSE`，相对脚本目录，经 `/D` 调用同样成立）。
- **快捷方式**：开始菜单 `SKYOFFICE` 文件夹含主程序、README 与卸载；额外任务 `desktopicon` 默认勾选创建桌面快捷方式；所有快捷方式 `WorkingDir={app}`，确保随包 Python 与相对路径可用。
- **默认禁用项**：不写 HKLM、不注册文件关联/协议、不安装服务/计划任务、不捆绑其他软件、不启用自动更新、不做在线下载。
- **升级**：相同 `AppId` 与默认目录直接覆盖安装；`AppVersion`/`VersionInfoVersion` 由 `release.ps1` 注入版本。
- **卸载**：附带 `unins000.exe`；删除安装目录、开始菜单/桌面快捷方式、卸载登记，以及运行时自动生成的 `oo-log.txt`、`oo-boot-probe.txt`、`logs\`、`extra-tools\logs\`、`__pycache__`。**不删除** `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors` 中的用户数据/设置/恢复文件；如需清除请按 README 手动处理。用户若同时运行程序，卸载器会按 Inno 默认行为处理。
- **签名**：当前没有 Authenticode 代码签名；`verify_installer.ps1` 会如实记录签名状态为 NotSigned，Windows 可能显示“未知发布者”。
- **语言文件**：`installer\ChineseSimplified.isl` 为官方简体中文翻译原样副本，固定 SHA-256 在 `bootstrap_innosetup.ps1` 中校验，请勿随意改动。

### 5.4 校验脚本说明

`verify_release.ps1`（便携与源码包）：

1. 比对便携 zip 的 `*.sha256`；若未传 `-SkipInstaller`，同时校验 `SKYOFFICE-Setup-<ver>.exe` 的 sidecar、`SHA256SUMS.txt` 三项文件名与哈希；
2. 解压到隔离临时目录；
3. 逐文件核对 `build-manifest.json` 的大小与 SHA-256；
4. 检查必需文件、品牌/许可材料、无凭据/历史日志等禁止残留；隐私检查覆盖双方文档、自写脚本、运行期报告（若存在）与源码包文本，并用窄/宽字符扫描四个自编译二进制的绝对用户目录路径；机器名/账号名由当前环境变量动态取得，公开脚本不内置个人标识；
5. 用随包 Python 对依赖（Pillow、pypdf、python-docx、python-pptx、openpyxl、lxml、xlsxwriter、tkinter 等）执行 import 与语法冒烟；
6. 若存在同名源码包，校验其哈希、清单、关键条目（含 `DEVELOPMENT.md`、`installer/`、全部工具脚本与 `tools\sanitize_binaries.py`）与 commit 一致性，并对源码包内项目自写文本执行同样的隐私扫描；
7. 最终检查与汇总。
   - `-AllowDirty` 仅用于开发预演，正式发布不应使用。

`verify_installer.ps1`（真实安装/卸载）：

1. 校验安装程序哈希 sidecar、记录 Authenticode 状态；若系统已有真实 SKYOFFICE 安装/快捷方式/默认目录则拒绝运行，避免破坏用户安装。
2. 在隔离临时目录静默安装：`/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /CURRENTUSER /DIR=<temp> /GROUP=SKYOFFICE-Verify /TASKS=desktopicon /LOG=<log>`。
3. 验证开始菜单/桌面快捷方式的目标、参数与 `WorkingDirectory`，以及 `HKCU\...\Uninstall\{AppId}_is1` 中的 DisplayName/DisplayVersion/UninstallString；Inno Setup 会为卸载键追加 `_is1`。安装脚本必须保留开始菜单组选项页（`DisableProgramGroupPage=no`），否则 Inno Setup 会忽略 `/GROUP`。
4. 按安装后的 `build-manifest.json` 逐文件校验 SHA-256（允许 `unins*.exe/dat/msg` 等安装器生成物）；检查无禁止残留。
5. 启动安装后的 `DesktopEditors.exe`（默认把 `LOCALAPPDATA`/`APPDATA` 指向隔离 profile，避免写真实用户目录），等待进程/日志/主窗口出现，只结束安装目录内的测试进程。
6. 静默卸载并等待目录、快捷方式、卸载注册项清除；失败时保留日志与目录便于排查，成功后清理测试目录。
7. `-SkipLaunch` 可跳过第 5 步。脚本不会卸载/重装真实用户安装。

**注意**：`verify_installer.ps1` 的启动冒烟只验证安装后的程序能启动，不代表完整 GUI 功能验收。正式公开前仍建议在全新 Windows 虚拟机按 `VALIDATION.md` 的人工清单复测安装向导、开始菜单、主界面编辑保存、AI 工具与卸载。

### 5.5 诊断收集

`tools\collect_diag.ps1 -OutputDir D:\diag [-AppDir <runtime>]` 收集日志（`oo-log.txt`、`logs\extra-tools.log`）、关键配置与版本信息到指定目录，默认不外传。发给维护者前请自行脱敏路径与文档名。

## 6. 常见维护任务

### 修改桌面壳或前端

1. 在对应上游子仓库（desktop-apps、desktop-sdk、sdkjs、web-apps）按上游方式恢复开发环境并应用 `patches/`、`patches/nested/*.patch`。
2. 修改并编译：Desktop 壳需上游完整的 Windows MSVC/Qt/CEF 构建环境生成 `DesktopEditors.exe` 与相关 DLL；sdkjs/web-apps 用上游 grunt/打包流程生成 `editors\sdkjs`、`editors\web-apps` 下的 bundle。
3. 把最新改动同步回 `patches/` 镜像（新增文件也要加入），重新生成嵌套补丁；更新 `patches/UPSTREAM.md` 如有基线变化。
4. 用 `stage_runtime.ps1` 重新组装干净运行时，跑 `release.ps1` + 两个校验脚本，并在真实桌面验证相应交互。

### 修改“其余功能”工具

源码在 `app\DesktopEditors\extra-tools\*.py/*.ps1`（并纳入 source zip 与运行时）。修改后至少验证：

- 随包 Python 下语法/导入通过（`verify_release.ps1` 的冒烟与 `py_compile`）；
- 本地服务在 `127.0.0.1:47893` 可启动、退出清理无残留；日志脱敏；
- 对应功能在编辑器顶栏可触发，缺少 WPS/Windows OCR 时提示可读；
- 不要把用户文档上传到外部服务；AI 工具仅使用用户自行配置的模型端点。

### 修改安装脚本或发布脚本

- 修改 `installer\SKYOFFICE.iss` 后至少做一次试编译和 `verify_installer.ps1` 全流程；任何新的安装阶段文件要同步加入 `release.ps1` 的 staging 清单与 `verify_release.ps1` 的期望项。
- `release.ps1` 与 `verify_release.ps1` 对文件名约定是耦合的：`SKYOFFICE-Setup-<ver>.exe`、`SKYOFFICE-<ver>-win64.zip`、`SKYOFFICE-<ver>-source.zip`、`*.sha256`、`SHA256SUMS.txt`；改命名需同步校验脚本、README 与 CHANGELOG。
- 不要把 `.buildtools/`、`dist/stage/`、测试安装目录提交进 git。

## 7. 发布检查清单

- [ ] `git status` 干净，改动已在目标 commit，tag 指向该 commit。
- [ ] `app\DesktopEditors` 无日志/临时文件/个人路径/密钥；`LICENSE`、`NOTICE`、`THIRD-PARTY-NOTICES.md`、`licenses\python\` 最新。
- [ ] `patches/` 与运行时实际修改一致；`patches\UPSTREAM.md` 基线准确。
- [ ] `SOURCE-OFFER.md` 的源码提供承诺已落实：同一渠道可下载完整对应源码（含上游树与构建脚本）或合规书面要约；当前 source zip 仅为修改镜像，**不能单独满足 AGPL 对完整对应源码的要求**。
- [ ] 更新 `CHANGELOG.md` 与 `DOCS`/README 中的版本号、文件名和已知问题；中英文文档（`*.md` 与 `*.en.md`）内容同步，语言切换与跨文档链接可达。
- [ ] 在干净环境运行 `bootstrap_innosetup.ps1`、`release.ps1`、`verify_release.ps1`、`verify_installer.ps1`，把结果写入 `VALIDATION.md` 与 `VALIDATION.en.md`。
- [ ] 在全新 Windows 10/11 x64 虚拟机做一次人工验收（见 `VALIDATION.md`）：安装向导、许可证显示、桌面/开始菜单启动、打开并保存 DOCX/XLSX/PPTX/PDF、护眼打印、AI 工具、本地工具、卸载与用户数据保留。
- [ ] 上传 `dist` 下安装程序、便携 zip、源码 zip、两个 sidecar 与 `SHA256SUMS.txt`；不要把测试日志或个人文件带入发布。

## 8. 许可与合规提醒

- 本仓库整体以 **AGPL-3.0-only** 发布；新增的 Python 脚本、PowerShell 工具、安装脚本与文档同样受 AGPL 约束（除非文件内另有明确声明）。
- 第三方 Python 包、Tcl/Tk、官方 AI Tools 插件内第三方库各有自己的许可证，详见 `THIRD-PARTY-NOTICES.md`、`licenses\python\` 与运行时插件目录内的许可文件；不要删除这些声明。
- 上游 ONLYOFFICE 及官方插件的版权声明必须保留；SKYOFFICE 品牌替换不等于获得上游商标授权，也不得暗示官方背书。
- 对外分发（尤其收费或作为网络服务提供）前请阅读 `LICENSE` 与 `SOURCE-OFFER.md`，确保对应源码提供与安装信息（installation information）义务得到满足。本文不构成法律意见；有商业/合规疑问请咨询专业律师及上游权利人。

---

最后更新：2026-12-20（SKYOFFICE 1.0.2）
