# Stage 54 / v0.2.21: Observed Waypoint Approach Feedback

The expedition navigation card now reports the last measured change in distance to its selected public waypoint, the actual measurement interval and its simulated age, and the minimum distance observed during this selection. The wrapping Chinese Label lives in the existing navigation card. Original range, north-based bearing, 8 m near-point cue, directed-leg geometry, radar references and N/B/C controls remain intact. Values describe measured endpoint range change; the pilot still drives and presses B. Arrival does not scan, sample, deliver, advance or settle anything. No speed estimate, ETA, trajectory, steering, safety verdict, new control or top-level panel is added.

## Observation contract

`src/navigation_approach.gd` is a scene-free, disk-free RefCounted. The adapter resolves the point through `public_navigation.gd` and passes only route ID, index, selected public Vector2, public ship Vector2 and public simulated time. The observer never retains snapshots or reads cargo, hidden objectives, flow, simulator internals, Input, render delta, wall time, scenes or files.

Its bounded state consists of a copied identity, one previous accepted sample, one interval baseline, one last completed result and one minimum scalar. No arrays/history accumulate. `view()` constructs a defensive dictionary. Ship/target must be finite Vector2 values, route a nonempty String, index an int in 0..2, and time a finite int/float; types are checked before conversion. Subtraction, vector length, elapsed/age subtraction and rate arithmetic are also checked for finite results.

A valid starting observation initializes the minimum and remains explicitly collecting without a rate, including exact ship/target coincidence. Each strictly later accepted sample updates the minimum. At baseline elapsed >=1.0 simulated second, `(baseline_range - current_range) / actual_elapsed` completes one interval and moves the baseline to that endpoint. Positive is approach, negative retreat, zero unchanged endpoint range. Crossing a waypoint between samples does not invent a zero minimum. Between completed intervals the prior signed rate and actual duration remain visible with age measured from its endpoint to the last accepted public simulation sample. Nonzero subprecision values retain direction and a `<0.01m/s` readout; minimum distance similarly avoids rounding positive subprecision distances to exact zero.

| Input or action | Transition |
| --- | --- |
| Accepted select/cycle/reselect, including same point | Fresh identity and sample; old rate/window/minimum discarded |
| Accepted early B to an active point | Fresh observation at actual ship position; no dependence on geometric leg |
| Identical same-time ship sample | Idempotent; no minimum/window/age changes |
| Conflicting same-time ship sample or backward time | Unavailable neutral state; clears all samples/result/minimum, keeps identity |
| Invalid/missing ship/time or nonfinite arithmetic | Same neutral sample reset; next valid observation starts a new baseline without bridging |
| Missing/unavailable/changed target, route or index | Identity invalidated permanently; restored public fields cannot revive it; requires accepted selection |
| Unrelated public fields | No effect |
| Dock preselection, rejected action, canceled/failed/conflicted launch | No sample or fresh measurement |
| Successful saved paid launch and successful simulation initialization | Begin once from the actual initialized public ship sample |
| Actual running expedition simulation advance | Observe once from the same returned public snapshot consumed by navigation |
| Render publication | Read-only view; cannot sample, age, change minima or refresh baselines |
| Pause/focus loss | Simulation and displayed measurement/age frozen; existing held/release/echo suppression retained |
| C, final B, terminal success/failure, dock return/abandonment, restart/reset, reload, new campaign, quickplay entry | Existing navigation lifecycle clears observer; no persistent state |

Quickplay and dock screens gain no approach instrument. Pause retains the frozen projection. The observer is independent of Stage52 nonzero leg construction, so a coincident selection collects a zero minimum even when no leg anchor exists.

## Compatibility and preservation

Production changes are confined to the new observer, small main/HUD integration, and version/readme updates. `public_navigation.gd`, simulator/snapshots, Catalog, Damage, State, Store/CAS, Records, Review, economy, paid launch/settlement transactions, archives and sidecars are byte-identical. Exactly three quickplay contracts and all legacy behavior remain. There are no persistent fields, v1 migration, automatic extension enablement or changes to damage-control opt-in.

All prior tests, test functions, assertions and iteration bounds remain byte-identical. All 57 existing registrations retain their order; `navigation_approach` and `navigation_approach_app` append as entries 58/59 and both script files exist. Historical stage docs are unchanged and task-plan history remains an exact byte prefix. Modified/added text is UTF-8 LF with no invisible Unicode format/watermark characters. No Git command, parent directory, external mirror, web file, repository metadata or LICENSE was accessed or changed.

## Focused validation actually executed

Official Godot 4.3.stable.official.77dcf97d8, headless/Dummy, explicit external engine logs, isolated user profile, diagnostic rejection and unexpected-player-profile scanning:

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite navigation_approach --suite navigation_approach_app --evidence-dir /tmp/stormline-stage54-focused-1
python3 -B -X utf8 -m unittest discover -s tools -p test_regression.py -v
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite navigation_approach --suite navigation_approach_app --evidence-dir /tmp/stormline-stage54-verified
```

The first run passed 1,858 + 3,816 = 5,674 checks with zero failures/diagnostics. The final run follows clearer minimum wording, measured-result pause freezing and the concurrent marker layout check.

| Final executed entry | Checks | Failures | Diagnostics | Genuine new coverage |
| --- | ---: | ---: | ---: | ---: |
| navigation_approach (includes unchanged rule/leg entries once) | 1,858 | 0 | 0 | 939 |
| navigation_approach_app (includes unchanged app/leg entries once) | 3,818 | 0 | 0 | 2,314 |
| Focused total | 5,676 | 0 | 0 | 3,253 |

The retained rule/leg contribution is 919 and retained app/leg contribution 1,504: these 2,423 checks are included in the focused total and are **not** counted as new coverage. Intermediate inherited suite print lines share the cumulative counter; they are not separate executions or additional totals. Seven Python regression-runner isolation/artifact checks also passed. Final runner `passed` and `sources_unchanged` are true, both scripts exit zero and isolated score/unexpected-player lists are empty. Evidence: `/tmp/stormline-stage54-verified/summary.json`, external captured/engine logs and isolated profile. First-pass evidence is retained separately.

Observer coverage uses independent analytic values for stationary/approach/retreat, equal-range tangential motion, crossing, exact coincidence, translation/rotation, threshold and irregular intervals, inter-interval minima, signed subprecision values, malformed Variant categories, finite-input vector/time overflow, duplicates, conflicts, backwards time, no-bridge recovery, permanent identity loss, reselection, defensive views and 10,000 observations with bounded retention. Two explicitly labeled internal fault-injection fixtures additionally exercise window/rate arithmetic guards otherwise unreachable from ordinary finite public Vector2 ranges; they are not evidence of real simulator samples.

Application coverage drives real native controls and N/B/C through instantiated main, paid legacy-v1 save failures/retry and CAS conflict, same-point reselection, early/final B, held/echo/release behavior, pause/focus freeze with an already completed result and nonzero age, repeated publication and lifecycle cleanup. The retained navigation suites execute their original journeys, terminal success/failure, conflict retry, reload and quickplay checks once; new assertions verify approach cleanup/gating on those paths.

A separate genuine paid legacy-v1 control journey is compared step-by-step to an independent same-spec simulator, while a scalar analytic observer computes distance/minimum/rate/duration/age independently at every step. Actual journey evidence:

> APP OBSERVED APPROACH genuine legacy paid journey: 681 control steps, simulated 11.350s, range 7.974m, minimum 7.974m; oracle and save bytes unchanged.

No simulator/campaign state is injected in that journey. Save bytes and score/sidecars remain unchanged during navigation, and reaching 8 m leaves the same manual waypoint, unscanned/unsampled objectives and active campaign. Synthetic missing/changed public-data edge fixtures and damage/energy layout fixtures are labeled separately. Actual HUD controls are checked at 960x600, 1280x720, 1440x900 and 1920x1080, including a long route label, leg, approach, damage/energy, active segment, storm marker and docking feedback, with panel bounds/nonoverlap and wrapping assertions. These are headless layout checks, not visual desktop acceptance.

## Pending integration gate and unperformed checks

This short worker was prohibited from running the complete suite. The supplied published full-QA baseline is **75,567**. The integration gate must execute every registered suite and verify a measured total >= **78,820** (75,567 + 3,253 genuine added checks), retaining any higher verified baseline plus added coverage. Preservation and focused arithmetic are not a measured full-suite result; that complete registered count remains **pending**. Appended suite inheritance also executes prior coverage again, which must not be represented as new feature assertions.

Full/default regression, independent editor import, PCK/resource probe, GUI/desktop rendering/focus/audio operation, human playtesting, EXE/ZIP generation, binary release, web build/deployment, Git synchronization and remote readback were not performed. No .log or .tmp files were written to the workspace; all engine/captured logs and new runner fixtures are isolated under /tmp. Original inherited suites may use their existing isolated .testdata locations and cleanup; no prior tests were edited to redirect them. This stage does not claim full verification, source synchronization, publication or overall game completion.
