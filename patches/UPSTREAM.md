# 上游版本与补丁来源

顶层仓库只管「我们自己的东西」。真正的源码是几个上游仓库的克隆，放在 `fork\` 下，**各自带 .git**，
所以这些补丁没法直接进顶层仓库，改为镜像到 `patches\`（`tools\collect_patches.py` 采集）。

## 上游克隆

| 本地路径 | 上游 | 分支 | HEAD |
| --- | --- | --- | --- |
| `fork\sdkjs` | https://github.com/ONLYOFFICE/sdkjs.git | master | `9d21388` |
| `fork\src\build_tools` | https://github.com/ONLYOFFICE/build_tools.git | master | `5a1f4bf` |
| `fork\src\core` | https://github.com/ONLYOFFICE/core.git | master | `ed63e94d` |
| `fork\src\desktop-apps` | https://github.com/ONLYOFFICE/desktop-apps.git | master | `332c190` |
| `fork\src\desktop-sdk` | https://github.com/ONLYOFFICE/desktop-sdk.git | master | `ae6cf2a` |

## patches 目录 → 实际文件

`patches\` 里的相对路径对应到下面这些位置（采集脚本里是同一张表）：

| patches 内 | 实际文件 |
| --- | --- |
| `web-apps/apps/...` | `fork\src\build_tools\out\win_64\onlyoffice\DesktopEditors\editors\web-apps\apps\...` |
| `sdkjs/word/Drawing/*.js`、`sdkjs/common/Drawings/CommonController.js` | `fork\sdkjs\...` |
| `desktop-apps/win-linux/...` | `fork\src\desktop-apps\win-linux\...` |
| `desktop-sdk/ChromiumBasedEditors/lib/...` | `fork\src\desktop-sdk\ChromiumBasedEditors\lib\...`（仓库主线新增 `src/cefwrapper/client_app.h`，不属于 1.0.2 发布源码包） |

> `patches\web-apps` 里的文件是**构建产物树里手改的**（web-apps 是构建时下载解包的，不在源码仓库里），
> 所以它们以构建产物为唯一来源，`collect_patches.py` 只做「产物 → patches」单向采集。

## 日常用法

```bat
:: 改完补丁文件后同步到仓库镜像
C:\Python314\python.exe tools\collect_patches.py
:: 提交前自检（有没有忘了同步）
C:\Python314\python.exe tools\collect_patches.py --check
```
