<#
.SYNOPSIS
  Enable, inspect, or remove Windows Error Reporting (WER) LocalDumps
  configuration for the SKYOFFICE Desktop Editors processes.

.DESCRIPTION
  This is a diagnostic aid, not a fix for a crash. When DesktopEditors.exe or
  editors.exe hits an unhandled native exception (for example 0xc0000005 or an
  unhandled C++ exception), WER can write a user-mode dump for a debugger.
  Exit paths that bypass WER, or crashes handled by another crash reporter,
  may not produce a dump. Verify by reproducing the crash once after enabling.

  WER reads LocalDumps only from:
    HKLM\SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps
  Enabling or disabling therefore requires an elevated (Administrator)
  PowerShell. Status is read-only and works without elevation. The unsupported
  HKCU LocalDumps path is never written.

  Settings are scoped to the image names DesktopEditors.exe and editors.exe,
  so they apply to processes with those names regardless of install path.
  Only DumpFolder, DumpType, and DumpCount are managed by this script.

  Dumps stay on the local machine; this script never uploads them. They can
  contain document contents, file paths, credentials, tokens, and other
  secrets from process memory. Mini dumps are the default; full dumps must be
  requested explicitly and can be very large.

.PARAMETER Action
  Enable  (default): configure LocalDumps for the two SKYOFFICE images. The
                     first run saves the prior state in the registry; running
                     Enable again updates settings without losing that backup.
  Disable          : restore the exact values and registry value types saved by
                     Enable, or delete a key this script created. Keys that were
                     not created/managed by this script are never modified.
  Status           : read-only display of current configuration and whether
                     each key is managed by this script.

.PARAMETER DumpFolder
  Folder for dump files. Default:
    %LOCALAPPDATA%\SKYOFFICE\crash-dumps
  which is outside the repository. If you choose an in-repository path, add it
  to .gitignore before reproducing a crash.

.PARAMETER DumpType
  Official WER LocalDumps types:
    1 = Mini dump (default; normally enough for native call stacks)
    2 = Full dump (opt-in; large and may contain much more sensitive memory)
  Type 0 (Custom dump) is not exposed because it requires CustomDumpFlags.

.PARAMETER MaxDumps
  Maximum number of dumps WER keeps per image (1-100, default 5). When the
  limit is exceeded WER replaces the oldest dump.

.EXAMPLE
  # In an elevated PowerShell
  pwsh -File tools\enable_crash_dumps.ps1
  pwsh -File tools\enable_crash_dumps.ps1 -Action Status
  pwsh -File tools\enable_crash_dumps.ps1 -DumpType 2 -MaxDumps 2
  pwsh -File tools\enable_crash_dumps.ps1 -Action Disable

.NOTES
  Microsoft: Collecting User-Mode Dumps
  https://learn.microsoft.com/en-us/windows/win32/wer/collecting-user-mode-dumps

  Fully restart SKYOFFICE after enabling. Reproduce the exit crash, then open
  the .dmp with WinDbg or Visual Studio. Share only the stack after checking
  for private data; do not upload raw dumps or commit them to git.
#>
[CmdletBinding()]
param(
    [ValidateSet('Enable', 'Disable', 'Status')]
    [string]$Action = 'Enable',

    [string]$DumpFolder,

    # Official WER values: 1 = Mini, 2 = Full. 0 is Custom and needs flags.
    [ValidateSet(1, 2)]
    [int]$DumpType = 1,

    [ValidateRange(1, 100)]
    [int]$MaxDumps = 5
)

$ErrorActionPreference = 'Stop'

$images = @('DesktopEditors.exe', 'editors.exe')
$managedNames = @('DumpFolder', 'DumpType', 'DumpCount')

# WER honors only HKLM for LocalDumps. Do not add an HKCU fallback: writes there
# appear to succeed but do not configure WER.
$base = 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting\LocalDumps'
$werRoot = 'HKLM:\SOFTWARE\Microsoft\Windows\Windows Error Reporting'
$markerName = 'SKYOFFICE_Managed'
$backupName = 'SKYOFFICE_OriginalBackup'
$backupVersion = 1
$backupKinds = @('String', 'ExpandString', 'DWord', 'QWord', 'MultiString', 'Binary')
$doNotExpand = [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames

function Assert-Admin {
    $id = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($id)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'WER LocalDumps lives under HKLM and requires an elevated PowerShell. Re-run this script with Run as Administrator.'
    }
}

function Get-DefaultDumpFolder {
    $local = $env:LOCALAPPDATA
    if (-not $local) { $local = [Environment]::GetFolderPath('LocalApplicationData') }
    if (-not $local) { throw 'Cannot determine LOCALAPPDATA; pass -DumpFolder explicitly.' }
    return (Join-Path $local 'SKYOFFICE\crash-dumps')
}

# The PowerShell registry provider's Get-Item returns a read-only handle in
# current PowerShell versions, so all writes use explicit writable .NET keys.
function Split-RegistryPath {
    param([Parameter(Mandatory = $true)][string]$Path)
    $m = [regex]::Match($Path, '^(HKLM|HKCU):\\(.+)$', [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $m.Success) { throw "Unsupported registry path '$Path'; expected HKLM:\ or HKCU:\." }
    $hive = if ($m.Groups[1].Value -ieq 'HKLM') { [Microsoft.Win32.Registry]::LocalMachine } else { [Microsoft.Win32.Registry]::CurrentUser }
    return [pscustomobject]@{ Hive = $hive; SubKey = $m.Groups[2].Value.TrimEnd('\') }
}

function Get-OrCreateRegistryKey {
    param([Parameter(Mandatory = $true)][string]$Path)
    $parts = Split-RegistryPath -Path $Path
    $key = $parts.Hive.CreateSubKey($parts.SubKey)
    if ($null -eq $key) { throw "Cannot open or create registry key '$Path' for writing." }
    return $key
}

function Open-WritableRegistryKey {
    param([Parameter(Mandatory = $true)][string]$Path)
    $parts = Split-RegistryPath -Path $Path
    $key = $parts.Hive.OpenSubKey($parts.SubKey, $true)
    if ($null -eq $key) { throw "Cannot open registry key '$Path' for writing. Elevation or permissions may be missing." }
    return $key
}

# Read one value faithfully, including its registry type and raw ExpandString.
function New-BackupEntry {
    param(
        [Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Key,
        [Parameter(Mandatory = $true)][string]$Name
    )
    if (@($Key.GetValueNames()) -notcontains $Name) {
        return [pscustomobject]@{ Name = $Name; Exists = $false; Kind = $null; Value = $null }
    }

    $kind = $Key.GetValueKind($Name)
    $raw = $Key.GetValue($Name, $null, $doNotExpand)
    $stored = $null
    switch ($kind) {
        'String'       { $stored = [string]$raw }
        'ExpandString' { $stored = [string]$raw }
        'DWord'        { $stored = [int]$raw }
        'QWord'        { $stored = [long]$raw }
        'MultiString'  { $stored = @([string[]]$raw) }
        'Binary'       { $stored = [Convert]::ToBase64String([byte[]]$raw) }
        default          { throw "Cannot safely back up registry value '$Name' of unsupported type '$kind'." }
    }
    return [pscustomobject]@{ Name = $Name; Exists = $true; Kind = $kind.ToString(); Value = $stored }
}

# Restore a value using the type recorded in the backup.
function Restore-BackupEntry {
    param(
        [Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Key,
        [Parameter(Mandatory = $true)]$Entry
    )
    if (-not [bool]$Entry.Exists) {
        $Key.DeleteValue([string]$Entry.Name, $false)
        return
    }

    $name = [string]$Entry.Name
    switch ([string]$Entry.Kind) {
        'String'       { $Key.SetValue($name, [string]$Entry.Value, [Microsoft.Win32.RegistryValueKind]::String) }
        'ExpandString' { $Key.SetValue($name, [string]$Entry.Value, [Microsoft.Win32.RegistryValueKind]::ExpandString) }
        'DWord'        { $Key.SetValue($name, [int]$Entry.Value, [Microsoft.Win32.RegistryValueKind]::DWord) }
        'QWord'        { $Key.SetValue($name, [long]$Entry.Value, [Microsoft.Win32.RegistryValueKind]::QWord) }
        'MultiString'  { $Key.SetValue($name, [string[]]@($Entry.Value), [Microsoft.Win32.RegistryValueKind]::MultiString) }
        'Binary'       { $Key.SetValue($name, [Convert]::FromBase64String([string]$Entry.Value), [Microsoft.Win32.RegistryValueKind]::Binary) }
        default          { throw "Backup for '$name' has unsupported or missing registry type '$($Entry.Kind)'." }
    }
}

function Read-ManagedBackup {
    param([Parameter(Mandatory = $true)][Microsoft.Win32.RegistryKey]$Key)
    if (@($Key.GetValueNames()) -notcontains $backupName) {
        throw "Key has '$markerName' but is missing '$backupName'; refusing to guess how to restore it."
    }
    try {
        $backup = [string]$Key.GetValue($backupName, $null, $doNotExpand) | ConvertFrom-Json
    } catch {
        throw "Cannot parse '$backupName'; refusing to modify the key."
    }
    if ($null -eq $backup -or [int]$backup.Version -ne $backupVersion -or -not ($backup.KeyExisted -is [bool]) -or
        $null -eq $backup.PSObject.Properties['KeyExisted'] -or $null -eq $backup.PSObject.Properties['Values']) {
        throw "Backup '$backupName' is invalid; refusing to modify the key."
    }
    $seen = @()
    foreach ($entry in @($backup.Values)) {
        if ($null -eq $entry -or $null -eq $entry.PSObject.Properties['Name'] -or
            $null -eq $entry.PSObject.Properties['Exists'] -or -not ($entry.Exists -is [bool])) {
            throw "Backup '$backupName' has an invalid entry; refusing to modify the key."
        }
        if ($managedNames -notcontains [string]$entry.Name) {
            throw "Backup '$backupName' names an unexpected value; refusing to modify the key."
        }
        if ($entry.Exists -and (-not $entry.PSObject.Properties['Kind'] -or $backupKinds -notcontains [string]$entry.Kind)) {
            throw "Backup '$backupName' has an unsupported registry type; refusing to modify the key."
        }
        if ($seen -contains [string]$entry.Name) {
            throw "Backup '$backupName' repeats a value name; refusing to modify the key."
        }
        $seen += [string]$entry.Name
    }
    foreach ($required in $managedNames) {
        if ($seen -notcontains $required) {
            throw "Backup '$backupName' is missing '$required'; refusing to modify the key."
        }
    }
    return $backup
}

function Show-WerReportingNote {
    # LocalDumps is independent of WER reporting: a Disabled=1 policy does NOT
    # prevent these dumps. Surface it only as a note, never as a blocker.
    if (Test-Path -LiteralPath $werRoot) {
        $pv = Get-ItemProperty -LiteralPath $werRoot -ErrorAction SilentlyContinue
        if ($null -ne $pv -and $null -ne $pv.PSObject.Properties['Disabled'] -and [int]$pv.Disabled -eq 1) {
            Write-Host 'Note: WER reporting is disabled by policy; LocalDumps is independent and still applies.'
        }
    }
}

function Show-Status {
    Write-Host "WER LocalDumps registry (HKLM only): $base"
    Write-Host "LocalDumps root present: $(Test-Path -LiteralPath $base)"
    foreach ($img in $images) {
        $keyPath = Join-Path $base $img
        if (-not (Test-Path -LiteralPath $keyPath)) {
            Write-Host "  [$img] not configured"
            continue
        }
        $key = Get-Item -LiteralPath $keyPath
        try {
            $names = @($key.GetValueNames())
            $marker = $key.GetValue($markerName, $null, $doNotExpand)
            $managed = ($null -ne $marker -and [int]$marker -eq 1)
            $ownership = if ($managed) { 'managed by this script' } elseif ($null -ne $marker) { 'unexpected marker value; treated as foreign' } else { 'pre-existing / foreign; not managed by this script' }
            Write-Host "  [$img] configured ($ownership):"
            foreach ($name in $managedNames) {
                if ($names -contains $name) {
                    $raw = $key.GetValue($name, $null, $doNotExpand)
                    Write-Host "        $name = $raw  ($($key.GetValueKind($name)))"
                } else {
                    Write-Host "        $name = <absent>"
                }
            }
            if ($managed) {
                try {
                    $null = Read-ManagedBackup -Key $key
                    Write-Host '        Backup for Disable: present and readable'
                } catch {
                    Write-Warning $_.Exception.Message
                }
            }
        } finally {
            $key.Close()
        }
    }
    Write-Host "Default dump folder (when -DumpFolder is not supplied): $(Get-DefaultDumpFolder)"
    Show-WerReportingNote
}

# The Core functions accept a registry base path so the backup/restore logic can
# be exercised against a temporary key without touching real WER settings.
function Enable-DumpsCore {
    param(
        [Parameter(Mandatory = $true)][string]$BasePath,
        [Parameter(Mandatory = $true)][string]$DumpFolder,
        [ValidateSet(1, 2)][int]$DumpType = 1,
        [ValidateRange(1, 100)][int]$MaxDumps = 5
    )
    if (-not (Test-Path -LiteralPath $DumpFolder)) {
        $null = New-Item -ItemType Directory -Force -Path $DumpFolder
    }
    $resolvedDump = (Resolve-Path -LiteralPath $DumpFolder).Path
    if (-not (Test-Path -LiteralPath $BasePath)) {
        $null = New-Item -ItemType Directory -Force -Path $BasePath
    }

    # Preflight both image keys before touching either one: a conflicting
    # marker or unreadable backup on the second image must not leave the first
    # image half-configured.
    foreach ($img in $images) {
        $keyPath = Join-Path $BasePath $img
        if (-not (Test-Path -LiteralPath $keyPath)) { continue }
        $existing = Get-Item -LiteralPath $keyPath
        try {
            $marker = $existing.GetValue($markerName, $null, $doNotExpand)
            if ($null -ne $marker) {
                if (-not ($marker -is [int]) -or [int]$marker -ne 1) {
                    throw "Key '$keyPath' contains '$markerName' with an unexpected value; refusing to modify what may be a foreign configuration."
                }
                $null = Read-ManagedBackup -Key $existing
            }
        } finally {
            $existing.Close()
        }
    }

    foreach ($img in $images) {
        $keyPath = Join-Path $BasePath $img
        $keyExisted = Test-Path -LiteralPath $keyPath
        $key = Get-OrCreateRegistryKey -Path $keyPath
        try {
            $names = @($key.GetValueNames())
            $marker = $key.GetValue($markerName, $null, $doNotExpand)
            $alreadyManaged = $false
            if ($null -ne $marker) {
                if (-not ($marker -is [int]) -or [int]$marker -ne 1) {
                    throw "Key '$keyPath' contains '$markerName' with an unexpected value; refusing to modify what may be a foreign configuration."
                }
                # Validate our backup before updating; never overwrite original backup.
                $null = Read-ManagedBackup -Key $key
                $alreadyManaged = $true
            }

            if (-not $alreadyManaged) {
                $entries = @()
                foreach ($name in $managedNames) { $entries += New-BackupEntry -Key $key -Name $name }
                $backup = [pscustomobject]@{
                    Version      = $backupVersion
                    KeyExisted   = [bool]$keyExisted
                    CapturedAtUtc = (Get-Date).ToUniversalTime().ToString('o')
                    Values       = @($entries)
                }
                $json = $backup | ConvertTo-Json -Depth 8 -Compress
                # Save backup + marker BEFORE changing any WER value. If this run
                # is interrupted, Disable can still restore the original state.
                $key.SetValue($backupName, $json, [Microsoft.Win32.RegistryValueKind]::String)
                $key.SetValue($markerName, 1, [Microsoft.Win32.RegistryValueKind]::DWord)
            }

            $key.SetValue('DumpFolder', $resolvedDump, [Microsoft.Win32.RegistryValueKind]::ExpandString)
            $key.SetValue('DumpType', $DumpType, [Microsoft.Win32.RegistryValueKind]::DWord)
            $key.SetValue('DumpCount', $MaxDumps, [Microsoft.Win32.RegistryValueKind]::DWord)
        } finally {
            $key.Close()
        }

        $typeLabel = if ($DumpType -eq 1) { 'Mini' } else { 'Full' }
        Write-Host "[OK] enabled LocalDumps for $img -> $keyPath (type=$DumpType/$typeLabel, count=$MaxDumps, folder=$resolvedDump)"
    }
    Write-Host ''
    Write-Host 'Next steps:'
    Write-Host '  1) Fully exit and restart SKYOFFICE.'
    Write-Host '  2) Reproduce the exit crash.'
    Write-Host "  3) Look for *.dmp in: $resolvedDump"
    Write-Host '  4) Inspect the stack locally; dumps may contain secrets, so review before sharing.'
    Write-Host '  5) Restore prior registry state: pwsh -File tools\enable_crash_dumps.ps1 -Action Disable'
    Show-WerReportingNote
}

function Disable-DumpsCore {
    param([Parameter(Mandatory = $true)][string]$BasePath)
    foreach ($img in $images) {
        $keyPath = Join-Path $BasePath $img
        if (-not (Test-Path -LiteralPath $keyPath)) {
            Write-Host "[--] no config to restore for $img"
            continue
        }
        $key = Open-WritableRegistryKey -Path $keyPath
        $keyExistedBefore = $true
        $keyName = $keyPath
        $closed = $false
        try {
            $names = @($key.GetValueNames())
            $marker = $key.GetValue($markerName, $null, $doNotExpand)
            if ($null -eq $marker) {
                Write-Host "[skip] $img exists but is not managed by this script; leaving it untouched ($keyPath)"
                continue
            }
            if (($marker -isnot [int]) -or [int]$marker -ne 1) {
                Write-Host "[skip] $img has an unexpected '$markerName' value; leaving it untouched ($keyPath)"
                continue
            }
            $backup = Read-ManagedBackup -Key $key
            $keyExistedBefore = [bool]$backup.KeyExisted

            # Restore typed values first, then remove our metadata.
            foreach ($entry in @($backup.Values)) { Restore-BackupEntry -Key $key -Entry $entry }
            $key.DeleteValue($markerName, $false)
            $key.DeleteValue($backupName, $false)
            $remaining = @($key.GetValueNames())
            $subKeys = @($key.GetSubKeyNames())
        } finally {
            if (-not $closed) { $key.Close() }
        }

        if ((-not $keyExistedBefore) -and $remaining.Count -eq 0 -and $subKeys.Count -eq 0) {
            # Only remove the key if Enable created it and nothing else lives there.
            Remove-Item -LiteralPath $keyName -Force
            Write-Host "[OK] removed script-created key for $img ($keyName)"
        } else {
            Write-Host "[OK] restored prior values for $img ($keyName)"
        }
    }
    Write-Host 'Note: existing .dmp files are NOT deleted; remove them yourself after reviewing.'
}

function Enable-Dumps {
    Assert-Admin
    if (-not $DumpFolder) { $DumpFolder = Get-DefaultDumpFolder }
    if (-not (Test-Path -LiteralPath $DumpFolder)) {
        $null = New-Item -ItemType Directory -Force -Path $DumpFolder
    }
    $resolvedDump = (Resolve-Path -LiteralPath $DumpFolder).Path
    $repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path.TrimEnd('\')
    if ($resolvedDump.TrimEnd('\') -ieq $repo -or $resolvedDump.StartsWith($repo + '\', [System.StringComparison]::OrdinalIgnoreCase)) {
        Write-Warning "DumpFolder '$resolvedDump' is inside the repository. Add it to .gitignore before reproducing a crash; full dumps can be large and sensitive."
    }
    Enable-DumpsCore -BasePath $base -DumpFolder $resolvedDump -DumpType $DumpType -MaxDumps $MaxDumps
}

function Disable-Dumps {
    Assert-Admin
    Disable-DumpsCore -BasePath $base
}

switch ($Action) {
    'Enable'  { Enable-Dumps }
    'Disable' { Disable-Dumps }
    'Status'  { Show-Status }
}
