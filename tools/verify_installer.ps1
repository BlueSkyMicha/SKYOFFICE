<#
.SYNOPSIS
  Smoke-test the SKYOFFICE installer: hash, silent install, shortcuts, manifest, launch, silent uninstall.
.DESCRIPTION
  Installs the setup executable into a temporary directory (never the default install
  directory), verifies every installed file against the embedded build-manifest.json,
  checks the Start Menu / desktop shortcuts and the per-user uninstall registration,
  launches the installed application briefly, then runs the bundled uninstaller and
  checks that installed files (including the app-local Microsoft VC++ x64 runtime
  DLLs and their Authenticode signatures), shortcuts and the uninstall entry are gone. The test
  writes only to a temporary directory and HKCU uninstall/shortcut locations; it
  aborts instead of overwriting an existing SKYOFFICE installation/registration.
.PARAMETER InstallerPath
  Path to dist\SKYOFFICE-Setup-<version>.exe (default: dist\SKYOFFICE-Setup-1.0.3.exe).
.PARAMETER SkipLaunch
  Skip starting the GUI; install/manifest/shortcuts/uninstall are still checked.
.EXAMPLE
  pwsh -File tools\verify_installer.ps1 -InstallerPath dist\SKYOFFICE-Setup-1.0.3.exe
#>
[CmdletBinding()]
param(
    [string]$InstallerPath,
    [switch]$SkipLaunch
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $InstallerPath) { $InstallerPath = Join-Path $repo 'dist\SKYOFFICE-Setup-1.0.3.exe' }
$installer = (Resolve-Path -LiteralPath $InstallerPath).Path
$installerName = [IO.Path]::GetFileName($installer)
if ($installerName -notmatch '^SKYOFFICE-Setup-(?<ver>\d+\.\d+\.\d+(?:[-+][0-9A-Za-z.-]+)?)\.exe$') {
    throw "Unexpected installer name '$installerName' (expected SKYOFFICE-Setup-<version>.exe)"
}
$version = $Matches['ver']
$appId = '{F1D2A3B4-5C6D-4E7F-8A9B-0C1D2E3F4A5B}'
# Inno Setup appends _is1 to the AppId when creating the uninstall key.
$regPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall\${appId}_is1"
$verifyGroup = 'SKYOFFICE-Verify'
$desktopDir = [Environment]::GetFolderPath('Desktop')
$programsDir = [Environment]::GetFolderPath('Programs')
$groupDir = Join-Path $programsDir $verifyGroup
$desktopLnk = Join-Path $desktopDir 'SKYOFFICE.lnk'
$defaultInstallDir = Join-Path $env:LOCALAPPDATA 'Programs\SKYOFFICE'

function Get-Sha256([string]$Path) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $fs = [System.IO.File]::OpenRead($Path)
        try { return ([BitConverter]::ToString($sha.ComputeHash($fs)) -replace '-', '').ToLowerInvariant() }
        finally { $fs.Dispose() }
    } finally { $sha.Dispose() }
}
function Get-TestProcesses([string]$Root) {
    $prefix = $Root.TrimEnd('\') + '\'
    return @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object {
        $_.ExecutablePath -and $_.ExecutablePath.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase)
    })
}
function Stop-TestProcesses([string]$Root) {
    for ($i = 0; $i -lt 6; $i++) {
        $owned = @(Get-TestProcesses $Root)
        if ($owned.Count -eq 0) { return }
        foreach ($p in $owned) { Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Milliseconds 700
    }
}
function Get-LnkInfo([string]$Path) {
    $ws = New-Object -ComObject WScript.Shell
    $sc = $ws.CreateShortcut($Path)
    return [pscustomobject]@{ TargetPath = $sc.TargetPath; WorkingDirectory = $sc.WorkingDirectory; IconLocation = $sc.IconLocation; Arguments = $sc.Arguments }
}
function Wait-Until([scriptblock]$Condition, [int]$Seconds) {
    $deadline = (Get-Date).AddSeconds($Seconds)
    do {
        if (& $Condition) { return $true }
        Start-Sleep -Milliseconds 500
    } while ((Get-Date) -lt $deadline)
    return [bool](& $Condition)
}

$script:errors = New-Object System.Collections.Generic.List[string]
function Add-Err([string]$Message) { $script:errors.Add($Message) | Out-Null }
function Check([bool]$Condition, [string]$Message) { if (-not $Condition) { Add-Err $Message } }
$vcRuntimeFiles = @('concrt140.dll', 'msvcp140.dll', 'msvcp140_1.dll', 'msvcp140_2.dll', 'msvcp140_atomic_wait.dll', 'msvcp140_codecvt_ids.dll', 'vcamp140.dll', 'vccorlib140.dll', 'vcomp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll', 'vcruntime140_threads.dll')

# Preconditions: never clobber a real installation, shortcut or registration.
if (Test-Path -LiteralPath $regPath) { throw "A SKYOFFICE uninstall registration already exists at $regPath. Refusing to overwrite a real installation; uninstall it first." }
foreach ($p in @($desktopLnk, $groupDir, $defaultInstallDir)) {
    if (Test-Path -LiteralPath $p) { throw "Refusing to run: path already exists and could belong to a real install: $p" }
}
$sidecar = "$installer.sha256"
if (-not (Test-Path -LiteralPath $sidecar -PathType Leaf)) { throw "Missing sidecar hash file: $sidecar" }
$sc = ([IO.File]::ReadAllText($sidecar)).Trim()
if ($sc -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$') { throw "Malformed sidecar: $sidecar" }
$installerHash = Get-Sha256 $installer
if ($sc.Substring(0, 64).ToLowerInvariant() -ne $installerHash) { throw 'Installer SHA-256 does not match its sidecar' }
if ($Matches[2].Trim() -ne $installerName) { throw 'Installer sidecar filename mismatch' }
Write-Host "[1/7] Installer hash matches sidecar: $installerHash"
$sig = Get-AuthenticodeSignature -LiteralPath $installer
Write-Host "      Authenticode status: $($sig.Status) ($($sig.StatusMessage.Trim()))"

$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ('skyoffice-installer-verify-' + [guid]::NewGuid().ToString('N'))
$installDir = Join-Path $tempRoot 'install'
$logsDir = Join-Path $tempRoot 'logs'
$installLog = Join-Path $logsDir 'install.log'
$uninstallLog = Join-Path $logsDir 'uninstall.log'
$fakeLocal = Join-Path $tempRoot 'profile\local'
$fakeRoam = Join-Path $tempRoot 'profile\roaming'
New-Item -ItemType Directory -Force -Path $logsDir, $fakeLocal, $fakeRoam | Out-Null
$installed = $false
$success = $false

try {
    Write-Host "[2/7] Silent per-user install into temporary directory"
    $installArgs = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', '/CURRENTUSER',
        "/DIR=`"$installDir`"", "/GROUP=`"$verifyGroup`"", '/TASKS="desktopicon"', "/LOG=`"$installLog`"")
    $p = Start-Process -FilePath $installer -ArgumentList $installArgs -PassThru -Wait
    if ($p.ExitCode -ne 0) { throw "Installer exited with code $($p.ExitCode); see $installLog" }
    if (-not (Test-Path -LiteralPath (Join-Path $installDir 'DesktopEditors.exe') -PathType Leaf)) { throw "Installed DesktopEditors.exe missing under $installDir" }
    $installed = $true
    Write-Host "      installed to $installDir"

    Write-Host "[3/7] Checking shortcuts and per-user uninstall registration"
    $startLnk = Join-Path $groupDir 'SKYOFFICE.lnk'
    $readmeLnk = Join-Path $groupDir '用户说明（README）.lnk'
    $uninstallLnk = Join-Path $groupDir '卸载 SKYOFFICE.lnk'
    foreach ($l in @($startLnk, $readmeLnk, $uninstallLnk, $desktopLnk)) {
        if (-not (Test-Path -LiteralPath $l -PathType Leaf)) { Add-Err "shortcut missing: $l"; continue }
        $info = Get-LnkInfo $l
        if ($l -eq $startLnk -or $l -eq $desktopLnk) {
            Check ($info.TargetPath -ieq (Join-Path $installDir 'DesktopEditors.exe')) "shortcut target wrong ($l): $($info.TargetPath)"
            Check ($info.WorkingDirectory.TrimEnd('\') -ieq $installDir.TrimEnd('\')) "shortcut working directory wrong ($l): '$($info.WorkingDirectory)'"
        } elseif ($l -eq $uninstallLnk) {
            Check ($info.TargetPath -ieq (Join-Path $installDir 'unins000.exe')) "uninstall shortcut target wrong: $($info.TargetPath)"
        } else {
            Check ($info.TargetPath -ieq (Join-Path $installDir 'README.md')) "README shortcut target wrong: $($info.TargetPath)"
        }
    }
    if (-not (Test-Path -LiteralPath $regPath)) { Add-Err "per-user uninstall registry key missing: $regPath" }
    else {
        $reg = Get-ItemProperty -LiteralPath $regPath
        Check ($reg.DisplayName -like 'SKYOFFICE*') "uninstall DisplayName unexpected: $($reg.DisplayName)"
        Check ($reg.DisplayVersion -eq $version) "uninstall DisplayVersion '$($reg.DisplayVersion)' != '$version'"
        Check (([string]$reg.UninstallString) -match 'unins\d+\.exe') "uninstall UninstallString unexpected: $($reg.UninstallString)"
        Write-Host "      uninstall entry: $($reg.DisplayName) $($reg.DisplayVersion) -> $($reg.UninstallString)"
    }

    Write-Host "[4/7] Verifying installed files against build-manifest.json"
    $manifestPath = Join-Path $installDir 'build-manifest.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { throw 'Installed build-manifest.json is missing' }
    $manifest = [IO.File]::ReadAllText($manifestPath) | ConvertFrom-Json
    Check ($manifest.product -eq 'SKYOFFICE') "manifest product is '$($manifest.product)'"
    Check ($manifest.version -eq $version) "manifest version '$($manifest.version)' != '$version'"
    Check ($manifest.gitTag -eq "v$version") "manifest gitTag '$($manifest.gitTag)' is not v$version"
    Check (-not $manifest.gitDirty) 'manifest records gitDirty=true'
    $expected = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    [long]$manifestBytes = 0
    $checked = 0
    foreach ($entry in @($manifest.files)) {
        $rel = [string]$entry.path
        if (-not $expected.Add($rel)) { Add-Err "duplicate manifest entry: $rel"; continue }
        $manifestBytes += [long]$entry.size
        $fp = Join-Path $installDir ($rel.Replace('/', '\'))
        if (-not (Test-Path -LiteralPath $fp -PathType Leaf)) { Add-Err "installed file missing: $rel"; continue }
        $len = (Get-Item -LiteralPath $fp).Length
        if ($len -ne [long]$entry.size) { Add-Err "installed size mismatch: $rel"; continue }
        if ((Get-Sha256 $fp) -ne ([string]$entry.sha256).ToLowerInvariant()) { Add-Err "installed SHA-256 mismatch: $rel" }
        $checked++
    }
    Check ($manifest.fileCount -eq $expected.Count) "manifest fileCount $($manifest.fileCount) != entries $($expected.Count)"
    Check ([long]$manifest.totalBytes -eq $manifestBytes) 'manifest totalBytes does not match its entries'
    $uninstallerFiles = @()
    $generatedTokenFiles = @('extra-tools/api-token.txt', 'editors/web-apps/apps/api/documents/oo_extra_token.js')
    foreach ($rel in $generatedTokenFiles) {
        if ($expected.Contains($rel)) { Add-Err "deployment token file must not be shipped in the archive/manifest: $rel" }
    }
    foreach ($f in @(Get-ChildItem -LiteralPath $installDir -Recurse -File -Force)) {
        $rel = $f.FullName.Substring($installDir.Length + 1).Replace('\', '/')
        if ($rel -eq 'build-manifest.json') { continue }
        if ($rel -match '^unins\d+\.(exe|dat|msg)$') { $uninstallerFiles += $rel; continue }
        if ($generatedTokenFiles -contains $rel) { continue }
        if (-not $expected.Contains($rel)) { Add-Err "unexpected installed file: $rel" }
    }
    # The installer must provision a fresh per-installation token for the
    # local "Other tools" service instead of shipping one in the archive.
    $installedTokenPath = Join-Path $installDir 'extra-tools\api-token.txt'
    $installedTokenJsPath = Join-Path $installDir 'editors\web-apps\apps\api\documents\oo_extra_token.js'
    if (-not (Test-Path -LiteralPath $installedTokenPath -PathType Leaf)) { Add-Err 'installer did not provision extra-tools\api-token.txt' }
    else {
        $installedToken = [IO.File]::ReadAllText($installedTokenPath)
        if ($installedToken -notmatch '^[0-9a-f]{32,128}$') { Add-Err 'installed api-token.txt is not a valid 32-128 hex token' }
        elseif (-not (Test-Path -LiteralPath $installedTokenJsPath -PathType Leaf)) { Add-Err 'installer did not provision oo_extra_token.js' }
        else {
            $installedTokenJs = [IO.File]::ReadAllText($installedTokenJsPath)
            $expectedJs = "window.__OO_EXTRA_TOKEN__ = '$installedToken';`r`n"
            if ($installedTokenJs -cne $expectedJs) { Add-Err 'installed oo_extra_token.js does not match api-token.txt' }
            else { Write-Host '      per-installation local-tools token provisioned (value not displayed)' }
        }
    }
    Write-Host "      $checked / $($expected.Count) files verified; uninstaller files: $($uninstallerFiles -join ', ')"
    $forbidden = @(Get-ChildItem -LiteralPath $installDir -Recurse -Force -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -in @('__pycache__', 'oo-log.txt', 'oo-boot-probe.txt') -or $_.Extension -in @('.pyc', '.pyo', '.bak') -or
        $_.Name -like '*.prev-*' -or ($_.PSIsContainer -and $_.Name -eq 'logs')
    })
    foreach ($b in $forbidden) { Add-Err "excluded artifact present after install: $($b.FullName.Substring($installDir.Length + 1))" }
    $vcOk = 0
    foreach ($dll in $vcRuntimeFiles) {
        $vp = Join-Path $installDir $dll
        if (-not (Test-Path -LiteralPath $vp -PathType Leaf)) { Add-Err "app-local VC++ runtime DLL missing after install: $dll"; continue }
        $vi = (Get-Item -LiteralPath $vp).VersionInfo
        if ($vi.FileVersion -notmatch '^14\.44\.35211') { Add-Err "app-local VC++ runtime DLL has unexpected version: $dll ($($vi.FileVersion))" }
        $vsig = Get-AuthenticodeSignature -LiteralPath $vp
        if ($vsig.Status -ne 'Valid') { Add-Err "app-local VC++ runtime DLL signature invalid: $dll ($($vsig.Status))" }
        elseif ($vsig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') { Add-Err "app-local VC++ runtime DLL is not signed by Microsoft Corporation: $dll" }
        else { $vcOk++ }
    }
    Check ($vcOk -eq $vcRuntimeFiles.Count) "app-local VC++ runtime verified $vcOk / $($vcRuntimeFiles.Count) DLLs"
    Write-Host "      app-local VC++ runtime: $vcOk / $($vcRuntimeFiles.Count) Microsoft-signed 14.44.35211 DLLs present next to DesktopEditors.exe"

    if (-not $SkipLaunch) {
        Write-Host "[5/7] Launching installed DesktopEditors.exe and verifying it starts"
        $savedLocal = $env:LOCALAPPDATA
        $savedRoam = $env:APPDATA
        $launchProc = $null
        try {
            # Keep application data/cache out of the real profile during the smoke test.
            $env:LOCALAPPDATA = $fakeLocal
            $env:APPDATA = $fakeRoam
            $launchProc = Start-Process -FilePath (Join-Path $installDir 'DesktopEditors.exe') -WorkingDirectory $installDir -PassThru
        } finally {
            $env:LOCALAPPDATA = $savedLocal
            $env:APPDATA = $savedRoam
        }
        $started = Wait-Until {
            $owned = @(Get-TestProcesses $installDir)
            $alive = @($owned | Where-Object { $_.ProcessId -ne $PID })
            return ($alive.Count -gt 0) -or (Test-Path -LiteralPath (Join-Path $installDir 'oo-log.txt'))
        } 45
        Start-Sleep -Seconds 3
        $owned = @(Get-TestProcesses $installDir)
        $visible = @($owned | Where-Object { $_.ProcessId -ne $PID } | ForEach-Object { Get-Process -Id $_.ProcessId -ErrorAction SilentlyContinue } | Where-Object { $_ -and $_.MainWindowHandle -ne 0 })
        $logOk = Test-Path -LiteralPath (Join-Path $installDir 'oo-log.txt')
        Write-Host "      installed processes: $($owned.Count); visible main window(s): $($visible.Count); oo-log.txt created: $logOk"
        if (-not $started) { Add-Err 'installed application did not start (no process launched from install dir and no log file)' }
        Check ($logOk -or $visible.Count -gt 0) 'no evidence of application startup (no oo-log.txt and no visible window)'
        Stop-TestProcesses $installDir
        Start-Sleep -Seconds 1
    } else {
        Write-Host '[5/7] Launch skipped (-SkipLaunch)'
    }

    Write-Host "[6/7] Running bundled uninstaller silently"
    $uninstaller = Join-Path $installDir 'unins000.exe'
    if (-not (Test-Path -LiteralPath $uninstaller -PathType Leaf)) { throw 'unins000.exe missing before uninstall' }
    $up = Start-Process -FilePath $uninstaller -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', "/LOG=`"$uninstallLog`"") -PassThru -Wait
    if ($up.ExitCode -ne 0) { Add-Err "uninstaller exited with code $($up.ExitCode)" }
    $gone = Wait-Until { (-not (Test-Path -LiteralPath $installDir)) -and (-not (Test-Path -LiteralPath $regPath)) } 60
    $installed = $false
    Write-Host "[7/7] Confirming uninstall cleanup"
    if (Test-Path -LiteralPath $installDir) {
        $left = @(Get-ChildItem -LiteralPath $installDir -Recurse -Force -ErrorAction SilentlyContinue | Select-Object -First 15 | ForEach-Object { $_.FullName.Substring($installDir.Length + 1) })
        Add-Err "install directory still exists after uninstall with $($left.Count)+ item(s): $($left -join '; ')"
    }
    if (Test-Path -LiteralPath $regPath) { Add-Err "uninstall registry key still exists after uninstall: $regPath" }
    foreach ($l in @($startLnk, $readmeLnk, $uninstallLnk, $desktopLnk)) {
        if (Test-Path -LiteralPath $l) { Add-Err "shortcut still exists after uninstall: $l" }
    }
    if (Test-Path -LiteralPath $groupDir) {
        $leftGroup = @(Get-ChildItem -LiteralPath $groupDir -Force -ErrorAction SilentlyContinue)
        if ($leftGroup.Count -gt 0) { Add-Err "Start Menu group still contains items after uninstall: $groupDir" }
    }
    Check (-not (Test-Path -LiteralPath $defaultInstallDir)) "default install directory was unexpectedly created: $defaultInstallDir"

    if ($script:errors.Count -gt 0) {
        Write-Host ''
        Write-Host "[FAIL] $($script:errors.Count) installer verification error(s):"
        $script:errors | Select-Object -First 40 | ForEach-Object { Write-Host "  - $_" }
        throw "installer verification failed with $($script:errors.Count) error(s)"
    }
    $success = $true
    Write-Host ''
    Write-Host '[OK] Installer verification passed'
    Write-Host "     installer : $installer"
    Write-Host "     sha256    : $installerHash"
    Write-Host "     installed files verified : $checked (+ build-manifest.json, $($uninstallerFiles -join ', '))"
    Write-Host "     app-local VC++ x64 runtime : $vcOk / $($vcRuntimeFiles.Count) DLLs present with valid Microsoft signatures"
    Write-Host "     shortcuts / uninstall registration / launch / silent uninstall / cleanup: OK"
} finally {
    if ($installed -or (Test-Path -LiteralPath $installDir)) {
        if (Test-Path -LiteralPath $installDir) { Stop-TestProcesses $installDir }
        $un = Join-Path $installDir 'unins000.exe'
        if (Test-Path -LiteralPath $un -PathType Leaf) {
            try { Start-Process -FilePath $un -ArgumentList @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART') -Wait -ErrorAction SilentlyContinue | Out-Null } catch { }
            $null = Wait-Until { -not (Test-Path -LiteralPath $installDir) } 30
        }
        if (Test-Path -LiteralPath $desktopLnk) { Remove-Item -LiteralPath $desktopLnk -Force -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $groupDir) { Remove-Item -LiteralPath $groupDir -Recurse -Force -ErrorAction SilentlyContinue }
        if (Test-Path -LiteralPath $installDir) { Remove-Item -LiteralPath $installDir -Recurse -Force -ErrorAction SilentlyContinue }
        if (-not $success -and (Test-Path -LiteralPath $regPath)) { Remove-Item -LiteralPath $regPath -Recurse -Force -ErrorAction SilentlyContinue }
    }
    if ($success) {
        if (Test-Path -LiteralPath $tempRoot) { Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue }
    } else {
        Write-Host "      test artifacts/logs kept for diagnosis: $tempRoot"
    }
}
