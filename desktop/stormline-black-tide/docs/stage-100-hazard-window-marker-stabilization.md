# Stage 100 / v0.2.63: Radar Window Marker Stabilization

Mode: stabilization. Production changes stay in the existing radar marker adapter; the project version is 0.2.63.

## Baseline provenance and acceptance

The supplied Stage99 publication receipt reports **130/130 checks and 218724 assertions**. This is the supplied prior baseline, not history independently verified by this worker. Separately, docs/stage-99-selected-hazard-course-window-markers.md records a focused run of 363 adapter plus 216 application assertions (579 total), with zero failures or diagnostics and no full regression. That historical document remains unchanged. Neither those focused results nor the new results below are added to the publication receipt to claim full acceptance.

Full acceptance remains pending: an external run must complete the entire default regression in one successful invocation with **at least 218724 real assertions and no reduction from any higher verified baseline**, zero failures or engine diagnostics, sources_unchanged=true and unexpected_player_files=[]. The worker short-session instructions explicitly prohibit running the full regression and limit Godot testing to 1–2 targeted scripts. This run therefore executes two scripts only; Stage97–98 reruns, the Stage99 adapter rerun, and full default QA remain external work.

## Surgical refactor

In src/radar_hazard_course_window_markers.gd, small private typed helpers separate chart validation, scalar endpoint projection and label placement. Repeated disk normalization is calculated once per axis, retaining binary64 arithmetic and the same squared-sum formula. Half-stroke arithmetic is shared; diamond vertex inset still uses the original WIDTH * sqrt(0.5), evaluated before traversing vertices. No tolerances or Stage97 intersection calculations were added.

Validation strictness, early failure, public methods, result shapes, detached descriptions and child reuse remain intact. Both scalar and converted Vector2 glyph-fit checks remain: a conversion can cross a boundary in either direction. Projection overflow on either axis returns an empty description; a finite off-chart endpoint is independently omitted without clamping. Resize still reprojects retained world scalars. An incompatible reserved child follows the unchanged early return.

The none/instant/span classification and exact times, circle/square/diamond/compound glyphs, pale cyan color, 1.5px stroke, label wording and start-first collision priority retain their original paths. HUD, Radar, Stage97 geometry, simulator, economy, records, State, Store and persistence files are unchanged. The existing shared-snapshot refresh, tooltip, yellow dashed preview, picker identity, native signals, mutually exclusive toggles, pause behavior and 24px budget were not edited. No gameplay, screen, save field, dependency, processing loop, timer, input action, cache or scene layer was introduced. Three quickplay contracts and legacy/explicitly damage-enabled v1 implementations and existing tests remain unchanged. No Godot warnings were reproduced; no speculative warning fixes were made.

## New independent coverage

One adapter-only SceneTree suite uses declared Variant snapshot/projection fixture properties and legal finite Control sizes. It does not instantiate the main game scene or copy an application suite. New assertions cover:

- Malformed top-level snapshots and invalid timing before first use allocating no child; synchronous clearing and valid-invalid-valid recovery after use.
- Both Control axes at zero, the inclusive 65536 maximum and 65537 above maximum; chart centers on each inclusive edge and just outside it.
- All four glyphs with complete strokes just inside/outside horizontal and vertical disk and Control edges. Independent envelopes use circle 5.75px, compound 6.75px, square outer corners and the analytic diamond reach 6 + 1.5/sqrt(2).
- Separate inward/outward Vector2 rounding fixtures that require the preconversion and postconversion checks respectively.
- Binary64 projection overflow and recovery on each axis using retained world endpoints larger than float32 range, with independent literal projected anchors.
- Input byte immutability, stable child identity, absence of stale descriptions, retained scalar identity and detached returned data through transitions.

No unsupported Control property assignments generate diagnostics. Existing Stage98/99 application suites continue to supply integration coverage; this run directly reuses Stage99 application coverage for native HUD/Radar signals, four sizes, quickplay and legacy/damage-enabled v1 behavior.

## Actual validation

From the project root, the exact command used was:

    python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage99_hazard_course_window_markers_app --suite stage100_hazard_course_window_markers_stabilization --evidence-dir "$PWD/tools/runtime/stage100-hazard-window-marker-stabilization/focused"

The existing runner verified official Godot 4.3.stable.official.77dcf97d8. Both scripts used --headless --audio-driver Dummy, an explicit --log-file pointing at engine/<suite>.txt and the runner isolated user-profile environment. Commands with expanded paths are retained in focused/summary.json.

| Executed suite | Assertions | Failures | Engine diagnostics | Exit |
| --- | ---: | ---: | ---: | ---: |
| stage99_hazard_course_window_markers_app | 216 | 0 | 0 | 0 |
| stage100_hazard_course_window_markers_stabilization | 245 | 0 | 0 | 0 |

This single focused invocation produced **461 assertions**. Both scripts passed on their first execution; no rerun totals are accumulated. Readback of summary.json and both stdout/engine .txt pairs confirms passed=true, full_regression=false, sources_unchanged=true, unexpected_player_files=[] and isolated_profile_score_files=[]. No GDScript or engine diagnostic was reproduced. A separate documentation-writing command initially hit an unsupported Python Path.write_text(newline=...) argument before writing; it was corrected to explicit UTF-8 bytes and is not a Godot QA failure or assertion.

Generated evidence remains beneath tools/runtime/stage100-hazard-window-marker-stabilization/ and is excluded from source delivery by the existing runtime/ ignore policy. preservation.json records file hashes and preservation checks; source-delivery-manifest.json lists only the seven authorized source/document paths. All engine/output logs are .txt; no .log or .tmp files were written into the workspace.

## Preservation and verification limits

All **137 existing tests files** are SHA-256 identical to the initial inventory. No existing test was deleted, renamed, skipped, weakened or replaced. All historical docs are unchanged; docs/task-plan.md retains its original byte prefix and only appends this stage. Other src/tools files remain identical. Removing the single new registration and its comment reproduces the original runner byte-for-byte: all 128 prior suite names/order, default checks, diagnostic detection, counting and isolation behavior are preserved. There are now 129 unique registered scripts, all present, plus import and smoke_tool: 131 configured default checks, not 131 executed checks. Delivered text is UTF-8 LF with no invisible/zero-width format characters.

The full default regression, Stage97–98 targeted reruns, Stage99 adapter rerun, independent headless editor import and smoke_tool were not executed. No GUI client, desktop automation, main game scene, package export, EXE/ZIP, web build/deployment, binary publication, Git command, parent-directory access or remote synchronization occurred. Headless fixtures do not establish desktop rendering or human playtest acceptance. Implementation and the stated focused validation are complete; full acceptance remains pending external QA.
