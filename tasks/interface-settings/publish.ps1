$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
Push-Location -LiteralPath $projectRoot
try {
    $branch = git branch --show-current
    if ($LASTEXITCODE -ne 0 -or $branch -ne 'master') {
        throw 'Ожидалась ветка master. Проверьте выбранную ветку перед публикацией.'
    }
    git diff --cached --quiet
    if ($LASTEXITCODE -ne 0) {
        throw 'В индексе уже есть изменения. Сначала проверьте их, чтобы не включить чужие файлы в коммит.'
    }
    $files = @(
        'README.md',
        'backend/config/settings.py',
        'backend/lab/api/avatars.py',
        'backend/lab/api/dmhub_sheets.py',
        'backend/lab/api/scene.py',
        'backend/lab/api/serializers.py',
        'backend/lab/api/sheets.py',
        'backend/lab/tests/test_save_success.py',
        'backend/lab/tests/test_settings_forms.py',
        'backend/openapi.yaml',
        'frontend/src/app.test.tsx',
        'frontend/src/components/ui.test.tsx',
        'frontend/src/components/ui.tsx',
        'frontend/src/pages/DM.tsx',
        'frontend/src/pages/Game.tsx',
        'frontend/src/styles.css',
        'frontend/src/features/settings/Fields.tsx',
        'frontend/src/features/settings/Fields.test.tsx',
        'frontend/src/features/settings/ContentFields.test.tsx',
        'frontend/src/features/settings/PoolEditor.tsx',
        'frontend/src/features/settings/dates.ts',
        'tasks/interface-settings/decisions.md',
        'tasks/interface-settings/publish.ps1'
    )
    git add -- $files
    if ($LASTEXITCODE -ne 0) { throw 'Git не смог подготовить файлы к коммиту.' }
    git diff --cached --check
    if ($LASTEXITCODE -ne 0) { throw 'Проверка подготовленных изменений не прошла.' }
    git diff --cached --quiet
    if ($LASTEXITCODE -eq 1) {
        git commit -m 'Improve campaign settings UX and preserve partial settings'
        if ($LASTEXITCODE -ne 0) { throw 'Не удалось создать коммит.' }
    } elseif ($LASTEXITCODE -ne 0) {
        throw 'Не удалось проверить индекс Git.'
    }
    git push origin master
    if ($LASTEXITCODE -ne 0) { throw 'Не удалось выполнить push. Проверьте доступ к origin и состояние удалённой ветки.' }
    Write-Output 'Изменения интерфейса отправлены в origin/master.'
} finally {
    Pop-Location
}
