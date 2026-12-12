extends SceneTree
## Literal geometric expectations; no production helper generates the oracle.
const Preview = preload("res://src/radar_hazard_course_preview.gd")
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage94 pure: " + note)

static func _contact() -> Dictionary:
	return {"status": "valid", "id": "hazard:0", "kind": "reef", "name": "北岸礁・Δ🧭", "position": Vector2.ZERO, "radius": 3.0}

func _near(actual: float, expected: float) -> bool:
	return actual == 0.0 if expected == 0.0 else absf(actual - expected) <= absf(expected) * 0.000003

func _closed(selected: Variant, ship: Variant, velocity: Variant, note: String) -> void:
	_check(Preview.evaluate(selected, ship, velocity) == {"status": "unavailable", "text": "直航圈距预览不可用"}, note + " exact closed schema")

func _case(ship: Vector2, velocity: Vector2, time: float, distance: float, clearance: float, relation: String, note: String, center: Vector2 = Vector2.ZERO, radius: float = 3.0) -> Dictionary:
	var selected: Dictionary = _contact()
	selected.position = center
	selected.radius = radius
	var before: PackedByteArray = var_to_bytes(selected)
	var value: Dictionary = Preview.evaluate(selected, ship, velocity)
	_check(value.get("status") == "valid", note + " valid")
	if value.get("status") != "valid":
		return value
	_check(value.size() == 10 and value.id == "hazard:0" and value.name == selected.name, note + " detached scalar schema")
	_check(value.horizon_s is float and value.horizon_s == 60.0, note + " exact closed horizon")
	_check(value.closest_time_s is float and _near(value.closest_time_s, time), note + " literal earliest time")
	_check(value.minimum_center_distance_m is float and _near(value.minimum_center_distance_m, distance), note + " literal center distance")
	_check(value.minimum_signed_clearance_m is float and _near(value.minimum_signed_clearance_m, clearance), note + " literal signed clearance")
	_check(value.relation == relation, note + " unrounded classification")
	_check(value.closest_time_s >= 0.0 and value.closest_time_s <= 60.0 and value.minimum_center_distance_m >= 0.0, note + " closed interval/nonnegative distance")
	for key: String in ["closest_time_s", "minimum_center_distance_m", "minimum_signed_clearance_m"]:
		_check(is_finite(value[key]), note + " finite " + key)
	_check(value.tooltip.begins_with(selected.name + "\n") and "保持当前地速" in value.tooltip and "圆心距离最小" in value.tooltip and "圈距按船位点计算" in value.tooltip, note + " full Unicode and precise assumptions")
	_check("60秒直航" in value.text and "-0.0" not in value.text and value.text.length() < 85, note + " bounded caption without negative zero")
	_check(var_to_bytes(selected) == before, note + " immutable input")
	return value

func _run() -> void:
	for row: Array in [
		[Vector2(10, 5), Vector2(-1, 0), 10.0, 5.0, 2.0, "outside"],
		[Vector2(10, 0), Vector2(-1, 0), 10.0, 0.0, -3.0, "inside"],
		[Vector2(10, 3), Vector2(-1, 0), 10.0, 3.0, 0.0, "boundary"],
		[Vector2(100, 0), Vector2(-1, 0), 60.0, 40.0, 37.0, "outside"],
		[Vector2(60, 3), Vector2(-1, 0), 60.0, 3.0, 0.0, "boundary"],
		[Vector2(10, 0), Vector2(1, 0), 0.0, 10.0, 7.0, "outside"],
		[Vector2(3, 4), Vector2(-4, 3), 0.0, 5.0, 2.0, "outside"],
		[Vector2(3, 4), Vector2.ZERO, 0.0, 5.0, 2.0, "outside"],
		[Vector2(1, 0), Vector2(-1, 0), 1.0, 0.0, -3.0, "inside"],
		[Vector2(1, 0), Vector2(1, 0), 0.0, 1.0, -2.0, "inside"],
		[Vector2.ZERO, Vector2(-1, 0), 0.0, 0.0, -3.0, "inside"],
		[Vector2.ZERO, Vector2(-0.0, -0.0), 0.0, 0.0, -3.0, "inside"],
		[Vector2(1, 0), Vector2(-2, 0), 0.5, 0.0, -3.0, "inside"]]:
		_case(row[0], row[1], row[2], row[3], row[4], row[5], "literal " + str(row))
	# Entering the circle reaches its boundary first, but the signed minimum is -3 at t=10.
	var crossing: Dictionary = _case(Vector2(10, 0), Vector2(-1, 0), 10.0, 0.0, -3.0, "inside", "signed minimum, not first circumference")
	_check(crossing.closest_time_s != 7.0 and crossing.minimum_signed_clearance_m != 0.0, "not minimum absolute circumference distance")
	_case(Vector2(110, -35), Vector2(-1, 0), 10.0, 5.0, 2.0, "outside", "translation", Vector2(100, -40))
	_case(Vector2(-5, 10), Vector2(0, -1), 10.0, 5.0, 2.0, "outside", "quarter rotation")
	_case(Vector2(10, 5), Vector2(-1, 0), 10.0, 5.0, 5.0, "outside", "zero radius", Vector2.ZERO, 0.0)
	_case(Vector2.ZERO, Vector2(1, 2), 0.0, 0.0, 0.0, "boundary", "zero radius center", Vector2.ZERO, 0.0)
	_case(Vector2(1.0e-30, 0), Vector2(-1.0e-30, 0), 1.0, 0.0, -3.0, "inside", "tiny speed, no epsilon stop")
	_case(Vector2(1.0e-40, 0), Vector2(-1.0e-40, 0), 1.0, 0.0, -3.0, "inside", "subnormal speed, no squared underflow")
	var tiny: Dictionary = _case(Vector2(1.0e-30, 0), Vector2(-1, 0), 1.0e-30, 0.0, -3.0, "inside", "tiny nonzero time")
	_check(tiny.closest_time_s > 0.0 and "<0.1秒" in tiny.text, "tiny time displayed, not zero")
	_case(Vector2(3.0e38, 0), Vector2(-1.0e38, 0), 6.0, 0.0, -3.0, "inside", "subtract scalars beyond Vector2 range", Vector2(-3.0e38, 0))
	_case(Vector2(3.0e38, 3.0e38), Vector2.ZERO, 0.0, 8.48528137423857e38, 8.48528137423857e38, "outside", "scaled hypot", Vector2(-3.0e38, -3.0e38))
	_case(Vector2(3, 4), Vector2(-3.0e38, -3.0e38), 1.166666666666667e-38, 0.7071067811865476, -2.2928932188134525, "inside", "huge speed and interior cross product")
	_case(Vector2(3, 4), Vector2(3.0e38, 3.0e38), 0.0, 5.0, 2.0, "outside", "huge speed receding")
	_case(Vector2(3.0e38, 0), Vector2(-1, 0), 60.0, 3.0e38, 3.0e38, "outside", "huge endpoint")
	var large: Dictionary = _case(Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, -1.7976931348623157e308, "inside", "maximum finite radius", Vector2.ZERO, 1.7976931348623157e308)
	_check(large.text == "60秒直航 · 0.0秒距圆心最近 · 圈内 1.80e308 m", "bounded huge clearance science notation")
	var small_out: Dictionary = _case(Vector2(0, 0.00001), Vector2.ZERO, 0.0, 0.00001, 0.00001, "outside", "small positive clearance", Vector2.ZERO, 0.0)
	_check(small_out.text == "60秒直航 · 0.0秒距圆心最近 · 圈外 <0.1 m", "small positive display")
	var small_in: Dictionary = _case(Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, -0.00001, "inside", "small negative clearance", Vector2.ZERO, 0.00001)
	_check(small_in.text == "60秒直航 · 0.0秒距圆心最近 · 圈内 <0.1 m", "inside magnitude without negative zero")
	for row: Array in [[0.099, "<0.1"], [0.101, "0.1"], [0.151, "0.2"], [1000000.0, "1.00e6"], [9999999.0, "1.00e7"]]:
		var value: Dictionary = _case(Vector2.ZERO, Vector2.ZERO, 0.0, 0.0, -row[0], "inside", "format boundary", Vector2.ZERO, row[0])
		_check(value.text.ends_with("圈内 " + String(row[1]) + " m"), "literal formatting")
	for bad: Variant in [null, false, 0, 1.0, "-1,0", [], {}, Vector3(-1, 0, 0), Vector2(NAN, 0), Vector2(0, INF), Vector2(-INF, 0)]:
		_closed(_contact(), Vector2(10, 0), bad, "bad velocity")
		_closed(_contact(), bad, Vector2.ZERO, "bad ship")
		_closed(_contact(), Vector2.ZERO, bad, "center still requires actual velocity")
	for bad: Variant in [null, false, [], "hazard:0", {}]:
		_closed(bad, Vector2.ZERO, Vector2.ZERO, "bad selection")
	for key: String in ["status", "id", "kind", "name", "position", "radius"]:
		var selected: Dictionary = _contact()
		selected.erase(key)
		_closed(selected, Vector2.ZERO, Vector2.ZERO, "missing " + key)
		for bad: Variant in [null, false, [], {}]:
			selected = _contact()
			selected[key] = bad
			_closed(selected, Vector2.ZERO, Vector2.ZERO, "bad " + key)
	for row: Array in [["status", "unavailable"], ["id", "harbor"], ["id", "hazard:01"], ["id", "hazard:-1"], ["id", "hazard:9223372036854775808"], ["name", ""], ["kind", ""], ["radius", -1.0], ["radius", INF], ["radius", NAN], ["position", Vector2(0, NAN)]]:
		var selected: Dictionary = _contact()
		selected[row[0]] = row[1]
		_closed(selected, Vector2.ZERO, Vector2.ZERO, "boundary guard " + str(row[0]))
	var input: Dictionary = _contact()
	input.name = "潮汐・Δοκιμή・北岸礁🧭".repeat(20)
	input.extra = {"nested": [1, 2]}
	var before: PackedByteArray = var_to_bytes(input)
	var first: Dictionary = Preview.evaluate(input, Vector2(10, 5), Vector2(-1, 0))
	var expected: Dictionary = first.duplicate(true)
	_check(first.tooltip.begins_with(input.name + "\n") and var_to_bytes(input) == before, "Unicode and immutable nested input")
	first.name = "caller edit"
	first.text = "caller edit"
	first.closest_time_s = 999.0
	_check(Preview.evaluate(input, Vector2(10, 5), Vector2(-1, 0)) == expected, "new return each call")
	input.name = "later edit"
	input.extra.nested[0] = 99
	_check(expected.name != input.name and not expected.has("extra"), "no retained input containers")
	var rejected: Dictionary = Preview.evaluate(null, null, null)
	rejected.extra = 1
	_closed(null, null, null, "fresh closed return")
	print("PASS stage94_hazard_course_preview checks=%d failures=%d; independent literal geometry and ownership" % [checks, failures])
	quit(0 if failures == 0 else 1)
