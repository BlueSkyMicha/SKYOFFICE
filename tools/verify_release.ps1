<#
.SYNOPSIS
  Extract a SKYOFFICE release archive and verify it end-to-end (read-only on the repo).
.DESCRIPTION
  Checks the .zip.sha256 sidecar, extracts the archive into a temporary directory,
  verifies every file against build-manifest.json (size + SHA-256), looks for
  unexpected or excluded files, checks key runtime files, and runs the bundled
  Python interpreter to import dependencies and compile the extra-tools scripts.
  The sibling SKYOFFICE-Setup-<ver>.exe, its .sha256 sidecar and
  SHA256SUMS.txt are verified too. If the sibling SKYOFFICE-<ver>-source.zip
  exists it is also verified (hash and required entries; pass -SkipSourceZip
  to skip that part, or -SkipInstaller to skip the setup hash check).
.PARAMETER ZipPath
  Path to dist\SKYOFFICE-<ver>-win64.zip.
.PARAMETER ExtractTo
  Optional empty directory to keep the extracted release in. Default: a temp dir
  that is deleted at the end.
.PARAMETER SkipSourceZip
  Do not verify the sibling source archive.
.PARAMETER SkipInstaller
  Do not verify the sibling setup executable hash.
.PARAMETER AllowDirty
  Allow a build-manifest whose gitDirty flag is true (for internal dry runs only).
.EXAMPLE
  pwsh -File tools\verify_release.ps1 -ZipPath dist\SKYOFFICE-1.0.2-win64.zip
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)][string]$ZipPath,
    [string]$ExtractTo,
    [switch]$SkipSourceZip,
    [switch]$SkipInstaller,
    [switch]$AllowDirty
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-Sha256([string]$Path) {
    $sha = [System.Security.Cryptography.SHA256]::Create()
    try {
        $fs = [System.IO.File]::OpenRead($Path)
        try { return ([BitConverter]::ToString($sha.ComputeHash($fs)) -replace '-', '').ToLowerInvariant() }
        finally { $fs.Dispose() }
    } finally { $sha.Dispose() }
}
function Add-Err([string]$Message) { $script:errors.Add($Message) | Out-Null }
function Assert-Condition([bool]$Condition, [string]$Message) { if (-not $Condition) { Add-Err $Message } }

$zip = (Resolve-Path -LiteralPath $ZipPath).Path
$zipDir = Split-Path -Path $zip -Parent
$zipBase = [IO.Path]::GetFileNameWithoutExtension($zip)
if ($zipBase -notmatch '^SKYOFFICE-(?<ver>.+)-win64$') { throw "Unexpected archive name '$zipBase' (expected SKYOFFICE-<version>-win64.zip)" }
$version = $Matches['ver']
$script:errors = New-Object System.Collections.Generic.List[string]
$vcRuntimeFiles = @('concrt140.dll', 'msvcp140.dll', 'msvcp140_1.dll', 'msvcp140_2.dll', 'msvcp140_atomic_wait.dll', 'msvcp140_codecvt_ids.dll', 'vcamp140.dll', 'vccorlib140.dll', 'vcomp140.dll', 'vcruntime140.dll', 'vcruntime140_1.dll', 'vcruntime140_threads.dll')

Write-Host "[1/7] Verifying archive, installer and SHA256SUMS hashes"
$sidecar = "$zip.sha256"
if (-not (Test-Path -LiteralPath $sidecar -PathType Leaf)) { throw "Missing sidecar hash file: $sidecar" }
$sidecarText = ([IO.File]::ReadAllText($sidecar)).Trim()
if ($sidecarText -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$') { throw "Malformed sidecar hash file: $sidecar" }
$declaredHash = $Matches[1].ToLowerInvariant()
$declaredName = $Matches[2].Trim()
if ($declaredName -ne "$zipBase.zip") { throw "Sidecar names '$declaredName' but archive is '$zipBase.zip'" }
$actualZipHash = Get-Sha256 $zip
if ($declaredHash -ne $actualZipHash) { throw "ZIP SHA-256 mismatch: expected $declaredHash, got $actualZipHash" }
Write-Host "      archive sha256 matches: $actualZipHash"

$setupHash = $null
$setupBase = "SKYOFFICE-Setup-$version"
$setupPath = Join-Path $zipDir "$setupBase.exe"
if (-not $SkipInstaller) {
    if (-not (Test-Path -LiteralPath $setupPath -PathType Leaf)) { throw "Missing sibling installer: $setupPath" }
    $setupSidecar = "$setupPath.sha256"
    if (-not (Test-Path -LiteralPath $setupSidecar -PathType Leaf)) { throw "Missing installer sidecar hash file: $setupSidecar" }
    $setupSidecarText = ([IO.File]::ReadAllText($setupSidecar)).Trim()
    if ($setupSidecarText -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$') { throw "Malformed installer sidecar: $setupSidecar" }
    $declaredSetupHash = $Matches[1].ToLowerInvariant()
    $declaredSetupName = $Matches[2].Trim()
    if ($declaredSetupName -ne "$setupBase.exe") { throw "Installer sidecar names '$declaredSetupName' but installer is '$setupBase.exe'" }
    $setupHash = Get-Sha256 $setupPath
    if ($declaredSetupHash -ne $setupHash) { throw "Installer SHA-256 mismatch: expected $declaredSetupHash, got $setupHash" }
    Write-Host "      installer sha256 matches: $setupHash"

    $sumsPath = Join-Path $zipDir 'SHA256SUMS.txt'
    if (-not (Test-Path -LiteralPath $sumsPath -PathType Leaf)) { Add-Err 'SHA256SUMS.txt is missing' }
    else {
        $sumEntries = @{}
        foreach ($line in @(Get-Content -LiteralPath $sumsPath)) {
            if ($line -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$') { Add-Err "Malformed SHA256SUMS.txt line: $line"; continue }
            $h = $Matches[1].ToLowerInvariant()
            $n = $Matches[2].Trim()
            if ($sumEntries.ContainsKey($n)) { Add-Err "Duplicate SHA256SUMS.txt entry: $n"; continue }
            $sumEntries[$n] = $h
        }
        foreach ($pair in @(@("$setupBase.exe", $setupHash), @("$zipBase.zip", $actualZipHash))) {
            if (-not $sumEntries.ContainsKey($pair[0])) { Add-Err "SHA256SUMS.txt is missing $($pair[0])" }
            elseif ($sumEntries[$pair[0]] -ne $pair[1]) { Add-Err "SHA256SUMS.txt hash mismatch for $($pair[0])" }
        }
        $expectedNames = @("$setupBase.exe", "$zipBase.zip", "SKYOFFICE-$version-source.zip") | Sort-Object
        $actualNames = @($sumEntries.Keys | Sort-Object)
        if (($expectedNames -join '|') -ne ($actualNames -join '|')) { Add-Err "SHA256SUMS.txt lists unexpected files: $($actualNames -join ', ')" }
        foreach ($srcKey in @($sumEntries.Keys | Where-Object { $_ -like '*-source.zip' })) {
            $srcCandidate = Join-Path $zipDir $srcKey
            if (Test-Path -LiteralPath $srcCandidate -PathType Leaf) {
                if ($sumEntries[$srcKey] -ne (Get-Sha256 $srcCandidate)) { Add-Err "SHA256SUMS.txt hash mismatch for $srcKey" }
            }
        }
        if ($script:errors.Count -gt 0) { throw "hash verification failed: $($script:errors -join '; ')" }
        Write-Host "      SHA256SUMS.txt entries match actual artifacts"
    }
}

$tempRoot = Join-Path ([IO.Path]::GetTempPath()) ("skyoffice-verify-" + [guid]::NewGuid().ToString('N'))
if ($ExtractTo) {
    if (Test-Path -LiteralPath $ExtractTo) {
        $existing = @(Get-ChildItem -LiteralPath $ExtractTo -Force -ErrorAction SilentlyContinue)
        if ($existing.Count -gt 0) { throw "ExtractTo directory must be empty or absent: $ExtractTo" }
    }
    $extractRoot = [IO.Path]::GetFullPath($ExtractTo)
} else {
    $extractRoot = $tempRoot
}

try {
    Write-Host "[2/7] Extracting archive"
    New-Item -ItemType Directory -Force -Path $extractRoot | Out-Null
    [System.IO.Compression.ZipFile]::ExtractToDirectory($zip, $extractRoot)
    $topDirs = @(Get-ChildItem -LiteralPath $extractRoot -Directory -Force)
    if ($topDirs.Count -ne 1 -or $topDirs[0].Name -ne $zipBase) { throw "Archive must contain exactly one top-level folder named '$zipBase'" }
    $top = Join-Path $extractRoot $zipBase

    $manifestPath = Join-Path $top 'build-manifest.json'
    if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { throw 'build-manifest.json is missing from the archive root' }
    $manifest = [IO.File]::ReadAllText($manifestPath) | ConvertFrom-Json
    Assert-Condition ($manifest.product -eq 'SKYOFFICE') "manifest product is '$($manifest.product)'"
    Assert-Condition ($manifest.version -eq $version) "manifest version '$($manifest.version)' != archive version '$version'"
    if ($manifest.gitDirty -and -not $AllowDirty) { Add-Err 'manifest records gitDirty=true: release was built from a dirty working tree' }
    if (-not $manifest.gitCommit -or $manifest.gitCommit -eq 'uncommitted') { Add-Err 'manifest has no git commit' }

    Write-Host "[3/7] Verifying $($manifest.fileCount) files against manifest (size + SHA-256)"
    $expected = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
    [long]$manifestBytes = 0
    foreach ($entry in @($manifest.files)) {
        $rel = [string]$entry.path
        if (-not $expected.Add($rel)) { Add-Err "duplicate manifest entry: $rel"; continue }
        $manifestBytes += [long]$entry.size
        $p = Join-Path $top ($rel.Replace('/', '\'))
        if (-not (Test-Path -LiteralPath $p -PathType Leaf)) { Add-Err "missing file: $rel"; continue }
        $len = (Get-Item -LiteralPath $p).Length
        if ($len -ne [long]$entry.size) { Add-Err "size mismatch: $rel (manifest $($entry.size), actual $len)" }
        $h = Get-Sha256 $p
        if ($h -ne ([string]$entry.sha256).ToLowerInvariant()) { Add-Err "SHA-256 mismatch: $rel" }
    }
    Assert-Condition ($manifest.fileCount -eq $expected.Count) "manifest fileCount $($manifest.fileCount) != entries $($expected.Count)"
    Assert-Condition ([long]$manifest.totalBytes -eq $manifestBytes) "manifest totalBytes $($manifest.totalBytes) != sum $manifestBytes"
    $actualCount = 0
    foreach ($f in @(Get-ChildItem -LiteralPath $top -Recurse -File -Force)) {
        $actualCount++
        $rel = $f.FullName.Substring($top.Length + 1).Replace('\', '/')
        if ($rel -eq 'build-manifest.json') { continue }
        if (-not $expected.Contains($rel)) { Add-Err "unexpected file not in manifest: $rel" }
    }
    Assert-Condition ($actualCount -eq ($expected.Count + 1)) "archive has $actualCount files; manifest + manifest.json should be $($expected.Count + 1)"

    Write-Host "[4/7] Checking cleanliness and required files"
    $forbidden = @(Get-ChildItem -LiteralPath $top -Recurse -Force -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -in @('__pycache__', 'oo-log.txt', 'oo-boot-probe.txt', 'api-token.txt', 'oo_extra_token.js') -or
        $_.Extension -in @('.pyc', '.pyo', '.bak') -or
        $_.Name -like '*.prev-*' -or
        ($_.PSIsContainer -and $_.Name -eq 'logs')
    })
    foreach ($b in ($forbidden | Select-Object -First 20)) { Add-Err "excluded artifact present: $($b.FullName.Substring($top.Length + 1))" }

    $requiredTop = @(
        'SKYOFFICE.bat', 'README.md', 'README.en.md', 'DEVELOPMENT.md', 'DEVELOPMENT.en.md', 'CHANGELOG.md', 'CHANGELOG.en.md', 'THIRD-PARTY-NOTICES.md', 'THIRD-PARTY-NOTICES.en.md', 'SOURCE-OFFER.md', 'SOURCE-OFFER.en.md', 'VALIDATION.md', 'VALIDATION.en.md', 'NOTICE', 'LICENSE',
        'DesktopEditors.exe', 'editors.exe',
        'editors\web-apps\apps\api\documents\oo_extras.js', 'editors\web-apps\apps\api\documents\oo_extra_ui.js',
        'extra-tools\extra_tools.py', 'extra-tools\extra_tools_server.py', 'extra-tools\provision_token.py',
        'extra-tools\office_export.ps1', 'extra-tools\ocr_win.ps1', 'extra-tools\pdf_render.ps1', 'extra-tools\launch.cmd', 'extra-tools\python-path.txt',
        'extra-tools\python\python.exe', 'extra-tools\python\pythonw.exe', 'extra-tools\python\LICENSE.txt',
        'editors\sdkjs-plugins\{9DC93CDB-B576-4F0C-B55E-FCC9C48DD007}\config.json',
        'editors\sdkjs-plugins\{9DC93CDB-B576-4F0C-B55E-FCC9C48DD777}\config.json',
        'editors\sdkjs-plugins\{6C1D9E42-7A3B-4F58-B0E4-3C2D1A9F8B11}\config.json',
        'desktop-sdk-plugins\aitools-bridge\aitools-bridge.dll',
        'licenses\python\python-docx-LICENSE', 'licenses\python\pypdf-LICENSE',
        'vendor\vc-runtime\manifest.json', 'vendor\vc-runtime\LICENSE.rtf', 'vendor\vc-runtime\README.md'
    ) + $vcRuntimeFiles
    foreach ($rel in $requiredTop) {
        if (-not (Test-Path -LiteralPath (Join-Path $top $rel) -PathType Leaf)) { Add-Err "required release file missing: $rel" }
    }
    $vcImported = Join-Path $top 'vendor\vc-runtime\manifest.json'
    if (Test-Path -LiteralPath $vcImported -PathType Leaf) {
        $vcm = [IO.File]::ReadAllText($vcImported) | ConvertFrom-Json
        $vcExpected = @($vcRuntimeFiles | Sort-Object) -join '|'
        $vcActual = @($vcm.files | ForEach-Object { [string]$_.name } | Sort-Object) -join '|'
        if ($vcm.version -ne '14.44.35211.0' -or $vcm.architecture -ne 'x64' -or $vcActual -ne $vcExpected) {
            Add-Err 'vendored VC++ runtime manifest does not describe the expected 14.44.35211.0 x64 CRT set'
        } else {
            foreach ($e in @($vcm.files)) {
                $vp = Join-Path $top ([string]$e.name)
                if (-not (Test-Path -LiteralPath $vp -PathType Leaf)) { continue }
                if ((Get-Item -LiteralPath $vp).Length -ne [long]$e.size -or (Get-Sha256 $vp) -ne ([string]$e.sha256).ToLowerInvariant()) {
                    Add-Err "app-local VC++ runtime does not match vendored manifest: $($e.name)"
                }
                $sig = Get-AuthenticodeSignature -LiteralPath $vp
                if ($sig.Status -ne 'Valid') { Add-Err "app-local VC++ runtime Authenticode signature is not valid: $($e.name) ($($sig.Status))" }
                $ver = (Get-Item -LiteralPath $vp).VersionInfo.FileVersion
                if ($ver -notmatch '^14\.44\.35211') { Add-Err "app-local VC++ runtime version unexpected: $($e.name) = $ver" }
            }
            if ($script:errors.Count -eq 0) { Write-Host "      app-local Microsoft VC++ x64 runtime: 12 DLLs, version 14.44.35211.0, hashes + Authenticode OK" }
        }
    }
    $pathFile = Join-Path $top 'extra-tools\python-path.txt'
    if (Test-Path -LiteralPath $pathFile) {
        $v = [IO.File]::ReadAllText($pathFile)
        if ($v -cne 'extra-tools\python\pythonw.exe') { Add-Err "python-path.txt is not the relative portable path" }
    }
    $launcherText = if (Test-Path -LiteralPath (Join-Path $top 'SKYOFFICE.bat')) { [IO.File]::ReadAllText((Join-Path $top 'SKYOFFICE.bat')) } else { '' }
    Assert-Condition ($launcherText -match 'DesktopEditors\.exe' -and $launcherText -notmatch '[A-Za-z]:\\') 'SKYOFFICE.bat must launch DesktopEditors.exe via relative path (no drive-letter paths)'

    # Privacy and credential hygiene.  Patterns are generic; machine/account
    # names are read from the build environment at run time and never stored
    # in this public script.
    $scanFiles = New-Object System.Collections.Generic.List[string]
    foreach ($d in @('README.md', 'README.en.md', 'DEVELOPMENT.md', 'DEVELOPMENT.en.md', 'CHANGELOG.md', 'CHANGELOG.en.md', 'THIRD-PARTY-NOTICES.md', 'THIRD-PARTY-NOTICES.en.md', 'SOURCE-OFFER.md', 'SOURCE-OFFER.en.md', 'VALIDATION.md', 'VALIDATION.en.md', 'NOTICE', 'SKYOFFICE.bat')) {
        $p = Join-Path $top $d
        if (Test-Path -LiteralPath $p -PathType Leaf) { $scanFiles.Add($p) }
    }
    foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $top 'extra-tools') -File -ErrorAction SilentlyContinue)) { $scanFiles.Add($f.FullName) }
    foreach ($f in @(Get-ChildItem -LiteralPath (Join-Path $top 'editors\web-apps\apps\api\documents') -File -ErrorAction SilentlyContinue | Where-Object { $_.Name -in @('oo_extras.js', 'oo_extra_ui.js') })) { $scanFiles.Add($f.FullName) }
    $customDir = Join-Path $top 'editors\sdkjs-plugins\{6C1D9E42-7A3B-4F58-B0E4-3C2D1A9F8B11}'
    foreach ($f in @(Get-ChildItem -LiteralPath $customDir -Recurse -File -ErrorAction SilentlyContinue | Where-Object { $_.Extension -in @('.js', '.json', '.html', '.css', '.md', '.txt') })) { $scanFiles.Add($f.FullName) }
    foreach ($f in @(Get-ChildItem -LiteralPath $zipDir -File -Filter 'VERIFY-REPORT*.md' -ErrorAction SilentlyContinue)) { $scanFiles.Add($f.FullName) }
    $leakPatterns = @(
        @('developer-home-path', '[A-Za-z]:[\\/]+Users[\\/]+[A-Za-z0-9._-]+'),
        @('possible-api-key', 'sk-[A-Za-z0-9_-]{24,}')
    )
    if ($env:COMPUTERNAME -and $env:COMPUTERNAME.Length -ge 4) {
        $leakPatterns += ,@('machine-name', [regex]::Escape($env:COMPUTERNAME))
    }
    $reservedAccounts = @('user', 'users', 'admin', 'administrator', 'runner', 'builder', 'root')
    if ($env:USERNAME -and $env:USERNAME -match '^[A-Za-z][A-Za-z0-9._-]{3,}$' -and $env:USERNAME.ToLowerInvariant() -notin $reservedAccounts) {
        $leakPatterns += ,@('account-name', ('(?<![A-Za-z0-9])' + [regex]::Escape($env:USERNAME) + '(?![A-Za-z0-9])'))
    }
    foreach ($f in $scanFiles) {
        $text = [IO.File]::ReadAllText($f)
        foreach ($pair in $leakPatterns) {
            if ($text -match $pair[1]) {
                $label = if ($f.StartsWith($top + '\', [StringComparison]::OrdinalIgnoreCase)) { $f.Substring($top.Length + 1) } else { Split-Path -Leaf $f }
                Add-Err "$($pair[0]) pattern found in $label"
            }
        }
    }
    # The four converter binaries are built from this project's sources and
    # have in the past embedded the build machine's profile path.  Check both
    # narrow and wide strings; vendor DLLs (including signed VC++) are not
    # rewritten or flagged by this check.
    $ownBinaryLeak = '[A-Za-z]:[\\/]+Users[\\/]+[A-Za-z0-9._-]+'
    $environmentMarkers = @($env:COMPUTERNAME) | Where-Object { $_ -and $_.Length -ge 4 }
    foreach ($rel in @('converter\DjVuFile.dll', 'converter\icuuc74.dll', 'converter\ooxmlsignature.dll', 'converter\x2t.exe')) {
        $bp = Join-Path $top $rel
        if (-not (Test-Path -LiteralPath $bp -PathType Leaf)) { Add-Err "first-party converter binary missing: $rel"; continue }
        $bytes = [IO.File]::ReadAllBytes($bp)
        $narrow = [Text.Encoding]::Latin1.GetString($bytes)
        $wide = [Text.Encoding]::Unicode.GetString($bytes)
        if ($narrow -match $ownBinaryLeak -or $wide -match $ownBinaryLeak) {
            Add-Err "developer profile path found in first-party binary $rel"
        }
        foreach ($marker in $environmentMarkers) {
            $escaped = [regex]::Escape($marker)
            if ($narrow -match $escaped -or $wide -match $escaped) { Add-Err "machine name found in first-party binary $rel" }
        }
    }

    Write-Host "[5/7] Running bundled Python dependency import + syntax smoke test"
    $py = Join-Path $top 'extra-tools\python\python.exe'
    if (Test-Path -LiteralPath $py -PathType Leaf) {
        $pyOut = @(& $py -I -B -c 'import sys, tkinter, PIL, pypdf, docx, pptx, openpyxl, lxml, xlsxwriter; print(sys.version.split()[0]); print("imports-ok")' 2>&1 | ForEach-Object { "$_" })
        $pyRc = $LASTEXITCODE
        $pyText = $pyOut -join "`n"
        if ($pyRc -ne 0 -or $pyText -notmatch 'imports-ok') { Add-Err "bundled Python import smoke failed (exit $pyRc): $pyText" }
        elseif ($pyText -notmatch '(?m)^3\.12\.14\s*$') { Add-Err "bundled Python version is not 3.12.14: $pyText" }
        $pyExe = Join-Path $top 'extra-tools\python\python.exe'
        $pywExe = Join-Path $top 'extra-tools\python\pythonw.exe'
        $src1 = Join-Path $top 'extra-tools\extra_tools.py'
        $src2 = Join-Path $top 'extra-tools\extra_tools_server.py'
        $synOut = @(& $py -I -B -c 'import sys, pathlib; [compile(pathlib.Path(p).read_text(encoding="utf-8"), p, "exec") for p in sys.argv[1:]]; print("py-syntax-ok")' $src1 $src2 2>&1 | ForEach-Object { "$_" })
        $synRc = $LASTEXITCODE
        if ($synRc -ne 0 -or ($synOut -join "`n") -notmatch 'py-syntax-ok') { Add-Err "bundled Python syntax smoke failed (exit $synRc): $($synOut -join ' | ')" }
        if ($pyRc -eq 0 -and $synRc -eq 0) { Write-Host "      bundled Python $($pyOut[0]) imports and script syntax OK" }
    }

    Write-Host "[6/7] Verifying source archive (if present)"
    $sourceNote = 'source zip not present (skipped)'
    $srcName = "SKYOFFICE-$version-source"
    $srcZip = Join-Path $zipDir "$srcName.zip"
    if (-not $SkipSourceZip -and (Test-Path -LiteralPath $srcZip -PathType Leaf)) {
        $srcSidecar = "$srcZip.sha256"
        if (-not (Test-Path -LiteralPath $srcSidecar -PathType Leaf)) { Add-Err 'missing source zip sidecar hash' }
        else {
            $ss = ([IO.File]::ReadAllText($srcSidecar)).Trim()
            if ($ss -notmatch '^([0-9a-fA-F]{64})\s+\*?(.+)$') { Add-Err 'malformed source zip sidecar' }
            else {
                $sh = Get-Sha256 $srcZip
                if ($ss.Substring(0, 64).ToLowerInvariant() -ne $sh) { Add-Err 'source zip SHA-256 mismatch against sidecar' }
                if ($Matches[2].Trim() -ne "$srcName.zip") { Add-Err 'source zip sidecar filename mismatch' }
                $sourceNote = "source zip verified ($sh), but it contains only modified-file mirrors + SKYOFFICE additions (not full upstream source)"
            }
        }
        $srcExtract = Join-Path $tempRoot 'source-extract'
        if ($tempRoot) {
            if (-not (Test-Path -LiteralPath $srcExtract)) { New-Item -ItemType Directory -Force -Path $srcExtract | Out-Null }
            [System.IO.Compression.ZipFile]::ExtractToDirectory($srcZip, $srcExtract)
            $srcTop = Join-Path $srcExtract $srcName
            foreach ($rel in @('README.md', 'README.en.md', 'DEVELOPMENT.md', 'DEVELOPMENT.en.md', 'CHANGELOG.md', 'CHANGELOG.en.md', 'THIRD-PARTY-NOTICES.md', 'THIRD-PARTY-NOTICES.en.md', 'SOURCE-OFFER.md', 'SOURCE-OFFER.en.md', 'VALIDATION.md', 'VALIDATION.en.md', 'NOTICE', 'LICENSE', 'SKYOFFICE.bat', 'BUILD-MANIFEST.json',
                               'installer\SKYOFFICE.iss', 'installer\ChineseSimplified.isl',
                               'tools\stage_runtime.ps1', 'tools\sanitize_binaries.py', 'tools\release.ps1', 'tools\verify_release.ps1', 'tools\collect_diag.ps1',
                               'tools\bootstrap_innosetup.ps1', 'tools\verify_installer.ps1',
                               'patches\UPSTREAM.md', 'patches\nested\desktop-apps.patch', 'patches\nested\desktop-sdk.patch', 'patches\nested\sdkjs.patch',
                               'licenses\python\Python-3.12.14-LICENSE.txt',
                               'vendor\vc-runtime\manifest.json', 'vendor\vc-runtime\LICENSE.rtf', 'vendor\vc-runtime\README.md',
                               'runtime-extras\extra-tools\extra_tools.py', 'runtime-extras\extra-tools\extra_tools_server.py',
                               'runtime-extras\extra-tools\provision_token.py',
                               'runtime-extras\extra-tools\launch.cmd', 'runtime-extras\extra-tools\python-path.txt',
                               'runtime-extras\editors\web-apps\apps\api\documents\oo_extras.js', 'runtime-extras\editors\web-apps\apps\api\documents\oo_extra_ui.js',
                               'runtime-extras\sdkjs-plugins\{6C1D9E42-7A3B-4F58-B0E4-3C2D1A9F8B11}\config.json')) {
                if (-not (Test-Path -LiteralPath (Join-Path $srcTop $rel) -PathType Leaf)) { Add-Err "source archive missing: $rel" }
            }
            foreach ($rel in ($vcRuntimeFiles | ForEach-Object { "vendor\vc-runtime\x64\$_" })) {
                if (-not (Test-Path -LiteralPath (Join-Path $srcTop $rel) -PathType Leaf)) { Add-Err "source archive missing: $rel" }
            }
            # Runtime deployment credentials/scripts are generated into the
            # ignored runtime only and must never leak into the source archive.
            $leakedTokenFiles = @(Get-ChildItem -LiteralPath $srcTop -Recurse -File -Force | Where-Object {
                $_.Name -in @('api-token.txt', 'oo_extra_token.js')
            })
            foreach ($lf in $leakedTokenFiles) {
                Add-Err "runtime-only auth token file leaked into source archive: $($lf.FullName.Substring($srcTop.Length + 1))"
            }
            # The source archive ships documentation, scripts and runtime
            # extras, so inspect those project-authored texts too.  Skip
            # third-party license texts and the upstream patch mirror.
            $srcTextFiles = @(Get-ChildItem -LiteralPath $srcTop -Recurse -File -Force | Where-Object {
                $_.Extension -in @('.md', '.txt', '.ps1', '.py', '.js', '.json', '.iss', '.cmd', '.bat') -and
                $_.FullName -notlike "$srcTop\licenses\*" -and $_.FullName -notlike "$srcTop\patches\*" -and $_.FullName -notlike "$srcTop\vendor\*"
            })
            foreach ($sf in $srcTextFiles) {
                $st = [IO.File]::ReadAllText($sf.FullName)
                foreach ($pair in $leakPatterns) {
                    if ($st -match $pair[1]) { Add-Err "$($pair[0]) pattern found in source archive: $($sf.FullName.Substring($srcTop.Length + 1))" }
                }
            }
            $mirrorCount = @(Get-ChildItem -LiteralPath (Join-Path $srcTop 'patches') -Recurse -File -Force | Where-Object { $_.FullName -notlike '*\nested\*' -and $_.Name -ne 'UPSTREAM.md' }).Count
            if ($mirrorCount -lt 62) { Add-Err "source archive patches mirror has only $mirrorCount files" }
            try {
                $bm = ([IO.File]::ReadAllText((Join-Path $srcTop 'BUILD-MANIFEST.json'))) | ConvertFrom-Json
                if ($bm.gitCommit -ne $manifest.gitCommit) { Add-Err 'source archive BUILD-MANIFEST.json commit differs from release manifest' }
            } catch { Add-Err "source archive BUILD-MANIFEST.json unreadable: $($_.Exception.Message)" }
        }
    } elseif (-not $SkipSourceZip) {
        Write-Host "      note: no sibling source archive at $srcZip"
    }

    Write-Host "[7/7] Final checks"
    if (-not $SkipInstaller -and $setupHash -and -not (Test-Path -LiteralPath $setupPath -PathType Leaf)) { Add-Err "installer disappeared during verification: $setupPath" }

    if ($script:errors.Count -gt 0) {
        Write-Host ''
        Write-Host "[FAIL] $($script:errors.Count) verification error(s):"
        $script:errors | Select-Object -First 40 | ForEach-Object { Write-Host "  - $_" }
        if ($script:errors.Count -gt 40) { Write-Host "  ... and $($script:errors.Count - 40) more" }
        throw "release verification failed with $($script:errors.Count) error(s)"
    }

    Write-Host ''
    Write-Host '[OK] Release verification passed'
    Write-Host "     archive : $zip"
    Write-Host "     files   : $($manifest.fileCount) (+ build-manifest.json), $([math]::Round($manifest.totalBytes / 1MB, 1)) MB uncompressed"
    Write-Host "     sha256  : $actualZipHash"
    if ($setupHash) { Write-Host "     setup   : $setupBase.exe sha256 $setupHash (sidecar + SHA256SUMS.txt verified)" }
    Write-Host "     commit  : $($manifest.gitCommit) tag=$($manifest.gitTag) dirty=$($manifest.gitDirty) builtAtUtc=$($manifest.builtAtUtc)"
    Write-Host "     source  : $sourceNote"
} finally {
    # Only the temporary root is removed; an explicit -ExtractTo directory is kept.
    if (Test-Path -LiteralPath $tempRoot) {
        Remove-Item -LiteralPath $tempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
