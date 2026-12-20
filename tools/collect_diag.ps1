<#
.SYNOPSIS
  Collect a small, local diagnostic bundle for SKYOFFICE troubleshooting.
.DESCRIPTION
  Copies only: build-manifest.json (if present next to the runtime), oo-log.txt,
  logs\extra-tools.log, and a generated system/version summary. It does NOT collect
  user documents, settings.xml, recents.xml, recovery files, clipboard, plugin
  credentials or environment variables. Logs may still contain local paths and
  document names - review the bundle before sharing it. Nothing is uploaded.
.PARAMETER OutputDir
  New/empty directory for the bundle. Default: <repo>\diag-<timestamp>.
.PARAMETER AppDir
  Runtime directory containing DesktopEditors.exe. Default: <repo>\app\DesktopEditors.
.EXAMPLE
  pwsh -File tools\collect_diag.ps1
#>
[CmdletBinding()]
param(
    [string]$OutputDir,
    [string]$AppDir
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
if (-not $AppDir) { $AppDir = Join-Path $repo 'app\DesktopEditors' }
if (-not (Test-Path -LiteralPath $AppDir -PathType Container)) { throw "Runtime directory not found: $AppDir" }
$AppDir = (Resolve-Path -LiteralPath $AppDir).Path
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
if (-not $OutputDir) { $OutputDir = Join-Path $repo "diag-$stamp" }
if (Test-Path -LiteralPath $OutputDir) {
    $existing = @(Get-ChildItem -LiteralPath $OutputDir -Force -ErrorAction SilentlyContinue)
    if ($existing.Count -gt 0) { throw "OutputDir already exists and is not empty: $OutputDir" }
} else {
    New-Item -ItemType Directory -Force -Path $OutputDir | Out-Null
}
$OutputDir = (Resolve-Path -LiteralPath $OutputDir).Path
New-Item -ItemType Directory -Force -Path (Join-Path $OutputDir 'logs') | Out-Null

$collected = New-Object System.Collections.Generic.List[string]
function Copy-OptionalLog([string]$Source, [string]$RelativeDest) {
    if (Test-Path -LiteralPath $Source -PathType Leaf) {
        $dest = Join-Path $OutputDir $RelativeDest
        Copy-Item -LiteralPath $Source -Destination $dest -Force
        $collected.Add("$RelativeDest ($((Get-Item -LiteralPath $dest).Length) bytes)")
    } else {
        $collected.Add("$RelativeDest (not present)")
    }
}

# Only known log/manifest files - never settings.xml, recents.xml, recover\ or documents.
$appParent = Split-Path -Path $AppDir -Parent
Copy-OptionalLog (Join-Path $appParent 'build-manifest.json') 'build-manifest.json'
Copy-OptionalLog (Join-Path $AppDir 'oo-log.txt') 'oo-log.txt'
Copy-OptionalLog (Join-Path $AppDir 'logs\extra-tools.log') 'logs\extra-tools.log'

$info = New-Object System.Collections.Generic.List[string]
$info.Add("SKYOFFICE diagnostics generated (local only, not uploaded): $((Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'))")
try {
    $os = Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop
    $info.Add("OS: $($os.Caption) $($os.Version) (build $($os.BuildNumber)), $($os.OSArchitecture)")
} catch { $info.Add("OS: (query failed: $($_.Exception.Message))") }
$info.Add("PowerShell: $($PSVersionTable.PSVersion) $($PSVersionTable.PSEdition)")
$info.Add("Process architecture: $([System.Runtime.InteropServices.RuntimeInformation]::ProcessArchitecture)")
foreach ($exe in @('DesktopEditors.exe', 'editors.exe')) {
    $p = Join-Path $AppDir $exe
    if (Test-Path -LiteralPath $p -PathType Leaf) {
        $f = Get-Item -LiteralPath $p
        $vi = $f.VersionInfo
        $info.Add("${exe}: exists, $($f.Length) bytes, FileVersion=$($vi.FileVersion), ProductVersion=$($vi.ProductVersion), Product=$($vi.ProductName), Company=$($vi.CompanyName)")
    } else {
        $info.Add("${exe}: missing")
    }
}
$pyPathFile = Join-Path $AppDir 'extra-tools\python-path.txt'
if (Test-Path -LiteralPath $pyPathFile -PathType Leaf) {
    $info.Add("extra-tools python-path.txt: '$([IO.File]::ReadAllText($pyPathFile))'")
} else { $info.Add('extra-tools python-path.txt: missing') }
$py = Join-Path $AppDir 'extra-tools\python\python.exe'
$pyw = Join-Path $AppDir 'extra-tools\python\pythonw.exe'
$info.Add("extra-tools python.exe: $(Test-Path -LiteralPath $py -PathType Leaf); pythonw.exe: $(Test-Path -LiteralPath $pyw -PathType Leaf)")
if (Test-Path -LiteralPath $py -PathType Leaf) {
    try {
        $pv = @(& $py -I -B --version 2>&1 | ForEach-Object { "$_" })
        $info.Add("bundled Python --version (exit $LASTEXITCODE): $($pv -join ' ')")
    } catch { $info.Add("bundled Python version query failed: $($_.Exception.Message)") }
}
$updates = Join-Path $AppDir 'updatesvc.exe.disabled'
$info.Add("auto-update service disabled marker present: $(Test-Path -LiteralPath $updates -PathType Leaf)")
$info.Add('')
$info.Add('Collected files:')
foreach ($c in $collected) { $info.Add("  - $c") }
[IO.File]::WriteAllText((Join-Path $OutputDir 'system-info.txt'), ($info -join "`r`n") + "`r`n", [Text.UTF8Encoding]::new($false))

$privacy = @(
    'SKYOFFICE diagnostic bundle',
    '',
    'This folder was generated locally by collect_diag.ps1 and has NOT been uploaded anywhere.',
    'It intentionally does NOT contain settings.xml, recents.xml, recovery files, documents, clipboard data, plugin credentials or environment variables.',
    'However, oo-log.txt and logs\extra-tools.log may contain local file paths, document names, or error messages with such details.',
    'Please review every file in this bundle and redact private information before sharing it in an issue or with a maintainer.',
    '',
    "Generated (UTC): $((Get-Date).ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ'))"
)
[IO.File]::WriteAllText((Join-Path $OutputDir 'README-PRIVACY.txt'), ($privacy -join "`r`n") + "`r`n", [Text.UTF8Encoding]::new($false))

$zipOut = "$OutputDir.zip"
if (Test-Path -LiteralPath $zipOut) { Remove-Item -LiteralPath $zipOut -Force }
[System.IO.Compression.ZipFile]::CreateFromDirectory($OutputDir, $zipOut, [System.IO.Compression.CompressionLevel]::Optimal, $true)

Write-Host "[OK] Diagnostic bundle created locally (nothing uploaded):"
Write-Host "     folder: $OutputDir"
Write-Host "     zip   : $zipOut ($([math]::Round((Get-Item -LiteralPath $zipOut).Length / 1KB, 1)) KB)"
Write-Host '     Review logs for private paths/document names before sharing.'
