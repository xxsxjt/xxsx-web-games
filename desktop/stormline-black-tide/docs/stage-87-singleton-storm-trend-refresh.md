# Stage 87 / v0.2.53: Continuous Singleton Storm Trend Refresh

Local implementation and focused verification; the complete default gate remains unmeasured.

## Implementation and lifecycle

`src/storm_marker_trends.gd` now takes a deep snapshot of the retained ordered-series tail before processing a singleton refresh. Comparison reads that independent prior observation; the existing loop calculates the result before committing the current point. The first valid singleton establishes a neutral baseline. A strictly newer sequence/time in the same voyage measures displacement, interval, distance, speed and north-zero clockwise bearing from the immediately preceding accepted sample. Singleton motion has no other public reference and retains the existing stationary/drifting thresholds.

An identical normalized singleton, when history already contains just that singleton, returns the existing exact `duplicate` neutral payload without replacing the owned history dictionary. Sequence, position, identity and time remain unchanged; returned neutral payloads are newly owned. This shortcut deliberately does not apply to a multi-row-to-singleton transition, preserving existing FIFO pruning semantics. It does not consume movement again.

Inspection found that the existing implementation already calculated before committing and Stage 50 already asserted direct A-to-B movement. This change makes ownership and the no-commit duplicate lifecycle explicit; it does not claim a reproducible failure of the original simple A-to-B assertion. New tests additionally check retained dictionary identity, continuous B-to-C-to-D updates, refresh cadence and consumer behavior.

All existing validation and reason precedence remain in the original path: malformed/non-finite/wrong-typed samples clear unsafe history; time regression retains the existing rewind baseline behavior; invalid sequence or conflicting time drops the affected ordered baseline. Equal-time equal-position observations with a different sequence retain their existing duplicate/order semantics. Voyage-token, contract and offer changes establish independent baselines. Missing observations clear history. Duplicate IDs, multi-row replay, last-12 FIFO, newest-other reference selection, legacy independently updated markers, return shapes and enum/string values are preserved.

No changes to Main, HUD layout, simulation, navigation actions, damage, energy, economics, State/Store, v1 schema/loading, scores or sidecars. Application version uses the existing `config/version="0.2.53"` convention without a leading v.

## Files

- `src/storm_marker_trends.gd`: independent singleton baseline and exact duplicate no-commit path.
- `tests/stage87_singleton_storm_trend_test.gd`: pure lifecycle, successive deltas, exact duplicate history, time/sequence conflicts and precedence, identities, missing/wrong/non-finite fields, unsafe arithmetic, input/result ownership, dictionary order, refresh cadence, bounded FIFO and legacy multi-marker behavior.
- `tests/stage87_singleton_storm_trend_app_test.gd`: executes all Stage 50 scenarios and its inherited Stage 46/47 helpers in their existing order, then adds real paid launches from old v1 and explicitly enabled damage-control campaigns. Real native O observations supply public records. A clearly synthetic singleton projection temporarily supplies those records/results to the existing Main `_publish` path; production FIFO arrays are restored before gameplay input or simulation advances. Cockpit text/tooltip show measured movement, then neutral duplicates; refreshes preserve visible/event state. The production duplicate gate also preserves its previously measured FIFO trend. This fixture introduces no production singleton collection mode.
- `tools/regression.py`: exactly two registrations appended once at the end, with all prior registrations and execution logic preserved.
- `project.godot`: version only.
- `docs/task-plan.md`: append only; this stage document is new.

## Executed verification

Official engine: `4.3.stable.official.77dcf97d8`, headless with Dummy audio. Final commands executed from the project directory:

```sh
/usr/bin/python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage87_singleton_storm_trend --suite stage87_singleton_storm_trend_app --evidence-dir /tmp/stormline-s87-worker-wugdy0iv/final
python3 -B -X utf8 -m unittest discover -s tools -p 'test_*.py' -v
```

The existing runner supplies `--headless --audio-driver Dummy --path <project>` and explicit `--log-file` `.txt` files to each selected script, with an isolated temporary profile. Neither an editor import nor smoke/export probe was launched by the selected-suite run.

| Final check | Measured assertions/tests | Exit | Diagnostics |
| --- | ---: | ---: | ---: |
| New pure suite | 1,337 | 0 | 0 |
| New application suite, including retained Stage 50 coverage | 4,659 | 0 | 0 |
| Python regression/export-tool unit tests (mocked processes) | 12 tests | 0 | 0 |

The two final Godot entries total **5,996 focused assertions, zero failures**. This is a focused count, not a default-regression total. Final runner summary: `passed=true`, `full_regression=false`, `sources_unchanged=true`, `unexpected_player_files=[]`; both script exit codes and diagnostic counts are zero. Both scripts parsed and ran under Godot 4.3. Existing v1 load and paid launch preserve damage opt-in, archive/backup bytes and economic revision during observation/presentation. Quickplay retains exactly black-tide, needle-bank and cross-current; no score/sidecar writes occurred.

An earlier run used the same command with evidence directory `/tmp/stormline-s87-worker-wugdy0iv/focused`. It executed 1,337 pure assertions with one new unsafe-arithmetic fixture failure and 4,659 application assertions with zero failures. The extremely small time literal did not reliably reach the expected arithmetic branch. Only that new fixture was corrected to a representable `1.0e-305` interval with a bounded `1.0e7` displacement, producing non-finite speed and the existing `unsafe_arithmetic` result. The final run above passed the unchanged assertion. Earlier/repeated counts are excluded from the final focused total.

## Preservation and limits

All existing test files and historical documentation remain byte-for-byte unchanged; the task plan retains its exact original prefix. All prior SCRIPT_SUITES entries remain in order; the final collection has 106 unique scripts and every registered test file exists. Existing assertions/functions/thresholds were not removed or weakened. Changed text is UTF-8 LF with no invisible format/zero-width characters. A non-Git content/hash review confines deliverables to the seven files listed above; temporary evidence/profiles were read back and removed from the worker scratch directory, with no runtime artifacts delivered.

**Final complete default-regression assertion count: not measured.** The session explicitly prohibits running the full default `tools/regression.py` gate inside this worker and limits execution to one or two targeted scripts. Accordingly, the requested single default run, zero-diagnostic full result and **>=197620** assertion ratchet remain pending. No focused, repeated or historical counts are added to claim that gate passed; all previous suites remain registered and intact. Other existing suite entrypoints were not independently executed. This is not complete-stage acceptance.

No GUI client, desktop automation, human play, real desktop rendering/layout acceptance, independent editor import, export, PCK, EXE, ZIP, packaging, web build, external service, Git commands, parent-directory access, remote synchronization or publishing was performed. Synthetic public records and the singleton HUD boundary fixture are explicitly distinguished from real simulated motion and paid archive operations. Headless label/text checks do not establish rendering quality or balance.
