# Stage 66 / v0.2.33: Expedition Settlement After Telemetry Loss

Local feature implementation; targeted acceptance is recorded below. Canonical full regression and desktop/manual acceptance remain pending in this bounded worker.

## Preparation boundary

Previously, a missing required reference sample caused VoyageSegments to discard its active measurement truthfully. A later capture could not prove a complete voyage, so main returned before Store indefinitely even when ExpeditionState accepted the natural terminal.

VoyageReference now provides additive `prepare(public, records, expected) -> String` dispositions: `captured`, `unavailable`, and `rejected`. The existing bool `capture`, begin/observe signatures, rejection atomicity, measurement copying, promotion and public `view()` shape are preserved. VoyageSegments is unchanged: no missing travel is bridged, restarted or reconstructed.

`begin` still binds the initialized deployment identity and additionally retains its original timestamp, a nonregressing bound observation timestamp and the most recent finite bound position, entirely in memory. `observe` marks prior measurement loss only when an existing active whole measurement disappears without a terminal record during an earlier nonterminal observation. Missing required fields, identity/time invalidation and unmeasurable displacement can cause that discard. Subsequent bound observations can advance validation evidence but cannot restart measurement. An invalid required sample's valid bound timestamp is still a lower bound for the eventual terminal. Foreign identities cannot replace this evidence. Terminal samples cannot replace the independent evidence used to validate their own displacement, including when preobserved.

Main first obtains the authoritative State settlement exactly as before. Only then does preparation accept either disposition. `unavailable` requires successful begin, original bound identity, proven earlier observer loss, no existing candidate, a valid terminal outcome and all required finite reference fields, a nonregressing terminal time, and an expected revision in the existing State range that can still increment. Terminal displacement must also be finite and measurable against the retained evidence when time advances. Main's actual begin remains after the paid launch was successfully saved and initialized.

No begin, direct observer clear/cancel without a witnessed discard, failed capture alone, malformed/missing fields, foreign identity, wrong outcome, stale time, invalid revision or an existing candidate yields an unavailable result. Failure introduced by the supplied terminal itself remains rejection, including Vector2 displacement/length overflow. Rejection changes no observer, bound evidence, candidate or previous reference. The frozen original terminal stays pending for a valid retry. State remains responsible for deployment authority, successful/failed outcome validity, save-compatible damage fields and economics; the reference API does not replace it.

Missing optional energy alone still permits a complete reference with `energy_spent_points=null`. No save keys, schema changes, inferred telemetry, randomness, persistent status or new UI screen are added. Sim, Catalog, Damage, State economics/history, Store/CAS, manual segments, voyage review, work orders and navigation are unchanged.

## Persistence and retries

When preparation accepts, main freezes the disposition beside the original State change and original expected revision. It removes the capture request only after acceptance. Store retries reuse that same result, CAS revision and reference decision; they do not calculate another settlement, prepare again or capture again. Empty/direct duplicate retries are harmless. A Store failure keeps the original active archive and previous reference. A conflict retains the original candidate and existing explicit discard/reload behavior; retries cannot overwrite the winning archive. CAS remains a revision/byte observation check, not a cross-process atomic lock.

After a successful Store write, `captured` follows the original exact-candidate promotion path. `unavailable` calls the existing stop lifecycle, discarding only the in-flight measurement/evidence and retaining the complete previous reference, selection and visibility. With no previous reference it remains empty. Real manual segments never substitute for the whole measurement. Pending state is cleared only after Store reports success under its existing write/readback conditions.

The existing expedition notice reports `结果待保存，尚未入账` on write failure; rejected preparation also says `尚未入账`. Only successful unavailable persistence adds `本航结果已入账；遥测中断，未生成上航参考；此前参考（如有）已保留。` The dock and next paid launch remain accessible after saving.

## Changes and preservation

Eight source-change files: `src/voyage_reference.gd`, `src/main.gd`, the two new Stage66 tests, append-only suite registration in `tools/regression.py`, `project.godot` version 0.2.33, this document and an appended `docs/task-plan.md` entry.

Every pre-existing tests/*.gd and tests/*.cjs file and historical stage document was hashed before editing and is preserved byte for byte. All 72 prior runner registrations retain their original order; exactly two unique existing script paths are appended, giving 74 script entries. No existing test function or assertion was removed, weakened, skipped or reordered. Changed text uses UTF-8 LF and contains no invisible format/watermark characters. Generated fixtures, logs, profiles and preservation evidence are external to the source change under /tmp.

## Targeted verification

```sh
python3 -B -m unittest discover -s tools -p test_regression.py -v
python3 -B tools/regression.py --godot /usr/local/bin/godot4 \
  --suite stage66_reference_measurement_availability \
  --suite stage66_expedition_settlement_without_reference_app \
  --evidence-dir /tmp/stormline-stage66-handoff-final-20261211
```

Only these two Godot script entries are selected; no full regression is run. The existing runner supplies official Godot `4.3.stable.official.77dcf97d8`, Compatibility/headless, Dummy audio, explicit per-entry `--log-file` and isolated user profiles. The application uses actual isolated Store files under /tmp, native actions and real saved paid launches. Its observer subclass injects a missing wind field solely into the optional reference observer after one simulated second. It immediately continues observing the unmodified real sample. Neither Sim nor State receives that malformed sample. Natural success/failure comes from the unchanged legal pilot/idle controls, with every simulation step equal to an independent unchanged Sim initialized from the saved active launch. Malformed terminal rejection is a separate reference-preparation fixture; it never fabricates a Sim terminal or bypasses State/Store.

| Final selected entry | Executed assertions | Independent Stage66 additions | Failures / diagnostics |
| --- | ---: | ---: | --- |
| Reference availability, including retained Stage57/reference checks | 645 | 227 | 0 / 0 |
| Settlement application, including retained capture/write/legacy scenarios | 732 | 49 | 0 / 0 |
| Total | 1377 | 276 | 0 / 0 |

The 276 additions exclude inherited suites and assertions in reused harness/setup/cleanup helpers. Six reused launch-result wrappers remain executed assertions but are excluded from the independent addition count. Intermediate printed counts are cumulative and are not added again. Python runner checks: 7 tests passed. The continuation reran the same two entries with the counts above. Final evidence is `/tmp/stormline-stage66-handoff-final-20261211/summary.json`; both entries passed with zero diagnostics, unchanged 110 runtime source fingerprints and no unexpected player files in the isolated profile.

Pure additions cover earlier discard followed by valid success/failure, identity and original/latest timestamp bounds, terminal arithmetic including preobserved endpoints, malformed/foreign/stale requests without mutation, candidate misuse, bool rejection, lifecycle reset, returned-copy isolation, legacy optional energy and unchanged complete output/promotion. The retained Stage57 terminal capture regressions execute unchanged.

Application additions cover naturally produced success/failure, initially empty and selected/hidden previous references, actual backup-write obstruction with preserved primary/held-backup bytes, repeated failed retries and immutable result/revision/disposition, successful retry without promotion, duplicate presentation/direct retry idempotence, one authoritative revision and State resources/history, persisted state equality, dock/next-launch access and a competing Store winner with unchanged bytes. Retained scenarios verify normal promotion, original rejected-terminal retry, continuous legacy measurements without automatic extension, and unchanged three quickplay contracts plus primary/backup score/sidecar bytes.

Development evidence is retained separately. The first run (`/tmp/stormline-stage66-targeted-a`) had four new application fixture failures because it compared the pre-obstruction `.bak` file list after intentionally moving that backup to `.held`; no engine parse/runtime diagnostics occurred. The fixture now compares the obstructed file set and original held-backup bytes explicitly. The next run (`/tmp/stormline-stage66-targeted-final`) passed 1374 assertions with zero diagnostics. A final review added the preobserved-terminal displacement safeguard and two independent assertions; final results above supersede earlier counts. A final coverage-count audit excluded six launch-helper wrappers from independent additions without changing their assertions. The first attempt to write that count correction used a pathlib keyword unsupported by the local Python, and its following runner attempt found an existing evidence directory; neither wrote source or executed Godot. The correction then used UTF-8 byte writes and a fresh evidence directory. Repeated runs do not increase new coverage.

## Acceptance still pending

The supplied retained assertion floor is **105585**. Existing suites and assertions remain intact and this stage adds 276 independently counted assertions; the derived retained-plus-new floor is **105861**, not a measured full-run total. **Actual canonical full assertion total: not measured here.** Integration acceptance must execute the canonical runner, obtain at least 105585 actual assertions, zero failures and zero parse/runtime diagnostics. The short-session instruction expressly forbids that full run inside this worker, so full acceptance remains pending.

No independent editor import, GUI launch, desktop automation, human playtesting, PCK/export, EXE/ZIP, website build, Git command, parent-directory access, source synchronization/remote readback or binary publication was performed. Only targeted headless application execution is claimed. This stage does not establish overall project completion or desktop/manual acceptance.
