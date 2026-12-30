# 验证记录

> 语言 / Language: **简体中文** | [English](VALIDATION.en.md)

> 状态：**SKYOFFICE 1.0.3（安全加固发布）是当前版本。** 本记录顶部是 1.0.3 的自动验收结果；第 1–4 节保留为已发布 1.0.2 的历史验收事实，不回写。最终安装包、便携包和源码包的 SHA-256 以 Release 页面的 `SHA256SUMS.txt`、各 `.sha256` 与自动生成的 `VERIFY-REPORT*.md` 为准；本文不嵌入会随打包变化的成品哈希。

> 开发中：`patches/` 已包含下一版 1.1.0（CEF 138 开发版）改动，开发机验证见下方 §0.1；公开 Release 仍为 1.0.3，1.1.0 发布物尚未打包。

## 0.1 1.1.0 开发版验证（未发布，2026-12-30）

| 项目 | 执行方式 | 实际结果 |
| --- | --- | --- |
| CEF 138 自用副本启动 | 在独立外置副本上以 `启动 ONLYOFFICE.bat` / `启动 ONLYOFFICE（大字号）.bat` 启动 | 通过：正常创建主窗与文档标签；修复无 GPU 主机的兼容自重启与标准句柄兼容（空/无效/不可继承的 stdin/stdout/stderr 接可继承 `NUL`） |
| 打印与菜单 | 26 页文档执行打印；打桩 `asc_Print` 后经 CDP 检查 `FileMenu.active` | 通过：打印 `EndPaint ok` / `print finished ok=1`；隐藏打印面板后清除 `printpreview`，再次点击「文件」回到默认面板 |
| 状态栏页码 | 26 页文档用鼠标滚轮向下滚动，读取状态栏左下角 | 通过：页码由第 4 页自动更新为第 10 页，无需点击 |
| 窗口/任务栏图标 | 分别打开 docx / xlsx / pptx / pdf，读取 48×48 窗口图标主色 | 通过：docx 蓝、xlsx 绿、pptx 红、pdf 红；同窗新开 docx 标签图标随标签切换为蓝 |
| 资源管理器文件图标 | 检查 `DesktopEditors.exe` 内嵌图标（索引 5/7/9/10）并修复 `auto_file` ProgID 的 `DefaultIcon` | 通过：内嵌图标颜色正确；`doc/docx/xls/xlsx/ppt/pptx/pdf` 的 `auto_file` 已写入对应 `DefaultIcon`；未改动默认打开程序（UserChoice） |
| 尚未完成 | 完整功能回归（导出/PDF/多主窗拖标签/AI 工具/英文模式/护眼）、`converter` 等配套二进制评估、`release.ps1`/`verify_release.ps1` 的 CEF 138 文件清单适配、打包与全新 Win10/11 虚拟机验收 | **1.1.0 安装包/便携包/源码包尚未生成；公开 Release 仍为 1.0.3** |

## 0. 1.0.3 验证（2026-12-29）

1.0.3 在 1.0.2 基础上纳入本地工具服务鉴权加固（随机部署令牌、`X-OO-Tools` 校验、`null` / `file://` 来源限制、严格 `Host` 校验）、按部署生成令牌的供应脚本，以及可选的崩溃转储诊断脚本。发布包本身不包含任何令牌文件。

| 项目 | 执行方式 | 实际结果 |
| --- | --- | --- |
| 回归测试 | `python patches\extra-tools\test_extra_tools_auth.py`；`python patches\extra-tools\test_extra_tools_host.py`；`pwsh -File tools\tests\test_enable_crash_dumps.ps1`；`node --check` 前端补丁 | 鉴权 7/7、Host 12/12（合计 19 项）通过；WER 脚本 50 项断言通过；前端 JS 语法检查通过 |
| 令牌供应脚本 | 临时运行时目录执行 `extra-tools\python\python.exe extra-tools\provision_token.py`，重复执行并在写入非法令牌后重试 | 生成 64 位十六进制令牌与匹配的 `oo_extra_token.js`；重复执行保留原令牌；非法文件被重新生成；输出不打印令牌 |
| 干净标签构建 | `pwsh -NoProfile -File tools\release.ps1 -Version 1.0.3` | 退出码 0；最终清单 `version=1.0.3`、`gitTag=v1.0.3`、`gitDirty=false`、`fileCount=8771`（约 932.8 MiB 未压缩，精确字节见 `build-manifest.json`）；安装包约 408.8 MB，便携 zip 约 483.5 MB，源码包 176 个文件约 2.6 MB |
| 独立发布包校验 | `pwsh -NoProfile -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.3-win64.zip` | 通过：三件产物哈希一致；8,771 / 8,771 个文件与清单大小/SHA-256 一致；便携包与源码包均不含 `api-token.txt` / `oo_extra_token.js`，且包含 `provision_token.py`；随包 VC++ 运行库 12/12 哈希与 Microsoft 签名有效；随包 Python 3.12.14 导入与语法冒烟通过；源码包隐私扫描通过 |
| 安装器实际安装/卸载 | `pwsh -NoProfile -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.3.exe` | 通过：静默安装、快捷方式/工作目录、卸载登记、8,771 个文件哈希一致；安装结束前已生成随机令牌且 `api-token.txt` 与 `oo_extra_token.js` 一致、两者不在清单中；启动冒烟通过；静默卸载后安装目录（含令牌文件）完全清理；安装器仍为 `NotSigned` |
| 尚未完成 | 全新 Windows 10/11 x64 虚拟机复验 | 1.0.3 仅完成开发机自动验收；第 3 节的 Win10 虚拟机结果只覆盖 1.0.2，需在虚拟机中复测 1.0.3 的安装、首次启动与“其余功能”令牌生成 |

历史状态校准（2026-12-28，保留）：第 1–4 节是 1.0.2 的验收记录；主线加固当时尚未重打，现已随 1.0.3 发布并以上表为准。

## 1. 安全与隐私重建

| 项目 | 执行方式 | 实际结果 |
| --- | --- | --- |
| 凭据与秘密检查 | 扫描 Git 跟踪文件、发布附件、安装包生成物和应用自写脚本，检查高置信度密钥格式、账号口令赋值与私人密钥文件 | 未发现 API Key、访问令牌、密码、私钥或账号恢复码；发布物中的模型 AI 功能不附带任何 API Key |
| 自编译二进制路径检查 | `python tools\sanitize_binaries.py app\DesktopEditors --check`；并对暂存后的四个文件只读复核 | 源码构建的 `converter\DjVuFile.dll`、`converter\icuuc74.dll`、`converter\ooxmlsignature.dll`、`converter\x2t.exe` 中分别含有 2、1、3、3 处 ASCII 构建机用户目录路径；UTF‑16 计数为 0。三个 DLL 为项目自编译，x2t 为项目自编译的可执行文件；不对任何微软签名 DLL 或上游签名文件做改写 |
| 等长脱敏 | `tools\stage_runtime.ps1` / `tools\release.ps1` 在暂存副本（不是可能正在运行的开发副本）调用 `tools\sanitize_binaries.py` | 通过：匹配的用户目录源路径改写为通用构建路径 `C:\build\skyoffice\src\…`，尾部源文件名保留、以 NUL 补齐；四个文件大小与 PE 偏移不变。脱敏后再次只读检查，四文件的 ASCII/UTF‑16 计数均为 0，退出码 0 |
| 文档与脚本隐私清洗 | `tools\verify_release.ps1` 对中英文 README、DEVELOPMENT、CHANGELOG、VALIDATION、第三方声明、来源与许可说明、启动器、自写工具脚本、运行期验证报告、源码包文本做通用扫描 | 通过：公开文档不再出现具体构建机用户目录路径、账户名或主机名；脚本仅使用 `%LOCALAPPDATA%`、`{app}` 等占位符与运行期读取的环境变量，不内置个人标识 |
| 公开 Git 历史 | 将脱敏后的工作树重建为新的孤立根提交，只保留当前内容 | 完成：公开分支不再包含旧提交中的构建机信息；`v1.0.2` 是当前版本的唯一发布标签，旧标签、旧提交和旧 Release 已清理，旧 zip/exe 不再复用 |
| 旧发布物处置 | 删除旧 `dist` 中全部 1.0.0/1.0.1 产物并重新出包 | 完成：`dist` 仅由 1.0.2 构建生成；CHANGELOG 中旧条目保留为已撤回的安全审计记录 |

说明：官方签名的第三方组件（含随包 VC++ 运行库）保持原样，不声称改写其签名或内部元数据。源码构建路径的清洗仅针对上述四个自编译文件；若后续重新编译其中任一文件并把新副本放回 `app\DesktopEditors`，再次发布前必须让发布脚本重新脱敏暂存副本。

## 2. 发布包自动验收（2026-12-20）

| 项目 | 执行方式 | 实际结果 |
| --- | --- | --- |
| 干净标签构建 | `pwsh -NoProfile -File tools\release.ps1 -Version 1.0.3` | 退出码 0。预检通过运行库清单、补丁镜像、许可与工具完整性；暂存 8,765 个文件、约 932.6 MiB 未压缩（精确字节数以生成的 `build-manifest.json` 为准）；对外 `app` 副本不就地修改。版本信息由标签提交写入清单，最终清单 `gitDirty=false` |
| 安装包与便携包 | 同一发布流程调用 Inno Setup 6.7.4 编译并压缩便携 zip、源码 zip、生成 `SHA256SUMS.txt` 与 sidecar | 安装包约 408.8 MB，便携 zip 约 483.4 MB，源码包约 2.5 MB / 168 个文件；构建耗时以发布日志为准 |
| 独立校验 | `pwsh -NoProfile -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.3-win64.zip` | 通过：三文件侧车与汇总哈希一致；解压后每个文件与 `build-manifest.json` 的大小/SHA‑256 一致；无历史日志、缓存、备份等禁止残留；随包 Python 依赖导入/语法冒烟通过；源码包清单及隐私扫描通过 |
| 安装器实际安装/卸载 | `pwsh -NoProfile -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.3.exe`（隔离测试组，不覆盖用户安装） | 通过：静默安装、快捷方式/工作目录、卸载登记、逐文件哈希、启动（安装目录生成 `oo-log.txt`）、静默卸载及残留清理均符合脚本判定；安装器仍未做代码签名，状态记录为 `NotSigned` |
| 已打包副本二进制复核 | 解压最终 zip/源码包后运行 `sanitize_binaries.py --check`，并核对随包 12 个 VC++ DLL 的大小、SHA‑256、文件版本与 Microsoft Authenticode | 四个自编译二进制均无残留；12/12 运行库匹配 `vendor\vc-runtime\manifest.json`（14.44.35211.0 x64，签名有效）；官方运行库哈希不变 |

## 3. 干净 Windows 10 x64 虚拟机复验

测试环境：一台隔离的 Windows 10 x64 虚拟机，未安装系统级 VC++ 运行库，未安装开发工具或 Python 开发环境；仅使用虚拟机的普通本地用户。最终版验收时先确认旧安装目录已清除，再从公开 GitHub Release 页面直接下载 `SKYOFFICE-Setup-1.0.2.exe`（不使用本地中转补丁或开发目录）。

| 检查 | 实际结果 |
| --- | --- |
| 公开下载与完整性 | 从公开 Release 下载完成；虚拟机内 `certutil -hashfile … SHA256` 得到的 SHA‑256 与 Release 的 `.sha256`/`SHA256SUMS.txt` 完全一致 |
| 全新静默安装 | 安装前确认 `%LOCALAPPDATA%\Programs\SKYOFFICE` 不存在；用 `/VERYSILENT /SUPPRESSMSGBOXES /NORESTART` 安装成功，开始菜单与桌面快捷方式重新创建 |
| 应用本地运行库 | 安装后 `DesktopEditors.exe` 同目录存在 `msvcp140.dll`、`vcruntime140.dll` 等随包 DLL；系统 `System32` 中原先缺失的 VC++ 运行库没有被安装器写入，应用无需管理员权限或联网安装运行库 |
| 首次启动 | 从安装器创建的桌面快捷方式启动，主窗口成功出现 SKYOFFICE 起始页（新建文字/表格/演示/PDF 入口、打开文件与最近文档区域可见），无缺失 DLL 对话框 |
| 安装来源与版本 | 桌面快捷方式目标与工作目录指向新安装的 1.0.2；安装包和程序本体仍未代码签名，Windows 可能显示未知发布者提示 |

历史背景：1.0.0 在干净 Win10 上曾出现 `MSVCP140.dll`/`VCRUNTIME140.dll` 缺失；1.0.1 改为应用本地附带 12 个微软官方 VC++ DLL 后修复了该问题。1.0.2 保留相同运行库方案，仅做隐私与历史重建，并再次完成上述公开下载到启动的验收。

## 4. 明确尚未验证 / 已知风险

- **人工 GUI 业务走查**：起始页稳定复测、新建文字/表格/演示/PDF、打开/保存、护眼切换、打印对话框、标签拖拽、“其余功能”各按钮及 AI 工具配置需用户亲自测试；自动验收只证明安装、哈希/签名与首次启动出窗，不等同于全部业务功能通过。
- **可选依赖降级**：未在缺少 WPS、Windows OCR 中文语言包或字体的机器上逐项验证错误提示。
- **杀毒 / SmartScreen / 代码签名**：SKYOFFICE 安装程序及程序仍未 Authenticode 签名，未测试安全软件拦截或误报；随包 VC++ DLL 的微软签名不改变这一点。
- **AI 功能实际推理**：不附带模型 API Key，未调用外部模型、未验证联网、计费或输出质量。
- **长时稳定性**：未做多文档长时编辑、大文件、并发打印压力测试；开发期已知的主题继承、标签拖拽边界、退出偶发无栈崩溃未在本版处理。
- **AGPL 完整对应源码**：`SOURCE-OFFER.md` 的完整上游源码与构建环境托管仍属未完成事项；当前源码包是修改文件镜像加本项目新增文件，不构成完整上游源码树。第三方部分许可原文也仍需在正式大规模分发前补齐；本记录不是法律意见。
- **隐私清理范围**：旧历史已从当前公开分支移除，但不能撤回已被他人下载或镜像的旧副本；旧 1.0.0/1.0.1 的校验值和文件不应再被使用或重新分发。

## 5. 复现与核对

在干净提交（`git status --porcelain` 为空、发布标签 `v1.0.3` 指向该提交）的仓库根目录：

```powershell
python tools\sanitize_binaries.py app\DesktopEditors --check   # 开发副本若由旧构建产生，应报告并退出非 0；正式包通过暂存脱敏
pwsh -NoProfile -File tools\release.ps1 -Version 1.0.3
pwsh -NoProfile -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.3-win64.zip
pwsh -NoProfile -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.3.exe
```

- 发布目录应有：`SKYOFFICE-Setup-1.0.3.exe`（及 `.sha256`）、`SKYOFFICE-1.0.3-win64.zip`（及 `.sha256`）、`SKYOFFICE-1.0.3-source.zip`（及 `.sha256`）、`SHA256SUMS.txt` 和 `VERIFY-REPORT*.md`。用 `Get-FileHash <文件> -Algorithm SHA256` 即可核对。
- 发布脚本要求存在可用的系统 `python`（仅用于执行脱敏器，不参与应用运行）；构建主机上的 SKYOFFICE 若正在运行，可能在 `app\DesktopEditors` 生成日志或运行库字节码，预检会拒绝；应先清理这些运行期产物或换用未启动过的干净运行时副本。**不要**把个人运行日志打入包。
- 真实安装器验收会写入当前用户的测试快捷方式与卸载测试项，检测到真实安装时会拒绝覆盖；正式手动验收请使用独立 Win10/11 x64 虚拟机，先备份 `%LOCALAPPDATA%\ONLYOFFICE\DesktopEditors`，并按 README 做编辑、保存、打印、卸载与数据保留检查。
