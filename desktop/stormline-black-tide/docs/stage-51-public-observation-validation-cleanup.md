# Stage 51 / v0.2.18 — Public Observation Validation Cleanup

## Stabilization scope

`observed_storm_markers._text()` and the identity loop in `storm_marker_trends._normalize()` duplicated the same Unicode rejection policy. The existing trend script now owns one pure static `accepts_text(value, limit)` predicate. The collection keeps `_text(value, limit)` as a delegating compatibility wrapper through its existing preload; the observer delegates only its character/length check. There is no new module, global class or dependency cycle.

The predicate accepts only String values, checks the original Godot `String.length()` against the supplied maximum, and rejects exactly U+0000–001F, U+007F–009F, U+00AD, U+061C, U+180E, U+FEFF, U+200B–200F, U+2028–202E, U+2060–206F and U+FFF9–FFFB. It does not coerce, trim, sanitize or normalize. Each of the three identity fields still independently requires 1–128 characters and equality with `strip_edges()`. The collection event still permits empty text, checks its 120-character limit before its existing output edge trimming, and the observer continues to ignore event content under its separate record contract.

The collection whitelist and exact snapshot shape, observer record shape, numeric/position/time/phase/wind/storm checks, one-argument observer behavior, ordered FIFO/capacity 12, sequence/reference/neutral/arithmetic rules, duplicate/conflict/rewind and identity transitions, copies and rejected-call immutability remain intact. Main/HUD lifecycle, controls, panels, radar, simulation, economics, energy, scoring, exactly three quickplay contracts, v1 saves, Store/CAS, Records and sidecars are unchanged. No record fields or mechanics are added.

## Changed files and coverage

- Production: only `src/storm_marker_trends.gd` and `src/observed_storm_markers.gd` contain the refactor.
- `tests/storm_marker_trends_test.gd`: append the deterministic matrix through its existing `_init()` entry point. Explicit expected tables cover representable forbidden singleton/range endpoints, permitted embedded neighbours, Chinese and supplementary Unicode, wrong Variant types, identity lengths 0/1/127/128/129, event lengths 0/119/120/121, identity edge whitespace, and event trimming before/after the raw limit. Real normalize/begin/record calls check exact accepted outputs, rejected collection state, identity/sequence/time continuation and input immutability. Both observer modes check their distinct event contract, invalid-identity neutral/reset/recovery and copy isolation. The U+0000 runtime-fixture limit is stated below.
- `project.godot` and `README.md`: version/development label 0.2.18 / Stage 51.
- This document and an appended `docs/task-plan.md` entry. Existing suites, registrations/order, test functions/assertions and historical stage documents are preserved. No new suite is registered.

## Verification status

Official `4.3.stable.official.77dcf97d8`, project Compatibility renderer, headless/Dummy. Only the existing `storm_marker_trends` and `stage50_live_storm_marker_trend_progression` entry points were run. The established runner supplies explicit writable engine logs, isolated user profiles, strict parser/runtime/warning diagnostic rejection, source fingerprints and unexpected-player-file scanning. Logs/profiles/fixtures remain outside source.

Final command (from the standalone project root):

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite storm_marker_trends --suite stage50_live_storm_marker_trend_progression --evidence-dir /tmp/stormline-stage51-4qu48kte/verified
```

- `storm_marker_trends`: **7,054 checks, 0 failures, 0 diagnostics**. Its original 969 executed assertions remain; the appended matrix adds 6,085 meaningful checks.
- `stage50_live_storm_marker_trend_progression`: **4,536 checks, 0 failures, 0 diagnostics**, preserving real live FIFO and existing application/HUD helper coverage.
- Focused total: **11,590 checks**, not a complete-regression count. Runner `passed` and `sources_unchanged` are true; unexpected player files and isolated-profile score files are empty.
- Evidence: `/tmp/stormline-stage51-4qu48kte/verified/summary.json`, captured/engine logs and isolated profile. `/tmp/stormline-stage51-4qu48kte/baseline.json`, `preservation.json` and `source-diff.txt` retain pre-edit fingerprints and the final preservation/content review. Generated evidence is not mirror content.

**NUL fixture boundary:** in this Godot build `String.chr(0)` is empty; concatenation, explicit UTF-32 decoding and String index replacement also failed to materialize an embedded NUL. The final matrix explicitly asserts the empty-construction fact and tests that actual empty String through all collection APIs and both observer modes (identity rejected, event accepted). U+0001 and U+001F exercise the representable C0 endpoints. The exact original `code < 32` production rule, including U+0000, is preserved verbatim, but **embedded U+0000 rejection has not been runtime-exercised**. No false rejected-NUL claim or altered production rule is used to pass the matrix; this remains a coverage limit against the requested boundary matrix.

Earlier fixture iterations failed on the unmaterialized NUL expectation; one attempted integer assignment to a String index failed parser type checking. Those failed runs remain in the evidence root (`focused`, `focused-retry`, `focused-final`, `focused-indexed`, `focused-confirmed`). Final verified source uses typed Strings and independent expected outcomes; no diagnostics or checks are suppressed. No other headless suite entry point was executed.

The supplied Stage50 published full-regression baseline is **65,278 assertions**. Stage50's historical document records focused runs of **969** and **4,536** checks (**5,505** together), expressly not a measured complete regression. These are distinct evidence and historical results are not rewritten. Stage51 must eventually measure a complete regression at least 65,278 and at least any higher measured pre-change baseline; no inferred total substitutes for that run.

Full regression is **pending**, because this worker's explicit short-session instruction forbids it. A clean focused run does not validate the full stage. Editor import, PCK/export, desktop rendering/focus/audio, human playtesting, EXE/ZIP creation and web deployment are unperformed. Source synchronization is **pending**: this standalone worker may not run Git or access parent directories, so it cannot fetch/inspect/push or verify the remote commit and per-file Git blobs. No synchronized or published status is claimed.
