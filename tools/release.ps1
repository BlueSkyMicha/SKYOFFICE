<#
.SYNOPSIS
  Build the SKYOFFICE distribution archives from the clean staged runtime.
.DESCRIPTION
  Reads  app\DesktopEditors  (never modifies it), validates that it is clean,
  copies it into dist\stage, adds the user documentation, launcher and the
  Microsoft VC++ x64 runtime license/manifest (the DLLs themselves are already
  app-local in the staged runtime), writes
  build-manifest.json (per-file SHA-256), and produces:
      dist\SKYOFFICE-Setup-<Version>.exe        (+ .exe.sha256)
      dist\SKYOFFICE-<Version>-win64.zip        (+ .zip.sha256, portable backup)
      dist\SKYOFFICE-<Version>-source.zip       (+ .zip.sha256)
      dist\SHA256SUMS.txt
  The installer is compiled with Inno Setup (ISCC.exe). Run
  tools\bootstrap_innosetup.ps1 first, or set ISCC_PATH to an existing ISCC.exe.
  The source archive contains documentation, packaging scripts, the mirror of
  modified upstream files (patches\), licenses and SKYOFFICE's own runtime
  scripts. It does NOT contain the full upstream ONLYOFFICE source tree; see
  SOURCE-OFFER.md before public distribution.
.PARAMETER Version
  Three-part version, default 1.0.3.
.EXAMPLE
  pwsh -File tools\release.ps1 -Version 1.0.3
#>
[CmdletBinding()]
param(
    [string]$Version = '1.0.3'
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

if ($Version -notmatch '^\d+\.\d+\.\d+([-+][0-9A-Za-z.-]+)?$') { throw "Invalid version: $Version" }

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$app = Join-Path $repo 'app\DesktopEditors'
$dist = Join-Path $repo 'dist'
$name = "SKYOFFICE-$Version-win64"
$srcName = "SKYOFFICE-$Version-source"
$setupName = "SKYOFFICE-Setup-$Version"
$setupPath = Join-Path $dist "$setupName.exe"
$zipPath = Join-Path $dist "$name.zip"
$srcZipPath = Join-Path $dist "$srcName.zip"
$issPath = Join-Path $repo 'installer\SKYOFFICE.iss'
$islPath = Join-Path $repo 'installer\ChineseSimplified.isl'
$stageRoot = Join-Path $dist 'stage'
$stage = Join-Path $stageRoot $name
$srcStageRoot = Join-Path $dist 'source-stage'
$srcStage = Join-Path $srcStageRoot $srcName

function Fail([string]$Message) { throw "release precheck failed: $Message" }
function Get-Sha256([string]$Path) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $fs = [System.IO.File]::OpenRead($Path)
        try { return ([BitConverter]::ToString($sha.ComputeHash($fs)) -replace '-', '').ToLowerInvariant() }
        finally { $fs.Dispose() }
    } finally { $sha.Dispose() }
}

Write-Host "[1/7] Prechecks"
if (-not (Test-Path -LiteralPath $app -PathType Container)) { Fail "missing app\DesktopEditors. Run tools\stage_runtime.ps1 first." }

# Bilingual release documentation: every Markdown guide ships in Simplified
# Chinese and English. Keep this list in sync with verify_release.ps1.
$docs = @(
    'README.md', 'README.en.md',
    'DEVELOPMENT.md', 'DEVELOPMENT.en.md',
    'CHANGELOG.md', 'CHANGELOG.en.md',
    'THIRD-PARTY-NOTICES.md', 'THIRD-PARTY-NOTICES.en.md',
    'SOURCE-OFFER.md', 'SOURCE-OFFER.en.md',
    'VALIDATION.md', 'VALIDATION.en.md',
    'NOTICE', 'LICENSE'
)
foreach ($d in $docs) {
    $p = Join-Path $repo $d
    if (-not (Test-Path -LiteralPath $p -PathType Leaf) -or (Get-Item -LiteralPath $p).Length -eq 0) { Fail "missing or empty repository document: $d" }
}
$launcher = Join-Path $repo 'SKYOFFICE.bat'
if (-not (Test-Path -LiteralPath $launcher -PathType Leaf)) { Fail 'missing SKYOFFICE.bat' }

$vcRuntimeRoot = Join-Path $repo 'vendor\vc-runtime'
$vcRuntimeDir = Join-Path $vcRuntimeRoot 'x64'
$vcManifestPath = Join-Path $vcRuntimeRoot 'manifest.json'
if (-not (Test-Path -LiteralPath $vcManifestPath -PathType Leaf)) { Fail 'missing vendor\vc-runtime\manifest.json' }
$vcManifest = [IO.File]::ReadAllText($vcManifestPath) | ConvertFrom-Json
$vcEntries = @($vcManifest.files)
$vcExpectedNames = @('concrt140.dll', 'msvcp140.dll', 'msvcp140_1.dll', 'msvcp140_2.dll', 'msvcp140_atomic_wait.dll', 'msvcp140_codecvt_ids.dll', 'vcamp140.dll', 'vccorlib140.dll', 'vcomp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll', 'vcruntime140_threads.dll')
if ($vcManifest.version -ne '14.44.35211.0' -or $vcManifest.architecture -ne 'x64' -or $vcEntries.Count -ne 12 -or ((@($vcEntries | ForEach-Object { [string]$_.name }) | Sort-Object) -join '|') -ne (($vcExpectedNames | Sort-Object) -join '|')) {
    Fail 'vendor VC++ runtime manifest is not the expected official 14.44.35211.0 x64 CRT set'
}
foreach ($e in $vcEntries) {
    $vp = Join-Path $vcRuntimeDir ([string]$e.name)
    if (-not (Test-Path -LiteralPath $vp -PathType Leaf)) { Fail "missing vendored VC++ runtime DLL: $($e.name)" }
    if ((Get-Item -LiteralPath $vp).Length -ne [long]$e.size -or (Get-Sha256 $vp) -ne ([string]$e.sha256).ToLowerInvariant()) { Fail "vendored VC++ runtime DLL does not match manifest: $($e.name)" }
}
foreach ($lic in @('vendor\vc-runtime\LICENSE.rtf', 'vendor\vc-runtime\README.md')) {
    if (-not (Test-Path -LiteralPath (Join-Path $repo $lic) -PathType Leaf)) { Fail "missing VC++ runtime license material: $lic" }
}

$required = @(
    'DesktopEditors.exe',
    'editors.exe',
    'editors\web-apps\apps\api\documents\oo_extras.js',
    'editors\web-apps\apps\api\documents\oo_extra_ui.js',
    'extra-tools\extra_tools.py',
    'extra-tools\extra_tools_server.py',
    'extra-tools\provision_token.py',
    'extra-tools\office_export.ps1',
    'extra-tools\ocr_win.ps1',
    'extra-tools\pdf_render.ps1',
    'extra-tools\launch.cmd',
    'extra-tools\python-path.txt',
    'extra-tools\python\python.exe',
    'extra-tools\python\pythonw.exe',
    'editors\sdkjs-plugins\{9DC93CDB-B576-4F0C-B55E-FCC9C48DD007}\config.json',
    'editors\sdkjs-plugins\{9DC93CDB-B576-4F0C-B55E-FCC9C48DD777}\config.json',
    'editors\sdkjs-plugins\{6C1D9E42-7A3B-4F58-B0E4-3C2D1A9F8B11}\config.json',
    'desktop-sdk-plugins\aitools-bridge\aitools-bridge.dll'
) + @($vcEntries | ForEach-Object { [string]$_.name })
foreach ($rel in $required) {
    if (-not (Test-Path -LiteralPath (Join-Path $app $rel) -PathType Leaf)) { Fail "runtime is missing required file: $rel" }
}
foreach ($e in $vcEntries) {
    $installedVc = Join-Path $app ([string]$e.name)
    if ((Get-Item -LiteralPath $installedVc).Length -ne [long]$e.size -or (Get-Sha256 $installedVc) -ne ([string]$e.sha256).ToLowerInvariant()) {
        Fail "staged runtime has a missing/stale VC++ DLL next to DesktopEditors.exe: $($e.name). Copy vendor\vc-runtime\x64 into app\DesktopEditors (stage_runtime.ps1 does this automatically)."
    }
}

$pythonPathValue = [IO.File]::ReadAllText((Join-Path $app 'extra-tools\python-path.txt'))
if ($pythonPathValue -cne 'extra-tools\python\pythonw.exe') { Fail "extra-tools\python-path.txt must be exactly 'extra-tools\python\pythonw.exe' (no BOM/newline); got '$pythonPathValue'" }
$launchText = [IO.File]::ReadAllText((Join-Path $app 'extra-tools\launch.cmd'))
if ($launchText -notmatch '%~dp0python\\python\.exe') { Fail 'extra-tools\launch.cmd does not launch the relative bundled python.exe' }

# Cleanliness scan over the staged runtime (read-only).
$forbidden = Get-ChildItem -LiteralPath $app -Recurse -Force -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -in @('__pycache__', 'oo-log.txt', 'oo-boot-probe.txt') -or
    $_.Extension -in @('.pyc', '.pyo', '.bak') -or
    $_.Name -like '*.prev-*' -or
    ($_.PSIsContainer -and $_.Name -eq 'logs')
}
if ($forbidden) {
    $sample = ($forbidden | Select-Object -First 8 | ForEach-Object { $_.FullName.Substring($app.Length + 1) }) -join '; '
    Fail "runtime contains excluded files/directories ($($forbidden.Count)): $sample"
}

$patchUpstream = Join-Path $repo 'patches\UPSTREAM.md'
if (-not (Test-Path -LiteralPath $patchUpstream -PathType Leaf)) { Fail 'missing patches\UPSTREAM.md' }
$patchFiles = @(Get-ChildItem -LiteralPath (Join-Path $repo 'patches') -Recurse -File -Force | Where-Object {
    $rel = $_.FullName.Substring((Join-Path $repo 'patches').Length + 1)
    $rel -ne 'UPSTREAM.md' -and -not $rel.StartsWith('nested\')
})
if ($patchFiles.Count -lt 62) { Fail "patches mirror is incomplete: expected at least 62 modified files, found $($patchFiles.Count)" }
foreach ($lic in @('licenses\python\Python-3.12.14-LICENSE.txt', 'licenses\python\pillow-LICENSE', 'licenses\python\pypdf-LICENSE')) {
    if (-not (Test-Path -LiteralPath (Join-Path $repo $lic) -PathType Leaf)) { Fail "missing license material: $lic" }
}

foreach ($f in @($issPath, $islPath)) {
    if (-not (Test-Path -LiteralPath $f -PathType Leaf)) { Fail "missing installer source: $f" }
}
$iscc = $env:ISCC_PATH
if (-not $iscc -or -not (Test-Path -LiteralPath $iscc -PathType Leaf)) {
    $candidates = @(
        (Join-Path $repo '.buildtools\InnoSetup-6.7.4\ISCC.exe'),
        (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
        (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe')
    )
    $iscc = $candidates | Where-Object { $_ -and (Test-Path -LiteralPath $_ -PathType Leaf) } | Select-Object -First 1
}
if (-not $iscc) { Fail 'Inno Setup compiler (ISCC.exe) not found. Run tools\bootstrap_innosetup.ps1 or set ISCC_PATH.' }
$numericVersion = (($Version -split '[-+]')[0]) + '.0'

# Git metadata (optional; repository may be initialized after the first dry run).
$gitCommit = 'uncommitted'
$gitDirty = $true
$gitTag = ''
try {
    Push-Location -LiteralPath $repo
    $c = & git rev-parse HEAD 2>$null
    if ($LASTEXITCODE -eq 0 -and $c) {
        $gitCommit = ($c | Select-Object -First 1).Trim()
        $st = @(& git status --porcelain 2>$null)
        $gitDirty = ($st.Count -gt 0)
        $t = & git describe --tags --exact-match 2>$null
        if ($LASTEXITCODE -eq 0 -and $t) { $gitTag = ($t | Select-Object -First 1).Trim() }
    }
} catch { }
finally { Pop-Location 2>$null }

Write-Host "[2/7] Staging runtime into dist\stage\$name"
if (Test-Path -LiteralPath $stageRoot) { Remove-Item -LiteralPath $stageRoot -Recurse -Force }
New-Item -ItemType Directory -Force -Path $stage | Out-Null

# robocopy exit codes 0..7 are success (1 = files copied, etc.). Never pass /MIR here.
# Never stage runtime logs or bytecode, even if the development copy writes them
# again between the precheck above and this copy. The published manifest must
# describe exactly the files that are shipped.
& robocopy $app $stage /E /COPY:DAT /DCOPY:DAT /XD logs __pycache__ /XF *.pyc *.pyo *.bak oo-log.txt oo-boot-probe.txt api-token.txt oo_extra_token.js /NFL /NDL /NJH /NJS /NP /R:2 /W:1 | Out-Null
$rc = $LASTEXITCODE
if ($rc -ge 8) { throw "robocopy staging failed with exit code $rc" }
$global:LASTEXITCODE = 0
# Deployment credentials are generated per installation/first run by
# extra-tools\provision_token.py; they must never ship in a public archive.
foreach ($tokenRel in @('extra-tools\api-token.txt', 'editors\web-apps\apps\api\documents\oo_extra_token.js')) {
    $tokenPath = Join-Path $stage $tokenRel
    if (Test-Path -LiteralPath $tokenPath) { Remove-Item -LiteralPath $tokenPath -Force }
}

foreach ($d in $docs) { Copy-Item -LiteralPath (Join-Path $repo $d) -Destination (Join-Path $stage $d) -Force }
Copy-Item -LiteralPath $launcher -Destination (Join-Path $stage 'SKYOFFICE.bat') -Force
# Ship the modified-file mirror, third-party license materials and the VC++ runtime
# provenance/license alongside the runtime so
# README links work from the extracted archive and recipients have the modification sources.
foreach ($dir in @('patches', 'licenses', 'vendor')) {
    Copy-Item -LiteralPath (Join-Path $repo $dir) -Destination $stage -Recurse -Force
}

# Strip build-machine profile paths from our own generated binaries in the
# staged copy (never from vendor/upstream signed DLLs).  Only the stage is
# modified, so a running development copy is unaffected.
$sanitizer = Join-Path $repo 'tools\sanitize_binaries.py'
$pythonCmd = Get-Command python -ErrorAction SilentlyContinue | Select-Object -First 1
if (-not $pythonCmd) { throw 'release precheck failed: Python 3 is required for tools\sanitize_binaries.py' }
& $pythonCmd.Source $sanitizer $stage
if ($LASTEXITCODE -ne 0) { throw "binary sanitization failed with exit code $LASTEXITCODE" }

Write-Host "[3/7] Hashing staged files and writing build-manifest.json"
$entries = New-Object System.Collections.Generic.List[object]
[long]$totalBytes = 0
$stageFiles = @(Get-ChildItem -LiteralPath $stage -Recurse -File -Force | Sort-Object FullName)
foreach ($f in $stageFiles) {
    $rel = $f.FullName.Substring($stage.Length + 1).Replace('\', '/')
    $entries.Add([ordered]@{ path = $rel; size = [long]$f.Length; sha256 = (Get-Sha256 $f.FullName) })
    $totalBytes += $f.Length
    if ($entries.Count % 2000 -eq 0) { Write-Host "      hashed $($entries.Count) / $($stageFiles.Count) files" }
}
$builtAt = (Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ')
$manifest = [ordered]@{
    product       = 'SKYOFFICE'
    version       = $Version
    base          = 'ONLYOFFICE Desktop Editors 10.0.0 (unofficial modified edition)'
    builtAtUtc    = $builtAt
    gitCommit     = $gitCommit
    gitTag        = $gitTag
    gitDirty      = $gitDirty
    topLevelDir   = $name
    fileCount     = $entries.Count
    totalBytes    = $totalBytes
    note          = 'SHA-256 hashes cover every file in this archive except build-manifest.json itself.'
    files         = $entries.ToArray()
}
$manifestPath = Join-Path $stage 'build-manifest.json'
$manifestJson = ($manifest | ConvertTo-Json -Depth 5) + "`n"
[IO.File]::WriteAllText($manifestPath, $manifestJson, [Text.UTF8Encoding]::new($false))
Write-Host "      $($entries.Count) files, $([math]::Round($totalBytes / 1MB, 1)) MB uncompressed; commit=$gitCommit dirty=$gitDirty tag=$gitTag"

Write-Host "[4/7] Creating $name.zip"
New-Item -ItemType Directory -Force -Path $dist | Out-Null
if (Test-Path -LiteralPath $zipPath) { Remove-Item -LiteralPath $zipPath -Force }
# Fastest keeps packaging time reasonable for the ~900 MB runtime (the archive is mostly already-compressed binaries).
[System.IO.Compression.ZipFile]::CreateFromDirectory($stage, $zipPath, [System.IO.Compression.CompressionLevel]::Fastest, $true)
$zipHash = Get-Sha256 $zipPath
[IO.File]::WriteAllText("$zipPath.sha256", "$zipHash  $name.zip`n", [Text.Encoding]::ASCII)
$zipMB = [math]::Round((Get-Item -LiteralPath $zipPath).Length / 1MB, 1)
Write-Host "      $name.zip : $zipMB MB, sha256 $zipHash"

Write-Host "[5/7] Building $setupName.exe with Inno Setup ($iscc)"
if (Test-Path -LiteralPath $setupPath) { Remove-Item -LiteralPath $setupPath -Force }
& $iscc "/DAppVersion=$Version" "/DVersionInfoVersion=$numericVersion" "/DStageDir=$stage" "/DOutputDir=$dist" "/DOutputBaseFilename=$setupName" $issPath
if ($LASTEXITCODE -ne 0) { throw "ISCC failed with exit code $LASTEXITCODE" }
if (-not (Test-Path -LiteralPath $setupPath -PathType Leaf) -or (Get-Item -LiteralPath $setupPath).Length -eq 0) {
    throw "ISCC did not produce a non-empty installer: $setupPath"
}
$setupHash = Get-Sha256 $setupPath
[IO.File]::WriteAllText("$setupPath.sha256", "$setupHash  $setupName.exe`n", [Text.Encoding]::ASCII)
$setupMB = [math]::Round((Get-Item -LiteralPath $setupPath).Length / 1MB, 1)
Write-Host "      $setupName.exe : $setupMB MB, sha256 $setupHash"
Remove-Item -LiteralPath $stageRoot -Recurse -Force

Write-Host "[6/7] Creating $srcName.zip"
if (Test-Path -LiteralPath $srcStageRoot) { Remove-Item -LiteralPath $srcStageRoot -Recurse -Force }
New-Item -ItemType Directory -Force -Path $srcStage | Out-Null

foreach ($d in ($docs + @('.gitignore'))) {
    $p = Join-Path $repo $d
    if (Test-Path -LiteralPath $p -PathType Leaf) { Copy-Item -LiteralPath $p -Destination (Join-Path $srcStage $d) -Force }
}
Copy-Item -LiteralPath $launcher -Destination (Join-Path $srcStage 'SKYOFFICE.bat') -Force
$toolDest = Join-Path $srcStage 'tools'
New-Item -ItemType Directory -Force -Path $toolDest | Out-Null
Get-ChildItem -LiteralPath (Join-Path $repo 'tools') -File | Where-Object { $_.Extension -in @('.ps1', '.py') } | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $toolDest $_.Name) -Force
}
foreach ($dir in @('patches', 'licenses', 'installer', 'vendor')) {
    Copy-Item -LiteralPath (Join-Path $repo $dir) -Destination $srcStage -Recurse -Force
}
# The binary stage (including its build-manifest.json) was removed after zipping; reuse the in-memory JSON.
[IO.File]::WriteAllText((Join-Path $srcStage 'BUILD-MANIFEST.json'), $manifestJson, [Text.UTF8Encoding]::new($false))

# Self-written runtime additions (mirrors of upstream-modified files are already in patches\).
$rxTools = Join-Path $srcStage 'runtime-extras\extra-tools'
New-Item -ItemType Directory -Force -Path $rxTools | Out-Null
Get-ChildItem -LiteralPath (Join-Path $app 'extra-tools') -File | Where-Object { $_.Extension -in @('.py', '.ps1', '.cmd', '.txt') -and $_.Name -ne 'api-token.txt' } | ForEach-Object {
    Copy-Item -LiteralPath $_.FullName -Destination (Join-Path $rxTools $_.Name) -Force
}
$rxDocs = Join-Path $srcStage 'runtime-extras\editors\web-apps\apps\api\documents'
New-Item -ItemType Directory -Force -Path $rxDocs | Out-Null
foreach ($f in @('oo_extras.js', 'oo_extra_ui.js')) {
    $p = Join-Path $app "editors\web-apps\apps\api\documents\$f"
    if (Test-Path -LiteralPath $p -PathType Leaf) { Copy-Item -LiteralPath $p -Destination (Join-Path $rxDocs $f) -Force }
}
$customPlugin = Join-Path $app 'editors\sdkjs-plugins\{6C1D9E42-7A3B-4F58-B0E4-3C2D1A9F8B11}'
if (Test-Path -LiteralPath $customPlugin -PathType Container) {
    $rxPluginParent = Join-Path $srcStage 'runtime-extras\sdkjs-plugins'
    New-Item -ItemType Directory -Force -Path $rxPluginParent | Out-Null
    Copy-Item -LiteralPath $customPlugin -Destination (Join-Path $rxPluginParent '{6C1D9E42-7A3B-4F58-B0E4-3C2D1A9F8B11}') -Recurse -Force
}

if (Test-Path -LiteralPath $srcZipPath) { Remove-Item -LiteralPath $srcZipPath -Force }
[System.IO.Compression.ZipFile]::CreateFromDirectory($srcStage, $srcZipPath, [System.IO.Compression.CompressionLevel]::Optimal, $true)
$srcHash = Get-Sha256 $srcZipPath
[IO.File]::WriteAllText("$srcZipPath.sha256", "$srcHash  $srcName.zip`n", [Text.Encoding]::ASCII)
$srcMB = [math]::Round((Get-Item -LiteralPath $srcZipPath).Length / 1MB, 1)
$srcCount = @(Get-ChildItem -LiteralPath $srcStage -Recurse -File -Force).Count
Write-Host "      $srcName.zip : $srcMB MB, $srcCount files, sha256 $srcHash"
Remove-Item -LiteralPath $srcStageRoot -Recurse -Force

Write-Host "[7/7] Writing dist\SHA256SUMS.txt"
$sums = "$setupHash  $setupName.exe`n$zipHash  $name.zip`n$srcHash  $srcName.zip`n"
[IO.File]::WriteAllText((Join-Path $dist 'SHA256SUMS.txt'), $sums, [Text.Encoding]::ASCII)

Write-Host ''
Write-Host '[OK] Release artifacts created:'
Write-Host "     $setupPath"
Write-Host "     $zipPath"
Write-Host "     $srcZipPath"
Write-Host "Next: pwsh -File tools\verify_release.ps1 -ZipPath dist\$name.zip; pwsh -File tools\verify_installer.ps1"
Write-Host 'Reminder: SOURCE-OFFER.md lists AGPL source-availability work that is NOT done by this script.'
