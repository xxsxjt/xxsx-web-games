extends "res://tests/stage65_voyage_review_terminal_bootstrap_app_test.gd"
## Real MainScene/State/Store voyages inherit all terminal/capture/reference checks.
## Only observer input copies are provisional; the model and settlement stay real.
var additions75: int = 0


class IdentityBoundary75:
	extends "res://src/voyage_review.gd"
	var exercised: bool = false

	func observe(snapshot: Dictionary) -> void:
		if snapshot.get("phase") in ["success", "failed"] and not _finished:
			var provisional: Dictionary = snapshot.duplicate(true)
			var prior_high: bool = bool(_previous.get("tow_attached", false)) and float(_previous.get("tension", 0.0)) >= 1.0
			provisional.merge({"phase": "return", "event_id": snapshot.event_id - 1,
				"event_kind": "", "event": "", "tow_attached": true,
				"tension": 0.0 if prior_high else 1.25}, true)
			super.observe(provisional)
			exercised = not _events.is_empty() and _events.back().time == snapshot.time and _events.back().event_id < snapshot.event_id
		super.observe(snapshot)


func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "Stage75 headless application only")
	_folder = OS.get_environment("TMP").path_join("stage75-application")
	_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "Stage75 fixtures outside workspace")
	_records = _folder.path_join("best.json")
	var seeded: RefCounted = Records.new(_records)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(seeded.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "real isolated score/sidecar fixture")
	_original_records = _record_bytes()
	_check(Sim.CONTRACTS.keys() == ["black-tide", "needle-bank", "cross-current"], "exact original three quickplay contracts")
	await _rejected_terminal_retry(_folder.path_join("capture-retry.json"))
	await _failed_terminal_save(_folder.path_join("save-retry.json"))
	await _loop(_folder.path_join("loop.json"))
	await _conflict(_folder.path_join("conflict.json"))
	await _legacy(_folder.path_join("legacy.json"))
	_check(_record_bytes() == _original_records and Keys.all_released(), "records, sidecars and released keys after lifecycle coverage")
	_clean_fixtures()
	print("Stormline Stage75 terminal replay app: %d checks, %d failures; %d new Stage75 assertions; retained real terminal/reference scenarios." % [_checks, _failures, additions75])
	quit(0 if _failures == 0 else 1)


func _drive(app: Node, navigate: bool, manual: bool) -> Dictionary:
	var start: Dictionary = app.get("sim").snapshot()
	var observer := IdentityBoundary75.new()
	observer.begin(start)
	app.set("review", observer)
	var measured: Dictionary = await super._drive(app, navigate, manual)
	var terminal: Dictionary = app.get("sim").snapshot().duplicate(true)
	var result: Dictionary = observer.view()
	_assert75(observer.exercised and result.finished, "real Main terminal reconciles newer event identity at same clock")
	_assert75(result.events[-2].time == result.events[-1].time and result.events[-2].event_id < result.events[-1].event_id, "retained neighboring observations preserve identity ordering")
	_assert75(result.events.back().event_id == terminal.event_id and result.events.back().kind == ("docked" if terminal.phase == "success" else "failed"), "real terminal precedence and event identity")
	_assert75(result.replay.status == "verified" and TerminalReview.replay(result.replay.payload) == result.replay, "application replay roundtrip")
	_assert75(result.elapsed == terminal.time - start.time and result.hull_loss == maxf(0.0, float(start.hull) - float(terminal.hull)) and result.cargo_loss == maxf(0.0, float(start.cargo_integrity) - float(terminal.cargo_integrity)), "terminal loss and time authority")
	var frozen: PackedByteArray = var_to_bytes([_state(app), app.get("_terminal"), app.get("_pending"), _ref(app), _segments(app), result])
	var path: String = String(app.get("expedition_file"))
	var saved: Dictionary = _bytes(path)
	for iteration: int in range(4):
		app.call("_publish", 0.0)
		app.call("_present_expedition")
		observer.observe(terminal)
		observer._reconcile_terminal(terminal)
		_assert75(var_to_bytes([_state(app), app.get("_terminal"), app.get("_pending"), _ref(app), _segments(app), observer.view()]) == frozen, "repeat Main presentation/terminal delivery is inert")
		_assert75(_bytes(path) == saved and _record_bytes() == _original_records and app.get("sim").snapshot() == terminal, "presentation preserves Store, records/sidecars and simulation")
		var desk: Node = app.get("expedition_hud")
		_assert75(desk.get("_view").review.replay.status == "verified" and desk.get("_view").review.total_events == result.total_events, "existing expedition review presentation uses corrected validity/count")
		var copy: Dictionary = observer.view()
		copy.events.back().event_id = 999
		copy.replay.events[0].label = "external"
		_assert75(observer.view() == result, "application view deep-copy isolation")
	var bootstrap: RefCounted = TerminalReview.new()
	bootstrap.begin(terminal)
	_assert75(bootstrap.view().events == [result.events.back()] and bootstrap.view().replay.status == "verified", "real terminal bootstrap remains canonical")
	_assert75(State.validate(_state(app)) and _state(app).version == 1 and not _state(app).has("event_id"), "v1 campaign remains independent of review identity")
	print("APP Stage75 phase=%s damage=%s pending=%s additions=%d" % [terminal.phase, terminal.has("damage_control"), not app.get("_pending").is_empty(), additions75])
	return measured


func _assert75(ok: bool, note: String) -> void:
	additions75 += 1
	_check(ok, "Stage75 app: " + note)
