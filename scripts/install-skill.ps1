param(
    [Parameter(Mandatory=$true)]
    [string]$SkillName,
    [string]$DestDir = "",
    [switch]$Project,
    [string]$ProjectPath = (Get-Location).Path,
    [switch]$Migrate,
    [string]$SourceDir = "",
    [switch]$Update,
    [switch]$CheckOnly,
    [switch]$Force
)

$ErrorActionPreference = "Stop"
$env:PYTHONIOENCODING = "utf-8"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

if ($Migrate) {
    $Project = $true
}

if (-not $DestDir) {
    if ($Project) {
        $resolvedProj = if (Test-Path -LiteralPath $ProjectPath) { (Resolve-Path -LiteralPath $ProjectPath).Path } else { $ProjectPath }
        $DestDir = Join-Path $resolvedProj ".agents\skills"
    } else {
        $DestDir = Join-Path $HOME ".gemini\config\skills"
    }
}

$scopeLabel = if ($Migrate) { "Migrate -> Project (.agents/skills)" } elseif ($Project) { "Project (.agents/skills)" } else { "Global (~/.gemini/config/skills)" }
Write-Host "=== [Project Guardian] Управление скиллом '$SkillName' [$scopeLabel] ===" -ForegroundColor Cyan
if (-not $Migrate) {
    Write-Host "Источник: github.com/sickn33/agentic-awesome-skills"
}

if (-not $Project -and -not $CheckOnly -and (Test-Path -LiteralPath $DestDir)) {
    $globalCount = @(Get-ChildItem -LiteralPath $DestDir -Directory -ErrorAction SilentlyContinue).Count
    if ($globalCount -ge 120) {
        Write-Warning "В глобальном каталоге уже $globalCount скиллов (порог бюджета контекста: 120). Для узких скиллов используйте флаг -Project (.agents/skills) или архивируйте неиспользуемые в ~/.gemini/config/skills-archive."
    }
}

$targetSkillDir = Join-Path $DestDir $SkillName
$targetSkillFile = Join-Path $targetSkillDir "SKILL.md"
$existsLocally = (Test-Path -LiteralPath $targetSkillFile -PathType Leaf)

if ($existsLocally -and -not $Update -and -not $CheckOnly -and -not $Force) {
    if ($Migrate) {
        Write-Host "[FAIL] Целевой проектный скилл уже существует: $targetSkillDir" -ForegroundColor Red
        Write-Host "Для перезаписи при миграции используйте флаг -Force." -ForegroundColor Yellow
        exit 1
    }
    Write-Host "[Инфо] Скилл '$SkillName' уже установлен локально: $targetSkillDir" -ForegroundColor Yellow
    Write-Host "Для проверки обновлений используйте: -CheckOnly или -Update" -ForegroundColor Gray
    exit 0
}

function Rewrite-SkillGlobalPaths {
    param(
        [string]$SkillDir,
        [string]$Name,
        [string[]]$ExtraSourceDirs = @()
    )

    $targetFull = [System.IO.Path]::GetFullPath($SkillDir).TrimEnd('\', '/')
    $targetUri  = ([System.Uri]$targetFull).AbsoluteUri.TrimEnd('/')
    $targetFwd  = ($targetFull -replace '\\', '/').TrimEnd('/')
    $targetBack = $targetFull

    $sourceBases = New-Object System.Collections.Generic.List[string]
    $defaultGlobal = [System.IO.Path]::GetFullPath((Join-Path $HOME ".gemini\config\skills\$Name")).TrimEnd('\', '/')
    $sourceBases.Add($defaultGlobal)
    foreach ($extra in $ExtraSourceDirs) {
        if (-not [string]::IsNullOrWhiteSpace($extra)) {
            $normExtra = [System.IO.Path]::GetFullPath($extra).TrimEnd('\', '/')
            if ($sourceBases -notcontains $normExtra) {
                $sourceBases.Add($normExtra)
            }
        }
    }

    # Порядок важен: сначала file:// URI, затем абсолютные пути, затем ~/.gemini/...
    $rewrites = [ordered]@{}
    foreach ($srcBase in $sourceBases) {
        $srcUri = ([System.Uri]$srcBase).AbsoluteUri.TrimEnd('/')
        $srcFwd = ($srcBase -replace '\\', '/').TrimEnd('/')
        $srcRawFileUri = "file:///$srcFwd"
        if (-not $rewrites.Contains($srcUri))        { $rewrites[$srcUri] = $targetUri }
        if (-not $rewrites.Contains($srcRawFileUri)) { $rewrites[$srcRawFileUri] = $targetUri }
        if (-not $rewrites.Contains($srcBase))       { $rewrites[$srcBase] = $targetBack }
        if (-not $rewrites.Contains($srcFwd))        { $rewrites[$srcFwd] = $targetFwd }
    }
    $rewrites["~/.gemini/config/skills/$Name"] = $targetFwd
    $rewrites["~\.gemini\config\skills\$Name"] = $targetBack

    $excluded = @('.git', '.backups', 'node_modules', '.venv', 'venv', 'scratch')
    $stack = New-Object System.Collections.Generic.Stack[string]
    $stack.Push($targetFull)
    $updatedFiles = 0

    while ($stack.Count -gt 0) {
        $curDir = $stack.Pop()
        foreach ($f in [System.IO.Directory]::GetFiles($curDir)) {
            $ext = [System.IO.Path]::GetExtension($f).ToLowerInvariant()
            if ($ext -notin @('.md', '.ps1', '.py', '.sh')) { continue }
            try {
                $rawBytes = [System.IO.File]::ReadAllBytes($f)
                $hasBom = ($rawBytes.Length -ge 3 -and $rawBytes[0] -eq 0xEF -and $rawBytes[1] -eq 0xBB -and $rawBytes[2] -eq 0xBF)
                $origText = [System.IO.File]::ReadAllText($f, [System.Text.Encoding]::UTF8)
                $newText = $origText
                foreach ($key in $rewrites.Keys) {
                    $val = $rewrites[$key]
                    if ($newText.IndexOf($key, [System.StringComparison]::OrdinalIgnoreCase) -ge 0) {
                        $newText = [regex]::Replace(
                            $newText,
                            [regex]::Escape($key),
                            $val.Replace('$', '$$'),
                            [System.Text.RegularExpressions.RegexOptions]::IgnoreCase
                        )
                    }
                }
                if ($newText -ne $origText) {
                    $enc = New-Object System.Text.UTF8Encoding($hasBom)
                    [System.IO.File]::WriteAllText($f, $newText, $enc)
                    $updatedFiles++
                }
            } catch {
                Write-Warning "Не удалось обновить пути в файле ${f}: $_"
            }
        }
        foreach ($d in [System.IO.Directory]::GetDirectories($curDir)) {
            if ([System.IO.Path]::GetFileName($d) -notin $excluded) {
                $stack.Push($d)
            }
        }
    }

    return $updatedFiles
}

function Download-GitHubDirectory {
    param (
        [string]$RepoPath,
        [string]$LocalPath
    )

    if (-not (Test-Path -LiteralPath $LocalPath)) {
        New-Item -ItemType Directory -Path $LocalPath -Force | Out-Null
    }

    $apiUrl = "https://api.github.com/repos/sickn33/agentic-awesome-skills/contents/$RepoPath"
    $headers = @{ "User-Agent" = "ProjectGuardian-SkillInstaller" }
    $ghToken = if ($env:GITHUB_TOKEN) { $env:GITHUB_TOKEN } elseif ($env:GH_TOKEN) { $env:GH_TOKEN } else { $null }
    if ($ghToken) {
        $headers["Authorization"] = "Bearer $ghToken"
    }

    try {
        $response = Invoke-RestMethod -Uri $apiUrl -Headers $headers -TimeoutSec 5
        foreach ($item in $response) {
            $destFile = Join-Path $LocalPath $item.name
            if ($item.type -eq "file") {
                Write-Host "  Скачивание: $($item.path)..." -ForegroundColor Gray
                Invoke-WebRequest -Uri $item.download_url -OutFile $destFile -UseBasicParsing -TimeoutSec 20 | Out-Null
            } elseif ($item.type -eq "dir") {
                Download-GitHubDirectory -RepoPath $item.path -LocalPath $destFile
            }
        }
        return $true
    } catch {
        return $false
    }
}

# Если запрошена только проверка обновлений
if ($CheckOnly) {
    Write-Host "Проверка актуальности скилла '$SkillName' в апстриме..." -ForegroundColor Cyan
    try {
        $rawUrl = "https://raw.githubusercontent.com/sickn33/agentic-awesome-skills/main/skills/$SkillName/SKILL.md"
        $upstreamContent = (Invoke-WebRequest -Uri $rawUrl -UseBasicParsing -TimeoutSec 15).Content
        if ($existsLocally) {
            $localContent = [System.IO.File]::ReadAllText($targetSkillFile, [System.Text.Encoding]::UTF8)
            if ($upstreamContent.Trim() -eq $localContent.Trim()) {
                Write-Host "[OK] Скилл '$SkillName' актуален (полное совпадение с upstream)." -ForegroundColor Green
            } else {
                Write-Host "⚡ Доступно обновление для скилла '$SkillName'!" -ForegroundColor Yellow
                Write-Host "Для обновления запустите: install-skill.ps1 -SkillName '$SkillName' -Update" -ForegroundColor Cyan
            }
        } else {
            Write-Host "Скилл '$SkillName' найден в каталоге, но ещё не установлен локально." -ForegroundColor Gray
        }
    } catch {
        Write-Warning "Не удалось связаться с репозиторием sickn33/agentic-awesome-skills: $_"
    }
    exit 0
}

# Установка, миграция или обновление
$installed = $false
$effectiveSourceDir = ""

if ($Migrate) {
    $effectiveSourceDir = if ($SourceDir) { $SourceDir } else { Join-Path $HOME ".gemini\config\skills\$SkillName" }
    if (-not (Test-Path -LiteralPath (Join-Path $effectiveSourceDir "SKILL.md") -PathType Leaf)) {
        Write-Host "[FAIL] Исходный глобальный скилл не найден: $effectiveSourceDir" -ForegroundColor Red
        exit 1
    }
    Write-Host "Миграция скилла '$SkillName' из '$effectiveSourceDir' в '$targetSkillDir'..." -ForegroundColor Cyan
    if (-not (Test-Path -LiteralPath $DestDir)) {
        New-Item -ItemType Directory -Path $DestDir -Force | Out-Null
    }
    if (Test-Path -LiteralPath $targetSkillDir) {
        Remove-Item -LiteralPath $targetSkillDir -Recurse -Force
    }
    Copy-Item -LiteralPath $effectiveSourceDir -Destination $targetSkillDir -Recurse -Force
    if (Test-Path -LiteralPath $targetSkillFile -PathType Leaf) {
        $installed = $true
    }
} else {
    Write-Host "Загрузка актуальной версии скилла '$SkillName'..." -ForegroundColor Cyan

    # 1. Попытка рекурсивной загрузки через GitHub API
    $apiSuccess = Download-GitHubDirectory -RepoPath "skills/$SkillName" -LocalPath $targetSkillDir

    if ($apiSuccess -and (Test-Path -LiteralPath (Join-Path $targetSkillDir "SKILL.md") -PathType Leaf)) {
        $installed = $true
    } else {
        # 2. Фолбэк: скачивание SKILL.md напрямую через raw.githubusercontent.com
        Write-Host "Фолбэк: прямое скачивание через raw.githubusercontent.com..." -ForegroundColor Yellow
        try {
            if (-not (Test-Path -LiteralPath $targetSkillDir)) {
                New-Item -ItemType Directory -Path $targetSkillDir -Force | Out-Null
            }
            $rawUrl = "https://raw.githubusercontent.com/sickn33/agentic-awesome-skills/main/skills/$SkillName/SKILL.md"
            Invoke-WebRequest -Uri $rawUrl -OutFile $targetSkillFile -UseBasicParsing -TimeoutSec 20 | Out-Null
            if (Test-Path -LiteralPath $targetSkillFile -PathType Leaf) {
                $installed = $true
                Write-Host "  [Инфо]: Установлена/обновлена базовая версия скилла (SKILL.md)." -ForegroundColor Gray
            }
        } catch {
            Write-Warning "Не удалось загрузить скилл '$SkillName': $_"
        }
    }
}

if ($installed) {
    # Для проектных скиллов переписываем устаревшие глобальные пути до Probe Gate
    if ($Project -or $Migrate) {
        $extraSources = if ($effectiveSourceDir) { @($effectiveSourceDir) } else { @() }
        $rewritten = Rewrite-SkillGlobalPaths -SkillDir $targetSkillDir -Name $SkillName -ExtraSourceDirs $extraSources
        if ($rewritten -gt 0) {
            Write-Host "[OK] Обновлены внутренние ссылки/пути в $rewritten файле(ах) на $targetSkillDir" -ForegroundColor Green
        }
    }

    # Зондирование скилла перед финализацией (Harness² Probe Gate)
    $probeScript = Join-Path $PSScriptRoot "probe-skill.ps1"
    if (Test-Path -LiteralPath $probeScript) {
        Write-Host "`nПроверка скилла через Probe (Harness²)..." -ForegroundColor Cyan
        & $probeScript -SkillPath $targetSkillDir -Quiet
        if ($LASTEXITCODE -ne 0) {
            if (-not $Force) {
                Write-Host "`n[FAIL] Скилл '$SkillName' не прошёл зонд совместимости и безопасности!" -ForegroundColor Red
                Write-Host "Для детальной диагностики запустите: guardian.ps1 probe -SkillPath '$targetSkillDir'" -ForegroundColor Yellow
                Write-Host "Для принудительной установки используйте: -Force" -ForegroundColor Gray
                # Откат скачанных файлов во избежание порчи рабочей среды при первой установке
                if (-not $existsLocally) {
                    Remove-Item -LiteralPath $targetSkillDir -Recurse -Force -ErrorAction SilentlyContinue
                }
                exit 1
            } else {
                Write-Host "[WARN] Скилл не прошёл зонд, но установка продолжена из-за флага -Force." -ForegroundColor Yellow
            }
        } else {
            Write-Host "[OK] Зонд пройден успешно (Probe Passed)." -ForegroundColor Green
        }
    }

    $actionVerb = if ($Migrate) { "мигрирован" } elseif ($existsLocally -and $Update) { "обновлён" } else { "установлен" }
    Write-Host "[OK] Скилл '$SkillName' успешно $actionVerb в: $targetSkillDir" -ForegroundColor Green
    if ($Migrate) {
        Write-Host "[Инфо] Исходный каталог '$effectiveSourceDir' сохранён без удаления. После проверки можно перенести его в ~/.gemini/config/skills-archive/." -ForegroundColor Gray
    }

    # Обновление .antigravity-install-manifest.json
    $manifestPath = Join-Path $DestDir ".antigravity-install-manifest.json"
    if (Test-Path -LiteralPath $manifestPath -PathType Leaf) {
        try {
            $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($manifest.entries -notcontains $SkillName) {
                $manifest.entries += $SkillName
            }
            $manifest.updatedAt = (Get-Date).ToUniversalTime().ToString("yyyy-MM-ddTHH:mm:ss.fffZ")
            $manifestJson = $manifest | ConvertTo-Json -Depth 5
            [System.IO.File]::WriteAllText($manifestPath, $manifestJson, [System.Text.Encoding]::UTF8)
            Write-Host "[OK] Запись обновлена в манифесте скиллов" -ForegroundColor Green
        } catch {
            Write-Warning "Не удалось обновить файл манифеста: $_"
        }
    }
} else {
    Write-Error "Не удалось установить или обновить скилл '$SkillName'. Проверьте точное название в каталоге sickn33/agentic-awesome-skills."
}
