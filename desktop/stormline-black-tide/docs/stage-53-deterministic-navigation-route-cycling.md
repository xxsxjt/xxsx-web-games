# Stage 53 / v0.2.20: Deterministic Navigation Route Cycling

N now explicitly captures the original route ID before searching the current public options, stops at its first match, and assigns the chosen route only after the search. Each accepted press selects the next available route in the existing catalog order, resets the point index to zero, and wraps after the final route. The inspected checkout already deferred selection until after its search; this stage makes the immutable starting identity and single-match search explicit, rather than claiming an observed reproduction of a loop that wrote the route during iteration.

## Scope and compatibility

- `src/main.gd`: only the existing `cycle` branch changes: a typed starting-ID snapshot, comparison against that snapshot, and an early break. There is no new helper, catalog or presentation path.
- `tests/navigation_leg_reference_app_test.gd`: insertions only, adding deterministic cycling assertions and stronger checks at existing cleanup points. Every original function, assertion and original public-navigation entry call remains.
- `project.godot` and `README.md`: displayed version becomes 0.2.20 / Stage 53. This document and the appended task-plan entry record actual evidence.

`public_navigation.gd` remains byte-identical. Ordering is still harbor, search center, current public tide station, then the existing reef references in their original order, subject to the existing validity and route-count limits. No options are cached: each action reads current availability. A missing/unavailable current ID or an empty selection falls back to the first available option. With no available options, cycle leaves the route and index untouched and establishes no anchor. With one option, it selects that option again through the existing accepted-action flow.

Explicit selection, N release/held-key/echo suppression, paused/focus-loss and terminal rejection remain in their existing paths. Accepted expedition actions use the existing Stage 52 anchor establishment; rejected actions cannot create or refresh it. Existing target invalidation and restart, dock-return, terminal, reload and quickplay cleanup are retained. No route points, leg geometry, controls, panels, autopilot, automatic point advancement or safety claims are added.

The three quickplay contracts, old v1 loading without enabling extensions, persistence fields, simulation snapshots, launch costs, energy, damage, scores, Records, Store/CAS, archive and sidecar behavior are unchanged. The production diff touches none of those modules.

## Focused coverage

The existing application suite now adds 104 checks through the real instantiated main scene's `_input` and `_on_navigation_action` methods. A temporary test-only snapshot provider controls public availability; world/HUD/audio presentation references are detached during this synthetic fixture because its public fields deliberately disappear. It does not copy the cycling implementation, run the simulator or represent a sailing journey. The original simulator, presentation references, route and reference caches are restored before the existing real-control journey continues.

These checks cover two-route alternation and three-route traversal for two complete laps from every starting route; wraparound; explicit reselection and refreshed origins; station A disappearing and station B becoming available; completed stations; repeated disappearance/reappearance of search; unavailable current IDs; one route; no routes with both retained and absent selections; reappearing routes; paused/unfocused native and N rejection; held presses, echo and release/rearming; and terminal rejection. Accepted actions assert the exact selected ID, zero index, current-position anchor, target identity and available reference. Rejections assert the unchanged selection and anchor.

Five additional assertions strengthen the existing actual dock-return, success, idle-failure, reload and quickplay restart/reset journeys: route, index and both reference caches must all be cleared. Existing paid legacy-v1 launch, native controls, simulation-oracle comparisons, save-byte checks and lifecycle assertions are retained.

No suite is added. All 57 `SCRIPT_SUITES` registrations retain their exact order and resolve to existing scripts. The two selected Stage 52 entries still execute the original `public_navigation` and `public_navigation_app` entries, so both original navigation suites run within the two-script limit.

## Actual validation

Executed from the project root with official Godot **4.3.stable.official.77dcf97d8**, headless/Dummy. The runner invocation below expresses the executable through PATH resolution; its fully expanded engine argv is recorded in the external summary. Engine and captured logs use explicit external paths, with an isolated user profile.

```sh
python3 -B tools/regression.py --godot "$(command -v godot4)" --suite navigation_leg_reference --suite navigation_leg_reference_app --evidence-dir /tmp/stormline-stage53-verified
python3 -B -X utf8 -m unittest discover -s tools -p test_regression.py -v
```

| Executed entry | Assertions | Failures | Diagnostics |
| --- | ---: | ---: | ---: |
| navigation_leg_reference, including original public_navigation | 919 | 0 | 0 |
| navigation_leg_reference_app, including original public_navigation_app | 1,504 | 0 | 0 |
| Focused Godot total | 2,423 | 0 | 0 |

The original rule entry contributes 269 checks and the original application entry contributes 332 checks, already included above. The application total increases from the recorded Stage 52 result of 1,395 to 1,504: **109 additional executed assertions**, comprising the 104 cycling-fixture checks and five actual cleanup checks. The application's printed 1,172 "new checks" denotes all checks preceding its retained base entry, including earlier stages; it is not the Stage 53 delta. No focused check is counted twice.

Python regression-tool tests: **7 passed**, no failures. A separate Python AST/file check confirms the unchanged 57-entry registration tuple, uniqueness and every script's existence. Baseline comparison confirms that all existing test files except the expanded application suite are byte-identical, and that the changed suite contains only inserted lines. There are no removed, replaced, skipped or weakened prior assertions or functions. Historical docs are byte-identical; the previous task-plan content remains an exact prefix. Changed text passes UTF-8/LF and invisible-character checks.

The commander's published aggregate baseline is **75,349**. Preserving every registration and prior assertion while appending 109 gives retained-plus-added accounting of **75,458**, above the floor. This arithmetic records coverage preservation; a complete post-change regression total was not measured in this worker. The integrating full run must still execute all registrations and meet at least 75,349 assertions, including any higher measured baseline.

External evidence: `/tmp/stormline-stage53-verified/summary.json`, per-entry captured/engine logs and isolated profile; baseline `/tmp/stormline-stage53-baseline.json`; final `/tmp/stormline-stage53-preservation.json` and `/tmp/stormline-stage53-review.diff`. Runner `passed` and `sources_unchanged` are true, both entries exit zero, and unexpected-player-file and profile-score-file lists are empty. No failing test attempt occurred in this stage.

The two scripts parsed and executed the affected code under Godot 4.3. Full regression, independent editor import, PCK/resource probe, GUI/desktop rendering/focus/audio checks and human playtesting were not run. No EXE/ZIP, binary release, source mirror, remote readback or web build/deployment was performed. This isolated worker used no Git commands, network services or parent-directory access.
