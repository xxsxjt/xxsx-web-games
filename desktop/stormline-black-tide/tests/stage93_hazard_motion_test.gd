extends SceneTree
## Independent literal expectations, public entry point only.
const Motion = preload("res://src/radar_hazard_motion.gd")
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage93 pure: " + note)

static func _contact() -> Dictionary:
	return {"status": "valid", "id": "hazard:0", "kind": "reef", "name": "北岸礁・Δ🧭", "position": Vector2.ZERO, "radius": 5.0}

func _closed(selected: Variant, ship: Variant, velocity: Variant, note: String) -> void:
	_check(Motion.evaluate(selected, ship, velocity) == {"status": "unavailable", "text": "圈运动读数不可用"}, note + " exact unavailable without fields")

func _near(actual: float, expected: float) -> bool:
	return absf(actual - expected) <= (1.0e-12 if expected == 0.0 else absf(expected) * 0.000003)

func _resolved(ship: Vector2, velocity: Vector2, radial: float, tangent: float, note: String, center: Vector2 = Vector2.ZERO, radius: float = 5.0) -> Dictionary:
	var selected: Dictionary = _contact()
	selected.position = center
	selected.radius = radius
	var before: PackedByteArray = var_to_bytes(selected)
	var value: Dictionary = Motion.evaluate(selected, ship, velocity)
	_check(value.get("status") == "valid" and value.get("state") == "resolved", note + " resolved")
	if value.get("state") != "resolved":
		return value
	_check(value.size() == 8 and value.id == "hazard:0" and value.name == "北岸礁・Δ🧭", note + " detached scalar schema")
	_check(value.radial_mps is float and _near(value.radial_mps, radial), note + " literal signed radial")
	_check(value.tangential_speed_mps is float and _near(value.tangential_speed_mps, tangent) and value.tangential_speed_mps >= 0.0, note + " literal tangent magnitude")
	_check(is_finite(value.radial_mps) and is_finite(value.tangential_speed_mps), note + " finite output")
	_check(value.tooltip.begins_with(selected.name + "\n") and "当前地速相对公开圆心" in value.tooltip, note + " complete name and source")
	_check(var_to_bytes(selected) == before, note + " input untouched")
	return value

func _run() -> void:
	for row: Array in [
		[Vector2(10, 0), 3.0, 4.0], [Vector2(-10, 0), -3.0, 4.0],
		[Vector2(0, -10), -4.0, 3.0], [Vector2(0, 10), 4.0, 3.0],
		[Vector2(10, 10), 4.949747468305833, 0.707106781186548],
		[Vector2(-10, 10), 0.707106781186548, 4.949747468305833],
		[Vector2(-10, -10), -4.949747468305833, 0.707106781186548],
		[Vector2(10, -10), -0.707106781186548, 4.949747468305833]]:
		_resolved(row[0], Vector2(3, 4), row[1], row[2], "axis/quadrant " + str(row[0]))
	_resolved(Vector2(3, 4), Vector2(5, 0), 3.0, 4.0, "3-4-5 eastward")
	_resolved(Vector2(3, 4), Vector2(0, 5), 4.0, 3.0, "3-4-5 southward")
	_resolved(Vector2(3, 4), Vector2(1, 7), 6.2, 3.4, "3-4-5 mixed")
	for radius: float in [0.0, 4.0, 5.0, 6.0, 1.0e30]:
		_resolved(Vector2(3, 4), Vector2(5, 0), 3.0, 4.0, "outside/on/inside " + str(radius), Vector2.ZERO, radius)
	for row: Array in [
		[Vector2(5, 0), 5.0, 0.0, "离心 5.0 m/s · 切向 0.0 m/s"],
		[Vector2(-5, 0), -5.0, 0.0, "向心 5.0 m/s · 切向 0.0 m/s"],
		[Vector2(0, -5), 0.0, 5.0, "径向 0.0 m/s · 切向 5.0 m/s"],
		[Vector2.ZERO, 0.0, 0.0, "径向 0.0 m/s · 切向 0.0 m/s"],
		[Vector2(-0.0, -0.0), 0.0, 0.0, "径向 0.0 m/s · 切向 0.0 m/s"],
		[Vector2(0.00001, 0.00001), 0.00001, 0.00001, "离心 <0.1 m/s · 切向 <0.1 m/s"],
		[Vector2(-0.00001, 0), -0.00001, 0.0, "向心 <0.1 m/s · 切向 0.0 m/s"],
		[Vector2(0.099, 0.101), 0.099, 0.101, "离心 <0.1 m/s · 切向 0.1 m/s"],
		[Vector2(-0.149, 0.151), -0.149, 0.151, "向心 0.1 m/s · 切向 0.2 m/s"],
		[Vector2(999999.94, 1000000), 999999.94, 1000000.0, "离心 999999.9 m/s · 切向 1.00e6 m/s"],
		[Vector2(9999999, 100000000), 9999999.0, 100000000.0, "离心 1.00e7 m/s · 切向 1.00e8 m/s"]]:
		var value: Dictionary = _resolved(Vector2(10, 0), row[0], row[1], row[2], "display " + str(row[0]))
		_check(value.get("text") == row[3], "literal display " + str(row[0]))
		_check("-0.0" not in String(value.get("text", "")) and String(value.get("text", "")).length() < 70, "bounded text without negative zero")
	_resolved(Vector2(1.0e-30, 0), Vector2(1.0e-30, -1.0e-30), 1.0e-30, 1.0e-30, "tiny nonzero geometry/speed")
	_resolved(Vector2(-1.0e-30, 0), Vector2(1.0e-30, 0), -1.0e-30, 0.0, "tiny inward")
	_resolved(Vector2(3.0e38, 0), Vector2(3, 4), 3.0, 4.0, "scalar subtraction exceeds Vector2 range", Vector2(-3.0e38, 0))
	_resolved(Vector2(3.0e38, 3.0e38), Vector2(3, 4), 4.949747468305833, 0.707106781186548, "hypot avoids overflow", Vector2(-3.0e38, -3.0e38))
	var huge: Dictionary = _resolved(Vector2(10, 10), Vector2(3.0e38, 3.0e38), 4.242640687119285e38, 0.0, "scalar result exceeds Vector2 range")
	_check(huge.get("text") == "离心 4.24e38 m/s · 切向 0.0 m/s", "large scientific caption")
	for radius: float in [0.0, 5.0]:
		for velocity: Vector2 in [Vector2.ZERO, Vector2(3, 4)]:
			var selected: Dictionary = _contact()
			selected.radius = radius
			_check(Motion.evaluate(selected, Vector2.ZERO, velocity) == {
				"status": "valid", "state": "center", "id": "hazard:0", "name": "北岸礁・Δ🧭", "radial_mps": null, "tangential_speed_mps": null,
				"text": "位于圆心 · 无唯一径向／切向分解", "tooltip": "北岸礁・Δ🧭\n位于圆心 · 无唯一径向／切向分解\n船舶当前地速相对公开圆心的分解；圆心处没有唯一径向和切向，不能赋予零速度。"}, "exact center/null payload including zero radius")
	for bad: Variant in [null, false, 0, 1.0, "3,4", [], {}, Vector3(3, 4, 0), Vector2(NAN, 0), Vector2(0, INF), Vector2(-INF, 0)]:
		_closed(_contact(), Vector2(10, 0), bad, "missing/bad velocity")
		_closed(_contact(), bad, Vector2(3, 4), "missing/bad ship")
		_closed(_contact(), Vector2.ZERO, bad, "center requires finite ground velocity")
	for bad: Variant in [null, false, [], "hazard:0", {}]:
		_closed(bad, Vector2(10, 0), Vector2.ZERO, "invalid selection")
	for key: String in ["status", "id", "kind", "name", "position", "radius"]:
		var selected: Dictionary = _contact()
		selected.erase(key)
		_closed(selected, Vector2(10, 0), Vector2.ZERO, "missing consumed " + key)
		for bad: Variant in [null, false, [], {}]:
			selected = _contact()
			selected[key] = bad
			_closed(selected, Vector2(10, 0), Vector2.ZERO, "bad consumed " + key)
	for row: Array in [["id", "harbor"], ["id", "hazard:01"], ["id", "hazard:-1"], ["id", "hazard:9223372036854775808"], ["id", "hazard:９"], ["status", "unavailable"], ["name", ""], ["kind", ""], ["radius", -1.0], ["radius", NAN], ["radius", INF], ["position", Vector2(INF, 0)]]:
		var selected: Dictionary = _contact()
		selected[row[0]] = row[1]
		_closed(selected, Vector2(10, 0), Vector2.ZERO, "boundary validation " + str(row[0]))
	var input: Dictionary = _contact()
	input.name = "潮汐・Δοκιμή・北岸礁🧭".repeat(20)
	input.extra = {"nested": [1, 2]}
	var before: PackedByteArray = var_to_bytes(input)
	var first: Dictionary = Motion.evaluate(input, Vector2(10, 0), Vector2(3, 4))
	var expected: Dictionary = first.duplicate(true)
	_check(first.tooltip.begins_with(input.name + "\n") and var_to_bytes(input) == before, "full Unicode, nested input unchanged")
	first.name = "caller edit"
	first.text = "caller edit"
	first.radial_mps = 999.0
	_check(Motion.evaluate(input, Vector2(10, 0), Vector2(3, 4)) == expected, "fresh return dictionary")
	input.name = "later input edit"
	input.extra.nested[0] = 9
	_check(expected.name != input.name and not expected.has("extra"), "no retained input or extra projection")
	var rejected: Dictionary = Motion.evaluate(null, null, null)
	rejected.extra = 1
	_closed(null, null, null, "fresh unavailable dictionary")
	print("PASS stage93_hazard_motion checks=%d failures=%d; pure literal projections, availability, ownership" % [checks, failures])
	quit(0 if failures == 0 else 1)
