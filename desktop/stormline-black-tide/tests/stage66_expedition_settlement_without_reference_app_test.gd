extends "res://tests/stage57_terminal_voyage_capture_app_test.gd"
## Faults affect only the optional observer. Every Sim terminal is natural.
var _new_checks := 0

class LostTelemetry:
	extends "res://src/voyage_reference.gd"
	var armed := false
	var injected := false
	var reject_terminal := false
	var preparations := 0
	var captures := 0
	var injection_time := -1.0

	func observe(public: Dictionary) -> void:
		if armed and not injected and float(public.time) >= 1.0:
			var broken := public.duplicate(true)
			broken.erase("wind")
			injection_time = float(public.time)
			injected = true
			super.observe(broken)
		super.observe(public)

	func prepare(public: Dictionary, records: Array, expected: int) -> String:
		preparations += 1
		if reject_terminal:
			# Separate terminal-validation fixture, never fed to Sim or State.
			var malformed := public.duplicate(true)
			malformed.erase("wind")
			return super.prepare(malformed, records, expected)
		return super.prepare(public, records, expected)

	func capture(public: Dictionary, records: Array, expected: int) -> bool:
		captures += 1
		return super.capture(public, records, expected)


func _assert66(ok: bool, message: String) -> void:
	_new_checks += 1
	_check(ok, "Stage66 " + message)


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	_folder = "/tmp/stormline-stage66-app-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()]
	_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "external isolated Stage66 fixtures")
	_records = _folder.path_join("best.json")
	var scores := Records.new(_records)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(scores.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "isolated score and sidecar seed")
	_original_records = _record_bytes()
	_assert66(_original_records.size() == 4 and Sim.CONTRACTS.keys() == ["black-tide", "needle-bank", "cross-current"], "three quickplay contracts and four score/sidecar files unchanged")
	await _retained_reference_retry(_folder.path_join("retained.json"))
	await _empty_reference(_folder.path_join("empty-success.json"), false, true)
	await _empty_reference(_folder.path_join("legacy-failure.json"), true, false)
	await _lost_conflict(_folder.path_join("conflict.json"))
	_assert66(_record_bytes() == _original_records and Keys.all_released(), "all new observer-fault scenarios leave quickplay bytes and controls unchanged")
	print("Stormline Stage66 settlement app NEW: %d checks, %d failures; observer-only faults, natural Sim outcomes." % [_new_checks, _failures])
	# Preserve the old terminal capture rejection, actual backup obstruction,
	# exact promotion, and continuous legacy-energy scenarios without editing them.
	await _rejected_terminal_retry(_folder.path_join("retained-stage57-rejection.json"))
	await _failed_terminal_save(_folder.path_join("retained-stage57-write.json"))
	await _legacy(_folder.path_join("retained-legacy.json"))
	_check(_record_bytes() == _original_records and Keys.all_released(), "retained scenarios leave score/sidecar bytes unchanged")
	_clean_fixtures()
	print("Stormline Stage66 settlement app TOTAL: %d checks (%d new independent assertions), %d failures; NOT desktop/human play." % [_checks, _new_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _retained_reference_retry(path: String) -> void:
	var app := _open(path)
	var ref := LostTelemetry.new()
	app.set("voyage_reference", ref)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "new")
	_check(_launch(app, path, "black-tide-survey-safe"), "real paid launch for original complete reference")
	var seed := await _drive(app, true, true)
	_verify_measurement(_ref(app), seed)
	_press(app, "dock")
	_press(app, "tab_work_order")
	_press(app, "reference_select_segment:8")
	_press(app, "reference_hide")
	var prior := _ref(app)
	_assert66(not prior.visible and prior.choice == "segment:8" and prior.reference.outcome == "success", "actual native hidden selected prior reference")
	_check(_launch(app, path, "black-tide-recovery-safe"), "next paid saved launch retains reference")
	var active := _state(app).duplicate(true)
	var departure := _bytes(path)
	ref.armed = true
	ref.reject_terminal = true
	var result := await _drive(app, false, true)
	var expected := State.act(active, "settle", {"token": result.view.expedition_token, "snapshot": result.view})
	_assert66(ref.injected and ref.injection_time > result.start.time and ref.injection_time < result.view.time and result.view.phase == "failed", "optional observer fault midway; legal idle controls naturally fail in unchanged Sim")
	_assert66(expected.ok and app.get("_pending").change == expected and app.get("_pending").capture == result.view, "authoritative State candidate and original natural terminal frozen before malformed-reference rejection")
	_assert66(_bytes(path) == departure and _state(app) == active and _ref(app) == prior and ref.get("_candidate").is_empty(), "malformed terminal measurement after prior loss still cannot save or replace reference")
	_assert66(String(app.get("_expedition_notice")).contains("尚未入账") and not app.get("_pending").has("reference_disposition"), "rejection remains unsaved without an accepted disposition")
	_block_backup(path)
	var obstructed := _bytes(path)
	var held: PackedByteArray = FileAccess.get_file_as_bytes(path + ".held")
	_assert66(obstructed[""] == departure[""] and held == departure[".bak"], "obstruction moves only original backup to held bytes; primary is unchanged")
	ref.reject_terminal = false
	_press(app, "retry_save")
	var pending: Dictionary = app.get("_pending").duplicate(true)
	var frozen := var_to_bytes(pending)
	var prepared: int = ref.preparations
	var captured: int = ref.captures
	_assert66(pending.reference_disposition == "unavailable" and pending.change == expected and pending.expected == active.revision and not pending.has("capture"), "accepted unavailable decision freezes original State result and CAS revision")
	_assert66(_state(app) == active and _bytes(path) == obstructed and FileAccess.get_file_as_bytes(path + ".held") == held and _ref(app) == prior, "actual backup-write obstruction keeps saved launch and prior reference")
	for attempt in range(3):
		app.call("_present_expedition")
		app.call("_publish", 0.0)
		_press(app, "retry_save")
		app.call("_on_expedition_action", "reference_clear", "")
		_assert66(var_to_bytes(app.get("_pending")) == frozen and ref.preparations == prepared and ref.captures == captured, "failed retry reuses immutable disposition/candidate/revision without recapture")
		_assert66(_bytes(path) == obstructed and FileAccess.get_file_as_bytes(path + ".held") == held and _state(app) == active and _ref(app) == prior and ref.get("_candidate").is_empty(), "failed retry preserves primary/held-backup bytes, current state and previous hidden selected reference")
		_assert66(String(app.get("_expedition_notice")).contains("结果待保存，尚未入账") and not String(app.get("_expedition_notice")).contains("此前参考") and _button(app, "dock") == null, "pending wording never claims saved result or unlocks dock")
	_unblock_backup(path)
	_press(app, "retry_save")
	_assert66(_state(app).revision == active.revision + 1 and _same_resources(_state(app), expected.state) and _saved(path) == _state(app), "successful retry persists exact State economics/history once")
	_assert66(app.get("_pending").is_empty() and ref.preparations == prepared and ref.captures == captured and ref.get("_candidate").is_empty(), "successful retry clears pending only after Store, without promotion/recapture")
	_assert66(_ref(app) == prior and ref.get("_bound").is_empty() and ref.get("_whole").view().active.is_empty(), "unavailable success discards only in-flight measurement and preserves full prior selection/visibility")
	_assert66(String(app.get("_expedition_notice")).contains("本航结果已入账") and String(app.get("_expedition_notice")).contains("此前参考（如有）已保留"), "only successful write explains saved result and retained reference")
	var settled := _bytes(path)
	for attempt in range(3):
		app.call("_present_expedition")
		app.call("_publish", 0.0)
		app.call("_on_expedition_action", "retry_save", "")
		_assert66(not app.call("_retry_pending") and _bytes(path) == settled and _ref(app) == prior and _state(app).revision == active.revision + 1, "duplicate retry/presentation is idempotent")
	_press(app, "dock")
	_assert66(app.get("screen") == "dock" and _ref(app) == prior and _segments(app).records.is_empty(), "saved unavailable result returns to dock with retained reference and original manual cleanup")
	if _state(app).battery < 55.0:
		_service(app, path, "recharge")
	_check(_launch(app, path, "black-tide-recovery-safe"), "next actual paid launch remains accessible")
	_assert66(_ref(app) == prior and not ref.get("_measurement_lost") and not ref.get("_bound").is_empty(), "next launch binds fresh metadata without touching prior reference")
	await _close(app)


func _empty_reference(path: String, legacy: bool, success: bool) -> void:
	if legacy:
		_assert66(Store.new(path).save_state(State.new_campaign(), -1).ok, "real v1 archive without automatic damage extension")
	var app := _open(path)
	var ref := LostTelemetry.new()
	ref.armed = true
	app.set("voyage_reference", ref)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "continue" if legacy else "new")
	var empty := _ref(app)
	_check(_launch(app, path, "black-tide-survey-safe"), "actual saved paid launch with initially empty reference")
	var active := _state(app).duplicate(true)
	var result := await _drive(app, success, true)
	var expected := State.act(active, "settle", {"token": result.view.expedition_token, "snapshot": result.view})
	_assert66(ref.injected and ref.injection_time < result.view.time and result.view.phase == ("success" if success else "failed"), "observer-only midway fault followed by independent-Sim-verified natural outcome")
	_assert66(expected.ok and _same_resources(_state(app), expected.state) and _saved(path) == _state(app) and _state(app).revision == active.revision + 1, "unavailable settlement persists one exact authoritative revision and history")
	_assert66(app.get("_pending").is_empty() and _ref(app) == empty and ref.get("_candidate").is_empty() and ref.get("_bound").is_empty(), "initially empty reference remains empty without synthesizing whole from real manual records")
	_assert66(_segments(app).records.size() == 6 and String(app.get("_expedition_notice")).contains("未生成上航参考"), "six actual manual records do not substitute for lost whole measurement")
	if legacy:
		_assert66(not result.start.has("energy_budget") and not _state(app).has("damage_control") and not _saved(path).has("damage_control"), "loss settlement preserves legacy save with optional energy absent")
	_press(app, "dock")
	_assert66(app.get("screen") == "dock" and _ref(app) == empty, "initially empty unavailable result returns to dock")
	await _close(app)


func _lost_conflict(path: String) -> void:
	var app := _open(path)
	var ref := LostTelemetry.new()
	ref.armed = true
	app.set("voyage_reference", ref)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "new")
	_check(_launch(app, path, "black-tide-survey-safe"), "actual paid launch before competing Store")
	var active := _state(app).duplicate(true)
	var competitor := Store.new(path)
	var loaded := competitor.load_state()
	var recovered := State.act(loaded.state, "recover_interrupted")
	_assert66(loaded.ok and recovered.ok and competitor.save_state(recovered.state, int(loaded.state.revision)).ok, "independent Store revision wins using unmodified CAS")
	var winner := _bytes(path)
	var result := await _drive(app, false, false)
	var expected := State.act(active, "settle", {"token": result.view.expedition_token, "snapshot": result.view})
	var frozen := var_to_bytes(app.get("_pending"))
	var prepared: int = ref.preparations
	_assert66(ref.injected and result.view.phase == "failed" and app.get("_expedition_conflict") and app.get("_pending").reference_disposition == "unavailable", "natural failure with prior measurement loss reaches Store and detects competing revision")
	_assert66(app.get("_pending").change == expected and app.get("_pending").expected == active.revision and _state(app) == active, "conflict retains original authoritative result and original revision")
	for attempt in range(2):
		app.call("_on_expedition_action", "retry_save", "")
		_assert66(not app.call("_retry_pending") and _bytes(path) == winner and var_to_bytes(app.get("_pending")) == frozen and ref.preparations == prepared, "conflict retry never overwrites winner or switches frozen reference decision")
	_assert66(_button(app, "retry_save") == null and String(app.get("_expedition_notice")).contains("尚未入账"), "conflicting result remains visibly unsaved")
	_press(app, "reload")
	_press(app, "cancel")
	_assert66(_bytes(path) == winner and var_to_bytes(app.get("_pending")) == frozen, "cancel conflict reload retains winner and pending")
	_press(app, "reload")
	_press(app, "confirm")
	_assert66(app.get("screen") == "archive" and app.get("_pending").is_empty() and _saved(path) == _state(app) and _bytes(path) == winner and ref.get("_bound").is_empty(), "explicit reload accepts existing winner without writing losing result")
	_press(app, "continue")
	_assert66(app.get("screen") == "dock", "winning archive remains accessible")
	await _close(app)
