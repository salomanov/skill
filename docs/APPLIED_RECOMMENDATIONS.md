# Архив выполненных рекомендаций (Applied Recommendations Archive)

Данный файл хранит историю внедренных межпроектных рекомендаций, разгружая активный файл `AGENT_RECOMMENDATIONS.md`.

---

## [2026-11-12] Регламент жизненного цикла `AGENT_RECOMMENDATIONS.md` (Архивация и очистка)
- **Источник**: Проект «Router_Workspace» (диалог `6dff03e2-0913-483a-a1af-a5c0daa95304`).
- **Симптом**: Накопление устаревших и уже выполненных рекомендаций в `AGENT_RECOMMENDATIONS.md` приводило к тому, что новые сессии агентов повторно анализировали закрытые задачи и тратили драгоценный контекст.
- **Внедрение**:
  1. В раздел 13 `SKILL.md` добавлен регламент жизненного цикла рекомендаций:
     - Обязательная маркировка статуса каждого пункта: `[ ] ТРЕБУЕТ ВНЕДРЕНИЯ` или `[x] ВЫПОЛНЕНО (ГГГГ-ММ-ДД)`.
     - Частично выполненные пункты помечаются датой и кратким отчётом.
     - Полностью закрытые пункты переносятся в `docs/APPLIED_RECOMMENDATIONS.md`.
  2. В `PROJECT_STATE.md` зафиксирована поддержка регламента.
  3. В `v1.8.0` добавлена исполняемая проверка `REC-001` в `security-gate.ps1` и скрипт `scripts/add-recommendation.ps1`.
- **Верификация**: Пройдена проверка `security-gate.ps1`.

---

## [2026-11-20] Именованные сырые строки в C++ (`R"rawhtml(...)rawhtml"`) при встраивании HTML/JS в Web UI
- **Источник**: Проект «Ночник» (ESP8266 + SettingsGyver), файл `src/web_ui.cpp`.
- **Симптом**: Стандартный синтаксис `R"( ... )"` преждевременно закрывается первой встреченной конструкцией `)"` в JS-коде (`onclick="myFunc()"`), вызывая каскадный сбой компиляции GCC.
- **Внедрение**: Закреплено в `SKILL.md` (Раздел 10.13) как обязательное правило для всех C/C++ прошивок с встроенным Web UI.
- **Верификация**: Закреплено в `SKILL.md`, пройдена проверка `security-gate.ps1`.

---

## [2026-11-20] Безопасный поиск подстрок JSON в C++ без экранирования кавычек
- **Источник**: Проект «Ночник», файлы `src/main.cpp`, `src/mqtt_manager.h`.
- **Симптом**: Конструкции вида `str.indexOf("\"Key\":")` при обработке скриптами превращаются в `""Key":`, вызывая ошибку GCC `unable to find string literal operator 'operator""Key'`.
- **Внедрение**: Закреплено в `SKILL.md` (Раздел 10.13) — использовать `str.indexOf("Key")` или `R"raw("Key":)raw"`.
- **Верификация**: Закреплено в `SKILL.md`, пройдена проверка `security-gate.ps1`.

---

## [2026-11-22] Анти-флаппинг вотчдога Usque в S99usque (Перенаправлено в `router-ops`)
- **Источник**: Проект «Router_Workspace» (дата: 2026-11-21 22:11).
- **Симптом**: Рекомендация по скрипту службы `/opt/etc/init.d/S99usque` ошибочно поступила в ядро Project Guardian (`Skill`) из-за неселективного флага `-ToSkill` и дефолта в `add-recommendation.ps1`.
- **Внедрение**: Перенаправлена в предметный скилл `router-ops` (`E:\Projects\Router_Workspace\skills\router-ops\AGENT_RECOMMENDATIONS.md`). В `Project Guardian` (v2.0.1) внедрена селективная маршрутизация (`-Skill <Name>`) и запрет слепого сброса при отсутствии адресата.
- **Верификация**: Задача зафиксирована в `router-ops`, в `Skill` файл `AGENT_RECOMMENDATIONS.md` очищен, Security Gate пройден.

---

## [2026-12-16] Проверка битых `file:///`-ссылок и устаревших глобальных путей в `probe-skill.ps1` / `security-gate.ps1` / `install-skill.ps1`
- **Источник**: `E:\Projects\Router_Workspace` (16.12.2026, аудит проектного скилла `.agents/skills/router-ops/`).
- **Симптом**: После переноса скилла `router-ops` из `~/.gemini/config/skills/router-ops/` в проектный `.agents/skills/router-ops/` команды `guardian.ps1 probe` и `guardian.ps1 gate` возвращали `PASSED`, несмотря на 61 битую/устаревшую ссылку на удалённый глобальный путь.
- **Внедрение** (`v2.5.1`):
  1. В `scripts/probe-skill.ps1` добавлен поиск в `.agents/skills/<SkillName>`, валидация `file:///`-ссылок в `SKILL.md` и `references/*.md` (нормализация URI, `#`-якоря, `%20`, `Test-Path -LiteralPath`) и детекция устаревших глобальных путей `.gemini/config/skills/<skill-name>`.
  2. В `scripts/security-gate.ps1` внедрены правила `SKL-001` (битые `file://`-ссылки в доках скилла) и `SKL-002` (устаревшие глобальные пути внутри `.agents/skills/<name>/`) с поддержкой строгого `.security-gate-allow`.
  3. В `scripts/install-skill.ps1` добавлен флаг `-Migrate` и автопереписывание внутренних глобальных путей/URI на `.agents/skills/<name>` до Probe Gate с сохранением UTF-8 BOM.
- **Верификация**: `guardian.ps1 probe -SkillPath "e:\Projects\Router_Workspace\.agents\skills\router-ops"` (`PASSED`), `guardian.ps1 test` (`42/42 PASSED`), `guardian.ps1 gate` (`PASSED`), `guardian.ps1 harness` (`PASSED`).
