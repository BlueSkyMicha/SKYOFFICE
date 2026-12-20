<#
.SYNOPSIS
  Download and prepare a repo-local Inno Setup 6.7.4 compiler for building the installer.
.DESCRIPTION
  Uses the official GitHub release asset from jrsoftware/issrc, verifies its pinned
  SHA-256 against the digest published in the GitHub release metadata, and installs
  it per-user into .buildtools\InnoSetup-6.7.4 (no administrator rights, no icons).
  The ChineseSimplified.isl shipped in installer\ is checked against the pinned hash
  of the file from the official issrc repository.
  Nothing in this script touches the system-wide "Program Files" Inno Setup, if any.
.PARAMETER InstallDir
  Optional alternative compiler directory. Default: <repo>\.buildtools\InnoSetup-6.7.4
.EXAMPLE
  pwsh -File tools\bootstrap_innosetup.ps1
#>
[CmdletBinding()]
param(
    [string]$InstallDir
)

$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$version = '6.7.4'
if (-not $InstallDir) { $InstallDir = Join-Path $repo ".buildtools\InnoSetup-$version" }
$InstallDir = [IO.Path]::GetFullPath($InstallDir)
$iscc = Join-Path $InstallDir 'ISCC.exe'
if (Test-Path -LiteralPath $iscc -PathType Leaf) {
    Write-Host "[OK] Inno Setup compiler already present: $iscc"
    exit 0
}

function Get-Sha256([string]$Path) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $fs = [System.IO.File]::OpenRead($Path)
        try { return ([BitConverter]::ToString($sha.ComputeHash($fs)) -replace '-', '').ToLowerInvariant() }
        finally { $fs.Dispose() }
    } finally { $sha.Dispose() }
}

# Official release asset: https://github.com/jrsoftware/issrc/releases/tag/is-6_7_4
$url = 'https://github.com/jrsoftware/issrc/releases/download/is-6_7_4/innosetup-6.7.4.exe'
$expectedExe = 'a549929319f9120716677c685535ca4671e4b937b5fdc87e2585f32d8eb30e8c'
$expectedIsl = 'e0b0b350e2245f3c5e65586dfe43d574f6e7f06f2261149aba284954b3fc9a8d'

$isl = Join-Path $repo 'installer\ChineseSimplified.isl'
if (-not (Test-Path -LiteralPath $isl -PathType Leaf)) { throw "Missing installer language file: $isl" }
$islHash = Get-Sha256 $isl
if ($islHash -ne $expectedIsl) {
    throw "installer\ChineseSimplified.isl SHA-256 mismatch (expected $expectedIsl, got $islHash). It must stay the unmodified official translation."
}

$downloads = Join-Path $repo '.buildtools\downloads'
New-Item -ItemType Directory -Force -Path $downloads | Out-Null
$exe = Join-Path $downloads "innosetup-$version.exe"
$needDownload = $true
if (Test-Path -LiteralPath $exe -PathType Leaf) {
    if ((Get-Sha256 $exe) -eq $expectedExe) { $needDownload = $false }
    else { Remove-Item -LiteralPath $exe -Force }
}
if ($needDownload) {
    Write-Host "Downloading official Inno Setup $version..."
    $curl = Get-Command curl.exe -ErrorAction SilentlyContinue
    if ($curl) {
        & $curl.Source -fL --retry 3 --connect-timeout 20 --max-time 300 -o $exe $url
        if ($LASTEXITCODE -ne 0) { throw "curl download failed with exit code $LASTEXITCODE" }
    } else {
        Invoke-WebRequest -Uri $url -OutFile $exe
    }
}
$exeHash = Get-Sha256 $exe
if ($exeHash -ne $expectedExe) {
    Remove-Item -LiteralPath $exe -Force -ErrorAction SilentlyContinue
    throw "Downloaded Inno Setup SHA-256 mismatch (expected $expectedExe, got $exeHash); removed the download."
}

Write-Host "Installing Inno Setup $version per-user into repo-local compiler directory..."
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
$argList = @('/VERYSILENT', '/SUPPRESSMSGBOXES', '/NORESTART', '/SP-', '/CURRENTUSER', '/NOICONS', "/DIR=`"$InstallDir`"")
$p = Start-Process -FilePath $exe -ArgumentList $argList -PassThru -Wait
if ($p.ExitCode -ne 0) { throw "Inno Setup installer exited with code $($p.ExitCode)" }
if (-not (Test-Path -LiteralPath $iscc -PathType Leaf)) { throw "ISCC.exe was not created at $iscc" }
Write-Host "[OK] ISCC ready: $iscc"
