# 对应源码说明（AGPL-3.0）

> 语言 / Language: **简体中文** | [English](SOURCE-OFFER.en.md)

SKYOFFICE 是 ONLYOFFICE Desktop Editors 10.0.0 的修改版。按 GNU Affero General Public License v3.0（AGPLv3）的要求，分发 SKYOFFICE 二进制时，需要向接收者提供或书面承诺提供完整的**对应源码（Corresponding Source）**，包括：

1. 实际用于生成该二进制的完整上游源码及构建脚本/配置；
2. SKYOFFICE 的全部修改与新增文件（包括运行时的自写脚本、界面代码、主题与图标）；
3. 安装/编译说明（包含受 AGPL 约束的第三方组件，如 AI Tools 插件）。

## 本仓库提供的内容

- `patches/`：**全部修改过的上游文件的完整镜像**（非仅 diff），以及三份 `nested/*.patch` diff。当前公开主线共有 63 个上游修改镜像文件：desktop-apps 41、desktop-sdk 4、sdkjs 4、web-apps 14；其中 `desktop-sdk` 的 `cefwrapper/client_app.h`（CEF 调试出口门禁）是仓库主线新增，**不在已发布的 1.0.2 源码包中**（该源码包保持发布时的 62 个计数）。另有 `patches/extra-tools/` 下的自写本地工具服务源码/测试镜像（`extra_tools_server.py`、`extra_tools.py`、`test_extra_tools_auth.py`、`test_extra_tools_host.py`），不属于上游修改；详见 `patches/UPSTREAM.md`。
- 运行时的自写脚本与资源：`app\DesktopEditors\extra-tools\*.py`、`*.ps1`、`launch.cmd`，以及 `editors\web-apps\apps\api\documents\oo_extras.js`、`oo_extra_ui.js`、自建插件 `{6C1D9E42-7A3B-4F58-B0E4-3C2D1A9F8B11}` 等；随包源码归档与 `patches/` 同时包含这些自写文件。公开仓库 `patches\extra-tools\` 提供 `extra_tools_server.py`、`extra_tools.py`、`test_extra_tools_auth.py` 与 `test_extra_tools_host.py` 的可审计镜像；运行时随机令牌 `api-token.txt`、`oo_extra_token.js` 是部署凭据，**不属于源码，不得进入版本库或源码归档**。
- 随包 Python 及其第三方包：按各自上游许可证分发，许可文本见 `licenses/python/`；其源码可从上游 PyPI / GitHub 对应版本获取，不属于 ONLYOFFICE AGPL 衍生作品。
- 构建/打包/安装与维护脚本：`tools\stage_runtime.ps1`、`tools\release.ps1`、`tools\verify_release.ps1`、`tools\verify_installer.ps1`、`tools\bootstrap_innosetup.ps1`、`tools\collect_diag.ps1`、`installer\SKYOFFICE.iss` 与 `installer\ChineseSimplified.isl`；源码归档同时附带 `DEVELOPMENT.md` 及其英文版 `DEVELOPMENT.en.md`、`BUILD-MANIFEST.json` 与运行时自写新增的 `runtime-extras\`。公开仓库主线新增的 `tools\set_extra_tools_token.ps1`（运行时令牌供应辅助脚本）、`tools\enable_crash_dumps.ps1`（可选的 WER 崩溃转储诊断辅助脚本）与 `tools\test_devtools_gate.py`（CEF 调试入口编译期门禁的自写回归测试）尚不在此前已发布的 1.0.2 源码归档中；下次重打时会按 `tools\*.ps1`/`tools\*.py` 规则自动纳入。

## 上游源码获取

| 组件 | 仓库 | 记录的上游提交 |
| --- | --- | --- |
| sdkjs | https://github.com/ONLYOFFICE/sdkjs | `9d21388` |
| build_tools | https://github.com/ONLYOFFICE/build_tools | `5a1f4bf` |
| core | https://github.com/ONLYOFFICE/core | `ed63e94d` |
| desktop-apps | https://github.com/ONLYOFFICE/desktop-apps | `332c190` |
| desktop-sdk | https://github.com/ONLYOFFICE/desktop-sdk | `ae6cf2a` |
| web-apps | 无独立仓库提交记录（修改自官方 10.0.0 构建产物树） | 见 `patches/UPSTREAM.md` |

上游完整源码可从上述公开仓库按对应提交获取；ONLYOFFICE 官方构建流程见其 build_tools 文档。SKYOFFICE 的桌面端 DLL/EXE 是在原开发环境沿用上游构建流程编译的，修改的源码文件以 `patches/` 为准。

## 正式发布前必须完成的合规事项

当前本仓库与 `SKYOFFICE-1.0.2-source.zip` **只包含修改文件镜像、自写脚本、打包/安装脚本和文档，不包含 ONLYOFFICE 完整上游源码树**。仅在发布页附带该源码包，**不足以单独满足 AGPLv3 对完整对应源码的要求**。正式公开分发前，请选择以下方式之一并核实到位：

- 在同一发布渠道同时提供完整对应源码归档（例如：按记录的提交检出 upstream 仓库，再叠加 `patches/` 镜像与自写脚本；或直接归档原开发构建环境中的完整源码），并包含受 AGPL 约束的 AI Tools/AI Agent 插件源码（可取自官方 addon 包中对应源码/构建材料）；
- 或按 AGPLv3 第 6 条提供面向非商业用户的书面源码要约，并确保要约在合规期限内可兑现；
- 对直接修改的 `web-apps` 构建产物，保留可修改的对应源码形态；由于它来自官方发行构建树，请向 ONLYOFFICE 官方获取对应版本构建源码并叠加修改，避免只提供压缩/混淆产物。

另外，AGPL 第 13 条要求通过网络提供修改版服务时向远端用户提供源码获取途径（SKYOFFICE 目前是本地桌面应用，不提供网络服务；若未来增加在线服务需重新评估）。**商标授权、代码签名、WPS COM 调用与第三方插件再分发的条款**也应在公开前由发布者核实；本文件不构成法律意见。

## 书面要约模板（仅在决定采用要约方式时使用）

> SKYOFFICE 1.0.2 的对应源码可自 [发布页 / 源码归档 URL] 获取；如无法访问，请在 [联系渠道] 提交申请，我们将按 AGPLv3 第 6 条在合理期限内提供完整对应源码的机器可读副本，仅收取不超过执行源码分发成本的费用。

在 URL/联系渠道未落实前，不应删除本节提示或对外宣称已完成全部 AGPL 义务。
