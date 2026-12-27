[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$RuntimeDir,
    [switch]$Force
)

# Provision the per-runtime token for the local "Other tools" helper.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File tools\set_extra_tools_token.ps1 -RuntimeDir app\DesktopEditors
# The token is written only into the ignored runtime directory:
#   extra-tools\api-token.txt
#   editors\web-apps\apps\api\documents\oo_extra_token.js
# Never commit or include either file in a source archive.

$ErrorActionPreference = 'Stop'
$runtime = (Resolve-Path -LiteralPath $RuntimeDir).Path
$toolDst = Join-Path $runtime 'extra-tools'
$apiDir = Join-Path $runtime 'editors\web-apps\apps\api\documents'
if (-not (Test-Path -LiteralPath $toolDst -PathType Container)) {
    throw "extra-tools directory not found under $runtime"
}
if (-not (Test-Path -LiteralPath $apiDir -PathType Container)) {
    throw "editors\web-apps\apps\api\documents not found under $runtime"
}

$tokenFile = Join-Path $toolDst 'api-token.txt'
$token = ''
if ((Test-Path -LiteralPath $tokenFile -PathType Leaf) -and -not $Force) {
    $existing = ([System.IO.File]::ReadAllText($tokenFile)).Trim()
    if ($existing -match '^[0-9a-fA-F]{32,128}$') {
        $token = $existing.ToLowerInvariant()
    }
}
if (-not $token) {
    $bytes = New-Object byte[] 32
    $rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
    try {
        $rng.GetBytes($bytes)
    } finally {
        $rng.Dispose()
    }
    $token = -join ($bytes | ForEach-Object { $_.ToString('x2') })
    [System.IO.File]::WriteAllText($tokenFile, $token, [System.Text.Encoding]::ASCII)
    Write-Host 'Generated a new random local-tools token (value not displayed).'
} else {
    Write-Host 'Kept the existing valid local-tools token (use -Force to rotate it).'
}

$tokenJs = Join-Path $apiDir 'oo_extra_token.js'
$tokenJsText = "window.__OO_EXTRA_TOKEN__ = '" + $token + "';`r`n"
[System.IO.File]::WriteAllText($tokenJs, $tokenJsText, (New-Object System.Text.UTF8Encoding($false)))
Write-Host "Runtime token files are ready under $runtime"
