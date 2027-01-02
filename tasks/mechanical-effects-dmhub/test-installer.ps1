$ErrorActionPreference='Stop'
$installer=Join-Path $PSScriptRoot '../dmhub-token-names/install-mod.ps1'
$scratch=Join-Path $env:TEMP ('sessionlab-mod-pack-'+[guid]::NewGuid().ToString('N'))
$mods=Join-Path $scratch 'mods'
[System.IO.Directory]::CreateDirectory($mods) | Out-Null
$settings='local URL = "https://fixture.invalid"' + "`n" + 'local TOKEN = "fixture-campaign-only-1234567890"' + "`n" + 'local PERSONAL_TOKEN = "fixture-personal-only-1234567890"' + "`n"
$markers=@{
 TokenChecks='local RUNTIME = "SessionLabTokenChecks"'
 Sheet='rawset(_G,"SLsheet",S)'
 Room='rawset(_G,"SessionLabRoomRuntime",S)'
 Bridge='rawset(_G,"SessionLabBridgeRuntime",state)'
 Audio='_G.SessionLabAudioRuntime=S'
}
foreach($name in $markers.Keys) {
 [System.IO.File]::WriteAllText((Join-Path $mods "$name.lua"),$settings+$markers[$name], [System.Text.Encoding]::ASCII)
}
& $installer -Module All -ModsPath $mods
$backups=Join-Path $scratch 'SessionLabBackups'
if (@(Get-ChildItem -LiteralPath $backups -File).Count -ne 5) { throw 'Expected five pre-install backups' }
$bridge=Join-Path $mods 'Bridge.lua'
$updated=[System.IO.File]::ReadAllText($bridge)
if (-not $updated.Contains('fixture-personal-only-1234567890')) { throw 'Lost personal key' }
& $installer -Module All -ModsPath $mods
if (@(Get-ChildItem -LiteralPath $backups -File).Count -ne 5) { throw 'Repeat installation made duplicate backups' }
$unrelated=Join-Path $backups 'unrelated-keep.txt'
[System.IO.File]::WriteAllText($unrelated,'keep')
$expected=@()
foreach($version in 1..5) {
 $old=$updated+"`n-- changed fixture $version"
 $expected+=,$old
 [System.IO.File]::WriteAllText($bridge,$old,[System.Text.Encoding]::ASCII)
 & $installer -Module Bridge -ModsPath $mods
}
$kept=@(Get-ChildItem -LiteralPath $backups -File -Filter 'Bridge-*.lua.bak')
if ($kept.Count -ne 3) { throw 'Retention must keep exactly three Bridge versions' }
$texts=@($kept | ForEach-Object { [System.IO.File]::ReadAllText($_.FullName) })
foreach($index in 2..4) { if ($texts -cnotcontains $expected[$index]) { throw 'Retention did not keep the latest three snapshots' } }
if (-not (Test-Path -LiteralPath $unrelated)) { throw 'Retention removed an unrelated file' }
$before=[System.IO.File]::ReadAllText($bridge)
[System.IO.File]::WriteAllText((Join-Path $mods 'duplicate.lua'),$settings+$markers.Bridge)
$rejected=$false
try { & $installer -Module All -ModsPath $mods } catch { $rejected=$true }
if (-not $rejected -or [System.IO.File]::ReadAllText($bridge) -cne $before) { throw 'Ambiguous pack modified files' }
Write-Output 'PASS: all five modules, both key literals, repeat installation, latest-three rotation, unrelated-file safety and ambiguity'
