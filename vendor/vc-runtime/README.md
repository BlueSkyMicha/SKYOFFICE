# Microsoft Visual C++ 运行库（应用本地随包）

本目录收录微软 **Microsoft Visual C++ 2015–2022 Redistributable (x64)** 的官方运行库 DLL，供 SKYOFFICE 随应用一起分发。它们会被复制到 `DesktopEditors.exe` 所在目录，由 Windows 的应用本地（app-local）DLL 解析机制加载；安装包不运行 VC++ 安装器，不需要管理员权限，也不写入系统目录或注册表。

| 项目 | 值 |
|---|---|
| 组件版本 | `14.44.35211.0` |
| 架构 | x64 |
| 官方引导程序 | <https://aka.ms/vs/17/release/vc_redist.x64.exe> |
| 官方引导程序 SHA-256 | `cc0ff0eb1dc3f5188ae6300faef32bf5beeba4bdd6e8e445a9184072096b713b` |
| 提取方式 | 官方引导程序内嵌的 x64 CRT 载荷 `a12.cab`；其中的 `*_amd64` 文件按原 DLL 名称保存 |
| 许可文本 | [`LICENSE.rtf`](LICENSE.rtf)，为官方引导程序中附带的英文许可（Microsoft Visual C++ 2015–2022 Runtime 软件许可条款） |
| 文件清单 | [`manifest.json`](manifest.json)：文件名、字节数、SHA-256 |

## 文件

`x64/` 下共 12 个 DLL：`concrt140.dll`、`msvcp140.dll`、`msvcp140_1.dll`、`msvcp140_2.dll`、`msvcp140_atomic_wait.dll`、`msvcp140_codecvt_ids.dll`、`vcamp140.dll`、`vccorlib140.dll`、`vcomp140.dll`、`vcruntime140.dll`、`vcruntime140_1.dll`、`vcruntime140_threads.dll`。

这些二进制没有经过 SKYOFFICE 修改；原始文件签名属于 Microsoft Corporation。`manifest.json` 的哈希用于确认随包副本与官方 14.44.35211.0 提取物一致。不要用开发机 `System32` 中另一版本的 DLL 替换它们。

## 构建时如何进入发布物

`tools\stage_runtime.ps1` 会把本目录的 DLL 复制到干净运行时目录根部；`tools\release.ps1` 会逐项核对清单哈希并阻止缺少运行库的构建，`tools\verify_release.ps1` 与 `tools\verify_installer.ps1` 会复核发布/安装后的 DLL 及其微软签名。

Windows 仍会优先加载已安装的、更新且仍受支持的 Microsoft VC++ 运行库（如果系统管理员选择了独立更新）；未安装任何 VC++ 运行库的干净 Windows 10/11 x64 则直接使用这里的随包副本。

---

# Microsoft Visual C++ Runtime (bundled app-local)

This directory carries the unmodified Microsoft **Visual C++ 2015–2022 Redistributable (x64)** runtime DLLs extracted from the official `vc_redist.x64.exe` (`14.44.35211.0`, SHA-256 recorded in `manifest.json`). They are deployed next to `DesktopEditors.exe` by `tools\stage_runtime.ps1`, verified by `tools\release.ps1`, and loaded app-locally without an administrator, system installation, registry changes, or overwriting system DLLs. `LICENSE.rtf` is the official English runtime license shipped by the Microsoft bootstrapper.
