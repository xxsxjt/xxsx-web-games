# Stage 49 / v0.2.16 — Deterministic Observation Integrity

Mode: `feature`. Implemented and focused checks executed on 2026-12-11 inside
the isolated desktop project. This is focused verification, not full-regression
acceptance, desktop playtesting, a binary release, or remote synchronization.

## Changed files

- `src/voyage_segments.gd`: validate displacement, native Vector2 length and
  accumulated segment distance before committing them; report unsafe manual
  finish as rejected.
- `src/storm_marker_trends.gd`: canonicalize a modulo result rounded to 360° to
  0° before publishing the trend.
- `src/storm_sim.gd`: factor the original mass-adjusted velocity calculation;
  reuse the survey candidate for both eligibility and the actual integration.
  Reject nonfinite/negative survey speed arguments.
- `tests/observation_integrity_test.gd`: new registered suite with **556** checks.
- `tools/regression.py`: append that suite; add explicit `--suite` selection and
  `--evidence-dir` for isolated focused runs. The default complete check list and
  diagnostic rejection remain enabled.
- `project.godot` and `README.md`: current development version 0.2.16 / Stage 49.
- `docs/task-plan.md`: append the actual scope and verification limits.
- `docs/stage-49-deterministic-observation-integrity.md`: this evidence record.

## Behavioral rules

Segment endpoints must still be ordinary finite Vector2 values. Each forward
sample must also produce finite displacement components, a finite nonnegative
native distance and a finite nonnegative accumulated distance. Finite endpoints
whose subtraction or native length overflows invalidate only the active segment.
No clamping, replacement distance, retained neighbor deletion or serial number
consumption occurs. `finish()` returns false for that rejected segment, including
an unsafe terminal sample. A legitimate terminal finish still returns true.
Missing measurements, duplicate timestamps, time reversal, identity changes,
zero distance, negative coordinates, latest-six retention and presentation keep
their previous behavior. Tested valid long legs include coordinates of 1e18 m;
native lengths that overflow are rejected even when the endpoints are finite.
The whole-voyage reference cannot capture an invalidated segment.

Storm-marker bearings remain north-zero and clockwise. The existing positive
modulo is followed by an explicit 360-to-0 correction, giving [0, 360). The
fixture `Vector2(-1e-20, -1)` reproduces the original rounding boundary in the
official engine and now remains valid and describable as 000°. Representable
west-of-north angles retain their value. Cardinal directions, negative origins,
all four classifications, reference selection, sequence/identity validation,
duplicate/conflicting timestamps, reversal, bounded baselines and deep copies
are preserved. Invalid input and formatter arguments remain neutral.

Continuous survey sampling requires both the starting speed and the integrated
candidate speed to be strictly below the existing **4.0 m/s** limit. Equality
still rejects and resets the current hold. The unfinished survey routes E before
capsule scanning or attachment, so its free-tug acceleration candidate can be
computed once before eligibility and committed later without integrating twice.
The helper preserves the original mass division and velocity cap; completed
surveys and quickplay still calculate the candidate after cable forces. Station
range continues to use the original tick-start position and inclusive radius.
Profile/sensors, throttle, tide/flow, weather/time, energy draw, cancellation,
ordered station completion, event routing, terminal priority and snapshots keep
their original semantics apart from rejection of the speed-crossing sample.

The new tests use real paid State launch envelopes and ordinary Sim integration
for acceleration crossings in all three power profiles. A labeled balanced-flow,
zero-thrust fixture verifies an exactly representable post-tick speed of 4.0.
Boundary assignments are not claimed as natural voyages. Pause coverage calls
the real main-script simulation gate on an unattached Node; it does not exercise
a rendered scene, operating-system focus or physical keyboard input. The old
survey suite additionally executes its two unchanged input-only natural voyages.

## Compatibility and assertion preservation

No v1 fields, save paths, migration behavior, contract count, quickplay scores,
records, sidecar, economy, Store/CAS policy or persistent survey proof changed.
No new panel, shortcut, persisted telemetry, external service or history exists.
The production changes are confined to the three observation paths above.

All **60** existing `tests/*.gd` / `tests/*.cjs` files present at entry were
compared byte-for-byte with a temporary pre-edit snapshot and are unchanged.
The original **53** script registrations remain in exactly their original order;
only `observation_integrity` is appended, giving **54 scripts / 56 default
checks** including import and smoke_tool. Every registered path exists, with no
duplicate registration. Existing test functions and assertions were not edited.

Stage 48 records **60,076** assertions. The new suite contributes **556** actual
passing assertions, giving an inherited expected total of **60,632** if the
unchanged suites retain their Stage 48 counts. This is an assertion-preservation
ratchet estimate, **not a newly measured full-suite total**. Full execution is
still required to certify the complete total and all existing suites together.

## Executed commands and evidence

Engine: `4.3.stable.official.77dcf97d8`; headless display, Dummy audio, explicit
absolute engine logs and isolated user profiles. No workspace `.log` or `.tmp`
files were written by these commands. Evidence directories must be new.

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite tide_survey --suite observation_integrity --evidence-dir /tmp/stormline-stage49-scripts
python3 -B -X utf8 -m unittest discover -s tools -p test_regression.py -v
```

| Executed check | Actual result |
| --- | --- |
| Existing `tide_survey` | 51 assertions, 0 failures, exit 0, 0 diagnostics |
| New `observation_integrity` | 556 assertions, 0 failures, exit 0, 0 diagnostics |
| Focused Godot total | **607 assertions, 0 failures**, 2/2 scripts passed |
| Existing Python runner tests | 7 tests passed |

`/tmp/stormline-stage49-scripts/summary.json` records `passed: true`,
`full_regression: false`, unchanged source hashes during execution, and no
unexpected player-save artifacts in the isolated profile. Per-suite stdout and
engine logs are in that directory. The existing natural chart voyages succeeded
at ticks 5374 (safe) and 5450 (high), each completing A/B, scanning, towing and
60 stable docking ticks before real State settlement.

An earlier invocation using the same two selected suite names with evidence
`/tmp/stormline-stage49-focused` attempted the editor import before either
script. It was correctly reported as **FAIL**: engine exit 0 but four diagnostic
lines from socket open/listen failures (`FAILED` / `ERR_CANT_CREATE`) in this
restricted sandbox. Neither test ran in that attempt. The final explicit
`--suite` mode runs only the selected registered scripts, compiling their
dependencies without editor listeners; default full regression still performs
the original editor import and smoke check. The editor-import attempt is not
claimed as a clean import pass and its diagnostics were not ignored or filtered.

Complete registered command, **documented but not run** under the short-session
restriction:

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --evidence-dir /tmp/stormline-stage49-full
```

Existing segment/trend/application/reference suites, full smoke_tool checks and
the remaining registered scripts were not separately rerun; the focused suite
covers their directly affected arithmetic/public APIs and main pause gate.
Final review used a filesystem diff against the temporary snapshot, registration
and preservation checks, and UTF-8/LF/Unicode-format-character checks. No git
commands or project-parent access were used. No GUI, audible playback, physical
input/focus, manual playtesting, export/PCK/EXE/ZIP, web work, network operation or
remote publication was performed.
