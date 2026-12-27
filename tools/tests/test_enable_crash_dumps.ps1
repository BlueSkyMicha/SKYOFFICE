$ErrorActionPreference = 'Stop'
$script = (Resolve-Path (Join-Path $PSScriptRoot '..\enable_crash_dumps.ps1')).Path
$testPrefix = 'SKYOFFICE-DumpTool-Tests-' + [guid]::NewGuid().ToString('N')
$root = 'HKCU:\Software\' + $testPrefix
$dumpRoot = Join-Path ([IO.Path]::GetTempPath()) ($testPrefix + '-dumps')
$passed = 0

function Check {
    param([bool]$Condition, [string]$Message)
    if (-not $Condition) { throw "ASSERT FAILED: $Message" }
    $script:passed++
    Write-Host "PASS: $Message"
}

function Expect-Throw {
    param([scriptblock]$Block, [string]$Pattern, [string]$Message)
    try {
        & $Block
    } catch {
        if ($_.Exception.Message -notmatch $Pattern) {
            throw "ASSERT FAILED: $Message (wrong error: $($_.Exception.Message))"
        }
        $script:passed++
        Write-Host "PASS: $Message"
        return
    }
    throw "ASSERT FAILED: $Message (nothing was thrown)"
}

function Open-TestKeyWritable {
    param([string]$Path)
    $sub = $Path -replace '^HKCU:\\', ''
    return [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey($sub)
}

# Load functions only; -Action Status is read-only.
. $script -Action Status 6>$null

try {
    if (Test-Path -LiteralPath $root) { throw "Test root unexpectedly exists: $root" }
    if (Test-Path -LiteralPath $dumpRoot) { Remove-Item -LiteralPath $dumpRoot -Recurse -Force }

    # --- 1. Fresh install, idempotent re-enable, clean removal ---------------
    Enable-DumpsCore -BasePath $root -DumpFolder $dumpRoot -DumpType 1 -MaxDumps 3 | Out-Host
    Check (Test-Path -LiteralPath "$root\DesktopEditors.exe") 'fresh enable creates DesktopEditors image key'
    Check (Test-Path -LiteralPath "$root\editors.exe") 'fresh enable creates editors image key'
    $k = Get-Item "$root\DesktopEditors.exe"
    try {
        Check ((@($k.GetValueNames()) -contains 'SKYOFFICE_Managed') -and ([int]$k.GetValue('SKYOFFICE_Managed') -eq 1)) 'marker is DWORD 1'
        Check ($k.GetValueKind('DumpFolder') -eq 'ExpandString') 'DumpFolder is ExpandString'
        Check ([string]$k.GetValue('DumpFolder',$null,'DoNotExpandEnvironmentNames') -eq (Resolve-Path $dumpRoot).Path) 'DumpFolder points at resolved test dir'
        Check (($k.GetValueKind('DumpType') -eq 'DWord') -and ([int]$k.GetValue('DumpType') -eq 1)) 'DumpType is DWord 1'
        Check (($k.GetValueKind('DumpCount') -eq 'DWord') -and ([int]$k.GetValue('DumpCount') -eq 3)) 'DumpCount is DWord 3'
        $b1 = [string]$k.GetValue('SKYOFFICE_OriginalBackup') | ConvertFrom-Json
        Check (($b1.Version -eq 1) -and (-not $b1.KeyExisted)) 'fresh backup records KeyExisted=false'
        Check ((@($b1.Values | Where-Object { -not $_.Exists }).Count -eq 3)) 'fresh backup records three absent values'
    } finally { $k.Close() }

    $beforeReenable = (Get-Item "$root\DesktopEditors.exe").GetValue('SKYOFFICE_OriginalBackup')
    Start-Sleep -Milliseconds 30
    Enable-DumpsCore -BasePath $root -DumpFolder $dumpRoot -DumpType 2 -MaxDumps 7 | Out-Host
    $k = Get-Item "$root\DesktopEditors.exe"
    try {
        $afterReenable = [string]$k.GetValue('SKYOFFICE_OriginalBackup')
        Check ($afterReenable -eq $beforeReenable) 'second Enable does not overwrite original backup'
        Check (([int]$k.GetValue('DumpType') -eq 2) -and ([int]$k.GetValue('DumpCount') -eq 7)) 'second Enable updates DumpType/DumpCount'
    } finally { $k.Close() }

    Disable-DumpsCore -BasePath $root | Out-Host
    Check (-not (Test-Path -LiteralPath "$root\DesktopEditors.exe")) 'disable removes script-created DesktopEditors key'
    Check (-not (Test-Path -LiteralPath "$root\editors.exe")) 'disable removes script-created editors key'

    # --- 2. Pre-existing values: exact values and registry types restored ----
    $root2 = $root + '-existing'
    $null = New-Item -Path "$root2\DesktopEditors.exe" -Force
    $k = Open-TestKeyWritable "$root2\DesktopEditors.exe"
    try {
        $k.SetValue('DumpFolder','%LOCALAPPDATA%\OldDumps',[Microsoft.Win32.RegistryValueKind]::ExpandString)
        $k.SetValue('DumpCount',7,[Microsoft.Win32.RegistryValueKind]::DWord)
        $k.SetValue('Unrelated',42,[Microsoft.Win32.RegistryValueKind]::DWord)
        $k.SetValue('PlainText','keep-me',[Microsoft.Win32.RegistryValueKind]::String)
    } finally { $k.Close() }
    $null = New-Item -Path "$root2\editors.exe\Nested" -Force
    $k = Open-TestKeyWritable "$root2\editors.exe"
    try { $k.SetValue('OtherImageSetting','hello',[Microsoft.Win32.RegistryValueKind]::String) } finally { $k.Close() }

    Enable-DumpsCore -BasePath $root2 -DumpFolder $dumpRoot -DumpType 1 -MaxDumps 5 | Out-Host
    $k = Get-Item "$root2\DesktopEditors.exe"
    try {
        $b = [string]$k.GetValue('SKYOFFICE_OriginalBackup') | ConvertFrom-Json
        Check ([bool]$b.KeyExisted) 'backup records existing key'
        $df = @($b.Values | Where-Object Name -eq 'DumpFolder')[0]
        $dc = @($b.Values | Where-Object Name -eq 'DumpCount')[0]
        $dt = @($b.Values | Where-Object Name -eq 'DumpType')[0]
        Check ($df.Exists -and $df.Kind -eq 'ExpandString' -and $df.Value -eq '%LOCALAPPDATA%\OldDumps') 'backup keeps raw unexpanded value and type'
        Check ($dc.Exists -and $dc.Kind -eq 'DWord' -and $dc.Value -eq 7) 'backup keeps existing DWord'
        Check (-not $dt.Exists) 'backup records absent DumpType'
        Check ([string]$k.GetValue('Unrelated') -eq '42') 'unrelated values left untouched'
    } finally { $k.Close() }
    $k = Get-Item "$root2\editors.exe"
    try {
        $b2 = [string]$k.GetValue('SKYOFFICE_OriginalBackup') | ConvertFrom-Json
        Check ([bool]$b2.KeyExisted) 'existing key with only unrelated values marked KeyExisted=true'
        Check ([string]$k.GetValue('OtherImageSetting') -eq 'hello') 'other image settings untouched'
    } finally { $k.Close() }

    Disable-DumpsCore -BasePath $root2 | Out-Host
    $k = Get-Item "$root2\DesktopEditors.exe"
    try {
        Check ($k.GetValueKind('DumpFolder') -eq 'ExpandString') 'restored DumpFolder keeps ExpandString type'
        Check ([string]$k.GetValue('DumpFolder',$null,'DoNotExpandEnvironmentNames') -eq '%LOCALAPPDATA%\OldDumps') 'restored DumpFolder raw value is unchanged'
        Check (($k.GetValueKind('DumpCount') -eq 'DWord') -and ([int]$k.GetValue('DumpCount') -eq 7)) 'restored DumpCount keeps DWord 7'
        Check (@($k.GetValueNames()) -notcontains 'DumpType') 'originally absent DumpType deleted after disable'
        Check (@($k.GetValueNames()) -notcontains 'SKYOFFICE_Managed' -and @($k.GetValueNames()) -notcontains 'SKYOFFICE_OriginalBackup') 'tool metadata removed after disable'
        Check ([string]$k.GetValue('PlainText') -eq 'keep-me') 'unrelated String restored untouched'
    } finally { $k.Close() }
    $k = Get-Item "$root2\editors.exe"
    try {
        Check (@($k.GetValueNames()) -contains 'OtherImageSetting') 'existing key with only unrelated values retained'
        Check (@($k.GetValueNames()) -notcontains 'DumpType') 'managed values removed from preexisting key'
        Check (Test-Path -LiteralPath "$root2\editors.exe\Nested") 'preexisting subkey retained'
    } finally { $k.Close() }
    Remove-Item -LiteralPath $root2 -Recurse -Force

    # --- 3. Corrupt / conflicting metadata must not be modified -------------
    $root3 = $root + '-corrupt'
    $null = New-Item -Path "$root3\DesktopEditors.exe" -Force
    $k = Open-TestKeyWritable "$root3\DesktopEditors.exe"
    try {
        $k.SetValue('DumpFolder','C:\Originals',[Microsoft.Win32.RegistryValueKind]::String)
        $k.SetValue('SKYOFFICE_Managed',1,[Microsoft.Win32.RegistryValueKind]::DWord)
        $k.SetValue('SKYOFFICE_OriginalBackup','not valid json',[Microsoft.Win32.RegistryValueKind]::String)
    } finally { $k.Close() }
    Expect-Throw { Disable-DumpsCore -BasePath $root3 6>$null } 'refusing to modify' 'disable refuses corrupt backup'
    $k = Get-Item "$root3\DesktopEditors.exe"
    try {
        Check ([string]$k.GetValue('DumpFolder') -eq 'C:\Originals' -and [string]$k.GetValue('SKYOFFICE_OriginalBackup') -eq 'not valid json') 'corrupt backup: original values and metadata untouched'
    } finally { $k.Close() }
    Expect-Throw { Enable-DumpsCore -BasePath $root3 -DumpFolder $dumpRoot 6>$null } 'refusing to modify' 'enable refuses corrupt existing backup'
    $k = Get-Item "$root3\DesktopEditors.exe"
    try {
        Check ([string]$k.GetValue('DumpFolder') -eq 'C:\Originals') 'corrupt backup: enable leaves WER value untouched'
    } finally { $k.Close() }
    Remove-Item -LiteralPath $root3 -Recurse -Force

    $root4 = $root + '-collision'
    $null = New-Item -Path "$root4\DesktopEditors.exe" -Force
    $k = Open-TestKeyWritable "$root4\DesktopEditors.exe"
    try {
        $k.SetValue('DumpFolder','C:\Orig2',[Microsoft.Win32.RegistryValueKind]::String)
        $k.SetValue('SKYOFFICE_Managed','not-mine',[Microsoft.Win32.RegistryValueKind]::String)
    } finally { $k.Close() }
    Expect-Throw { Enable-DumpsCore -BasePath $root4 -DumpFolder $dumpRoot 6>$null } 'unexpected value' 'enable refuses foreign marker collision'
    $k = Get-Item "$root4\DesktopEditors.exe"
    try {
        Check ([string]$k.GetValue('DumpFolder') -eq 'C:\Orig2' -and [string]$k.GetValue('SKYOFFICE_Managed') -eq 'not-mine') 'foreign marker collision untouched'
        Check (@($k.GetValueNames()) -notcontains 'SKYOFFICE_OriginalBackup') 'foreign marker collision not adopted'
    } finally { $k.Close() }
    Disable-DumpsCore -BasePath $root4 | Out-Host
    $k = Get-Item "$root4\DesktopEditors.exe"
    try {
        Check ([string]$k.GetValue('DumpFolder') -eq 'C:\Orig2') 'disable skips foreign marker collision'
        Check (@($k.GetValueNames()) -contains 'SKYOFFICE_Managed') 'disable leaves foreign marker collision untouched'
    } finally { $k.Close() }
    Remove-Item -LiteralPath $root4 -Recurse -Force

    $root5 = $root + '-missing-entry'
    $null = New-Item -Path "$root5\editors.exe" -Force
    $k = Open-TestKeyWritable "$root5\editors.exe"
    try {
        $bad = [pscustomobject]@{ Version=1; KeyExisted=$true; CapturedAtUtc='x'; Values=@([pscustomobject]@{Name='DumpFolder';Exists=$false;Kind=$null;Value=$null}) } | ConvertTo-Json -Depth 6 -Compress
        $k.SetValue('SKYOFFICE_Managed',1,[Microsoft.Win32.RegistryValueKind]::DWord)
        $k.SetValue('SKYOFFICE_OriginalBackup',$bad,[Microsoft.Win32.RegistryValueKind]::String)
    } finally { $k.Close() }
    Expect-Throw { Disable-DumpsCore -BasePath $root5 6>$null } 'missing' 'disable refuses backup missing managed names'
    $k = Get-Item "$root5\editors.exe"
    try {
        Check ((@($k.GetValueNames()) -contains 'SKYOFFICE_Managed') -and (@($k.GetValueNames()) -contains 'SKYOFFICE_OriginalBackup')) 'incomplete backup metadata left untouched on refusal'
    } finally { $k.Close() }
    Remove-Item -LiteralPath $root5 -Recurse -Force

    # --- 4. First-key state untouched when second key fails preflight --------
    $root6 = $root + '-preflight'
    $null = New-Item -Path "$root6\editors.exe" -Force
    $k = Open-TestKeyWritable "$root6\editors.exe"
    try {
        $k.SetValue('DumpFolder','C:\EditorsOriginal',[Microsoft.Win32.RegistryValueKind]::String)
        $k.SetValue('SKYOFFICE_Managed',1,[Microsoft.Win32.RegistryValueKind]::DWord)
        $k.SetValue('SKYOFFICE_OriginalBackup','{broken',[Microsoft.Win32.RegistryValueKind]::String)
    } finally { $k.Close() }
    Expect-Throw { Enable-DumpsCore -BasePath $root6 -DumpFolder $dumpRoot 6>$null } 'refusing to modify' 'enable aborts when second image backup is corrupt'
    Check (-not (Test-Path -LiteralPath "$root6\DesktopEditors.exe")) 'failed preflight does not create first image key'
    $k = Get-Item "$root6\editors.exe"
    try { Check ([string]$k.GetValue('DumpFolder') -eq 'C:\EditorsOriginal') 'failed preflight leaves second image value untouched' } finally { $k.Close() }
    Remove-Item -LiteralPath $root6 -Recurse -Force

    # --- 5. Preexisting empty key is retained; absent sibling stays absent ---
    $root7 = $root + '-empty-existing'
    $null = New-Item -Path "$root7\DesktopEditors.exe" -Force
    Enable-DumpsCore -BasePath $root7 -DumpFolder $dumpRoot -DumpType 1 -MaxDumps 2 | Out-Host
    Check (Test-Path -LiteralPath "$root7\editors.exe") 'enable creates previously absent sibling key'
    Disable-DumpsCore -BasePath $root7 | Out-Host
    Check (Test-Path -LiteralPath "$root7\DesktopEditors.exe") 'disable retains preexisting empty key'
    Check ((@((Get-Item "$root7\DesktopEditors.exe").GetValueNames())).Count -eq 0) 'retained preexisting key is empty again'
    Check (-not (Test-Path -LiteralPath "$root7\editors.exe")) 'disable removes absent-before sibling key'
    Remove-Item -LiteralPath $root7 -Recurse -Force

    # --- 6. Invalid backup type is rejected before any value is restored ----
    $root8 = $root + '-bad-kind'
    $null = New-Item -Path "$root8\DesktopEditors.exe" -Force
    $k = Open-TestKeyWritable "$root8\DesktopEditors.exe"
    try {
        $badKind = [pscustomobject]@{ Version=1; KeyExisted=$true; CapturedAtUtc='x'; Values=@(
            [pscustomobject]@{Name='DumpFolder';Exists=$true;Kind='Bogus';Value='x'},
            [pscustomobject]@{Name='DumpType';Exists=$false;Kind=$null;Value=$null},
            [pscustomobject]@{Name='DumpCount';Exists=$false;Kind=$null;Value=$null}
        ) } | ConvertTo-Json -Depth 6 -Compress
        $k.SetValue('DumpFolder','C:\StillHere',[Microsoft.Win32.RegistryValueKind]::String)
        $k.SetValue('SKYOFFICE_Managed',1,[Microsoft.Win32.RegistryValueKind]::DWord)
        $k.SetValue('SKYOFFICE_OriginalBackup',$badKind,[Microsoft.Win32.RegistryValueKind]::String)
    } finally { $k.Close() }
    Expect-Throw { Disable-DumpsCore -BasePath $root8 6>$null } 'unsupported registry type' 'disable rejects unknown backup type'
    $k = Get-Item "$root8\DesktopEditors.exe"
    try {
        Check ([string]$k.GetValue('DumpFolder') -eq 'C:\StillHere') 'invalid backup type: WER value untouched'
        Check (@($k.GetValueNames()) -contains 'SKYOFFICE_Managed') 'invalid backup type: metadata untouched'
    } finally { $k.Close() }
    Remove-Item -LiteralPath $root8 -Recurse -Force

    Write-Host ''
    Write-Host "ALL TESTS PASSED: $passed assertions"
} finally {
    # Only remove registry roots created by this test (prefix plus GUID pattern).
    Get-ChildItem HKCU:\Software -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -like ($testPrefix + '*') } | ForEach-Object {
        Remove-Item -LiteralPath $_.PSPath -Recurse -Force
    }
    if (Test-Path -LiteralPath $dumpRoot) { Remove-Item -LiteralPath $dumpRoot -Recurse -Force }
}
