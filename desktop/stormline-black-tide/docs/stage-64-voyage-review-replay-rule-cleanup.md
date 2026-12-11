# Stage 64 / v0.2.31: Voyage Review Replay Rule Cleanup

Stage 64 is a stabilization change. The replay chronology and adjacent same-tick decision now live in the private pure `_replay_order_reason` helper. The caller still validates the complete current entry before asking that helper for an ordering reason. No gameplay, screen, dependency, persistent field or subsystem was added.

## Rules and unchanged contracts

`KINDS` and its exact order remain the presentation ordering authority. `KINDS`, `REPLAY_EVIDENCE`, `REPLAY_FIELDS` and their values are unchanged and remain available to the retained Stage 62 suite. The helper explicitly names terminal kinds `docked` and `failed` and replaces numeric collision indices `(2, 3)` and tension indices `(4, 5)` with `tug_collision` / `cargo_collision` and `overload` / `rated`.

After field, scalar-type, kind/evidence, label, scalar decoding, time and event-ID validation, an earlier timestamp or an already-terminal previous event still yields `chronology`. At equal time, non-increasing presentation order, unequal encoded ID identity or either excluded adjacent pair still yields `same_tick`. Exclusions apply only to the adjacent pair at equal time; the ledger may contain both kinds on different ticks, including with intervening events. No whole-ledger restriction was introduced.

The canonical payload now obtains its schema from `REPLAY_SCHEMA` through JSON string encoding. The schema value, field insertion order, punctuation, whitespace and output bytes remain unchanged. Literal pre-refactor payloads and independently computed SHA-256 fixtures cover empty, singleton, neighboring-kind and later-tick collision/terminal ledgers through raw Array, versioned Dictionary and JSON String inputs. Empty replay retains its canonical payload and empty fingerprint.

The strict JSON tokenizer, scalar codec, observation logic and expedition-token validation were left unchanged. `begin`, `observe`, `clear`, `view` and `replay` signatures and result shapes, reason strings, atomic invalid results, `MAX_EVENTS=16`, `KEEP_FIRST=4`, retention, labels, timestamp normalization, integer/float ID identity, signed-zero bits, fingerprints and caller-input immutability retain their contracts. All three quickplay contracts, v1 saves including legacy expeditions without damage control, simulation, economy, persistence, HUD and Store/CAS remain unchanged.

## Changed files

- `src/voyage_review.gd`: extract the pure ordering helper and use the schema constant in the payload.
- `tests/stage64_voyage_review_replay_rules_test.gd`: new standalone deterministic public-API suite; no inherited suites or production rule constants determine expectations.
- `tools/regression.py`: append `stage64_voyage_review_replay_rules` exactly once after all 69 existing registrations, preserving their order.
- `project.godot`: application version 0.2.31.
- `docs/task-plan.md`: append the Stage 64 record without rewriting earlier entries.
- `docs/stage-64-voyage-review-replay-rule-cleanup.md`: this implementation and evidence record.

## Commands and actual results

All executed engine checks used official Godot `4.3.stable.official.77dcf97d8`, headless mode and Dummy audio through the existing runner. The runner supplied explicit `--log-file` paths and isolated user profiles beneath `/tmp/stormline-stage64-c8afo8_c/`. No engine logs, profiles or temporary evidence were written into the project.

Before changing production code, the new suite froze four literal canonical payloads and independently computed their SHA-256 values. Its first execution exposed six test-expectation failures: the fixture comparison had retained caller float timestamps instead of expecting the existing integer-time normalization. That fixture expectation was corrected without changing production behavior, and three focused acceptance fixtures were added for matching float IDs and nonadjacent cross-tick exclusions.

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 \
  --suite stage64_voyage_review_replay_rules \
  --evidence-dir /tmp/stormline-stage64-c8afo8_c/pre-refactor

python3 -B tools/regression.py --godot /usr/local/bin/godot4 \
  --suite stage64_voyage_review_replay_rules \
  --evidence-dir /tmp/stormline-stage64-c8afo8_c/pre-refactor-verified
```

The first run executed 717 assertions with 6 failures and 12 runner diagnostic lines, all from those timestamp expectations. The corrected pre-refactor suite executed **732 assertions, 0 failures, 0 diagnostics**, with unchanged source fingerprints and no unexpected player files. Its evidence establishes the canonical fixtures against the original implementation before extraction. These development executions are not added to the new assertion count. An earlier file-generation attempt also failed because this Python version does not accept `Path.write_text(newline=...)`; the following unregistered-suite command exited during argument parsing and launched no engine. File creation was corrected to UTF-8 byte writes.

After extraction, the final focused command was:

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 \
  --suite voyage_review \
  --suite stage58_voyage_review_input \
  --suite stage59_voyage_review_validation \
  --suite stage62_voyage_review_payload_roundtrip \
  --suite stage63_voyage_review_expedition_isolation \
  --suite stage64_voyage_review_replay_rules \
  --evidence-dir /tmp/stormline-stage64-c8afo8_c/final

python3 -B -m unittest discover -s tools -p test_regression.py -v
```

| Final focused coverage | Assertions executed | Failures | Runner diagnostics |
| --- | ---: | ---: | ---: |
| Existing voyage_review | 21 | 0 | 0 |
| Stage 58 additions | 452 | 0 | 0 |
| Stage 58 inherited replay coverage | 683 | 0 | 0 |
| Existing Stage 59 validation | 349 | 0 | 0 |
| Existing Stage 62 payload roundtrip | 1175 | 0 | 0 |
| Existing Stage 63 expedition isolation | 176 | 0 | 0 |
| New Stage 64 replay rules | 732 | 0 | 0 |
| **Measured focused total** | **3588** | **0** | **0** |

The seven Python regression-runner unit tests passed separately. The inherited 683 Stage 58 checks remain part of actual execution, not new Stage 64 coverage. The new suite tests all 81 ordered equal-time kind pairs with matching IDs through each of the three representations, including terminal precedence, increasing presentation order, both excluded pairs and allowed neighbors. It also checks increasing/decreasing timestamps, normalization, mismatched int/float ID representations in both directions, matching float/null IDs, terminal successors, malformed trailing-field precedence, complete atomic invalid shapes, immutable caller inputs, interleaved repeated-call stability and returned-array isolation. Existing signed-zero, int64, timestamp-boundary, retention and expedition-isolation tests were preserved and executed through their original selected suites.

The final runner summary is `/tmp/stormline-stage64-c8afo8_c/final/summary.json`: all six selected entries passed, all explicit engine logs existed, diagnostics were zero, `sources_unchanged=true`, and `unexpected_player_files=[]`. The runner compared 106 source fingerprints before and after execution. Relevant final SHA-256 values are:

```text
src/voyage_review.gd
  d92749bcfdba4eafaaf2dff5d4391afa8d213a78f4ec2f48f3eaa508da18c22c
tests/stage64_voyage_review_replay_rules_test.gd
  09a0c2d1bc076af549ddcb7eb9b84ae28abfeb211e74220be5b8ae86da09132f
```

A separate before/after preservation audit checks the six-file allowlist, all 76 existing test files byte-for-byte, unchanged existing tool checks and historical documents, the original task-plan prefix, unique/present suite paths, and UTF-8 LF text with no invisible format or watermark characters. All 70 registered scripts remain present and unique. No existing test function, suite or helper was deleted, edited, weakened, skipped, replaced or recounted as new coverage.

## Assertion floor and remaining gates

The inherited assertion floor is **100286**. Retaining all existing coverage and adding **732** standalone assertions gives a conservative retained-plus-new lower bound of **101018**. The actual measured final focused total is **3588**; neither number is a measured full-regression total. Repeat development runs and inherited checks are not added again.

**Complete Stage 64 acceptance remains pending:** integration must execute the retained full regression and demonstrate at least **100286** assertions. This bounded worker did not run that gate, editor-wide import or unrelated engine suites. The selected scripts did parse and execute under Godot 4.3 with zero final diagnostics; that is not a clean full-project editor-import claim.

No graphical client, desktop automation, human playtest, PCK/export probe, EXE/ZIP generation, website build, Git command, publication, remote synchronization or remote readback was performed. No parent directory was accessed. This stage records a locally implemented and focused-validated stabilization change, not overall game completion, distribution or remote acceptance.
