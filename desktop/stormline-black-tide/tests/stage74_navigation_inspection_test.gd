extends SceneTree
const Inspection = preload("res://src/navigation_inspection.gd")
const Nav = preload("res://src/public_navigation.gd")
const Motion = preload("res://src/navigation_motion.gd")
const Clearance = preload("res://src/navigation_clearance.gd")
const Approach = preload("res://src/navigation_approach.gd")
var checks: int = 0
var failures: int = 0


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL stage74 composition: " + note)


func _init() -> void:
	var public: Dictionary = {"time": 12.375, "position": Vector2.ZERO, "velocity": Vector2(2, -3), "heading": 0.0,
		"harbor": Vector2(0, -10), "beacon": Vector2(40, 0),
		"hazards": [{"kind": "reef", "name": "礁Ω\n[b]原文[/b]", "position": Vector2(4, -5), "radius": 1.0}]}
	var selected: Dictionary = Nav.project(public, "harbor", 0)
	var leg: Dictionary = Nav.leg_geometry(Vector2.ZERO, public.harbor, public.position)
	var observer: RefCounted = Approach.new()
	observer.begin("harbor", 0, public.harbor, public.position, 10.0)
	observer.observe("harbor", 0, public.harbor, Vector2(0, -1), 11.25)
	var approach: Dictionary = observer.view()
	var inputs: PackedByteArray = var_to_bytes([public, selected, leg, approach, observer.view()])
	var bundle: Dictionary = Inspection.compose(public, selected, leg, approach)
	_check(bundle.time == 12.375 and bundle.time_text.contains("12.375 s") and bundle.time_text.contains("冻结"), "actual simulation time")
	_check(selected.distance_m == 10.0 and selected.bearing_degrees == 0.0, "literal north waypoint geometry")
	_check(bundle.motion.toward_mps == 3.0 and bundle.motion.transverse_mps == 2.0 and bundle.motion.bow == "ahead", "known relative motion")
	_check(bundle.clearance.clearance_m == 3.0 and bundle.clearance.limiting_name == "礁Ω\n[b]原文[/b]", "known line clearance and unchanged plain source")
	_check(bundle.leg == leg and bundle.approach == approach and approach.state == "measured", "frozen observer copy")
	for text: String in ["礁Ω\n[b]原文[/b]", "海界漢字Ω".repeat(200), "礁\n".repeat(360) + "终点"]:
		var named: Dictionary = public.duplicate(true)
		named.hazards[0].name = text
		var named_nav: Dictionary = Nav.project(named, "reef-0-1", 0)
		var named_bytes: PackedByteArray = var_to_bytes([named, named_nav])
		var result: Dictionary = Inspection.compose(named, named_nav, leg, approach)
		_check(result.waypoint.text.contains(text) and result.clearance.text.contains(text), "Unicode/newline/markup retained in full")
		_check(var_to_bytes([named, named_nav]) == named_bytes, "name bytes unchanged")
	var again: Dictionary = Inspection.compose(public, selected, leg, approach)
	bundle.navigation.routes[0].points.clear()
	bundle.leg["text"] = "changed"
	bundle.approach["text"] = "changed"
	bundle.motion.clear()
	bundle.clearance.clear()
	_check(again.navigation.routes[0].points.size() == 1 and again.leg == leg and again.approach == approach, "independent nested return containers")
	_check(var_to_bytes([public, selected, leg, approach, observer.view()]) == inputs, "all input/observer bytes unchanged")
	for route: String in ["", "missing", "search", "harbor", ""]:
		var nav: Dictionary = Nav.project(public, route, 0)
		var result: Dictionary = Inspection.compose(public, nav, leg, approach)
		_check(result.navigation == nav and result.motion == Motion.project(public, nav) and result.clearance == Clearance.project(public, nav), "current target replacement")
		if not nav.active:
			_check(not result.leg.available and result.approach.state == "unselected" and not result.motion.available and not result.clearance.available, "inactive target replaces prior instrument values")
	var matrix: Array = [
		[public, selected, "available", "available"],
		[public, {}, "unavailable", "unavailable"],
		[{}, selected, "unavailable", "unavailable"],
		[_with(public, "velocity", null), selected, "unavailable", "available"],
		[_with(public, "heading", NAN), selected, "unavailable", "available"],
		[_with(public, "position", selected.point), selected, "coincident", "coincident"],
		[_with(public, "hazards", []), selected, "available", "no_reefs"],
		[_with(public, "hazards", null), selected, "available", "unavailable"],
		[_with(public, "hazards", [null]), selected, "available", "unavailable"],
		[_with(public, "position", Vector2(-3e38, 0)), _with(selected, "point", Vector2(3e38, 0)), "unavailable", "unavailable"]]
	for row: Array in matrix:
		var before: PackedByteArray = var_to_bytes(row)
		var result: Dictionary = Inspection.compose(row[0], row[1], leg, approach)
		_check(result.motion.state == row[2] and result.clearance.state == row[3], "instrument availability state")
		_check(result.motion == Motion.project(row[0], row[1]) and result.clearance == Clearance.project(row[0], row[1]), "delegate schemas, guard order and text unchanged")
		_check(var_to_bytes(row) == before and result.time == row[0].get("time"), "composition never advances simulation or mutates publication")
	for reason: String in ["unselected", "sample", "target", "clock", "arithmetic"]:
		var frozen: Dictionary = {"state": "unselected" if reason == "unselected" else "unavailable", "reason": reason, "text": "距变 " + reason}
		_check(Inspection.compose(public, selected, leg, frozen).approach == frozen, "all unavailable observer reasons preserved")
	for reference: Dictionary in [Nav.project_leg(public, {}, "harbor", 0), Nav.project_leg(public, {"route_id": "other"}, "harbor", 0), Nav.leg_geometry(null, Vector2.ZERO, Vector2.ONE), Nav.leg_geometry(Vector2.ZERO, Vector2.ZERO, Vector2.ONE)]:
		_check(Inspection.compose(public, selected, reference, approach).leg == reference, "leg unavailable states and text preserved")
	var collecting: RefCounted = Approach.new()
	collecting.begin("harbor", 0, public.harbor, public.position, 12.375)
	_check(Inspection.compose(public, selected, {}, collecting.view()).approach.state == "collecting", "collecting not sampled by presentation")
	for stamp: Variant in [null, NAN, INF, "12"]:
		var result: Dictionary = Inspection.compose(_with(public, "time", stamp), selected, {}, {})
		_check(result.time == null and result.time_text.contains("不可用"), "unavailable clock explicit")
	print("PASS stage74_navigation_inspection checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _with(source: Dictionary, key: String, value: Variant) -> Dictionary:
	var copy: Dictionary = source.duplicate(true)
	copy[key] = value
	return copy
