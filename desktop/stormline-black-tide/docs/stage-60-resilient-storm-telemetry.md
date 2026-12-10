# Stage 60 / v0.2.27: Resilient Storm Telemetry Presentation

Stage 60 adds a presentation-only validation boundary in `src/storm_hud.gd`. `present()` and all signals retain their existing contracts. The existing damage and energy rows consume optional data independently; one malformed block cannot interrupt screen, audio, mission, clock, gauges, storm/wind, navigation, radar, or voyage updates, or the other valid row.

## Production behavior

A missing, null, wrong-type, or incomplete `damage_control` or `energy_budget.rate` is treated like an absent block: only its existing row is hidden. As before for absent blocks, hidden label text is retained internally; it is not displayed as current telemetry. There is no new panel, control, report surface, placeholder, cache, or persistent field. Every call recomputes visibility, so the next valid block immediately restores the original text and colors.

The small `_telemetry_fields` / `_telemetry_number` boundary checks actual Variant types before accessing dictionary fields or converting numbers. Consumed numeric fields must be int/float, finite and nonnegative; bools, numeric strings, StringNames, arrays, dictionaries, vectors, null, negative values, NaN and either infinity are rejected. Finite zero, including signed zero, remains valid for energy rates. Pump flags must be actual bools. The damage row requires propulsion_response, propulsion_energy_multiplier, water, inflow, pump_draw, breach, sealed, kits, patch_progress, pump_on and pump_active. `patches_used` retains its existing absent-field zero default, but a supplied invalid value hides the damage row. The energy row requires only the three displayed rate fields, total/flood/pump. Unused rate members and spent are not prerequisites. Extra fields are ignored. This is validation of consumed presentation data, not save validation, numeric clamping, or a new consistency check against the simulation/economy.

Formatting and guidance statements for complete valid input are unchanged. Tests pin the full damage/guidance and energy strings to literal prior output, including pump branches, and compare observable text, visibility and color through malformed/repeated/copied updates and recovery. Presentation before readiness still does nothing; readiness still initializes briefing. Unknown-screen fallback, normal paused presentation, expedition pause-overlay early return and debrief dispatch retain their previous behavior. No required top-level validation or gameplay field access was relaxed.

## Compatibility and changed files

Only `src/storm_hud.gd` changes production logic. `src/main.gd` already publishes a copied simulator snapshot through `hud.present(hud_view)`; its construction and entry point remain unchanged. Sim, Damage, Catalog, State, Store/CAS, economy, three quickplay contracts, v1/older saves, optional damage opt-in, energy calculation, records/sidecars, voyage observers, pause/focus/input and existing layout remain unchanged. No network, credentials, external service or web file was added.

Changes: the HUD; new `tests/stage60_resilient_storm_telemetry_test.gd` and `tests/stage60_resilient_storm_telemetry_app_test.gd`; two appended SCRIPT_SUITES entries in `tools/regression.py`; application version 0.2.27 in `project.godot`; this document; and an append-only Stage 60 section in `docs/task-plan.md`. No historical stage document or existing test is edited.

## Focused verification actually executed

Official `4.3.stable.official.77dcf97d8`, headless, Dummy audio, explicit absolute engine logs and isolated profile:

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage60_resilient_storm_telemetry --suite stage60_resilient_storm_telemetry_app --evidence-dir /tmp/stormline-stage60-qa-fixed
python3 -B -X utf8 -m unittest discover -s tools -p test_regression.py -v
```

Only two targeted Godot script entries were executed successfully, both through the unchanged normal runner. The new component entry extends the existing presentation-lifecycle test and calls its complete original `_run()` after the new checks. The new application entry likewise executes the complete existing energy-feedback application `_run()`. Original test files and entry points remain registered and unmodified. No subset of either retained suite is substituted. The Python runner tests use external temporary directories and mocked subprocesses, not extra Godot runs.

| Registered entry | Stage 60 checks | Complete retained checks | Final cumulative checks | Failures / diagnostics |
| --- | ---: | ---: | ---: | --- |
| stage60_resilient_storm_telemetry | 1,066 | 125 presentation lifecycle | 1,191 | 0 / 0 |
| stage60_resilient_storm_telemetry_app | 649 | 1,044 energy feedback app | 1,693 | 0 / 0 |
| Total | 1,715 | 1,169 | 2,884 | 0 / 0 |

Intermediate `new checks` lines are subsets of each final cumulative line and must not be counted twice. Python validation separately passed all 7 tests. Final runner evidence is `/tmp/stormline-stage60-qa-fixed/summary.json`: passed=true, sources_unchanged=true, full_regression=false, zero diagnostics and no unexpected player-profile artifacts. Successful execution verifies parsing of all modified/added GDScript and its actual scene dependencies; a separate editor import was not run.

The deterministic matrix covers absent/null/wrong-type blocks; a missing rate; null/scalar/array/incomplete rate dictionaries; every consumed numeric member missing or malformed; booleans/nonnumeric/nonfinite/negative members; real zero rates; invalid pump flags; missing/default and malformed patch count; changed unrelated telemetry; repeated updates; nested copy ownership; recovery; before/after readiness; existing screen dispatch and overlay branches. The real-app matrix uses an actual saved, paid damage-enabled expedition, four real simulation steps and an active voyage segment. Only copied public presentation payloads are malformed through the actual HUD `present` entry point; the model is never forged. Normal `main._publish` restores the exact golden projection after each case. Simulation, campaign revision/economy, archive/backup bytes, absent score files/sidecars and voyage/review observer state remain unchanged. Actual focus loss freezes the model and resume restores the valid HUD without advancing simulation. Retained checks additionally run natural successful/overload quickplay voyages and untreated/pump/seal expedition outcomes. These are headless app journeys, not human gameplay.

## Failure record, preservation and assertion ratchet

An initial Python file-creation command used a `Path.write_text(newline=...)` argument unsupported by the local Python. It created neither test file. The first runner attempt (`/tmp/stormline-stage60-qa/summary.json`) consequently failed both selected entries before executing any assertions, with 6 deduplicated missing-script diagnostics per entry. The files were then added using the patch tool. The next run passed all 2,884 assertions with zero diagnostics; no QA assertion failure or GDScript parser failure occurred. Failed evidence is retained outside the project.

All 71 existing `tests/*.gd` / `tests/*.cjs` files are byte-identical to their pre-edit SHA-256 values. All historical documents are unchanged, and the task-plan prefix is preserved. The original 64 suite registrations retain their exact order, with only two appended: 66 distinct scripts / 68 default checks including import and smoke_tool. Every registered script path exists. No assertion, function, test or suite was deleted, weakened, skipped or renamed. Registration logic, diagnostic handling and assertion semantics are unchanged.

The commander's Stage 59 floor of 95,955 is inherited evidence. Preserving that floor and adding the 1,715 measured Stage 60 checks gives a conservative retained-plus-new lower bound of **97,670**, above 95,956. This is an additive preservation argument, not a measured full-regression total; the 1,169 rerun retained checks are not added again. This worker actually measured only 2,884 Godot assertions and 7 Python tests. Complete default regression is prohibited by the short-session instruction and remains an integration gate; no full-regression pass is claimed.

All edited/added text is UTF-8 LF with no invisible format/watermark characters. Pre/post hashes, registry validation and text audit are recorded in `/tmp/stormline-stage60-final-audit.json`. Newly generated retained-suite artifacts are moved to `/tmp/stormline-stage60-generated/`; logs, profiles and evidence remain outside the source set. No workspace .log or .tmp file was created by these commands.

Not run: complete regression, independent editor import, separate legacy damage-control/application suite entry, PCK/export probe, desktop GUI/automation, human playtest, game EXE/ZIP, website build/deployment or remote synchronization/readback. Git and parent-directory access were not used, as explicitly required for this worker. No stage synchronization, binary release or complete game acceptance is claimed.
