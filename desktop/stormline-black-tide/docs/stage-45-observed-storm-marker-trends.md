# Stage 45 / 0.2.13: Observed Storm Marker Trends

Mode: `feature`. Implemented and focused-tested with official Godot
`4.3.stable.official.77dcf97d8`; complete regression remains pending.

## Existing behavior and presentation

Inspection found Stage 44's `observed_storm_markers.gd` exposes manually recorded
ship-position observations, not moving storm-center objects. Its public record ID
is positive integer `sequence`; observation identity is the tuple
`expedition_token`, `contract_id`, `offer_id`. Records retain their original
simulation timestamp and position after recording. There is no Stage 44 marker
panel, button or input adapter mounted in `main.gd` in this checkout.

The existing `view()` text projection now appends one short trend line per public
record and returns a parallel, deep-copied `trends` array. Baselines and invalid
updates read `趋势待观察`. Valid updates can show static/drifting movement or
approach/recession relative to an explicitly numbered public recorded point,
speed and north-based bearing. Numbers use fixed precision; displayed speed is
capped at 9999.99 m/s, while the result dictionary retains the finite measured
value. No voyage/offer/event labels are added to the trend line.

Existing immutable Stage 44 records correctly stay neutral: a new marker ID
cannot be treated as an update to an older marker. The feature does not claim
to track storm motion from these static ship-position records. The existing
projection is enriched without adding a second panel, changing ordering,
visibility, controls, radar geometry, or layout. Actual on-screen presentation
still requires the pre-existing marker projection to be mounted by an application
adapter; this stage does not claim that missing integration was already present.

## Public-data boundary and deterministic rules

`src/storm_marker_trends.gd` is a pure RefCounted helper. It reads only public
marker `sequence`, identity, simulation `time` and recorded `position` from the
supplied collection. It does not read Sim, nodes, hidden storm records, hidden
coordinates, wall-clock time, random values or disk. Unknown fields are ignored
and never retained. A first valid observation establishes a baseline. A later
observation of the same identity and ID compares against the retained previous
observation **before** replacement.

For a positive interval, results include `valid`, `elapsed_s`, signed
`displacement` (east, south), `distance_m`, `speed_mps`, `bearing_valid` and
`bearing_degrees`. Bearing is `atan2(dx, -dy)`, wrapped to [0, 360): north 0,
east 90, south 180, west 270. Zero displacement has measured speed zero and
invalid bearing with numeric placeholder zero. All invalid numerical outputs
are finite zero placeholders, accompanied by `valid = false` and a reason.

Fixed thresholds and classification:

- Speed <= 0.05 m/s is `stationary`, including genuine zero-distance updates.
- Otherwise, use the newest **other** valid, uniquely identified public marker
  in the same observation identity as a reference. Timestamp wins; sequence
  breaks ties. Both endpoint distances use that reference's current recorded
  position. This is a recorded ship-position reference, not a live ship or storm
  center, and is not inferred from the world origin.
- Signed radial speed is `(current distance - previous distance) / elapsed`.
  Strictly below -0.05 m/s is `approaching`; strictly above +0.05 m/s is
  `receding`; other moving cases are `drifting`. Approach/recession text includes
  the reference sequence. `reference_valid`, `reference_sequence` and
  `radial_speed_mps` explicitly describe availability.
- Without a distinct public reference, nonstationary movement is `drifting` and
  radial data stays unavailable. These labels never predict future movement,
  guarantee safe navigation, or imply an approaching storm.

## Unsafe input, retention and lifetime

- Missing, noninteger or nonpositive marker IDs and malformed records are
  neutral. Identity strings must be nonempty, trimmed, <=128 characters and use
  Stage 44's control/invisible-character exclusions.
- Time must be numeric and finite in [0, 1e9] simulation seconds. Position must
  be finite Vector2 with each coordinate within +/-1e7 m, matching Stage 44.
- An identity change establishes a fresh baseline for that ID only; unrelated
  IDs continue. Invalid samples remove only the identified baseline. Missing
  IDs cannot acquire or name retained state.
- Repeated timestamp and position is a neutral `duplicate`; it leaves a usable
  baseline for the next positive interval, without displaying the prior trend.
  Conflicting positions at equal time are `conflicting_time` and discard that
  baseline. Negative intervals report `time_regression` and establish a fresh
  baseline at the valid current observation. No zero/negative interval divides.
- Overflow in movement arithmetic produces finite neutral output. An unsafe
  radial calculation leaves only radial data unavailable.
- Duplicate IDs in a batch invalidate every alias of that ID. Disappearance
  immediately removes the baseline; reappearance is baseline-only.
- Retention is at most 12 normalized previous observations, with no trajectories
  or accumulated results. Oversized input keeps the last 12 rows in supplied
  order, matching Stage 44 FIFO eviction. Output order follows those rows.
- Input identity arrays are newly constructed; returned nested arrays and
  dictionaries cannot mutate retained samples. `clear()` removes all baselines.
  Stage 44 `clear()` and successful `begin()` clear the composed helper and its
  presentation. `view()` itself neither samples nor mutates the trend state.

Existing Stage 44 mode, screen, focus, duplicate-action and stale-snapshot
rejection behavior remains intact. Because no marker adapter exists in main,
new-voyage/dock/mode/reload/terminal checks in the focused suite are explicit
`clear`/`begin` adapter fixtures, **not** actual application lifecycle evidence.
Quickplay cannot record through the expedition-only collection API. Sim,
Catalog, State, Store, Records, save paths, v1 fields, sidecars, economics,
navigation and the three quickplay contracts are unchanged.

## Changed files

- Added `src/storm_marker_trends.gd`.
- Updated only the composition and public text/result projection in
  `src/observed_storm_markers.gd`.
- Added `tests/storm_marker_trends_test.gd` and
  `tests/storm_marker_projection_test.gd`; both are registered at the end of
  `tools/regression.py`'s existing SCRIPT_SUITES tuple.
- Advanced `project.godot` from 0.2.12 to requested 0.2.13.
- Appended this stage to `docs/task-plan.md` and added this document. Historical
  stage documents and every existing test file are preserved.

## Actual validation and commands

Both targeted scripts ran once, using separate isolated profiles and explicit
logs outside the workspace. The exact engine commands (with `$PWD` resolved to
the isolated project directory at execution) were:

```sh
/usr/local/bin/godot4 --headless --audio-driver Dummy --path "$PWD" --log-file /tmp/stormline-stage45-focused/storm_marker_trends.log --script res://tests/storm_marker_trends_test.gd
/usr/local/bin/godot4 --headless --audio-driver Dummy --path "$PWD" --log-file /tmp/stormline-stage45-focused/storm_marker_projection.log --script res://tests/storm_marker_projection_test.gd
```

The Python subprocess wrapper assigned each of `APPDATA`, `LOCALAPPDATA`,
`TEMP`, `TMP`, `USERPROFILE`, `HOME`, `XDG_DATA_HOME`, `XDG_CONFIG_HOME`, and
`XDG_CACHE_HOME` its own directory beneath
`/tmp/stormline-stage45-focused/<suite>/`. It captured stdout/stderr and used a
30-second timeout per script. Engine output, commands and diagnostics are in
`/tmp/stormline-stage45-focused/results.json` and the two engine logs.

- Trends: **459 assertions, 0 failures**, exit 0, no parser/runtime diagnostics
  or warnings. Fixtures cover two-snapshot transitions, signed displacement,
  cardinal bearings, speed/thresholds, stationary/approaching/receding/lateral
  movement, negative/zero positions, duplicate/conflicting/regressing time,
  identity isolation, missing/nonfinite/malformed data, duplicate IDs, overflow,
  disappearance, bounded retention, eviction, ordering and replay/immutability.
- Projection: **185 assertions, 0 failures**, exit 0, no parser/runtime
  diagnostics or warnings. Tests use actual expedition State launch and Sim
  public snapshots through Stage 44's real whitelist, recording and `view()`;
  modified-position movement examples and lifecycle adapters are explicitly
  synthetic. Refresh purity, neutral/valid formatter, FIFO, ordering, deep copy,
  existing focus/screen/mode gates and quickplay/schema isolation are covered.
- Actual focused total: **644 assertions**. No failed attempts occurred.

The prior Stage 44 document reports **57,544 assertions**. SHA-256 preservation
checks confirm all pre-existing tests remain unchanged, and all original 48
script registrations retain their order. The new suites add 644 measured
assertions; **58,188 is the expected total if the inherited full-run count
holds**, not a measured full-regression result. The runner now registers 50
script suites plus import and smoke checks (52 checks). No assertion was deleted,
weakened, skipped or reclassified.

Complete registered regression command for the final integration environment:

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4
```

**Not executed here:** the short-session instruction explicitly prohibits the
full runner and permits only 1-2 targeted headless scripts. The existing full
runner also writes `.log` files under `build/qa`, which this worker was forbidden
to create. Thus the complete-run assertion total and the >=57,544 ratchet are
pending independent final verification; the inherited 57,544 figure is not a
newly measured result. Neither an editor-wide import, full regression, PCK/EXE/
ZIP export, remote sync, visual/audio acceptance, nor human desktop play is
claimed. No git commands, parent-directory access, GUI client, desktop
automation, web changes or publication were performed.
