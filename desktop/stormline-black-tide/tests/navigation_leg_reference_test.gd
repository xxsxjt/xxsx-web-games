extends "res://tests/public_navigation_test.gd"
## Explicitly execute the entire retained public-navigation rule entry first.

func _init() -> void:
	super._init()
	var retained: int = checks
	_cardinals_and_transforms()
	_invalid_and_isolation()
	print("Stormline navigation leg reference: %d checks, %d failures; includes %d retained public navigation checks; synthetic analytic fixtures." % [checks, failures, retained])
	quit(0 if failures == 0 else 1)


func _expect(origin: Vector2, target: Vector2, position: Vector2, along: float, cross: float, length_m: float, bearing: float, bounds: String) -> void:
	var got: Dictionary = Nav.leg_geometry(origin, target, position)
	_check(got.available, "analytic geometry is available")
	if not got.available:
		return
	_check(absf(got.along_m - along) < 0.0001, "independent signed along distance")
	_check(absf(got.cross_m - cross) < 0.0001, "independent signed right cross distance")
	_check(absf(got.length_m - length_m) < 0.0001, "independent segment length")
	_check(absf(got.bearing_degrees - bearing) < 0.0001, "north-zero clockwise heading")
	_check(got.bounds == bounds, "unclamped along-line bounds")
	_check(got.side == ("right" if cross > 0 else ("left" if cross < 0 else "on")), "signed side")
	_check(got.origin == origin and got.target == target and got.position == position, "copied endpoints and sample")


func _cardinals_and_transforms() -> void:
	# Rows: target, P, expected a/c/L/heading. Expected scalars are analytic.
	for row: Array in [
		[Vector2(0, -10), Vector2(3, -4), 4.0, 3.0, 10.0, 0.0],
		[Vector2(10, 0), Vector2(4, 3), 4.0, 3.0, 10.0, 90.0],
		[Vector2(0, 10), Vector2(-3, 4), 4.0, 3.0, 10.0, 180.0],
		[Vector2(-10, 0), Vector2(-4, -3), 4.0, 3.0, 10.0, 270.0],
		[Vector2(3, -4), Vector2(2.8, -0.4), 2.0, 2.0, 5.0, 36.869897645844],
		[Vector2(3, -4), Vector2(0.4, -2.2), 2.0, -1.0, 5.0, 36.869897645844]]:
		_expect(Vector2.ZERO, row[0], row[1], row[2], row[3], row[4], row[5], "within")
	_expect(Vector2.ZERO, Vector2(10, 0), Vector2(-4, 2), -4, 2, 10, 90, "behind")
	_expect(Vector2.ZERO, Vector2(10, 0), Vector2(14, -2), 14, -2, 10, 90, "beyond")
	_expect(Vector2.ZERO, Vector2(10, 0), Vector2(10, 10000), 10, 10000, 10, 90, "within")
	_expect(Vector2.ZERO, Vector2(10, 0), Vector2.ZERO, 0, 0, 10, 90, "within")
	_expect(Vector2.ZERO, Vector2(10, 0), Vector2(10, 0), 10, 0, 10, 90, "within")
	_expect(Vector2(7, -11), Vector2(10, -15), Vector2(9.8, -11.4), 2, 2, 5, 36.869897645844, "within")
	# A 90-degree clockwise rotation in east/south coordinates preserves a/c.
	_expect(Vector2.ZERO, Vector2(4, 3), Vector2(0.4, 2.8), 2, 2, 5, 126.869897645844, "within")
	_expect(Vector2(3, -4), Vector2.ZERO, Vector2(2.8, -0.4), 3, -2, 5, 216.869897645844, "within")
	for sign: float in [-1.0, 1.0]:
		var tiny: Dictionary = Nav.leg_geometry(Vector2.ZERO, Vector2(10, 0), Vector2(1, sign * 0.000001))
		_check(tiny.available and tiny.cross_m != 0 and tiny.text.contains("<0.1m") and not tiny.text.contains("在线"), "subprecision offset retains direction and never reports exact line")
		var back: Dictionary = Nav.leg_geometry(Vector2.ZERO, Vector2(10, 0), Vector2(-0.000001, sign))
		_check(back.text.contains("-<0.1") and back.text.contains("起点后方"), "subprecision negative along retains behind state")
	var tiny_leg: Dictionary = Nav.leg_geometry(Vector2.ZERO, Vector2(0.00001, 0), Vector2.ZERO)
	_check(tiny_leg.available and tiny_leg.text.contains("/ <0.1m"), "small nonzero segment is not coincident")
	var north: Dictionary = Nav.leg_geometry(Vector2.ZERO, Vector2(-0.00001, -10), Vector2.ZERO)
	_check(north.available and north.bearing_degrees > 359.9 and north.text.contains("000°") and not north.text.contains("360°"), "display heading wraps after rounding")


func _invalid_and_isolation() -> void:
	for invalid: Variant in [null, true, 0, 1.5, "point", [], {}, Vector2i.ZERO, Vector3.ZERO, Vector2(INF, 0), Vector2(0, -INF), Vector2(NAN, 0)]:
		for slot in range(3):
			var args: Array = [Vector2.ZERO, Vector2(10, 0), Vector2(2, 3)]
			args[slot] = invalid
			_rejected(Nav.leg_geometry(args[0], args[1], args[2]), "wrong/missing/nonfinite endpoint or position")
	_rejected(Nav.leg_geometry(Vector2.ONE, Vector2.ONE, Vector2.ZERO), "coincident endpoints")
	# Vector2 arithmetic uses real_t; each input is finite, subtraction/length/dot can overflow.
	for row: Array in [
		[Vector2(-3e38, 0), Vector2(3e38, 0), Vector2.ZERO],
		[Vector2.ZERO, Vector2(1e20, 1e20), Vector2.ZERO],
		[Vector2(-3e38, 0), Vector2(-3e38, 1), Vector2(3e38, 0)],
		[Vector2.ZERO, Vector2.ONE, Vector2(3e38, 3e38)]]:
		_check(Nav.is_point(row[0]) and Nav.is_point(row[1]) and Nav.is_point(row[2]), "overflow fixtures have finite inputs")
		_rejected(Nav.leg_geometry(row[0], row[1], row[2]), "finite input arithmetic overflow")
	var public := {"position": Vector2(1, 2), "harbor": Vector2(11, 2), "beacon": Vector2(9, 8),
		"tide_survey": {"stations": [Vector2(8, 5), Vector2(12, 6)], "completed": 0},
		"cargo_position": Vector2(-999, 999), "target": Vector2(800, 900), "environment_flow": Vector2(INF, NAN)}
	var before: Dictionary = public.duplicate(true)
	var anchor: Dictionary = Nav.leg_anchor(public, "harbor", 0)
	var kept: Dictionary = anchor.duplicate(true)
	var result: Dictionary = Nav.project_leg(public, anchor, "harbor", 0)
	_check(anchor == {"origin": Vector2(1, 2), "target": Vector2(11, 2), "route_id": "harbor", "index": 0}, "anchor contains only copied public endpoints and identity")
	_check(result.available and public == before and anchor == kept, "pure projection preserves all input bytes/values")
	result.origin = Vector2(-10, -20)
	result.target = Vector2.ZERO
	result["extra"] = {"nested": [1, 2]}
	_check(anchor == kept and public == before and Nav.project_leg(public, anchor, "harbor", 0).origin == before.position, "returned projection has no aliases into inputs")
	anchor.target = Vector2(-1, 0)
	_check(public == before and kept.target == before.harbor, "returned anchor and caller copy are isolated")
	anchor = kept.duplicate(true)
	public.position = null
	_rejected(Nav.project_leg(public, anchor, "harbor", 0), "temporary invalid position has no stale numbers")
	_check(anchor == kept and Nav.project(public, "harbor", 0).active, "invalid ship position retains anchor and original public target")
	public = before.duplicate(true)
	for field: String in ["harbor", "position"]:
		var missing: Dictionary = public.duplicate(true)
		missing.erase(field)
		_check(Nav.leg_anchor(missing, "harbor", 0).is_empty(), "missing anchor field cannot invent origin or target")
	for choice: Array in [["search", 0], ["harbor", 1], ["harbor", -1]]:
		_rejected(Nav.project_leg(public, kept, choice[0], choice[1]), "identity/index mismatch")
	public.harbor += Vector2(1, 0)
	_rejected(Nav.project_leg(public, kept, "harbor", 0), "target coordinates changed")
	public.erase("harbor")
	_rejected(Nav.project_leg(public, kept, "harbor", 0), "target unavailable")
	public = before.duplicate(true)
	var tide: Dictionary = Nav.leg_anchor(public, "tide-0", 0)
	public.tide_survey.completed = 1
	_rejected(Nav.project_leg(public, tide, "tide-0", 0), "current tide station never retargets automatically")
	for malformed: Dictionary in [{}, {"route_id": 2}, {"route_id": "harbor", "index": "0"}, {"route_id": "harbor", "index": 0, "origin": null, "target": Vector2.ZERO}]:
		_rejected(Nav.project_leg(public, malformed, "harbor", 0), "malformed anchor")
	_check(Nav.leg_anchor({"position": Vector2.ZERO, "harbor": Vector2.ZERO}, "harbor", 0).is_empty(), "coincident selected point has no fake zero leg")


func _rejected(result: Dictionary, label: String) -> void:
	_check(not result.available and result.has("reason") and not String(result.text).is_empty(), label + " explicit neutral status")
	for field: String in ["origin", "target", "position", "along_m", "cross_m", "length_m", "bearing_degrees", "side", "bounds"]:
		_check(not result.has(field), label + " hides stale " + field)
