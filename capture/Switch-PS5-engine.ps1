[CmdletBinding()]
param(
    [ValidateSet('Install','Revert')][string]$Mode = 'Install',
    [string]$Root = (Join-Path ([Environment]::GetFolderPath('UserProfile')) 'Downloads\Veyra-PS5-Capture-Repair')
)
$ErrorActionPreference = 'Stop'
if (!(Test-Path -LiteralPath (Join-Path $Root 'Start.ps1') -PathType Leaf)) {
    throw "Cannot find the PS5 player launcher in '$Root'. If you moved it, drag the folder containing Play-PS5.cmd onto the update command. If it was deleted, restore Veyra-PS5-Capture-Repair and run Play-PS5.cmd once."
}
$Root = (Resolve-Path -LiteralPath $Root).Path
$start = Join-Path $Root 'Start.ps1'
$original = Join-Path $Root 'Start.before-engine-update.ps1'
function Hash([string]$File) { (Get-FileHash -LiteralPath $File -Algorithm SHA256).Hash }
$baselineStart = '6AC48082C53F7DBD919A3A5F6BBA995FE7AC14FF1C505A7D6F497928F3187D89'
$baselineExe = '48746035AB485D1BA7094B1D49572B887984DD754D919B300B94D0330CA21073'
$manifestHash = '4B72DAAA3777E7C9A197EF3D90BFF4AD02904498FCA318C0970495C3D8F7147A'
$current = Join-Path $Root 'PS5-player-menus'
$source = Join-Path $PSScriptRoot 'payload\veyra_qml_ui.exe'
$rows = Get-Content -LiteralPath (Join-Path $PSScriptRoot 'payload.json') -Raw | ConvertFrom-Json
$entry = @($rows | Where-Object { $_.name -eq 'veyra_qml_ui.exe' })
if ($entry.Count -ne 1 -or $entry[0].hash -notmatch '^[0-9a-f]{64}$') { throw 'Invalid engine manifest.' }
$digest = $entry[0].hash.ToUpperInvariant()
$name = 'PS5-engine-' + $digest.Substring(0,12)
$target = Join-Path $Root $name
$mutex = New-Object Threading.Mutex($false, 'Local\VeyraPS5EngineUpdate')
$acquired = $false
try {
    try { $acquired = $mutex.WaitOne(0) } catch [Threading.AbandonedMutexException] { $acquired = $true }
    if (!$acquired) { throw 'Another Veyra engine update is active.' }
    $stockStart = if ((Hash $start) -eq $baselineStart) { $start } elseif ((Test-Path -LiteralPath $original) -and (Hash $original) -eq $baselineStart) { $original } else { throw 'This update needs the original PS5 capture repair launcher with the full Veyra menus.' }
    $old = [IO.File]::ReadAllText($stockStart)
    $appLine = '$app=Join-Path $Destination ''PS5-player-menus'''
    if (!$old.Contains($appLine) -or !$old.Contains($baselineExe)) { throw 'Unknown launcher layout.' }
    $new = $old.Replace($appLine, $appLine.Replace('PS5-player-menus',$name)).Replace($baselineExe, $digest)
    $launchLine = 'if(!$PrepareOnly){Start-Process'
    $new = $new.Replace($launchLine, 'if(!$PrepareOnly){$env:VEYRA_CAPTURE_FULL_MENUS=''1'';Start-Process')
    $active = [IO.File]::ReadAllText($start)
    if ($active -cne $old -and $active -cne $new) { throw 'The launcher has other changes. Its current contents were preserved.' }
    if ($Mode -eq 'Revert') {
        if ($active -cne $old) {
            $tmp = Join-Path $Root ([IO.Path]::GetRandomFileName())
            try { [IO.File]::Copy($original,$tmp); [IO.File]::Replace($tmp,$start,[NullString]::Value) } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
        }
        Write-Host 'Your previous capture engine is selected. Open Play-PS5.cmd.'
        return
    }
    if ((Hash $source) -ne $digest -or (Hash (Join-Path $current 'veyra_qml_ui.exe')) -ne $baselineExe -or (Hash (Join-Path $Root 'runtime.json')) -ne $manifestHash) { throw 'The incoming engine or installed PS5 build did not match its expected version.' }
    if (!(Test-Path -LiteralPath $target)) {
        $stage = Join-Path $Root ('PS5-staging-' + [Guid]::NewGuid().ToString('N'))
        [void][IO.Directory]::CreateDirectory($stage)
        try {
            foreach ($row in (Get-Content -LiteralPath (Join-Path $Root 'runtime.json') -Raw | ConvertFrom-Json)) {
                $out = Join-Path $stage $row.name
                [void][IO.Directory]::CreateDirectory([IO.Path]::GetDirectoryName($out))
                if ($row.name -eq 'veyra_qml_ui.exe') { [IO.File]::Copy($source,$out); continue }
                $from = Join-Path $current $row.name
                [IO.File]::Copy($from,$out)
            }
            [IO.Directory]::Move($stage,$target)
        } finally {
            if ([IO.Directory]::Exists($stage) -and [IO.Path]::GetDirectoryName($stage) -eq $Root -and [IO.Path]::GetFileName($stage) -match '^PS5-staging-[0-9a-f]{32}$') { [IO.Directory]::Delete($stage,$true) }
        }
    }
    if ((Hash (Join-Path $target 'veyra_qml_ui.exe')) -ne $digest) { throw 'Unexpected executable in the staged engine folder.' }
    if ($active -cne $new) {
        if (!(Test-Path -LiteralPath $original)) { [IO.File]::Copy($start,$original) }
        if ((Hash $original) -ne $baselineStart) { throw 'Previous launcher backup did not verify.' }
        $tmp = Join-Path $Root ([IO.Path]::GetRandomFileName())
        try { [IO.File]::WriteAllText($tmp,$new,[Text.Encoding]::ASCII); [IO.File]::Replace($tmp,$start,[NullString]::Value) } finally { if ([IO.File]::Exists($tmp)) { [IO.File]::Delete($tmp) } }
    }
    Write-Host 'Engine update ready. Close Veyra when convenient and open your usual Play-PS5.cmd.'
} finally { if ($acquired) { $mutex.ReleaseMutex() }; $mutex.Dispose() }
