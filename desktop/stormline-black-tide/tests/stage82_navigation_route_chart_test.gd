extends SceneTree
## Independent scalar projection oracles; all malformed/geometry fixtures synthetic.
const Chart = preload("res://src/navigation_route_chart.gd")
const Comparison = preload("res://src/navigation_route_comparison.gd")
var checks: int = 0
var failures: int = 0


func _init() -> void:
	_geometry()
	_boundaries()
	_invalid()
	_ownership()
	print("PASS stage82_navigation_route_chart checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL stage82 rules: " + note)


func _row(id: String, positions: Array, current: bool = false) -> Dictionary:
	var points: Array = []
	for i: int in range(positions.size()):
		points.append({"label": "同名点\n[b]海礁[/b]", "position": positions[i], "private": "discard"})
	return {"route_id": id, "route_label": "重名\n海线[b]", "current": current,
		"points": points, "distance_available": true, "distance_m": 10.0, "private": "discard"}


func _public(reefs: Variant = []) -> Dictionary:
	return {"position": Vector2.ZERO, "time": 12.0, "hazards": reefs, "private": "discard"}


func _world(rows: Variant, public: Dictionary = {}) -> Dictionary:
	return Chart.compose(_public() if public.is_empty() else public, {"available": true, "rows": rows, "private": "discard"})


func _reef(position: Vector2, radius: float) -> Dictionary:
	return {"kind": "reef", "name": "同名礁\n[draw]", "position": position, "radius": radius, "private": "discard"}


func _rejected(payload: Dictionary, note: String) -> void:
	_check(not payload.available and payload.rows.is_empty() and payload.reefs.is_empty() \
		and payload.points.is_empty() and payload.lines.is_empty() and payload.markers.is_empty(), "atomic rejection " + note)


func _near(actual: float, expected: float, note: String) -> void:
	_check(absf(actual - expected) <= 0.0002 * maxf(1.0, absf(expected)), note)


func _geometry() -> void:
	var route: Dictionary = _row("full", [Vector2(3, 0), Vector2(3, 4), Vector2(0, 4)])
	var nav: Dictionary = {"routes": [{"id": "full", "label": route.route_label, "points": route.points}], "route_id": "full"}
	var source: Dictionary = Chart.compose(_public(), Comparison.project(_public(), nav))
	_check(source.rows[0].distance_m == 10.0, "actual Stage81 3-4-3 complete candidate consumed")
	var frame: Dictionary = Chart.project(source, "full", Vector2(464, 284))
	_check(frame.available and frame.points.size() == 3 and frame.lines.size() == 3, "complete ship to first to final path")
	# Independent bounds [0,3]x[0,4], centered (1.5,2), minimum 40 m both axes.
	# Usable dimensions are 400x200: common scale min(10,5) = 5 px/m.
	_near(frame.scale_px_per_m, 5.0, "non-square independent uniform scale")
	_near(frame.ship.x, 224.5, "analytic ship east coordinate")
	_near(frame.ship.y, 132.0, "analytic ship north coordinate")
	_near(frame.points[0].x, 239.5, "east maps positive X")
	_near(frame.points[1].y, 152.0, "south maps positive Y")
	_near(frame.ruler_m, 20.0, "independent 1/2/5 metric ruler")
	_near(frame.ruler_px, 100.0, "independent ruler pixels")
	var cardinal: Dictionary = _world([_row("axes", [Vector2(0, -10), Vector2(10, -10)])])
	frame = Chart.project(cardinal, "axes", Vector2(464, 284))
	_near(frame.points[0].x, frame.ship.x, "north fixed X")
	_near(frame.points[0].y, frame.ship.y - 50.0, "north is -Y, no boat heading rotation")
	_near(frame.points[1].x, frame.ship.x + 50.0, "east +X same scalar")
	var public: Dictionary = _public([{"kind": "other"}, _reef(Vector2(50, -20), 30.0), _reef(Vector2(50, -20), 30.0), _reef(Vector2(-10, 0), 0.0)])
	source = _world([route], public)
	for size: Vector2 in [Vector2(960, 260), Vector2(300, 500), Vector2(1280, 360), Vector2(1440, 900)]:
		frame = Chart.project(source, "full", size)
		_check(frame.available and frame.reefs.size() == 3, "all original duplicate overlapping reef identities")
		# Independent scalar bounds [-10,80] x [-50,10], center (35,-20).
		var scale: float = minf((float(size.x) - 64.0) / 90.0, (float(size.y) - 84.0) / 60.0)
		_near(frame.scale_px_per_m, scale, "independent full-circle bound scale")
		_near(frame.ship.x, float(size.x) * 0.5 - 35.0 * scale, "independent centered X")
		_near(frame.ship.y, float(size.y) * 0.5 + 20.0 * scale, "independent centered Y")
		for i: int in range(frame.reefs.size()):
			var reef: Dictionary = frame.reefs[i]
			var original: Dictionary = public.hazards[i + 1]
			_check(reef.hazard_index == i + 1, "nonreef leaves original hazard_index gap")
			_near(reef.radius_px, float(original.radius) * scale, "circle radius same uniform scale")
			_check(reef.pixel.x - reef.radius_px >= 31.99 and reef.pixel.x + reef.radius_px <= size.x - 31.99 \
				and reef.pixel.y - reef.radius_px >= 41.99 and reef.pixel.y + reef.radius_px <= size.y - 41.99, "entire circle edge inside with marker margin")
		_check(frame.reefs[2].point_symbol and frame.reefs[2].radius_px == 0.0, "zero radius symbol never false boundary")
		var desired: float = minf(100.0, (float(size.x) - 64.0) * 0.28) / scale
		var ruler: float = 0.0
		for power: int in range(-6, 8):
			for multiplier: float in [1.0, 2.0, 5.0]:
				var value: float = multiplier * pow(10.0, power)
				if value <= desired:
					ruler = maxf(ruler, value)
		_near(frame.ruler_m, ruler, "independent enumerated metric ruler oracle")
		_near(frame.ruler_px, ruler * scale, "ruler uses world-to-pixel scalar")
	var translated: Dictionary = source.duplicate(true)
	var offset: Vector2 = Vector2(1234, -567)
	translated.position += offset
	for point: Dictionary in translated.rows[0].points:
		point.position += offset
	for reef: Dictionary in translated.reefs:
		reef.position += offset
	_check(Chart.project(source, "full", Vector2(600, 300)).ship == Chart.project(translated, "full", Vector2(600, 300)).ship, "translation invariant projection")
	_check(Chart.legend(source, "full").contains("原始半径 30") and Chart.legend(source, "full").contains("[draw]"), "plain full-name and original-radius legend")


func _boundaries() -> void:
	var routes: Array = []
	for i: int in range(12):
		var points: Array = []
		for j: int in range(1 + i % 3):
			points.append(Vector2(0, 0))
		routes.append(_row("id%d" % i, points, i == 7))
	var source: Dictionary = _world(routes)
	_check(source.available and source.rows.size() == 12 and Chart.default_id(source) == "id7", "twelve candidates, current identity default")
	for i: int in range(routes.size()):
		var frame: Dictionary = Chart.project(source, "id%d" % i, Vector2(464, 284))
		_check(frame.available and frame.points.size() == 1 + i % 3 and frame.lines.is_empty(), "one-to-three repeated zero-length steps retained")
		_check(frame.markers.size() == 1 and frame.markers[0].numbers.size() == 1 + i % 3, "coincident ordinal numbers merged losslessly")
		_near(frame.scale_px_per_m, 5.0, "fixed minimum metric span for all-coincident data")
	_check(Chart.project(source, "id11", Vector2(464, 284)).route_id == "id11" and source.rows[7].current, "view identity independent from current identity")
	var empty: Dictionary = _world([])
	_check(empty.available and empty.state == "empty" and Chart.default_id(empty).is_empty(), "valid empty distinct from invalid")
	_rejected(Chart.project(empty, "id7", Vector2(464, 284)), "no candidates")
	_rejected(Chart.project(source, "removed", Vector2(464, 284)), "selected ID vanished, no fallback")
	source.rows[7].current = false
	_check(Chart.default_id(source) == "id0", "no current defaults to first original row")
	var unavailable: Dictionary = _row("broken-distance", [Vector2.ONE])
	unavailable.distance_available = false
	unavailable.distance_m = null
	source = _world([routes[0], unavailable])
	_check(source.available and Chart.project(source, "id0", Vector2(400, 260)).available, "single unavailable distance preserves other candidate")
	_rejected(Chart.project(source, "broken-distance", Vector2(400, 260)), "no pseudozero for bad distance")
	var tiny: Dictionary = _world([routes[0]], _public([_reef(Vector2.ZERO, 0.000001)]))
	var picture: Dictionary = Chart.project(tiny, "id0", Vector2(400, 260))
	_check(picture.available and picture.reefs[0].point_symbol and picture.reefs[0].radius_px > 0.0, "subpixel true radius retained alongside point symbol")


func _invalid() -> void:
	var row: Dictionary = _row("a", [Vector2.ONE])
	for bad: Variant in [null, {}, "rows", 7]:
		_rejected(_world(bad), "wrong candidate array")
	for field: String in ["route_id", "route_label", "current", "distance_available", "points"]:
		var broken: Dictionary = row.duplicate(true)
		broken[field] = null
		_rejected(_world([row, broken]), "bad last candidate field " + field)
	for count: int in [0, 4]:
		var broken: Dictionary = row.duplicate(true)
		broken.points = []
		for i: int in range(count):
			broken.points.append({"label": "p", "position": Vector2.ONE})
		_rejected(_world([broken]), "point count boundary")
	_rejected(_world([row, row]), "duplicate ID")
	var too_many: Array = []
	for i: int in range(13):
		too_many.append(_row(str(i), [Vector2.ONE]))
	_rejected(_world(too_many), "thirteenth candidate")
	for bad: Variant in [null, {}, "1,2", Vector2(NAN, 1), Vector2(INF, 0)]:
		var broken: Dictionary = _row("last", [Vector2.ONE, bad])
		_rejected(_world([row, broken]), "bad final point")
	for field: String in ["position", "time", "hazards"]:
		var public: Dictionary = _public()
		public[field] = null
		_rejected(_world([row], public), "necessary snapshot field " + field)
	for bad: Variant in [NAN, INF, -1.0, "radius"]:
		var reef: Dictionary = _reef(Vector2.ZERO, 1.0)
		reef.radius = bad
		_rejected(_world([row], _public([_reef(Vector2.ZERO, 2.0), reef])), "bad final radius")
	for bad: Variant in [null, 7, {}, [null], [{"kind": 1}], [{"position": Vector2(NAN, 0)}]]:
		_rejected(_world([row], _public(bad)), "bad hazards never empty fallback")
	for value: Variant in [NAN, INF, -0.1, "0"]:
		var broken: Dictionary = row.duplicate(true)
		broken.distance_m = value
		_rejected(_world([broken]), "distance validation")
	var source: Dictionary = _world([row])
	for size: Vector2 in [Vector2.ZERO, Vector2(-1, 260), Vector2(95, 260), Vector2(400, 115), Vector2(INF, 260), Vector2(400, NAN)]:
		_rejected(Chart.project(source, "a", size), "invalid or insufficient drawable size")
	var huge: Dictionary = _world([row], _public([_reef(Vector2.ZERO, 1.0e308)]))
	_rejected(Chart.project(huge, "a", Vector2(400, 260)), "extreme bounds overflow")
	var long: Dictionary = _world([_row("long", [Vector2(3.0e38, 0), Vector2(-3.0e38, 0)])])
	_rejected(Chart.project(long, "long", Vector2(400, 260)), "finite endpoints overflow length")
	var negative: Dictionary = source.duplicate(true)
	negative.reefs = [{"hazard_index": 0, "name": "x", "position": Vector2.ZERO, "radius": -1.0}]
	_rejected(Chart.project(negative, "a", Vector2(400, 260)), "tampered world radius")


func _ownership() -> void:
	var public: Dictionary = _public([_reef(Vector2(10, 20), 2.0)])
	var rows: Array = [_row("a", [Vector2.ONE])]
	var before: PackedByteArray = var_to_bytes([public, rows])
	var source: Dictionary = _world(rows, public)
	var source_bytes: PackedByteArray = var_to_bytes(source)
	var frame: Dictionary = Chart.project(source, "a", Vector2(400, 260))
	_check(frame == Chart.project(source, "a", Vector2(400, 260)), "deterministic independent output")
	_check(before == var_to_bytes([public, rows]) and source_bytes == var_to_bytes(source), "no input mutation")
	_check(source.keys().size() == 7 and source.rows[0].keys().size() == 6 and source.rows[0].points[0].keys().size() == 2 \
		and source.reefs[0].keys().size() == 4 and not str(source).contains("private"), "explicit public field whitelist")
	frame.markers[0].numbers.append(99)
	_check(Chart.project(source, "a", Vector2(400, 260)).markers[0].numbers == [1], "projection nested containers independently owned")
	source.rows[0].points[0].label = "mutated"
	source.reefs[0].name = "mutated"
	_check(var_to_bytes([public, rows]) == before, "world nested containers own all data")
	var first: Dictionary = _world(rows, public)
	public.hazards[0].name = "input changed"
	rows[0].points[0].label = "input changed"
	_check(first.reefs[0].name != "input changed" and first.rows[0].points[0].label != "input changed", "input changes cannot mutate cached world")
