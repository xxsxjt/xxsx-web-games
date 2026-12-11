extends "res://tests/stage50_live_storm_marker_trend_progression_test.gd"
## Retain every Stage50 scenario and Stage46/47 helper in its existing order.
## Singleton-only projection is an explicit boundary fixture, not a gameplay mode.


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	_folder = OS.get_environment("TMP").path_join("stormline-stage87-%d" % OS.get_process_id())
	if not _folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(_folder) != OK:
		printerr("FAIL stage87 app: absolute isolated TMP required")
		quit(1)
		return
	_records = _folder.path_join("best.json")
	_stage50_progression()
	_stage50_order_and_identity()
	_stage50_invalid_samples()
	_stage50_lifetime()
	_projection_cases()
	_invalid_rows()
	_real_projection_case()
	_stage47_format_boundaries()
	await _storm_marker_visual_integration(_folder.path_join("existing-visual.json"))
	await _stage47_app_boundaries(_folder.path_join("existing-boundaries.json"))
	await _stage50_real_app(_folder.path_join("existing-live.json"))
	await _stage87_consumer(_folder.path_join("legacy.json"), false)
	await _stage87_consumer(_folder.path_join("enabled.json"), true)
	_check(Sim.CONTRACTS.size() == 3 and Sim.CONTRACTS.has("black-tide") and Sim.CONTRACTS.has("needle-bank") and Sim.CONTRACTS.has("cross-current"), "exactly the original three quickplay contracts")
	_clean_fixtures()
	print("Stormline Stage 87 singleton storm trend app: %d checks, %d failures; real Main/HUD and retained Stage50; singleton projection explicitly synthetic, no desktop rendering." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _stage87_consumer(path: String, enabled: bool) -> void:
	_check(Store.new(path).save_state(State.new_campaign(enabled), -1).ok, "create isolated existing-format campaign")
	var app: Node = _open(path)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "continue")
	_check(_state(app) == _saved(path) and _state(app).has("damage_control") == enabled, "v1 load preserves explicit damage-control opt-in")
	if not _launch(app, path, "black-tide-survey-safe"):
		await _close(app)
		return
	var collection: RefCounted = app.get("storm_markers")
	var observer: RefCounted = TrendObserver.new()
	var hud: Node = app.get("hud")
	var sim: RefCounted = app.get("sim")
	var archive: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var backup: PackedByteArray = FileAccess.get_file_as_bytes(path + ".bak")
	var state: PackedByteArray = var_to_bytes(_state(app))
	var latest: Dictionary = {}
	var previous: Dictionary = {}
	for observation: int in range(3):
		if observation > 0:
			for tick: int in range(60):
				app.call("_advance_simulation", DT, {"throttle": 0.8})
		Keys.edge(app.get_viewport(), KEY_O)
		var actual: Dictionary = collection.view()
		latest = actual.records.back().duplicate(true)
		_check(actual.count == observation + 1, "real native observation records once")
		var result: Array[Dictionary] = observer.observe([latest], true)
		if observation == 0:
			_check(result[0].reason == "baseline" and not result[0].valid, "singleton starts neutral")
		else:
			_check(result[0].valid and result[0].displacement == latest.position - previous.position and result[0].elapsed_s == latest.time - previous.time, "singleton uses immediately preceding actual snapshot")
			_check(result[0].distance_m > 0.0 and result[0].state == "drifting", "actual simulated movement has no invented singleton reference")
		# Feed a narrow singleton copy to the EXISTING Main publish boundary.
		# Production keeps its full FIFO; restore it before any input or tick.
		var original_rows: Array = collection.get("_records")
		var original_trends: Array = collection.get("_trend_records")
		var singleton: Array[Dictionary] = [latest.duplicate(true)]
		collection.set("_records", singleton)
		collection.set("_trend_records", result)
		var model: PackedByteArray = var_to_bytes(sim.snapshot())
		var review: PackedByteArray = var_to_bytes(app.get("review").view())
		var expected: String = TrendObserver.describe(result[0])
		app.call("_publish", 0.0)
		_check(hud.get("_segment_status").text.contains(expected), "corrected singleton reaches existing cockpit label through Main")
		_check(hud.get("_segment_status").tooltip_text.contains(expected), "same singleton result reaches existing tooltip")
		var duplicate: Array[Dictionary] = observer.observe([latest], true)
		_check(duplicate[0].reason == "duplicate" and not duplicate[0].valid and duplicate[0].distance_m == 0.0, "repeat returns exact neutral duplicate")
		collection.set("_trend_records", duplicate)
		app.call("_publish", 0.0)
		var neutral_text: String = hud.get("_segment_status").text
		var neutral_tip: String = hud.get("_segment_status").tooltip_text
		_check(neutral_text.contains("趋势待观察") and not neutral_text.contains("m/s"), "duplicate cannot repeat visible movement")
		for refresh: int in range(3):
			app.call("_publish", 0.0)
			_check(hud.get("_segment_status").text == neutral_text and hud.get("_segment_status").tooltip_text == neutral_tip, "refresh does not duplicate visible state")
		_check(var_to_bytes(sim.snapshot()) == model and var_to_bytes(app.get("review").view()) == review, "presentation leaves model and event state unchanged")
		collection.set("_records", original_rows)
		collection.set("_trend_records", original_trends)
		app.call("_publish", 0.0)
		Keys.edge(app.get_viewport(), KEY_O)
		_check(collection.view() == actual, "production repeat preserves records, counters, timestamps and measured trend")
		previous = latest.duplicate(true)
	_check(FileAccess.get_file_as_bytes(path) == archive and FileAccess.get_file_as_bytes(path + ".bak") == backup and var_to_bytes(_state(app)) == state, "observation refresh preserves v1 archive, backup and economics")
	_check(_record_bytes().is_empty(), "no quickplay score or sidecar is written")
	app.call("_on_pause_requested")
	var frozen: Dictionary = collection.view()
	var model: Dictionary = sim.snapshot()
	Keys.edge(app.get_viewport(), KEY_O)
	app.call("_advance_simulation", DT, {"throttle": 1.0})
	_check(collection.view() == frozen and sim.snapshot() == model, "real pause freezes observation and simulation")
	app.call("_enter_dock")
	_check(collection.view().count == 0 and collection.view().trends.is_empty(), "real dock clears memory trends")
	await _close(app)
