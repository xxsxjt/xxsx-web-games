extends SceneTree
## Independent Stage81 rules entry; analytic and malformed fixtures are synthetic.
const Comparison = preload("res://src/navigation_route_comparison.gd")
const Preview = preload("res://src/navigation_route_preview.gd")
var checks: int = 0
var failures: int = 0


func _init() -> void:
	_examples()
	_contacts()
	_validation()
	_ownership()
	print("PASS stage81_navigation_route_comparison checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL stage81 rules: " + note)


func _route(id: String, positions: Array, label: String = "同名路线") -> Dictionary:
	var points: Array = []
	for i: int in range(positions.size()):
		points.append({"label": "航点%d" % i, "position": positions[i]})
	return {"id": id, "label": label, "points": points}


func _public(hazards: Variant = []) -> Dictionary:
	return {"position": Vector2.ZERO, "time": 42.5, "hazards": hazards}


func _nav(routes: Variant, id: String = "") -> Dictionary:
	return {"routes": routes, "route_id": id, "index": 0, "active": false}


func _reef(position: Vector2, radius: float, name: String = "重名礁") -> Dictionary:
	return {"kind": "reef", "name": name, "position": position, "radius": radius}


## Ordinary-magnitude oracle uses segment parameter and squared circle test;
## it does not invoke production preview, clearance or passage calculations.
func _oracle(public: Dictionary, route: Dictionary) -> Dictionary:
	var origin: Vector2 = public.position
	var total: float = 0.0
	var penetrating: int = 0
	var tangent: int = 0
	var reefs: Dictionary = {}
	for point: Dictionary in route.points:
		var dx: float = float(point.position.x) - float(origin.x)
		var dy: float = float(point.position.y) - float(origin.y)
		var squared: float = dx * dx + dy * dy
		total += sqrt(squared)
		if squared > 0.0:
			for h: int in range(public.hazards.size()):
				var reef: Dictionary = public.hazards[h]
				if reef.get("kind", "reef") != "reef":
					continue
				var x: float = float(reef.position.x) - float(origin.x)
				var y: float = float(reef.position.y) - float(origin.y)
				var t: float = clampf((x * dx + y * dy) / squared, 0.0, 1.0)
				var gap: float = pow(x - t * dx, 2) + pow(y - t * dy, 2) - pow(float(reef.radius), 2)
				if gap <= 0.0:
					reefs[h] = true
					if gap < 0.0:
						penetrating += 1
					else:
						tangent += 1
		origin = point.position
	return {"distance": total, "penetrating": penetrating, "tangent": tangent, "reefs": reefs.size()}


func _assert_row(row: Dictionary, expected: Dictionary, note: String) -> void:
	_check(row.distance_available and is_equal_approx(row.distance_m, expected.distance), note + " independent total")
	_check(row.contacts_available and row.penetrating_count == expected.penetrating and row.tangent_count == expected.tangent, note + " independent contact counts")
	_check(row.reef_count == expected.reefs, note + " original hazard identity cardinality")


func _examples() -> void:
	var public: Dictionary = _public()
	var route: Dictionary = _route("full", [Vector2(3, 0), Vector2(3, 4), Vector2(0, 4)])
	var nav: Dictionary = _nav([route, _route("other", [Vector2(0, 2)])], "full")
	nav.merge({"index": 1, "active": true, "point": Vector2(3, 4)}, true)
	var result: Dictionary = Comparison.project(public, nav)
	_assert_row(result.rows[0], {"distance": 10.0, "penetrating": 0, "tangent": 0, "reefs": 0}, "3-4-3 analytic full route")
	_check(Preview.project(public, nav).total_m == 8.0 and result.rows[0].distance_m == 10.0, "manual remaining differs from full candidate")
	_check(result.rows[0].current and not result.rows[1].current and result.rows[0].route_label == result.rows[1].route_label, "identity is ID, never equal labels")
	_check(result.rows[1].points.size() == 1 and result.rows[1].points.back().position == Vector2(0, 2), "different endpoints and point counts preserved")
	_check(result.text.contains("完整候选几何") and result.text.contains("较短不表示更优") and result.text.contains("N 换线／B 下一点／C 清空"), "scope and manual-operation boundary")
	_check(result.rows[0].text.contains("无接触记录") and result.time == 42.5, "zero contacts and frozen timestamp")
	var routes: Array = []
	for i: int in range(12):
		var positions: Array = []
		for j: int in range(1 + i % 3):
			positions.append(Vector2(i + 1, -j * 3))
		routes.append(_route("id%d" % i, positions))
	result = Comparison.project(public, _nav(routes, "id11"))
	_check(result.available and result.rows.size() == 12, "all twelve candidates, never truncate")
	for i: int in range(12):
		_check(result.rows[i].route_id == routes[i].id and result.rows[i].points == routes[i].points and result.rows[i].current == (i == 11), "candidate original order/point order/current %d" % i)
		_assert_row(result.rows[i], _oracle(public, routes[i]), "bounded candidate %d" % i)
	var repeated: Dictionary = _route("repeat", [Vector2.ZERO, Vector2.ZERO, Vector2(3, 4)])
	result = Comparison.project(public, _nav([repeated], "repeat"))
	_assert_row(result.rows[0], {"distance": 5.0, "penetrating": 0, "tangent": 0, "reefs": 0}, "zero steps retained")
	_check(result.rows[0].points.size() == 3 and result.text.count("同点／无方位／无参考线段") == 2, "no fabricated bearing for repeated points")
	result = Comparison.project(public, _nav([]))
	_check(result.available and result.state == "empty" and result.rows.is_empty() and result.text.contains("无公开候选"), "legal empty publication")
	_check(Comparison.project(public, _nav(routes, "missing")).rows.filter(func(row: Dictionary) -> bool: return row.current).is_empty(), "stale selection never falsely marks another candidate")


func _contacts() -> void:
	var public: Dictionary = _public([_reef(Vector2.ZERO, 2), _reef(Vector2(2, 0), 2), _reef(Vector2(0, 2), 2), _reef(Vector2.ZERO, 0), {"kind": "wind"}])
	public.position = Vector2(-10, 0)
	var route: Dictionary = _route("back", [Vector2(10, 0), Vector2(-10, 0), Vector2(-10, 0)])
	var result: Dictionary = Comparison.project(public, _nav([route], "back"))
	_assert_row(result.rows[0], {"distance": 40.0, "penetrating": 4, "tangent": 4, "reefs": 4}, "overlapping/namesake/zero-radius/out-and-back analytic")
	_assert_row(result.rows[0], _oracle(public, route), "separate squared-distance oracle")
	public.hazards = [_reef(Vector2.ZERO, 2)]
	route = _route("clipped", [Vector2.ZERO, Vector2(1, 0), Vector2(10, 0)])
	result = Comparison.project(public, _nav([route]))
	_assert_row(result.rows[0], {"distance": 20.0, "penetrating": 3, "tangent": 0, "reefs": 1}, "end clip / inside clip / start clip remain separate contacts")
	public = _public([_reef(Vector2.ZERO, 2)])
	result = Comparison.project(public, _nav([_route("zero", [Vector2.ZERO, Vector2.ZERO])]))
	_assert_row(result.rows[0], {"distance": 0.0, "penetrating": 0, "tangent": 0, "reefs": 0}, "stationary inside reef creates no crossing")
	public.hazards = [_reef(Vector2(2, 0), 2)]
	result = Comparison.project(public, _nav([_route("end", [Vector2(-5, 0)])]))
	_assert_row(result.rows[0], {"distance": 5.0, "penetrating": 0, "tangent": 1, "reefs": 1}, "endpoint tangent")
	for delta: Vector2 in [Vector2.ZERO, Vector2(17, -31)]:
		var moved: Dictionary = _public([_reef(delta + Vector2(5, 0), 1), _reef(delta + Vector2(5, 1), 1)])
		moved.position = delta
		var moved_route: Dictionary = _route("move", [delta + Vector2(10, 0), delta, delta + Vector2(0, 10)])
		_assert_row(Comparison.project(moved, _nav([moved_route])).rows[0], _oracle(moved, moved_route), "translated analytic fixture")


func _rejected(nav: Variant, note: String) -> void:
	var result: Dictionary = Comparison.project(_public(), nav)
	_check(not result.available and result.state == "unavailable" and result.rows.is_empty(), "whole-list rejection " + note)
	_check(not result.text.contains("总距 0") and _finite(result), "no partial or fabricated zero " + note)


func _validation() -> void:
	for bad: Variant in [null, true, 1, "routes", [], {}, {"route_id": ""}, {"route_id": 1, "routes": []}]:
		_rejected(bad, "navigation type/fields")
	for bad: Variant in [null, false, {}, "list", 12]:
		_rejected(_nav(bad), "routes type")
	var good: Dictionary = _route("good", [Vector2(3, 4)])
	for bad: Variant in [null, [], {}, {"id": "", "label": "x", "points": good.points}, {"id": "x", "label": "", "points": good.points}, {"id": 2, "label": "x", "points": good.points}, {"id": "x", "label": 2, "points": good.points}, {"id": "x", "label": "x"}, good]:
		_rejected(_nav([good, bad]), "damaged final candidate / duplicate identity")
	for bad: Variant in [null, {}, "point", [], [null], [{}], [{"label": "", "position": Vector2.ZERO}], [{"label": "p", "position": Vector3.ZERO}], [{"label": "p", "position": Vector2(INF, 0)}], [{"label": "p", "position": Vector2(0, NAN)}], good.points + good.points + good.points + good.points]:
		var broken: Dictionary = _route("bad", [])
		broken.points = bad
		_rejected(_nav([good, broken]), "all points/type/finite/count")
	var too_many: Array = []
	for i: int in range(13):
		too_many.append(_route(str(i), [Vector2.ZERO]))
	_rejected(_nav(too_many), "thirteen cannot truncate")
	for bad: Variant in [null, {}, true, {"time": 1.0, "position": Vector2(INF, 0)}, {"time": NAN, "position": Vector2.ZERO}, {"time": INF, "position": Vector2.ZERO}, {"time": "1", "position": Vector2.ZERO}]:
		var result: Dictionary = Comparison.project(bad, _nav([good]))
		_check(result.available and result.rows.size() == 1, "unavailable distance retains candidate row")
		_check(not result.rows[0].distance_available and result.rows[0].distance_m == null and result.rows[0].penetrating_count == null, "unavailable values never become zero")
		_check(_finite(result), "invalid snapshot cannot publish nonfinite values")
	for hazards: Variant in [null, {}, [_reef(Vector2(2, 0), 1), null], [_reef(Vector2.ZERO, -1)], [_reef(Vector2.ZERO, INF)], [_reef(Vector2(NAN, 0), 1)]]:
		var row: Dictionary = Comparison.project(_public(hazards), _nav([good])).rows[0]
		_check(row.distance_available and row.distance_m == 5.0, "bad hazards preserve independently valid distance")
		_check(not row.contacts_available and row.penetrating_count == null and row.tangent_count == null and row.reef_count == null and row.text.contains("接触摘要不可用"), "no partial contacts or zero substitution")
	var overflow: Dictionary = Comparison.project(_public(), _nav([good, _route("overflow", [Vector2(1e30, 0)])]))
	_check(overflow.rows.size() == 2 and overflow.rows[0].distance_m == 5.0 and not overflow.rows[1].distance_available and overflow.rows[1].distance_m == null, "arithmetic overflow retains all candidates, valid neighbor independent")
	_check(_finite(overflow), "overflow sentinels never enter public output")


func _finite(value: Variant) -> bool:
	if value is float:
		return is_finite(value)
	if value is Vector2:
		return value.is_finite()
	if value is Array:
		for item: Variant in value:
			if not _finite(item):
				return false
	if value is Dictionary:
		for item: Variant in value.values():
			if not _finite(item):
				return false
	return true


func _ownership() -> void:
	var public: Dictionary = _public([_reef(Vector2(1, 0), 2)])
	public["private_marker"] = {"cargo": [Vector2(INF, NAN)]}
	var nav: Dictionary = _nav([_route("owned", [Vector2(3, 0), Vector2(3, 4)])], "owned")
	nav.routes[0].points[0]["unrelated"] = {"hidden": [INF, NAN]}
	var before: PackedByteArray = var_to_bytes([public, nav])
	var first: Dictionary = Comparison.project(public, nav)
	var second: Dictionary = Comparison.project(public, nav)
	var bytes: PackedByteArray = var_to_bytes(second)
	_check(before == var_to_bytes([public, nav]) and var_to_bytes(first) == bytes, "input untouched, repeated output deterministic")
	_check(not first.rows[0].points[0].has("unrelated") and _finite(first), "only whitelisted public point fields enter owned output")
	first.rows[0].points[0].label = "mutated"
	first.rows[0].points.append({"label": "extra"})
	first.rows[0].text = "mutated"
	first.rows.clear()
	_check(before == var_to_bytes([public, nav]) and var_to_bytes(second) == bytes, "all output nested containers independently owned")
	nav.routes[0].points[0].label = "changed input"
	public.hazards.clear()
	_check(var_to_bytes(second) == bytes and _finite(second), "caller mutation isolated, hidden fields ignored")
