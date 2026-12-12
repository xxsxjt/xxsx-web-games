extends SceneTree
## Independent literal oracles. No scene, simulation, disk, or previous velocity.
const CourseWindow = preload("res://src/radar_hazard_course_window.gd")
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage97 pure: " + note)

static func _contact(radius: float = 3.0, center: Vector2 = Vector2.ZERO) -> Dictionary:
	return {"status": "valid", "id": "hazard:0", "kind": "reef", "name": "北岸礁・Δ🧭", "position": center, "radius": radius}

func _near(actual: float, expected: float) -> bool:
	return actual == 0.0 if expected == 0.0 else absf(actual - expected) <= absf(expected) * 0.000003

func _closed(selected: Variant, ship: Variant, velocity: Variant, note: String) -> void:
	_check(CourseWindow.evaluate(selected, ship, velocity) == {"status": "unavailable", "text": "60秒圈内时窗不可用"}, note + " exact unavailable")

func _case(ship: Vector2, velocity: Vector2, kind: String, start: Variant, end: Variant, initial: String, final: String, note: String, radius: float = 3.0, center: Vector2 = Vector2.ZERO) -> Dictionary:
	var selected: Dictionary = _contact(radius, center)
	var before: PackedByteArray = var_to_bytes(selected)
	var result: Dictionary = CourseWindow.evaluate(selected, ship, velocity)
	_check(result.get("status") == "valid", note + " valid")
	if result.get("status") != "valid":
		return result
	var keys: Array = result.keys()
	keys.sort()
	_check(keys == ["final_relation", "horizon_s", "id", "initial_relation", "name", "status", "text", "tooltip", "window_duration_s", "window_end_s", "window_kind", "window_start_s"], note + " exact detached schema")
	_check(result.id == "hazard:0" and result.name == selected.name and result.horizon_s is float and result.horizon_s == 60.0, note + " identity and closed horizon")
	_check(result.window_kind == kind and result.initial_relation == initial and result.final_relation == final, note + " literal classifications")
	if kind == "none":
		_check(result.window_start_s == null and result.window_end_s == null and result.window_duration_s == 0.0, note + " no endpoints")
	else:
		_check(result.window_start_s is float and result.window_end_s is float and is_finite(result.window_start_s) and is_finite(result.window_end_s), note + " finite float endpoints")
		_check(_near(result.window_start_s, start) and _near(result.window_end_s, end), note + " literal endpoints")
		_check(result.window_start_s >= 0.0 and result.window_end_s <= 60.0 and result.window_start_s <= result.window_end_s, note + " closed limits")
		_check(result.window_duration_s == result.window_end_s - result.window_start_s, note + " exact duration")
		_check((result.window_start_s < result.window_end_s) == (kind == "span"), note + " positive interval distinct from instant")
	_check(result.window_duration_s is float and is_finite(result.window_duration_s), note + " finite float duration")
	_check(result.tooltip.begins_with(selected.name + "\n") and "冻结当前地速" in result.tooltip and "船位点" in result.tooltip and "包含边界" in result.tooltip, note + " Unicode and assumptions")
	_check(result.text.length() < 110 and "-0.0" not in result.text, note + " bounded formatting")
	_check(var_to_bytes(selected) == before, note + " input unchanged")
	return result

func _run() -> void:
	for row: Array in [
		[Vector2(10, 0), Vector2(-1, 0), "span", 7.0, 13.0, "outside", "outside"],
		[Vector2(1, 0), Vector2(1, 0), "span", 0.0, 2.0, "inside", "outside"],
		[Vector2(3, 0), Vector2(-1, 0), "span", 0.0, 6.0, "boundary", "outside"],
		[Vector2(3, 0), Vector2(1, 0), "instant", 0.0, 0.0, "boundary", "outside"],
		[Vector2(10, 3), Vector2(-1, 0), "instant", 10.0, 10.0, "outside", "outside"],
		[Vector2(63, 0), Vector2(-1, 0), "instant", 60.0, 60.0, "outside", "boundary"],
		[Vector2(62, 0), Vector2(-1, 0), "span", 59.0, 60.0, "outside", "inside"],
		[Vector2(10, 4), Vector2(-1, 0), "none", null, null, "outside", "outside"],
		[Vector2(1, 0), Vector2.ZERO, "span", 0.0, 60.0, "inside", "inside"],
		[Vector2(3, 0), Vector2.ZERO, "span", 0.0, 60.0, "boundary", "boundary"],
		[Vector2(4, 0), Vector2.ZERO, "none", null, null, "outside", "outside"],
		[Vector2(63, 0), Vector2(1, 0), "none", null, null, "outside", "outside"],
		[Vector2(64, 0), Vector2(-1, 0), "none", null, null, "outside", "outside"],
		[Vector2(3, 0), Vector2(0, 1), "instant", 0.0, 0.0, "boundary", "outside"],
		[Vector2(60, 3), Vector2(-1, 0), "instant", 60.0, 60.0, "outside", "boundary"],
		[Vector2(57, 0), Vector2(-1, 0), "span", 54.0, 60.0, "outside", "boundary"],
		[Vector2(-3, 0), Vector2(0.1, 0), "span", 0.0, 59.99999910593034, "boundary", "outside"]]:
		_case(row[0], row[1], row[2], row[3], row[4], row[5], row[6], str(row))
	_case(Vector2(110, -40), Vector2(-1, 0), "span", 7.0, 13.0, "outside", "outside", "translated", 3.0, Vector2(100, -40))
	_case(Vector2(0, 10), Vector2(0, -1), "span", 7.0, 13.0, "outside", "outside", "quarter turn")
	var endpoint: Dictionary = _case(Vector2(63, 60), Vector2(-1, -1), "instant", 60.0, 60.0, "outside", "boundary", "irrational-speed horizon crossing")
	_check(endpoint.window_start_s == 60.0 and endpoint.window_end_s == 60.0, "exact endpoint outranks root rounding")
	var point_endpoint: Dictionary = _case(Vector2(60, 60), Vector2(-1, -1), "instant", 60.0, 60.0, "outside", "boundary", "irrational-speed point horizon", 0.0)
	_check(point_endpoint.window_start_s == 60.0, "zero-radius horizon remains exact")
	_case(Vector2(9, 7), Vector2(-3, -4), "instant", 2.2, 2.2, "outside", "outside", "non-axis exact tangent")
	_case(Vector2(8, 6), Vector2(-4, -3), "span", 1.4, 2.6, "outside", "outside", "3-4-5 rotated crossing")
	_case(Vector2(10, 0), Vector2(-1, 0), "instant", 10.0, 10.0, "outside", "outside", "moving point circle", 0.0)
	_case(Vector2.ZERO, Vector2(1, 0), "instant", 0.0, 0.0, "boundary", "outside", "depart zero radius", 0.0)
	_case(Vector2.ZERO, Vector2.ZERO, "span", 0.0, 60.0, "boundary", "boundary", "stationary zero radius center", 0.0)
	_case(Vector2(1, 0), Vector2.ZERO, "none", null, null, "outside", "outside", "stationary zero radius outside", 0.0)
	_case(Vector2(1, 1), Vector2(-1, 0), "none", null, null, "outside", "outside", "moving zero radius miss", 0.0)
	_case(Vector2(1.0e-40, 0), Vector2(-1.0e-40, 0), "instant", 1.0, 1.0, "outside", "outside", "subnormal native speed", 0.0)
	_case(Vector2(3, 0), Vector2(-1.0e-40, 0), "span", 0.0, 60.0, "boundary", "inside", "tiny nonzero inward remains within horizon")
	_case(Vector2(3, 0), Vector2(1.0e-40, 0), "instant", 0.0, 0.0, "boundary", "outside", "tiny nonzero outward is not rest")
	_case(Vector2(3, 0), Vector2(0, 1.0e-40), "instant", 0.0, 0.0, "boundary", "outside", "tiny tangent motion leaves boundary")
	var tiny: Dictionary = _case(Vector2.ZERO, Vector2(1.0e-30, 0), "span", 0.0, 1.0, "inside", "outside", "tiny speed positive interval", float(Vector2(1.0e-30, 0).x))
	_check(tiny.window_end_s == 1.0, "tiny speed not stationary")
	var tiny_time: Dictionary = _case(Vector2.ZERO, Vector2(1, 0), "span", 0.0, 1.0e-200, "inside", "outside", "tiny radius at center", 1.0e-200)
	_check("持续 <0.1秒" in tiny_time.text and tiny_time.window_duration_s > 0.0, "tiny positive duration never formatted zero")
	var tiny_instant: Dictionary = _case(Vector2(1.0e-30, 0), Vector2(-1, 0), "instant", 1.0e-30, 1.0e-30, "outside", "outside", "tiny positive instant", 0.0)
	_check("单一时刻 <0.1秒" in tiny_instant.text, "tiny positive endpoint distinct from zero")
	_case(Vector2(3.0e38, 3.0e38), Vector2(-3.0e38, 0), "none", null, null, "outside", "outside", "large translated miss", 3.0, Vector2(-3.0e38, -3.0e38))
	var unit: float = float(Vector2(1.0e38, 0).x)
	_case(Vector2(1.0e38, 0), Vector2(-1.0e38, 0), "span", 0.5, 1.5, "outside", "outside", "large finite coordinates", unit * 0.5)
	_case(Vector2(3.0e38, 3.0e38), Vector2(3.0e38, -3.0e38), "span", 0.0, 60.0, "inside", "inside", "maximum finite radius", 1.7976931348623157e308, Vector2(-3.0e38, -3.0e38))
	_closed(_contact(3.0, Vector2(-3.0e38, 0)), Vector2(3.0e38, 0), Vector2(-1.0e38, 0), "unrepresentable positive interval must not become tangent")
	var near: Dictionary = CourseWindow.evaluate(_contact(0.8), Vector2(-4, -4), Vector2(3, 4))
	_check(near.get("window_kind") == "span" and near.window_duration_s > 0.0 and near.window_duration_s < 1.0e-7, "binary64 0.8 exceeds exact 4/5; positive near-tangent interval")
	var miss: Dictionary = CourseWindow.evaluate(_contact(0.7999999999999999), Vector2(-4, -4), Vector2(3, 4))
	_check(miss.get("window_kind") == "none", "next representable radius below 4/5 is a strict miss")
	var near_boundary: Dictionary = CourseWindow.evaluate(_contact(), Vector2(3, 1.0e-30), Vector2(1, 0))
	_check(near_boundary.get("window_kind") == "none" and near_boundary.initial_relation == "outside", "tiny transverse offset never becomes boundary")
	for bad: Variant in [null, false, 0, 1.0, "-1,0", [], {}, Vector3(-1, 0, 0), Vector2(NAN, 0), Vector2(0, INF), Vector2(-INF, 0)]:
		_closed(_contact(), Vector2(10, 0), bad, "strict velocity")
		_closed(_contact(), bad, Vector2.ZERO, "strict ship")
	for bad: Variant in [null, false, [], "hazard:0", {}]:
		_closed(bad, Vector2.ZERO, Vector2.ZERO, "strict selection")
	for key: String in ["status", "id", "kind", "name", "position", "radius"]:
		var missing: Dictionary = _contact()
		missing.erase(key)
		_closed(missing, Vector2.ZERO, Vector2.ZERO, "missing " + key)
		for bad: Variant in [null, false, [], {}, Vector3.ZERO]:
			var selected: Dictionary = _contact()
			selected[key] = bad
			_closed(selected, Vector2.ZERO, Vector2.ZERO, "bad field " + key)
	for row: Array in [["radius", "3"], ["status", "unavailable"], ["id", "harbor"], ["id", "hazard:01"], ["id", "hazard:9223372036854775808"], ["name", ""], ["kind", ""], ["radius", -1.0], ["radius", INF], ["radius", NAN], ["position", Vector2(NAN, 0)]]:
		var selected: Dictionary = _contact()
		selected[row[0]] = row[1]
		_closed(selected, Vector2.ZERO, Vector2.ZERO, "boundary validation " + str(row[0]))
	var integer: Dictionary = _contact()
	integer.radius = 3
	_check(CourseWindow.evaluate(integer, Vector2(10, 0), Vector2(-1, 0)).window_duration_s == 6.0, "native integer radius accepted")
	var input: Dictionary = _contact()
	input.name = "潮汐・Δοκιμή・北岸礁🧭".repeat(20)
	input.extra = {"nested": [1, 2]}
	var before: PackedByteArray = var_to_bytes(input)
	var first: Dictionary = CourseWindow.evaluate(input, Vector2(10, 0), Vector2(-1, 0))
	var expected: Dictionary = first.duplicate(true)
	_check(first.tooltip.begins_with(input.name + "\n") and var_to_bytes(input) == before, "complete Unicode and nested input immutable")
	first.name = "caller edit"
	first.window_start_s = 999.0
	first.tooltip = "caller edit"
	_closed(input, Vector2(10, 0), null, "valid-invalid-valid")
	_check(CourseWindow.evaluate(input, Vector2(10, 0), Vector2(-1, 0)) == expected, "fresh result and current-data recovery")
	input.extra.nested[0] = 99
	input.name = "later edit"
	_check(expected.name != input.name and not expected.has("extra"), "no retained input containers")
	var rejected: Dictionary = CourseWindow.unavailable()
	rejected.id = "stale"
	_check(CourseWindow.unavailable() == {"status": "unavailable", "text": "60秒圈内时窗不可用"}, "fresh exact unavailable")
	print("PASS stage97_hazard_course_window checks=%d failures=%d; literal closed-disk intervals and ownership" % [checks, failures])
	quit(0 if failures == 0 else 1)
