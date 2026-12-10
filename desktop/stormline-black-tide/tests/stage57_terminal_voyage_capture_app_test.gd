extends "res://tests/voyage_reference_app_test.gd"
## Adds fault injection at the reference boundary, never at the Sim/State boundary.
const TerminalReview = preload("res://src/voyage_review.gd")

class RejectFirstCapture:
	extends "res://src/voyage_reference.gd"
	var reject := true
	var attempts := 0
	var unchanged := false

	func capture(public: Dictionary, records: Array, expected: int) -> bool:
		attempts += 1
		if reject:
			reject = false
			var before := var_to_bytes([_whole.view(), _identity, _candidate, view()])
			var malformed := public.duplicate(true)
			malformed.erase("wind")
			var accepted: bool = super.capture(malformed, records, expected)
			unchanged = before == var_to_bytes([_whole.view(), _identity, _candidate, view()])
			return accepted
		return super.capture(public, records, expected)


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	_folder = ProjectSettings.globalize_path("res://.testdata/stage57-%d-%d" % [OS.get_process_id(), Time.get_ticks_usec()])
	_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "isolated Stage57 fixtures")
	_records = _folder.path_join("best.json")
	var records := Records.new(_records)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "isolated superior score")
	_original_records = _record_bytes()
	_check(Sim.CONTRACTS.keys() == ["black-tide", "needle-bank", "cross-current"], "exactly the established three quickplay contracts")
	await _rejected_terminal_retry(_folder.path_join("rejected.json"))
	await _failed_terminal_save(_folder.path_join("failed-save.json"))
	_check(_record_bytes() == _original_records and Keys.all_released(), "terminal capture leaves records/sidecar and keys unchanged")
	_clean_fixtures()
	print("Stormline Stage57 terminal capture app additions: %d checks, %d failures." % [_checks, _failures])
	# Run every existing reference-app check unchanged, including legacy v1,
	# interruption, conflict, native controls, review and layout lifecycle coverage.
	await super._run()


func _rejected_terminal_retry(path: String) -> void:
	var app := _open(path)
	var reference := RejectFirstCapture.new()
	app.set("voyage_reference", reference)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "new")
	_check(_launch(app, path, "black-tide-survey-safe"), "paid real voyage for rejected capture")
	var active := _state(app).duplicate(true)
	var departure := _bytes(path)
	var sample: Dictionary = app.get("sim").snapshot()
	var observer: Dictionary = reference.get("_whole").view()
	app.call("_on_focus_exited")
	app.call("_advance_simulation", DT, {"throttle": 1.0})
	_check(app.get("screen") == "paused" and app.get("sim").snapshot() == sample and reference.get("_whole").view() == observer and _bytes(path) == departure, "focus loss freezes simulation, observer and saved departure")
	app.call("_on_pause_requested")
	var measured := await _drive(app, true, true)
	var review: Dictionary = app.get("review").view()
	_check(measured.view.phase == "success" and review.finished and reference.attempts == 1 and reference.unchanged, "real terminal rejects incomplete supplied snapshot without consuming observer")
	_check(_state(app) == active and _bytes(path) == departure and app.get("_pending").get("capture") == measured.view and _ref(app).reference.is_empty() and reference.get("_candidate").is_empty(), "rejected capture performs no settlement save, revision advance or promotion; original snapshot is retryable")
	_check(reference.get("_whole").view().active.end.time < measured.view.time, "main delegates final observation to capture")
	_press(app, "retry_save")
	_check(reference.attempts == 2 and _state(app).revision == active.revision + 1 and _saved(path) == _state(app), "successful retry saves exactly once")
	_verify_measurement(_ref(app), measured)
	_check(_ref(app).reference.segments.size() == 6 and _ref(app).reference.segments.front().number == 3 and _ref(app).reference.segments.back().number == 8, "terminal capture retains actual manual segment numbers 3 through 8")
	_check(app.get("review").view() == review and TerminalReview.replay(review.events) == review.replay, "capture retry preserves original terminal review and deterministic replay")
	var settled := _bytes(path)
	var first := _ref(app)
	for attempt in range(3):
		app.call("_present_expedition")
		app.call("_publish", 0.0)
		app.call("_on_expedition_action", "retry_save", "")
		_check(not reference.capture(measured.view, _segments(app).records, int(active.revision)), "completed capture rejects duplicate")
		_check(_bytes(path) == settled and _ref(app) == first and app.get("review").view() == review, "duplicate presentation/retry cannot repeat save or completion")
	_press(app, "dock")
	_check(_segments(app).records.is_empty() and _ref(app) == first and not app.get("review").view().finished, "dock keeps saved reference and clears current segments/review")
	_press(app, "retreat")
	_press(app, "confirm")
	_press(app, "restart")
	_press(app, "confirm")
	_check(_ref(app).reference.is_empty() and reference.get("_candidate").is_empty() and reference.get("_identity").is_empty(), "real restart clears terminal identity and reference")
	await _close(app)


func _failed_terminal_save(path: String) -> void:
	var app := _open(path)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "new")
	_check(_launch(app, path, "black-tide-survey-safe"), "paid real voyage for persistence rollback")
	var active := _state(app).duplicate(true)
	var departure: PackedByteArray = FileAccess.get_file_as_bytes(path)
	_block_backup(path)
	var measured := await _drive(app, false, false)
	var reference = app.get("voyage_reference")
	var pending: Dictionary = reference.get("_candidate").duplicate(true)
	var review: Dictionary = app.get("review").view()
	_check(measured.view.phase == "failed" and not pending.is_empty() and not app.get("_pending").is_empty(), "natural failed voyage retains original candidate when real Store write fails")
	_check(_state(app) == active and FileAccess.get_file_as_bytes(path) == departure and _ref(app).reference.is_empty(), "failed persistence leaves active state, primary bytes and unpromoted reference unchanged")
	for attempt in range(2):
		_press(app, "retry_save")
		_check(reference.get("_candidate") == pending and _state(app) == active and FileAccess.get_file_as_bytes(path) == departure and _ref(app).reference.is_empty() and app.get("review").view() == review, "repeated failed saves preserve one pending endpoint and review")
	_unblock_backup(path)
	_press(app, "retry_save")
	_check(_state(app).revision == active.revision + 1 and app.get("_pending").is_empty() and reference.get("_candidate").is_empty(), "successful Store retry promotes one candidate and one revision")
	_check(_ref(app).reference == pending.reference and app.get("review").view() == review and TerminalReview.replay(review.events) == review.replay, "saved failure promotes original terminal observation without repeating review/replay")
	_verify_measurement(_ref(app), measured)
	var settled := _bytes(path)
	await _close(app)
	_check(reference.view().reference.is_empty() and reference.get("_identity").is_empty() and reference.get("_candidate").is_empty() and reference.get("_whole").view().records.is_empty(), "actual scene exit clears reference observer and completion state even with retained test handle")
	_check(_bytes(path) == settled, "exit cleanup does not write another settlement")
