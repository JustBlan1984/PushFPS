[CmdletBinding()]
param([ValidateSet('Install','Revert')][string]$Mode,
      [string]$Root = (Join-Path ([Environment]::GetFolderPath('LocalApplicationData')) 'Programs\Veyra (NVIDIA)'))
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path -LiteralPath $Root).Path
$app = Join-Path $Root 'app'
$backup = Join-Path $Root '.capture-tuning-225'
$stock = ConvertFrom-Json (Get-Content -LiteralPath (Join-Path $PSScriptRoot 'stock.json') -Raw)
function Digest($path) {
    if (Test-Path -LiteralPath $path -PathType Leaf) { return (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash.ToLowerInvariant() }
    return 'absent'
}
function ReplaceFile($source,$destination) {
    $temp = "$destination.$([guid]::NewGuid()).tmp"
    try {
        [IO.File]::Copy($source,$temp)
        if ([IO.File]::Exists($destination)) { [IO.File]::Replace($temp,$destination,[System.Management.Automation.Language.NullString]::Value) }
        else { [IO.File]::Move($temp,$destination) }
    } finally { if ([IO.File]::Exists($temp)) { [IO.File]::Delete($temp) } }
}
$lock = New-Object Threading.Mutex($false, 'Local\Veyra225CaptureTuning')
try { $owned = $lock.WaitOne(0) } catch [Threading.AbandonedMutexException] { $owned = $true }
if (!$owned) { $lock.Dispose(); throw 'Another install or restore is running.' }
try {
    $manifest = Get-Content -Raw -LiteralPath (Join-Path $app 'package-manifest.json') | ConvertFrom-Json
    if ($manifest.version -ne '2.2.5' -or $manifest.gpuPackage -ne 'NVIDIA' -or $manifest.baseCommit -ne '4be50a12a51dbb874a9f973ce7451ea610d8d710') { throw 'Requires the original 2.2.5 NVIDIA release.' }
    if (Get-Process -Name 'veyra','veyra_qml_ui','veyra_update_worker','veyra_frame_analyzer' -ErrorAction SilentlyContinue) { throw 'Close Veyra and its updater, then run this command again.' }
    $record = Join-Path $backup 'files.json'
    if ($Mode -eq 'Install' -and !(Test-Path -LiteralPath $record)) {
        $list = @(Get-Content -Raw -LiteralPath (Join-Path $PSScriptRoot 'payload.json') | ConvertFrom-Json)
        foreach ($row in $list) {
            $prop = $stock.PSObject.Properties[$row.name]
            if (!$prop -or $row.hash -notmatch '^[0-9a-f]{64}$') { throw 'Invalid payload manifest.' }
            $active = Join-Path $app $row.name
            if ((Digest $active) -ne $prop.Value -or (Digest (Join-Path "$PSScriptRoot\payload" $row.name)) -ne $row.hash) { throw "File verification failed for $($row.name)." }
        }
        [IO.Directory]::CreateDirectory($backup) | Out-Null
        foreach ($row in $list) {
            if ($stock.($row.name) -ne 'absent') {
                ReplaceFile (Join-Path $app $row.name) (Join-Path $backup $row.name)
                if ((Digest (Join-Path $backup $row.name)) -ne $stock.($row.name)) { throw 'Backup verification failed.' }
            }
        }
        foreach ($helper in 'Manage-Tuning.ps1','stock.json','Revert-to-stock.cmd') {
            $from = Join-Path $PSScriptRoot $helper
            $to = Join-Path $backup $helper
            if ([IO.Path]::GetFullPath($from) -ne [IO.Path]::GetFullPath($to)) { ReplaceFile $from $to }
        }
        ReplaceFile (Join-Path $PSScriptRoot 'payload.json') $record
    }
    if (!(Test-Path -LiteralPath $record)) { Write-Host 'No installation to revert.'; return }
    $list = @(Get-Content -Raw -LiteralPath $record | ConvertFrom-Json)
    foreach ($row in $list) {
        $name=$row.name
        if (!$stock.PSObject.Properties[$name] -or $row.hash -notmatch '^[0-9a-f]{64}$') { throw 'Invalid rollback inventory.' }
        $old=$stock.$name
        $actual=Digest (Join-Path $app $name)
        if ($actual -ne $old -and $actual -ne $row.hash) { throw "Another update changed $name. Aborting before replacement." }
        if ($old -ne 'absent' -and (Digest (Join-Path $backup $name)) -ne $old) { throw "Invalid backup for $name." }
        if ($Mode -eq 'Install' -and (Digest (Join-Path "$PSScriptRoot\payload" $name)) -ne $row.hash) { throw "Missing or different payload for $name." }
    }
    function RestoreStock {
        foreach ($row in $list) {
            $dest=Join-Path $app $row.name
            $old=$stock.($row.name)
            if ((Digest $dest) -eq $old) { continue }
            if ((Digest $dest) -ne $row.hash) { throw "Unexpected file during restore: $($row.name)" }
            if ($old -eq 'absent') { [IO.File]::Delete($dest) } else { ReplaceFile (Join-Path $backup $row.name) $dest }
            if ((Digest $dest) -ne $old) { throw "Restore verification failed: $($row.name)" }
        }
    }
    if ($Mode -eq 'Revert') { RestoreStock; Write-Host 'Stock Veyra restored and verified.'; return }
    try {
        foreach ($row in $list) {
            $dest=Join-Path $app $row.name
            if ((Digest $dest) -ne $row.hash) { ReplaceFile (Join-Path "$PSScriptRoot\payload" $row.name) $dest }
            if ((Digest $dest) -ne $row.hash) { throw "Install verification failed: $($row.name)" }
        }
    } catch { RestoreStock; throw }
    Write-Host "Installed and verified. Restore anytime with $backup\Revert-to-stock.cmd"
} finally { $lock.ReleaseMutex(); $lock.Dispose() }
