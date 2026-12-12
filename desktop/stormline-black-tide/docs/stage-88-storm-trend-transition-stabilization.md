# Stage 88 / v0.2.54: Storm Trend Transition Validation Stabilization

Behavior-preserving stabilization; focused worker checks pass, complete-stage acceptance remains pending.

## Implementation and preserved policies

The reference-candidate prepass and result-producing pass in observe(records, ordered_series=false) previously repeated identity, timestamp and ordered-sequence validation. Both now call one private, pure _classify_transition() on already normalized observations. It only returns existing reasons: no normalization, movement arithmetic, history commits, reference selection or snapshot acquisition.

Exact result precedence is preserved:

1. Duplicate IDs precede malformed samples, including malformed aliases.
2. A malformed unique sample remains invalid_sample.
3. An absent or different-identity predecessor yields baseline.
4. time_regression precedes sequence errors.
5. A lower ordered sequence yields invalid_sequence before equal-time position conflict.
6. Equal-time accepted sequences yield duplicate or conflicting_time according to position.
7. A later timestamp with a non-increasing ordered sequence yields invalid_sequence.
8. Only an eligible transition reaches unchanged _compare() arithmetic, including invalid_interval and unsafe_arithmetic.

The passes retain separate predecessors and original advancement/reset rules. Reference selection excludes regressions, conflicts and invalid ordered sequences; the result pass still commits a time-regression point as a rewind baseline. Conflicts, invalid sequence and unsafe arithmetic drop result history. Candidate eligibility is not preemptively filtered by arithmetic that runs later. Reference order/newest-other selection without sorting, last-12 FIFO clipping, multi-row replay, identity isolation, disappearance cleanup and legacy sequence-keyed independent markers are unchanged.

Stage 87's deep singleton snapshot and exact normalized singleton duplicate shortcut remain byte-for-byte intact. Identical singleton refreshes leave the owned history dictionary instance untouched and return independently owned neutral results. Multi-row-to-singleton transitions still commit pruning. Normalization, display validation, text policy, signatures, result fields, reason strings, thresholds, formatting and arithmetic tolerances are unchanged.

No changes to simulation, economics, navigation, HUD behavior, v1 saves, damage-control opt-in, records, sidecars or player-profile policy. Quickplay retains exactly black-tide, needle-bank and cross-current. Application configuration changes only its existing version value to 0.2.54.

## Coverage and preservation

The new pure SceneTree entry tests observe() using synthetic public records and literal independent expectations. Its table crosses earlier/equal/later sequence and time, unchanged/moved positions, same/changed voyage identity, and singleton/multi-row input. Equal IDs in one call explicitly expect duplicate_id. Exact neutral dictionaries use independently expected sequence IDs. Rejection/duplicate cases check the next observation and another accepted step, proving baseline clearing, retention, duplicate advancement and rewind using simple displacement/elapsed-time values.

Focused fixtures cover malformed/duplicate-ID middle rows with recovery, invalid-ID aliases, replay, reference filtering versus rewind commits, each identity field, arithmetic-unsafe candidates retaining reference eligibility, legacy independent marker updates, disappearance, input/result mutation isolation, nested singleton no-commit ownership and multi-row-to-singleton pruning. Tests never call the production classifier or copy Stage 50/87 suites.

All **115 existing tests** remain byte-for-byte unchanged. All **106 prior SCRIPT_SUITES registrations** retain their order; the new entry is appended exactly once, giving **107 unique scripts**, all with existing entry files. Including import/smoke-tool checks, the default collection has 109 checks. Runner counting, diagnostics, source-integrity/unexpected-player-file checks and every execution path remain unchanged. The 99 historical documentation files other than task-plan are unchanged; task-plan retains its exact original prefix.

Delivery is limited to six allowed files: the observer, new test, runner registration, project version, this document and task-plan append. Before/after SHA-256 inventories verify preservation and scope without Git or parent access. Modified/added text is UTF-8 LF without invisible format/zero-width watermark characters.

## Actual focused verification

Official engine: /usr/local/bin/godot4, 4.3.stable.official.77dcf97d8. Commands executed from the project directory:

    /usr/bin/python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage88_storm_trend_transition --evidence-dir "$PWD/tools/runtime/stage88-storm-trend-transition/pure"
    /usr/bin/python3 -B tools/regression.py --godot /usr/local/bin/godot4 --suite stage87_singleton_storm_trend_app --evidence-dir "$PWD/tools/runtime/stage88-storm-trend-transition/application"
    TMPDIR="$PWD/tools/runtime/stage88-storm-trend-transition/python-temp" /usr/bin/python3 -B -X utf8 -m unittest discover -s tools -p 'test_*.py' -v

The Python temporary directory was created beforehand. The existing runner supplies --headless --audio-driver Dummy, explicit --log-file .txt paths and a separate fresh isolated profile for each invocation. Selected-suite mode skips editor import and smoke-tool execution. Python tool tests mock processes and launch no additional Godot entries.

| Executed check | Assertions/tests | Exit | Engine diagnostics |
| --- | ---: | ---: | ---: |
| New Stage 88 pure entry | 740 assertions | 0 | 0 |
| Unchanged Stage 87 application, including all Stage 50 scenarios and inherited Stage 46/47 helpers | 4,659 assertions | 0 | 0 |
| Existing Python regression/export-tool unit tests | 12 tests | 0 | Not applicable |

The two Godot entries total **5,399 focused assertions, zero failures**. Both summaries were read back: passed=true, full_regression=false, sources_unchanged=true, unexpected_player_files=[], exit=0 and diagnostic_count=0. No failed engine runs or repeated counts are included. Preservation was checked again after execution. Temporary evidence, explicit logs, profiles, Python fixtures and hash snapshots were confined to tools/runtime/stage88-storm-trend-transition/, read back and removed before delivery; no workspace .log or .tmp files were introduced.

The two-entry session limit permits the new pure suite and unchanged Stage 87 application suite, directly reusing Stage 50 coverage. The separate unchanged Stage 87 pure entry was not executed here and remains registered for enclosing validation. No independent editor import was executed; script parsing/execution is not an editor import or rendering gate.

## Supplied baseline and pending acceptance

The **supplied published Stage 87 receipt** reports commit **685f8e81aec95c7465c16a07756621742f6a6a93**, **108/108 suites/checks and 203,616 assertions**. This is the attributed supplied publication baseline, not a newly executed Stage 88 result or remote readback.

The historical Stage 87 worker document records an earlier **5,996 focused assertions** and **unmeasured complete default gate**. That historical report is preserved. It and the supplied later publication receipt are distinct evidence; neither is counted as this worker's execution.

**Stage 88 complete default-regression count: not measured.** The short-session rule prohibits running it here. Complete-stage acceptance requires one actual complete default regression retaining every prior suite, **at least 203,616 assertions and no reduction from any higher verified baseline**, zero failures and zero engine diagnostics. Coverage is additive and prior tests/registrations remain intact; focused, historical or repeated counts are never combined to claim the floor. This gate remains pending for the enclosing validation workflow.

No GUI client, desktop automation, human playtesting/rendering acceptance, PCK/export, EXE/ZIP, binary publication, web build/deployment, Git commands, parent/sibling access, remote synchronization or external publishing was performed. Headless application checks do not establish human desktop acceptance or complete-stage acceptance.
