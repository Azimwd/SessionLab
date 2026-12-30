$ErrorActionPreference = 'Stop'
$installer = Join-Path $PSScriptRoot '../dmhub-token-names/install-mod.ps1'
$scratch = Join-Path $env:TEMP ('sessionlab-health-installer-' + [guid]::NewGuid().ToString('N'))
$mods = Join-Path $scratch 'mods'
[System.IO.Directory]::CreateDirectory($mods) | Out-Null
$settings = 'local URL = "https://qa.invalid/$fixture"' + "`n" + 'local TOKEN = "fixture-only-$-012345678901234567890"' + "`n"
$markers = @{
    TokenChecks = 'local RUNTIME = "SessionLabTokenChecks"'
    Sheet = 'rawset(_G,"SLsheet",S)'
    Room = 'rawset(_G,"SessionLabRoomRuntime",S)'
}
foreach ($module in $markers.Keys) {
    [System.IO.File]::WriteAllText((Join-Path $mods "$module.lua"), $settings + $markers[$module] + "`n-- fixture old version", [System.Text.Encoding]::ASCII)
}
& $installer -ModsPath $mods -Module All
foreach ($module in $markers.Keys) {
    $written = [System.IO.File]::ReadAllText((Join-Path $mods "$module.lua"))
    foreach ($key in @('URL', 'TOKEN')) {
        $pattern = '(?m)^local\s+' + $key + '\s*=\s*("[^"\r\n]*")'
        $expected = [regex]::Match($settings, $pattern)
        $actual = [regex]::Match($written, $pattern)
        if (-not $actual.Success -or $actual.Groups[1].Value -cne $expected.Groups[1].Value) { throw "Settings were not preserved for $module" }
    }
    if ($written.Contains('-- fixture old version')) { throw "Module $module was not replaced" }
}
$backups = Join-Path $scratch 'SessionLabBackups'
if (@(Get-ChildItem -LiteralPath $backups -File).Count -ne 3) { throw 'Expected one backup per installed module' }
& $installer -ModsPath $mods -Module All
if (@(Get-ChildItem -LiteralPath $backups -File).Count -ne 3) { throw 'Repeat installation created duplicate backups' }
$before = [System.IO.File]::ReadAllText((Join-Path $mods 'Sheet.lua'))
[System.IO.File]::WriteAllText((Join-Path $mods 'duplicate.lua'), $settings + $markers.TokenChecks, [System.Text.Encoding]::ASCII)
$rejected = $false
try { & $installer -ModsPath $mods -Module All } catch { $rejected = $true }
if (-not $rejected) { throw 'Ambiguous installation was not rejected' }
if ([System.IO.File]::ReadAllText((Join-Path $mods 'Sheet.lua')) -cne $before) { throw 'Ambiguous installation changed a module' }
if (@(Get-ChildItem -LiteralPath $backups -File).Count -ne 3) { throw 'Ambiguous installation wrote a backup' }
Write-Output 'PASS: three modules, credential literals, backups, idempotence and ambiguity preflight'
