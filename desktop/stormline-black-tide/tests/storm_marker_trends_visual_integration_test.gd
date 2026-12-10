extends "res://tests/expedition_app_test.gd"
## Preserve the Stage46 trends-visual suite path as an executable suite.
## Real app assertions are shared with expedition_app, never replaced or skipped.
## Moving coordinates below are synthetic public projections, not storm centers.
const TrendDisplay = preload("res://src/expedition_hud.gd")
const TrendObserver = preload("res://src/storm_marker_trends.gd")
const PublicMarkers = preload("res://src/observed_storm_markers.gd")


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	_folder = OS.get_environment("TMP").path_join("stormline-stage46-trends-visual-%d" % OS.get_process_id())
	if not _folder.is_absolute_path() or DirAccess.make_dir_recursive_absolute(_folder) != OK:
		printerr("FAIL: absolute isolated TMP required")
		quit(1)
		return
	_records = _folder.path_join("best.json")
	_projection_cases()
	_invalid_rows()
	_real_projection_case()
	_stage47_format_boundaries()
	await _storm_marker_visual_integration(_folder.path_join("campaign.json"))
	await _stage47_app_boundaries(_folder.path_join("hardening.json"))
	_clean_fixtures()
	print("Stormline storm marker trends visual integration: %d checks, %d failures; headless/Dummy; real expedition labels and identified synthetic movement; no human play." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _projection_cases() -> void:
	for case: Array in [[Vector2(8, 0), "approaching", "趋近", 270.0], [Vector2(12, 0), "receding", "远离", 90.0], [Vector2(0, 10), "drifting", "漂移", 225.0], [Vector2(10, 0), "stationary", "静止", 0.0]]:
		var observer := TrendObserver.new()
		var anchor: Dictionary = _trend_point(1, 0.0, Vector2.ZERO)
		var moving: Dictionary = _trend_point(2, 0.0, Vector2(10, 0))
		var first: Array[Dictionary] = observer.observe([anchor, moving])
		var projection: Dictionary = {"records": [anchor, moving], "trends": first}
		_check(TrendDisplay.storm_marker_text(projection, true).contains("趋势待观察"), "first observation is neutral in existing compact label")
		moving.time = 2.0
		moving.position = case[0]
		projection.trends = observer.observe(projection.records)
		var trend: Dictionary = projection.trends[1]
		_check(trend.valid and trend.elapsed_s == 2.0 and trend.state == case[1], "synthetic two-snapshot classification: " + case[1])
		_check(trend.displacement == case[0] - Vector2(10, 0) and is_equal_approx(trend.bearing_degrees, case[3]), "signed displacement and north-zero bearing reach projection")
		var compact: String = TrendDisplay.storm_marker_text(projection, true)
		var full: String = TrendDisplay.storm_marker_text(projection)
		_check(compact.contains(case[2]) and full.contains(case[2]) and compact.contains("船位标记 #2"), "parallel trend reaches both existing label formats")
		_check(full.contains("非预测／安全保证"), "public trend display makes no safety prediction")
		if case[1] in ["approaching", "receding"]:
			_check(compact.contains("#1") and trend.reference_sequence == 1, "radial label identifies the selected public reference")
		var before: Dictionary = projection.duplicate(true)
		_check(compact == TrendDisplay.storm_marker_text(projection, true) and projection == before, "formatting is deterministic and leaves both arrays unchanged")
		projection.trends.reverse()
		_check(TrendDisplay.storm_marker_text(projection, true).contains("趋势待观察"), "misaligned rows cannot borrow another marker's motion")
		projection.trends = observer.observe(projection.records)
		_check(TrendDisplay.storm_marker_text(projection, true).contains("趋势待观察"), "unchanged timestamp cannot repeat a measured trend")


func _invalid_rows() -> void:
	var point: Dictionary = _trend_point(1, 1.0, Vector2.ZERO)
	for raw: Variant in [null, [], [null], [false], ["invalid"], [{"sequence": 99, "valid": true}]]:
		var projection: Dictionary = {"records": [point], "trends": raw}
		_check(TrendDisplay.storm_marker_text(projection, true).contains("趋势待观察"), "missing, malformed or mismatched trends have neutral compact display")
		_check(TrendDisplay.storm_marker_text(projection).contains("趋势待观察"), "missing, malformed or mismatched trends have neutral long display")
	for raw: Variant in [null, [], "invalid", 42]:
		_check(TrendDisplay.storm_marker_text({"records": raw, "trends": []}).contains("趋势待观察"), "absent record arrays preserve neutral legacy display")
	_check(TrendDisplay.storm_marker_text({}).is_empty(), "absent expedition projection adds no marker display")
	_check(not TrendDisplay.storm_marker_text({"records": [null], "trends": [null]}).contains("船位标记 #"), "malformed record cannot invent a numbered marker")


func _real_projection_case() -> void:
	var markers := PublicMarkers.new()
	var sample: Dictionary = {"expedition_token": "visual-fixture", "contract_id": "black-tide", "offer_id": "black-tide-survey-safe", "phase": "approach", "time": 1.0, "position": Vector2(3, -4), "storm": 0.5, "wind": Vector2(0, 6), "event": "公开通知"}
	_check(markers.begin(sample), "real public marker collection begins without disk or model access")
	_check(markers.record(sample, sample) == "recorded", "real collection records its first public sample")
	var projection: Dictionary = markers.view()
	var text: String = TrendDisplay.storm_marker_text(projection)
	_check(text.contains("公开通知") and text.contains("趋势待观察"), "real view preserves event context and neutral baseline")
	projection.records[0].position = Vector2(99, 99)
	projection.trends[0].state = "corrupted"
	_check(markers.view().records[0].position == sample.position and markers.view().trends[0].state == "neutral", "both public arrays are detached from collection memory")
	markers.clear()
	_check(markers.view().records.is_empty() and markers.view().trends.is_empty(), "lifetime clear removes both parallel arrays")
	_check(TrendDisplay.storm_marker_text(markers.view()).contains("趋势待观察"), "cleared collection presents no previous measured trend")


func _trend_point(sequence: int, time: float, position: Vector2) -> Dictionary:
	return {"sequence": sequence, "time": time, "position": position, "expedition_token": "visual-fixture", "contract_id": "black-tide", "offer_id": "black-tide-survey-safe"}


func _stage47_format_boundaries() -> void:
	var observer := TrendObserver.new()
	var anchor: Dictionary = _trend_point(1, 0.0, Vector2.ZERO)
	observer.observe([anchor])
	var moving: Dictionary = _trend_point(1, 2.0, Vector2(3, 4))
	var valid: Dictionary = observer.observe([moving])[0]
	_check(TrendObserver.describe(valid).contains("2.50m/s"), "validated formatter preserves measured values")
	for raw: Variant in [null, true, 42, "projection", [], PackedStringArray(["projection"])]:
		_check(TrendDisplay.storm_marker_text(raw).is_empty() and TrendDisplay.storm_marker_text(raw, true).is_empty(), "absent or wrong projection container adds no HUD content")
		_check(TrendObserver.describe(raw) == "趋势待观察", "wrong trend container formats neutrally")
	for field: String in ["sequence", "valid", "state", "elapsed_s", "displacement", "distance_m", "speed_mps", "bearing_valid", "bearing_degrees", "reference_valid", "reference_sequence", "radial_speed_mps"]:
		var missing: Dictionary = valid.duplicate(true)
		missing.erase(field)
		_check(TrendObserver.describe(missing) == "趋势待观察", "missing valid-result field is neutral: " + field)
		for raw: Variant in [null, [], {}, NAN, INF, -INF]:
			var malformed: Dictionary = valid.duplicate(true)
			malformed[field] = raw
			_check(TrendObserver.describe(malformed) == "趋势待观察", "malformed valid-result field is neutral: " + field)
			var projection: Dictionary = {"records": [moving], "trends": [malformed], "text": "公开标记"}
			var text: String = TrendDisplay.storm_marker_text(projection, true)
			_check(text.contains("趋势待观察") and not text.contains("m/s"), "malformed trend cannot reach measured compact text: " + field)
			_check(TrendDisplay.storm_marker_text(projection).contains("趋势待观察"), "malformed trend cannot reach measured long text: " + field)
	for raw: Variant in [null, true, [], {}, "1", 1.0, 0, -1, NAN, INF]:
		var record: Dictionary = moving.duplicate(true)
		record.sequence = raw
		for compact: bool in [false, true]:
			var text: String = TrendDisplay.storm_marker_text({"records": [record], "trends": [valid]}, compact)
			_check(text.contains("趋势待观察") and not text.contains("船位标记 #"), "invalid marker ID never invokes integer coercion")
	for raw: Variant in [null, true, [], {}, NAN]:
		var projection: Dictionary = {"records": [moving], "trends": [valid], "text": raw}
		_check(TrendDisplay.storm_marker_text(projection).contains("2.50m/s"), "invalid title uses fallback without losing an aligned valid trend")
	for rows: Array in [[], [valid, valid], [null], [{"sequence": 1, "valid": true}]]:
		var projection: Dictionary = {"records": [moving], "trends": rows}
		_check(TrendDisplay.storm_marker_text(projection, true).contains("趋势待观察"), "missing, extra or incomplete parallel rows are neutral")
		_check(TrendDisplay.storm_marker_text(projection).contains("趋势待观察"), "full display applies same array alignment rule")
	for field: String in ["speed_mps", "distance_m", "elapsed_s", "bearing_degrees", "reference_sequence"]:
		var malformed: Dictionary = valid.duplicate(true)
		malformed[field] = -1
		_check(TrendObserver.describe(malformed) == "趋势待观察", "negative display boundary is neutral: " + field)
	var radial: Dictionary = valid.duplicate(true)
	radial.state = "approaching"
	_check(TrendObserver.describe(radial) == "趋势待观察", "radial classification cannot invent a missing public reference")
	radial.reference_valid = true
	radial.reference_sequence = 1
	_check(TrendObserver.describe(radial) == "趋势待观察", "radial classification cannot reference itself")
	var before: Dictionary = valid.duplicate(true)
	TrendDisplay.storm_marker_text({"records": [moving], "trends": [valid]}, true)
	_check(valid == before, "validation and formatting never mutate caller-owned trend data")


func _stage47_app_boundaries(path: String) -> void:
	var app: Node = _open(path)
	var viewport: Viewport = app.get_viewport()
	Keys.edge(viewport, KEY_X)
	if not _press(app, "new") or not _launch(app, path, "black-tide-survey-safe"):
		await _close(app)
		return
	var sim: RefCounted = app.get("sim")
	var collection: RefCounted = app.get("storm_markers")
	var durable: Dictionary = _saved(path)
	var press := InputEventKey.new()
	press.keycode = KEY_O
	press.pressed = true
	app.call("_input", press)
	_check(collection.view().count == 1, "real app input boundary records first key press")
	app.call("_advance_simulation", DT, {})
	press.echo = true
	app.call("_input", press)
	press.echo = false
	app.call("_input", press)
	_check(collection.view().count == 1, "echo and held press cannot replay after simulation advances")
	app.call("_on_focus_exited")
	var frozen: Dictionary = collection.view()
	var paused: Dictionary = sim.snapshot()
	app.call("_advance_simulation", DT, {})
	app.call("_input", press)
	_check(app.get("screen") == "paused" and collection.view() == frozen and sim.snapshot() == paused, "focus loss freezes both simulation and observed markers")
	app.call("_on_pause_requested")
	app.call("_advance_simulation", DT, {})
	app.call("_input", press)
	_check(collection.view() == frozen, "resume cannot replay key held across focus loss")
	press.pressed = false
	app.call("_input", press)
	Keys.edge(viewport, KEY_O)
	_check(collection.view().count == 2 and _saved(path) == durable, "release and new native press record without saving")
	app.call("_on_pause_requested")
	var desk: CanvasLayer = _desk(app)
	var desk_view: Dictionary = desk.get("_view").duplicate(true)
	var hud: CanvasLayer = app.get("hud")
	for raw: Variant in [null, true, [], 42, "projection", {}]:
		var malformed: Dictionary = desk_view.duplicate(true)
		malformed.storm_markers = raw
		desk.present(malformed)
		_check(desk.get("_view").storm_markers is Dictionary and desk.get("_view").storm_markers.is_empty(), "real pause sanitizes null and wrong projection containers")
		var cockpit: Dictionary = sim.snapshot()
		cockpit.screen = "running"
		cockpit.expedition_ui = true
		cockpit.segments = app.get("segments").view()
		cockpit.storm_markers = raw
		cockpit.storm_marker_summary = raw
		hud.present(cockpit)
		_check(hud.get("_segment_status").tooltip_text.is_empty() and not hud.get("_segment_status").text.contains("船位标记 #"), "real cockpit drops malformed marker summary and stale tooltip")
	var long_view: Dictionary = desk_view.duplicate(true)
	long_view.storm_markers.text = "长公开通知".repeat(300)
	desk.present(long_view)
	await _geometry(app, "stage47 long marker label")
	var label: Label = desk.find_child("SegmentPolicy", true, false)
	_check(label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and label.focus_mode == Control.FOCUS_NONE, "long marker labels wrap without taking keyboard focus")
	var scroll: ScrollContainer = desk.get("_scroll")
	_check(scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and scroll.follow_focus, "existing scroll container retains desktop focus behavior")
	desk.scroll_with_key(KEY_END)
	await process_frame
	var scroll_y: int = scroll.scroll_vertical
	desk.present(long_view)
	for frame in range(4):
		await process_frame
	_check(desk.get("_scroll").scroll_vertical == scroll_y, "same-page rebuild preserves long-label scroll position")
	var owner: Control = viewport.gui_get_focus_owner()
	_check(is_instance_valid(owner) and owner.is_visible_in_tree() and not owner.is_queued_for_deletion(), "deferred focus restoration selects a live visible control")
	app.call("_on_pause_requested")
	sim.set("hull", 0.0)
	var before_terminal: Dictionary = collection.view()
	app.call("_advance_simulation", DT, {})
	_check(app.get("screen") == "debrief" and collection.view() == before_terminal, "actual terminal transition retains last observations without recording")
	Keys.edge(viewport, KEY_O)
	_check(collection.view() == before_terminal, "debrief ignores observation action")
	app.call("_enter_dock")
	_check(collection.view().records.is_empty() and collection.view().trends.is_empty(), "dock clears records and parallel trend baselines")
	app.call("_read_expedition")
	_check(collection.view().count == 0, "archive reload cannot resurrect storm-marker memory")
	app.call("_enter_dock")
	app.call("_present_expedition")
	var offers: Array = State.offers(_state(app))
	_check(not offers.is_empty(), "settled fixture still has an actual launch offer")
	# The forced hull-failure fixture must pay the existing dock repair cost
	# before the next real departure. Never bypass launch eligibility.
	if not offers.is_empty():
		for repair_step in range(4):
			if State.act(_state(app), "launch", {"offer_id": offers[0].id}).ok:
				break
			if not _service(app, path, "repair"):
				await _close(app)
				return
		_check(State.act(_state(app), "launch", {"offer_id": offers[0].id}).ok and collection.view().count == 0, "paid repair restores launch eligibility without resurrecting observations")
	if not offers.is_empty() and _launch(app, path, String(offers[0].id)):
		Keys.edge(viewport, KEY_O)
		_check(collection.view().count == 1 and collection.view().records[0].sequence == 1 and collection.view().trends[0].reason == "baseline", "new paid departure starts a fresh identity and sequence")
		app.call("_reset_mission")
		_check(collection.view().count == 0 and collection.view().trends.is_empty(), "quickplay mission reset clears both public arrays")
		# Repopulate only the pure collection to check the scene teardown boundary.
		var sample: Dictionary = {"expedition_token": "teardown", "contract_id": "black-tide", "offer_id": "black-tide-survey-safe", "phase": "approach", "time": 0.0, "position": Vector2.ZERO, "storm": 0.0, "wind": Vector2.ZERO, "event": ""}
		_check(collection.begin(sample) and collection.record(sample, sample) == "recorded", "explicit teardown fixture holds an external observer reference")
	await _close(app)
	_check(collection.view().records.is_empty() and collection.view().trends.is_empty(), "scene teardown clears even an externally retained observer")
