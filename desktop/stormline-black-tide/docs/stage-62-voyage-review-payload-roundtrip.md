# Stage 62 / v0.2.29: Versioned Voyage Review Payload Round-Trip

`Review.replay()` previously emitted `stormline-voyage-events/1` but could not consume that payload: String input was rejected and parsed tagged scalars failed the raw-event number checks. It now accepts canonical payload Strings and parsed versioned Dictionaries, decodes their scalars, and applies the existing retained-event validation before producing the same canonical bytes and fingerprint.

## Input boundary and compatibility

- A String must parse as a JSON object containing the exact String schema `stormline-voyage-events/1` and an `events` Array. A lexical check also rejects the trailing commas, unescaped string controls and loose number syntax tolerated by Godot's JSON parser. Malformed JSON has reason `json`; a missing/unknown/non-String schema has reason `schema`. JSON Strings never fall back to the legacy no-schema wrapper default.
- A Dictionary with a schema key takes the versioned path. Unsupported schemas are rejected before reading events. Missing events has reason `envelope`; non-Array events retains `ledger_type`. Other envelope metadata is ignored, including caller status, payload, fingerprint and nested replay objects. These values cannot authorize events or supply their verification result.
- Tagged numbers require exactly two String elements. `i64` accepts canonical signed decimal spelling within -9223372036854775808 through 9223372036854775807: no plus, leading zeros, negative zero, whitespace, exponents or overflow. Conversion follows digit/range checks and never passes through float. `f64le` requires exactly 16 hexadecimal characters and decodes eight little-endian bytes directly. Both letter cases are accepted; the unchanged encoder emits lowercase. Malformed tags have reason `scalar_tag`.
- Decoded events use the original field/key/type, kind/evidence, label, timestamp, notification-ID, chronology, same-tick and terminal-order checks. Numeric domain rules still reject negative values, NaN and infinity. Canonical signed-int64 decoding does not expand the nonnegative domain of IDs or the timestamp ceiling of 9007199254740991. Exact integral timestamp floats, including negative zero, still normalize to integer time. ID floats retain their type and IEEE-754 bits, including signed zero, fractional and subnormal values. Null optional event IDs remain null; collisions still require an ID.
- The 16-event cap is checked before inspecting or decoding entries. Any failure, including a malformed later event after a valid prefix, returns the original stable invalid result shape with empty events, payload and fingerprint. Caller-owned data is never mutated.

Raw Arrays and legacy Dictionaries without schema retain their original branch and canonical encoder byte-for-byte. Missing legacy events still defaults to an empty ledger, optional IDs still default to null, and old replay metadata remains ignored. A no-schema Dictionary containing tagged events is not guessed to be a versioned envelope. Empty ledgers retain a canonical empty payload and an empty fingerprint, without a verification claim. No hash is trusted from the caller.

`Review.view()` still replays the same retained in-memory events. Replay verifies representation, not voyage authenticity or completeness; first-four-plus-last-twelve omission remains visible. No scene, UI/HUD, simulator, campaign, economy, persistence, v1 save field, file access, random source or wall clock was added. Quickplay's three contracts and all existing memory-only review behavior remain intact.

## Changed files

- `src/voyage_review.gd`: schema dispatch, strict JSON token check and bounded tagged-scalar decoding before existing validation; original canonical encoder unchanged.
- `tests/stage62_voyage_review_payload_roundtrip_test.gd`: standalone SceneTree suite with 1175 new public-API assertions; no inherited counts.
- `tools/regression.py`: append exactly one suite registration, preserving all 67 prior registrations and their order.
- `project.godot`: version 0.2.29.
- `docs/task-plan.md`: append the Stage 62 implementation/evidence record.
- `docs/stage-62-voyage-review-payload-roundtrip.md`: this record.

## Focused commands and results

Executed from the project directory using official Godot `4.3.stable.official.77dcf97d8`, headless and Dummy audio:

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 \
  --suite stage58_voyage_review_input \
  --suite stage62_voyage_review_payload_roundtrip \
  --evidence-dir /tmp/stormline-stage62-final-9jec3ohi/qa
python3 -B -m unittest discover -s tools -p test_regression.py -v
```

| Check | Assertions/tests executed | Failures | Runner diagnostics |
| --- | ---: | ---: | ---: |
| Existing Stage 58 replay-input suite, including all original replay checks | 683 | 0 | 0 |
| New standalone Stage 62 suite | 1175 | 0 | 0 |
| Final selected Godot total | 1858 | 0 | 0 |
| Existing Python runner tests | 7 | 0 | N/A |

The new suite checks canonical String and Dictionary equality with replay of original retained events for empty, singleton, ordered multi-event, escaped Unicode and maximum-length ledgers. It compares payload bytes, SHA-256, scalar types and float bits; checks int64 adjacency, null IDs, fractional time, safe timestamp bounds, positive/negative zero, subnormal and largest finite IDs; and verifies repeated deterministic replay and input/output independence. Rejection fixtures exercise schema precedence, missing schemas/events, invalid JSON roots/syntax, malformed tags and decimal overflow, invalid decoded numeric domains, fields/evidence/labels, same-tick identity, conflicting collision/tension edges, terminal order and event-limit atomicity. Legacy wrapper fixtures include forged replay metadata and replay-result-as-wrapper equivalence. Integration builds real `Review.begin/observe/view` success and failure ledgers, clears/restarts review state, and verifies a 40-event observer retains 16 events with 24 omissions without inventing lost nodes.

Final evidence: `/tmp/stormline-stage62-final-9jec3ohi/qa/summary.json`. It records both selected commands, explicit engine logs under `engine/`, an isolated user profile, unchanged source hashes during execution, no unexpected player-save artifacts and `full_regression: false`. The Python checks ran after the suite registration and passed; subsequent edits only affected the review source, new suite and stage documentation.

The first selected run, `/tmp/stormline-stage62-wt0lpgsx/qa/summary.json`, passed the same two script entries with 1149 new plus 683 existing assertions (1832 total), zero failures and zero diagnostics. Review of Godot's permissive JSON parsing then prompted strict token validation and 26 additional checks. The final run above passed 1175 new plus 683 existing assertions. There were no observed failed checks or engine diagnostics in either run. Earlier executions are repeated coverage, not additional assertions in the ratchet.

## Preservation and explicit limits

Pre-edit content hashes verify all existing GDScript and CJS test/helper files are byte-for-byte preserved; no existing function, suite or assertion was deleted, renamed, skipped, reordered or weakened. Only the new test suite is added. All 67 previous registrations retain their exact order; the runner now has 68 unique existing script paths and 70 default checks including import and smoke_tool. Runner behavior, counts and failure handling are unchanged. Historical stage documents are unchanged and the task plan retains its entire original byte prefix. All six modified/added text files are UTF-8 LF with no invisible format/watermark characters.

The inherited assertion floor is **98935**, not a full-run measurement here. Preservation plus **1175** independently measured new assertions yields a retained-plus-new lower bound of **100110**, above the required floor. The actual final selected run measured **1858** Godot assertions and seven Python tests. Existing or repeated assertions are not counted again as new coverage. Full regression and its measured total remain an integration gate.

Not executed: full regression, other independent application/simulation suites, standalone editor import, GUI or human playtesting, PCK/export probes, EXE/ZIP generation, website publishing, Git operations, remote synchronization or remote readback. No parent directory was accessed. All logs, isolated profiles and temporary preservation/evidence records are outside the workspace under `/tmp`; no workspace `.log` or `.tmp` file was written. No claim is made of desktop acceptance, binary release, remote synchronization or overall project completion.
