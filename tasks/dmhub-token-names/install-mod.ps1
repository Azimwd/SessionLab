[CmdletBinding()]
param(
    [string]$ModsPath = 'C:\Users\azimt\AppData\LocalLow\Sodapods\DMHub\mods',
    [string]$ModFile,
    [ValidateSet('TokenChecks', 'Sheet', 'Room', 'Bridge', 'Audio', 'All')]
    [string]$Module = 'TokenChecks'
)

$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '../..')).Path
$root = (Resolve-Path -LiteralPath $ModsPath).Path.TrimEnd('\', '/')
$rootPrefix = $root + [System.IO.Path]::DirectorySeparatorChar
$modules = @{
    TokenChecks = @{ Source = 'scripts/SessionLabTokenChecks_Main.lua'; Marker = '(?m)^[ \t]*local[ \t]+RUNTIME[ \t]*=[ \t]*["'']SessionLabTokenChecks["'']' }
    Sheet = @{ Source = 'scripts/SessionLabSheet_ASCII.lua'; Marker = '(?m)^[ \t]*rawset\(_G,[ \t]*["'']SLsheet["''],' }
    Room = @{ Source = 'scripts/SessionLabRoom_Main.lua'; Marker = '(?m)^[ \t]*rawset\(_G,[ \t]*["'']SessionLabRoomRuntime["''],' }
    Bridge = @{ Source = 'scripts/SessionLabBridge_Main.lua'; Marker = '(?m)^[ \t]*rawset\(_G,[ \t]*["'']SessionLabBridgeRuntime["''],' }
    Audio = @{ Source = 'scripts/SessionLabAudio_Main.lua'; Marker = '(?m)^[ \t]*_G\.SessionLabAudioRuntime[ \t]*=' }
}
if ($Module -eq 'All') {
    if ($ModFile) { throw 'Для -Module All не указывайте -ModFile.' }
    $files = @(Get-ChildItem -LiteralPath $root -Recurse -File -Filter '*.lua')
    $jobs = @()
    foreach ($name in @('TokenChecks', 'Sheet', 'Room', 'Bridge', 'Audio')) {
        $matching = @($files | Where-Object { [System.IO.File]::ReadAllText($_.FullName) -match $modules[$name].Marker })
        if ($matching.Count -gt 1) { throw "Найдено несколько модов $name. Ничего не изменено. Обновите нужный мод отдельно с -Module и -ModFile." }
        if ($matching.Count -eq 0) { Write-Output "Мод $name не установлен: пропущен."; continue }
        $jobs += [pscustomobject]@{ Name = $name; File = $matching[0].FullName }
    }
    if ($jobs.Count -eq 0) { throw 'Поддерживаемые моды SessionLab не найдены. Ничего не изменено.' }
    foreach ($job in $jobs) { & $PSCommandPath -ModsPath $root -Module $job.Name -ModFile $job.File }
    return
}
$source = Join-Path $projectRoot $modules[$Module].Source
$sourceText = [System.IO.File]::ReadAllText($source)
$marker = $modules[$Module].Marker
if ($sourceText -notmatch $marker) { throw "Установочный файл не является модулем $Module SessionLab." }
if ($ModFile) {
    $target = Get-Item -LiteralPath $ModFile
} else {
    $candidates = @(Get-ChildItem -LiteralPath $root -Recurse -File -Filter '*.lua' |
        Where-Object { [System.IO.File]::ReadAllText($_.FullName) -match $marker })
    if ($candidates.Count -ne 1) {
        $candidates | ForEach-Object { Write-Output $_.FullName }
        throw "Найдено модов ${Module}: $($candidates.Count). Ничего не изменено. При нескольких совпадениях укажите нужный файл параметром -ModFile."
    }
    $target = $candidates[0]
}
if ($target.PSIsContainer -or $target.Extension -ne '.lua' -or
    -not $target.FullName.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw 'Выбранный Lua-файл должен находиться внутри указанной папки mods.'
}
$installed = [System.IO.File]::ReadAllText($target.FullName)
if ($installed -notmatch $marker) { throw "Выбранный файл не является модулем $Module SessionLab." }

# Preserve Lua string literals without evaluating or printing credentials.
$preserve = if ($Module -eq 'Audio') { @() } elseif ($Module -eq 'Bridge') { @('URL', 'TOKEN', 'PERSONAL_TOKEN') } else { @('URL', 'TOKEN') }
foreach ($setting in $preserve) {
    $pattern = '(?m)^([ \t]*local[ \t]+' + $setting + '[ \t]*=[ \t]*)("(?:\\.|[^"\\\r\n])*"|''(?:\\.|[^''\\\r\n])*'')'
    $old = [regex]::Match($installed, $pattern)
    $fresh = [regex]::Match($sourceText, $pattern)
    if ($setting -eq 'PERSONAL_TOKEN' -and -not $old.Success) { continue }
    if (-not $old.Success -or -not $fresh.Success) {
        throw "Не удалось безопасно сохранить настройку $setting. Ничего не изменено."
    }
    $replacement = $old.Groups[2].Value
    $sourceText = [regex]::Replace($sourceText, $pattern, [System.Text.RegularExpressions.MatchEvaluator]{
        param($match)
        $match.Groups[1].Value + $replacement
    })
}
if ($sourceText -match '[^\x00-\x7F]') { throw 'После переноса настроек файл перестал быть ASCII. Ничего не изменено.' }
if ($installed -ceq $sourceText) { Write-Output "Мод $Module уже обновлён."; return }

# Keep credential-bearing backups outside both Git and the active mods directory.
$backupRoot = Join-Path (Split-Path -Parent $root) 'SessionLabBackups'
[System.IO.Directory]::CreateDirectory($backupRoot) | Out-Null
$stamp = Get-Date -Format 'yyyyMMdd-HHmmss-ffff'
$backup = Join-Path $backupRoot ("$Module-$stamp-" + [guid]::NewGuid().ToString('N') + '.lua.bak')
$temporary = $target.FullName + '.sessionlab-' + [guid]::NewGuid().ToString('N') + '.tmp'
if (-not $temporary.StartsWith($rootPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
    throw 'Временный файл оказался вне папки mods.'
}
[System.IO.File]::WriteAllText($temporary, $sourceText, [System.Text.Encoding]::ASCII)
[System.IO.File]::Replace($temporary, $target.FullName, $backup)
if ([System.IO.File]::ReadAllText($target.FullName) -cne $sourceText) {
    throw "Проверка записанного файла не прошла. Резервная копия: $backup"
}
Write-Output "Обновлён мод: $($target.FullName)"
Write-Output "Резервная копия: $backup"
# Only this module's successful installation backups in the verified sibling folder.
$backupPrefix = [System.IO.Path]::GetFullPath($backupRoot).TrimEnd('\', '/') + [System.IO.Path]::DirectorySeparatorChar
$older = @(Get-ChildItem -LiteralPath $backupRoot -File -Filter "$Module-*.lua.bak" | Sort-Object LastWriteTimeUtc,Name -Descending | Select-Object -Skip 3)
foreach ($oldBackup in $older) {
    $resolvedBackup = [System.IO.Path]::GetFullPath($oldBackup.FullName)
    if (-not $resolvedBackup.StartsWith($backupPrefix, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw 'Путь резервной копии вышел за пределы SessionLabBackups.'
    }
    Remove-Item -LiteralPath $resolvedBackup
}
Write-Output 'URL и ключ сохранены. Запустите DMHub или перезагрузите мод.'
