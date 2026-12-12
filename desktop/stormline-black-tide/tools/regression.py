"""Bounded Godot 4.3 headless checks; never starts a desktop game window."""

import argparse
import datetime as dt
import hashlib
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys


SCRIPT_SUITES = (
    "app", "journey", "records", "audio", "flooding_terminal_audio", "layout", "input", "docking", "robustness",
    "cargo_tow", "recovery", "recovery_app", "terminal_priority",
    "terminal_storm_event_precedence", "docking_lifecycle",
    "needle_recovery", "needle_lifecycle", "needle_keyboard", "needle_held_lifecycle",
    "interaction_feedback", "tow_risk_feedback", "towline_visual_feedback",
    "world_visibility_lifecycle",
    "presentation_lifecycle", "breakwater_journey", "cross_current_app",
    "cross_current_route_feedback",
    "rule_threshold_language",
    "voyage_review", "voyage_review_app", "voyage_review_replay",
    "expedition_state", "expedition_store", "expedition_sim", "expedition_app",
    "tide_survey", "tide_survey_app",
    "damage_control", "damage_control_app",
    "energy_budget", "energy_feedback_app",
    "work_order", "work_order_app",
    "public_navigation", "public_navigation_app",
    "voyage_segments", "voyage_segments_app",
    "voyage_reference", "voyage_reference_app",
    "storm_marker_trends", "storm_marker_projection",
    "storm_marker_visual_integration",
    "storm_marker_trends_visual_integration",
    "observation_integrity",
    "stage50_live_storm_marker_trend_progression",
    "navigation_leg_reference", "navigation_leg_reference_app",
    "navigation_approach", "navigation_approach_app",
    "stage57_terminal_voyage_capture", "stage57_terminal_voyage_capture_app",
    "stage58_voyage_review_input", "stage58_voyage_review_input_app",
    "stage59_voyage_review_validation",
    "stage60_resilient_storm_telemetry", "stage60_resilient_storm_telemetry_app",
    "stage61_survey_completion_range_integrity",
    "stage62_voyage_review_payload_roundtrip",
    "stage63_voyage_review_expedition_isolation",
    "stage64_voyage_review_replay_rules",
    "stage65_voyage_review_terminal_bootstrap",
    "stage65_voyage_review_terminal_bootstrap_app",
    "stage66_reference_measurement_availability",
    "stage66_expedition_settlement_without_reference_app",
    "stage67_expedition_success_terminal_integrity",
    "stage68_expedition_snapshot_payload_guards",
    "stage69_terminal_voyage_telemetry_reconciliation",
    "stage69_terminal_voyage_telemetry_reconciliation_app",
    "stage70_backup_recovery_preview",
    "stage70_backup_recovery_preview_app",
    "stage71_navigation_motion",
    "stage71_navigation_motion_app",
    "stage72_navigation_motion_stability",
    "stage74_navigation_inspection",
    "stage74_navigation_inspection_app",
    "stage75_terminal_replay_event_identity",
    "stage75_terminal_replay_event_identity_app",
    "stage76_review_notification_cursor",
    "stage77_resilient_radar_survey",
    "stage77_resilient_radar_survey_app",
    "stage78_navigation_route_preview",
    "stage78_navigation_route_preview_app",
    "stage79_navigation_reef_passages",
    "stage79_navigation_reef_passages_app",
    "stage81_navigation_route_comparison",
    "stage81_navigation_route_comparison_app",
    "stage82_navigation_route_chart",
    "stage82_navigation_route_chart_app",
    "stage83_navigation_route_chart_contacts",
    "stage83_navigation_route_chart_contacts_app",
    "stage85_navigation_route_contact_focus",
    "stage85_navigation_route_contact_focus_app",
    "stage86_navigation_route_contact_profile",
    "stage86_navigation_route_contact_profile_app",
    "stage87_singleton_storm_trend",
    "stage87_singleton_storm_trend_app",
    "stage88_storm_trend_transition",
    "stage89_stable_radar_contact_readout",
    "stage89_stable_radar_contact_readout_app",
    "stage90_radar_contact_picker",
    "stage90_radar_contact_picker_app",
    "stage91_hazard_boundary_clearance",
    "stage91_hazard_boundary_clearance_app",
    "stage92_radar_selection_validation",
    "stage93_hazard_motion",
    "stage93_hazard_motion_app",
    "stage94_hazard_course_preview",
    "stage94_hazard_course_preview_app",
    # [stage95] Radar hazard course preview visual hardening.
    "stage95_hazard_course_preview_visual",
    "stage95_hazard_course_preview_app",
    # [stage96] Radar preview adapter stabilization.
    "stage96_hazard_course_preview_stabilization",
    "stage96_hazard_course_preview_stabilization_app",
    # [stage97] Selected public hazard circle course window.
    "stage97_hazard_course_window",
    "stage97_hazard_course_window_app",
    # [stage98] Selected hazard course window endpoint markers.
    "stage98_hazard_course_window_markers",
    "stage98_hazard_course_window_markers_app",
    # [stage99] Reuse selected hazard course window radar markers.
    "stage99_hazard_course_window_markers",
    "stage99_hazard_course_window_markers_app",
    # [stage100] Radar window marker adapter stabilization.
    "stage100_hazard_course_window_markers_stabilization",
    # [stage101] Explicit expedition corruption recovery and detached fallback.
    "expedition_state_corruption",
)
REQUIRED_CHECKS = ("import", *SCRIPT_SUITES, "smoke_tool")


def source_hashes(root):
    paths = [root / name for name in ("project.godot", "export_presets.cfg")]
    for folder, pattern in (("src", "*.gd"), ("scenes", "*.tscn"),
                            ("tests", "*.gd"), ("tools", "*.py"), ("tools", "*.gd")):
        paths.extend((root / folder).rglob(pattern))
    return {str(path.relative_to(root)).replace("\\", "/"): hashlib.sha256(path.read_bytes()).hexdigest()
            for path in sorted(paths)}


def isolated_environment(profile):
    """Give each headless run a new application-data and temporary root."""
    env = os.environ.copy()
    for key in ("APPDATA", "LOCALAPPDATA", "TEMP", "TMP", "USERPROFILE",
                "HOME", "XDG_DATA_HOME", "XDG_CONFIG_HOME", "XDG_CACHE_HOME"):
        folder = profile / key
        folder.mkdir(parents=True, exist_ok=False)
        env[key] = str(folder)
    return env


def scan_unexpected_player_files(profile):
    """List known player-save artifacts under one isolated profile, without following links."""
    root = Path(profile)
    info = root.lstat()
    reparse = getattr(info, "st_file_attributes", 0) & getattr(stat, "FILE_ATTRIBUTE_REPARSE_POINT", 0)
    if not stat.S_ISDIR(info.st_mode) or stat.S_ISLNK(info.st_mode) or reparse:
        raise ValueError("Isolated user profile must be a real directory")

    def is_player_file(name):
        lowered = name.lower()
        if "best-contracts" in lowered:
            return True
        expedition = "stormline-expedition-v1.json"
        return (lowered == expedition or lowered == expedition + ".bak"
                or lowered.startswith(expedition + ".tmp-")
                or lowered.startswith(expedition + ".corrupt-"))

    found = []
    pending = [root]
    while pending:
        folder = pending.pop()
        with os.scandir(folder) as entries:
            for entry in entries:
                entry_info = entry.stat(follow_symlinks=False)
                is_link = entry.is_symlink() or bool(
                    getattr(entry_info, "st_file_attributes", 0)
                    & getattr(stat, "FILE_ATTRIBUTE_REPARSE_POINT", 0))
                if is_player_file(entry.name) and (stat.S_ISREG(entry_info.st_mode) or is_link):
                    found.append(Path(entry.path).relative_to(root).as_posix())
                elif stat.S_ISDIR(entry_info.st_mode) and not is_link:
                    pending.append(Path(entry.path))
    return sorted(found)


def isolate_generated_resources(root):
    """Keep retained .gd evidence under build out of Godot's resource scanner."""
    folder = root / "build"
    folder.mkdir(parents=True, exist_ok=True)
    info = folder.lstat()
    if stat.S_ISLNK(info.st_mode) or getattr(info, "st_file_attributes", 0) & getattr(stat, "FILE_ATTRIBUTE_REPARSE_POINT", 0):
        raise ValueError("Generated build directory must not be a link or reparse point")
    marker = folder / ".gdignore"
    if marker.exists():
        info = marker.lstat()
        if not stat.S_ISREG(info.st_mode) or stat.S_ISLNK(info.st_mode) or getattr(info, "st_file_attributes", 0) & getattr(stat, "FILE_ATTRIBUTE_REPARSE_POINT", 0):
            raise ValueError("Generated resource marker must be a regular file")
        return marker
    try:
        with marker.open("xb"):
            pass
    except FileExistsError:
        info = marker.lstat()
        if not stat.S_ISREG(info.st_mode) or stat.S_ISLNK(info.st_mode) or getattr(info, "st_file_attributes", 0) & getattr(stat, "FILE_ATTRIBUTE_REPARSE_POINT", 0):
            raise ValueError("Generated resource marker must be a regular file")
    return marker


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, type=Path)
    parser.add_argument("--suite", action="append", choices=SCRIPT_SUITES,
                        help="Run only selected registered scripts in registration order; no editor import or smoke_tool")
    parser.add_argument("--evidence-dir", type=Path,
                        help="Absolute evidence directory; permits logs/profiles outside the project")
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    if args.evidence_dir is None:
        isolate_generated_resources(root)
    sources = source_hashes(root)
    evidence = args.evidence_dir or root / "build" / "qa" / dt.datetime.now().strftime("%Y%m%d-%H%M%S-%f")
    if not evidence.is_absolute():
        parser.error("--evidence-dir must be absolute")
    evidence.mkdir(parents=True, exist_ok=False)
    profile = evidence / "user-profile"
    env = isolated_environment(profile)
    engine_logs = evidence / "engine"
    engine_logs.mkdir()
    suites = tuple(name for name in SCRIPT_SUITES if not args.suite or name in args.suite)

    def evidence_path(path):
        return str(path.relative_to(root)) if path.is_relative_to(root) else str(path)

    base = [str(args.godot), "--headless", "--audio-driver", "Dummy", "--path", str(root)]

    def engine_command(name, *args):
        return base + ["--log-file", str(engine_logs / f"{name}.txt"), *args]

    version = subprocess.run(engine_command("version", "--version"), cwd=root, env=env,
                             capture_output=True, text=True, encoding="utf-8", timeout=15)
    if version.returncode or version.stdout.strip() != "4.3.stable.official.77dcf97d8":
        raise SystemExit("Expected official Godot 4.3 stable; received " + version.stdout.strip())
    jobs = [] if args.suite else [("import", engine_command("import", "--editor", "--quit"), True)]
    jobs += [(name, engine_command(name, "--script", f"res://tests/{name}_test.gd"), True)
             for name in suites]
    if not args.suite:
        jobs.append(("smoke_tool", [sys.executable, "-B", "-X", "utf8", "-m", "unittest",
                                   "discover", "-s", "tools", "-p", "test_*.py", "-v"], False))
    results = []
    for name, command, godot_job in jobs:
        started = dt.datetime.now(dt.timezone.utc)
        try:
            proc = subprocess.run(command, cwd=root, env=env, capture_output=True,
                                  text=True, encoding="utf-8", errors="replace", timeout=120)
            output = proc.stdout + proc.stderr
            exit_code = proc.returncode
        except subprocess.TimeoutExpired as exc:
            output = "TIMEOUT after 120 seconds\n" + str(exc)
            exit_code = -1
        log = evidence / f"{name}.txt"
        log.write_text(output, encoding="utf-8")
        engine_log = engine_logs / f"{name}.txt" if godot_job else None
        engine_output = engine_log.read_text(encoding="utf-8", errors="replace") if engine_log and engine_log.is_file() else ""
        errors = set(re.findall(r"^.*(?:SCRIPT ERROR|ERROR:|WARNING:|FAIL[: ]|TIMEOUT).*?$", output + "\n" + engine_output, re.M))
        passed = exit_code == 0 and not errors and (engine_log is None or engine_log.is_file())
        result = {"check": name, "exit_code": exit_code, "passed": passed,
                   "started_utc": started.isoformat(), "diagnostic_count": len(errors),
                   "command": command, "log": evidence_path(log),
                   "engine_log": evidence_path(engine_log) if engine_log else None}
        results.append(result)
        print(f"{name}: {'PASS' if passed else 'FAIL'} exit={exit_code} diagnostics={len(errors)}", flush=True)
        for line in output.splitlines():
            if line.startswith(("APP ", "MODEL ", "Stormline ", "PASS ", "FAIL", "SCRIPT ERROR", "ERROR:", "WARNING:")):
                print(line, flush=True)
        if name == "import" and not passed:
            break
    unexpected_player_files = scan_unexpected_player_files(profile)
    score_files = [path for path in unexpected_player_files if "best-contracts" in Path(path).name.lower()]
    summary = {"engine": version.stdout.strip(), "headless_only": True,
               "isolated_user_profile": evidence_path(profile), "isolated_profile_score_files": score_files,
               "selected_suites": list(suites), "full_regression": not bool(args.suite),
               "unexpected_player_files": unexpected_player_files,
               "desktop_playtested": False, "checks": results,
               "source_hashes": sources, "sources_unchanged": sources == source_hashes(root),
               "passed": not unexpected_player_files and len(results) == len(jobs) and all(item["passed"] for item in results)
                           and sources == source_hashes(root)}
    (evidence / "summary.json").write_text(json.dumps(summary, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Evidence: {evidence}", flush=True)
    return 0 if summary["passed"] else 1


if __name__ == "__main__":
    sys.exit(main())
