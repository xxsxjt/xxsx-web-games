# Stage 63 / v0.2.30: Voyage Review Expedition Isolation

Stage 63 binds an expedition voyage review to the deployment token present when `Review.begin(snapshot)` starts. Previously, `observe(snapshot)` checked contract identity and chronology but a later snapshot from another expedition reusing the same contract could still update the active in-memory review.

## Behavior and compatibility

The existing `begin(Dictionary)`, `observe(Dictionary)`, `clear()`, `view()` and static `replay(Variant)` APIs and their return shapes are unchanged. When the begin snapshot contains `expedition_token`, begin accepts it only in the representation already used by `StormSim`: a non-empty String of at most 40 ASCII alphanumeric, hyphen, underscore or colon characters. A malformed token-bearing begin clears the prior review and leaves the new review inactive; it does not fall back to legacy mode.

For a token-bound review, every observation must contain a valid, exactly matching `expedition_token`. The check runs before chronology, notification parsing, counters, peak updates, terminal handling or replacement of the last observation. A missing, malformed or different token therefore leaves the full review unchanged, and a later valid observation from the captured expedition is still accepted. Contract identity checks, timestamp ordering, same-token terminal precedence, event IDs, collision evidence, replay ordering and event limits retain their existing behavior. The token is not exposed in `view()` or replay output.

Legacy quickplay snapshots omit `expedition_token`. A begin and its observations that all omit the field continue to use the prior tokenless behavior. A token-bearing observation cannot switch an unbound review into another identity. The only new state is one in-memory `Review` instance value; there is no persistent/save field. The three quickplay contracts, existing v1 saves, simulator, HUD, economy, damage control, navigation, audio, records and Store/CAS are untouched.

## Changed files

- `src/voyage_review.gd`: capture the begin token and reject observations outside that identity before mutation.
- `tests/stage63_voyage_review_expedition_isolation_test.gd`: add a standalone deterministic public-API suite with full state snapshots around rejected input.
- `tools/regression.py`: append the new suite once; retain all prior registrations in order.
- `project.godot`: set application version to 0.2.30.
- `docs/task-plan.md`: append the Stage 63 record.
- This document: record implementation and evidence.

## Test evidence

The final focused Godot run used official Godot `4.3.stable.official.77dcf97d8`, headless mode, Dummy audio, the regression runner's isolated user profile and explicit logs outside the project:

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 \
  --suite voyage_review \
  --suite stage58_voyage_review_input \
  --suite stage59_voyage_review_validation \
  --suite stage62_voyage_review_payload_roundtrip \
  --suite stage63_voyage_review_expedition_isolation \
  --evidence-dir /tmp/stormline-stage63-qa-20261211b
```

| Suite | Assertions executed | Failures | Runner diagnostics |
| --- | ---: | ---: | ---: |
| Existing `voyage_review` | 21 | 0 | 0 |
| Stage 58 additions | 452 | 0 | 0 |
| Stage 58 inherited replay suite | 683 | 0 | 0 |
| Existing Stage 59 review validation | 349 | 0 | 0 |
| Existing Stage 62 payload round-trip | 1175 | 0 | 0 |
| New Stage 63 expedition isolation | 176 | 0 | 0 |
| **Focused run total** | **2856** | **0** | **0** |

Stage 58 executes its preserved replay parent as part of that suite; the parent is counted in the executed total above, not as new Stage 63 coverage. Stage 63 checks token capture, same-token progress, foreign tokens with earlier/equal/later times, repeated foreign terminal/nonterminal events, recovery, interleaving versus a valid-only replay, contract mismatch, terminal precedence, cleanup/re-entry, same-contract reuse, malformed/missing token cases, tokenless legacy calls and byte-equivalent review-state snapshots after rejection.

The Python regression-runner checks passed separately:

```sh
python3 -B -m unittest discover -s tools -p test_regression.py -v
```

Result: **7 tests passed**. The selected runner evidence at `/tmp/stormline-stage63-qa-20261211b/summary.json` reports the expected Godot version, all five selected entries passed, zero runner diagnostics, unchanged source hashes during the run and no unexpected files in the isolated player profile. Full regression was not run.

The changed scripts parsed and executed under Godot 4.3 in the focused headless run. A separate editor import command exited 0 but printed four Godot local socket-listener errors (`_sock == -1`, `ERR_CANT_CREATE`) while the editor initialized. It produced no GDScript parse diagnostic, but is not counted as a clean project-wide editor-import pass; the sandbox could not create those local editor listeners. No error was suppressed.

## Preservation and limits

No existing test or helper file was edited, and no assertion or test registration was removed, weakened, skipped or reordered. The new suite is registered exactly once; all 69 registered script paths are unique and present. The source changes add no disk or network dependency, randomness, wall-clock input, save-schema change or replay-format change. Existing `Review.view()` and `Review.replay()` behavior remains covered by the selected retained suites.

The inherited assertion lower bound is **98935**. Stage 62 added 1175 standalone assertions and Stage 63 adds 176, giving a conservative retained-plus-new lower bound of **100286**, above the required floor. The measured focused run is 2856 assertions including retained and inherited coverage; the 683 inherited Stage 58 checks are not counted again as new coverage. This is not a measured full-regression total.

Not executed: full regression, unrelated application/simulation suites, GUI or human playtesting, PCK/export probes, EXE/ZIP generation, website work, Git operations, remote synchronization or remote readback. The editor-wide import limitation above remains explicit. No logs or temporary evidence were written inside the project, and no parent directory was accessed.
