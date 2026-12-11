# Stage 67 / v0.2.34 — Expedition Success Terminal Integrity

## Concrete bug and invariant

`ExpeditionState._snapshot_valid` already accepted a failed settlement only with a nonempty failure reason and at least one terminal failure condition. Its success branch independently checked most of the opposite conditions but omitted overload. Consequently an otherwise valid `phase="success"`, empty-reason, scanned/towed/docked snapshot with `overload=1.0` could award credits/materials, append its offer to the campaign path and record success. The same overload with `phase="failed"` and a reason was correctly treated as failure. StormSim already requests cable-snap failure at that overload; simulator behavior is unchanged.

After existing identity/type/range/optional-damage validation, one explicitly typed local `terminal_failure` holds the unchanged production failed-settlement predicate. Success requires its negation, failure requires it plus the existing reason, and nonterminal/abandon validation reuses its negation. All other success requirements, including chart completion and approximate dock equality, remain unchanged. This removes duplicated thresholds and prevents success from bypassing any recognized failure condition.

| Existing condition | Exact terminal boundary | Valid success neighbor | Opposite neighbor |
| --- | --- | --- | --- |
| Hull, battery, cargo integrity | `<= 0` | Smallest positive binary64 value | Negative neighbor fails existing range validation |
| Time | `>= contract.deadline` | Adjacent lower binary64 value | Adjacent higher value remains valid failed-settlement input |
| Overload | `>= 1` | Adjacent lower binary64 value | Above 1 fails existing range validation |
| Optional damage water | `>= 100` | Adjacent lower binary64 value | Above 100 fails existing damage validation |

Deadlines are rebuilt from the active Catalog contract; water applies only to damage-enabled archives. Tests use exact neighboring binary64 values, including both sides of zero, rather than approximate-equality tolerance or guessed deltas. No new gameplay threshold is introduced.

## Atomicity and compatibility

Validation still precedes every reward/resource/path/history change in `State.act`. Rejected success returns the original deep-copied state with the unchanged `{ok, state, message}` shape. It cannot award credits or parts, change hull/battery/pressure or persistent damage, advance sector/leg/path, clear or replace the active contract/token, increment revision/deployment, alter modules or append partial history. Tests compare both complete input and returned state against a deep copy and mutate a rejected return to verify isolation.

Legitimate below-threshold successes retain exact payouts, resource projection, one revision, one history event and six-deployment completion. Existing terminal failures retain no reward/progress, rescue hull loss, pressure, damage projection and dock return. Failure reason remains mandatory. Strict overload handling for return/abandon is unchanged.

Quickplay's three contracts, public APIs/return shapes, Catalog, Damage, Sim, main, Store and v1 schema/persistent fields are unchanged. Both legacy archives without damage and explicitly damage-enabled archives are covered. Static inspection of `main._close_deployment` confirms it calls State first and returns on `not change.ok`, before reference preparation or Store retry; the rejected pending action has no State change. No new application fixture was needed for this State validation fix. This inspection is not an application runtime test.

## Changed files and preservation

Six files: `src/expedition_state.gd`, new `tests/stage67_expedition_success_terminal_integrity_test.gd`, `tools/regression.py` (one appended suite), `project.godot` (0.2.34), this document and appended `docs/task-plan.md`.

Before editing, all 81 pre-existing tests/*.gd and tests/*.cjs files and 78 existing documents other than task-plan were hashed; they remain byte for byte unchanged. The previous task-plan bytes remain an exact prefix. All 74 prior registered suites retain their order; the one new unique existing script is appended, giving 75 suites. No existing assertion/function/suite was removed, weakened, skipped or reordered. Review uses external pre-edit copies and SHA-256 comparisons, without Git. Changed/added text is UTF-8 LF with no invisible format or watermark characters.

## Actual targeted verification

```sh
python3 -B tools/regression.py --godot /usr/local/bin/godot4 \
  --suite expedition_state \
  --suite stage67_expedition_success_terminal_integrity \
  --evidence-dir /tmp/stormline-stage67-83agnjq3/qa
python3 -B -m unittest discover -s tools -p test_regression.py -v
```

The selected runner invoked official Godot `4.3.stable.official.77dcf97d8` with `--headless --audio-driver Dummy`, explicit per-script `--log-file` under the external evidence directory, and isolated user profiles under that same /tmp directory. Exactly two Godot test-script entries ran, once each, without editor import or full regression.

| Entry | Actual assertions | Failures | Diagnostics |
| --- | ---: | ---: | ---: |
| Existing expedition_state | 379 | 0 | 0 |
| New Stage67 terminal integrity | 1215 | 0 | 0 |
| Total executed | 1594 | 0 | 0 |

Python runner checks: 7 tests passed. Evidence: `/tmp/stormline-stage67-83agnjq3/qa/summary.json`. Both Godot entries exited 0, runtime source fingerprints were unchanged, and the isolated profile contained no unexpected player files.

The new standalone suite inherits no other tests. It covers legacy/damage-enabled campaigns, equipped modules, existing paid launch history and prepared kits; first and sixth deployment boundary matrices; exact threshold and both immediate neighbors for success and failure; missing failure reason; overload return/abandon; repeated rejection and returned-copy isolation. Two six-deployment legal rule-fixture journeys include chart completion and normal settlement controls. These are deliberate State inputs, not naturally simulated deliveries or human play. The new suite and original suite passed on their first execution; no assertion was adjusted to obtain a pass.

## Assertion ratchet and validation limits

The commander-supplied retained floor is **107825**. All existing tests and suite order are preserved, and the new independent suite executes **1215** added assertions. The retained-plus-new structural floor is **109040 (107825 + 1215)**. This accounting is not a measured full-run total, and the 379 existing assertions are not counted as additions. The canonical full assertion total remains unmeasured in this worker; integration must run all retained suites and satisfy at least the 107825 ratchet with zero failures.

No full regression, independent editor import, application/Sim regression entry, GUI client, desktop automation, human playtest, PCK/export, EXE/ZIP, website build, Git command, parent-directory access, synchronization/remote readback or publication was performed. Logs, profiles, preservation baselines and review evidence are under /tmp, with no workspace .log/.tmp output. Targeted rule validation is complete; full integration and desktop/manual acceptance remain untested.
