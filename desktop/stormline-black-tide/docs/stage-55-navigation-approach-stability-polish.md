# Stage 55 / v0.2.22: Navigation Approach Stability and Polish

This stabilization stage preserves Stage 54's navigation approach contract. It adds no gameplay, controls, screens, persistent fields, history, prediction, ETA, steering, safety verdict or arrival behavior.

## Scope and compatibility

- `src/navigation_approach.gd`: validate Variant types before explicit String/int/Vector2 conversion, use typed vector subtraction, and name the existing identity-match predicate. Identity loss still clears the identity and requires accepted reselection. Bad ship/time/arithmetic samples still clear only samples, interval and minimum. All existing neutral reasons, Chinese text, line breaks, precision, signed subprecision rates, interval duration, simulated age and minimum rules remain unchanged. The observer remains scene-free, disk-free and bounded; returned views remain defensive copies. Existing reset and number-formatting helpers are retained.
- `src/storm_hud.gd`: enable text clipping on the existing native route OptionButton. Disabling fit-to-longest-item alone still lets the selected long label increase its minimum width. The selected item now fits the original 400 px card while retaining its full item/menu text. No label wording, panel, control, focus mode, N/B/C behavior, range/bearing/near cue, directed leg or radar information changes.
- `tests/navigation_approach_test.gd` and `tests/navigation_approach_app_test.gd`: add public-input recovery, identity, copy and layout assertions to their existing entries. Every pre-existing test statement, function and inherited suite call is retained in order.
- `tools/regression.py`: captured output and explicit engine log filenames use `.txt` instead of `.log`, permitting the required project-contained validation without forbidden workspace `.log` files. Timeouts, failure/diagnostic checks, isolation, player-artifact scanning, source fingerprints and default/selected suite behavior are unchanged. `tools/test_regression.py` adds suffix assertions to its existing clean-cache test.
- `project.godot` and `README.md`: synchronize version 0.2.22; this document and the appended current section in `docs/task-plan.md` record the actual scope and checks.

The main adapter, expedition HUD and public-navigation integration were inspected and left unchanged. Observation still consumes the actual running expedition physics snapshot; publication does not sample. Pause/focus loss freezes simulation, age and displayed text. Rejected actions and unsuccessful/canceled/conflicted launches do not establish measurements. Original C/final-B, terminal success/failure, dock return, restart, reload, new-campaign and quickplay cleanup remains in force.

The simulator, snapshots, three quickplay contracts, scoring, records, sidecars, economy, Catalog/Damage/State/Store/CAS, v1 schemas, save read/write behavior and opt-in extension handling are unchanged. No scenes are changed. CAS retains its existing limits.

## Validation actually executed

Official **Godot 4.3.stable.official.77dcf97d8**, headless/Dummy, two selected existing script entries only. The following wrapper was executed from this project after creating the fresh `tools/.stage55-runtime/` scratch directory and its `.gdignore`. All Python temporary fixtures, isolated engine profiles, captured output and `.txt` engine logs stayed in the project; the scratch directory was removed after inspecting results. No generated evidence files were added under `docs/`.

```python
# Executed with: python3 -B - <<'PY'
from pathlib import Path
import os, sys, tempfile, unittest, subprocess, json
root = Path.cwd()
runtime = root / 'tools/.stage55-runtime'
python_temp = runtime / 'python-temp'
python_temp.mkdir()
os.environ['TMPDIR'] = str(python_temp)
tempfile.tempdir = str(python_temp)
sys.path.insert(0, str(root / 'tools'))
result = unittest.TextTestRunner(verbosity=2).run(
    unittest.defaultTestLoader.discover('tools', pattern='test_regression.py'))
(runtime / 'python-result.json').write_text(json.dumps({
    'tests': result.testsRun, 'failures': len(result.failures),
    'errors': len(result.errors)}) + '\n', encoding='utf-8')
if not result.wasSuccessful():
    raise SystemExit(1)
command = [sys.executable, '-B', 'tools/regression.py',
           '--godot', '/usr/local/bin/godot4',
           '--suite', 'navigation_approach',
           '--suite', 'navigation_approach_app',
           '--evidence-dir', str(runtime / 'qa')]
print('COMMAND:', ' '.join(command), flush=True)
raise SystemExit(subprocess.run(command, cwd=root).returncode)
# PY
```

| Executed entry | Measured assertions/checks | Failures | Diagnostics | Added over the same Stage 54 entry |
| --- | ---: | ---: | ---: | ---: |
| navigation_approach | 2,105 | 0 | 0 | 247 |
| navigation_approach_app | 3,986 | 0 | 0 | 168 |
| Focused total | **6,091** | **0** | **0** | **415** |

The seven Python regression-tool tests also passed. The two Godot scripts exited zero on their only execution this stage. The runner reported `passed=true`, `sources_unchanged=true` and empty unexpected-player/score artifact lists. Engine and captured output contained no warnings, parse/runtime errors, invalid-node diagnostics or test failures. Inherited suite print lines share their entry's counter and are not additional executions or extra totals.

New unit coverage checks wrong-type and nonfinite samples, neutral reason/wording, removal of old minima and unfinished windows, no bridging on recovery, identical samples, same-time equal-range/different-position conflicts, backward time, fresh baselines after conflicts, exact-zero minima, valid negative simulation timestamps, positive/negative subprecision direction with aging, strict identity invalidation and accepted reselection, collecting/measured view mutation, and repeated cleanup. All original arithmetic-overflow and bounded-state tests remain active.

New application coverage exercises malformed public ship/time/target values through the real adapter, permanent target invalidation, same-time duplicates/conflicts, recovery and repeated cleanup/publication. The retained journey still tests failed/canceled/CAS-conflicted launch gates, actual native controls and N/B/C, held/echo suppression, measured display freeze during focus/pause, all existing lifecycle cleanup and quickplay exclusion. The genuine saved legacy-v1 journey again completed **681 control steps / 11.350 simulated seconds / 7.974 m range**, with every step compared to the independent simulator and save bytes unchanged.

The existing concurrent damage/energy/leg/segment/storm-marker/docking fixture remains active. Added native long-option and label/button geometry assertions pass at **960x600, 1280x720, 1440x900 and 1920x1080**: the card stays within its original width and viewport, all five labels fit, N/B/C remain in bounds and do not capture driving focus, and the segment card remains below navigation. These are headless native-control geometry checks, not desktop rendering or human acceptance.

## Preservation, assertion floor and remaining checks

Before edits, SHA-256/contents/function-name baselines were captured for all **160** existing source, test, scene, tool and document files. Final content comparisons preserve every existing file; only the two approach test scripts and regression-tool test receive additions, with all original statements/functions retained. Every other existing test is byte-identical. All **59** registered suites retain their exact order, have unique names and resolve to existing `tests/<suite>_test.gd` paths. No suite is removed, skipped or newly registered. Historical documents are byte-identical; the old task plan remains an exact byte prefix. Modified/added text is UTF-8 LF without invisible format/watermark characters. Production diff inspection confirms the compatibility boundaries above.

The commander's supplied full-QA baseline is **90,075**. This stage retains existing assertions and measures **415 additional Godot assertions** in the same two entries, giving a preservation-based integration floor of **90,490**. **90,490 is not a measured full-suite total.** This worker was explicitly prohibited from running full/default regression. The supervising process must run every registered suite and measure at least **90,490**, preserving any higher baseline. The actually measured count here is **6,091**, and the remaining pre-existing suites have not been rerun independently this stage.

Full/default regression, independent editor import, GUI/desktop rendering/focus/font-platform acceptance, human playtesting, resource/export probes, PCK/EXE/ZIP, binaries, web builds/deployment and remote synchronization/readback were not run. No Git command, parent-directory access or external file creation was performed. No existing documentation/test file was deleted, emptied, renamed or truncated; no audit-rejected evidence paths were created. This records focused stabilization only and does not claim full release verification.
