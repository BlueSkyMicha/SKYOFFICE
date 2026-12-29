#Requires -Version 7.0
<#
.SYNOPSIS
  从开发用的运行副本生成干净、可随包分发的运行时目录。

.DESCRIPTION
  只读取 SourceRuntime / PythonHome，绝不修改它们。
  输出到 Destination（默认 <仓库>\app\DesktopEditors），随后由 release.ps1 打包。

  做的四件事：
  1. 白名单式复制运行时（排除日志、旧 exe 备份、探针、__pycache__、本机 python-path.txt）；
  2. 从仓库 vendor\vc-runtime\x64 复制官方 VC++ x64 运行库到应用根目录（应用本地加载）；
  3. 把 Python 运行时复制到 extra-tools\python，裁掉本项目用不到的大包；
  4. 写入可随包携带的 extra-tools\python-path.txt 与 extra-tools\launch.cmd（相对路径）。
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$SourceRuntime,
    [Parameter(Mandatory)][string]$PythonHome,
    [string]$Destination = (Join-Path (Split-Path $PSScriptRoot -Parent) 'app\DesktopEditors'),
    [string]$VcRuntimeDir = (Join-Path (Split-Path $PSScriptRoot -Parent) 'vendor\vc-runtime\x64'),
    [switch]$Force
)

$ErrorActionPreference = 'Stop'

function Get-FullPath([string]$Path) {
    return [System.IO.Path]::GetFullPath($Path).TrimEnd('\')
}
function Get-Sha256([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

$src = Get-FullPath $SourceRuntime
$py  = Get-FullPath $PythonHome
$dst = Get-FullPath $Destination
$vc  = Get-FullPath $VcRuntimeDir
$vcManifestPath = Join-Path (Split-Path $vc -Parent) 'manifest.json'

if ($dst -eq $src) { throw 'Destination 不能等于 SourceRuntime。' }
if ($dst.StartsWith($src + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'Destination 不能位于 SourceRuntime 内。' }
if ($src.StartsWith($dst + '\', [StringComparison]::OrdinalIgnoreCase)) { throw 'SourceRuntime 不能位于 Destination 内。' }

foreach ($required in @('editors.exe', 'extra-tools\extra_tools_server.py', 'extra-tools\extra_tools.py',
                        'extra-tools\provision_token.py',
                        'extra-tools\ocr_win.ps1', 'extra-tools\office_export.ps1', 'extra-tools\pdf_render.ps1')) {
    if (-not (Test-Path -LiteralPath (Join-Path $src $required) -PathType Leaf)) {
        throw "SourceRuntime 缺少必需文件：$required"
    }
}
if (-not (Test-Path -LiteralPath (Join-Path $py 'python.exe') -PathType Leaf) -or
    -not (Test-Path -LiteralPath (Join-Path $py 'pythonw.exe') -PathType Leaf)) {
    throw "PythonHome 不像完整的 Windows Python：$py"
}
if (-not (Test-Path -LiteralPath (Join-Path $py 'Lib\site-packages\PIL') -PathType Container)) {
    throw "PythonHome 缺少 Pillow（Lib\site-packages\PIL）。"
}
if (-not (Test-Path -LiteralPath $vcManifestPath -PathType Leaf)) { throw "缺少 VC++ 运行库清单：$vcManifestPath" }
$vcManifest = Get-Content -LiteralPath $vcManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
$vcEntries = @($vcManifest.files)
if ($vcManifest.version -ne '14.44.35211.0' -or $vcManifest.architecture -ne 'x64' -or $vcEntries.Count -ne 12) {
    throw 'VC++ 运行库清单不是预期的官方 14.44.35211.0 x64 12 文件版本。'
}
foreach ($e in $vcEntries) {
    $name = [string]$e.name
    if (-not $name -or [IO.Path]::GetFileName($name) -ne $name -or $name -notmatch '^[a-z0-9_]+\.dll$') { throw "VC++ 运行库清单含非法文件名：$name" }
    $vp = Join-Path $vc $name
    if (-not (Test-Path -LiteralPath $vp -PathType Leaf)) { throw "缺少随仓库保存的 VC++ 运行库：$vp" }
    if ((Get-Item -LiteralPath $vp).Length -ne [long]$e.size -or (Get-Sha256 $vp) -ne ([string]$e.sha256).ToLowerInvariant()) {
        throw "VC++ 运行库哈希/大小与清单不符：$name"
    }
}

if (Test-Path -LiteralPath $dst) {
    if (-not $Force) { throw "Destination 已存在：$dst。确认要重建请加 -Force（会整体删除该目录）。" }
    Write-Host "[stage] 移除旧目标目录 $dst"
    Remove-Item -LiteralPath $dst -Recurse -Force
}
New-Item -ItemType Directory -Path $dst -Force | Out-Null

# ---------- 1. 运行时副本（白名单 + 排除项） ----------
$excludeDirs = @('logs', '__pycache__')
$excludeFiles = @('editors.exe.bak', 'editors.exe.prev-*', 'oo-log.txt', 'oo-boot-probe.txt', 'python-path.txt', 'api-token.txt', 'oo_extra_token.js', '*.pyc', '*.pyo')
Write-Host "[stage] 复制运行时 $src -> $dst"
$rcArgs = @($src, $dst, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP', '/R:2', '/W:1', '/XD') + $excludeDirs + @('/XF') + $excludeFiles
& robocopy @rcArgs | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy 复制运行时失败，退出码 $LASTEXITCODE" }

# ---------- 2. 应用本地 VC++ 运行库（不需要管理员或系统安装） ----------
Write-Host "[stage] 复制官方 VC++ x64 运行库 $($vcEntries.Count) 个 -> $dst"
foreach ($e in $vcEntries) {
    Copy-Item -LiteralPath (Join-Path $vc ([string]$e.name)) -Destination (Join-Path $dst ([string]$e.name)) -Force
}

# ---------- 3. 随包 Python ----------
$pyDst = Join-Path $dst 'extra-tools\python'
Write-Host "[stage] 复制 Python $py -> $pyDst"
$rcArgs = @($py, $pyDst, '/E', '/NFL', '/NDL', '/NJH', '/NJS', '/NP', '/R:2', '/W:1', '/XD', '__pycache__', '/XF', '*.pyc', '*.pyo')
& robocopy @rcArgs | Out-Null
if ($LASTEXITCODE -ge 8) { throw "robocopy 复制 Python 失败，退出码 $LASTEXITCODE" }

# 只保留 extra_tools / extra_tools_server 实际需要的包：
#   tkinter(标准库) Pillow pypdf python-docx(lxml, typing_extensions) python-pptx(xlsxwriter)
#   openpyxl(et_xmlfile)
$pruneTop = @('include', 'libs', 'Scripts')
foreach ($d in $pruneTop) {
    $p = Join-Path $pyDst $d
    if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force }
}
$pruneStdlib = @('test', 'idlelib', 'ensurepip', 'venv', 'pydoc_data', 'turtledemo')
foreach ($d in $pruneStdlib) {
    $p = Join-Path $pyDst "Lib\$d"
    if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force }
}
$sp = Join-Path $pyDst 'Lib\site-packages'
$prunePatterns = @(
    'numpy', 'numpy.libs', 'numpy-*.dist-info',
    'pandas', 'pandas.libs', 'pandas-*.dist-info',
    'dateutil', 'python_dateutil-*.dist-info',
    'six.py', 'six-*.dist-info',
    'tzdata', 'tzdata-*.dist-info',
    'pip', 'pip-*.dist-info',
    '__pycache__'
)
foreach ($pattern in $prunePatterns) {
    Get-ChildItem -LiteralPath $sp -Filter $pattern -Force -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force
}
Get-ChildItem -LiteralPath $pyDst -Recurse -Directory -Filter '__pycache__' -ErrorAction SilentlyContinue | Remove-Item -Recurse -Force
Get-ChildItem -LiteralPath $dst -Recurse -File -Include '*.pyc','*.pyo' -ErrorAction SilentlyContinue | Remove-Item -Force

# ---------- 4. 随包配置（相对路径，跟随 exe 目录） ----------
$toolsDir = Join-Path $dst 'extra-tools'
$ascii = [System.Text.Encoding]::ASCII
[System.IO.File]::WriteAllText((Join-Path $toolsDir 'python-path.txt'), 'extra-tools\python\pythonw.exe', $ascii)

$launch = @(
    '@echo off',
    'setlocal',
    'set "HERE=%~dp0"',
    'set "PY=%~dp0python\python.exe"',
    'if not exist "%PY%" set "PY=python"',
    'start "" "%PY%" "%HERE%extra_tools.py" --action "%~1"',
    'endlocal'
) -join "`r`n"
[System.IO.File]::WriteAllText((Join-Path $toolsDir 'launch.cmd'), $launch + "`r`n", $ascii)

# ---------- 5. 自检 ----------
$forbidden = @('editors.exe.bak', 'oo-log.txt', 'oo-boot-probe.txt', 'logs\extra-tools.log', 'logs\screenshot_ocr.png')
foreach ($f in $forbidden) {
    if (Test-Path -LiteralPath (Join-Path $dst $f)) { throw "干净化失败：仍存在 $f" }
}
foreach ($f in @('editors.exe.prev-*', '*.pyc')) {
    $left = Get-ChildItem -LiteralPath $dst -Recurse -Force -Filter $f -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($left) { throw "干净化失败：仍存在 $($left.FullName)" }
}
$leftLogs = Get-ChildItem -LiteralPath $dst -Recurse -Directory -Filter '__pycache__' -ErrorAction SilentlyContinue | Select-Object -First 1
if ($leftLogs) { throw "干净化失败：仍存在 __pycache__：$($leftLogs.FullName)" }
if ((Get-Content -LiteralPath (Join-Path $toolsDir 'python-path.txt') -Raw) -ne 'extra-tools\python\pythonw.exe') { throw 'python-path.txt 写入异常。' }
foreach ($e in $vcEntries) {
    $vp = Join-Path $dst ([string]$e.name)
    if (-not (Test-Path -LiteralPath $vp -PathType Leaf) -or (Get-Sha256 $vp) -ne ([string]$e.sha256).ToLowerInvariant()) {
        throw "随包 VC++ 运行库自检失败：$($e.name)"
    }
}

# ---------- 5. 自编译二进制脱敏 ----------
# 不改官方签名 DLL，只清除本项目生成的转换器里残留的构建机绝对路径。
$sanitizer = Join-Path (Split-Path $PSScriptRoot -Parent) 'tools\sanitize_binaries.py'
$pythonCmd = Get-Command python -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $pythonCmd) { throw '缺少 Python 3，无法运行 tools\sanitize_binaries.py' }
& $pythonCmd.Source $sanitizer $dst
if ($LASTEXITCODE -ne 0) { throw "二进制脱敏失败，退出码 $LASTEXITCODE" }

$files = Get-ChildItem -LiteralPath $dst -Recurse -File -Force
$bytes = ($files | Measure-Object Length -Sum).Sum
Write-Host ("[stage] 完成：{0} 个文件，{1:N1} MB，目标 {2}" -f $files.Count, ($bytes / 1MB), $dst)
