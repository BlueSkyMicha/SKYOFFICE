# 更新日志

> 语言 / Language: **简体中文** | [English](CHANGELOG.en.md)

## 1.1.0 — 未发布（CEF 138 开发版）

> 仅 `patches/` 源码镜像与开发机验证已更新；公开 Release 仍为 1.0.3，待完整回归、发布脚本适配与打包后发布。

### 内核升级

- CEF `109.1.18` / Chromium `109.0.5414.120` 升级到 CEF `138.0.33` / Chromium `138.0.7204.169`：适配 FrameId 字符串化、V8 sandbox、`root_cache_path` 等 API；Windows 无 GPU 主机兼容（软件渲染/兼容自重启开关）、标准句柄兼容（空/无效/不可继承的 stdin/stdout/stderr 改为可继承 `NUL`）、启动前清理 Chrome 会话恢复文件。
- 桌面壳与 `ascdocumentscore.dll`、`qtascdocumentscore.dll`、`editors_helper.exe` 同步重建；运行时新增 `bootstrap*.exe`、`dxcompiler.dll`、`dxil.dll`、`v8_context_snapshot.bin`，移除旧 `snapshot_blob.bin`。

### 修复

- 打印后点击「文件」不再停留在打印设置页：5 个编辑器（document / spreadsheet / presentation / pdf / visio）的 `Print.js` 在隐藏打印面板时清除 `FileMenu.active` 中的 `printpreview` 记忆。
- 状态栏左下角页码随滚动热更新：`sdkjs` 在 `OnCalculatePagesPlace` 中按当前可见页变化发出 `asc_onCurrentVisiblePage`，`Statusbar.js` 监听并更新页码，跳转输入框默认值改为当前可见页。
- 任务栏/窗口预览图标按文件类型区分：doc/docx 蓝色 W、xls/xlsx 绿色 X、ppt/pptx 红色 P、pdf/PDF 表单红色 PDF；切换标签时同步更新。
- 资源管理器文件图标：修复便携/自用版 `<ext>_auto_file` ProgID 缺少 `DefaultIcon` 导致回退显示应用主图标的问题（doc 11 / docx 7 / xls 22 / xlsx 10 / ppt 1 / pptx 9 / pdf 5）；提供 `tools\fix_explorer_icons.py` 自动定位当前安装/运行目录并补齐 `DefaultIcon`，只改 `HKCU\Software\Classes` 下的 auto_file 键，不改 UserChoice 默认打开程序。

### 验证与边界

- 开发机已实测 CEF 138 自用副本启动、打印、页码、窗口图标与资源管理器图标；尚未完成发布脚本 CEF 138 文件清单适配、`converter` 等配套二进制评估、完整功能回归与全新 Win10/11 虚拟机验收；**1.1.0 安装包/便携包/源码包尚未生成**。

## 1.0.3 — 2026-12-29（安全加固发布）

### 安全与鉴权

- “其余功能”本地工具服务启用随机部署令牌：安装程序在安装结束前、便携版首次通过 `SKYOFFICE.bat` 启动时运行 `extra-tools\provision_token.py`，为本次部署生成 `extra-tools\api-token.txt` 与 `editors\web-apps\apps\api\documents\oo_extra_token.js`。安装包、便携 zip 与源码 zip **都不包含**这两个令牌文件；升级或重复启动时保留仍然合法的已有令牌，缺失或非法时重新生成。
- `extra_tools_server.py`：启动时读取同目录 `api-token.txt`（32–128 位十六进制），缺失或非法即拒绝启动（fail-closed）；`/api/health`、`/api/options` 与全部操作接口都要求 `X-OO-Tools` 请求头并以常量时间比较令牌，旧版固定 `extra-tools` 请求头不再有效。响应仅接受 `null` / `file://` 页面来源，其它网页来源即使带令牌也被拒绝。
- `extra_tools_server.py` 在处理全部 `OPTIONS` / `GET` / `POST` 前先校验唯一的 `Host` 头：只允许 `127.0.0.1`、`localhost`、`[::1]`，端口必须严格等于实际监听端口（仅默认 80 端口可省略）；缺失、重复、错端口、非规范端口或外域一律返回不带 CORS / JSON 的裸 403，不读请求体、不校验令牌也不执行动作。该白名单是降低 DNS 重绑定风险的纵深防御，不替代令牌校验或 OS 沙箱。
- `oo_extra_ui.js`：从运行时生成的 `oo_extra_token.js` 读取 `window.__OO_EXTRA_TOKEN__` 并自动附带鉴权头；没有令牌时给出可读提示，不再无限轮询。
- **安全边界**：部署令牌用于阻止跨站请求和盲调，**不是操作系统沙箱**；同一用户下的恶意进程仍可读取运行时令牌或直接操作本机文件。仍需保持仅监听回环地址，勿做端口映射或在不可信共享机器上使用。

### 新增与变更

- 新增运行时令牌供应脚本 `extra-tools\provision_token.py`（可审计镜像 `patches\extra-tools\provision_token.py`）：幂等、不打印令牌，只使用标准库。`tools\stage_runtime.ps1` 与 `tools\release.ps1` 暂存时排除令牌文件；`tools\verify_release.ps1` 拒绝便携包/源码包中混入令牌并核对供应脚本存在；`tools\verify_installer.ps1` 校验安装后已生成令牌、两处一致且未随清单分发。
- 保留 `tools\set_extra_tools_token.ps1` 供维护者手动为开发运行时供应或轮换令牌；新增 `patches\extra-tools\` 自写源码镜像（`extra_tools_server.py`、`extra_tools.py`、`provision_token.py`）与 `test_extra_tools_auth.py`（7 项）、`test_extra_tools_host.py`（12 项）回归测试，合计 19 项通过。
- 新增可选崩溃转储诊断脚本 `tools\enable_crash_dumps.ps1`：管理员可为 `DesktopEditors.exe` / `editors.exe` 配置 Windows Error Reporting LocalDumps，默认写 Mini 转储到 `%LOCALAPPDATA%\SKYOFFICE\crash-dumps`；`-Action Status` 只读检查，`-Action Disable` 按首次启用前的备份恢复原值。只写 HKLM 的两个镜像键，不修改其它镜像的配置，不删除已有转储。**转储可能含隐私/令牌，只在本机分析，不要提交或直接公开。** 它只是诊断辅助，不是崩溃修复，也不保证覆盖所有退出路径。随 1.0.3 源码包提供（`tools\*.ps1`），不随安装包/便携包分发。详见 `DEVELOPMENT.md` 第 5.6 节。
- 新增隔离回归测试 `tools\tests\test_enable_crash_dumps.ps1`（50 项断言，在 PowerShell 7 与 Windows PowerShell 5.1 均通过；仅用临时 HKCU 键，不碰真实 WER 配置；随仓库提供，不在源码包内）。
- 版本升为 **1.0.3**。发布产物为 `SKYOFFICE-Setup-1.0.3.exe`、`SKYOFFICE-1.0.3-win64.zip`、`SKYOFFICE-1.0.3-source.zip`、对应 `.sha256` 与 `SHA256SUMS.txt`；1.0.2 已被取代。
- 应用功能与 1.0.2 相同（应用本地 VC++ 运行库、WPS 风格外壳、多主窗标签、护眼阅读、内置 AI 工具与“其余功能”）。

## 1.0.2 — 2026-12-20（安全重建，已被 1.0.3 取代）

### 安全与隐私

- 清除了公开文档、验证记录和随包说明中残留的构建机用户目录路径、Windows 账户名与主机名。
- 新增 `tools\sanitize_binaries.py`：只处理本项目从源码编译的 `converter\DjVuFile.dll`、`converter\icuuc74.dll`、`converter\ooxmlsignature.dll`、`converter\x2t.exe`，把其中的构建机用户目录源路径等长脱敏为通用构建路径 `C:\build\skyoffice\src\…`（NUL 补齐，文件大小和偏移不变）。微软官方签名的 VC++ 运行库及其他第三方签名组件不改写。
- `tools\stage_runtime.ps1` 与 `tools\release.ps1` 在暂存副本写入清单、打包之前自动执行脱敏；`tools\verify_release.ps1` 对发布文档、自写脚本、运行期报告、源码包文本以及上述四个自编译二进制做窄/宽字符隐私复核。检查用的机器名和账户名在运行时从环境读取，不写入公开脚本。
- 重建了公开 Git 历史，使其只从脱敏后的根提交开始，不再包含旧提交中的隐私残留；旧版发布物与旧标签已撤回并清理。**1.0.0 与 1.0.1 均不应再使用或镜像；本页下方旧条目仅作安全审计记录保留。**

### 变更

- 版本升为 **1.0.2**。发布产物为 `SKYOFFICE-Setup-1.0.2.exe`、`SKYOFFICE-1.0.2-win64.zip`、`SKYOFFICE-1.0.2-source.zip`、对应 `.sha256` 与 `SHA256SUMS.txt`；旧产物校验和不再适用。
- 应用功能与 1.0.1 相同，仍包含应用本地 VC++ 运行库，安装无需管理员权限、无需系统级运行库或联网下载。
- 全新 Windows 10 x64 虚拟机的验收结果、实际下载/启动验证和仍待人工走查的项目详见 `VALIDATION.md` / `VALIDATION.en.md`。

## 1.0.1 — 2026-12-20（安装包运行库修复）— 已撤回

### 修复

- 修复在没有单独安装 VC++ 运行库的干净 Windows 10/11 x64 上，安装完成后启动 `DesktopEditors.exe` 提示找不到 `MSVCP140.dll`、`VCRUNTIME140.dll` 等文件的问题。现在安装包与便携包都在 `DesktopEditors.exe` 同目录附带微软官方 **Visual C++ 2015–2022 Redistributable (x64) 14.44.35211.0** 的 12 个未修改运行时 DLL（应用本地加载）。普通用户无需管理员权限、无需联网或另外安装“VC++ 运行库”；随包副本不写入系统目录或注册表，也不覆盖系统已有的更高版本。

### 变更

- `tools\stage_runtime.ps1` 从仓库 `vendor\vc-runtime\x64` 复制官方 x64 运行库并校验；`tools\release.ps1` 在打包前核对版本、文件清单、大小与 SHA-256，缺失或陈旧时拒绝出包；`tools\verify_release.ps1` 与 `tools\verify_installer.ps1` 复核随包副本的哈希、版本与 Microsoft 签名。
- 新增 `vendor\vc-runtime\`：官方 `vc_redist.x64.exe` 的来源 SHA-256、提取说明、[官方运行库许可原文](vendor/vc-runtime/LICENSE.rtf)、[文件清单](vendor/vc-runtime/manifest.json)与 12 个 DLL；许可和归属同时记录在 `THIRD-PARTY-NOTICES.md` / `THIRD-PARTY-NOTICES.en.md`。
- 发布版本号升为 **1.0.1**，产物名为 `SKYOFFICE-Setup-1.0.1.exe`、`SKYOFFICE-1.0.1-win64.zip`、`SKYOFFICE-1.0.1-source.zip`。**该版本因发布文档与自编译二进制残留构建机路径，已被 1.0.2 取代并撤回。** 原 `v1.0.0` 的提交、标签与旧发布物同样不再公开保留。

### 已知问题

> 以下只记录 **已撤回的 1.0.1** 当时的状态，不是当前问题清单；当前状态以 README 的“已修复与已加固 / 已知问题与限制”为准。后续修复与主线加固见本文件顶部的 1.0.3 条目。

- 本补丁只修复安装包随附运行库的打包与安装体验；1.0.0 列出的应用功能与已知问题不变。应用自身仍未做代码签名，完整对应源码归档与公开托管渠道仍待落实，详见 `SOURCE-OFFER.md`。

## 1.0.0 — 2026-12-20（首个公开候选版）— 已撤回

基于 ONLYOFFICE Desktop Editors 10.0.0 的上游记录提交打包。

### 新增

- **中文安装程序**：`SKYOFFICE-Setup-1.0.0.exe`（Inno Setup 6.7.4），每用户安装、无需管理员权限，默认安装到 `%LOCALAPPDATA%\Programs\SKYOFFICE`；安装前显示 AGPLv3 许可证，创建开始菜单与可选桌面快捷方式（工作目录为安装目录），附带简体中文安装/卸载界面与静默卸载。安装程序本身不含在线下载、服务、文件关联或捆绑软件；卸载保留 `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors` 中的用户数据。
- **安装程序构建与验证工具**：`installer\SKYOFFICE.iss`、`installer\ChineseSimplified.isl`、`tools\bootstrap_innosetup.ps1`（固定版本与 SHA-256 获取 Inno Setup）、`tools\verify_installer.ps1`（真实静默安装、快捷方式/注册表、逐文件哈希、启动、静默卸载与清理校验；用独立测试组 `SKYOFFICE-Verify` 与 `_is1` 卸载键做隔离验收）。
- **用户与维护文档分层**：`README.md` 改为普通用户安装/卸载/隐私/已知问题/许可说明；新增 `DEVELOPMENT.md` 说明仓库结构、修改范围、运行时组装、工具脚本、发布流程与维护清单。
- **英文文档**：为 `README.md`、`DEVELOPMENT.md`、`CHANGELOG.md`、`SOURCE-OFFER.md`、`THIRD-PARTY-NOTICES.md` 与 `VALIDATION.md` 新增完整的 `.en.md` 英文版本，中英文文档顶部互链；便携包、安装包与源码包随附两种语言。
- **WPS 风格外观**：新增 WPS 浅色/深色主题（`theme-wps.json`、`theme-wps-dark.json`），统一原生标题栏、标签栏与网页编辑器配色。
- **原生标签栏增强**：支持单行/两行、居左/居中；可通过 `app\DesktopEditors\tabbar.conf` 调整高度、宽度范围、字号与文字颜色；支持多窗口拖出/合并标签（边界问题见已知问题）。
- **护眼绿（文字编辑器）**：页面画布护眼绿 + 光晕/暗角/1px 细线；打印或导出 PDF 时自动临时切回白底，结束后恢复；表格、演示、PDF 不提供页面护眼。
- **自建起始页与空白模板**：新建文字/表格/演示/PDF、打开本地文件、最近文档；中英文双语适配。
- **内置官方 AI 工具**：AI Tools 3.3.1、AI Agent 与 aitools-bridge（取自官方 addon 10.0.0.169）；**不附带任何 API Key**，需自行配置模型服务。
- **顶栏“其余功能 / Other tools”**：内嵌面板 + 本地工具服务（`127.0.0.1:47893`），提供输出为图片/PDF、输出转换（txt）、图片转文字（OCR）、截图取字、扫描风格 PDF、图片转 PDF、PDF 合并/拆分等本地工具；仅文字/表格/演示编辑器显示入口，PDF 不显示。
- **随包便携 Python 3.12.14**：内置 `tkinter`、Pillow、pypdf、python-docx、python-pptx、openpyxl、lxml、XlsxWriter、et_xmlfile、typing_extensions 等，无需系统 Python。
- **新的许可证、来源与合规文档**：`LICENSE`、`NOTICE`、`THIRD-PARTY-NOTICES.md`、`SOURCE-OFFER.md`、`VALIDATION.md`、`patches/` 修改文件镜像、`patches/UPSTREAM.md`。
- **发布与维护工具**：`tools\stage_runtime.ps1`（生成干净运行时）、`tools\release.ps1`（打包便携 zip、安装程序、源码包、清单与校验和）、`tools\verify_release.ps1`（便携/安装程序/源码包解压自检）、`tools\verify_installer.ps1`（真实安装/卸载验收）、`tools\collect_diag.ps1`（可选诊断包）。
- **可移植启动器**：根目录 `SKYOFFICE.bat` 以相对路径启动，不依赖任何开发机目录。

### 修改

- 产品显示名、窗口字标与图标资源更名为 SKYOFFICE；重绘 3 个 SVG 与 8 个 PNG Logo；上游版权与官网链接保留。
- 品牌改名只涉及界面显示与资源，**未修改 `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors` 用户数据目录**，与原版共享。如需隔离请使用独立 Windows 账户或启动前移走/备份该目录。
- 发布文件名统一为 `SKYOFFICE-1.0.0-win64.zip`、`SKYOFFICE-Setup-1.0.0.exe`、`SKYOFFICE-1.0.0-source.zip`，各自带 `.sha256` sidecar，并生成 `SHA256SUMS.txt`；源码包新增 `DEVELOPMENT.md`、`installer/`、全部发布/校验脚本与 `BUILD-MANIFEST.json`。
- PDF 路由回到官方实现：真实 PDF 使用官方 `pdfeditor`（`doctype=pdf&isForm=false`），新建 PDF 使用官方表单编辑器（`doctype=pdf&isForm=true&filetype=pdf`）；撤回实验性自创 PDF 路由/页面配色/护眼。
- 工具栏/主题/打印/日志等运行时细节：新增 `[PRINT]` 诊断日志与 `oo-log.txt`（默认开启，`OO_LOG=0` 关闭）；工具服务日志在 `logs\extra-tools.log`。
- `updatesvc.exe` 重命名为 `updatesvc.exe.disabled`，禁用官方自动更新，防止回弹为官方版。
- 打印失败问题：根因是运行时位于带沙箱 ACL 的目录时 `QPrinter::begin` 的 `StartDoc` 返回错误 183；干净版以独立文件夹分发，普通可写目录解压即可。失败时界面显示 `Failed to start printing (error N).`。

### 移除 / 清理

- 发版运行时剔除开发日志、旧 exe 备份（`*.bak`、`*.prev-*`）、探针文件、`__pycache__`、`.pyc`；不包含用户数据、个人路径、任何 API Key。
- 随包 Python 裁剪 include/libs/Scripts、test、idlelib、ensurepip、venv、pydoc_data、turtledemo、pip、numpy、pandas、dateutil、six、tzdata 等非运行必需内容，以减小体积。

### 已知问题（继承自开发版，未在本次清理中修复）

> 以下仅是 **已撤回的 1.0.0/1.0.1 历史审计快照**，其中标签拖拽串位/黑窗等问题后来已修复；不要把本段当作当前缺陷清单。当前状态见 README 的“已修复与已加固 / 已知问题与限制”。

- 新建文档偶尔继承错误主题色。
- 拖出/拖回/合并标签的边界行为仍需更多真实使用复测；旧版退出偶发无栈崩溃原因未定位。
- 起始页/最近文档部分交互（打开本地文件、最近文档、关闭最后一个文档回起始页）功能不完整。
- “其余功能”部分工具为 MVP：依赖本机 WPS COM、Windows OCR 语言包与 `Windows.Data.Pdf`；尚未覆盖批量处理、保留排版 OCR、完整拍照扫描、录屏、翻译等。
- 未做代码签名；未在本轮完成干净 Windows 虚拟机/GUI 全流程实测，详见 `VALIDATION.md`。
- 完整对应源码归档与公开托管渠道尚未落实，详见 `SOURCE-OFFER.md`。
