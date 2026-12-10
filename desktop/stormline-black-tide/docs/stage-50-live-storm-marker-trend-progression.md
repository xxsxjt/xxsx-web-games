# Stage 50 / v0.2.17 — Live Storm Marker Trend Progression

## Confirmed defect and implementation

`observed_storm_markers.record()` appends immutable public **ship positions**, incrementing `sequence` on every accepted observation. Previously `storm_marker_trends.observe()` matched only that sequence, so real new observations always became independent baselines. These are ship-position trends, never inferred storm-center motion or a forecast.

The existing observer now accepts optional `ordered_series: bool = false`. The actual collection calls `observe(_records, true)`; its validated `(expedition_token, contract_id, offer_id)` tuple is the stable series identity. Sequence remains positive integer observation-order metadata and still aligns HUD rows. No record field or save key is added. One-argument callers retain the existing independently updated marker API and its sequence identity.

The bounded FIFO is evaluated in its existing input order. Its first retained observation is neutral; subsequent compatible observations with strictly newer time and strictly increasing sequence use the existing `_compare()` calculations. A single newly supplied record can also continue the last compatible observation with a distinct sequence. Once the predecessor is evicted, the oldest retained row becomes neutral; at most twelve normalized records remain. View refresh reads stored results and cannot advance time.

Displacement, interval, distance, speed, north-zero clockwise bearing, stationary/radial thresholds, and newest-other-public-point reference calculations remain unchanged. For example (−3,−4) to (0,0) over two seconds measures (3,4), 5 m, 2.5 m/s, approximately 143.130102°. In the live FIFO the newest other point is its predecessor, so this latest observation recedes from that **recorded ship position**, not a storm center.

## Validation and lifecycle boundaries

- Missing/malformed/nonfinite samples and unsafe arithmetic stay neutral. Duplicate IDs reject all aliases. Invalid or conflicting samples break the affected ordered chain, so later reappearance starts a baseline. Container disappearance/clear removes retention.
- Duplicate timestamps do not produce measurements. Same-time position conflicts drop the baseline. Time reversal retains the legacy neutral/restart-at-rewound-valid-point rule. Reused sequence at newer time, and decreasing sequence even at the same timestamp, reject the ordered pair and require a new baseline.
- Voyage, contract, or offer changes start separate baselines; interleaved identities cannot bridge. The collection's stricter current-snapshot/identity/time gates remain unchanged: rejected record/begin attempts preserve previously valid records, trends, and order counters.
- Existing clear/begin call sites in main remain intact. Pause/focus gates freeze observations; settlement retains the existing projection, while dock/reload/quickplay/new-voyage reset boundaries remain unchanged. Nested inputs/results and both HUD arrays remain isolated copies.
- Existing HUD labels, panels, controls, shortcuts and neutral `趋势待观察` wording are reused. The real O-key path now displays the measured trend. No new radar, private observation source, wall clock, random dependency, persistence, simulation decision, energy/economy/scoring change, Store/CAS change, or fourth quickplay contract is introduced. Missing runtime fields and old v1 data require no migration.

## Changed files and registration

- `src/storm_marker_trends.gd`: optional ordered-series matching and sequence validation within the existing observer.
- `src/observed_storm_markers.gd`: opt the actual FIFO into that mode; no lifecycle or public-record shape change.
- `tests/stage50_live_storm_marker_trend_progression_test.gd`: distinctive registered suite; deterministic progression, 72-observation FIFO/replay, bearings/thresholds, independently created records with distinct sequences, invalid input, ordering/time/identity isolation, disappearance, deep copies, clear/begin, and real application/HUD integration. Reuses unchanged Stage46/47 visual/application helper assertions.
- `tests/storm_marker_projection_test.gd`: replace the obsolete all-rows-neutral expectation with exact baseline-versus-advance availability, keeping the original per-row assertion and adding adjacent-time/displacement assertions. All existing functions remain intact.
- `tools/regression.py`: append only `stage50_live_storm_marker_trend_progression` to `SCRIPT_SUITES`. All 54 previous entries remain in order; 55 unique registered scripts all exist. Default diagnostic rejection, full regression, and focused `--suite` semantics remain unchanged. The suite is selectable with `--suite stage50_live_storm_marker_trend_progression`.
- `project.godot`, `README.md`: current version/development label 0.2.17 / Stage 50.
- This document and an appended `docs/task-plan.md` section; prior stage records are preserved.

## Actual targeted verification

Official `4.3.stable.official.77dcf97d8`, headless/Dummy. The exact executed engine argument lists follow. Python `subprocess.run` supplied the project as cwd and project-local `build/stage-50-review/profile/<ENV_NAME>` directories for APPDATA, LOCALAPPDATA, USERPROFILE, TEMP, TMP, TMPDIR, XDG_DATA_HOME, XDG_CONFIG_HOME and XDG_CACHE_HOME. No shell HOME override was used. Explicit engine logs use `.txt`; captured output and JSON evidence also remain inside the ignored project-local build directory.

```sh
/usr/local/bin/godot4 --headless --audio-driver Dummy --path /data/agent-cluster/projects/stormline-autodev/sandboxes/stage-50-1796931419455/cand-0/stormline-black-tide --log-file /data/agent-cluster/projects/stormline-autodev/sandboxes/stage-50-1796931419455/cand-0/stormline-black-tide/build/stage-50-review/stage50_live_storm_marker_trend_progression-final-engine.txt --script res://tests/stage50_live_storm_marker_trend_progression_test.gd
```

```sh
/usr/local/bin/godot4 --headless --audio-driver Dummy --path /data/agent-cluster/projects/stormline-autodev/sandboxes/stage-50-1796931419455/cand-0/stormline-black-tide --log-file /data/agent-cluster/projects/stormline-autodev/sandboxes/stage-50-1796931419455/cand-0/stormline-black-tide/build/stage-50-review/storm_marker_trends-engine.txt --script res://tests/storm_marker_trends_test.gd
```

- Final Stage 50: **4,536 checks, 0 failures, 0 diagnostics**. It executes inherited projection/invalid-format cases, Stage47 boundary cases, `_storm_marker_visual_integration`, `_stage47_app_boundaries`, and new real native-O movement/pause/dock/reload checks. Source fingerprints before/after this execution are unchanged.
- Existing `storm_marker_trends`: **969 checks, 0 failures, 0 diagnostics**, executed before the final ordered-only same-time sequence guard; the final Stage50 run compiles that guard and also checks unchanged one-argument behavior. These reported suite executions total **5,505 checks**; this is not a complete-regression total.
- Earlier Stage50 execution: **4,524 checks, 0 failures** before adding same-time sequence and intermediate-missing-sample cases; not added to the final count.
- Python: **5 tests passed**, the existing `GeneratedResourceIsolationTests` and `UnexpectedPlayerFileScannerTests`. Executed through `python3 -B` with `tempfile.tempdir` set to project-local isolated TMPDIR, loading both classes with `unittest.defaultTestLoader.loadTestsFromTestCase` and `unittest.TextTestRunner(verbosity=2)`. Profile scan found **0 unexpected player files**.
- The first engine launch used `--log-file /dev/null` and crashed at startup (signal 11 / process exit −6) before assertions. This is recorded in `build/stage-50-review/checks.json`; no success is claimed for that attempt. Subsequent explicit `.txt` log runs above completed cleanly.

Inherited Stage49's **≥60,632** assertion baseline remains a historical conservative floor, not a newly measured total. Existing suites/functions are retained, the changed projection assertion checks the new required behavior more precisely, and the new registered suite adds the measured 4,536 assertions. No full-total assertion count is claimed from this short session.

## Evidence and limits

Local evidence: `build/stage-50-review/before.json`, `checks.json` (startup failure), `checks-retry.json`, `final-check.json`, `python-checks.json`, and `review.json` / `source-diff.txt` (final content/preservation review). Evidence and isolated profiles are generated artifacts, not source-mirror content.

In accordance with the two-targeted-script short-session limit, independent `storm_marker_projection`, `storm_marker_visual_integration`, `storm_marker_trends_visual_integration`, `observation_integrity`, and full `expedition_app` entry points were not separately executed. Shared visual/application helpers listed above did run inside Stage50. The two Python `RegressionRunnerArtifactTests` were not executed because their mocked runner explicitly creates `.log` files. Full regression, editor import, PCK/export, GUI, actual focus/window rendering, human play/balance, EXE/ZIP, web build/deployment and remote synchronization were not run. No Git command, parent-directory access, external file creation, or web-file change was used.
