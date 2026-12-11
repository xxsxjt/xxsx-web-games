extends SceneTree
## Independent scalar boundary oracle; never calls the production private helper.
const Motion = preload("res://src/navigation_motion.gd")
const AVAILABLE_KEYS: Array[String] = ["state", "available", "distance_m", "angle_radians",
	"angle_degrees", "bow", "toward_mps", "transverse_mps", "bow_text",
	"toward_text", "transverse_text", "text"]
const NUMBER_KEYS: Array[String] = ["distance_m", "angle_radians", "angle_degrees",
	"toward_mps", "transverse_mps"]
const SELECTION: Dictionary = {"state": "unavailable", "available": false,
	"reason": "selection", "text": "相对运动不可用 · 请选公开航点"}
const INPUT: Dictionary = {"state": "unavailable", "available": false,
	"reason": "input", "text": "相对运动不可用 · 等待有效公开快照"}
const ARITHMETIC: Dictionary = {"state": "unavailable", "available": false,
	"reason": "arithmetic", "text": "相对运动不可用 · 几何无效"}
const COINCIDENT: Dictionary = {"state": "coincident", "available": false,
	"text": "与航点同点 · 无径向／船首角／速度投影"}
var _checks: int = 0
var _failures: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL stage72 motion: " + note)


func _scalar(bits: int) -> float:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(8)
	bytes.encode_s64(0, bits)
	return bytes.decode_double(0)


func _bits(value: float) -> int:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(8)
	bytes.encode_double(0, value)
	return bytes.decode_s64(0)


func _public(heading: float = 0.0) -> Dictionary:
	return {"position": Vector2.ZERO, "velocity": Vector2(3, -4),
		"heading": heading, "unrelated": {"items": [1, 2]}}


func _selected(point: Vector2 = Vector2(0, -8)) -> Dictionary:
	return {"active": true, "point": point, "unrelated": {"items": [3, 4]}}


func _expect_axis(heading: float, point: Vector2, angle: float, bow: String,
		bow_text: String, toward: float, transverse: float, speed_text: String,
		note: String) -> void:
	var public: Dictionary = _public(heading)
	var selected: Dictionary = _selected(point)
	var public_before: PackedByteArray = var_to_bytes(public)
	var selected_before: PackedByteArray = var_to_bytes(selected)
	var got: Dictionary = Motion.project(public, selected)
	var keys: Array = got.keys()
	var expected_keys: Array = AVAILABLE_KEYS.duplicate()
	keys.sort()
	expected_keys.sort()
	_check(keys == expected_keys, note + " exact available schema")
	_check(got.get("state") == "available" and got.get("available") == true,
		note + " available state")
	if keys != expected_keys:
		return
	var typed: bool = got.state is String and got.available is bool
	for field: String in NUMBER_KEYS:
		typed = typed and got[field] is float
	for field: String in ["bow", "bow_text", "toward_text", "transverse_text", "text"]:
		typed = typed and got[field] is String
	_check(typed, note + " exact value types")
	_check(got.angle_radians >= -PI and got.angle_radians < PI, note + " strict canonical bounds")
	_check(got.angle_radians == angle, note + " exact scalar axial angle")
	_check(got.bow == bow, note + " exact directional decision")
	# Tolerance applies only to degree conversion, never bounds, zero, or direction.
	_check(absf(float(got.angle_degrees) - angle * (180.0 / PI)) <= 2.0e-12
		and signf(float(got.angle_degrees)) == signf(angle), note + " degree magnitude and sign")
	_check(got.distance_m == 8.0 and got.toward_mps == toward
		and got.transverse_mps == transverse, note + " exact axial range and projections")
	_check(got.bow_text == bow_text and got.text == "船首相对：%s\n当前快照投影 · %s" % [bow_text, speed_text]
		and got.toward_text + " · " + got.transverse_text == speed_text, note + " unchanged visible text")
	_check(var_to_bytes(public) == public_before and var_to_bytes(selected) == selected_before,
		note + " byte-exact input immutability")


func _expect_north(heading: float, angle: float, bow: String, bow_text: String, note: String) -> void:
	# Axial 0/8 and 3/-4 components are exact for both binary32 and binary64 Vector2.
	_expect_axis(heading, Vector2(0, -8), angle, bow, bow_text, 4.0, 3.0,
		"朝点 4.0 m/s · 横向右 3.0 m/s", note)


func _boundaries() -> void:
	# Adjacent IEEE-754 binary64 payloads, constructed without angle arithmetic.
	var pi_before: float = _scalar(0x400921fb54442d17)
	var pi_after: float = _scalar(0x400921fb54442d19)
	var tau_before: float = _scalar(0x401921fb54442d17)
	var tau_after: float = _scalar(0x401921fb54442d19)
	var tau_ulp: float = 8.881784197001252e-16
	_check(_bits(PI) == 0x400921fb54442d18 and _bits(TAU) == 0x401921fb54442d18,
		"engine scalar constants match binary64 boundary fixtures")
	var cases: Array = [
		[pi_before, -pi_before, "left", "左 180.0°", "+PI predecessor"],
		[PI, -PI, "astern", "正后方", "+PI exact"],
		[pi_after, pi_before, "right", "右 180.0°", "+PI successor"],
		[-pi_after, -pi_before, "left", "左 180.0°", "-PI predecessor"],
		[-PI, -PI, "astern", "正后方", "-PI exact"],
		[-pi_before, pi_before, "right", "右 180.0°", "-PI successor"],
		[tau_before, tau_ulp, "right", "右 <0.1°", "+TAU predecessor"],
		[TAU, 0.0, "ahead", "船首方向", "+TAU exact"],
		[tau_after, -tau_ulp, "left", "左 <0.1°", "+TAU successor"],
		[-tau_after, tau_ulp, "right", "右 <0.1°", "-TAU predecessor"],
		[-TAU, 0.0, "ahead", "船首方向", "-TAU exact"],
		[-tau_before, -tau_ulp, "left", "左 <0.1°", "-TAU successor"],
	]
	for row: Array in cases:
		_expect_north(float(row[0]), float(row[1]), String(row[2]), String(row[3]), String(row[4]))
	var negative_zero: float = _scalar(1 << 63)
	_check(_bits(negative_zero) == (1 << 63) and _bits(0.0) == 0, "signed zero fixtures remain distinct")
	_expect_north(0.0, 0.0, "ahead", "船首方向", "positive zero")
	_expect_north(negative_zero, 0.0, "ahead", "船首方向", "negative zero")
	for tiny: float in [_scalar(1), 1.0e-300, 1.0e-20]:
		_check(tiny > 0.0 and is_finite(tiny), "nonzero finite tiny scalar fixture")
		_expect_north(tiny, -tiny, "left", "左 <0.1°", "positive tiny heading")
		_expect_north(-tiny, tiny, "right", "右 <0.1°", "negative tiny heading")
	# Exercise the second fold on each side, independently of heading reduction.
	_expect_axis(PI, Vector2(8, 0), -PI / 2.0, "left", "左 90.0°", 3.0, -4.0,
		"朝点 3.0 m/s · 横向左 4.0 m/s", "east bearing minus negative half-turn")
	_expect_axis(-PI, Vector2(-8, 0), PI / 2.0, "right", "右 90.0°", -3.0, 4.0,
		"离点 3.0 m/s · 横向右 4.0 m/s", "west bearing minus negative half-turn")
	_expect_axis(0.0, Vector2(0, 8), -PI, "astern", "正后方", -4.0, -3.0,
		"离点 4.0 m/s · 横向左 3.0 m/s", "south exact half-turn")
	# Nearby geometric bearings use a binary32-exact component, not binary64 ULPs.
	for side: float in [-1.0, 1.0]:
		var point: Vector2 = Vector2(side * 5.960464477539063e-8, 1.0)
		var got: Dictionary = Motion.project(_public(), _selected(point))
		var separation: float = atan(absf(float(point.x)) / float(point.y))
		_check(got.bow == ("right" if side > 0.0 else "left")
			and got.angle_radians != -PI and got.angle_radians != 0.0,
			"stored Vector2 components keep near-astern side")
		_check(absf(absf(float(got.angle_radians)) - (PI - separation)) < 1.0e-14,
			"near-astern magnitude uses actual component precision")


func _huge_headings() -> void:
	# Independent exact integer residues: binary64 TAU = 884279719003555 / 2^47.
	# For H=2^1023 and H=(2^53-1)*2^971, compute (H*2^47) modulo
	# 884279719003555 with integer long division; these literals are axial angles.
	_expect_north(_scalar(0x7fe0000000000000), 1.209368884322835, "right", "右 69.3°", "huge positive 0x7fe0000000000000")
	_expect_north(-_scalar(0x7fe0000000000000), -1.209368884322835, "left", "左 69.3°", "huge negative 0x7fe0000000000000")
	_expect_north(_scalar(0x7fefffffffffffff), -0.5806531521201137, "left", "左 33.3°", "huge positive 0x7fefffffffffffff")
	_expect_north(-_scalar(0x7fefffffffffffff), 0.5806531521201137, "right", "右 33.3°", "huge negative 0x7fefffffffffffff")
	# Scaling the binary64 divisor by an exact power of two has zero residue.
	var huge_multiple: float = TAU * pow(2.0, 900.0)
	_check(is_finite(huge_multiple) and huge_multiple > 1.0e270, "finite huge exact-multiple fixture")
	_expect_north(huge_multiple, 0.0, "ahead", "船首方向", "huge positive exact multiple")
	_expect_north(-huge_multiple, 0.0, "ahead", "船首方向", "huge negative exact multiple")


func _guards_and_recovery() -> void:
	var malformed: Dictionary = {"position": Vector2.ZERO, "velocity": Vector2(INF, 0), "heading": NAN}
	for selected: Variant in [null, [], {}, {"active": 1, "point": Vector2.ZERO},
			{"active": false, "point": Vector2(INF, 0)}]:
		var before: PackedByteArray = var_to_bytes(selected)
		_check(Motion.project(malformed, selected) == SELECTION, "selection rejection precedes malformed fields")
		_check(var_to_bytes(selected) == before, "rejected selection unchanged")
	_check(Motion.project(null, {"active": false}) == SELECTION, "inactive selection precedes non-dictionary public")
	_check(Motion.project(null, _selected()) == INPUT, "active selection exposes invalid public")
	_check(Motion.project(_public(), {"active": true, "point": null}) == INPUT, "active invalid point is input reason")
	for field: String in ["position", "velocity", "heading"]:
		var bad: Dictionary = _public()
		bad[field] = Vector2i.ZERO if field == "position" else (Vector2(NAN, 0) if field == "velocity" else true)
		var before: PackedByteArray = var_to_bytes(bad)
		_check(Motion.project(bad, _selected(Vector2.ZERO)) == INPUT, field + " validation precedes coincidence")
		_check(var_to_bytes(bad) == before, "malformed public unchanged")
	# Choose finite components according to the build's actual Vector2 precision.
	var binary32: bool = Vector2(16777217.0, 0).x == 16777216.0
	var limit: float = 3.0e38 if binary32 else 1.6e308
	var overflowing: Dictionary = _public()
	overflowing.position = Vector2(limit, 0)
	_check(overflowing.position.is_finite(), "overflow fixture input remains finite")
	_check(Motion.project(overflowing, _selected(Vector2(-limit, 0))) == ARITHMETIC,
		"finite component subtraction retains arithmetic reason")
	var public: Dictionary = _public()
	var selected: Dictionary = _selected()
	var public_before: PackedByteArray = var_to_bytes(public)
	var selected_before: PackedByteArray = var_to_bytes(selected)
	var expected: Dictionary = {"state": "available", "available": true, "distance_m": 8.0,
		"angle_radians": 0.0, "angle_degrees": 0.0, "bow": "ahead",
		"toward_mps": 4.0, "transverse_mps": 3.0, "bow_text": "船首方向",
		"toward_text": "朝点 4.0 m/s", "transverse_text": "横向右 3.0 m/s",
		"text": "船首相对：船首方向\n当前快照投影 · 朝点 4.0 m/s · 横向右 3.0 m/s"}
	var first: Dictionary = Motion.project(public, selected)
	var unavailable: Dictionary = Motion.project(malformed, selected)
	var coincident: Dictionary = Motion.project(public, _selected(Vector2.ZERO))
	var recovered: Dictionary = Motion.project(public, selected)
	_check(first == expected and recovered == expected, "available recovers deterministically across state changes")
	_check(unavailable == INPUT, "interleaved unavailable has exact reason and no projection fields")
	_check(coincident == COINCIDENT, "valid coincidence omits every numeric field and reason")
	first.text = "mutated"
	first.reason = "injected"
	first.angle_radians = 99.0
	unavailable.distance_m = 123.0
	coincident.reason = "injected"
	_check(recovered == expected, "earlier result mutation cannot alias recovered dictionary")
	_check(Motion.project(malformed, selected) == INPUT, "unavailable result mutation never leaves stale fields")
	_check(Motion.project(_public(1.0e300), _selected(Vector2.ZERO)) == COINCIDENT,
		"valid huge-heading coincidence retains exact schema and text")
	recovered.clear()
	_check(Motion.project(public, selected) == expected, "fresh result independent after previous dictionary cleared")
	_check(var_to_bytes(public) == public_before and var_to_bytes(selected) == selected_before,
		"interleaved calls preserve both deep inputs")


func _run() -> void:
	_boundaries()
	_huge_headings()
	_guards_and_recovery()
	print("Stormline stage72 navigation motion stability: %d checks, %d failures" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)

