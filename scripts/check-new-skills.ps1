param(
    [int]$ReleasesCount = 4,
    [string]$Filter = "",
    [string]$SkillsDir = (Join-Path $HOME ".gemini\config\skills"),
    [switch]$OnlyUninstalled
)

$ErrorActionPreference = "Stop"
$env:PYTHONIOENCODING = "utf-8"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

Write-Host "=== [Project Guardian] Мониторинг новых скиллов в каталоге ===" -ForegroundColor Cyan
Write-Host "Источник: sickn33/agentic-awesome-skills"

$changelogUrl = "https://raw.githubusercontent.com/sickn33/agentic-awesome-skills/main/CHANGELOG.md"

try {
    $content = (Invoke-WebRequest -Uri $changelogUrl -UseBasicParsing -TimeoutSec 15).Content
} catch {
    Write-Error "Не удалось загрузить CHANGELOG.md из GitHub: $_"
    exit 1
}

# Разбивка по заголовкам релизов: ## [X.Y.Z] - YYYY-MM-DD
$lines = $content -split "`r?`n"
$releases = @()
$currentRelease = $null
$inNewSkills = $false

foreach ($line in $lines) {
    if ($line -match '^##\s+\[([\d\.]+)\]\s*-\s*([\d-]+)(?:\s*-\s*"([^"]+)")?') {
        $ver = $matches[1]
        $date = $matches[2]
        $title = if ($matches[3]) { $matches[3] } else { "" }
        $currentRelease = [PSCustomObject]@{
            Version = $ver
            Date = $date
            Title = $title
            NewSkills = @()
        }
        $releases += $currentRelease
        $inNewSkills = $false
        continue
    }

    if ($line -match '^###\s+New skills') {
        $inNewSkills = $true
        continue
    }

    if ($line -match '^###\s+' -and -not ($line -match '^###\s+New skills')) {
        $inNewSkills = $false
        continue
    }

    if ($inNewSkills -and $currentRelease -and $line -match '^\s*-\s+(.+)') {
        $skillDesc = $matches[1]
        $currentRelease.NewSkills += $skillDesc
    }
}

$selectedReleases = $releases | Select-Object -First $ReleasesCount

Write-Host "`nНайдено последних релизов: $($selectedReleases.Count)`n" -ForegroundColor Gray

foreach ($rel in $selectedReleases) {
    Write-Host "────────────────────────────────────────────────────────────" -ForegroundColor DarkGray
    Write-Host "📦 Релиз [$($rel.Version)] от $($rel.Date) — `"$($rel.Title)`"" -ForegroundColor Yellow
    if ($rel.NewSkills.Count -eq 0) {
        Write-Host "  (В этом релизе только улучшения существующих скиллов и ядра)" -ForegroundColor DarkGray
        continue
    }

    $nonSkillSlugs = @(
        'utf-8', 'read-only', 'real-time', 'pay-per-call', 'bare-metal', 'time-zone',
        'open-source', 'end-to-end', 'post-quantum', 'duplicate-key', 'mixed-schema',
        'cross-platform', 'two-factor', 'zero-downtime', 'short-form', 'three-session',
        'non-empty', 'inbox-to-crm', 'stated-pay', 'cache-age', 'partial-update',
        'long-running', 'high-level', 'low-level', 'built-in', 'in-memory', 'on-demand',
        'ai-crawler', 'risk-based', 'literature-review', 'openai-compatible', 'split-screen',
        'opt-in', 'opt-out', 'co-located', 're-run', 'pre-commit', 'post-install'
    )

    foreach ($item in $rel.NewSkills) {
        # 1. Извлечение всех имен в обратных кавычках `skill-name`
        $skillNames = @()
        foreach ($m in [regex]::Matches($item, '`([a-z0-9][a-z0-9_-]{1,60})`')) {
            $cand = $m.Groups[1].Value
            if ($skillNames -notcontains $cand) { $skillNames += $cand }
        }
        # 2. Фолбэк для нового прозаического формата CHANGELOG.md (без обратных кавычек и без URL)
        if ($skillNames.Count -eq 0) {
            $itemNoUrls = [regex]::Replace($item, 'https?://\S+', '')
            foreach ($m in [regex]::Matches($itemNoUrls, '\b([a-z][a-z0-9]+-[a-z0-9]+(?:-[a-z0-9]+)*)\b')) {
                $cand = $m.Groups[1].Value
                if (($nonSkillSlugs -notcontains $cand) -and ($skillNames -notcontains $cand)) {
                    $skillNames += $cand
                }
            }
        }

        # Фильтрация по ключевому слову
        if ($Filter -and -not ($item -match $Filter) -and -not (($skillNames -join ' ') -match $Filter)) {
            continue
        }

        $installedNames = @()
        $uninstalledNames = @()
        foreach ($sn in $skillNames) {
            $targetPath = Join-Path $SkillsDir $sn
            if (Test-Path -LiteralPath (Join-Path $targetPath "SKILL.md") -PathType Leaf) {
                $installedNames += $sn
            } else {
                $uninstalledNames += $sn
            }
        }

        $allInstalled = ($skillNames.Count -gt 0 -and $uninstalledNames.Count -eq 0)
        if ($OnlyUninstalled -and $allInstalled) {
            continue
        }

        $statusBadge = if ($allInstalled) { "[УСТАНОВЛЕН]" } elseif ($installedNames.Count -gt 0) { "[ЧАСТИЧНО]" } else { "[НОВЫЙ / ДОСТУПЕН]" }
        $statusColor = if ($allInstalled) { "Green" } elseif ($installedNames.Count -gt 0) { "Yellow" } else { "Cyan" }

        Write-Host "  • " -NoNewline -ForegroundColor White
        Write-Host "$statusBadge " -NoNewline -ForegroundColor $statusColor
        Write-Host $item -ForegroundColor White
        foreach ($sn in ($uninstalledNames | Select-Object -First 4)) {
            Write-Host "    └─ Установить: guardian.ps1 install -SkillName `"$sn`" [-Project]" -ForegroundColor Gray
        }
    }
}

Write-Host "`n────────────────────────────────────────────────────────────" -ForegroundColor DarkGray
Write-Host "Для установки любого скилла выполните: install-skill.ps1 -SkillName <имя>" -ForegroundColor Gray
