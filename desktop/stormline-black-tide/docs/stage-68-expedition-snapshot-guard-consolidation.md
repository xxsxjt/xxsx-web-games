# Stage 68 / v0.2.35: expedition snapshot payload guard consolidation

## Change and preserved contract

`State.act` now calls one explicitly typed private helper for the existing outer-key, active-token and snapshot validation expression shared by `abandon` and `settle`. Evaluation remains exact payload keys first, token equality second and snapshot validity last; each action keeps its original rejection message and position in the transition. `recover_interrupted` retains its separate empty-payload route. Stage 67's terminal-failure predicate and every threshold are unchanged.

The refactor leaves strict outer payload keys separate from snapshots, which retain their existing additional public-field allowance. It adds no coercion, public API, campaign field, subsystem or gameplay behavior. Quickplay, all three contracts, legacy and damage-enabled v1 saves, resources, history, path progression, chart success requirements and work-order behavior retain their existing rules.

The standalone Stage 68 `SceneTree` entry reaches `State.act` through normally constructed legacy and damage-enabled campaigns; its chart fixture selects the chart contract from `launch_spec`. It covers exact outer keys, current/foreign/stale tokens, non-Dictionary snapshots, each required snapshot field, identity and phase mismatches, numeric ranges and types (including bool, NaN and infinities), scan/tow/reason values, damage-extension compatibility, chart-only completion and positive controls for additional public fields. Boundary checks distinguish unscanned approach abandonment from scanned-and-towed return abandonment, strict dock-below-one abandonment from approximate success at representable neighbors, and success, explicit failure, abandon and interrupted recovery. Rejections compare serialized state/payload bytes for nonfinite-safe immutability, full result shape/message, repeat behavior and nested copy isolation; accepted controls compare independently derived exact resource, history, revision and v1 results. Recovery continues to reject nonempty payloads.

## Targeted validation

Official Godot 4.3 stable headless with Dummy audio ran the existing Stage 67 entry and the independent Stage 68 entry once each through the original runner. Each invocation used `--log-file`, isolated user profiles and external `/tmp` evidence; no editor import, main scene, full regression, graphical client or game package ran.

| Entry | Assertions | Failures | Diagnostics |
| --- | ---: | ---: | ---: |
| Existing Stage 67 terminal integrity | 1,215 | 0 | 0 |
| New Stage 68 snapshot payload guards | 6,184 | 0 | 0 |
| Successful targeted execution total | 7,399 | 0 | 0 |

Python `python3 -B -m unittest discover -s tools -p test_regression.py -v`: **7 tests passed**. Evidence is in `/tmp/stormline-stage68-q3xlo0fp/qa` and `/tmp/stormline-stage68-q3xlo0fp/corrected`. Both runner summaries report unchanged runtime/source fingerprints and no unexpected expedition or player files in isolated profiles. The first Stage 68 attempt emitted Godot type-comparison diagnostics from deliberate mismatched identity types; the fixture was narrowed to foreign/null string identity values and a guarded short-circuit case, then Stage 68 was rerun cleanly. Its first-run assertions are not included in the successful count.

The inherited **109,040 assertion floor is not a measured full-run total** and is not added to the 7,399 targeted executions. Full-stage acceptance remains pending until integration runs every retained registered suite and confirms at least 109,040 assertions with zero failures. This worker ran only the two specified Godot script entries and the Python runner unit tests.

## Reproduction commands and limits

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 \
  --suite stage67_expedition_success_terminal_integrity \
  --suite stage68_expedition_snapshot_payload_guards \
  --evidence-dir /tmp/stormline-stage68-q3xlo0fp/qa
python3 -B -m unittest discover -s tools -p test_regression.py -v
```

The first combined run recorded Stage 67's passing 1,215 assertions and the Stage 68 fixture diagnostics. The corrected Stage 68 run was:

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 \
  --suite stage68_expedition_snapshot_payload_guards \
  --evidence-dir /tmp/stormline-stage68-q3xlo0fp/corrected
```

No full integration suite, independent editor import, simulation regression, desktop playtest, export, EXE/ZIP build, webpage build, Git operation, remote synchronization or publication was performed. Targeted headless rule checks are complete; integration and desktop/manual acceptance remain outstanding.
