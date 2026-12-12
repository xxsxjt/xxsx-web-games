extends SceneTree
## Independent literal geometry; no model, scene, input or disk dependency.
const Boundary = preload("res://src/radar_hazard_boundary.gd")
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage91 pure: " + note)

static func contact() -> Dictionary:
	return {"status": "valid", "id": "hazard:0", "kind": "reef", "name": "北岸礁・Δ🧭",
		"position": Vector2(0, -10), "radius": 3.0}

func _closed(value: Dictionary, note: String) -> void:
	_check(value == {"status": "unavailable", "text": "圈边界读数不可用"}, note + " exact unavailable payload")

func _near(actual: float, expected: float) -> bool:
	return actual == 0.0 if expected == 0.0 else absf(actual - expected) <= absf(expected) * 0.0002

func _geometry(center: Vector2, ship: Vector2, radius: Variant, relation: String, signed: float, distance: float, bearing: Variant, note: String) -> Dictionary:
	var selected: Dictionary = contact()
	selected.position = center
	selected.radius = radius
	var before: PackedByteArray = var_to_bytes(selected)
	var value: Dictionary = Boundary.evaluate(selected, ship)
	_check(value.status == "valid", note + " valid")
	if value.status != "valid":
		return value
	_check(value.relation == relation, note + " unrounded relation")
	_check(_near(value.signed_clearance_m, signed), note + " signed clearance")
	_check(_near(value.boundary_distance_m, distance), note + " absolute distance")
	_check(value.bearing_degrees == null if bearing == null else value.bearing_degrees != null and _near(value.bearing_degrees, bearing), note + " nearest-boundary north bearing")
	_check(value.bearing_degrees == null or (value.bearing_degrees >= 0.0 and value.bearing_degrees < 360.0), note + " normalized bearing")
	_check(value.text.begins_with({"outside": "圈外", "boundary": "圈上", "inside": "圈内"}[relation]) and "公开圈边界" in value.text, note + " compact relation and public circle caption")
	_check("-0.0" not in value.text and "360°" not in value.text, note + " no negative zero or rounded 360")
	_check(value.name == selected.name and value.tooltip.begins_with(selected.name + "\n"), note + " full Unicode explanation")
	_check(var_to_bytes(selected) == before, note + " argument immutable")
	return value

func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless only")
	_geometry(Vector2(0, -10), Vector2.ZERO, 3, "outside", 7, 7, 0.0, "north outside int radius")
	_geometry(Vector2(10, 0), Vector2.ZERO, 3.0, "outside", 7, 7, 90.0, "east outside")
	_geometry(Vector2(0, 10), Vector2.ZERO, 3.0, "outside", 7, 7, 180.0, "south outside")
	_geometry(Vector2(-10, 0), Vector2.ZERO, 3.0, "outside", 7, 7, 270.0, "west outside")
	for center: Vector2 in [Vector2(0, -10), Vector2(10, 0), Vector2(0, 10), Vector2(-10, 0)]:
		var on: Dictionary = _geometry(center, Vector2.ZERO, 10.0, "boundary", 0, 0, null, "axis on boundary " + str(center))
		_check("已在圈边界" in on.text and "圆心" not in on.text, "boundary direction is undefined because nearest point is ship")
	_geometry(Vector2.ZERO, Vector2(0, -2), 5.0, "inside", -3, 3, 0.0, "north inside away from center")
	_geometry(Vector2.ZERO, Vector2(2, 0), 5.0, "inside", -3, 3, 90.0, "east inside away from center")
	_geometry(Vector2.ZERO, Vector2(0, 2), 5.0, "inside", -3, 3, 180.0, "south inside away from center")
	_geometry(Vector2.ZERO, Vector2(-2, 0), 5.0, "inside", -3, 3, 270.0, "west inside away from center")
	_geometry(Vector2(3, -4), Vector2.ZERO, 2.0, "outside", 3, 3, 36.869897645844, "3-4-5 NE")
	_geometry(Vector2(3, 4), Vector2.ZERO, 2.0, "outside", 3, 3, 143.130102354156, "3-4-5 SE")
	_geometry(Vector2(-3, 4), Vector2.ZERO, 2.0, "outside", 3, 3, 216.869897645844, "3-4-5 SW")
	_geometry(Vector2(-3, -4), Vector2.ZERO, 2.0, "outside", 3, 3, 323.130102354156, "3-4-5 NW")
	_geometry(Vector2(3, -4), Vector2.ZERO, 10.0, "inside", -5, 5, 216.869897645844, "inside diagonal reverses bearing")
	var at_center: Dictionary = _geometry(Vector2(2, 3), Vector2(2, 3), 7.0, "inside", -7, 7, null, "positive radius exact center")
	_check("圆心" in at_center.text and "不唯一" in at_center.text and "已在圈边界" not in at_center.text, "center ambiguity distinguished from boundary")
	_geometry(Vector2.ZERO, Vector2.ZERO, 0.0, "boundary", 0, 0, null, "zero circle coincidence")
	_geometry(Vector2(0, -5), Vector2.ZERO, 0.0, "outside", 5, 5, 0.0, "distinct zero circle")
	var tiny: Dictionary = _geometry(Vector2(1e-25, 0), Vector2.ZERO, 0.0, "outside", 1e-25, 1e-25, 90.0, "representable tiny offset")
	_check(tiny.signed_clearance_m > 0.0 and tiny.text.begins_with("圈外 <0.1 m"), "tiny offset neither coincident nor zero caption")
	_geometry(Vector2(1e-25, 0), Vector2.ZERO, 2e-25, "inside", -1e-25, 1e-25, 270.0, "tiny inside still has unique direction")
	_geometry(Vector2(-1e38, -1e38), Vector2(1e38, 1e38), 0.0, "outside", 2.82842712474619e38, 2.82842712474619e38, 315.0, "large scaled norm")
	_geometry(Vector2(3e38, 0), Vector2(-3e38, 0), 0.0, "outside", 6e38, 6e38, 90.0, "scalar difference exceeds Vector2 range")
	var fraction: Dictionary = _geometry(Vector2(1, 0), Vector2.ZERO, 0.96, "outside", 0.04, 0.04, 90.0, "fraction outside rounds toward zero")
	_check(fraction.text.begins_with("圈外 <0.1 m"), "fraction positive distance not displayed as zero")
	fraction = _geometry(Vector2(1, 0), Vector2.ZERO, 1.04, "inside", -0.04, 0.04, 270.0, "fraction inside rounds toward zero")
	_check(fraction.text.begins_with("圈内 <0.1 m"), "fraction inside has unsigned positive caption")
	_geometry(Vector2(1, 0), Vector2.ZERO, 1.0 - 1e-12, "outside", 1e-12, 1e-12, 90.0, "no outside epsilon")
	_geometry(Vector2(1, 0), Vector2.ZERO, 1.0 + 1e-12, "inside", -1e-12, 1e-12, 270.0, "no inside epsilon")
	var wrap: Dictionary = _geometry(Vector2(-0.001, -10), Vector2.ZERO, 0.0, "outside", 10.00000005, 10.00000005, 359.994270422, "bearing rounding wraps north")
	_check("北基准000°" in wrap.text, "rounded north caption wraps to 000")
	var kind: Dictionary = contact()
	kind.kind = "current"
	_check(Boundary.evaluate(kind, Vector2.ZERO).signed_clearance_m == 7.0, "public hazard kind does not change circle formula")
	_invalid()
	_ownership()
	print("PASS stage91_hazard_boundary_clearance checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _invalid() -> void:
	for raw: Variant in [null, [], true, 3, "hazard:0", Vector2.ZERO, {"status": "unavailable", "text": "接触读数不可用"}]:
		_closed(Boundary.evaluate(raw, Vector2.ZERO), "non-selected input")
	for id: Variant in ["harbor", "beacon", "cargo", "hazard:", "hazard:-1", "hazard:01", "hazard:+1", "hazard:1.0", "hazard:9223372036854775808", "reef:0", 0, null, &"hazard:0"]:
		var selected: Dictionary = contact()
		selected.id = id
		_closed(Boundary.evaluate(selected, Vector2.ZERO), "noncanonical/nonhazard ID " + str(id))
	for radius: Variant in [true, false, -1, -0.01, NAN, INF, -INF, "3", null, [], {}]:
		var selected: Dictionary = contact()
		selected.radius = radius
		_closed(Boundary.evaluate(selected, Vector2.ZERO), "invalid radius " + str(radius))
	for key: String in ["status", "id", "kind", "name", "position", "radius"]:
		var selected: Dictionary = contact()
		selected.erase(key)
		_closed(Boundary.evaluate(selected, Vector2.ZERO), "missing consumed field " + key)
	for key: String in ["status", "kind", "name"]:
		for raw: Variant in [null, true, 7, "", {}, &"reef"]:
			var selected: Dictionary = contact()
			selected[key] = raw
			_closed(Boundary.evaluate(selected, Vector2.ZERO), "invalid string " + key)
	for raw: Variant in [null, true, [0, 0], Vector3.ZERO, Vector2(NAN, 0), Vector2(0, NAN), Vector2(INF, 0), Vector2(0, -INF)]:
		var selected: Dictionary = contact()
		selected.position = raw
		_closed(Boundary.evaluate(selected, Vector2.ZERO), "malformed center")
		_closed(Boundary.evaluate(contact(), raw), "malformed ship")
	var unavailable: Dictionary = contact()
	unavailable.status = "unavailable"
	_closed(Boundary.evaluate(unavailable, Vector2.ZERO), "unavailable with apparently valid geometry")

func _ownership() -> void:
	var selected: Dictionary = contact()
	selected.extra = {"private": ["unchanged"]}
	var before: PackedByteArray = var_to_bytes(selected)
	var first: Dictionary = Boundary.evaluate(selected, Vector2.ZERO)
	var original: Dictionary = first.duplicate(true)
	var second: Dictionary = Boundary.evaluate(selected, Vector2.ZERO)
	first.text = "changed output"
	first.signed_clearance_m = -999
	_check(second == original, "every returned valid dictionary independently owned")
	_check(var_to_bytes(selected) == before, "input containers never changed")
	selected.extra.private.append("caller mutation")
	selected.name = "renamed"
	selected.position = Vector2.ZERO
	_check(second == original, "result retains no caller container")
	var closed: Dictionary = Boundary.unavailable()
	closed.status = "corrupted"
	_closed(Boundary.unavailable(), "unavailable dictionaries independently owned")
