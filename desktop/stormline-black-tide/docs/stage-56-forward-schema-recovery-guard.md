# Stage 56 / v0.2.23: Forward-Schema Save Recovery Guard

## Scope and result contract

`src/expedition_store.gd` checks primary raw bytes inside the actual `restore_backup()` operation, after the existing observation/CAS and valid-primary checks and before archive, staging or replacement writes. Recognition requires strict UTF-8 JSON with an object root, `format="stormline-expedition"`, dictionary `state`, and a finite numeric integral `version` greater than supported `Store.VERSION` (still **1**). Additional envelope fields are conservatively allowed for this refusal only. Future state fields are not validated as v1, interpreted or migrated.

Refusal keeps the established failure dictionary (`ok=false`, empty `state`, `exists=true`, `conflict=false`, normal `backup_available` and a clear message), adding only `reason="primary_newer_schema"` on this branch. Other results and ordinary loading retain their established shapes/messages. A changed primary still produces the established CAS conflict first. Repeated calls and a fresh store calling recovery without `load_state()` refuse before writes; primary, backup and prior recovery artifacts retain exact bytes and file inventory.

Recognition covers future JSON larger than the 98,304-byte accepted-save limit but within the existing 1 MiB recovery-read limit. Larger/unreadable primaries retain the existing bounded refusal. Booleans, strings, fractions, null/missing versions, wrong/missing format, non-object roots, missing/non-dictionary state, malformed JSON and invalid UTF-8 do not qualify for this reason; existing validation and explicit corrupt-primary recovery rules still apply. Integral JSON `2.0` and large finite integral versions qualify. This does not introduce a supported save format or migration.

## Compatibility and preservation

Changes are limited to recovery recognition, additions to `tests/expedition_store_test.gd`, version text and current-stage documentation. All 260 original store-test lines, assertions and functions remain in order; every other existing test is byte-identical. All **59** suite registrations retain their order and corresponding test files. No suite is added, skipped or removed. Regression tooling and Python tests are unchanged, so Python tool tests were not rerun.

The v1 encoder/reader/validator, state rules, backup creation, archive verification/obstruction handling, restore readback, interrupted recovery and CAS rechecks are unchanged. CAS remains a byte-observation safeguard, not a cross-process atomic lock. No persistent field/version, gameplay simulation, scoring, economy, damage control, voyage/reference data, records, sidecar or UI change is introduced. Quickplay retains exactly three contracts. `project.godot` and README identify **0.2.23 / Stage 56**. Historical documents are unchanged; the old task plan remains an exact byte prefix.

## Validation actually executed

Official **Godot 4.3.stable.official.77dcf97d8**, headless/Dummy, exactly the two existing relevant script entries, invoked once through selected-suite tooling:

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite expedition_store --suite expedition_state --evidence-dir /tmp/stormline-stage56-qa
```

| Executed suite | Measured assertions | Failures | Engine diagnostics |
| --- | ---: | ---: | ---: |
| expedition_state | 379 | 0 | 0 |
| expedition_store | 189 | 0 | 0 |
| Focused total | **568** | **0** | **0** |

The store counter measured **64 original assertions plus 125 new assertions** in the same execution. New coverage includes:

- An otherwise valid v1 state in a newer-version primary beside a real v1 backup; incompatible future payloads; extra envelope fields; integral float/large versions; and an oversized future envelope.
- Three attempts per future fixture, including a fresh store without load; byte-preserved primary/backup/prior artifacts; no new files; and ordinary save refusal.
- Same-size future-primary digest conflicts and corrupt-to-future external replacement, retaining the original CAS conflict precedence.
- 21 invalid/classification fixtures restored through real v1 recovery with exact archived bytes, followed by supported valid-v1 rollback refusal.

All pre-existing UTF-8, oversized/capped recovery, archive obstruction, write failure, revision/byte-CAS and interrupted/restart assertions execute unchanged. State tests remain rule fixtures, not natural driving or desktop playtesting.

Evidence is `/tmp/stormline-stage56-qa/summary.json`, captured suite output in `expedition_state.txt` / `expedition_store.txt`, explicit engine logs in `engine/*.txt`, and an isolated user profile in the same evidence directory. The runner reports `passed=true`, `sources_unchanged=true`, empty unexpected-player/score lists, zero diagnostics and both exits zero. Logs are outside the workspace. The pre-edit preservation baseline and final diff/audit evidence are under `/tmp/stormline-stage56-audit/`.

## Assertion ratchet and remaining validation

The commander's supplied full-QA floor is **90,826**. Existing tests/functions and registered suites are preserved; **125 additional assertions were actually measured**, giving a preservation-derived integration floor of **90,951**. This is **not a measured full-suite total**. The measured total here is **568**. Full/default regression was explicitly prohibited and was not run; integration must measure all registered suites at or above this floor without weakening prior coverage.

Independent headless editor import, other registered suites, Python tool tests (tools unchanged), GUI/desktop client, desktop rendering/input acceptance, human playtesting, resource/PCK probes, exports, EXE/ZIP, binary publication, web builds/deployment and remote synchronization/readback were not run. No Git command or parent-directory access was used. Modified/added text is UTF-8 LF without invisible format/watermark characters. This records focused persistence verification and does not claim full-suite success, a binary release or overall game completion.
