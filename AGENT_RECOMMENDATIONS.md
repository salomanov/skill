# Рекомендации для Project Guardian (`E:\Projects\Skill`)

## [ ] Проверка битых `file:///`-ссылок и путей к скриптам в `probe` / `security-gate.ps1`

- **Источник**: `E:\Projects\Router_Workspace` (16.12.2026, аудит проектного скилла `.agents/skills/router-ops/`).
- **Проблема**: После переноса скилла `router-ops` из глобальной папки `~/.gemini/config/skills/router-ops/` в проектную `.agents/skills/router-ops/` обе проверки (`guardian.ps1 probe` и `guardian.ps1 gate`) вернули `PASSED`, хотя в `SKILL.md` оставалась **61 битая/устаревшая ссылка** на удалённый глобальный путь `C:\Users\Salomanov\.gemini\config\skills\router-ops\...` (включая команды запуска `safe-ssh-exec.ps1`, `router-health.ps1`, `status-all.ps1` и все `file:///` ссылки на `references/*.md`).
- **Что добавить**:
  1. В `probe-skill.ps1` (и опционально в `security-gate.ps1` при проверке каталога скилла):
     - Парсить все `file:///...` ссылки в `SKILL.md` и `references/*.md` и проверять существование целевого файла (`Test-Path -LiteralPath`), выдавая ошибку/предупреждение при битом пути.
     - Проверять наличие ссылок на удалённые глобальные пути `.gemini/config/skills/<skill-name>` внутри проектного скилла (`.agents/skills/<skill-name>`), когда сам скилл уже лежит локально, а в глобальной папке его нет.
  2. При переносе/установке скилла в проект (`install-skill.ps1 -Project` или скрипт миграции) автоматически предупреждать или переписывать внутренние абсолютные пути на новый каталог скилла.
- **Верификация**:
  - Запустить `.\guardian.ps1 probe -SkillPath "e:\Projects\Router_Workspace\.agents\skills\router-ops"` (должен пройти с 0 битых ссылок) и юнит-тест на фиктивный `SKILL.md` с битой ссылкой `file:///C:/nonexistent/file.md` (должен упасть с понятным сообщением).
  - Прогнать `.\guardian.ps1 test` и `.\guardian.ps1 gate` в `E:\Projects\Skill`.
