# Stage 58 / v0.2.25: Deterministic Voyage Replay Input Hardening

## Scope and behavior

`Review.observe()` validates present `event` and `event_kind` values as actual Strings before assigning the message or touching notification identity, omission/gap bookkeeping, rising edges, peak/loss samples, terminal state or the previous observation. Collision notifications additionally require their existing message and a valid numeric notification ID. Missing optional notification fields in older sparse observations remain supported. Invalid supplied values use the existing no-return-value ignore path. Unsupported Objects, freed instances, containers, booleans, StringNames and other Variants are never converted to text. A rejected snapshot does not consume time or its notification ID, so a subsequent valid observation at that same timestamp still works.

The retained-ledger replay validator keeps its existing invalid-result dictionary, field whitelist, exact scalar encoding, same-tick presentation order, terminal chronology, optional ID identity and pure all-or-nothing projection. The shared `_replay_time()` validator applies the existing 9,007,199,254,740,991 safe timestamp ceiling to both int and float representations before integral normalization. It rejects booleans, nonnumeric Variants, nonfinite/negative values and unsafe magnitudes without clamping, rounding or wrapping. Observation still requires strictly increasing time; retained replay still permits its established ordered same-tick events. Notification IDs retain their separate existing numeric rules and are not restricted by the timestamp ceiling.

**Specification conflict resolved in favor of producer compatibility:** the request to reject every non-integral number conflicts with preserving this module's producer and established valid replay behavior. `StormSim` accumulates fractional simulation seconds (normally 1/60 s), and the original replay suite explicitly requires 1.25 and 1.0000000000000002 to retain their exact floating representation. Valid fractional seconds within the safe range therefore remain accepted. This implementation does not claim integer-only timestamps. Integral floats still normalize exactly as before; fractional timestamps keep their original IEEE-754 bits. An existing assertion accepting 1.0e100 was retargeted to require rejection under the requested safe-range rule, preserving the assertion and suite rather than removing them.

The upper-bound observation test also exposed the existing unsupported `%.6e` Godot format in `_time()`. The existing large-time display branch now uses `String.num_scientific()`, allowing a valid boundary event to produce its review view without engine diagnostics. Ordinary voyage clock formatting is unchanged.

`begin()` retains its existing reset/re-entry convention; invalid initial times cannot activate a review. `clear()` remains explicit cleanup. Main, Sim, storm precedence resolution, voyage capture/segments/reference, pause/focus routing, Records, State/Store/CAS, HUD, controls, navigation, economy, energy, damage, work orders and all three quickplay contracts are unchanged. There are no new save fields, schema requirements, wall-clock inputs or randomness. v1 compatibility and opt-in damage behavior remain intact.

## Changed files and preservation

- `src/voyage_review.gd`: notification guard before state mutation, shared safe time validator, valid-boundary time formatting.
- `tests/stage58_voyage_review_input_test.gd`: new focused suite extending and executing the entire existing replay suite.
- `tests/stage58_voyage_review_input_app_test.gd`: new focused main-path suite reusing existing paid-launch, legal Pilot, native controls, Store obstruction and measurement helpers.
- `tests/voyage_review_replay_test.gd`: only the existing unsafe-large-float assertion is retargeted from accepted to rejected; no assertion/function removed.
- `tools/regression.py`: append both Stage 58 entries after all 61 existing registrations.
- `project.godot`: version 0.2.24 to 0.2.25.
- This document and an append-only Stage 58 section in `docs/task-plan.md`.

All 68 existing test/helper files remain present; 67 remain byte-identical. Reversing the one documented assertion edit reproduces the 68th original SHA-256 exactly. Removing just the two appended registrations reproduces the original runner SHA-256. All 63 registrations are unique and have existing scripts. Previous stage documents remain byte-identical and the original task plan is an exact byte prefix. Changed/new text is UTF-8 LF without invisible format/watermark characters. Preservation evidence is `/tmp/stormline-stage58-audit.json`.

## Executed validation

Only the following two Godot script entry points were run, repeatedly while fixing the focused checks. No full/default runner command or independent editor import was run.

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage58_voyage_review_input --suite stage58_voyage_review_input_app --evidence-dir /tmp/stormline-stage58-verified/qa
python3 -B -X utf8 -m unittest discover -s tools -p test_regression.py -v
```

The runner verifies official **4.3.stable.official.77dcf97d8** and invokes each selected script as `/usr/local/bin/godot4 --headless --audio-driver Dummy --path <current project> --log-file <evidence>/engine/<suite>.txt --script res://tests/<suite>_test.gd`. The exact absolute commands are retained in the summary below. Logs, profiles and fixture files are outside the project; no workspace `.log` or `.tmp` files were written.

| Final entry | Checks | Failures | Engine diagnostics |
| --- | ---: | ---: | ---: |
| stage58_voyage_review_input | 683 (452 new + 231 original replay checks) | 0 | 0 |
| stage58_voyage_review_input_app | 109 (including reused application helper checks) | 0 | 0 |
| Total measured Godot checks | **792** | **0** | **0** |

Python regression-tool tests: **7 passed**, separately counted. Final runner evidence `/tmp/stormline-stage58-verified/qa/summary.json` records `passed=true`, `sources_unchanged=true`, `full_regression=false`, both exits zero and no unexpected player-profile or score files. Compiled/executed dependencies reported no parse/runtime errors or warnings in the final run; this is not an independent full editor-import result.

Unit coverage includes type-before-conversion traps, freed/unsupported objects, malformed notification matrices in live/success/failure phases, incomplete collision payloads, retained-event structure, timestamp type/range/boundary rejection, exact integer-to-double boundary construction, nonincreasing time, every private review field on rejection, valid recovery at the rejected time, deterministic valid-input equivalence despite malformed interleavings, unchanged same-tick ordering and terminal storm precedence. Cleanup/re-entry and duplicate/conflicting finalized events are covered.

Application coverage reaches a real paid success at **4,616 ticks / 76.933333 s / 189.991407 m** and a real failed voyage at **9,420 ticks / 157 s / 65.847171 m**. Every natural physics tick matches an independent unchanged Sim. A review subclass injects malformed event types and unsafe timestamps immediately before real live and terminal observations, then passes through the original valid sample. Tests check unchanged revision, main observation, pending completion, current/reference records and saved bytes; focus/pause freezing; one authoritative terminal; repeated obstructed Store retries followed by one successful settlement; stable reference/segment measurements; dock cleanup and quickplay re-entry. Only the review boundary receives invalid fixtures; simulation and persisted state are never forged for these journeys. These are headless application tests, not human desktop play.

## Earlier attempts and diagnostics

The exact runner command above was also executed with `--evidence-dir` replaced by each path in this table, in order. Evidence directories were retained.

| Evidence directory | Unit failures / diagnostics | App failures / diagnostics | Resolution |
| --- | --- | --- | --- |
| `/tmp/stormline-stage58-qa/verified` | 1 / 1 | 3 / 2 distinct diagnostic lines | Boundary float literal did not construct the intended exact endpoint; filesystem fixture compared pre-obstruction backup layout. |
| `/tmp/stormline-stage58-diagnostics/verified` | 1 / 1 | 3 / 2 | Same results; an intervening diagnostic-edit helper failed with `TypeError: write_text() got an unexpected keyword argument 'newline'` and made no edit. |
| `/tmp/stormline-stage58-boundary/verified` | 1 / 1 | 0 / 0 | Backup-layout expectation corrected; exact-boundary construction still pending. |
| `/tmp/stormline-stage58-final/verified` | 0 / 2 distinct diagnostic lines | 0 / 0 | Exact integer-to-float construction passed the assertions but exposed `ERROR: unsupported format character` in the existing large-time display; runner correctly rejected exit 0. |
| `/tmp/stormline-stage58-verified/qa` | 0 / 0 | 0 / 0 | Native scientific formatting fixed the boundary display; final clean result. |

All attempts measured 683 unit and 109 app checks. No old assertion was removed or relaxed to clear a failure. Only these same two Godot suites were executed.

## Assertion ratchet and limits

The supplied prior full-QA floor is **94,362**. All prior assertions and registrations remain, with the single unsafe-time assertion now requiring rejection. The focused suites measured 452 added unit checks and 109 application checks; excluding the 231 repeated inherited replay checks, the preservation-derived conservative floor is **94,923**, exceeding the required 94,362. This is an inherited-baseline calculation, **not a newly measured full-regression total**. The actual total measured in this worker is 792 Godot checks plus 7 Python tests.

The full suite, other independent test entry points, editor import, GUI/focus behavior on a real desktop, human play, PCK/EXE/ZIP export and binary publishing remain unexecuted. No Git commands, parent-directory access, repository synchronization, remote readback, web edits/builds/deployment or credential requests occurred. Source mirror synchronization remains unperformed under this worker's explicit no-Git/no-parent scope.
