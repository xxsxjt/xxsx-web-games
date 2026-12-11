# Stage 65 / v0.2.32: Terminal Voyage Review Bootstrap

Implemented locally and verified with two targeted headless script entries. Full regression and independent editor import remain unexecuted in this bounded worker.

## Problem and exact behavior

Previously, `Review.begin(snapshot)` accepted a valid terminal snapshot as a baseline but left `finished=false`. StormSim freezes `success` and `failed` snapshots: `step()` returns the same timestamp. `observe()` correctly rejects that timestamp as stale, leaving this particular review unfinished indefinitely.

After the existing begin validation and baseline initialization, a snapshot whose String `phase` is exactly `success` or `failed` and whose notification passes the existing `_valid_notification` guard immediately records its endpoint. The shared `_record_terminal` helper contains the original observe-path terminal construction verbatim: `docked` with `船舱稳定靠港 · 回收完成`, or `failed` with `失败 · ` and the String reason, falling back to `原因未记录`. `_add` still truncates labels at 120 characters, increments counts and applies existing retention. No prior scan, tow, collision or overload edge is inferred from a baseline.

The review remains active and is immediately finished. Elapsed time and known hull/cargo loss are zero relative to the supplied baseline; the supplied valid peak measurement remains available. There is one terminal event with `evidence=phase`, the original timestamp and the existing valid event ID or null. `view()` and `replay()` retain their return shapes. Replay alone normalizes exact integral float timestamps to integers within the existing ceiling 9007199254740991. Fractional timestamps and int/float ID identity, including signed-zero bits and int64 limits, retain the existing encoding. Canonical payload bytes, schema, fingerprint construction and rejection reasons are unchanged.

The existing begin contract is preserved for malformed input. Invalid/missing contract or time, and invalid expedition tokens, clear the old review and leave it inactive. Begin has historically accepted a core-valid baseline even when its notification is malformed; that acceptance is retained, but a malformed notification cannot bootstrap a terminal event. It stays active and unfinished with an empty ledger, as before, and can finish on a later valid observation. Invalid optional noncollision event IDs retain their existing null treatment. String/shape guards do not convert malformed values or invent terminal states.

Nonterminal begin state and observation ordering are unchanged. The only observe-path edit delegates the original endpoint block to the shared helper, before the original final sample assignment. Global stale-time validation is untouched. Finished reviews reject repeated frozen or later/opposite terminal observations before mutation. Existing expedition token validation and binding still run before bootstrap and observation; foreign, missing or malformed deployment identities cannot change a bound review. A new begin clears and rebinds exactly as before.

No changes to StormSim, main, HUD, voyage reference, economy, Store/CAS, v1 persistence, three quickplay contracts, replay serialization, constants or public signatures. There is no new persistent field, clock, randomness, platform branch or network operation.

## Changed files

- `src/voyage_review.gd`: bootstrap the terminal endpoint and share the existing endpoint construction with observe.
- `tests/stage65_voyage_review_terminal_bootstrap_test.gd`: new independent deterministic public-API fixtures, 1620 assertions.
- `tests/stage65_voyage_review_terminal_bootstrap_app_test.gd`: retain the complete Stage57 terminal/reference application harness and add 81 assertions at nine real terminal boundaries.
- `tools/regression.py`: append both new suites exactly once after all 70 original registrations, in their original order.
- `project.godot`: version 0.2.32.
- `docs/task-plan.md`: append Stage65 without rewriting earlier history.
- `docs/stage-65-terminal-voyage-review-bootstrap.md`: this evidence and implementation record.

## Actual commands and results

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 \
  --suite stage65_voyage_review_terminal_bootstrap \
  --suite stage65_voyage_review_terminal_bootstrap_app \
  --evidence-dir /tmp/stormline-stage65-final/qa

python3 -B -m unittest discover -s tools -p test_regression.py -v
```

The existing runner used official `4.3.stable.official.77dcf97d8`, `--headless`, Dummy audio, explicit per-script `--log-file` paths and an isolated user profile. Engine output, profiles and summary are outside the workspace in the specified evidence directory. No workspace `.log` or `.tmp` file was written.

| Executed entry | Assertions | Failures | Runner diagnostics |
| --- | ---: | ---: | ---: |
| Stage65 independent public API | 1620 | 0 | 0 |
| Stage65 application entry, including retained terminal/reference scenarios | 2762 | 0 | 0 |
| Total Godot execution | 4382 | 0 | 0 |

The Python regression-runner tests passed: **7 tests, 0 failures**. There were no failed development engine runs, parser diagnostics, timeouts or suppressed failures. The application harness prints a cumulative intermediate Stage57 count of 104 and a final cumulative count of 2762; the 104 is already included, not added again. The 81 new app assertions are also included in 2762. No repeated execution is counted as new coverage.

The new independent suite covers nonterminal phase variants and ordinary same-tick event order; success and failure bootstrap separately; immediate measurements, labels and evidence; literal canonical payload and fingerprint; repeated view and frozen/opposite endpoint observation; fractional/zero/signed-zero/integer/ceiling timestamps; missing/null/integer/float/fractional/int64 and invalid optional IDs; failure fallback and label truncation; invalid begin clearing and malformed notification preservation; valid and foreign expedition identity; immutable input and detached output; instance isolation, clear/rebegin and the existing 16-event first-four/last-twelve retention.

The application suite extends the retained Stage57 terminal capture harness, which invokes the complete retained voyage-reference application scenarios. It uses the real startup, paid launch, main stepping, natural success/failure snapshots, Store failures/retries, reference promotion and cleanup. It bootstraps a separate review from each real terminal snapshot, temporarily supplies it to the real application presentation boundary, checks exact agreement with the original review's terminal event, frozen behavior, unchanged simulation/reference/pending/state/disk, then restores the original full review before the retained assertions continue. It does not inject terminal Sim state or rely on GUI timing. Successful survey voyages still end at tick 4616; retained failure paths end at ticks 9420, 9540 or 9660 according to their original scenario, with every natural input tick equal to the independent Sim oracle. The inherited harness also asserts the exact three quickplay contract IDs.

`/tmp/stormline-stage65-final/qa/summary.json` records both selected entries passing, zero diagnostics, `sources_unchanged=true`, `unexpected_player_files=[]`, `full_regression=false` and `desktop_playtested=false`. All 108 source fingerprints matched before/after execution; both explicit engine logs existed.

## Preservation, assertion ratchet and limits

The before/after audit preserves all **77 existing tests/helper files byte-for-byte**. No existing test function or assertion was changed, removed, renamed, weakened, skipped or reordered. All historical documentation is preserved and the original task-plan bytes remain an unchanged prefix. The 70 old registrations remain in order; all 72 resulting registered suite paths exist and are unique. Modified/new text is UTF-8 LF without invisible Unicode format/watermark characters.

Inherited assertion lower bound: **101018**. Independent new coverage: **1620 + 81 = 1701**. Retained-plus-new lower bound: **102719**, above the required floor. This is preservation accounting, not a measured full-regression total. Measured Godot assertions in this session are **4382**, including **2681** retained application assertions; inherited and intermediate counts are not added twice.

The two-script short-session cap was honored. The directly related Stage57 terminal and voyage-reference application scenarios actually ran through the retained harness. Standalone `voyage_review`, `voyage_review_replay`, Stage58 input, Stage59 validation, Stage62 payload, Stage63 expedition isolation, Stage64 replay rules, terminal_priority, terminal_storm_event_precedence and voyage_review_app entries were preserved but **not separately executed**. The new public API suite covers their bootstrap-relevant contracts, but is not a claim that those retained standalone suites ran. Integration still needs those entries, full regression with at least 101018 assertions, and independent full-project editor import.

No graphical client, desktop automation, human playtest, PCK/export, EXE/ZIP, website work, Git command, parent-directory access, remote synchronization or remote readback was performed. This records the local feature and bounded verification, not binary distribution or overall game completion.
