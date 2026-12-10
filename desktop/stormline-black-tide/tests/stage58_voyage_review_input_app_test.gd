extends "res://tests/voyage_reference_app_test.gd"
## Reuse legal-input journeys and native actions, with all fixtures outside res://.
const ReplayReview = preload("res://src/voyage_review.gd")

class BoundaryReview:
	extends "res://src/voyage_review.gd"
	var tested_live := false
	var tested_terminal := false
	var rejected := 0
	var atomic := true

	func observe(snapshot: Dictionary) -> void:
		var terminal: bool = snapshot.get("phase", "") in ["success", "failed"]
		if (terminal and not tested_terminal) or (not terminal and not tested_live):
			var before := var_to_bytes([view(), _previous, _last_event_id, _has_last_event_id, _finished])
			for key: String in ["event", "event_kind", "time"]:
				var values: Array = [null, {}, [], false, RefCounted.new()]
				if key == "time":
					values = [false, -1, INF, NAN, 9007199254740992.0, 9223372036854775807]
				for value: Variant in values:
					var malformed := snapshot.duplicate(true)
					malformed[key] = value
					super.observe(malformed)
					atomic = atomic and before == var_to_bytes([view(), _previous, _last_event_id, _has_last_event_id, _finished])
					rejected += 1
			if terminal:
				tested_terminal = true
			else:
				tested_live = true
		super.observe(snapshot)


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	_folder = OS.get_environment("TMP").path_join("stage58-replay-fixtures")
	_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "external isolated Stage58 fixtures")
	_records = _folder.path_join("best.json")
	var records := Records.new(_records)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST,
				"isolated superior score protects quickplay records")
	_original_records = _record_bytes()
	await _hardened_journey(_folder.path_join("success.json"), true)
	await _hardened_journey(_folder.path_join("failed.json"), false)
	_check(_record_bytes() == _original_records and Keys.all_released(), "all score/sidecar bytes and released keys preserved")
	_clean_fixtures()
	print("Stormline Stage58 voyage review input app: %d checks, %d failures; real paid journeys, terminal injection and Store retries; no GUI play." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _hardened_journey(path: String, success: bool) -> void:
	var app := _open(path)
	var review := BoundaryReview.new()
	app.set("review", review)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "new")
	_check(_launch(app, path, "black-tide-survey-safe"), "real paid launch with hardened review")
	var active := _state(app).duplicate(true)
	var departure := _bytes(path)
	var baseline: Dictionary = app.get("sim").snapshot()
	var frozen := _app_bytes(app)
	for key: String in ["event", "event_kind", "time"]:
		var malformed := baseline.duplicate(true)
		malformed.time = 1
		malformed.phase = "failed"
		malformed.scanned = true
		malformed[key] = {} if key != "time" else 9007199254740992.0
		review.observe(malformed)
		_check(_app_bytes(app) == frozen and _bytes(path) == departure,
			"malformed event cannot mutate main observation, revision, pending state, segments, reference or disk")
	app.call("_on_focus_exited")
	var paused := _app_bytes(app)
	for attempt in range(3):
		app.call("_advance_simulation", DT, {"throttle": 1.0})
		app.call("_publish", 0.0)
		_check(app.get("screen") == "paused" and _app_bytes(app) == paused and _bytes(path) == departure,
			"focus pause freezes review and all voyage state")
	app.call("_on_pause_requested")
	if not success:
		_block_backup(path)
		departure = _bytes(path)
	var measured := await _drive(app, success, success)
	var view: Dictionary = review.view()
	_check(measured.view.phase == ("success" if success else "failed") and view.finished
		and review.atomic and review.tested_live and review.tested_terminal and review.rejected >= 32,
		"real main path rejects bad live/terminal input then consumes the valid sample")
	_check(view.events.back().kind == ("docked" if success else "failed")
		and view.replay.status == "verified" and ReplayReview.replay(view.events) == view.replay,
		"one natural terminal and deterministic replay remain authoritative")
	var terminal_count := 0
	for entry: Dictionary in view.events:
		if entry.kind in ["docked", "failed"]:
			terminal_count += 1
	_check(terminal_count == 1, "invalid terminal injection never creates or duplicates an endpoint")
	if not success:
		var pending := _app_bytes(app)
		var candidate: Dictionary = app.get("voyage_reference").get("_candidate").duplicate(true)
		_check(not candidate.is_empty() and not app.get("_pending").is_empty() and _state(app) == active
			and _bytes(path) == departure, "failed Store leaves one original pending completion and paid departure")
		for attempt in range(2):
			_finalized_input(app, measured.view)
			_press(app, "retry_save")
			_check(_app_bytes(app) == pending and _bytes(path) == departure
				and app.get("voyage_reference").get("_candidate") == candidate,
				"failed retries preserve full pending endpoint, observation, reference and review")
		_unblock_backup(path)
		_press(app, "retry_save")
	_check(_state(app).revision == active.revision + 1 and app.get("_pending").is_empty()
		and _saved(path) == _state(app) and review.view() == view,
		"terminal persistence succeeds once without recapturing review")
	_verify_measurement(_ref(app), measured)
	var settled := _bytes(path)
	var reference := _ref(app)
	var segments := _segments(app)
	for attempt in range(3):
		_finalized_input(app, measured.view)
		app.call("_on_expedition_action", "retry_save", "")
		app.call("_present_expedition")
		app.call("_publish", 0.0)
		_check(review.view() == view and _ref(app) == reference and _segments(app) == segments
			and _bytes(path) == settled and _state(app).revision == active.revision + 1,
			"duplicate input/presentation/retry cannot alter finalized review or settlement")
	_press(app, "dock")
	_check(not review.view().active and review.view().events.is_empty() and _segments(app).records.is_empty()
		and _ref(app) == reference, "dock clears current review/segments and retains saved reference")
	_press(app, "desk")
	_check(app.get("mode") == "quick" and _ref(app).reference.is_empty(), "quickplay transition clears expedition reference")
	app.call("_on_start_requested")
	_check(review.view().active and not review.view().finished and review.view().events.is_empty(), "clean quickplay re-entry resets terminal review")
	app.call("_advance_simulation", DT, {})
	_check(review.view().elapsed == DT and not review.view().finished, "fractional producer time still works after cleanup/re-entry")
	app.call("_on_focus_exited")
	app.call("_on_briefing_requested")
	_check(not review.view().active and review.view().events.is_empty(), "briefing cleanup is repeatable")
	await _close(app)
	_check(_bytes(path) == settled, "scene cleanup does not rewrite settlement")


func _app_bytes(app: Node) -> PackedByteArray:
	return var_to_bytes([app.get("sim").snapshot(), app.get("review").view(), _state(app),
		app.get("_pending"), app.get("_terminal"), _segments(app), _ref(app),
		app.get("voyage_reference").get("_candidate"), app.get("voyage_reference").get("_whole").view()])


func _finalized_input(app: Node, terminal: Dictionary) -> void:
	var frozen := _app_bytes(app)
	for value: Variant in [null, [], {}, RefCounted.new()]:
		var malformed := terminal.duplicate(true)
		malformed.event = value
		malformed.time = 9007199254740992.0
		app.get("review").observe(malformed)
	app.get("review").observe(terminal)
	_check(_app_bytes(app) == frozen, "finalized review ignores invalid input and repeated valid terminal atomically")
