extends SceneTree
## Independent expectations; no inherited suites or projection-derived oracle.
const Preview = preload("res://src/navigation_route_preview.gd")
const Nav = preload("res://src/public_navigation.gd")
var checks: int = 0
var failures: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL stage78 projection: " + note)


func _near(actual: float, expected: float) -> bool:
	return absf(actual - expected) <= maxf(0.00001, absf(expected) * 0.000001)


func _public(position: Vector2 = Vector2.ZERO) -> Dictionary:
	return {"position": position, "time": 12.375, "hazards": []}


func _selection(points: Array, index: int = 0) -> Dictionary:
	var labeled: Array = []
	for i: int in range(points.size()):
		labeled.append({"label": "点%d" % (i + 1), "position": points[i]})
	return {"routes": [{"id": "route", "label": "路线Ω[b]原文[/b]\n第二行", "points": labeled}],
		"route_id": "route", "index": index, "active": index < points.size(),
		"point": points[index] if index < points.size() else null}


func _with(source: Dictionary, field: String, value: Variant) -> Dictionary:
	var result: Dictionary = source.duplicate(true)
	result[field] = value
	return result


func _unavailable(public: Variant, selected: Variant, reason: String = "") -> void:
	var result: Dictionary = Preview.project(public, selected)
	_check(not result.available and result.state == "unavailable", "invalid publication unavailable")
	_check(not result.has("total_m") and result.steps.is_empty(), "never a partial/invented total or steps")
	_check(not result.text.is_empty() and result.text.contains("不可用"), "explicit readable failure")
	if not reason.is_empty():
		_check(result.reason == reason, "guard reason " + reason)


func _run() -> void:
	_geometry()
	_clearance()
	_rejection()
	_ownership()
	print("PASS stage78_navigation_route_preview checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _geometry() -> void:
	var public: Dictionary = _public()
	var points: Array = [Vector2(0, -30), Vector2(40, -30), Vector2(40, 0)]
	var result: Dictionary = Preview.project(public, _selection(points))
	_check(result.available and result.total_m == 100.0, "known 30/40/30 totals 100 metres")
	_check(result.route_id == "route" and result.route_label == "路线Ω[b]原文[/b]\n第二行" and result.time == 12.375, "identity, raw label and frozen stamp")
	for i: int in range(3):
		var step: Dictionary = result.steps[i]
		_check(step.number == i + 1 and step.label == "点%d" % (i + 1), "original manual order and numbering")
		_check(step.distance_m == [30.0, 40.0, 30.0][i] and step.bearing_degrees == [0.0, 90.0, 180.0][i], "independent orthogonal leg")
		_check(step.geometric_reference == (i > 0), "later reference flag")
		_check(step.text.contains("后续直线几何参考") == (i > 0), "later reference wording")
	_check(result.text.contains("几何参考") and result.text.contains("B 下一点") and result.text.contains("非已航距离"), "explicit geometric and manual boundary")
	# All lengths/indices use independently known first-leg values from this ship.
	for count: int in range(1, 4):
		for index: int in range(count):
			var selected: Dictionary = _selection(points.slice(0, count), index)
			var preview: Dictionary = Preview.project(public, selected)
			var first: float = [30.0, 50.0, 40.0][index]
			var rest: float = 40.0 if index == 0 and count > 1 else 0.0
			if count == 3 and index < 2:
				rest += 30.0
			_check(preview.available and preview.steps.size() == count - index, "one/two/three points all indices")
			_check(_near(preview.total_m, first + rest) and _near(preview.steps[0].distance_m, first), "recompute first leg from actual ship, not prior point")
			_check(preview.steps[0].origin == Vector2.ZERO and preview.steps[0].number == index + 1, "first remaining origin and original number")
			var finished: Dictionary = Preview.project(public, _selection(points.slice(0, count), count))
			_check(finished.state == "finished" and not finished.available and not finished.has("total_m") and finished.text.contains("手动走完"), "manual finish distinct from unavailable")
	var unselected: Dictionary = Preview.project(public, {"route_id": "", "index": 0, "active": false, "routes": []})
	_check(unselected.state == "unselected" and unselected.text.contains("未选") and not unselected.has("total_m"), "unselected distinct")
	var moved: Dictionary = Preview.project(_public(Vector2(40, -20)), _selection(points, 1))
	_check(moved.total_m == 40.0 and moved.steps[0].distance_m == 10.0 and moved.steps[0].bearing_degrees == 0.0, "index change anchors first leg at moved ship")
	var directions: Array = [Vector2(0, -10), Vector2(10, -10), Vector2(10, 0), Vector2(10, 10), Vector2(0, 10), Vector2(-10, 10), Vector2(-10, 0), Vector2(-10, -10)]
	for rotation: int in range(4):
		for shift: Vector2 in [Vector2.ZERO, Vector2(100, -240), Vector2(-350, 96)]:
			var transformed: Array = []
			for point: Vector2 in points:
				var rotated: Vector2 = point
				for turn: int in range(rotation):
					rotated = Vector2(-rotated.y, rotated.x)
				transformed.append(rotated + shift)
			var fixture: Dictionary = Preview.project(_public(shift), _selection(transformed))
			_check(_near(fixture.total_m, 100.0), "translation/quarter rotation preserves 100m")
			for i: int in range(3):
				_check(_near(fixture.steps[i].distance_m, [30.0, 40.0, 30.0][i]), "transformed individual distance")
				_check(_near(fixture.steps[i].bearing_degrees, float((i * 90 + rotation * 90) % 360)), "independently rotated north bearings")
	for i: int in range(directions.size()):
		var preview: Dictionary = Preview.project(public, _selection([directions[i]]))
		_check(_near(preview.steps[0].bearing_degrees, i * 45.0), "cardinal/diagonal north convention")
		_check(_near(preview.total_m, 10.0 if i % 2 == 0 else sqrt(200.0)), "cardinal/diagonal length")
	for point: Vector2 in [Vector2(0.0001, -100), Vector2(-0.0001, -100)]:
		var bearing: float = Preview.project(public, _selection([point])).steps[0].bearing_degrees
		_check(bearing >= 0.0 and bearing < 360.0 and (bearing < 0.001 if point.x > 0 else bearing > 359.999), "canonical north wrap, both sides")
	for tiny: float in [0.09, 0.001, 1e-20, 1e-30, 1e-45]:
		var small: Dictionary = Preview.project(public, _selection([Vector2(tiny, 0)]))
		_check(small.available and small.total_m > 0.0 and small.total_m < 0.1, "positive sub-decimetre retained %s %s" % [tiny, small])
		_check(small.text.contains("<0.1 m") and small.steps[0].bearing_degrees == 90.0 and not small.steps[0].coincident, "tiny presentation and noninvented east bearing %s" % tiny)
	for repeated: Array in [[Vector2.ZERO], [Vector2.ZERO, Vector2.ZERO], [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], [Vector2(0, -30), Vector2(0, -30), Vector2.ZERO]]:
		for index: int in range(repeated.size()):
			var duplicate: Dictionary = Preview.project(public, _selection(repeated, index))
			_check(duplicate.available and duplicate.steps.size() == repeated.size() - index, "duplicates retain separate manual steps")
			_check(duplicate.total_m == (0.0 if repeated[0] == Vector2.ZERO else (60.0 if index < 2 else 0.0)), "coincident route may total zero")
			for step: Dictionary in duplicate.steps:
				_check(step.has("bearing_degrees") != step.coincident, "no invented bearing at coincidence")
				_check(step.coincident == (step.distance_m == 0.0), "exact coincidence and length agree")
	# Integration consumes the real Navigation.project schema without changing it.
	var real: Dictionary = {"position": Vector2.ZERO, "time": 0.0, "harbor": Vector2(0, -30), "beacon": Vector2(40, 0), "hazards": [{"kind": "reef", "name": "礁", "position": Vector2(10, -20), "radius": 2.0}]}
	for route: Dictionary in Nav.routes(real):
		for index: int in range(route.points.size()):
			_check(Preview.project(real, Nav.project(real, route.id, index)).available, "all actual deterministic public routes supported")


func _clearance() -> void:
	# North 30, east 40, south 30; one known reef gives +2, +9, +32 metres.
	var points: Array = [Vector2(0, -30), Vector2(40, -30), Vector2(40, 0)]
	var public: Dictionary = _public()
	public.hazards = [{"kind": "storm"}, {"kind": "reef", "name": "圆Ω", "position": Vector2(5, -18), "radius": 3.0}]
	var result: Dictionary = Preview.project(public, _selection(points))
	for i: int in range(3):
		var clearance: Dictionary = result.steps[i].clearance
		_check(clearance.available and clearance.clearance_m == [2.0, 9.0, 32.0][i], "independently known per-leg circle distance")
		_check(clearance.limiting_index == 1 and clearance.checked_reefs == 1 and clearance.relation == "separated", "original public hazard index retained")
		_check(clearance.text.contains("后续直线参考段") == (i > 0), "later clearance explicitly straight reference")
	var framing_name: String = "航点直连几何\n当前直连段／公开圈；非预测轨迹、船体净距或安全走廊。"
	var named_public: Dictionary = public.duplicate(true)
	named_public.hazards[1].name = framing_name
	var named: Dictionary = Preview.project(named_public, _selection(points))
	for step: Dictionary in named.steps:
		_check(step.clearance.limiting_name == framing_name and step.clearance.text.contains(framing_name), "generated framing changes never reinterpret literal reef names")
	for radius: float in [2.0, 5.0, 8.0]:
		var publication: Dictionary = _public()
		publication.hazards = [{"name": "first", "position": Vector2(5, -15), "radius": radius}, {"name": "tie", "position": Vector2(-5, -15), "radius": radius}]
		var clearance: Dictionary = Preview.project(publication, _selection([Vector2(0, -30)])).steps[0].clearance
		_check(clearance.clearance_m == 5.0 - radius and clearance.limiting_index == 0 and clearance.limiting_name == "first", "circle separation/tangent/penetration and exact tie")
		_check(clearance.relation == ("separated" if radius < 5 else ("tangent" if radius == 5 else "penetrating")), "existing classification retained")
	for hazards: Variant in [null, {}, "none", [null], [{"position": Vector2.ZERO, "radius": -1}], [{"kind": false}], [{"position": Vector2(NAN, 0)}]]:
		var preview: Dictionary = Preview.project(_with(public, "hazards", hazards), _selection(points))
		_check(preview.available and preview.total_m == 100.0, "incomplete hazards do not discard independently valid distances")
		for step: Dictionary in preview.steps:
			_check(step.clearance.state == "unavailable" and not step.clearance.has("clearance_m"), "missing clearance is unavailable, never zero")
			_check(step.clearance.reason == ("hazards" if not hazards is Array else "hazard"), "existing hazard reason retained")
	var no_hazards: Dictionary = public.duplicate(true)
	no_hazards.erase("hazards")
	_check(Preview.project(no_hazards, _selection(points)).steps[0].clearance.reason == "hazards", "missing entire hazard publication")
	_check(Preview.project(_public(), _selection(points)).steps[1].clearance.state == "no_reefs", "complete empty hazards are not safety measurement")
	_check(Preview.project(_public(), _selection([Vector2.ZERO])).steps[0].clearance.state == "coincident", "coincident segment not a clearance measurement")
	var arithmetic: Dictionary = _public()
	arithmetic.hazards = [{"position": Vector2(-3.0e38, 0), "radius": 1.0}]
	var far: Dictionary = Preview.project(arithmetic, _selection([Vector2(0, -30)]))
	_check(far.available and far.total_m == 30.0, "reef arithmetic cannot invent or erase measured distance")


func _rejection() -> void:
	var public: Dictionary = _public()
	var selected: Dictionary = _selection([Vector2(0, -30), Vector2(40, -30), Vector2(40, 0)])
	for value: Variant in [null, [], "route", true, 12]:
		_unavailable(public, value, "selection")
	for field: String in ["active", "index", "route_id", "routes", "point"]:
		var missing: Dictionary = selected.duplicate(true)
		missing.erase(field)
		_unavailable(public, missing)
	for field: String in ["route_id", "active", "index", "routes", "point"]:
		var values: Array = [null, [], {}, true, false, 0.5, 0.0, "0", INF, NAN]
		for value: Variant in values:
			if field == "active" and value is bool or field == "route_id" and value is String:
				continue
			_unavailable(public, _with(selected, field, value))
	for index: int in [-1, 3, 4, 9223372036854775807]:
		_unavailable(public, _with(selected, "index", index), "index")
	_unavailable(public, _with(selected, "active", false), "index")
	_unavailable(public, _with(selected, "route_id", "stale"), "identity")
	_unavailable(public, _with(selected, "routes", [selected.routes[0], selected.routes[0].duplicate(true)]), "identity")
	_unavailable(public, _with(selected, "routes", [null]), "routes")
	_unavailable(public, _with(selected, "point", Vector2(0, -31)), "point")
	for field: String in ["label", "points"]:
		var missing_route: Dictionary = selected.duplicate(true)
		missing_route.routes[0].erase(field)
		_unavailable(public, missing_route, "route")
	for points: Variant in [[], null, {}, [null], [Vector2.ZERO], [{"label": "p"}], [{"position": Vector2.ZERO}], [{"label": 2, "position": Vector2.ZERO}], [{"label": "", "position": Vector2.ZERO}], [{"label": "p", "position": Vector2(INF, 0)}]]:
		var invalid: Dictionary = selected.duplicate(true)
		invalid.routes[0].points = points
		_unavailable(public, invalid, "route")
	var four: Dictionary = selected.duplicate(true)
	four.routes[0].points.append({"label": "four", "position": Vector2.ONE})
	_unavailable(public, four, "route")
	# Invalid already-passed points still invalidate the selected route; never truncate.
	for index: int in range(3):
		for bad: int in range(3):
			var malformed: Dictionary = selected.duplicate(true)
			malformed.index = index
			malformed.point = malformed.routes[0].points[index].position
			malformed.routes[0].points[bad] = {"label": "bad", "position": Vector2(NAN, 0)}
			_unavailable(public, malformed, "route")
	for value: Variant in [null, [], true, "public"]:
		_unavailable(value, selected, "snapshot")
	for field: String in ["time", "position"]:
		var missing: Dictionary = public.duplicate(true)
		missing.erase(field)
		_unavailable(missing, selected, "snapshot")
		for value: Variant in [null, [], {}, true, "1", NAN, INF, -INF, Vector2(INF, 0), Vector2(0, NAN)]:
			_unavailable(_with(public, field, value), selected, "snapshot")
	for points: Array in [[Vector2(3.0e38, 0)], [Vector2(1.0e30, 0)], [Vector2(0, -30), Vector2(1.0e30, 0)], [Vector2(0, -30), Vector2(40, -30), Vector2(3.0e38, 0)]]:
		_unavailable(public, _selection(points), "arithmetic")
	_unavailable(_public(Vector2(-3.0e38, 0)), _selection([Vector2(3.0e38, 0)]), "arithmetic")
	# Godot 4.3 official Vector2 uses binary32. Three finite native lengths
	# cannot overflow the binary64 accumulator; nonfinite input is rejected first.
	_check(Vector2(1.0e100, 0).is_finite() == false, "double-range total-overflow fixture is not a finite Vector2")
	_unavailable(public, _selection([Vector2(1.0e308, 0), Vector2(-1.0e308, 0), Vector2(1.0e308, 0)]), "route")


func _ownership() -> void:
	var public: Dictionary = _public()
	public.hazards = [{"kind": "reef", "position": Vector2(5, -15), "radius": 2.0, "name": "礁", "secret": {"cargo": [1, 2]}}]
	var selected: Dictionary = _selection([Vector2(0, -30), Vector2(40, -30), Vector2(40, 0)])
	selected.routes[0]["private"] = {"target": [4, 5]}
	var source: PackedByteArray = var_to_bytes([public, selected])
	var expected: Dictionary = Preview.project(public, selected)
	for hidden: Variant in [null, {"cargo_position": Vector2(999, -999)}, ["unlocked", 12], "secret", false]:
		var altered: Dictionary = public.duplicate(true)
		for key: String in ["cargo", "cargo_position", "private_contacts", "targets", "model", "viewport", "random", "wall_clock"]:
			altered[key] = hidden
		_check(Preview.project(altered, selected) == expected, "hidden targets/model/viewport independent")
	for repetition: int in range(8):
		var result: Dictionary = Preview.project(public, selected)
		_check(var_to_bytes(result) == var_to_bytes(expected), "deterministic complete result")
		_check(var_to_bytes([public, selected]) == source, "inputs byte immutable")
		result.steps[0].clearance.text = "changed"
		result.steps[1].label = "changed"
		result.steps[2].origin = Vector2.ONE
		result.steps.append({"secret": true})
		_check(Preview.project(public, selected) == expected, "deep ownership of steps and clearance between results")
		_check(var_to_bytes([public, selected]) == source, "output edits cannot reach inputs")
	selected.routes[0].points[0].label = "source changed"
	public.hazards[0].name = "source changed"
	_check(expected.steps[0].label == "点1" and expected.steps[0].clearance.limiting_name == "礁", "later input mutations cannot reach prior output")
	var a: Dictionary = Preview.project(null, null)
	a.steps.append("mutation")
	_check(Preview.project(null, null).steps.is_empty(), "unavailable arrays independently owned")
	_check(not expected.has("private") and not expected.steps[0].clearance.has("secret"), "whitelisted output only")
