extends SceneTree
## Adapter-only adversarial inputs and literal pixel oracles; no model or main scene.
const Preview = preload("res://src/radar_hazard_course_preview.gd")
var checks: int = 0
var failures: int = 0

class MapFixture extends Control:
	var _snapshot: Variant = {"position": Vector2(10, 5), "velocity": Vector2(-1, 0)}
	var view: Variant = {"chart": {"origin": Vector2.ZERO, "center": Vector2(50, 40), "scale": 1.0, "radius": 18.0}}
	func projection() -> Variant:
		return view

class DrawRecorder extends Preview.TrendIndicator:
	var calls: Array[PackedVector2Array] = []
	func _draw_segment(from: Vector2, to: Vector2) -> void:
		calls.append(PackedVector2Array([from, to]))

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage96 adapter: " + note)

func _points(line: DrawRecorder, expected: PackedVector2Array, note: String) -> void:
	var actual: PackedVector2Array = line.projected_points()
	_check(actual == expected, note + " literal endpoints")
	var bounded: bool = true
	for point: Vector2 in actual:
		bounded = bounded and point.is_finite() and point.x >= 0.0 and point.x <= line.size.x and point.y >= 0.0 and point.y <= line.size.y
	_check(bounded, note + " finite bounded drawable coordinates")
	line.calls.clear()
	line._draw()
	var expected_calls: Array[PackedVector2Array] = []
	if expected.size() == 2:
		expected_calls.append(expected)
	_check(line.calls == expected_calls, note + " draw dispatch (empty means no drawing)")

func _run() -> void:
	# The GDScript decimal parser rounds subnormal literals to signed zero.
	var subnormal: float = PackedByteArray([1, 0, 0, 0, 0, 0, 0, 0]).decode_double(0)
	_check(subnormal > 0.0 and is_finite(subnormal) and -subnormal < 0.0, "fixture uses actual nonzero binary64 subnormal")
	var good: Dictionary = {"status": "valid", "closest_time_s": 10.0}
	var expected: PackedVector2Array = PackedVector2Array([Vector2(60, 45), Vector2(50, 45)])
	var map: MapFixture = MapFixture.new()
	map.size = Vector2(100, 80)
	root.add_child(map)
	var line: DrawRecorder = DrawRecorder.new()
	line.name = Preview.TREND_NODE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var chart: Dictionary = map.view.chart.duplicate(true)
	var source: PackedByteArray = var_to_bytes([good, map._snapshot, map.view])
	Preview.add_trend_indicator_line(map, good)
	_points(line, expected, "initial valid, missing active defaults on")
	_check(line.active and line.visible, "initial synchronous activation")
	# Each row describes a distinct invalid projection shape or consumed field.
	var bad_views: Array = [null, true, "chart", [], {}, {"chart": null}, {"chart": []}, {"chart": "bad"}]
	for key: String in ["origin", "center", "scale", "radius"]:
		var missing: Dictionary = chart.duplicate(true)
		missing.erase(key)
		bad_views.append({"chart": missing})
		var values: Array = [null, true, "1", [], {}, Vector3.ONE, Vector2(NAN, 0), Vector2(0, INF)] if key in ["origin", "center"] else [null, true, false, "18", [], {}, Vector2.ONE, NAN, INF, -INF]
		for value: Variant in values:
			var invalid: Dictionary = chart.duplicate(true)
			invalid[key] = value
			bad_views.append({"chart": invalid})
	for index: int in range(bad_views.size()):
		map.view = bad_views[index]
		var before: PackedByteArray = var_to_bytes(map.view)
		_points(line, PackedVector2Array(), "invalid projection %d" % index)
		_check(var_to_bytes(map.view) == before, "projection rejection is read-only")
		map.view = {"chart": chart.duplicate(true)}
	_points(line, expected, "valid projection restores same active child")
	# Boundaries, int/float acceptance, no coercion and arithmetic overflow on projection.
	for row: Array in [
		["scale", 0, PackedVector2Array()], ["scale", -0.0, PackedVector2Array()],
		["scale", -1.0, PackedVector2Array()], ["scale", 1, expected],
		["scale", 0.5, PackedVector2Array([Vector2(55, 42.5), Vector2(50, 42.5)])],
		["scale", subnormal, PackedVector2Array()], ["scale", 1e308, PackedVector2Array()],
		["radius", 17.999, PackedVector2Array()], ["radius", -1, PackedVector2Array()],
		["radius", 0, PackedVector2Array()], ["radius", 18, expected], ["radius", 1e308, expected]]:
		map.view.chart[row[0]] = row[1]
		var before: PackedByteArray = var_to_bytes(map.view)
		_points(line, row[2], "chart boundary " + str(row[0]) + "=" + str(row[1]))
		_check(var_to_bytes(map.view) == before, "numeric chart remains immutable")
		map.view.chart = chart.duplicate(true)
	var bad_previews: Array[Dictionary] = [{}, {"status": "valid"}, {"closest_time_s": 10.0}]
	for value: Variant in [null, true, "10", [], {}, Vector2.ONE, NAN, INF, -INF, -subnormal, 60.0000000001, 9223372036854775807]:
		bad_previews.append({"status": "valid", "closest_time_s": value})
	for value: Variant in [null, false, 1, &"valid", "VALID", "unavailable", [], {}]:
		bad_previews.append({"status": value, "closest_time_s": 10.0})
	for value: Variant in [null, false, 0, 1, "true", [], {}]:
		bad_previews.append({"status": "valid", "closest_time_s": 10.0, "active": value})
	for index: int in range(bad_previews.size()):
		Preview.add_trend_indicator_line(map, good)
		var bad: Dictionary = bad_previews[index]
		var before: PackedByteArray = var_to_bytes([bad, map._snapshot, map.view])
		Preview.add_trend_indicator_line(map, bad)
		_check(not line.active and not line.visible, "rejected preview synchronously inactivates/hides %d" % index)
		_points(line, PackedVector2Array(), "rejected preview %d" % index)
		_check(var_to_bytes([bad, map._snapshot, map.view]) == before and map.get_child_count() == 1, "rejection changes neither input nor child count")
	for row: Array in [[0, PackedVector2Array()], [-0.0, PackedVector2Array()],
		[subnormal, PackedVector2Array()], [10, expected], [10.0, expected],
		[60, PackedVector2Array([Vector2(60, 45), Vector2(0, 45)])],
		[60.0, PackedVector2Array([Vector2(60, 45), Vector2(0, 45)])]]:
		var data: Dictionary = {"status": "valid", "closest_time_s": row[0], "active": true}
		Preview.add_trend_indicator_line(map, data)
		_check(line.active and line.visible, "closed horizon accepts finite time " + str(row[0]))
		_points(line, row[1], "time boundary " + str(row[0]))
	for snapshot: Variant in [null, [], {}, {"position": Vector2.ONE}, {"velocity": Vector2.ONE},
		{"position": "0", "velocity": Vector2.ONE}, {"position": Vector2(INF, 0), "velocity": Vector2.ONE},
		{"position": Vector2.ONE, "velocity": Vector2(NAN, 0)}, {"position": Vector2.ONE, "velocity": false},
		{"position": Vector2.ONE, "velocity": Vector2.ZERO}]:
		Preview.add_trend_indicator_line(map, good)
		map._snapshot = snapshot
		var before: PackedByteArray = var_to_bytes(snapshot)
		Preview.add_trend_indicator_line(map, good)
		_check(not line.active and not line.visible, "invalid or stationary snapshot inactivates")
		_points(line, PackedVector2Array(), "rejected snapshot")
		_check(var_to_bytes(snapshot) == before, "snapshot remains immutable")
		map._snapshot = {"position": Vector2(10, 5), "velocity": Vector2(-1, 0)}
	Preview.add_trend_indicator_line(map, good)
	_points(line, expected, "valid-invalid-valid recovery")
	_check(map.get_child_count() == 1 and map.get_node(NodePath(Preview.TREND_NODE)) == line and line.owner == null and line.mouse_filter == Control.MOUSE_FILTER_IGNORE, "same compatible child throughout")
	_check(var_to_bytes([good, map._snapshot, map.view]) == source, "all original inputs preserved")
	# Literal Liang-Barsky expectations; no copied clipping algorithm in the oracle.
	for row: Array in [
		[-10.0, 20.0, 110.0, 20.0, PackedVector2Array([Vector2(0, 20), Vector2(100, 20)])],
		[110.0, 20.0, -10.0, 20.0, PackedVector2Array([Vector2(100, 20), Vector2(0, 20)])],
		[20.0, -10.0, 20.0, 90.0, PackedVector2Array([Vector2(20, 0), Vector2(20, 80)])],
		[20.0, 90.0, 20.0, -10.0, PackedVector2Array([Vector2(20, 80), Vector2(20, 0)])],
		[-10.0, 0.0, 110.0, 0.0, PackedVector2Array([Vector2.ZERO, Vector2(100, 0)])],
		[-10.0, 80.0, 110.0, 80.0, PackedVector2Array([Vector2(0, 80), Vector2(100, 80)])],
		[0.0, -10.0, 0.0, 90.0, PackedVector2Array([Vector2.ZERO, Vector2(0, 80)])],
		[100.0, -10.0, 100.0, 90.0, PackedVector2Array([Vector2(100, 0), Vector2(100, 80)])],
		[-10.0, -10.0, 90.0, 90.0, PackedVector2Array([Vector2.ZERO, Vector2(80, 80)])],
		[-10.0, 10.0, 10.0, -10.0, PackedVector2Array()], # corner touch only
		[-10.0, -1.0, 110.0, -1.0, PackedVector2Array()],
		[101.0, -10.0, 101.0, 90.0, PackedVector2Array()],
		[-20.0, -20.0, -10.0, -10.0, PackedVector2Array()],
		[5.0, 5.0, 5.0, 5.0, PackedVector2Array()],
		[-1.0, -1.0, -1.0, -1.0, PackedVector2Array()],
		[-1e308, 40.0, 1e308, 40.0, PackedVector2Array()], # finite endpoints, overflowing dx
		[50.0, 1e308, 50.0, -1e308, PackedVector2Array()], # overflowing reversed dy
		[-1e308, -1e308, 1e308, 1e308, PackedVector2Array()],
		[NAN, 0.0, 10.0, 10.0, PackedVector2Array()],
		[0.0, INF, 10.0, 10.0, PackedVector2Array()],
		[0.0, 0.0, -INF, 10.0, PackedVector2Array()],
		[0.0, 0.0, 10.0, NAN, PackedVector2Array()]]:
		line.ship_x = row[0]
		line.ship_y = row[1]
		line.closest_x = row[2]
		line.closest_y = row[3]
		map.view = {"chart": {"origin": Vector2.ZERO, "center": Vector2.ZERO, "radius": 18, "scale": 1}}
		_points(line, row[4], "scalar clipping " + str(row.slice(0, 4)))
	for bounds: Vector2 in [Vector2.ZERO, Vector2(0, 80), Vector2(100, 0), Vector2(-1, 80), Vector2(100, -1), Vector2(NAN, 80), Vector2(100, INF)]:
		_check(Preview.TrendIndicator._clip_segment(-10, -10, 110, 90, bounds).is_empty(), "invalid clipping bounds " + str(bounds))
	_check(Preview.TrendIndicator._clip_segment(-1, -1, 2, 2, Vector2.ONE) == PackedVector2Array([Vector2.ZERO, Vector2.ONE]), "positive one-pixel bounds")
	_check(Preview.TrendIndicator._clip_segment(0, 0, 1, 1, Vector2(0.5, 0.5)) == PackedVector2Array([Vector2.ZERO, Vector2(0.5, 0.5)]), "positive fractional bounds")
	map.free()
	# A foreign occupant is never touched, replaced, renamed or reparented.
	for occupant: Node in [Node.new(), Control.new()]:
		var blocked: MapFixture = MapFixture.new()
		root.add_child(blocked)
		occupant.name = Preview.TREND_NODE
		blocked.add_child(occupant)
		occupant.owner = blocked
		occupant.set_meta("sentinel", {"keep": [1, 2]})
		var leaf: Node = Node.new()
		occupant.add_child(leaf)
		var original_properties: PackedByteArray = var_to_bytes(occupant.get_property_list())
		Preview.add_trend_indicator_line(blocked, good)
		Preview.add_trend_indicator_line(blocked, {})
		Preview.add_trend_indicator_line(blocked, good)
		_check(blocked.get_child_count() == 1 and blocked.get_node(NodePath(Preview.TREND_NODE)) == occupant and not occupant.is_queued_for_deletion(), "incompatible reserved child remains sole occupant")
		_check(occupant.get_parent() == blocked and occupant.owner == blocked and occupant.get_child_count() == 1 and leaf.get_parent() == occupant and occupant.get_meta("sentinel") == {"keep": [1, 2]} and var_to_bytes(occupant.get_property_list()) == original_properties, "foreign child identity, tree, owner and metadata preserved")
		if occupant is Control:
			_check(occupant.visible and occupant.mouse_filter == Control.MOUSE_FILTER_STOP, "foreign Control visibility and input untouched")
		blocked.free()
	var fresh: MapFixture = MapFixture.new()
	fresh.size = Vector2(100, 80)
	root.add_child(fresh)
	Preview.add_trend_indicator_line(fresh, good)
	var normal: Control = fresh.get_node(NodePath(Preview.TREND_NODE))
	Preview.add_trend_indicator_line(fresh, {})
	_check(not normal.visible and not bool(normal.get("active")), "new adapter deactivates synchronously")
	Preview.add_trend_indicator_line(fresh, good)
	Preview.add_trend_indicator_line(fresh, good)
	_check(fresh.get_child_count() == 1 and fresh.get_node(NodePath(Preview.TREND_NODE)) == normal and normal.visible and normal.owner == null and normal.mouse_filter == Control.MOUSE_FILTER_IGNORE, "normal creation and repeated recovery reuse one transparent child")
	fresh.free()
	print("PASS stage96_hazard_course_preview_stabilization checks=%d failures=%d; adapter guards, literal clipping, draw rejection and child recovery" % [checks, failures])
	quit(0 if failures == 0 else 1)
