# SKYOFFICE 开发与构建维护指南

> 语言 / Language: **简体中文** | [English](DEVELOPMENT.en.md)

本文件面向想复现构建、修改源码或发布新版本的维护者。普通用户只需阅读 [`README.md`](README.md)。

## 1. 来源与版本基线

- **上游基线**：ONLYOFFICE Desktop Editors **10.0.0**（Windows x64），包含 Desktop Editors 桌面壳、sdkjs 编辑器前端、web-apps 应用界面、desktop-sdk 组件，以及官方 AI Tools 3.3.1 / AI Agent 插件。
- **修改版标识**：SKYOFFICE 1.0.3（当前发布物）；根目录 `LICENSE` 为 AGPLv3，上游版权与第三方许可保留在对应组件中。1.0.3 已包含本地工具服务的随机部署令牌、`X-OO-Tools` 校验与严格 `Host` 校验，详见 `CHANGELOG.md`。
- **商标区分**：SKYOFFICE 是修改版名称，产品界面中的品牌字标和图标已替换；上游“ONLYOFFICE”署名、版权声明和许可证原文不因改名而删除。与 ONLYOFFICE 官方及 WPS 均无隶属或背书关系。
- **补丁镜像**：`patches/` 保存相对上游修改或新增的源码/资源文件（desktop-apps 41 个、desktop-sdk 3 个、sdkjs 4 个、web-apps 14 个，共 62 个上游镜像文件）。`patches/nested/*.patch` 是二进制或嵌套资源差异的补充补丁，`patches/UPSTREAM.md` 记录基线来源。`patches/extra-tools/` 另存放自写本地工具服务的可审计源码镜像与测试（不属于上游修改）。**镜像只是修改文件，不是完整上游源码树**；完整对应源码的提供方式见 `SOURCE-OFFER.md`。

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
├─ patches/                  相对上游的修改文件镜像、自写本地工具源码与嵌套补丁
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

- **Desktop 壳（desktop-apps，48 个文件）**
  - `desktop-apps/win-linux/src/cascapplicationmanagerwrapper.cpp/.h`：启动、单实例、自建页面/端口、启动参数与清理。
  - `desktop-apps/win-linux/src/windows/ceditorwindow.cpp`、`cmainwindow.cpp/.h`、`cwindowbase.cpp/.h`、`cmainwindowimpl.cpp`：窗口、标题栏、主题、标签栏宿主、起始页与主窗口布局。
  - `desktop-apps/win-linux/src/components/ctabbar.cpp/.h`、`asctabwidget.cpp/.h`、`ctabundockevent.h`、`documentmanager.h`：WPS 风格标签栏、单行/两行、居中、拖出/合并。
  - `desktop-apps/win-linux/src/cthemes.cpp`、`res/styles/*.json`、`res/styles/tabbar.qss`：浅色/深色主题、标签样式、护眼主题。
  - `desktop-apps/win-linux/src/ceditortools.cpp/.h`、`platform_win/taskdialogtheme.cpp`、`clogger.cpp/.h`、`cupdatemanager.cpp`、`main.cpp` 等：顶栏“其余功能”、日志、更新禁用，以及 CEF 138 兼容自重启/标准句柄兼容。
  - `desktop-apps/win-linux/src/utils.h`、`src/prop/utils.cpp`、`resources.qrc`、`res/icons/file_*.ico`：按文件类型区分窗口/任务栏图标（doc 蓝、sheet 绿、ppt/pdf 红）；`res/icons/*` 另含 SKYOFFICE 图标与字标。
  - 其中 `oo_ccomptr_shim.h` 属于编译兼容层；实际是否参与当前二进制编译以发布构建记录为准。
- **desktop-sdk（3 个文件）**：`ChromiumBasedEditors/lib/src/cefview.cpp`、`lib/qt_wrapper/src/qcefview.cpp`、`lib/include/cefview.h`，主要涉及 CEF 138 API 适配、PDF/CEF 视图与原生标签、布局。
- **sdkjs（4 个文件）**：`word/api.js`、`word/Drawing/DrawingDocument.js`、`word/Drawing/HtmlPage.js`、`common/Drawings/CommonController.js`，提供文字编辑器的护眼页面、打印/导出临时白底与滚动可见页事件。
- **web-apps（20 个文件）**：`apps/common/main/lib/controller/Themes.js`、`util/utils.js`、`resources/themes/theme-wps*.json`、`themes.json`；`documenteditor/.../ViewTab.js`、`Statusbar.js` 等；`documenteditor`/`spreadsheeteditor`/`presentationeditor`/`pdfeditor`/`visioeditor` 的 `Print.js` 打印菜单复位；`spreadsheeteditor`、`presentationeditor`、`pdfeditor` 的样式/入口；`apps/api/documents/index.html`、`oo_extra_ui.js`、`oo_extras.js`（本地工具顶栏与起始页脚本）。
- **自写运行时新增**（不来自上游；可审计源码镜像位于 `patches/extra-tools/`，运行时位于 `app/DesktopEditors/`，并纳入 source zip）：
  - `SKYOFFICE.bat` 与 `extra-tools\launch.cmd`；
  - `extra-tools\extra_tools_server.py`、`extra_tools.py`：本地 AI/导出/OCR/PDF 工具的本地 HTTP 服务与工具实现；公开镜像为 `patches/extra-tools/extra_tools_server.py`、`extra_tools.py`，回归测试为 `test_extra_tools_auth.py` 与 `test_extra_tools_host.py`；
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

**干净性要求**：`app\DesktopEditors` 不得包含 `oo-log.txt`、`oo-boot-probe.txt`、`logs\`、旧版 `*.log`、个人配置、API Key、带开发者用户名的脚本或绝对路径。`stage_runtime.ps1` 与 `release.ps1` 还会排除运行时令牌 `extra-tools\api-token.txt`、`editors\web-apps\apps\api\documents\oo_extra_token.js`；开发运行时里存在它们不影响暂存，但**绝不能进入任何发布归档**。自建工具运行时才生成日志，发布前若启动过 `app` 内程序，务必清理生成物再打包。

## 5. 工具脚本

| 脚本 | 用途 | 常用调用 |
| --- | --- | --- |
| `tools\stage_runtime.ps1` | 从开发运行时组装干净运行时 | 见上节 |
| `tools\sanitize_binaries.py` | 脱敏四个自编译转换器二进制中的构建机路径；`--check` 只读复核 | `python tools\sanitize_binaries.py app\DesktopEditors --check` |
| `tools\bootstrap_innosetup.ps1` | 下载并校验官方 Inno Setup 6.7.4 到 `.buildtools\InnoSetup-6.7.4` | `pwsh -File tools\bootstrap_innosetup.ps1` |
| `tools\release.ps1` | 一键生成发布物 | `pwsh -File tools\release.ps1 -Version 1.0.3` |
| `tools\verify_release.ps1` | 校验便携 zip、清单、干净性、随包 Python 与源码包 | `pwsh -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.3-win64.zip` |
| `tools\verify_installer.ps1` | 静默安装/启动/卸载真实校验安装程序 | `pwsh -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.3.exe` |
| `tools\set_extra_tools_token.ps1` | 为开发运行时生成本地工具服务随机令牌并同步前端令牌脚本；只写被 git 忽略的运行时，不打印令牌 | `pwsh -File tools\set_extra_tools_token.ps1 -RuntimeDir app\DesktopEditors` |
| `extra-tools\provision_token.py` | 运行时随包的令牌供应脚本：安装程序与 `SKYOFFICE.bat` 首次启动时调用，幂等生成/保留 `api-token.txt` 与 `oo_extra_token.js`，不打印令牌 | `extra-tools\python\python.exe extra-tools\provision_token.py`（工作目录任意） |
| `tools\collect_diag.ps1` | 收集排障信息到指定目录 | `pwsh -File tools\collect_diag.ps1 -OutputDir D:\diag` |
| `tools\enable_crash_dumps.ps1` | 崩溃诊断（需管理员）：为 `DesktopEditors.exe` / `editors.exe` 配置 WER LocalDumps，默认 Mini 转储；可查看并恢复原配置 | `pwsh -File tools\enable_crash_dumps.ps1 -Action Status`；启用见 5.6 |

构建、发布与校验脚本要求 **PowerShell 7+**；`tools\enable_crash_dumps.ps1` 仅用 Windows 自带接口，兼容 Windows PowerShell 5.1 与 PowerShell 7+。`.buildtools/` 被 git 忽略，只保存本机下载的构建工具（Inno Setup），不纳入发布物。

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
pwsh -File tools\release.ps1 -Version 1.0.3

# 校验便携包 + 源码包 + 哈希 + 干净性 + 随包 Python
pwsh -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.3-win64.zip

# 校验安装包（真实静默安装、文件哈希、快捷方式/注册表、启动、卸载清理）
pwsh -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.3.exe
```

`release.ps1` 的 7 个阶段：

1. **预检**：确认版本格式、运行时关键文件（含 `extra-tools\provision_token.py`）与文档齐全、`vendor\vc-runtime\manifest.json` 及其 12 个官方 14.44.35211.0 x64 DLL 与仓库副本、暂存运行时根目录副本的大小/哈希一致、运行时无禁止残留（`__pycache__`、历史日志/探针、`*.pyc/*.pyo/*.bak`、`*.prev-*`、`extra-tools\logs`）、补丁镜像至少 62 个修改文件、许可材料与安装脚本存在、`ISCC.exe` 可用；读取 git commit/tag/dirty 并写入清单。脚本本身不会因工作树 dirty 中止，正式发布须先提交并打 tag，`verify_release.ps1` 默认会拒绝 dirty 清单。
2. **暂存运行时并脱敏**：用 `robocopy`（不 `/MIR`）复制 `app\DesktopEditors` 到 `dist\stage\<name>`（排除令牌文件 `api-token.txt` / `oo_extra_token.js`，并在复制后复核它们不存在），再放入十四份仓库文档（六份 Markdown 的中英文版本，另加 `NOTICE`、`LICENSE`）、根目录 `SKYOFFICE.bat`、`patches\`、`licenses\` 与 `vendor\`（VC++ 运行库来源清单/许可；便携版不包含 `tools\`、`installer\` 或 `.buildtools\`）。生成清单前对暂存副本运行 `tools\sanitize_binaries.py`，因此运行中的开发副本可以保持原样，而进入 zip/安装程序的四个自编译二进制已经不含构建机用户目录路径。
3. **生成清单**：逐文件计算大小与 SHA-256，写入暂存的 `build-manifest.json`（文件数、总字节、gitCommit、gitTag、gitDirty、builtAtUtc 等）。
4. **生成便携 zip**：`dist\SKYOFFICE-1.0.3-win64.zip` → 同名 `.sha256`。便携包**不含**部署令牌文件。
5. **编译安装程序**：调用 `ISCC.exe`，传入 `/DAppVersion`、`/DVersionInfoVersion`、`/DStageDir`、`/DOutputDir`、`/DOutputBaseFilename`，产出 `dist\SKYOFFICE-Setup-1.0.3.exe` → `.exe.sha256`。便携暂存目录在压缩/编译后删除。
6. **生成源码 zip**：`dist\SKYOFFICE-1.0.3-source.zip` 包含文档、`.gitignore`、`SKYOFFICE.bat`、`tools/` 下的 `.ps1`/`.py`、`patches/`、`licenses/`、`installer/`（含 ISS 与中文语言文件）、`vendor\vc-runtime\`（官方 DLL、许可与清单）、`BUILD-MANIFEST.json` 以及 `runtime-extras/` 下的自写运行时新增；**不包含**完整上游源码树。
7. **写校验汇总**：`dist\SHA256SUMS.txt` 列出安装程序、便携 zip、源码 zip 三项 SHA-256。

### 5.3 安装程序设计（`installer\SKYOFFICE.iss`）

- **形态**：Inno Setup 6.7.4，简体中文向导；安装程序是“安装包装器”，把压缩的运行时解压安装到用户目录。它不是单文件绿色 exe。
- **权限与位置**：`PrivilegesRequired=lowest`、`ArchitecturesAllowed=x64compatible`、`ArchitecturesInstallIn64BitMode=x64compatible`、`MinVersion=10.0`；默认 `{localappdata}\Programs\SKYOFFICE`（当前用户，无需管理员）。`AppId` 固定 GUID，后续版本必须沿用。
- **安装内容**：`{#StageDir}\*` 全部运行时文件（含清单、许可证、文档）；安装前显示仓库根 `LICENSE`（AGPLv3，脚本内 `LicenseFile=..\LICENSE`，相对脚本目录，经 `/D` 调用同样成立）。安装包**不含**部署令牌文件。
- **部署令牌供应**：安装结束前，`[Run]` 用随包 `extra-tools\python\python.exe` 执行 `{app}\extra-tools\provision_token.py`（`runhidden waituntilterminated`，静默安装也会执行），为本次安装生成 `extra-tools\api-token.txt` 与 `oo_extra_token.js`；脚本幂等，升级时保留仍然合法的已有令牌。
- **快捷方式**：开始菜单 `SKYOFFICE` 文件夹含主程序、README 与卸载；额外任务 `desktopicon` 默认勾选创建桌面快捷方式；所有快捷方式 `WorkingDir={app}`，确保随包 Python 与相对路径可用。
- **默认禁用项**：不写 HKLM、不注册文件关联/协议、不安装服务/计划任务、不捆绑其他软件、不启用自动更新、不做在线下载。
- **升级**：相同 `AppId` 与默认目录直接覆盖安装；`AppVersion`/`VersionInfoVersion` 由 `release.ps1` 注入版本；安装末尾的令牌供应步骤会保留有效令牌。
- **卸载**：附带 `unins000.exe`；删除安装目录（含安装时生成的令牌文件）、开始菜单/桌面快捷方式、卸载登记，以及运行时自动生成的 `oo-log.txt`、`oo-boot-probe.txt`、`logs\`、`extra-tools\logs\`、`__pycache__`。**不删除** `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors` 中的用户数据/设置/恢复文件；如需清除请按 README 手动处理。用户若同时运行程序，卸载器会按 Inno 默认行为处理。
- **签名**：当前没有 Authenticode 代码签名；`verify_installer.ps1` 会如实记录签名状态为 NotSigned，Windows 可能显示“未知发布者”。
- **语言文件**：`installer\ChineseSimplified.isl` 为官方简体中文翻译原样副本，固定 SHA-256 在 `bootstrap_innosetup.ps1` 中校验，请勿随意改动。

### 5.4 校验脚本说明

`verify_release.ps1`（便携与源码包）：

1. 比对便携 zip 的 `*.sha256`；若未传 `-SkipInstaller`，同时校验 `SKYOFFICE-Setup-<ver>.exe` 的 sidecar、`SHA256SUMS.txt` 三项文件名与哈希；
2. 解压到隔离临时目录；
3. 逐文件核对 `build-manifest.json` 的大小与 SHA-256；
4. 检查必需文件（含 `extra-tools\provision_token.py`）、品牌/许可材料、无凭据/历史日志等禁止残留；**拒绝**便携包与源码包中出现 `api-token.txt` / `oo_extra_token.js`；隐私检查覆盖双方文档、自写脚本、运行期报告（若存在）与源码包文本，并用窄/宽字符扫描四个自编译二进制的绝对用户目录路径；机器名/账号名由当前环境变量动态取得，公开脚本不内置个人标识；
5. 用随包 Python 对依赖（Pillow、pypdf、python-docx、python-pptx、openpyxl、lxml、xlsxwriter、tkinter 等）执行 import 与语法冒烟；
6. 若存在同名源码包，校验其哈希、清单、关键条目（含 `DEVELOPMENT.md`、`installer/`、全部工具脚本与 `tools\sanitize_binaries.py`）与 commit 一致性，对源码包内项目自写文本执行同样的隐私扫描，并拒绝任何混入源码包的 `api-token.txt` / `oo_extra_token.js` 运行时令牌文件；
7. 最终检查与汇总。
   - `-AllowDirty` 仅用于开发预演，正式发布不应使用。

`verify_installer.ps1`（真实安装/卸载）：

1. 校验安装程序哈希 sidecar、记录 Authenticode 状态；若系统已有真实 SKYOFFICE 安装/快捷方式/默认目录则拒绝运行，避免破坏用户安装。
2. 在隔离临时目录静默安装：`/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /SP- /CURRENTUSER /DIR=<temp> /GROUP=SKYOFFICE-Verify /TASKS=desktopicon /LOG=<log>`。
3. 验证开始菜单/桌面快捷方式的目标、参数与 `WorkingDirectory`，以及 `HKCU\...\Uninstall\{AppId}_is1` 中的 DisplayName/DisplayVersion/UninstallString；Inno Setup 会为卸载键追加 `_is1`。安装脚本必须保留开始菜单组选项页（`DisableProgramGroupPage=no`），否则 Inno Setup 会忽略 `/GROUP`。
4. 按安装后的 `build-manifest.json` 逐文件校验 SHA-256（允许 `unins*.exe/dat/msg` 等安装器生成物）；校验安装器已生成合法令牌、`api-token.txt` 与 `oo_extra_token.js` 一致，且两者不在清单/归档中；检查无禁止残留。
5. 启动安装后的 `DesktopEditors.exe`（默认把 `LOCALAPPDATA`/`APPDATA` 指向隔离 profile，避免写真实用户目录），等待进程/日志/主窗口出现，只结束安装目录内的测试进程。
6. 静默卸载并等待目录、快捷方式、卸载注册项清除；失败时保留日志与目录便于排查，成功后清理测试目录。
7. `-SkipLaunch` 可跳过第 5 步。脚本不会卸载/重装真实用户安装。

**注意**：`verify_installer.ps1` 的启动冒烟只验证安装后的程序能启动，不代表完整 GUI 功能验收。正式公开前仍建议在全新 Windows 虚拟机按 `VALIDATION.md` 的人工清单复测安装向导、开始菜单、主界面编辑保存、AI 工具与卸载。

### 5.5 诊断收集

`tools\collect_diag.ps1 -OutputDir D:\diag [-AppDir <runtime>]` 收集日志（`oo-log.txt`、`logs\extra-tools.log`）、关键配置与版本信息到指定目录，默认不外传。发给维护者前请自行脱敏路径与文档名。

### 5.6 崩溃转储（仅诊断）

`tools\enable_crash_dumps.ps1` 可让 Windows Error Reporting（WER）在 `DesktopEditors.exe` 或 `editors.exe` 发生未处理的原生异常时写用户态转储，用于取得崩溃调用栈。它是诊断辅助，不是修复，也不保证覆盖所有退出路径（绕过 WER 的路径不会生成转储）。脚本只写 `HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps` 下这两个镜像名的键，因此启用/恢复需要提升权限的 PowerShell；`-Action Status` 只读，不写注册表，也不影响其他镜像的已有配置（不要改用 HKCU，WER 不读取它）。

在管理员 PowerShell 中运行 `pwsh -File tools\enable_crash_dumps.ps1`：默认 `-DumpType 1`（Mini）与 `-DumpCount 5`，目录为 `%LOCALAPPDATA%\SKYOFFICE\crash-dumps`。Mini 通常足够看原生栈；仅确有必要时才显式指定 `-DumpType 2`（Full），它可能很大且包含更多进程内存。首次启用前，脚本把原始值、值类型（REG_SZ / REG_EXPAND_SZ / REG_DWORD 等）及缺失状态备份到同一注册表键；重复启用只更新设置，不覆盖最初的备份。`-Action Disable` 会恢复原值与原类型、删除原本不存在的受管值，并保留其他设置；脚本不会删除已经生成的 `.dmp` 文件。

启用后完全退出并重启 SKYOFFICE，复现一次崩溃或异常退出，再查看转储目录。**转储可能包含文档内容、本机路径、凭据或令牌等敏感内存数据**：只在本机用 WinDbg 或 Visual Studio 分析，发给别人前先审查是否含隐私，切勿提交到 git。默认目录在仓库之外；若用 `-DumpFolder` 指向仓库内，请先把该目录加入 `.gitignore`。官方语义见 <https://learn.microsoft.com/en-us/windows/win32/wer/collecting-user-mode-dumps>。

脚本的隔离回归测试不写真实 WER 配置：`pwsh -NoProfile -File tools\tests\test_enable_crash_dumps.ps1`（50 项断言；Windows PowerShell 5.1 也可运行）。它只在 HKCU 临时键和系统临时目录中验证启用、重复启用、原值/类型恢复、损坏备份/外来标记拒绝及原子预检，并在结束时清理。

## 6. 常见维护任务

### 维护多主窗架构：高风险点与排查清单

多主窗是 SKYOFFICE 对外壳改得最深、也最容易回归的一块。用户看到的说明见 [`README.md`](README.md#多主窗生命周期重点)；本节面向要改 C++ 壳的维护者。以下路径都相对于恢复后的上游源码树，对应补丁在 `patches/desktop-apps/win-linux/src/` 下。

**先记住当前实现，而不是想象中的“完全重构”**

- 一个进程里仍只有一个 `CAscApplicationManagerWrapper`。它用 `m_vecMainWindows` 登记所有真正的 `CMainWindow`，每个窗有自己的 `CAscTabWidget`/`CTabBar`；真正的文档视图住在 `CTabPanel`（内含 `QCefView`/`CCefView`）里。
- 旧的 `m_pMainWindow` / `mainWindow()` 还大量存在于兼容路径中，主要指向首窗/默认窗；`activeMainWindow()` 也不代表系统当前真正激活的任意一扇窗。新增代码不要用它来定位“发来这个事件的窗”或“要关闭的窗”。
- `CDocumentManager`（`patches/.../components/documentmanager.h`）是 header-only 的单例登记/查询工具，用来跟踪 `panel → host window`，默认开启、`OO_DOCMGR=0` 可 no-op。它**不是**文档所有者，不负责销毁、迁移或关闭；别把生命周期逻辑塞进它却不清理登记。
- 旧式 `CEditorWindow`（`m_vecEditors`）和 `CMainWindow` 两套窗口仍共存。正常拖出标签/合并主窗走 `CMainWindow`，但历史路径、独立编辑器窗口和退出检查仍会碰到 `m_vecEditors`；`onMainWindowClose()` 只有在 `mainWindows().empty() && m_vecEditors.empty()` 时才退出。

**1. 建窗：起始页底座不是可选项**

- 新建真正的主窗必须走 `createMainWindow(rect, /*bWithStartPanel*/ true)`；拖出的新窗同样必须为 `true`。少了起始页会让 `m_pMainWidget` 为空，`attachEditor()` 的延迟布局或切回起始页时可能空指针崩溃/黑屏。
- 窗口创建后由 `registerMainWindow()` 加入登记表；`aboutToClose` 应接到 `onMainWindowClose()`，`destroyed` 应接 `unregisterMainWindow()`。不要绕过外壳另建一个“看起来像主窗”的顶层控件，也不要手工把它塞进列表却不接信号。
- 每扇主窗的主题属于窗口。拖出新窗时从**来源窗**继承 `uiTheme`，不要直接用全局 `themes().current()` 当每窗状态；新窗初始窗口矩形按来源窗可用矩形平移 `(50,50)`，不要擅自改成最大化的派生几何。

**2. 找宿主：别再回到“首窗就是一切”**

- 跨窗定位用 `mainWindowForHandle()`、`mainWindowForView(viewId)`、`mainWindowForPanel(panel)`；关闭排队用 `onQueueCloseWindow()` 的 `handle` 查实际窗口；`onMainWindowClose()` 用信号的 `sender()`，拿不到才回退。
- 新增 CEF 回调、主题变更、窗口动作路由时先确认手里的 `viewId`/`panel`/`handle` 是哪扇窗的。旧代码里 `mainWindow()->...` 的单窗假设是串窗、误关其他窗、主题错乱的最常见来源。改到旧路径时，要在多窗场景回归，而不是只测首窗。
- `mainWindowForPanel()` 不是简单 `parentWidget()` 一层：`CTabPanel` 外面还包着标签栈的 wrapper，需要沿父链找到所属的 `CAscTabWidget` 再反查登记表。标签外层的包装控件会被替换/销毁，不要把它的裸指针长期缓存。

**3. 拖出：同步派发、重入与索引错位**

- 拖出链路是：`CTabBar::tabUndock` → `CAscTabWidget` 的槽 → `CTabUndockEvent` → wrapper 的 `event()`。槽在派发**之前**要保存旧状态、预占被拖标签的索引/临时锁住 pin/drop 相关状态；`CTabBarPrivate::undockDispatching` 负责在同步派发期间挡住标签条鼠标事件。`createMainWindow → attachEditor → show → bringToTop → captureMouse` 会触发 `LayoutRequest`/处理事件循环，历史上正是在这里重入，导致同一个标签被两次 undock、用错旧索引、标签条和页面栈错位，最终出现整窗或整页黑窗。
- 如果要改 `CTabBar` 的事件过滤或 `tabUndock` 的派发方式，请保留防重入语义，或改成更彻底的异步方案并重新设计所有状态：现有代码依赖同步返回后的成功/失败分支。`undockDispatching` 的所有退出路径都要复位；异常提前 return 漏复位会把后续拖拽全部吞掉。
- 拖出前先校验单标签（`source->tabWidget()->count() <= 1` 时忽略）、源窗/目标面板归属（`mainWindowForPanel(panel)` 若已有宿主且不是源窗则丢弃）。一个 `CTabPanel`/CEF view 同时被两窗引用会产生双重删除和幽灵标签。
- 在释放/置位路径不要“把标签挪回旧下标”。历史上 Release 构建与调试构建行为不同，旧槽被邻标签占用后移回去造成重叠；修法是按记录好的**最终槽**归位，并重新对齐 `CAscTabWidget` 的页面栈与 `CTabBar`。
- 搬的是同一个 `CTabPanel`，不是新建 view。迁移期间要先把 CEF 宿主信息切到标签模式（`SetParentWidgetInfo {widgetType:"tab", captionHeight:0}`），挂载后及时发 `window:features {skiptoparea:0, singlewindow:false}`；漏发可能让页面还按独立窗口/旧标题区布局。新窗显示后要先 `QCoreApplication::sendPostedEvents(nullptr, QEvent::LayoutRequest)` 再算 `tabRect`/抓取偏移，否则布局尚未完成时 `tabRect` 无效，用户会看到标签瞬移或抓取点漂移。
- 只对搬走的空壳 wrapper 做 `deleteLater()`，绝不要在 `tabUndock` 同步栈内直接 `delete` 正在处理的控件/面板。`captureMouse()` 和几何/置前顺序改变后，都要重新用真实鼠标验证。

**4. 拖回合并：200ms 定时器、落点与失败分支**

- 合并由主窗移动触发：`CMainWindow::event(QEvent::Move)` → `editorWindowMoving(handle, 全局坐标)` → `Drop::validate_drop`。`drop_handle` / `drop_timer` 是静态的，意味着同时只应有一次合并过程；新拖拽开始前要清理旧计时器/旧 handle，窗口销毁时 `QPointer` 或显式判空，别让定时器回调打到悬空指针。
- 目标筛选条件（可见、非最小化、非源窗、光标在标签条的可放置区域、未被其他窗口遮挡）要成组理解。只改其中一处（例如为落点预览放宽命中区域）会造成“看起来能放、实际放不进去”或隔着别的窗口错误合并。
- `drop_timeout = 200ms`，光标移动会重置比较/计时；左键提前松开也会直接触发。调大/调小不是纯手感变化：太短会在用户路过时误并，太长会卡住释放后的合并。改这个值要同步测快速拖动、悬停、取消、松手。
- 落点计算用全局光标映射到目标 `CTabBar`，再由 `tabIndexAt` 与 `tabRect` 中线决定前/后。**标签间隙或标签条空白处 `tabIndexAt` 可能返回 -1，当前实现会追加到目标末尾**；这是已知边界，不是承诺可任意插在间隙。要做精确落点/插入指示线，需要同时改命中测试、插入索引和绘制，并覆盖中英文 README 的说明。
- `pinMainWindowToTab(source, target)` 先 `source->hide()`，再从 `widget(0)` 循环取出 `CTabPanel`：`removeWidget(wrapper)` → CEF 宿主设为 tab → `target->attachEditor(panel, insert_pos)` → 递增插入位置。源窗多标签保持原顺序；成功的面板要发 `window:features` 并把目标窗 `uiTheme` 发过去。不要先删 wrapper 再找 panel，也不要把 `insert_pos` 写成 `-1` 而丢掉落点。
- 失败分支：某次 `attachEditor` 返回失败时，只把**当前失败的面板**挂回源窗并显示；前面已经弄过去的不回滚，且这不是事务。若未来需要原子回滚，必须重新设计目标窗新增页的逆操作并避免 CEF view 双宿主，不能靠循环再 attach 一遍。
- 搬完后的聚焦用 `QPointer<CMainWindow>` 守住再 `QTimer::singleShot(100, ...)`；空源窗必须用 `QTimer::singleShot(0, source->close())` 延后关闭，不能在搬运循环里同步 `delete source`。否则会打断 Qt 信号栈或误删仍在循环里的状态。源窗还剩文档时要在失败/部分成功后正确 `show()`，不能一律隐藏或一律关闭。
- `Drop` 里还保留 `CEditorWindow` → `pinWindowToTab()` 的旧路径。重构合并函数时别只改 `CMainWindow` 分支而把旧窗口分支删掉或改坏；退出检查也仍看 `m_vecEditors`。

**5. 关闭与退出：队列、异步 CEF 确认和顺序**

- `CMainWindow::closeEvent()` 不能直接 delete 或 `accept()`：它把 `{CLOSE_QUEUE_WIN_TYPE_MAIN, size_t(this)}` 放进 `closeQueue` 后 `ignore()`。由 `onQueueCloseWindow()` 用 `mainWindowForHandle(t.handle)` 找**被点的实际窗口**，再调用它的 `close()`。直接绕过队列会破坏与旧式编辑器窗口关闭的互斥/重入保护，也会让 `launchAppClose()` 误以为还有窗。
- `CMainWindow::close()` 首先置 `m_isCloseAll=true`：空标签直接隐藏并发 `aboutToClose`；多文档窗按用户设置可能先问“还有多个文档，仍要关窗吗”；然后**从后往前**遍历标签，已 closed/processed 的跳过，未处理的先 `trySaveDocument()`。选 `Cancel` 必须 `AscAppManager::cancelClose()` 并立即 return，后续标签不能再动；已关闭的标签无法因后来取消而恢复，这是当前异步流程的真实语义，别把它描述成所有标签原子关闭。
- 单个标签真正可关后的收口是 `onEditorAllowedClose(uid)`：只在该 `CMainWindow` 里按 `uid` 找索引，移除 wrapper、`deleteLater()`、删标签条项、更新标题/统计，并仅在 `m_pTabs->count()==0 && m_isCloseAll` 时发 `aboutToClose()`。**普通关闭最后一个标签不应触发整窗关闭/进程退出**；漏判 `m_isCloseAll` 或漏删标签条会造成幽灵标签、索引漂移。
- `onMainWindowClose()` 从 `sender()` 取实际主窗，注销并 `deleteLater()`；只有 `mainWindows().empty() && m_vecEditors.empty()` 才 `launchAppClose()`，否则只记 remaining 并继续。不要修改成“关任意一窗就退出”，也不要误用 `mainWindow()` 把别的窗口删掉。
- 退出阶段仍有已知风险：历史记录出现过关最后主窗时访问冲突 `0xc0000005`、关窗/切页时 `0xe06d7363`，没有 dump/调用栈，后续正常退出未稳定复现，不能当作已修。`launchAppClose()` 在可关时可能 `aboutToQuit` 并异步 `QTimer::singleShot(0, DestroyCefView(-1))`；若调整窗口/CEF view 的销毁顺序，重点测：关首窗但保留第二窗、关非首窗、取消未保存文档、首窗/次窗都是多标签、最后窗退出。尽量在带符号/可抓 dump 的环境复现，不要只凭一次“没崩”判断修好。
- 整个关闭路径大量使用 `deleteLater()`、`PROCESSEVENTS()`、异步 CEF 回调与 `closeQueue`。在 close/closed 回调里访问 `sender`、`MTab`、`panel` 前先确认对象仍存活；不要新增会同步 `delete` 主窗或 view 的代码。

**6. 主题、窗口状态与宿主登记**

- 每窗主题由 `CMainWindow::uiTheme` 维护；拖出继承来源窗，合并时每个并入面板收到目标窗的 `uitheme:changed`，`window:features` 也要更新为标签模式。不要把主题变更广播到所有窗来“统一”，那会破坏每窗主题。
- 已知未修：全局 `CThemes` 仍是单例，记录最后切换的主题，因此窗内新建文档可能继承错主题。它与拖出/并入的宿主切换是两回事；若未来重构主题，保留每窗语义并单独复测新建文档流程。
- `CDocumentManager::bindHost(window)` 在当前实现里于搬移、标签重排/交换、标签数变化后校正登记。新增移动路径若漏调，会造成 `[DM]` 记录漂移或调试工具误报宿主；登记项保存的是裸指针式面板/宿主信息，面板删除要确保 `unregisterDocument` 走到。它只是诊断设施，不能反过来作为唯一生命周期依据。
- 每窗状态（窗口几何、主题、起始页、标签检查等）都跟着 `CMainWindow`。向全局单例迁移/读取前先问“这个状态应该属于文档还是窗口”；文档编辑状态属于 `CTabPanel`/CEF view，窗口装饰属于 `CMainWindow`。

**7. 改完必须怎么测、看哪行日志**

- 多主窗是纯 C++/Qt 外壳行为，改前端 JS、只替换 `app/` 下的编译产物无法修复此类问题；必须改上游 desktop-apps 源码、更新 `patches/` 镜像并重新编译发布（见本节末尾的通用维护流程）。没有自动 UI 拖拽测试，发布前的安装启动冒烟覆盖不到拖拽回归。
- 至少手工覆盖：Windows 10/11 x64；单标签窗/2、3、4+ 标签窗；把首标签、中间标签、末标签拖出成新窗；从最大化/还原/普通尺寸的源窗拖出；新窗与目标窗浅色/深色主题不同；把整窗停在目标标签条约 200ms、提前松开、停在标签左右半区和间隙/末尾；不同 DPI 或多显示器；连续拖出+合并 4 次以上；多标签源窗整体并入后顺序正确；并入后拖回原窗；合并后马上操作被并入文档。关闭流程另测：取消未保存提示、多标签整窗取消、关首窗留次窗、关最后一个窗退出、旧式 `CEditorWindow` 仍可用。
- 运行目录 `oo-log.txt` 的相关标记：`[TAB] undock`、`[MW] undock ignored/…`、`[DROP] validate/matched/covered/callback merge/merge result`、`[DM]`（宿主不一致/登记）、`[CLOSE] queue main window / main window aboutToClose / closed, remaining / last main window closed -> quit`、`[CRASH]`。出现黑窗时优先查 `[TAB]`/`[DROP]` 后标签条与页面栈是否同序，再看是否因为新代码触发同步事件/提前删除。
- 历史事故复盘（2026-12-17 前后）：真实拖拽连续多次后出现标签串位/黑窗，根源包括 Release 把移动标签放回旧槽导致与邻标签重叠、同步 undock 中重入 `CTabBar` 用错索引。修复已进当前补丁，但人工复测未闭环、旧退出崩溃无栈；改动此区域后应在 `VALIDATION.md` 更新真实测试范围，不要只写“已验证”。

### 修改桌面壳或前端

1. 在对应上游子仓库（desktop-apps、desktop-sdk、sdkjs、web-apps）按上游方式恢复开发环境并应用 `patches/`、`patches/nested/*.patch`。
2. 修改并编译：Desktop 壳需上游完整的 Windows MSVC/Qt/CEF 构建环境生成 `DesktopEditors.exe` 与相关 DLL；sdkjs/web-apps 用上游 grunt/打包流程生成 `editors\sdkjs`、`editors\web-apps` 下的 bundle。
3. 把最新改动同步回 `patches/` 镜像（新增文件也要加入），重新生成嵌套补丁；更新 `patches/UPSTREAM.md` 如有基线变化。
4. 用 `stage_runtime.ps1` 重新组装干净运行时，跑 `release.ps1` + 两个校验脚本，并在真实桌面验证相应交互。

### 修改“其余功能”工具

公开仓库中的可审计源码镜像在 `patches\extra-tools\*.py`（前端补丁镜像为 `patches\web-apps\apps\api\documents\oo_extra_ui.js`）；组装运行后的文件在 `app\DesktopEditors\extra-tools\*.py/*.ps1`，并纳入 source zip 与运行时。修改后先同步两处源码，再重新组装运行时，并至少验证：

- 随包 Python 下语法/导入通过（`verify_release.ps1` 的冒烟与 `py_compile`）；
- 本地服务在 `127.0.0.1:47893` 可启动、退出清理无残留；日志脱敏；
- 对应功能在编辑器顶栏可触发，缺少 WPS/Windows OCR 时提示可读；
- 不要把用户文档上传到外部服务；AI 工具仅使用用户自行配置的模型端点。
- **本地服务鉴权约定**：`extra_tools_server.py` 必须在启动时读取同目录 `api-token.txt`（32–128 位十六进制），缺失或非法就 fail-closed；`/api/health`、`/api/options` 和全部操作接口都要校验 `X-OO-Tools`，使用常量时间比较，并且只接受 `null` / `file://` 页面来源（不信任任意本地网页）。不要恢复旧的无鉴权接口或旧固定请求头。同时在全部 `OPTIONS` / `GET` / `POST` 处理之前先校验唯一的 `Host` 头：只允许 `127.0.0.1`、`localhost`、`[::1]`，端口必须严格等于实际监听端口（仅默认 80 允许省略）；缺失、重复、错端口、非规范端口或外域一律返回不带 CORS / JSON 的裸 403，不读请求体、不校验令牌也不执行动作。Host 白名单是降低 DNS 重绑定风险的纵深防御，不能用它替代令牌校验。
- 发布包不携带令牌：运行时随包 `extra-tools\provision_token.py` 由安装程序（`SKYOFFICE.iss` 的 `[Run]`）与便携启动器 `SKYOFFICE.bat` 首次启动时调用，幂等生成/保留 `extra-tools\api-token.txt` 和 `editors\web-apps\apps\api\documents\oo_extra_token.js`，不会打印令牌；镜像在 `patches\extra-tools\provision_token.py`。开发时可继续用 `pwsh -File tools\set_extra_tools_token.ps1 -RuntimeDir app\DesktopEditors` 手动供应或 `-Force` 轮换。这两个文件不得提交、不得进入任何发布归档；`stage_runtime.ps1`、`release.ps1`、`verify_release.ps1`、`verify_installer.ps1` 均已对此设防。
- 在镜像目录运行 `python patches\extra-tools\test_extra_tools_auth.py` 复核 7 项鉴权回归：健康检查需令牌、`null`/`file://` 来源放行、带有效令牌仍拒绝 HTTP 来源、CORS 预检限来源、POST 在动作前验令牌、有效令牌可达无害路由、非法令牌文件 fail-closed。再运行 `python patches\extra-tools\test_extra_tools_host.py` 复核 12 项 Host 回归：本机 IPv4 / `localhost` / `[::1]` 带正确端口放行，默认 80 可省略端口，跨域与重绑定主机即使带有效令牌也被拒绝，重复、缺失、错端口及伪装主机均被拒绝，且拒绝发生在动作前、响应为不带 CORS 的裸 403；两套合计 19 项通过。**令牌不是 OS 沙箱**：只能降低跨站与盲调风险，不能防御同用户下能读取运行时文件或直接访问本机资源的恶意进程。

### 修改安装脚本或发布脚本

- 修改 `installer\SKYOFFICE.iss` 后至少做一次试编译和 `verify_installer.ps1` 全流程；任何新的安装阶段文件要同步加入 `release.ps1` 的 staging 清单与 `verify_release.ps1` 的期望项。
- `release.ps1` 与 `verify_release.ps1` 对文件名约定是耦合的：`SKYOFFICE-Setup-<ver>.exe`、`SKYOFFICE-<ver>-win64.zip`、`SKYOFFICE-<ver>-source.zip`、`*.sha256`、`SHA256SUMS.txt`；改命名需同步校验脚本、README 与 CHANGELOG。
- 不要把 `.buildtools/`、`dist/stage/`、测试安装目录提交进 git。

## 7. 发布检查清单

- [ ] `git status` 干净，改动已在目标 commit，tag 指向该 commit。
- [ ] `app\DesktopEditors` 无日志/临时文件/个人路径/密钥；`LICENSE`、`NOTICE`、`THIRD-PARTY-NOTICES.md`、`licenses\python\` 最新。
- [ ] 发布归档不含 `api-token.txt` / `oo_extra_token.js`；安装程序与便携 `SKYOFFICE.bat` 首次启动能按部署生成令牌，`verify_installer.ps1` 已核对。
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

最后更新：2026-12-29（SKYOFFICE 1.0.3）
