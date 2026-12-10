# Stage 46 / 0.2.14: Storm Marker Trends Visual Integration

Mode: `feature`. Targeted headless validation completed on 2026-12-11 with
official `4.3.stable.official.77dcf97d8`. Full regression and human desktop
acceptance were not executed in this isolated short session.

## Scope and actual behavior

The Stage 45 public marker projection existed, but this checkout had no marker
adapter in main or mounted marker HUD. This stage connects it to paid expedition
runtime and hardens its numeric transition rules. A marker is a manually sampled
**ship position**, with its original simulation timestamp, public storm reading
and wind. It is not a storm center. Existing recorded positions never move under
the same sequence, so normal recorded markers correctly show `趋势待观察`.
Approach/recede/drifting labels describe updated observations only; their moving
display fixtures are explicitly synthetic and do not establish real storm motion.

Successful persisted departure initializes the existing observer from the real
snapshot. O records that current whitelisted snapshot during expedition driving.
Key echo/held presses, paused screens and quickplay cannot record; the observer
also rejects duplicate simulation times. No save action follows a marker key.
The existing capacity of 12 records and FIFO eviction remain intact.

The cockpit receives `observed_storm_markers.view()` plus its compact formatted
summary. Its existing segment status label shows the latest sequence and trend;
its existing tooltip contains the complete enriched projection. Expedition pause
and debrief mount the full projection and parallel per-sequence trend readings
inside the existing scrollable SegmentPolicy label. `expedition_hud.present()`
deep-copies the records/trends projection, including nested dictionaries. The
formatter also checks sequence/index correspondence and shows a neutral trend
for mismatched or missing parallel rows. No panels, widgets, radar geometry or
radar data were added. The existing O instruction is now connected to real input.

Pause freezes markers, return to dock and archive reload clear them, and quickplay
mission reset clears them. Actual new expedition departure starts a new identity.
Debrief retains observations until return to dock. This is memory-only state;
old v1 campaigns without damage-control extensions can use the same adapter.

## Deterministic numeric contract

- The first valid observation establishes a baseline. Later observations compare
  against the retained previous snapshot before committing the replacement.
  Equal time/position is neutral `duplicate`; conflicting positions at equal time
  drop the baseline. Time regression is neutral and starts a fresh baseline at
  the regressed observation. Identity changes, disappearance and malformed rows
  cannot bridge earlier observations.
- The comparison boundary explicitly rejects nonpositive or nonfinite elapsed
  time as `invalid_interval`, before division. Unsafe movement or radial
  arithmetic returns `unsafe_arithmetic` and drops the affected baseline.
- Valid results expose `elapsed_s`, signed `displacement` in east/south metres,
  `distance_m`, `speed_mps`, `bearing_valid`, `bearing_degrees`, and radial
  reference availability/sequence/speed. Bearing is clockwise from north:
  `atan2(east, -south)` wrapped into [0,360). Zero displacement has speed zero
  and no valid bearing.
- Speed <=0.05 m/s is stationary. Moving observations use the newest other
  uniquely identified valid marker in the same token/contract/offer identity.
  Time wins; greater sequence breaks ties. Duplicate IDs, regressing reference
  times and conflicting same-time reference positions are excluded. Baseline
  and unchanged recorded points remain usable fixed references.
- Radial speed is `(distance_current - distance_previous) / elapsed_s`, with
  both distances measured from the selected recorded reference position.
  Strictly below -0.05 m/s is approaching; strictly above +0.05 is receding;
  remaining movement is drifting. Without a reference, movement is drifting
  and radial availability is false. Reference sequence is shown for approach
  and recession. Thresholds and classification never depend on display size.
- Invalid results have `valid=false`, a reason, neutral state, finite zero
  numeric placeholders and false bearing/reference availability. Existing
  normalization limits, invisible-character exclusions, bounded retention and
  input/output isolation remain. Display values retain fixed precision and
  the existing speed cap; no prediction or safety guarantee is inferred.

Sim, Catalog, Damage, State, Store, Records, Review, Navigation, v1 projection,
save paths, CAS, sidecar, history, work-order rules and the three quickplay
contracts are unchanged. Main edits are confined to presentation/input/lifetime
adaptation; no simulation observation is mutated to generate movement feedback.

## Changed files

- `src/storm_marker_trends.gd`: explicit compare-before-commit transitions,
  defensive interval/arithmetic checks and valid reference filtering.
- `src/main.gd`: expedition observer, O input and HUD/lifecycle projection.
- `src/expedition_hud.gd`: deep-copy projection and shared bounded summary/full
  parallel trend formatter mounted in the existing long label.
- `src/storm_hud.gd`: append compact marker summary to the existing live label.
- `tests/storm_marker_trends_test.gd`: additive transition, interval, zero-output,
  reference ordering/identity and unsafe-reference checks.
- `tests/expedition_app_test.gd`: additive real-app integration function, also
  invoked before its preserved original campaigns.
- `tests/storm_marker_visual_integration_test.gd`: focused registered entrypoint
  for that additive app function, without running the original full journeys.
- `tools/regression.py`: append the new suite, preserving all 50 original entries.
- `project.godot`: version 0.2.14. README adds only the current version reference;
  task-plan appends Stage 46. Historical documents and AGENTS are unchanged.

## Actual tests and evidence index

Each of these two scripts ran once, headless with Dummy audio, explicit absolute
engine logs, captured stdout/stderr and a separate fully isolated profile:

```sh
/usr/local/bin/godot4 --headless --audio-driver Dummy --path "$PWD" --log-file /tmp/stormline-stage46-focused/storm_marker_trends/engine.log --script res://tests/storm_marker_trends_test.gd
/usr/local/bin/godot4 --headless --audio-driver Dummy --path "$PWD" --log-file /tmp/stormline-stage46-focused/storm_marker_visual_integration/engine.log --script res://tests/storm_marker_visual_integration_test.gd
```

The subprocess harness ran as `python3 -B -X utf8`. It checked the exact engine
version, imposed a 95-second script timeout, and gave each suite separate absolute
APPDATA, LOCALAPPDATA, TEMP, TMP, USERPROFILE, HOME, XDG_DATA_HOME, XDG_CONFIG_HOME
and XDG_CACHE_HOME directories under its evidence folder. Test archive fixtures
were created under that isolated absolute TMP and removed by the focused suite.
No test logs or temporary files were written into the project workspace.

| Script | Measured assertions | Failures | Exit |
| --- | ---: | ---: | ---: |
| storm_marker_trends | 509 | 0 | 0 |
| storm_marker_visual_integration | 208 | 0 | 0 |
| Actual targeted total | 717 | 0 | |

Neither output contains warnings, parser errors or runtime errors. Tests cover
fractional intervals and an independent 6-8-10 displacement oracle, finite neutral
results, newest-reference tie breaking and invalid reference exclusion. App tests
use real saved departures, O input, duplicate times, 12-point retention/eviction,
pause/resume, return to dock, old v1 archives, HUD label wording and deep copies.
Four synthetic movement classes are passed through the same actual HUD labels.
Existing geometry assertions run at 960x600, 1280x720, 1440x900 and 1920x1080 for
the live cockpit and paused twelve-record long label. These are native headless
layout assertions, not screenshots or human visual acceptance.

Local evidence (outside the workspace):

- `/tmp/stormline-stage46-focused/baseline.json`: pre-edit file SHA-256 values,
  original test function names and 50-suite registration.
- `/tmp/stormline-stage46-focused/results.json`: exact resolved engine commands,
  isolated profile paths, stdout/stderr, measured checks and exit codes.
- The two absolute `engine.log` paths in the commands above.
- `/tmp/stormline-stage46-focused/preservation.json`: changed file inventory,
  existing test/function/suite preservation and UTF-8/LF/invisible-character scan.
- `/tmp/stormline-stage46-focused/evidence-index.json`: final changed-source
  SHA-256 values, evidence references and measured versus inherited QA counts.

## Assertion ratchet and validation limits

All 57 existing GDScript/CJS test files are retained. Only the requested trends
and expedition-app tests are extended; their old functions/assertions remain.
The original 50 suites keep their order, and every registered suite has a matching
test script. The new registration gives 51 script suites, plus import/smoke.
The trends suite increases from the documented 459 assertions to 509; the new
focused suite contributes another 208. The original expedition-app suite also
invokes the added integration checks without replacing its old campaigns.

Relative to the inherited Stage 45 count of 58188, the registered expected total
is **at least 58446 = 58188 + 50 + 208**, before the additional assertions now
executed by expedition_app. Thus the >=58188 assertion budget is preserved by
additive tests and registrations. That inherited whole-run count is conditional:
**717 is the only measured total for this session**. Full-suite success and the
actual full assertion count require the final integration runner; they are not
claimed here. The user explicitly prohibited the full regression runner and
workspace `.log`/`.tmp` output, so it was not run. No GUI, EXE/ZIP/PCK export,
web build, parent-directory access, Git command or remote sync occurred.


## Audit correction: preserved trends-visual suite (2026-12-11)

The audit identified the absent protected path
`tests/storm_marker_trends_visual_integration_test.gd`. That path now contains a
substantive executable suite. The existing
`tests/storm_marker_visual_integration_test.gd` also remains intact; neither is
renamed or substituted for the other. Both are registered. The runner has
**52 script suites**, and every registered script exists. Existing test
functions and all historical documentation remain present. This correction
supersedes the earlier 51-suite inventory above without removing that record.

The restored suite exercises the complete additive real-expedition test function
from `expedition_app_test.gd`, plus its own public-projection checks: a baseline
followed by a positive interval, all four movement classes, signed east/south
movement and north-zero bearing, explicit radial reference labels, repeat-time
neutralization, formatting purity, malformed/misaligned parallel rows, and real
collection reset/isolation. All moving positions are labelled synthetic. Real
fixed ship-position records continue to show a neutral observation label.

The HUD formatter now accepts absent/null parallel arrays and malformed trend
rows as unavailable data. It retains the existing deep copies and sequence
alignment, and reuses the same long/compact label geometry. No new panel,
control, radar geometry or persistence field is introduced. Additional unit
checks exclude malformed newest reference candidates while preserving the next
valid same-identity reference. The real-app test adds neutral-label assertions
for incomplete parallel projections. No existing test function or assertion is
removed, replaced, weakened or skipped.

Exactly two targeted scripts were run for this correction with official Godot
`4.3.stable.official.77dcf97d8`, headless/Dummy, a 55-second timeout per script,
absolute engine logs and separate complete isolated profiles. The harness ran
as `python3 -B -X utf8`; it did not invoke the full regression runner.

| Script | Measured assertions | Failures | Exit |
| --- | ---: | ---: | ---: |
| storm_marker_trends | 539 | 0 | 0 |
| storm_marker_trends_visual_integration | 282 | 0 | 0 |
| Actual correction total | 821 | 0 | |

Both scripts exited successfully with zero parser/runtime/warning diagnostics.
The second includes the real paid expedition, native labels, four viewport
layouts, pause/resume, return to dock, FIFO, deep copies, old v1 saves and three
quickplay-contract checks already present in the app integration function.

The exact commands, results and isolation paths are recorded in
`/tmp/stormline-stage46-audit-fix/results.json`. Each command follows:

```sh
/usr/local/bin/godot4 --headless --audio-driver Dummy --path "$PWD" --log-file /tmp/stormline-stage46-audit-fix/<suite>/engine.log --script res://tests/<suite>_test.gd
```

Evidence index: `/tmp/stormline-stage46-audit-fix/evidence-index.json`; pre-edit
test/document inventory: `baseline.json`; preservation and encoding checks:
`preservation.json`; each suite's captured output: `<suite>/output.txt`.
APPDATA, LOCALAPPDATA, TEMP, TMP, USERPROFILE, HOME, XDG_DATA_HOME,
XDG_CONFIG_HOME and XDG_CACHE_HOME each point to their own absolute directory
under that suite's profile. No new workspace logs or temporary files are used.

The inherited Stage45 ratchet of **58188** is preserved additively. A conservative
registered expected lower bound is **58758 = 58188 + 80 + 208 + 282**;
it omits further app-suite additions. This is an inherited-count calculation,
not a full regression measurement. **821** is the measured correction total.
Full-regression success and a measured full assertion total remain unverified
because this worker was expressly limited to two targeted scripts. Desktop
play, GUI rendering acceptance, EXE/ZIP/PCK export, web builds, Git operations,
parent-directory access and remote synchronization were not performed.
