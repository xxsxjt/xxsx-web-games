# Stage 61 / v0.2.28: Survey Completion Range Integrity

Survey sampling ran before movement integration. At progress 0.999, 12.99 m from the current station, an outward velocity of 3 m/s and a 1/30 s scanning step could credit a sample even though integration moved the vessel beyond the 13 m radius.

## Production behavior

`step()` passes `_update_tide_sample()` the displacement computed from the existing survey velocity and capped simulation dt. The completion guard world-clamps position plus that displacement, matching the integration endpoint subsequently committed by movement. The optional displacement defaults to zero, preserving the original four-argument helper entry point and its current-position semantics. Only when the existing completion threshold (`1.0 - 1e-9`) is reached does the new guard require that endpoint to be within the current station's radius. Distance exactly equal to `Catalog.TIDE_RADIUS` remains valid; the rejection comparison remains strict `>`.

If that completion attempt ends outside, the current hold resets to zero, the completed-station count stays unchanged and no `tide_sample` event is emitted. Scanning again inside can build a fresh uninterrupted hold and complete the same station. Previously completed stations remain intact. Ordinary partial-progress ticks retain their original pre-movement eligibility and increment; a subsequent outside-start tick still resets them as before.

The endpoint is the existing clamped movement integration endpoint, evaluated before the unchanged reef response. No sampling event, tow handling, movement, collision or terminal-resolution code is reordered. Initial-position eligibility, both-endpoint speed checks, scan-held/release semantics, sensors, completion tolerance, station identity/reset, sonar expenditure and snapshot shape are unchanged. Successful sample events still precede a simultaneous tow denial. A sample still does not itself lock the capsule, attach a tow, deliver a chart or grant its settlement reward.

Quickplay remains exactly three contracts. No persistent field, v1 schema, campaign/economy/settlement rule, HUD, navigation, damage control, records, audio, random input or wall-clock input was added or changed.

## Changed files

- `src/storm_sim.gd`: pass the integrated endpoint and guard only the completion transition.
- `tests/stage61_survey_completion_range_integrity_test.gd`: 96 new production-step assertions.
- `tools/regression.py`: append the new suite; retain all prior registrations and runner behavior.
- `project.godot`: application version 0.2.28.
- `docs/task-plan.md`: append the Stage 61 record.
- `docs/stage-61-survey-completion-range-integrity.md`: this implementation and evidence record.

## Focused verification

Executed through the existing runner with official Godot `4.3.stable.official.77dcf97d8`, headless and Dummy audio:

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 \
  --suite tide_survey --suite stage61_survey_completion_range_integrity \
  --evidence-dir /tmp/stormline-stage61-range-final-t2fgyfa9/qa
python3 -B -m unittest discover -s tools -p test_regression.py -v
```

| Check | Assertions/tests actually run | Failures | Runner diagnostics |
| --- | ---: | ---: | ---: |
| New Stage 61 suite | 96 | 0 | 0 |
| Existing `tide_survey` suite | 51 | 0 | 0 |
| Targeted Godot total | 147 | 0 | 0 |
| Python runner tests | 7 | 0 | N/A |

The new suite exercises both A and B: the reported outward crossing, continued outside scanning, full 75-step Search recovery without stale completion, an in-range control, inward motion from the boundary, stationary exact-radius completion, strictly outside rejection, ordinary partial progression, scan release, event counts/order and absence of capsule/tow/delivered-path effects. Geometry and near-complete progress assignments are explicit fixtures. Boundary and scan-release fixtures remove ambient weather/flow using a test subclass; integration, sampling and event handling remain production methods. Other cases use the unmodified production simulator with its weather and flow.

The existing suite retains all 51 assertions, including sampling/range/speed/loadout/reset fixtures, settlement and local-current checks, and input-only safe/high chart voyages. Both model voyages succeeded: 5,374 steps / 89.57 s and 5,450 steps / 90.83 s. These are simulator journeys, not desktop playtests.

Evidence is `/tmp/stormline-stage61-range-final-t2fgyfa9/qa/summary.json`, with explicit engine log files and an isolated user profile. The runner reports unchanged source hashes during execution and no unexpected player files. The first runner invocation stopped at evidence-directory creation because `/tmp/stormline-stage61-qa` already existed; it launched no engine or test. A newly allocated evidence parent resolved that preflight failure. The final invocation above executed exactly the two selected Godot scripts. An earlier selected run passed 144 assertions; the final call-site scan then identified the original four-argument call in `observation_integrity_test.gd`. The displacement argument was made optional and three direct-helper compatibility assertions were added. The final rerun passed 147 assertions. Repeated retained checks are not counted as new coverage.

## Preservation and limitations

Pre-edit hashes confirm all 73 existing test/helper files remain byte-for-byte unchanged. All 66 prior suite registrations retain their exact order; only the new suite is appended, giving 67 distinct scripts / 69 default checks. Every registered script exists. No existing assertion, test function or suite was removed, weakened, renamed or skipped. Runner code differs only by the appended registration. Prior stage documents are unchanged and the task plan retains its complete prior byte prefix. Modified/added text is UTF-8 LF with no invisible format/watermark characters.

The commander's **98,839** assertion floor is inherited, not measured here. Preserving the old tests and adding 96 measured new assertions yields a retained-plus-new lower bound of **98,935**; this is a preservation calculation, not an observed full-suite total. The final selected run measured the 147 Godot assertions above; the earlier 144 executions are repeated coverage and are not added to the assertion lower bound. The seven Python tests also passed. Full regression and its actual total remain an integration gate.

Not run: full regression, other independent survey/application/simulation suite entries, standalone editor import, GUI/human playtesting, PCK/export probes, EXE/ZIP generation, website work, Git or remote synchronization/readback. Logs and temporary evidence are outside the workspace under `/tmp`; no workspace `.log` or `.tmp` file was written. No parent directory was accessed.
