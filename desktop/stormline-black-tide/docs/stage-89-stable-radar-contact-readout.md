# Stage 89 / v0.2.55: Stable Radar Contact Readout

The supplied inventory had no radar_contact_readout module or selection API. Inspection of radar.gd, storm_hud.gd, observed_storm_markers.gd and the existing radar/HUD tests established the actual boundary: HUD.present() builds a filtered radar snapshot, and StormRadar owns a deep copy. Observed storm markers retain their existing sample ownership and disclosure policy without changes.

## Scope and public integration

A small RefCounted radar_contact_readout.gd owns only selected scalar identity fields. StormRadar.select_contact(id) and contact_readout() expose the same result used by the existing radar's bottom text line and native tooltip. Clicking within 14 pixels of a displayed contact center selects it; clicking empty space clears selection. This uses the existing north-up projection, including clipped contact positions. No report panel or additional HUD surface is created. Long text has the full native tooltip alongside the bounded drawing line. Desktop interaction/rendering has not been manually verified.

Supported IDs are harbor, beacon, cargo and hazard:<current index>. Harbor and authored hazards are public; the search center is selectable before scanning, and cargo only after scanning. Locked cargo outside visual range remains a sonar trace, matching the radar's existing hollow-contact disclosure. Ship range is measured in metres; bearing is measured from the ship with north at zero, explicitly distinct from existing chart-origin edge captions. Coincident contacts have null bearing and a same-position caption.

## Fail-closed and identity rules

Both scanned and target_visible are independently checked with an actual boolean type test before dispatch, conversion or contact disclosure. Dictionary, Array, null, numbers, strings, StringName and vectors are rejected. Either malformed flag, including both together, invalidates an active selection; unrelated harbor IDs and missing IDs receive the same validation. Missing keys retain the radar's original defaults (scanned=false, target_visible=true). No truthiness coercion is used for these flags. HUD.present() preserves malformed flags for the radar boundary, conceals cargo, and avoids the original unsafe conversions. The radar projection and draw path also avoid those conversions.

Every unavailable readout is exactly {status: unavailable, text: 接触读数不可用}. It contains no ID, name, position, range, bearing, radius or other contact fields. Invalid IDs, nonfinite/missing positions, nonfinite distance, missing hazards, malformed hazard lists and ambiguous selected identities all fail closed. No partial contact result is returned.

Actual public hazards have no stable IDs. Selection therefore copies their semantically identifying tuple (kind, name, position, numeric radius). It does not bind an array slot. On each refresh the tuple must have exactly one match. Reordering, copying, or shortening the list can retain that same identity at another index; the returned hazard:index reports its current slot. Disappearance, a different hazard occupying the old slot, any changed identifying field, duplicate matches or malformed identity data clears selection. Reappearance requires explicit reselection. Same names at different positions are distinct identities; duplicate full tuples are ambiguous. Canonical nonnegative index strings are accepted only during explicit selection. Byte-identical semantic replacements are intentionally the same public identity, since this data has no stronger identifier.

The selector retains no caller dictionaries or arrays: its tuple contains only strings, Vector2 and float values. Readouts are new dictionaries containing scalar values. StormRadar keeps its existing deep snapshot copy. The readout uses no clock, RNG, simulation writes, economic effects or save fields; its clear/select operations only affect presentation state. Existing observer sampling, simulation, navigation, campaign, damage control, State/Store, quickplay scores and sidecars are unchanged. Version is 0.2.55; v1 saves and the exactly three original quickplay contracts remain intact.

## Executed validation

Actual command, run once for the two new targeted script entries:

```sh
python3 -B -X utf8 tools/regression.py --godot /usr/local/bin/godot4 --suite stage89_stable_radar_contact_readout --suite stage89_stable_radar_contact_readout_app --evidence-dir "$PWD/tools/runtime/stage89-focused"
```

The existing runner verified official 4.3.stable.official.77dcf97d8, supplied --headless --audio-driver Dummy, explicit --log-file paths with .txt extensions, and an isolated user profile. Selected-suite mode performs neither full default regression nor editor import. Temporary profiles, logs and preservation fingerprints were kept under tools/runtime, read back, then removed. No .log or .tmp workspace files were introduced.

| Executed entry | Assertions | Exit | Engine diagnostics |
| --- | ---: | ---: | ---: |
| stage89_stable_radar_contact_readout | 1478 | 0 | 0 |
| stage89_stable_radar_contact_readout_app | 501 | 0 | 0 |

Both entries passed with **1979 focused assertions and zero failures**. The runner summary was read back: passed=true, full_regression=false, sources_unchanged=true, unexpected_player_files=[]. The pure suite covers malformed flags separately and together, unrelated/missing selections, safe exact unavailable output, active-selection invalidation, identity reorder/movement between slots, shortening/removal/replacement, duplicate identities, changed identity fields, canonical ID validation, deterministic valid ranges/bearings, absent-key compatibility, original cargo/trace disclosure, coincident geometry and input/result ownership.

The application entry exercises real HUD.present(), StormRadar.select_contact(), contact_readout() and projection() on snapshots from all three real quickplay models. It checks identity movement and invalidation through HUD refresh, malformed values through both HUD and radar, no hidden cargo, both invalid flags with missing IDs, existing locked trace/filled contact behavior, native tooltip agreement, original radar deep ownership and unchanged simulation snapshots. It also checks legacy and explicit damage-control v1 JSON roundtrips and no added persistent fields. These are headless application/projection checks with synthetic snapshot fault injection; mouse hit testing and human desktop rendering were not separately exercised.

Before/after SHA256 checks preserved all existing test files and historical stage documents. Both new suites are registered exactly once at the end of SCRIPT_SUITES; all original registrations and runner execution behavior remain byte-for-byte intact after removing the two added registration lines. There are now 109 unique suites, each with an existing tests/<suite>_test.gd. No original assertion, suite or function was edited, removed, skipped or weakened. Scope and UTF-8/LF/no-invisible-format-character checks completed without Git.

## Complete-regression gate and limits

**Measured complete default-regression assertion total: NOT MEASURED in this session.** The user's explicit short-session instruction prohibits running the complete tools/regression.py inside this worker and caps execution at two targeted Godot scripts. Accordingly the full gate remains pending: one actual complete default run must pass with **at least 204356 total assertions**, all existing suites/assertions retained, and zero failures/engine diagnostics. Focused counts, previous reports and repeated runs cannot establish that total, and this document does not claim the floor has been verified.

Only the implementation, two new tests, runner registrations, version and required documentation changed. No GUI client, desktop automation, human playtesting, independent editor import, PCK/EXE/ZIP export, web build, deployment, publication, Git operation, parent-directory access or remote synchronization was performed. This is an implemented feature with passing targeted checks, not full-stage acceptance or a release.
