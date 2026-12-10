# Stage 57 / v0.2.24: Atomic Terminal Voyage Capture

## Implementation

`Reference.capture(public, records, expected)` now owns the terminal observation. It checks the existing voyage identity, terminal phase, nonnegative expected revision and Observer snapshot rules, then observes the supplied snapshot on a private transaction copy. Only after observation does it inspect pending completion and the required whole-voyage terminal measurement. Invalid snapshots, stale identity/time, absent whole measurements and unsafe distance arithmetic return the established `false` without changing the live observer, serial, identity, candidate, previous reference or selection. A cached terminal timestamp cannot bypass validation of the supplied required fields.

`Segments._fork()` is the narrowly additive internal helper: it copies active measurements, retained records, serial, identity and observation time. The original observation rules, including same-time sample handling, optional energy accounting and FIFO bookkeeping, are unchanged. Capture still applies the existing reference whitelist and optional manual-record filtering. An empty optional manual-record list remains valid; the whole-voyage measurement is required.

Successful capture creates exactly one existing-shaped pending candidate and clears the live whole observer. Promotion still requires the original expected revision, saved revision and matching final settlement history event. Failed promotion preserves both candidate and previous reference. Repeated captures/promotions retain the established `false` result and cannot overwrite the first captured endpoint, advance counters, replace records or repeat persistence.

Main observes ordinary reference samples and delegates the final sample to capture. Review and manual segments keep their original physics-step ordering and terminal precedence. An additive, memory-only `_pending.capture` holds a deep copy of the supplied terminal while capture is rejected. The existing native retry-save action retries that snapshot. This key is erased only after capture succeeds, before Store is called. Failed Store writes retain the original candidate; subsequent Store retries do not recapture or reobserve. Reference promotion remains after successful Store persistence. Scene exit explicitly clears the reference, including when a test retains a handle.

## Preserved contracts and changed files

Public reference/segment method signatures, boolean failure conventions, reference/view/measurement shapes, selection behavior, stop versus clear semantics, pending-save visibility and successful promotion defaults remain intact. There are no new signals, connections, wall-clock inputs, random inputs or persistent fields. The added pending key is not encoded into a save.

Simulation, Catalog, State, Store, Records, Review and replay implementations are byte-identical to the pre-edit baseline. This preserves v1 encoding/loading and opt-in damage behavior, Store/CAS and recovery semantics, economy, damage, energy, score/sidecar rules and all three quickplay contracts. CAS remains an observation safeguard, not an atomic cross-process lock. Atomicity here concerns the reference capture transaction, not an added filesystem transaction or save schema.

Changed files are `src/voyage_reference.gd`, `src/voyage_segments.gd`, `src/main.gd`, `project.godot`, `tools/regression.py`, the two new `tests/stage57_terminal_voyage_capture*_test.gd` scripts, this document and an appended Stage 57 section in `docs/task-plan.md`. Project version is **0.2.24**. All 66 existing test/helper files remain byte-identical. All 59 original registrations retain their order; the two new entries are appended, and all 61 registered script paths exist. Historical documents remain byte-identical; the old task plan is an exact byte prefix.

## Validation actually executed

Official **Godot 4.3.stable.official.77dcf97d8**, headless/Dummy, two targeted script entry points. Each new entry executes its complete original reference suite via inheritance; original tests are neither copied nor changed.

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage57_terminal_voyage_capture --suite stage57_terminal_voyage_capture_app --evidence-dir /tmp/stormline-stage57-final-clifbuxp/verified
python3 -B -X utf8 -m unittest discover -s tools -p test_regression.py -v
```

| Executed entry | Original reference checks included | New checks | Measured total | Failures | Engine diagnostics |
| --- | ---: | ---: | ---: | ---: | ---: |
| stage57_terminal_voyage_capture | 58 | 293 | 351 | 0 | 0 |
| stage57_terminal_voyage_capture_app | 2,595 | 86 | 2,681 | 0 | 0 |
| Godot total | 2,653 | **379** | **3,032** | **0** | **0** |

Python regression-tool tests: **7 tests passed**. These are separate from the Godot assertion counter. The runner reports `passed=true`, `sources_unchanged=true`, `full_regression=false`, both script exits zero and empty unexpected-player/score-file lists. Evidence, explicit engine logs and isolated user profiles are under `/tmp/stormline-stage57-final-clifbuxp/verified/`; no workspace `.log` or `.tmp` evidence files were written.

Pure checks cover success/failure endpoint capture without pre-observation, identity/phase/missing-field rejection, finite/range/time/overflow rejection, complete observer byte preservation, missing required whole measurement, valid retry, cached-terminal validation, pending/completed duplicates, failed persistence-shaped promotion inputs, matching-history/CAS validation, previous-reference retention, reset/reuse and five identical deterministic executions. These are component fixtures, not fabricated State-authorized settlements.

Application additions drive the unchanged Sim through legal Pilot inputs, compare every step to an independent Sim, and reach a real success at **4,616 ticks / 76.933333 s / 189.991407 m**. A reference-boundary fault removes `wind` from the first capture only: no Store write or revision/promotion occurs, and the original snapshot retries via the actual native button. Focus loss freezes the observer and simulation. The real failed-voyage path reaches **9,420 ticks / 157 s / 65.847171 m** with an obstructed backup, then exercises repeated rejected Store writes and successful one-time promotion. Both retain the original finished review/replay; real restart and scene exit clear memory. These are automated headless application journeys, not desktop/human playtests.

The inherited original reference app suite also runs its complete success/failure, byte-CAS conflict, retry, abandonment, restart, readback, legacy-v1 launch, controls and layout coverage. Legacy loading remains explicitly exercised through its unchanged `_legacy()` path; the three-contract key list is additionally asserted in the new application checks.

## Import result and earlier attempts

An independent editor import was attempted with an isolated profile using the existing regression tool's `isolated_environment()` helper:

```sh
/usr/local/bin/godot4 --headless --audio-driver Dummy --path /data/agent-cluster/projects/stormline-autodev/sandboxes/stage-57-1796940256022/cand-0/stormline-black-tide --log-file /tmp/stormline-stage57-import-yyrqrq7p/engine.txt --editor --quit
```

Engine exit was **0**, but the strict diagnostic check failed: `Condition "_sock == -1" is true. Returning: FAILED` and `Condition "err != OK" is true. Returning: ERR_CANT_CREATE` appeared with ERROR and USER ERROR prefixes, giving **4 distinct diagnostic lines** across captured output/engine logs. These are socket/server startup diagnostics in the restricted environment. No SCRIPT ERROR or script parse error was reported. This is **not a clean editor-import pass**. Import evidence and its isolated profile are `/tmp/stormline-stage57-import-yyrqrq7p/`; the summary records the failed diagnostic gate and no unexpected player files. The two actual headless application/unit script runs above remain clean.

The first runner command used `/tmp/stormline-stage57-qa`, which already existed: it stopped at `FileExistsError` before any Godot suite launched and did not overwrite that directory. A fresh evidence directory was then used:

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage57_terminal_voyage_capture --suite stage57_terminal_voyage_capture_app --evidence-dir /tmp/stormline-stage57-atomic-mt7qhosz/verified
```

That first executed run also measured **351 + 2,681 checks, zero failures/diagnostics**. A subsequent review connected rejected-capture retries to the original native retry-save action rather than a direct application-method retry. Only the same two entries were rerun for the final result above. No default/full runner invocation occurred.

## Assertion ratchet, preservation and remaining validation

The supplied full-QA floor is **90,951**. Existing tests/functions/assertions remain unchanged and **379 meaningful new checks were measured**, yielding a conservative preservation-derived minimum of **91,330** before counting repeated inherited coverage in the appended entries. This is a projection, **not a measured full-suite total**. The measured Godot total in this worker is **3,032**.

The short-session limit of two targeted scripts was honored. Standalone `voyage_segments`, `voyage_segments_app`, `voyage_review`, `voyage_review_app`, `voyage_review_replay`, `expedition_state`, `expedition_store` and `expedition_app` entry points were **not independently run**. Their production modules are used by the application harness, but that does not substitute for all of their independent assertions. The complete original `voyage_reference` and `voyage_reference_app` checks did execute inside the new entries. Integration must still run all requested related standalone suites and the full registered regression, preserving the floor and any higher measured baseline.

Before finishing, direct unified-diff/hash audits verify every original test file is byte-identical, all old registrations and documents are preserved, the task plan only appends, quickplay's unchanged Sim still defines the same three contracts, State/Store remain v1 and existing legacy tests remain present. Modified/added text is UTF-8 LF with no Unicode format/watermark characters. Baseline, direct diffs and preservation evidence are under `/tmp/stormline-stage57-audit/`.

No GUI/client, desktop automation, human playtest, executable/PCK/ZIP export, binary publication, web build/deployment, Git command, parent-directory access or remote synchronization/readback was performed. This records focused feature validation and its import limitation; it does not claim a complete regression, clean editor environment or release.
