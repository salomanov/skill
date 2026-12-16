[CmdletBinding()]
param(
    [Parameter(Position=0)]
    [string]$ProjectPath = (Get-Location).Path,
    [switch]$Harness,
    [switch]$Skills,
    [string]$GlobalSkillsDir = "",
    [string]$ArchiveSkillsDir = ""
)

$ErrorActionPreference = "Continue"
$env:PYTHONIOENCODING = "utf-8"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8

if ($ProjectPath -and $ProjectPath.StartsWith("-")) {
    if ($ProjectPath -eq "-Harness") {
        $Harness = $true
    } elseif ($ProjectPath -eq "-Skills") {
        $Skills = $true
    }
    $ProjectPath = (Get-Location).Path
}

if ($Harness) {
    $harnessScript = Join-Path $PSScriptRoot "audit-harness.ps1"
    if (Test-Path -LiteralPath $harnessScript) {
        & $harnessScript -ProjectPath $ProjectPath
        exit $LASTEXITCODE
    }
}

if ($ProjectPath -and (Test-Path -LiteralPath $ProjectPath)) {
    $ProjectPath = (Resolve-Path -LiteralPath $ProjectPath).Path
}

function Get-SkillAnamnesis {
    param(
        [string]$TargetProject,
        [string]$GlobalDir,
        [string]$ArchiveDir
    )

    if (-not $GlobalDir)  { $GlobalDir  = Join-Path $HOME ".gemini\config\skills" }
    if (-not $ArchiveDir) { $ArchiveDir = Join-Path $HOME ".gemini\config\skills-archive" }
    $localSkillsDir = Join-Path $TargetProject ".agents\skills"

    $activeGlobal = @()
    if (Test-Path -LiteralPath $GlobalDir) {
        $activeGlobal = @(Get-ChildItem -LiteralPath $GlobalDir -Directory -ErrorAction SilentlyContinue |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName "SKILL.md") -PathType Leaf } |
            ForEach-Object { $_.Name })
    }

    $activeLocal = @()
    if (Test-Path -LiteralPath $localSkillsDir) {
        $activeLocal = @(Get-ChildItem -LiteralPath $localSkillsDir -Directory -ErrorAction SilentlyContinue |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName "SKILL.md") -PathType Leaf } |
            ForEach-Object { $_.Name })
    }

    $archived = @()
    if (Test-Path -LiteralPath $ArchiveDir) {
        $archived = @(Get-ChildItem -LiteralPath $ArchiveDir -Directory -ErrorAction SilentlyContinue |
            Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName "SKILL.md") -PathType Leaf } |
            ForEach-Object { $_.Name })
    }

    $stackRules = @(
        @{ Label = 'PlatformIO / Embedded'; Skill = 'arm-cortex-expert';           Markers = @('platformio.ini') },
        @{ Label = 'Rust';                  Skill = 'rust-pro';                    Markers = @('Cargo.toml') },
        @{ Label = 'Flutter / Dart';        Skill = 'flutter-expert';              Markers = @('pubspec.yaml') },
        @{ Label = 'Docker';                Skill = 'docker-expert';               Markers = @('Dockerfile', 'docker-compose.yml', 'docker-compose.yaml') },
        @{ Label = 'Prisma ORM';            Skill = 'prisma-expert';               Markers = @('prisma\schema.prisma') },
        @{ Label = 'Supabase';              Skill = 'supabase';                    Markers = @('supabase\config.toml') },
        @{ Label = 'TypeScript';            Skill = 'typescript-pro';              Markers = @('tsconfig.json') },
        @{ Label = 'Next.js / React';       Skill = 'react-ui-patterns';           Markers = @('next.config.js', 'next.config.mjs', 'next.config.ts') },
        @{ Label = 'Node.js';               Skill = 'nodejs-best-practices';       Markers = @('package.json') },
        @{ Label = 'Python';                Skill = 'python-pro';                  Markers = @('pyproject.toml', 'requirements.txt') },
        @{ Label = 'pytest';                Skill = 'pytest-skill';                Markers = @('pytest.ini') },
        @{ Label = 'Android';               Skill = 'android-dev';                 Markers = @('AndroidManifest.xml', 'build.gradle', 'build.gradle.kts') },
        @{ Label = 'C / C++';               Skill = 'c-pro';                       Markers = @('CMakeLists.txt') }
    )

    $rootFiles = @(Get-ChildItem -LiteralPath $TargetProject -File -ErrorAction SilentlyContinue | ForEach-Object { $_.Name })
    $detected = @()
    foreach ($rule in $stackRules) {
        $matched = $false
        foreach ($m in $rule.Markers) {
            if (Test-Path -LiteralPath (Join-Path $TargetProject $m)) {
                $matched = $true
                break
            }
        }
        if ($matched) {
            $sk = $rule.Skill
            $tier = 'missing'
            $location = ''
            if ($activeLocal -contains $sk) {
                $tier = 'active-local'
                $location = Join-Path $localSkillsDir $sk
            } elseif ($activeGlobal -contains $sk) {
                $tier = 'active-global'
                $location = Join-Path $GlobalDir $sk
            } elseif ($archived -contains $sk) {
                $tier = 'archive'
                $location = Join-Path $ArchiveDir $sk
            }
            $detected += [pscustomobject]@{
                Label    = $rule.Label
                Skill    = $sk
                Tier     = $tier
                Location = $location
            }
        }
    }

    # Проверка .spec (PyInstaller)
    if (@($rootFiles | Where-Object { $_ -like '*.spec' }).Count -gt 0) {
        $sk = 'pyinstaller-windows-packager'
        $tier = if ($activeLocal -contains $sk) { 'active-local' } elseif ($activeGlobal -contains $sk) { 'active-global' } elseif ($archived -contains $sk) { 'archive' } else { 'missing' }
        $loc = if ($tier -eq 'archive') { Join-Path $ArchiveDir $sk } elseif ($tier -eq 'active-local') { Join-Path $localSkillsDir $sk } else { Join-Path $GlobalDir $sk }
        $detected += [pscustomobject]@{ Label = 'PyInstaller'; Skill = $sk; Tier = $tier; Location = $loc }
    }

    # Проверка порога кристаллизации по базе ошибок
    $incCount = 0
    $ef1 = Join-Path $TargetProject "docs\ERRORS_AND_FAILURES.md"
    $ef2 = Join-Path $TargetProject "ERRORS_AND_FAILURES.md"
    $ef = if (Test-Path -LiteralPath $ef1) { $ef1 } elseif (Test-Path -LiteralPath $ef2) { $ef2 } else { $null }
    if ($ef) {
        try {
            $efText = [System.IO.File]::ReadAllText($ef, [System.Text.Encoding]::UTF8)
            $incCount = ([regex]::Matches($efText, '### \[Инцидент ')).Count
        } catch {}
    }

    return [pscustomobject]@{
        Detected      = $detected
        LocalSkills   = $activeLocal
        IncidentCount = $incCount
        NeedLocal     = ($incCount -ge 3 -and $activeLocal.Count -eq 0)
    }
}

if ($Skills) {
    Write-Host "`n=== [Project Guardian] Анамнез стека и подбор скиллов (Doctor -Skills) ===" -ForegroundColor Cyan
    Write-Host "Проект: $ProjectPath`n"
    $an = Get-SkillAnamnesis -TargetProject $ProjectPath -GlobalDir $GlobalSkillsDir -ArchiveDir $ArchiveSkillsDir

    if ($an.LocalSkills.Count -gt 0) {
        Write-Host "  [OK]   Проектные скиллы (.agents/skills/) -> $($an.LocalSkills -join ', ')" -ForegroundColor Green
    } else {
        Write-Host "  [INFO] Проектные скиллы (.agents/skills/) -> пока отсутствуют" -ForegroundColor Gray
    }

    if ($an.Detected.Count -eq 0) {
        Write-Host "  [INFO] Маркеры типовых стеков в корне не обнаружены (зафиксируйте стек в PROJECT_STATE.md)." -ForegroundColor Gray
    } else {
        foreach ($d in $an.Detected) {
            switch ($d.Tier) {
                'active-local'  { Write-Host "  [OK]   $($d.Label) -> '$($d.Skill)' активен локально (.agents/skills/)" -ForegroundColor Green }
                'active-global' { Write-Host "  [OK]   $($d.Label) -> '$($d.Skill)' уже активен глобально" -ForegroundColor Green }
                'archive'       {
                    Write-Host "  [WARN] $($d.Label) -> '$($d.Skill)' найден в архиве (skills-archive)" -ForegroundColor Yellow
                    Write-Host "         Подтянуть в проект: guardian.ps1 install -SkillName $($d.Skill) -Migrate -SourceDir `"$($d.Location)`" -ProjectPath `"$ProjectPath`"" -ForegroundColor Gray
                }
                'missing'       {
                    Write-Host "  [INFO] $($d.Label) -> '$($d.Skill)' не установлен локально" -ForegroundColor Cyan
                    Write-Host "         Установить в проект: guardian.ps1 install -SkillName $($d.Skill) -Project -ProjectPath `"$ProjectPath`" (если нет в каталоге — фиксируйте стек в PROJECT_STATE.md)" -ForegroundColor Gray
                }
            }
        }
    }

    if ($an.NeedLocal) {
        Write-Host "`n  [SKILL-HINT] В ERRORS_AND_FAILURES.md уже $($an.IncidentCount) инцидентов, а проектного скилла в .agents/skills/ нет." -ForegroundColor Magenta
        Write-Host "               Рекомендуется кристаллизовать повторяющиеся правила в .agents/skills/<domain>/SKILL.md" -ForegroundColor Gray
    }
    Write-Host ""
    exit 0
}

Write-Host "`n=== [Project Guardian] Диагностика Окружения и Проекта (Doctor) ===" -ForegroundColor Cyan
Write-Host "Проект: $ProjectPath`n"

$allOk = $true

function Report-Item {
    param(
        [string]$Title,
        [string]$Status, # "OK", "WARN", "FAIL"
        [string]$Details
    )
    switch ($Status) {
        "OK"   { Write-Host "  [OK]   " -ForegroundColor Green -NoNewline }
        "WARN" { Write-Host "  [WARN] " -ForegroundColor Yellow -NoNewline }
        "FAIL" { Write-Host "  [FAIL] " -ForegroundColor Red -NoNewline }
    }
    Write-Host "$Title" -ForegroundColor White -NoNewline
    if ($Details) {
        Write-Host " -> $Details" -ForegroundColor Gray
    } else {
        Write-Host ""
    }
}

# 1. Проверка системных инструментов
Write-Host "1. Системные инструменты и рантаймы:" -ForegroundColor Cyan

try {
    $gitVer = (& git --version 2>$null)
    if ($gitVer) { Report-Item "Git" "OK" $gitVer.Trim() }
    else { Report-Item "Git" "FAIL" "Не найден в PATH"; $script:allOk = $false }
} catch { Report-Item "Git" "FAIL" "Ошибка вызова"; $script:allOk = $false }

$gitBashPath = "C:\Program Files\Git\bin\bash.exe"
if (Test-Path -LiteralPath $gitBashPath) {
    Report-Item "Git Bash" "OK" $gitBashPath
} else {
    Report-Item "Git Bash" "WARN" "Не найден по стандартному пути $gitBashPath"
}

try {
    $pyVer = (& python --version 2>&1)
    if ($LASTEXITCODE -eq 0 -and $pyVer) { Report-Item "Python" "OK" $pyVer.Trim() }
    else { Report-Item "Python" "WARN" "Не обнаружен в PATH" }
} catch { Report-Item "Python" "WARN" "Не обнаружен в PATH" }

try {
    $nodeVer = (& node --version 2>$null)
    if ($nodeVer) { Report-Item "Node.js" "OK" $nodeVer.Trim() }
    else { Report-Item "Node.js" "WARN" "Не обнаружен в PATH" }
} catch { Report-Item "Node.js" "WARN" "Не обнаружен" }

try {
    $uvVer = (& uv --version 2>$null)
    if ($uvVer) { Report-Item "uv package manager" "OK" $uvVer.Trim() }
} catch {}

try {
    $pytestVer = (& python -m pytest --version 2>&1)
    if ($LASTEXITCODE -eq 0 -and $pytestVer) { Report-Item "pytest runner" "OK" ($pytestVer -join " ").Trim() }
    else { Report-Item "pytest runner" "WARN" "Не установлен (auto-ensure в run-tests.ps1 установит при запуске)" }
} catch { Report-Item "pytest runner" "WARN" "Не обнаружен" }

# 2. Состояние Git-репозитория
Write-Host "`n2. Состояние Git репозитория:" -ForegroundColor Cyan
$isGit = $false
try {
    $gitCheck = & git -C $ProjectPath rev-parse --is-inside-work-tree 2>$null
    if ($LASTEXITCODE -eq 0 -and $gitCheck -and $gitCheck.Trim() -eq "true") {
        $isGit = $true
    }
} catch { $isGit = $false }

if ($isGit) {
    $branch = (& git -C $ProjectPath rev-parse --abbrev-ref HEAD 2>$null).Trim()
    Report-Item "Git репозиторий" "OK" "Текущая ветка: $branch"

    $remotes = (& git -C $ProjectPath remote -v 2>$null)
    if ($remotes) {
        $originUrl = (& git -C $ProjectPath remote get-url origin 2>$null)
        Report-Item "Git Remote (origin)" "OK" $originUrl

        try {
            $counts = (& git -C $ProjectPath rev-list --left-right --count "HEAD...origin/$branch" 2>$null)
            if ($counts) {
                $ahead, $behind = $counts.Trim().Split("`t")
                if ([int]$ahead -eq 0 -and [int]$behind -eq 0) {
                    Report-Item "Синхронизация" "OK" "Ветка полностью синхронизирована с origin"
                } else {
                    Report-Item "Синхронизация" "WARN" "Локально впереди: $ahead, отстает: $behind"
                }
            }
        } catch {}
    } else {
        Report-Item "Git Remote" "WARN" "Удаленный репозиторий не настроен"
    }

    $statusPorcelain = (& git -C $ProjectPath status --porcelain 2>$null)
    if ($statusPorcelain) {
        $changedCount = ($statusPorcelain | Measure-Object).Count
        Report-Item "Рабочее дерево" "WARN" "Есть незакоммиченные файлы: $changedCount"
    } else {
        Report-Item "Рабочее дерево" "OK" "Чистое, все изменения закоммичены"
    }
} else {
    Report-Item "Git репозиторий" "WARN" "Папка не является git-репозиторием"
}

# 3. Состояние Project Guardian компонентов
Write-Host "`n3. Компоненты Project Guardian:" -ForegroundColor Cyan

$stateFile = Join-Path $ProjectPath "PROJECT_STATE.md"
if (Test-Path -LiteralPath $stateFile) {
    $mtime = (Get-Item -LiteralPath $stateFile).LastWriteTime.ToString("yyyy-MM-dd HH:mm")
    Report-Item "Память проекта (PROJECT_STATE.md)" "OK" "Обновлен: $mtime"
} else {
    Report-Item "Память проекта (PROJECT_STATE.md)" "WARN" "Файл памяти отсутствует"
}

# База ошибок (docs/ERRORS_AND_FAILURES.md)
$errFile = Join-Path $ProjectPath "docs\ERRORS_AND_FAILURES.md"
if (-not (Test-Path -LiteralPath $errFile)) {
    $errFile = Join-Path $ProjectPath "ERRORS_AND_FAILURES.md"
}
if (Test-Path -LiteralPath $errFile) {
    $errText = [System.IO.File]::ReadAllText($errFile, [System.Text.Encoding]::UTF8)
    $incCount = ([regex]::Matches($errText, '### \[Инцидент ')).Count
    Report-Item "База ошибок (ERRORS_AND_FAILURES.md)" "OK" "Зафиксировано инцидентов: $incCount"
} else {
    Report-Item "База ошибок (ERRORS_AND_FAILURES.md)" "WARN" "Файл отсутствует (создается через record-failure.ps1)"
}

# Рекомендации (AGENT_RECOMMENDATIONS.md)
$recFile = Join-Path $ProjectPath "AGENT_RECOMMENDATIONS.md"
if (Test-Path -LiteralPath $recFile) {
    $recText = [System.IO.File]::ReadAllText($recFile, [System.Text.Encoding]::UTF8)
    $openRecs = ([regex]::Matches($recText, '\[ \]\s*ТРЕБУЕТ ВНЕДРЕНИЯ')).Count
    $doneRecs = ([regex]::Matches($recText, '\[x\]\s*ВЫПОЛНЕНО')).Count
    if ($doneRecs -gt 0) {
        Report-Item "Рекомендации (AGENT_RECOMMENDATIONS.md)" "FAIL" "Неархивированных [x]: $doneRecs, открытых [ ]: $openRecs (перенесите [x] в docs/APPLIED_RECOMMENDATIONS.md)"
        $script:allOk = $false
    } elseif ($openRecs -gt 0) {
        Report-Item "Рекомендации (AGENT_RECOMMENDATIONS.md)" "WARN" "Открытых задач [ ] ТРЕБУЕТ ВНЕДРЕНИЯ: $openRecs"
    } else {
        Report-Item "Рекомендации (AGENT_RECOMMENDATIONS.md)" "OK" "Все рекомендации обработаны"
    }
} else {
    Report-Item "Рекомендации (AGENT_RECOMMENDATIONS.md)" "OK" "Открытых входящих рекомендаций нет"
}

$subProjects = @(Get-ChildItem -LiteralPath $ProjectPath -Directory -ErrorAction SilentlyContinue | Where-Object {
    $_.Name -notmatch '^(\.git|\.backups|node_modules|\.venv|venv|scratch|graphify-out)$' -and
    (Test-Path -LiteralPath (Join-Path $_.FullName "PROJECT_STATE.md"))
})
if ($subProjects.Count -gt 0) {
    Report-Item "Составной воркспейс" "OK" "Обнаружены подпроекты ($($subProjects.Count)): $($subProjects.Name -join ', ')"
}

$anamnesis = Get-SkillAnamnesis -TargetProject $ProjectPath -GlobalDir $GlobalSkillsDir -ArchiveDir $ArchiveSkillsDir
$archMatches = @($anamnesis.Detected | Where-Object { $_.Tier -eq 'archive' })
$missMatches = @($anamnesis.Detected | Where-Object { $_.Tier -eq 'missing' })
if ($archMatches.Count -gt 0 -or $missMatches.Count -gt 0 -or $anamnesis.NeedLocal) {
    $parts = @()
    if ($archMatches.Count -gt 0) { $parts += "в архиве: $(($archMatches | ForEach-Object { $_.Skill }) -join ', ')" }
    if ($missMatches.Count -gt 0) { $parts += "не установлены: $(($missMatches | ForEach-Object { $_.Skill }) -join ', ')" }
    if ($anamnesis.NeedLocal)     { $parts += "$($anamnesis.IncidentCount) сбоев без локального скилла" }
    Report-Item "Анамнез скиллов" "WARN" (($parts -join '; ') + " (детали: guardian.ps1 doc -Skills)")
} elseif ($anamnesis.Detected.Count -gt 0 -or $anamnesis.LocalSkills.Count -gt 0) {
    Report-Item "Анамнез скиллов" "OK" "Стек покрыт активными скиллами (локальных: $($anamnesis.LocalSkills.Count))"
}

$backupDir = Join-Path $ProjectPath ".backups"
if (Test-Path -LiteralPath $backupDir) {
    $cps = Get-ChildItem -LiteralPath $backupDir -Directory -ErrorAction SilentlyContinue
    $totalBackups = ($cps | Measure-Object).Count
    $releases = ($cps | Where-Object { $_.Name -like "*release*" -or $_.Name -like "firmware_success_*" } | Measure-Object).Count
    Report-Item "Резервные копии (.backups/)" "OK" "Всего: $totalBackups (из них релизов/прошивок: $releases)"
} else {
    Report-Item "Резервные копии (.backups/)" "WARN" "Папка еще не создана"
}

$graphifyDir = Join-Path $ProjectPath "graphify-out"
if (Test-Path -LiteralPath $graphifyDir) {
    $graphJson = Join-Path $graphifyDir "graph.json"
    if (Test-Path -LiteralPath $graphJson) {
        $gmtime = (Get-Item -LiteralPath $graphJson).LastWriteTime.ToString("yyyy-MM-dd HH:mm")
        Report-Item "Граф знаний (graphify)" "OK" "Граф построен ($gmtime)"
    } else {
        Report-Item "Граф знаний (graphify)" "WARN" "Папка есть, но graph.json не найден"
    }
} else {
    Report-Item "Граф знаний (graphify)" "WARN" "Папка graphify-out/ не найдена (создастся автоматически при checkpoint.ps1)"
}

# Security Gate
$secGateScript = Join-Path $PSScriptRoot "security-gate.ps1"
if (Test-Path -LiteralPath $secGateScript) {
    Write-Host "`n4. Экспресс-проверка Security Gate:" -ForegroundColor Cyan
    try {
        & $secGateScript -ProjectPath $ProjectPath
        if ($LASTEXITCODE -eq 0) {
            Report-Item "Security Gate" "OK" "Все проверки безопасности пройдены"
        } else {
            Report-Item "Security Gate" "FAIL" "Обнаружены проблемы безопасности!"
            $script:allOk = $false
        }
    } catch {
        Report-Item "Security Gate" "WARN" "Ошибка при выполнении security-gate: $_"
    }
}

Write-Host ("`n" + ("=" * 60))
if ($allOk) {
    Write-Host "ИТОГ: Проект в отличном состоянии, блокеров нет. Готов к работе!" -ForegroundColor Green
} else {
    Write-Host "ИТОГ: Обнаружены предупреждения или ошибки. Проверьте вывод выше." -ForegroundColor Yellow
}
Write-Host ""
