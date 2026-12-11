extends SceneTree
const Clearance = preload("res://src/navigation_clearance.gd")
const RESULT_KEYS: Array[String] = ["state", "available", "checked_reefs", "penetrating_reefs",
	"tangent_reefs", "clearance_m", "limiting_index", "limiting_name", "relation", "text"]
var _checks: int = 0
var _failures: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL stage73 clearance: " + note)


func _reef(point: Vector2, radius: Variant = 0.0, name: Variant = "试验礁") -> Dictionary:
	return {"kind": "reef", "position": point, "radius": radius, "name": name}


func _schema(view: Dictionary, keys: Array) -> void:
	_check(view.size() == keys.size(), "exact result size: " + str(view))
	for key: String in keys:
		_check(view.has(key), "result key " + key)
	for value: Variant in view.values():
		if value is float:
			_check(is_finite(value), "no nonfinite returned number")


func _computed(origin: Vector2, target: Vector2, hazards: Array, expected: float,
		relation: String, checked: int = 1, penetrating: int = 0, tangent: int = 0,
		index: int = 0, name: String = "试验礁") -> Dictionary:
	var public: Dictionary = {"position": origin, "hazards": hazards}
	var selected: Dictionary = {"active": true, "point": target}
	var before: PackedByteArray = var_to_bytes([public, selected])
	var view: Dictionary = Clearance.project(public, selected)
	_schema(view, RESULT_KEYS)
	_check(view.get("state") == "available" and view.get("available") == true, "computed state")
	var actual: float = float(view.get("clearance_m", INF))
	_check(absf(actual - expected) <= maxf(absf(expected) * 1e-12, 1e-300), "independent clearance " + str(expected))
	_check((actual < 0.0) == (expected < 0.0) and (actual > 0.0) == (expected > 0.0), "strict sign separate from tolerance")
	_check(view.get("relation") == relation, "strict classification " + relation)
	_check(view.get("checked_reefs") == checked and view.get("penetrating_reefs") == penetrating and view.get("tangent_reefs") == tangent, "complete counts")
	_check(view.get("limiting_index") == index and view.get("limiting_name") == name, "original index and stable name")
	_check(var_to_bytes([public, selected]) == before, "inputs byte unchanged")
	_check(view.text.contains("航点直连几何") and view.text.contains("非预测轨迹、船体净距或安全走廊"), "measurement and limits explicit")
	return view


func _state(public: Variant, selected: Variant, state: String, reason: String = "") -> Dictionary:
	var view: Dictionary = Clearance.project(public, selected)
	var keys: Array = ["state", "available", "text"]
	if state == "unavailable":
		keys.append("reason")
	elif state == "no_reefs":
		keys.append("checked_reefs")
	_schema(view, keys)
	_check(view.state == state and view.available == false, "noncomputed state " + state)
	_check(view.get("reason", "") == reason, "guard reason " + reason)
	_check(not view.has("clearance_m") and not view.has("limiting_index") and not view.has("limiting_name"), "no invented or retained clearance")
	return view


func _run() -> void:
	var zero: Vector2 = Vector2.ZERO
	# Literal geometry: cardinal, diagonal, closed endpoints and full containment.
	_computed(zero, Vector2(10, 0), [_reef(Vector2(5, 3), 2)], 1, "separated")
	_computed(zero, Vector2(0, -10), [_reef(Vector2(4, -5), 2)], 2, "separated")
	_computed(zero, Vector2(-10, 0), [_reef(Vector2(-5, -4), 3)], 1, "separated")
	_computed(zero, Vector2(0, 10), [_reef(Vector2(-2, 5), 2)], 0, "tangent", 1, 0, 1)
	_computed(zero, Vector2(8, 8), [_reef(Vector2(2, 4), sqrt(2.0))], 0, "tangent", 1, 0, 1)
	_computed(zero, Vector2(6, 8), [_reef(Vector2(0, 5), 2)], 1, "separated")
	_computed(zero, Vector2(10, 0), [_reef(Vector2(-3, 4), 1)], 4, "separated")
	_computed(zero, Vector2(10, 0), [_reef(Vector2(13, 4), 1)], 4, "separated")
	_computed(zero, Vector2(10, 0), [_reef(Vector2(13, 4), 5)], 0, "tangent", 1, 0, 1)
	_computed(zero, Vector2(10, 0), [_reef(Vector2(-3, 0), 1)], 2, "separated")
	_computed(zero, Vector2(10, 0), [_reef(Vector2(13, 0), 1)], 2, "separated")
	_computed(zero, Vector2(10, 0), [_reef(zero, 2)], -2, "penetrating", 1, 1)
	_computed(zero, Vector2(10, 0), [_reef(Vector2(10, 0), 2)], -2, "penetrating", 1, 1)
	_computed(zero, Vector2(10, 0), [_reef(Vector2(5, 0), 20)], -20, "penetrating", 1, 1)
	_computed(zero, Vector2(10, 0), [_reef(Vector2(5, 0), 1)], -1, "penetrating", 1, 1)
	_computed(zero, Vector2(10, 0), [_reef(Vector2(5, 0))], 0, "tangent", 1, 0, 1)
	_computed(zero, Vector2(10, 0), [_reef(Vector2(5, 3))], 3, "separated")
	# Stored binary32 neighbours, then binary64 radius neighbours: never epsilon snap.
	for sign_value: int in [-1, 1]:
		var gap: float = float(sign_value) / 1048576.0
		var view: Dictionary = _computed(zero, Vector2(10, 0), [_reef(Vector2(5, 1 + gap), 1)], gap,
			"separated" if gap > 0 else "penetrating", 1, 1 if gap < 0 else 0)
		_check(view.text.contains("+<0.1 m（正值低于显示分辨率）" if gap > 0 else "-<0.1 m（负值低于显示分辨率）"), "small value sign visible")
		gap = float(sign_value) / 4503599627370496.0
		_computed(zero, Vector2(10, 0), [_reef(Vector2(5, 1), 1 - gap)], gap,
			"separated" if gap > 0 else "penetrating", 1, 1 if gap < 0 else 0)
	var tiny: Vector2 = Vector2(1e-30, 0)
	_computed(zero, tiny, [_reef(tiny, 1e-31)], -1e-31, "penetrating", 1, 1)
	_computed(zero, tiny, [_reef(Vector2(0, tiny.x))], float(tiny.x), "separated")
	var smallest: Vector2 = Vector2(1e-45, 0)
	_check(smallest != zero, "official Vector2 retains chosen subnormal")
	_computed(zero, smallest, [_reef(smallest)], 0, "tangent", 1, 0, 1)
	_computed(zero, Vector2(10, 0), [{"position": Vector2(5, 0)}], 0, "tangent", 1, 0, 1, 0, "公开礁")
	var reefs: Array = [{"kind": "current"}, _reef(Vector2(4, 0), 1, "先礁"), _reef(Vector2(6, 2), 2), _reef(Vector2(7, 0), 1, "后礁")]
	_computed(zero, Vector2(10, 0), reefs, -1, "penetrating", 3, 2, 1, 1, "先礁")
	var late: Array = []
	for index: int in range(12):
		late.append({"kind": "current"})
	late.append(_reef(Vector2(5, 0), 3))
	_computed(zero, Vector2(10, 0), late, -3, "penetrating", 1, 1, 0, 12)
	# Exact integer translation and quarter rotation preserve the stored geometry.
	_computed(Vector2(32, -64), Vector2(42, -64), [_reef(Vector2(37, -61), 2)], 1, "separated")
	_computed(Vector2(64, 32), Vector2(64, 42), [_reef(Vector2(61, 37), 2)], 1, "separated")
	_guards()
	_isolation()
	print("PASS stage73_navigation_clearance checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _guards() -> void:
	var selected: Dictionary = {"active": true, "point": Vector2(10, 0)}
	var public: Dictionary = {"position": Vector2.ZERO, "hazards": []}
	for invalid: Variant in [null, [], 3, true, {}, {"active": 1}, {"active": false, "point": Vector2(INF, 0)}]:
		_state(null, invalid, "unavailable", "selection")
	for invalid: Variant in [null, [], 3, true, {}, {"position": true}, {"position": Vector2(NAN, 0)}, {"position": Vector2(INF, 0)}]:
		_state(invalid, selected, "unavailable", "input")
	for invalid: Variant in [null, [], true, Vector2(NAN, 0), Vector2(0, -INF)]:
		_state(public, {"active": true, "point": invalid}, "unavailable", "input")
	_state({"position": Vector2.ZERO}, selected, "unavailable", "hazards")
	for invalid: Variant in [null, {}, 1, true, PackedVector2Array()]:
		_state({"position": Vector2.ZERO, "hazards": invalid}, selected, "unavailable", "hazards")
	var malformed: Array = [null, true, [], 1, {"kind": false}, {"kind": 3}, {"kind": &"reef"}, {},
		_reef(Vector2.ZERO, true), _reef(Vector2.ZERO, "1"), _reef(Vector2.ZERO, -1),
		_reef(Vector2.ZERO, INF), _reef(Vector2.ZERO, NAN), _reef(Vector2.ZERO, -INF),
		_reef(Vector2.ZERO, 1, true), _reef(Vector2.ZERO, 1, null),
		_reef(Vector2(INF, 0)), _reef(Vector2(NAN, 0)), {"position": [1, 2]}, {"position": true}]
	for invalid: Variant in malformed:
		_state({"position": Vector2.ZERO, "hazards": [_reef(Vector2(1, 1)), invalid]}, selected, "unavailable", "hazard")
	var late: Array = []
	for index: int in range(10):
		late.append({"kind": "current"})
	late.append(_reef(Vector2.ZERO, -1))
	_state({"position": Vector2.ZERO, "hazards": late}, selected, "unavailable", "hazard")
	_state(public, selected, "no_reefs")
	_state({"position": Vector2.ZERO, "hazards": [{"kind": "current"}, {"kind": "wind"}]}, selected, "no_reefs")
	var coincident: Dictionary = {"active": true, "point": Vector2.ZERO}
	_state(public, coincident, "coincident")
	_state({"position": Vector2.ZERO, "hazards": [_reef(Vector2(3, 0), 1)]}, coincident, "coincident")
	_state({"position": Vector2.ZERO}, coincident, "unavailable", "hazards")
	_state({"position": Vector2.ZERO, "hazards": [null]}, coincident, "unavailable", "hazard")
	# Finite binary32 operands whose Vector2 subtraction overflows are guarded.
	_state({"position": Vector2(-3e38, 0), "hazards": []}, {"active": true, "point": Vector2(3e38, 0)}, "unavailable", "arithmetic")
	_state({"position": Vector2(-3e38, 0), "hazards": [_reef(Vector2(3e38, 0))]}, {"active": true, "point": Vector2(-3e38, 1)}, "unavailable", "arithmetic")
	_computed(Vector2.ZERO, Vector2(1e30, 0), [_reef(Vector2(5e29, 3))], 3, "separated")
	_computed(Vector2.ZERO, Vector2(10, 0), [_reef(Vector2(5, 0), 1e308)], -1e308, "penetrating", 1, 1)


func _isolation() -> void:
	var public: Dictionary = {"position": Vector2.ZERO, "hazards": [_reef(Vector2(5, 3), 2)]}
	var selected: Dictionary = {"active": true, "point": Vector2(10, 0)}
	var first: Dictionary = Clearance.project(public, selected)
	var expected: Dictionary = first.duplicate(true)
	first.clear()
	_check(Clearance.project(public, selected) == expected, "returned dictionary cannot poison next result")
	public["cargo_position"] = Vector2(INF, NAN)
	public["sonar_targets"] = [false, {"private": true}]
	public["velocity"] = null
	public["heading"] = NAN
	public["environmental_flow"] = {"secret": [1, 2]}
	public["campaign_resources"] = false
	selected["unrelated"] = {"items": [1, 2]}
	_check(Clearance.project(public, selected) == expected, "hidden cargo and unrelated fields never consumed")
	var before: PackedByteArray = var_to_bytes([public, selected])
	_state(public, {}, "unavailable", "selection")
	_state({"position": Vector2.ZERO, "hazards": []}, selected, "no_reefs")
	_state(public, {"active": true, "point": Vector2.ZERO}, "coincident")
	_check(Clearance.project(public, selected) == expected, "computed data restored deterministically after all states")
	_check(var_to_bytes([public, selected]) == before, "all projections preserve nested input bytes")
	public.hazards[0].name = "后改名"
	_check(expected.limiting_name == "试验礁", "earlier output isolated from later input mutation")
