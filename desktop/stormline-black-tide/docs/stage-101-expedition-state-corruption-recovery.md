# Stage 101 / v0.2.64: Expedition State Corruption Recovery Hardening

Mode: feature. Production changes are confined to additions in src/expedition_state.gd. The project version is 0.2.64. Existing campaign rules, Store load/save implementations, quickplay contracts and the v1 save schema are unchanged.

## Explicit recovery behavior

Create a State instance and call recover_from_corruption(state_path: String) -> Dictionary. This opt-in entry point returns the recovered campaign dictionary directly, rather than a Store result wrapper. Existing application loading does not automatically invoke it.

Schema classification runs through the existing Store preview before archive or replacement. The supplied schema-classification.json fixtures are generated at runtime by tests/expedition_store_test.gd; no static JSON fixtures were supplied. The new suite exercises all 21 existing classification inputs, plus empty bytes, malformed UTF-8 and invalid v1 state fields, for both legacy and explicitly damage-enabled campaigns.

Recovery delegates bounded reads, archive preservation, preview quotes, byte-CAS checks and replacement verification to the existing Store. A corrupt supported primary can be restored only after its bytes have been preserved and verified. An oversized archive obstruction, an unreadable primary above the recovery cap, a recognizable newer schema, or an unavailable/obstructed backup remains a refusal. Valid primary progress is retained even when its backup is obstructed. No new save fields or repair heuristics are introduced.

A valid or restored active campaign uses the existing recover_interrupted action and existing save_state call. Only a successfully saved dock state becomes a successful recovery result. This preserves the one-time hull/battery/pressure and optional damage-control penalties, launch costs, history and revision rules. Failed state actions or saves use the fallback instead of reporting unsaved state as recovered. Repeated recovery of the saved dock state does not apply another penalty.

Each State instance retains one deeply detached last-good result from a successful call, scoped to its normalized explicit path. Switching paths discards it. If recovery fails, the method returns a detached copy of that snapshot without persisting the fallback. There is no snapshot before the first success, across instances, or across different paths: failure then returns an empty dictionary and never invents a fresh campaign. An empty path is rejected. Existing ordinary load/save calls do not populate this new snapshot.

Every primary rejection, recovery refusal, interrupted-return attempt and last-good/empty fallback logs an explicit error message to stderr with an Expedition corruption recovery error [reason] prefix. Successful backup restoration also prints a console notice. Expected recovery messages do not use Godot push_error or generate engine diagnostics; the runner's diagnostic policy remains unchanged.

## Focused test evidence

The only Godot test invocation was:

    python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite expedition_store --suite expedition_state_corruption --evidence-dir "$PWD/tools/runtime/stage101-expedition-state-corruption-recovery/focused"

| Executed script | Assertions | Failures | Engine diagnostics | Exit |
| --- | ---: | ---: | ---: | ---: |
| expedition_store (unchanged) | 189 | 0 | 0 | 0 |
| expedition_state_corruption (new) | 886 | 0 | 0 | 0 |

The final focused run executed **1,075 assertions**, including **886 new assertions**, on official Godot 4.3.stable.official.77dcf97d8. Both scripts passed on their first execution. The runner summary was read back with passed=true, full_regression=false, sources_unchanged=true, unexpected_player_files=[] and isolated_profile_score_files=[]. Both scripts used headless/Dummy, explicit engine .txt log paths and the runner's isolated profile. No game scene was instantiated.

New coverage follows the schema-classification, oversized-archive-failure, interrupted, newer-primary and backup-obstructed fixture families. It verifies exact corrupted archives and unchanged backups, deterministic retries, recovery-size boundaries including exactly 1 MiB, blocked archive recovery after unblocking, active-backup interrupted return, failed interrupted saves, revision-ceiling refusal, future-schema refusal including oversized future data, missing/directory primaries, missing/invalid/directory backups, nested result detachment, per-instance/path isolation and no disk changes on fallback.

## Assertion ratchet and preservation

The supplied Stage 101 minimum/baseline is **218,969 assertions**. All existing test files and all prior registered suites are preserved unchanged. Adding the 886-assertion suite yields an additive configured total of **219,855 assertions** against that supplied baseline; this is a projection, not a newly executed full-regression count. The actually measured final count in this worker is 1,075. A full run remains external QA under the explicit short-session restriction.

All 138 pre-existing test files retain their initial SHA-256 hashes. Removing only the new registration and its comment reproduces the original runner byte-for-byte; there are 130 unique registered scripts, all present, and 132 configured default checks including import and smoke_tool. The existing State source is preserved with only the new recovery members/methods inserted. Store and other production files are unchanged. Historical docs remain unchanged and task-plan.md retains its original byte prefix. Delivered text is UTF-8 LF without invisible Unicode format/watermark characters.

Local evidence and preservation receipts are under tools/runtime/stage101-expedition-state-corruption-recovery/ and are not source delivery. The six delivered paths are src/expedition_state.gd, tests/expedition_state_corruption_test.gd, tools/regression.py, project.godot, docs/task-plan.md and this document. Existing Store tests generated their normal isolated .testdata fixtures. No .log or .tmp file was written into the workspace.

The full regression, separate editor import, desktop playtest, package export and public synchronization were not performed. There was no GUI client, desktop automation, EXE/ZIP, web build/deployment, Git command, parent-directory access or remote access. The existing byte-CAS safeguard remains a best-effort conflict check, not an atomic cross-process lock.
