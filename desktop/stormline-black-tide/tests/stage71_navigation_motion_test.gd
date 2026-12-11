extends SceneTree
const Motion = preload("res://src/navigation_motion.gd")
var _checks: int = 0
var _failures: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL stage71 motion: " + note)


func _public() -> Dictionary:
	return {"position": Vector2.ZERO, "heading": 0.0, "velocity": Vector2(3, -4), "unrelated": {"items": [1, 2]}}


func _selected(point: Vector2 = Vector2(0, -10)) -> Dictionary:
	return {"active": true, "point": point, "unrelated": {"items": [3, 4]}}


func _neutral(result: Dictionary, state: String) -> void:
	_check(result.state == state and not result.available and not String(result.text).is_empty(), "explicit neutral " + state)
	for field: String in ["angle_radians", "angle_degrees", "distance_m", "toward_mps", "transverse_mps", "bow", "bow_text", "toward_text", "transverse_text"]:
		_check(not result.has(field), "neutral omits stale " + field)


func _geometry(public: Dictionary, selected: Dictionary) -> void:
	var before: Dictionary = public.duplicate(true)
	var choice: Dictionary = selected.duplicate(true)
	var got: Dictionary = Motion.project(public, selected)
	# Independent scalar geometry; no production helper, normalizer or formatter.
	var dx: float = float(selected.point.x) - float(public.position.x)
	var dy: float = float(selected.point.y) - float(public.position.y)
	var length: float = sqrt(dx * dx + dy * dy)
	var toward: float = (float(public.velocity.x) * dx + float(public.velocity.y) * dy) / length
	var transverse: float = (-float(public.velocity.x) * dy + float(public.velocity.y) * dx) / length
	var angle: float = fposmod(atan2(dy, dx) + PI / 2.0 - fposmod(float(public.heading), TAU) + PI, TAU) - PI
	_check(got.state == "available" and got.available, "valid active public geometry")
	if not got.available:
		return
	_check(absf(float(got.distance_m) - length) < maxf(1.0e-35, length * 1.0e-6), "independent range")
	_check(absf(float(got.angle_radians) - angle) < 1.0e-6, "independent shortest bow angle")
	_check(float(got.angle_radians) >= -PI and float(got.angle_radians) < PI, "canonical [-PI, PI)")
	_check(absf(float(got.angle_degrees) - rad_to_deg(angle)) < 0.0001, "radians and degrees agree")
	_check(absf(float(got.toward_mps) - toward) < maxf(1.0e-10, absf(toward) * 1.0e-6), "independent signed toward projection")
	_check(absf(float(got.transverse_mps) - transverse) < maxf(1.0e-10, absf(transverse) * 1.0e-6), "independent signed transverse projection")
	_check(String(got.text).contains("当前快照投影") and String(got.toward_text).ends_with(" m/s") and String(got.transverse_text).ends_with(" m/s"), "snapshot label and speed units")
	_check(not String(got.text).contains("-0.0"), "no negative zero")
	_check(public == before and selected == choice, "both inputs deeply unchanged")
	_check(Motion.project(public, selected) == got, "identical projection is deterministic")
	var isolated: Dictionary = Motion.project(public, selected)
	got.toward_mps = 999
	got.text = "changed"
	_check(Motion.project(public, selected) == isolated and public == before and selected == choice, "returned dictionaries independent across calls")


func _run() -> void:
	for target: Vector2 in [Vector2(0, -10), Vector2(10, 0), Vector2(0, 10), Vector2(-10, 0), Vector2(7, -7), Vector2(7, 7), Vector2(-7, 7), Vector2(-7, -7)]:
		for heading: float in [0.0, PI / 2.0, -PI / 2.0, PI, TAU * 3.0 + 0.2, -TAU * 4.0 - 0.7]:
			for velocity: Vector2 in [Vector2.ZERO, Vector2(0, -4), Vector2(0, 4), Vector2(3, 0), Vector2(-3, 0), Vector2(3, -4), Vector2(-2, 5)]:
				_geometry({"position": Vector2.ZERO, "heading": heading, "velocity": velocity}, _selected(target))
	for distance: float in [7.0, 0.001, 1.0e-12, 1.0e-30]:
		_geometry(_public(), _selected(Vector2(0, -distance)))
	_geometry({"position": Vector2(12.5, -33.25), "heading": 1.8, "velocity": Vector2(-1.25, 2.5)}, _selected(Vector2(15.5, -37.25)))
	for side: float in [-1.0, 1.0]:
		var near_astern: Dictionary = Motion.project(_public(), _selected(Vector2(side * 1.0e-7, 1)))
		_check(near_astern.bow == ("right" if side > 0.0 else "left") and near_astern.bow_text != "正后方", "near half-turn retains its actual side without angular epsilon")
	var public: Dictionary = _public()
	for heading: float in [-1.0e-12, 1.0e-12, -1.0e-20, 1.0e-20]:
		public.heading = heading
		var tiny_heading: Dictionary = Motion.project(public, _selected())
		_check(tiny_heading.angle_radians == -heading and tiny_heading.bow == ("right" if heading < 0.0 else "left") and String(tiny_heading.bow_text).contains("<0.1"), "tiny signed heading is never normalized to zero")
	public.heading = 0.0
	public.velocity = Vector2.ZERO
	var still: Dictionary = Motion.project(public, _selected(Vector2(10, 0)))
	_check(still.bow == "right" and still.angle_degrees == 90.0 and still.toward_mps == 0.0 and still.transverse_mps == 0.0, "stationary bow direction remains valid")
	public.velocity = Vector2(0, 4)
	var aligned: Dictionary = Motion.project(public, _selected())
	_check(aligned.bow == "ahead" and aligned.toward_mps < 0.0 and String(aligned.text).contains("离点"), "bow alignment does not imply motion toward point")
	for heading: float in [0.0, TAU, -TAU]:
		public.heading = heading
		var astern: Dictionary = Motion.project(public, _selected(Vector2(0, 1)))
		_check(astern.bow == "astern" and astern.angle_radians == -PI and astern.bow_text == "正后方", "exact half-turn is neutral directly astern")
	for side: float in [-1.0, 1.0]:
		public.heading = 0.0
		public.velocity = Vector2(side * 0.0002, side * -0.0003)
		var tiny: Dictionary = Motion.project(public, _selected(Vector2(side * 1.0e-7, -1)))
		_check(tiny.bow == ("right" if side > 0.0 else "left") and absf(float(tiny.angle_degrees)) > 0.0 and String(tiny.bow_text).contains("<0.1"), "subprecision angle keeps side")
		_check(String(tiny.toward_text).begins_with("朝点" if side > 0.0 else "离点") and String(tiny.transverse_text).begins_with("横向右" if side > 0.0 else "横向左"), "subprecision velocities retain both directions")
		_check(String(tiny.toward_text).contains("<0.1 m/s") and String(tiny.transverse_text).contains("<0.1 m/s") and not String(tiny.text).contains("0.0"), "nonzero subprecision is never rounded zero")
	_neutral(Motion.project(_public(), _selected(Vector2.ZERO)), "coincident")
	for bad: Variant in [null, false, true, 1, 0.0, "public", [], Vector2.ZERO]:
		_neutral(Motion.project(bad, _selected()), "unavailable")
		_neutral(Motion.project(_public(), bad), "unavailable")
	for field: String in ["position", "heading", "velocity"]:
		var missing: Dictionary = _public()
		missing.erase(field)
		_neutral(Motion.project(missing, _selected()), "unavailable")
		for bad: Variant in [null, true, false, "0", [], {}, NAN, INF, -INF, Vector2i.ZERO, Vector2(INF, 0), Vector2(0, NAN)]:
			var broken: Dictionary = _public()
			broken[field] = bad
			_neutral(Motion.project(broken, _selected()), "unavailable")
	for field: String in ["position", "velocity"]:
		for bad: Variant in [0, 0.0, 1, -1]:
			var broken: Dictionary = _public()
			broken[field] = bad
			_neutral(Motion.project(broken, _selected()), "unavailable")
	for field: String in ["active", "point"]:
		var missing: Dictionary = _selected()
		missing.erase(field)
		_neutral(Motion.project(_public(), missing), "unavailable")
		for bad: Variant in [null, 1, 0.0, "true", [], {}, Vector2i.ZERO, Vector2(INF, 0), Vector2(0, NAN)]:
			var broken: Dictionary = _selected()
			broken[field] = bad
			_neutral(Motion.project(_public(), broken), "unavailable")
	var inactive: Dictionary = _selected()
	inactive.active = false
	inactive.toward_mps = 12
	_neutral(Motion.project(_public(), inactive), "unavailable")
	public = _public()
	public.position = Vector2(-3.0e38, 0)
	_neutral(Motion.project(public, _selected(Vector2(3.0e38, -1))), "unavailable")
	public = _public()
	public.velocity = Vector2(3.0e38, 3.0e38)
	_neutral(Motion.project(public, _selected(Vector2(1, 1))), "unavailable")
	_neutral(Motion.project(public, _selected(Vector2(1, -1))), "unavailable")
	public = _public()
	public.heading = 1.0e308
	var huge_heading: Dictionary = Motion.project(public, _selected())
	_check(huge_heading.available and is_finite(float(huge_heading.angle_radians)), "finite huge heading normalized before angular conversion")
	public = _public()
	public["environment_current"] = Vector2(INF, NAN)
	public["cargo_position"] = null
	public["harbor"] = Vector2(900, 900)
	_check(Motion.project(public, _selected()) == Motion.project(_public(), _selected()), "unrelated fields never consulted")
	_neutral(Motion.project(public, {}), "unavailable")
	_geometry(_public(), _selected())
	print("PASS stage71_navigation_motion checks=%d failures=%d" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)
