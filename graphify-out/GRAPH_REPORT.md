# Graph Report - Skill  (2026-12-16)

## Corpus Check
- 23 files · ~36,790 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 3 file(s) not represented in the graph (top: (none) 3)

## Summary
- 160 nodes · 243 edges · 41 communities (4 shown, 37 thin omitted)
- Extraction: 100% EXTRACTED · 0% INFERRED · 0% AMBIGUOUS · INFERRED: 1 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `9a5b7c86`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- test_probe_detects_broken_file_uri
- send-email.py
- security-gate.ps1
- test_harness_detects_version_drift
- make_project
- test_repo_allowlist_uses_strict_format
- test_guardian.py
- session-guard.ps1
- test_install_skill_calls_probe_gate
- make_transcript
- test_install_skill_project_scope_uses_agents_skills_dir
- test_step_counter_silent_when_session_unknown
- test_harness_reports_blockers
- test_harness_detects_broken_guardian_tool
- test_harness_detects_broken_script_syntax
- test_root_facade_is_thin_shim
- test_prepare_handoff_creates_handoff_doc
- test_prepare_handoff_auto_creates_conversation_via_api
- test_prepare_handoff_api_failure_falls_back_gracefully
- test_probe_accepts_valid_file_uri_with_spaces_brackets_and_fragment
- test_probe_detects_stale_global_path_in_project_skill
- test_probe_skill_name_finds_project_scoped_skill
- test_doctor_skills_anamnesis_classifies_active_archive_and_missing
- test_record_failure_emits_crystallization_hint_at_threshold
- test_record_failure_suppresses_hint_when_local_skill_exists

## God Nodes (most connected - your core abstractions)
1. `run_ps()` - 47 edges
2. `make_project()` - 14 edges
3. `secret_line()` - 6 edges
4. `make_transcript()` - 6 edges
5. `test_prepare_handoff_creates_handoff_doc()` - 6 edges
6. `get_dialog_title()` - 6 edges
7. `set_dialog_title()` - 6 edges
8. `write_bom()` - 5 edges
9. `test_gate_detects_test_path_without_literalpath()` - 5 edges
10. `test_gate_allowlist_strict_entry_is_narrow()` - 5 edges

## Surprising Connections (you probably didn't know these)
- `run_ps()` --references--> `Path`  [EXTRACTED]
  tests/test_guardian.py →   _Bridges community 18 → community 6_
- `test_doctor_skills_anamnesis_classifies_active_archive_and_missing()` --calls--> `run_ps()`  [EXTRACTED]
  tests/test_guardian.py → tests/test_guardian.py  _Bridges community 18 → community 38_
- `test_harness_detects_broken_guardian_tool()` --calls--> `run_ps()`  [EXTRACTED]
  tests/test_guardian.py → tests/test_guardian.py  _Bridges community 18 → community 29_
- `test_harness_detects_broken_script_syntax()` --calls--> `run_ps()`  [EXTRACTED]
  tests/test_guardian.py → tests/test_guardian.py  _Bridges community 18 → community 30_
- `test_harness_detects_version_drift()` --calls--> `run_ps()`  [EXTRACTED]
  tests/test_guardian.py → tests/test_guardian.py  _Bridges community 18 → community 3_

## Import Cycles
- None detected.

## Communities (41 total, 37 thin omitted)

### Community 1 - "send-email.py"
Cohesion: 0.14
Nodes (10): clean_title(), get_dialog_title(), is_generic_title(), main(), match_workspace(), normalize_uri_path(), set_dialog_title(), load_config() (+2 more)

### Community 6 - "make_project"
Cohesion: 0.09
Nodes (15): make_project(), secret_line(), test_gate_accepts_test_path_with_literalpath(), test_gate_allowlist_legacy_entry_warns(), test_gate_allowlist_strict_entry_excuses_target_line(), test_gate_allowlist_strict_entry_is_narrow(), test_gate_detects_planted_secret(), test_gate_detects_ps1_without_bom() (+7 more)

### Community 18 - "test_guardian.py"
Cohesion: 0.23
Nodes (12): run_ps(), test_checkpoint_and_rollback_roundtrip(), test_gate_detects_curl_pipe_sh(), test_gate_passes_on_this_repo(), test_guardian_harness_audit(), test_guardian_no_args(), test_guardian_probe_invalid_dir(), test_guardian_probe_self() (+4 more)

### Community 25 - "make_transcript"
Cohesion: 0.50
Nodes (4): make_transcript(), test_step_counter_counts_steps_not_lines(), test_step_counter_threshold_exit_code(), test_steps_via_facade()

## Knowledge Gaps
- **37 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `run_ps()` connect `test_guardian.py` to `test_probe_detects_broken_file_uri`, `test_harness_detects_version_drift`, `make_project`, `make_transcript`, `test_install_skill_project_scope_uses_agents_skills_dir`, `test_step_counter_silent_when_session_unknown`, `test_harness_reports_blockers`, `test_harness_detects_broken_guardian_tool`, `test_harness_detects_broken_script_syntax`, `test_root_facade_is_thin_shim`, `test_prepare_handoff_creates_handoff_doc`, `test_prepare_handoff_auto_creates_conversation_via_api`, `test_prepare_handoff_api_failure_falls_back_gracefully`, `test_probe_accepts_valid_file_uri_with_spaces_brackets_and_fragment`, `test_probe_detects_stale_global_path_in_project_skill`, `test_probe_skill_name_finds_project_scoped_skill`, `test_doctor_skills_anamnesis_classifies_active_archive_and_missing`, `test_record_failure_emits_crystallization_hint_at_threshold`, `test_record_failure_suppresses_hint_when_local_skill_exists`?**
  _High betweenness centrality (0.127) - this node is a cross-community bridge._
- **Should `send-email.py` be split into smaller, more focused modules?**
  _Cohesion score 0.14245014245014245 - nodes in this community are weakly interconnected._
- **Why does `test_prepare_handoff_creates_handoff_doc()` connect `test_prepare_handoff_creates_handoff_doc` to `test_guardian.py`?**
  _High betweenness centrality (0.037) - this node is a cross-community bridge._
- **Should `make_project` be split into smaller, more focused modules?**
  _Cohesion score 0.09230769230769231 - nodes in this community are weakly interconnected._
- **Why does `test_prepare_handoff_auto_creates_conversation_via_api()` connect `test_prepare_handoff_auto_creates_conversation_via_api` to `test_guardian.py`?**
  _High betweenness centrality (0.028) - this node is a cross-community bridge._