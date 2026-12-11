extends "res://tests/world_visibility_lifecycle_test.gd"
## Retains every original world/radar case; independent chart expectations below.
var additions77: int = 0


func _run() -> void:
	await _survey_cases77()
	print("Stage77 radar additions: %d checks, %d failures before inherited world suite." % [additions77, _failures])
	await super._run()


static func valid77() -> Dictionary:
	return {"stations": [Vector2(180, -90), Vector2(-210, 35)], "radius": 13.0,
		"completed": 1, "progress": 0.375, "speed_limit": 4.0}


static func invalid77() -> Array:
	var result: Array = []
	for key: String in ["radius", "completed", "stations", "progress"]:
		var missing: Dictionary = valid77()
		missing.erase(key)
		result.append({"tide_survey": missing})
	for raw: Variant in [null, false, 7, "survey", [], {}]:
		result.append({"tide_survey": raw})
	var wrong: Dictionary = {
		"stations": [[], {}, [Vector2.ZERO, null], [Vector2.ZERO, {}], [[0, 1]], ["A"],
			[Vector2(NAN, 0)], [Vector2(0, INF)], [Vector2(-INF, 0)], [Vector2(1e30, 0)]],
		"radius": [null, true, "13", [], {}, NAN, INF, -INF, -1, 0],
		"completed": [null, true, "1", [], {}, NAN, INF, -INF, -1, 3, 0.5],
		"progress": [null, true, "0.5", [], {}, NAN, INF, -INF, -0.1, 1.1],
		"speed_limit": [null, true, "4", {}, NAN, INF, -1, 0]}
	for key: String in wrong:
		for raw: Variant in wrong[key]:
			var survey: Dictionary = valid77()
			survey[key] = raw
			result.append({"tide_survey": survey})
	return result


func _survey_cases77() -> void:
	var radar: Control = Radar.new()
	radar.size = Vector2(296, 238)
	root.add_child(radar)
	var base: Dictionary = {"harbor": Vector2.ZERO, "beacon": Vector2(10, -30),
		"position": Vector2(20, 10), "hazards": [{"position": Vector2(80, 20), "radius": 16.0}],
		"tide_survey": valid77()}
	var before: PackedByteArray = var_to_bytes(base)
	for completed: int in [0, 1, 2]:
		for progress: float in [0.0, 0.375, 1.0]:
			base.tide_survey.completed = completed
			base.tide_survey.progress = progress
			for dimensions: Vector2 in RADAR_SIZES:
				var chart: Dictionary = Radar.chart_geometry(base, dimensions)
				var origin: Vector2 = Vector2.ZERO.lerp(Vector2(10, -30), 0.42)
				var radius: float = minf(dimensions.x * 0.37, (dimensions.y - 48.0) * 0.5)
				var extent: float = maxf(118.0, origin.length() + 23.0)
				extent = maxf(extent, origin.distance_to(Vector2(10, -30)) + 23.0)
				extent = maxf(extent, origin.distance_to(Vector2(80, 20)) + 24.0)
				for station: Vector2 in base.tide_survey.stations:
					extent = maxf(extent, origin.distance_to(station) + 21.0)
				extent = ceilf(extent / 25.0) * 25.0
				var expected: Dictionary = {"origin": origin, "center": Vector2(dimensions.x * 0.46, dimensions.y * 0.5 + 1.0),
					"radius": radius, "extent": extent, "scale": radius / extent}
				_check77(var_to_bytes(chart) == var_to_bytes(expected), "exact legacy chart bytes for valid survey")
				var normalized: Dictionary = Radar.survey_view(base)
				_check77(normalized.status == "valid" and var_to_bytes(normalized.survey) == var_to_bytes(base.tide_survey), "valid fields, order and numeric types preserved")
				_check77(Radar.project_snapshot(base, dimensions).survey == normalized, "render consumes same accepted values")
				for repeat: int in range(3):
					_check77(Radar.project_snapshot(base, dimensions).chart == chart, "deterministic repeated chart")
	base.tide_survey = valid77()
	_check77(var_to_bytes(base) == before, "fixtures restore input before ownership checks")
	var view: Dictionary = Radar.survey_view(base)
	view.survey.stations[0] = Vector2.ZERO
	view.survey.radius = 99
	_check77(var_to_bytes(base) == before, "normalized nested view cannot modify input")
	var absent: Dictionary = base.duplicate(true)
	absent.erase("tide_survey")
	var bare_chart: Dictionary = Radar.chart_geometry(absent, radar.size)
	for snapshot: Dictionary in [{}] + invalid77():
		var input: Dictionary = absent.duplicate(true)
		input.merge(snapshot, true)
		var frozen: PackedByteArray = var_to_bytes(input)
		radar.set_snapshot(base)
		_check77(radar.projection().survey.status == "valid", "prime a real previous valid radar")
		radar.set_snapshot(input)
		await process_frame
		var normalized: Dictionary = Radar.survey_view(input)
		var status: String = "incomplete" if input.has("tide_survey") else "absent"
		_check77(normalized.status == status and normalized.survey.is_empty(), "unavailable categories contain no old fields")
		_check77(normalized.text == ("测绘 · 数据不完整" if status == "incomplete" else "测绘 · 无快照"), "compact explicit unavailable caption")
		var projected: Dictionary = radar.projection()
		_check77(projected.chart == bare_chart and projected.survey == normalized, "invalid rings cannot affect extent or render view")
		for repeat: int in range(3):
			_check77(var_to_bytes(Radar.survey_view(input)) == var_to_bytes(normalized) and radar.projection() == projected, "deterministic unavailable normalization and render")
		_check77(var_to_bytes(input) == frozen, "including NaN input bytes remain unchanged")
	radar.set_snapshot(base)
	base.tide_survey.stations[0] = Vector2.ZERO
	_check77(radar.projection().survey.survey.stations[0] == Vector2(180, -90), "radar owns a deep copy of current input")
	var copy: Dictionary = radar.projection()
	copy.survey.survey.stations.clear()
	_check77(radar.projection().survey.survey.stations.size() == 2, "returned projection owns nested survey copy")
	radar.set_snapshot({})
	_check77(radar.projection().survey.status == "absent", "empty reset clears survey")
	radar.queue_free()
	await process_frame


func _check77(ok: bool, note: String) -> void:
	additions77 += 1
	_check(ok, "Stage77: " + note)
