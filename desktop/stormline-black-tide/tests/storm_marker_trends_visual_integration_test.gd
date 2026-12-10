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
	await _storm_marker_visual_integration(_folder.path_join("campaign.json"))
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
