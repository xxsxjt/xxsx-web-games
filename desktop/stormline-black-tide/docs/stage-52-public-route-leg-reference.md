# Stage 52 / v0.2.19: Public Route Leg Reference

Stage 52 adds an expedition-only directed-line reference to the existing public-navigation HUD. It remains a manual driving aid. N/B/C, native route selection, original ship distance, north-based bearing, near-point hint and radar reference rings retain their existing semantics. No new shortcut, panel, radar geometry, autopilot, planner, cost, prediction, task-completion action or persistent field is introduced.

## Geometry and data boundary

The existing `public_navigation.gd` now provides `leg_geometry(origin, target, position)`, `leg_anchor(public, route_id, index)` and `project_leg(public, anchor, route_id, index)`. Existing `routes()` and `project()` APIs and fields are preserved. Origin O, target T and current public ship position P use metres, east-positive x and south-positive y. D=T-O, L=|D|, u=D/L, a=(P-O) dot u, c=(P-O) dot (-u.y,u.x). Positive c is right of the directed line; negative c is left. Heading is north-zero, clockwise, normalized to [0,360). Negative a remains behind the origin; a>L remains beyond the endpoint projection. Large cross-track distance at a=L is still a geometric projection, never arrival or a safe corridor. No wind/current attribution is made.

Variant types, finite inputs, difference vectors, length, unit vector and derived results are validated. Coincident endpoints and arithmetic overflow return explicit unavailable states without numeric fields. Display rounding wraps 360 to 000. Small nonzero cross-track values retain left/right and `<0.1m`, rather than falsely claiming exact alignment. Inputs, anchor and returned projections have value/copy isolation. Only public routes and positions are used; no environmental flow, private cargo position, collision result or future state is consulted.

## Capture, invalidation and lifetime

Main owns a copied in-memory origin/target/route_id/index anchor and a separate HUD projection. Accepted select (including explicit reselection), cycle and advance with another current point capture the actual ship position from the same public action snapshot as the resolved target. Early B uses the current ship, not the previous waypoint. Final B and C clear the anchor. Dock preselection keeps only the existing choice: no old simulation position or imaginary launch position is captured. A carried selection gets one anchor only after the paid launch saves successfully, reconstruction and deployment matching pass, and the app enters running. Cancellation, rejected actions, save failures, CAS conflicts and pending writes cannot establish a new reference.

Physics and publish update readings against the fixed origin. Target identity, index or coordinate mismatch, including a disappearing current tide station, invalidates the anchor permanently until a fresh legal action. A temporarily invalid current ship position only hides readings and preserves the origin. Pausing/focus loss freezes the cached projection and anchor and rejects native/key actions; existing release/held-key suppression is retained. All existing `_clear_navigation()` paths also clear the new memory: contract changes, restart, reload, dock return, success/failure terminal and quickplay reset. No fields enter `sim.snapshot()`.

The compact wrapping Label shares the existing navigation card. Card reflow places the segment card and docking card below its measured content. Readings explain the selected/next-point origin, launch timing for preselection, manual driving and B, and the lack of a safety corridor. Navigation actions never advance automatically, sample, scan, deliver, settle or save.

## Compatibility and test coverage

Exactly the existing three quickplay contracts remain. Quickplay navigation works as before and has no leg text or anchor. Old v1 archives without damage control work directly, without enabling extensions. State, Store/CAS, revision/history, work orders, launch economics, energy, scoring, Records and sidecars are unchanged; actual control journeys compare unchanged paid-save bytes and an independent same-spec simulator.

Two suites are appended after all 55 prior registrations, preserving their order and every existing test file/function/assertion:

- `navigation_leg_reference_test.gd` explicitly runs the original `public_navigation_test.gd` entry, then adds independent analytic cardinal/diagonal, side, behind/beyond, large-cross-at-end, translation, rotation, reversal, coincident/small/rounding, type/missing/nonfinite/overflow, immutability and copy fixtures. Expected scalars are independent of production results.
- `navigation_leg_reference_app_test.gd` adds real native and N/B/C operations, paid legacy-v1 launch, cancellation, blocked save, successful retry, CAS conflict/reload, pending abandonment retry, held-key/focus pause, reselection, early/final B, fixed origins, target loss, repeated publication and cleanup. A genuine paid departure drives legal controls and checks every simulation step against an independent model; sampled HUD values are checked with independent scalar arithmetic from the same public snapshot. Natural near-arrival does not advance or complete tasks. Real expedition success and idle failure are covered. It then runs the complete original public-navigation app entry, including its existing natural detour and quickplay terminal journeys.

Synthetic public-data invalidation and the combined damage/long-label/segment/storm/dock presentation fixture are explicitly separate from that real control journey. Four logical sizes (960x600, 1280x720, 1440x900, 1920x1080) check actual Label text/wrapping and native control rectangles. These headless checks are not desktop rendering or human acceptance.

## Actual verification and remaining boundary

The worker is explicitly restricted to two targeted Godot script entry points and forbidden from full regression, Git, parent-directory access, source mirroring and publishing. The focused runner uses official Godot 4.3 Compatibility, headless/Dummy, explicit logs outside the project, isolated profiles, source fingerprints and the existing strict diagnostic/player-file rejection. Tests retain the existing complete suite definitions; no diagnostic or archive gate is weakened.

Command, run from this standalone project root:

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite navigation_leg_reference --suite navigation_leg_reference_app --evidence-dir /tmp/stormline-stage52-vcfqjmy_/verified
```

Final official engine: **4.3.stable.official.77dcf97d8**, headless/Dummy. Both selected entries passed, with **0 failures and 0 diagnostics**:

| Executed entry | Measured checks | Included retained entry | New checks |
| --- | ---: | ---: | ---: |
| navigation_leg_reference | 919 | public_navigation: 269 | 650 |
| navigation_leg_reference_app | 1,395 | public_navigation_app: 332 | 1,063 |
| Focused execution total | 2,314 | 601 | 1,713 |

The two focused entry points call the existing navigation entries so the allowed two scripts also exercise the related regression. Included retained counts are not counted again in the focused total; duplicate-call arithmetic is not used to claim a full regression threshold. Runner `passed` and `sources_unchanged` are true. Unexpected-player-file and isolated-profile score-file lists are both empty. Evidence: `/tmp/stormline-stage52-vcfqjmy_/verified/summary.json`, captured output, explicit engine logs and isolated profile. The app checks include real expedition success, real idle failure, real paid launch and legal-input travel; synthetic presentation/invalidation checks are separately labelled.

Pre-edit file hashes, test functions/assertion-call counts and the exact prior registration list are retained in `/tmp/stormline-stage52-vcfqjmy_/baseline.json`. Content verification in `preservation.json` confirms every pre-existing test file is byte-identical, historical docs are byte-identical, the task-plan prior content is retained as a prefix, all 55 original suite registrations retain their order, all 57 unique registrations resolve to files, and changed/added text is UTF-8 LF without invisible watermark characters. Old test assertion preservation is established by unchanged files; a measured full total remains pending.

Initial evidence remains in `focused/`: geometry 650 new checks passed; the first app run exposed 20 layout assertions from a reentrant reflow callback. Reflow now guards reentry and sizes cards from measured minimum content. The initial pure entry omitted the explicit base entry call; that coverage omission was corrected before final verification. Both affected entry points were rerun in `verified/`. No failed evidence is presented as a pass.

The required complete-regression floor is **at least 71,363 assertions**, or any higher measured pre-edit full baseline. No complete baseline or complete post-change run is measured by this worker. Focused counts, inherited claims and arithmetic estimates do not establish the full threshold. A full default run of the preserved runner is still required by the integrating stage and must actually execute all 57 registrations and existing import/tool gates. Stage 52 is not declared fully validated or the game complete.

Editor import, independent PCK/resource probe, GUI client, actual desktop focus/rendering/audio and human playtesting are unperformed. No EXE/ZIP, web build, binary release, source mirror or remote readback was performed. CAS remains the existing comparison mechanism, not an atomic cross-process lock.
