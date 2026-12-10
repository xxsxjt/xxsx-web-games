extends "res://tests/storm_marker_trends_visual_integration_test.gd"
## Real FIFO observations plus explicitly synthetic public position fixtures.
## Inherits the unchanged Stage46/47 HUD and real-app assertion helpers.


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	_folder = OS.get_environment("TMP").path_join("stormline-stage50-%d" % OS.get_process_id())
	if not _folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(_folder) != OK:
		printerr("FAIL: absolute isolated TMP required")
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
	await _stage50_real_app(_folder.path_join("live.json"))
	_clean_fixtures()
	print("Stormline Stage 50 live storm marker trend progression: %d checks, %d failures; headless/Dummy, public ship positions, existing HUD; no human play." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _stage50_sample(time: float, position: Vector2) -> Dictionary:
	return {"expedition_token": "stage50:voyage", "contract_id": "black-tide",
		"offer_id": "black-tide-chart-safe", "phase": "approach", "time": time,
		"position": position, "storm": 0.5, "wind": Vector2(-1, 2), "event": "公开船位"}


func _stage50_point(sequence: int, time: float, position: Vector2) -> Dictionary:
	# Independent real observation records; no runtime key or required new field.
	var collection := PublicMarkers.new()
	var sample: Dictionary = _stage50_sample(time, position)
	collection.begin(sample)
	collection.record(sample, sample)
	var point: Dictionary = collection.view().records[0]
	point.sequence = sequence
	return point


func _stage50_neutral(trend: Dictionary, context: String) -> void:
	_check(not trend.valid and trend.state == "neutral", context + ": neutral availability")
	_check(trend.displacement == Vector2.ZERO and not trend.bearing_valid and not trend.reference_valid, context + ": no direction/reference")
	for field: String in ["elapsed_s", "distance_m", "speed_mps", "bearing_degrees", "radial_speed_mps"]:
		_check(is_finite(float(trend[field])) and trend[field] == 0.0, context + ": finite zero " + field)
	_check(TrendObserver.describe(trend) == "趋势待观察", context + ": existing wording")


func _stage50_progression() -> void:
	var markers := PublicMarkers.new()
	var replay := PublicMarkers.new()
	var sample: Dictionary = _stage50_sample(0, Vector2(-3, -4))
	_check(markers.begin(sample) and replay.begin(sample), "both deterministic collections begin")
	for tick in 72:
		sample = _stage50_sample(float(tick * 2), Vector2(-3 + tick * 3, -4 + tick * 4))
		var before: Dictionary = sample.duplicate(true)
		var status: String = markers.record(sample, sample)
		_check(status == ("recorded" if tick < 12 else "evicted"), "record/FIFO status")
		_check(replay.record(sample, sample) == status and markers.view() == replay.view(), "deterministic repeated independent replay")
		var view: Dictionary = markers.view()
		_check(sample == before and view.count == mini(tick + 1, 12), "source immutability and bounded retention")
		_check(view.evicted == maxi(0, tick - 11) and view.records.size() == view.trends.size(), "evictions and aligned rows")
		_check(view.records.back().sequence == tick + 1 and view.trends.back().sequence == tick + 1, "order metadata remains aligned")
		_stage50_neutral(view.trends[0], "oldest retained baseline")
		for index in range(1, view.count):
			var trend: Dictionary = view.trends[index]
			_check(trend.valid and trend.elapsed_s == 2.0 and trend.displacement == Vector2(3, 4), "every retained advance uses its actual preceding observation")
			_check(trend.distance_m == 5.0 and trend.speed_mps == 2.5 and is_equal_approx(trend.bearing_degrees, 143.130102), "independent distance/speed/north-clockwise bearing oracle")
		var latest: Dictionary = view.trends.back()
		if tick > 0:
			_check(latest.reference_sequence == tick and latest.radial_speed_mps == 2.5 and latest.state == "receding", "latest moves away from newest other retained public ship point")
			_check(TrendDisplay.storm_marker_text(view, true).contains("远离 #%d" % tick) and view.text.contains("2.50m/s"), "existing compact/full labels present actual advance")
		var retained: Dictionary = markers.view()
		view.records.back().position = Vector2(INF, NAN)
		view.trends.back().displacement = Vector2(INF, NAN)
		view.records.clear()
		view.trends.clear()
		_check(markers.view() == retained, "nested dictionaries and arrays are deeply isolated")
		_check(markers.record(sample, sample) == "duplicate" and markers.view() == retained, "duplicate action cannot overwrite a measured trend")
		_check(markers.view() == retained, "HUD refresh cannot advance observation time")
	var observer := TrendObserver.new()
	for direction: Array in [[Vector2.UP, 0.0], [Vector2.RIGHT, 90.0], [Vector2.DOWN, 180.0], [Vector2.LEFT, 270.0]]:
		observer.clear()
		var first: Dictionary = _stage50_point(1, 0, Vector2.ZERO)
		var second: Dictionary = _stage50_point(2, 2, direction[0] * 2.0)
		_stage50_neutral(observer.observe([first], true)[0], "independent first record")
		var trend: Dictionary = observer.observe([second], true)[0]
		_check(trend.valid and trend.sequence == 2 and trend.elapsed_s == 2.0, "independently created records with distinct observation sequences continue the same identity")
		_check(trend.bearing_degrees == direction[1] and trend.speed_mps == 1.0 and trend.state == "drifting", "cardinal direction and absent-reference classification")
		_check(first.sequence == 1 and second.sequence == 2 and not second.has("series_key"), "stable key is derived without new required record/save fields")
	for speed: float in [0.0, 0.049, 0.05, 0.051]:
		observer.clear()
		observer.observe([_stage50_point(1, 0, Vector2.ZERO)], true)
		var trend: Dictionary = observer.observe([_stage50_point(2, 20, Vector2(speed * 20, 0))], true)[0]
		_check(trend.state == ("stationary" if speed <= 0.05 else "drifting"), "existing inclusive speed threshold")
		_check(trend.bearing_valid == (speed > 0.0), "stationary zero movement has no invented bearing")


func _stage50_order_and_identity() -> void:
	for changed: Array in [[8, 10.0, Vector2.ZERO, "duplicate"], [9, 10.0, Vector2.ZERO, "duplicate"],
			[7, 10.0, Vector2.ZERO, "invalid_sequence"],
			[9, 10.0, Vector2.ONE, "conflicting_time"], [9, 9.0, Vector2.ONE, "time_regression"],
			[8, 11.0, Vector2.ONE, "invalid_sequence"], [7, 11.0, Vector2.ONE, "invalid_sequence"]]:
		var observer := TrendObserver.new()
		observer.observe([_stage50_point(8, 10, Vector2.ZERO)], true)
		var trend: Dictionary = observer.observe([_stage50_point(changed[0], changed[1], changed[2])], true)[0]
		_stage50_neutral(trend, "order/time rejection")
		_check(trend.reason == changed[3], "specific order/time reason")
		var recovery: Dictionary = observer.observe([_stage50_point(10, 12, Vector2(2, 0))], true)[0]
		if changed[3] in ["conflicting_time", "invalid_sequence"]:
			_check(recovery.reason == "baseline", "conflict/order recovery cannot bridge rejected sample")
		else:
			_check(recovery.valid and recovery.elapsed_s == (3.0 if changed[3] == "time_regression" else 2.0), "existing duplicate/rewind baseline semantics preserved")
	var observer := TrendObserver.new()
	var out_of_order: Array = [_stage50_point(2, 0, Vector2.ZERO), _stage50_point(1, 1, Vector2.ONE)]
	var result: Array[Dictionary] = observer.observe(out_of_order, true)
	_check(result[0].reason == "baseline" and result[1].reason == "invalid_sequence", "FIFO input order is validated without sorting or ignoring sequence")
	var duplicate_ids: Array = [_stage50_point(1, 0, Vector2.ZERO), _stage50_point(1, 1, Vector2.ONE)]
	result = observer.observe(duplicate_ids, true)
	_check(result[0].reason == "duplicate_id" and result[1].reason == "duplicate_id" and observer.retained_count() == 0, "duplicate order aliases cannot create a series")
	for field: String in ["expedition_token", "contract_id", "offer_id"]:
		observer.clear()
		var first: Dictionary = _stage50_point(1, 0, Vector2.ZERO)
		observer.observe([first], true)
		var changed: Dictionary = _stage50_point(2, 1, Vector2.ONE)
		changed[field] = "different"
		_stage50_neutral(observer.observe([changed], true)[0], "identity transition " + field)
		var next: Dictionary = changed.duplicate(true)
		next.sequence = 3
		next.time = 3.0
		next.position = Vector2(4, 5)
		var trend: Dictionary = observer.observe([next], true)[0]
		_check(trend.valid and trend.displacement == Vector2(3, 4) and trend.speed_mps == 2.5, "new identity advances only its own baseline")
		first.sequence = 4
		first.time = 4.0
		_stage50_neutral(observer.observe([first], true)[0], "old identity reappearance")
		result = observer.observe([_stage50_point(1, 0, Vector2.ZERO), changed, first], true)
		_check(result[0].reason == "baseline" and result[1].reason == "baseline" and result[2].reason == "baseline", "interleaved incompatible identities never bridge")
	# Existing callers still distinguish different independently moving markers.
	observer.clear()
	observer.observe([_stage50_point(1, 0, Vector2.ZERO)])
	_check(observer.observe([_stage50_point(2, 1, Vector2.ONE)])[0].reason == "baseline", "legacy one-argument API keeps sequence identity")
	_check(observer.observe([_stage50_point(2, 2, Vector2(2, 1))])[0].valid, "legacy same-marker update still measures movement")


func _stage50_invalid_samples() -> void:
	for field: String in ["sequence", "time", "position", "expedition_token", "contract_id", "offer_id"]:
		var values: Array = [null, true, [], {}, NAN, INF, -INF]
		if field == "sequence":
			values.append_array([0, -1, 2.0, "2"])
		elif field == "time":
			values.append_array([-1, 1.0e10, "2"])
		elif field == "position":
			values.append_array([Vector2(INF, 0), Vector2(0, NAN), Vector2(1.0e8, 0)])
		else:
			values.append_array(["", " padded", "x".repeat(129), "bad\nidentity"])
		for value: Variant in values:
			var observer := TrendObserver.new()
			observer.observe([_stage50_point(1, 0, Vector2.ZERO)], true)
			var bad: Dictionary = _stage50_point(2, 1, Vector2.ONE)
			bad[field] = value
			_stage50_neutral(observer.observe([bad], true)[0], "invalid series " + field)
			_check(observer.retained_count() == 0, "invalid series data cannot retain unsafe baseline")
			_check(observer.observe([_stage50_point(3, 2, Vector2(2, 0))], true)[0].reason == "baseline", "reappearance after invalid sample cannot bridge")
		var observer := TrendObserver.new()
		observer.observe([_stage50_point(1, 0, Vector2.ZERO)], true)
		var missing: Dictionary = _stage50_point(2, 1, Vector2.ONE)
		missing.erase(field)
		_stage50_neutral(observer.observe([missing], true)[0], "missing series " + field)
	var markers := PublicMarkers.new()
	var first: Dictionary = _stage50_sample(0, Vector2.ZERO)
	markers.begin(first)
	markers.record(first, first)
	var second: Dictionary = _stage50_sample(2, Vector2(3, 4))
	markers.record(second, second)
	var retained: Dictionary = markers.view()
	for field: String in PublicMarkers.FIELDS:
		for value: Variant in [null, true, [], {}, NAN, INF, -INF]:
			var invalid: Dictionary = _stage50_sample(3, Vector2.ONE)
			invalid[field] = value
			_check(markers.record(invalid, invalid) == "rejected", "real boundary rejects malformed " + field)
			_check(not markers.begin(invalid) and markers.view() == retained, "invalid begin/record preserve a previously valid measured series")
	var stale: Dictionary = _stage50_sample(1, Vector2.ONE)
	_check(markers.record(stale, stale) == "rejected" and markers.view() == retained, "real time reversal preserves valid state")
	var conflict: Dictionary = second.duplicate(true)
	conflict.position = Vector2.ZERO
	_check(markers.record(conflict, conflict) == "rejected" and markers.view() == retained, "real same-time conflict preserves valid state")
	var third: Dictionary = _stage50_sample(4, Vector2(6, 8))
	_check(markers.record(third, third) == "recorded" and markers.view().trends.back().elapsed_s == 2.0, "accepted sample after rejections uses last valid real observation")


func _stage50_lifetime() -> void:
	var observer := TrendObserver.new()
	for absent: Variant in [[], null, {}, "missing", false]:
		observer.observe([_stage50_point(1, 0, Vector2.ZERO)], true)
		_check(observer.observe(absent, true).is_empty() and observer.retained_count() == 0, "disappearance clears stable series")
		_stage50_neutral(observer.observe([_stage50_point(2, 2, Vector2.ONE)], true)[0], "reappearance baseline")
	var markers := PublicMarkers.new()
	var sample: Dictionary = _stage50_sample(0, Vector2.ZERO)
	for transition: String in ["begin", "dock", "reload", "quickplay", "new voyage"]:
		_check(markers.begin(sample) and markers.record(sample, sample) == "recorded", "lifetime first baseline " + transition)
		var second: Dictionary = _stage50_sample(2, Vector2(3, 4))
		_check(markers.record(second, second) == "recorded" and markers.view().trends.back().valid, "lifetime has a real measured trend")
		var retained: Dictionary = markers.view()
		for screen: String in ["paused", "debrief", "dock", "archive"]:
			_check(markers.record(second, second, "expedition", screen) == "rejected" and markers.view() == retained, "screen gate freezes trend " + screen)
		_check(markers.record(second, second, "quickplay") == "rejected" and markers.view() == retained, "quickplay cannot mutate measured series")
		_check(markers.record(second, second, "expedition", "running", false) == "rejected" and markers.view() == retained, "focus loss freezes measured series")
		markers.clear()
		_check(markers.view().records.is_empty() and markers.view().trends.is_empty(), "clear removes all stable state " + transition)
		_check(markers.record(sample, sample) == "rejected", "cleared collection requires explicit begin")
	var oversized: Array = []
	for index in 25:
		oversized.append(_stage50_point(index + 1, float(index), Vector2(index, 0)))
	var result: Array[Dictionary] = observer.observe(oversized, true)
	_check(result.size() == 12 and observer.retained_count() == 12 and result[0].sequence == 14 and result[0].reason == "baseline", "stable series keeps exactly the last twelve rows")
	for index in range(1, 12):
		_check(result[index].valid and result[index].speed_mps == 1.0, "bounded window continues measurements after oldest baseline")
	observer.clear()
	_check(observer.retained_count() == 0, "explicit tracker clear drops every series sample")
	var missing: Dictionary = _stage50_point(2, 1, Vector2.ONE)
	missing.erase("position")
	result = observer.observe([_stage50_point(1, 0, Vector2.ZERO), missing, _stage50_point(3, 2, Vector2(2, 0))], true)
	_check(result[0].reason == "baseline" and result[1].reason == "invalid_sample" and result[2].reason == "baseline", "missing intermediate observation cannot bridge a series inside a FIFO")
	var recovered: Dictionary = observer.observe([_stage50_point(4, 3, Vector2(3, 0))], true)[0]
	_check(recovered.valid and recovered.elapsed_s == 1.0 and recovered.displacement == Vector2.RIGHT, "singleton continuation uses only valid post-gap baseline")


func _stage50_real_app(path: String) -> void:
	var app := _open(path)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "new")
	if not _launch(app, path, "black-tide-survey-safe"):
		await _close(app)
		return
	var sim: RefCounted = app.get("sim")
	var collection: RefCounted = app.get("storm_markers")
	var durable: Dictionary = _saved(path)
	Keys.edge(app.get_viewport(), KEY_O)
	_check(collection.view().count == 1 and collection.view().trends[0].reason == "baseline", "real native O starts baseline")
	for tick in 120:
		app.call("_advance_simulation", DT, {"throttle": 0.8})
	var public: Dictionary = sim.snapshot()
	Keys.edge(app.get_viewport(), KEY_O)
	var projection: Dictionary = collection.view()
	var trend: Dictionary = projection.trends.back()
	_check(projection.count == 2 and trend.valid and trend.distance_m > 0.0, "real repeated O observes actual simulated ship movement")
	_check(trend.sequence == 2 and projection.records[0].sequence == 1 and trend.displacement == public.position - projection.records[0].position, "real order metadata and displacement match public snapshots")
	_check(app.get("hud").get("_segment_status").text.contains(TrendObserver.describe(trend)), "existing cockpit label shows real measured progression")
	_check(sim.snapshot() == public and _saved(path) == durable, "observation and HUD leave simulation and durable v1 state untouched")
	Keys.edge(app.get_viewport(), KEY_P)
	_check(app.get("screen") == "paused" and _texts(_desk(app)).contains(TrendObserver.describe(trend)), "existing pause label preserves measured progression")
	Keys.edge(app.get_viewport(), KEY_O)
	app.call("_advance_simulation", DT, {"throttle": 1.0})
	_check(collection.view() == projection and sim.snapshot() == public, "paused input and simulation cannot advance series")
	app.call("_enter_dock")
	_check(collection.view().records.is_empty() and collection.view().trends.is_empty(), "real dock lifecycle clears measured series")
	app.call("_read_expedition")
	_check(collection.view().records.is_empty() and _saved(path) == durable, "real reload clears runtime series without changing v1 archive")
	_check(Sim.CONTRACTS.size() == 3 and not durable.has("series_key") and not durable.has("storm_marker_trends"), "three quickplay contracts and save shape preserved")
	await _close(app)
