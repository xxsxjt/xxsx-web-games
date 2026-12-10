# Stage 59 / v0.2.26: Voyage Review Validation Stabilization

Mode: stabilization. Implementation and focused checks completed; full integration verification and source synchronization remain pending.

## Shared validation boundaries

`src/voyage_review.gd` now has one private static `_finite_number()` predicate. It checks for actual int/float Variants before conversion and rejects nonfinite values. `_number()` uses it for signed snapshot measurements; `_replay_number()` adds the existing nonnegative rule, and `_valid_event_id()` delegates to that rule. `_time()` also uses the nonnegative helper. All existing helper names and signatures remain.

| Domain | Accepted values | Representation behavior |
| --- | --- | --- |
| Snapshot measurements | Finite signed int/float | Existing loss, tension and peak rules apply; negative values remain known measurements |
| Observation and replay timestamps | Finite int/float in [0, 9007199254740991] | Fractional simulation seconds remain valid; replay normalizes integral floats, including signed zero, to int |
| Notification IDs | Finite nonnegative int/float, including fractions and values above the time ceiling | Exact int64 values and float bits remain encoded separately; int/float type remains part of identity |

Booleans, strings, StringNames, collections, objects and other unsupported Variants are rejected before numeric conversion. Timestamp ceilings apply to both numeric representations and do not apply to IDs. Same-type equal IDs suppress repeated collisions; equal mixed-type IDs remain distinct. Float positive/negative zero compare equal for duplicate suppression while their replay ID encodings preserve their sign bits.

The early notification guard remains before every observation mutation. Because it proves collision message and kind types, the collision branch now only checks freshness and the collision kind; the original tug/cargo message prefixes remain required. No observation, replay serialization, field order, canonical payload, fingerprint, rejection reason, chronology, terminal priority, first-four/latest-twelve retention, omission, copy or reset semantics changed.

No changes to main, HUD, simulator, persistence, three quickplay contracts, v1 fields, optional damage, economy, Store/CAS, records or sidecars. No mechanics, screens, controls, dependencies or subsystems were added.

## Focused evidence executed in this worker

Official engine: `4.3.stable.official.77dcf97d8`, Godot 4.3 Compatibility project, headless with Dummy audio. The existing runner supplies explicit absolute `--log-file` paths and an isolated profile for each runner invocation. Fixtures, engine logs and evidence stay under `tools/.stage59-validation/`, with local `.gdignore` and wildcard `.gitignore` markers; these generated files must not enter a commit or source mirror.

Final command, executed from the project directory:

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage58_voyage_review_input --suite stage59_voyage_review_validation --evidence-dir "$PWD/tools/.stage59-validation/verified"
```

| Executed script | Measured assertions | Failures | Diagnostics |
| --- | ---: | ---: | ---: |
| Existing `stage58_voyage_review_input` | 683 | 0 | 0 |
| New `stage59_voyage_review_validation` | 349 | 0 | 0 |
| Focused total | 1032 | 0 | 0 |

The Stage 58 result includes its 452 input checks and 231 inherited replay checks, counted once in the 683 total. None are claimed as Stage 59 additions. The new suite extends SceneTree directly and adds **349 behavioral assertions**, without inheriting or recounting another suite. It exercises only begin/observe/view/replay and verifies fixed canonical payload and SHA-256 fixtures, exact int-to-float time boundaries, fractional seconds, large/fractional/adjacent-int64 IDs, duplicate and mixed-type identities, signed zeros, sparse notifications, signed measurements, atomic rejection with same-time retry, malformed ledgers without partial results, ordered same-tick events, retention, defensive copies, clear and re-entry.

The first run recorded 349 checks with three fixture failures: equal positive/negative zero literals were pooled within test functions, invalidating the intended distinct-bit inputs. The test now constructs zero sign bits with `PackedByteArray.decode_double()`; the fixed canonical negative-zero fixture and same-tick identity checks pass. Production logic was unchanged by this correction. Initial and successful evidence remain in `focused/` and `verified/` respectively.

The existing Python `tools/test_regression.py` suite also passed **7 tests**, separately counted. It was loaded with unittest discovery for `test_regression.py` only, Python `-B -X utf8`, and `tempfile.tempdir` explicitly set to `tools/.stage59-validation/python-fixtures/`; its mocked runner tests do not start Godot. Evidence: `python-tests.txt` and `python-results.json`.

Final `verified/summary.json` records `passed=true`, `sources_unchanged=true`, `full_regression=false`, no unexpected player files and zero diagnostics for both scripts. This is script execution evidence, not an independent editor-import result. Preservation and text audits are recorded in `preservation-before.json` and `preservation-after.json`.

## Preservation, inherited baseline and remaining gates

Before editing, the actual registry contained **63 script suites**, not an assumed historical count. The new suite is appended exactly once, yielding **64 scripts / 66 default required checks**, including import and smoke_tool. Every registration has a corresponding test file. Runner logic, counting, diagnostic detection and failure handling are unchanged.

All **70 existing tests/*.gd and tests/*.cjs files** remain byte-identical. Prior stage reports are unchanged, and the task plan is extended only by appending Stage 59. Changed/new source and document text is UTF-8 LF without invisible format/watermark characters.

The supplied published Stage 58 baseline of **65/65 suites and 95,606 assertions** is inherited commander evidence, not a measurement made here. Historical Stage 58 reports are preserved. This worker measured only the focused 1,032 Godot assertions and 7 Python tests; no inherited-baseline addition is presented as a measured full-regression total.

The short-session instruction prohibits running the complete regression in this worker. **Full registered regression, clean import diagnostics, existing application integration coverage and an actual measured assertion total >=95,606 remain pending.** Integration must run the unchanged default runner, including the existing Stage 58 application suite, and measure the actual assertion total without counting intermediate cumulative suite reports twice. For example, the following command is documented for integration and was not executed:

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --evidence-dir "$PWD/tools/.stage59-validation/integration"
```

No GUI client, desktop automation, human desktop acceptance, PCK export, game EXE/ZIP generation, binary release, website build or deployment was performed. No Git commands or parent-directory access were used. Source synchronization is **pending**: later authorized integration must fetch and check remote differences, change only `desktop/stormline-black-tide/` in `xxsxjt/xxsx-web-games`, preserve LICENSE/history/website/archives, and read back the remote commit, tree and every mirrored file's Git blob. No remote readback evidence exists for this stage.

Source change list: `src/voyage_review.gd`, the single new `tests/stage59_voyage_review_validation_test.gd`, one registration addition in `tools/regression.py`, this document, an append-only `docs/task-plan.md` entry, and minimal current-version/current-guidance edits in `project.godot` and `README.md`.
