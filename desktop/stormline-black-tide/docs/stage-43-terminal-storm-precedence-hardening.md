# Stage 43 (0.2.12) — Terminal Storm Precedence Hardening

- Mode: `stabilization`
- Scope: preserve the Stage 42 failure ranking and final-tick effects while making the existing terminal lock authoritative at every simulation entry point. Added explicit boundary coverage and registered the Stage 42 precedence suite in the standard runner.
- Files changed: `src/storm_sim.gd`, `tests/terminal_storm_event_precedence_test.gd`, `tools/regression.py`, `project.godot`, `docs/task-plan.md`, and this document.
- Preserved contracts: all three quickplay contracts; event names and precedence; physical and energy mutation timing; terminal wording and notification identity; success/failure reports; v1 saves, save paths, history, Store/CAS, and public APIs. No new persistence or gameplay fields.
- Corrected boundary: previously, a late caller changing `phase` after a real terminal could advance physics or docking despite the latched event. Both entry points now return before mutation when the existing lock is set. Resolution also returns immediately while locked, and the equivalent direct-failure guards are combined. The precedence table explicitly documents its insertion-order contract. Project metadata corrects the stale `0.2.11` value to the requested `0.2.12`.
- Added coverage: all 1,956 request permutations retain their exact candidate diagnostics when resolved; empty/unknown causes and empty direct-failure strings; already-terminal phases; zero, negative and nonfinite time; zero/negative resource or deadline boundaries; malformed controls versus neutral input; and locked success/failure after late phase mutation. Existing assertions remain intact, with no suite removed or bypassed.
- Focused validation (Godot 4.3, `--headless --audio-driver Dummy`, isolated temporary profiles and explicit logs outside the project): `tests/terminal_storm_event_precedence_test.gd` passed, 23,873 checks, 0 failures; `tests/robustness_test.gd` passed, 10,027 checks, 0 failures. Neither run reported parser/runtime diagnostics or unexpected player files.
- The two actual focused runs total **33,900 assertions**, exceeding the required 33,671 floor. This is a measured focused total, not a full-regression result. The historical pre-stage full-regression count is 33,671; it was not independently rerun in this worker.
- The existing registered runner contained 47 script suites plus import and smoke checks (49 checks total), but omitted the existing Stage 42 precedence file. Registering that file gives 48 script suites and 50 checks; no new suite file was added. All original registered checks remain in their original order. The complete runner was not run because the short-session instruction explicitly prohibits it and caps this worker at two targeted Godot scripts. Full regression, quickplay journeys, v1 fixture loading, and save-related suites still require final verification; their source files were not changed.
- No GUI, visual/audio review, manual play, package export, or release was performed.
- Next work: run the registered full regression in its normal isolated QA workflow and record the measured suite/assertion totals before treating Stage 43 as fully verified.

Commands executed from the project root (each process received its own environment from `tools/regression.py::isolated_environment`; `GODOT_SILENCE_ROOT_WARNING=1`):

```sh
godot4 --headless --audio-driver Dummy --path "$PWD" --log-file /tmp/stormline-stage43-ncyc41f0/terminal_storm_event_precedence-engine.log --script res://tests/terminal_storm_event_precedence_test.gd
godot4 --headless --audio-driver Dummy --path "$PWD" --log-file /tmp/stormline-stage43-ncyc41f0/robustness-engine.log --script res://tests/robustness_test.gd
```

Temporary stdout, engine logs, per-suite result JSON, and the local before/after audit are under `/tmp/stormline-stage43-ncyc41f0/`. No logs or temporary test scripts were written into the project. Final local audit checked the six-file scope, preservation of all prior test lines and registered suites, UTF-8/LF text, and absence of invisible watermark characters. No Git commands, parent-directory inspection, commit, push, or network operation was performed.
