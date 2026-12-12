extends SceneTree
## Stage99: independent literals for the reused radar window adapter; no main or simulation.
const Markers = preload("res://src/radar_hazard_course_window_markers.gd")
const CourseWindow = preload("res://src/radar_hazard_course_window.gd")
var checks: int = 0
var failures: int = 0

class MapFixture extends Control:
	var _snapshot: Variant = {"position": Vector2(10, 0), "velocity": Vector2(-1, 0)}
	var view: Variant = {"chart": {"origin": Vector2.ZERO, "center": Vector2(100, 100), "scale": 10.0, "radius": 90.0, "extent": 9.0}}
	func projection() -> Variant:
		return view

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage99 adapter: " + note)

static func _span(start: float = 7.0, end: float = 13.0) -> Dictionary:
	return {"status": "valid", "horizon_s": 60.0, "window_kind": "span", "window_start_s": start, "window_end_s": end, "window_duration_s": end - start}

func _description(map: MapFixture) -> Dictionary:
	var child: Node = map.get_node_or_null(NodePath(Markers.MARKERS_NODE))
	return child.call("projected_markers") if is_instance_valid(child) else {}

func _run() -> void:
	var map: MapFixture = MapFixture.new()
	map.size = Vector2(200, 200)
	root.add_child(map)
	var chart: Dictionary = map.view.chart.duplicate(true)
	var circle: Dictionary = {"status": "valid", "id": "hazard:0", "kind": "reef", "name": "literal", "position": Vector2.ZERO, "radius": 3.0}
	# Each expectation predates and is independent of the adapter calculation.
	for row: Array in [
		[Vector2(10, 0), Vector2(-1, 0), 3.0, "span", 7.0, 13.0, [Vector2(130, 100), Vector2(70, 100)], ["circle", "square"]],
		[Vector2(10, 3), Vector2(-1, 0), 3.0, "instant", 10.0, 10.0, [Vector2(100, 130)], ["diamond"]],
		[Vector2(10, 4), Vector2(-1, 0), 3.0, "none", null, null, [], []],
		[Vector2(3, 0), Vector2(-1, 0), 3.0, "span", 0.0, 6.0, [Vector2(130, 100), Vector2(70, 100)], ["circle", "square"]],
		[Vector2(62, 0), Vector2(-1, 0), 3.0, "span", 59.0, 60.0, [Vector2(130, 100), Vector2(120, 100)], ["circle", "square"]],
		[Vector2.ZERO, Vector2.ZERO, 3.0, "span", 0.0, 60.0, [Vector2(100, 100)], ["compound"]],
		[Vector2(3, 0), Vector2.ZERO, 3.0, "span", 0.0, 60.0, [Vector2(130, 100)], ["compound"]],
		[Vector2.ZERO, Vector2.ZERO, 0.0, "span", 0.0, 60.0, [Vector2(100, 100)], ["compound"]],
		[Vector2(10, 0), Vector2(-1, 0), 0.0, "instant", 10.0, 10.0, [Vector2(100, 100)], ["diamond"]]]:
		map._snapshot = {"position": row[0], "velocity": row[1]}
		circle.radius = row[2]
		var result: Dictionary = CourseWindow.evaluate(circle, row[0], row[1])
		_check(result.status == "valid" and result.window_kind == row[3] and result.window_start_s == row[4] and result.window_end_s == row[5], "independent literal interval " + str(row[0]))
		var source: PackedByteArray = var_to_bytes([result, map._snapshot, map.view, circle])
		Markers.update_markers(map, result)
		var description: Dictionary = _description(map)
		_check(description.get("window_kind") == row[3] and description.get("window_start_s") == row[4] and description.get("window_end_s") == row[5], "classification and exact endpoint times retained")
		var actual: Array = description.get("markers", [])
		_check(actual.size() == row[6].size(), "literal number of drawable markers")
		for index: int in range(mini(actual.size(), row[6].size())):
			_check(actual[index].position == row[6][index] and actual[index].glyph == row[7][index], "literal pixel anchor and glyph")
			if actual[index].glyph == "compound":
				_check(actual[index].times_s == [0.0, 60.0] and actual[index].label_lines == PackedStringArray(["窗起0.0s", "窗末60.0s"]) and actual[index].label_visible, "compound retains both labels and full span")
			elif actual[index].glyph == "diamond":
				_check(actual[index].label_lines == PackedStringArray(["单时刻10.0s"]), "instant label")
		_check(var_to_bytes([result, map._snapshot, map.view, circle]) == source, "all source inputs immutable")
	map._snapshot = {"position": Vector2(10, 0), "velocity": Vector2(-1, 0)}
	var good: Dictionary = _span()
	Markers.update_markers(map, good)
	var child: Control = map.get_node(NodePath(Markers.MARKERS_NODE))
	var original: Dictionary = _description(map)
	_check(original.markers[0].label_visible and not original.markers[1].label_visible, "nearby labels collide deterministically; start wins")
	var detached: Dictionary = _description(map)
	detached.markers[0].times_s[0] = 999.0
	detached.markers[0].position = Vector2.ZERO
	detached.markers.clear()
	detached.window_kind = "instant"
	_check(_description(map) == original, "description deep detached")
	for repeat: int in range(8):
		Markers.update_markers(map, good)
		_check(map.get_child_count() == 1 and map.get_child(0) == child and _description(map) == original, "repeat reuses only one child")
	_check(child.mouse_filter == Control.MOUSE_FILTER_IGNORE and child.focus_mode == Control.FOCUS_NONE and child.owner == null and child.custom_minimum_size == Vector2.ZERO and not child.is_processing() and not child.is_physics_processing() and Markers.INK == Color(0.77, 0.96, 1.0, 0.95) and Markers.WIDTH == 1.5, "fixed pale cyan outlines; no input, timer processing, ownership or layout space")
	# Off-chart endpoints are individually omitted without edge proxies.
	for row: Array in [[-8.0, 0.0, "square", Vector2(100, 100)], [0.0, 8.0, "circle", Vector2(100, 100)]]:
		map._snapshot = {"position": Vector2(row[0], 0), "velocity": Vector2((float(row[1]) - float(row[0])) / 60.0, 0)}
		# Use exact binary velocity (8/64) and a 0..64-free 0..32 window.
		map._snapshot.velocity = Vector2(0.25, 0)
		Markers.update_markers(map, _span(0, 32))
		var description: Dictionary = _description(map)
		_check(description.window_kind == "span" and description.markers.size() == 2, "near-disk endpoints can fit completely")
		if description.markers.size() == 2:
			_check(description.markers[0].position == Vector2(100 + float(row[0]) * 10, 100) and description.markers[1].position == Vector2(100 + float(row[1]) * 10, 100), "independent near-disk literal anchors")
	map._snapshot = {"position": Vector2(-9, 0), "velocity": Vector2(0.25, 0)}
	Markers.update_markers(map, _span(0, 36))
	var off: Dictionary = _description(map)
	_check(off.markers.size() == 1 and off.markers[0].glyph == "square" and off.markers[0].position == Vector2(100, 100) and off.markers[0].times_s == [36.0], "only start off disk, end stays at true center")
	map._snapshot = {"position": Vector2.ZERO, "velocity": Vector2(0.25, 0)}
	Markers.update_markers(map, _span(0, 36))
	off = _description(map)
	_check(off.markers.size() == 1 and off.markers[0].glyph == "circle" and off.markers[0].position == Vector2(100, 100), "only end off disk")
	map._snapshot = {"position": Vector2(100, 100), "velocity": Vector2.ZERO}
	Markers.update_markers(map, _span(0, 60))
	_check(_description(map).window_kind == "span" and _description(map).markers.is_empty(), "no glyph does not mean absent interval")
	# Positive durations are never reclassified, even when all pixels coincide.
	map._snapshot = {"position": Vector2.ZERO, "velocity": Vector2(1, 0)}
	Markers.update_markers(map, _span(0, 1e-12))
	var tiny: Dictionary = _description(map)
	_check(tiny.window_kind == "span" and tiny.window_duration_s == 1e-12 and tiny.markers.size() == 1 and tiny.markers[0].glyph == "compound" and tiny.markers[0].times_s == [0.0, 1e-12], "tiny positive span survives coincident projected anchors")
	map._snapshot = {"position": Vector2.ZERO, "velocity": Vector2(0.001, 0)}
	Markers.update_markers(map, _span(0, 60))
	var near: Dictionary = _description(map)
	_check(near.markers.size() == 2 and near.markers[0].glyph == "circle" and near.markers[1].glyph == "square" and near.markers[0].position != near.markers[1].position and near.markers[0].label_visible and not near.markers[1].label_visible, "distinct nearby anchors stay distinct and labels do not overlap")
	map._snapshot = {"position": Vector2(10, 0), "velocity": Vector2(-1, 0)}
	# Strict timing shapes including coercible booleans/strings.
	var invalid: Array[Dictionary] = [{}, {"status": "unavailable"}]
	for key: String in good:
		var missing: Dictionary = good.duplicate(true)
		missing.erase(key)
		invalid.append(missing)
		var bad_values: Array = [null, true, false, "7", [], {}, NAN, INF, -INF]
		for bad: Variant in bad_values:
			var fault: Dictionary = good.duplicate(true)
			fault[key] = bad
			invalid.append(fault)
	for changes: Dictionary in [{"window_kind": "instant"}, {"window_kind": "none"}, {"window_kind": "bad"}, {"horizon_s": 59}, {"window_start_s": -1}, {"window_end_s": 61}, {"window_start_s": 14}, {"window_duration_s": 0}, {"window_start_s": 7, "window_end_s": 7, "window_duration_s": 0}]:
		var fault: Dictionary = good.duplicate(true)
		fault.merge(changes, true)
		invalid.append(fault)
	for fault: Dictionary in invalid:
		Markers.update_markers(map, good)
		Markers.update_markers(map, fault)
		_check(_description(map).is_empty() and not child.visible, "invalid result clears stale geometry " + str(fault))
		Markers.update_markers(map, good)
		_check(_description(map) == original, "valid-invalid-valid immediate result recovery")
	var integer: Dictionary = {"status": "valid", "horizon_s": 60, "window_kind": "span", "window_start_s": 7, "window_end_s": 13, "window_duration_s": 6}
	Markers.update_markers(map, integer)
	_check(_description(map) == original, "finite native integer fields accepted")
	var bad_views: Array = [null, true, [], {}, {"chart": null}, {"chart": []}]
	for key: String in ["origin", "center", "scale", "radius", "extent"]:
		var missing: Dictionary = chart.duplicate(true)
		missing.erase(key)
		bad_views.append({"chart": missing})
		var values: Array = [null, true, "100", Vector3.ZERO, Vector2(NAN, 0), Vector2(0, INF)] if key in ["origin", "center"] else [null, true, false, "10", [], {}, NAN, INF, -INF, 0, -1]
		for value: Variant in values:
			var fault: Dictionary = chart.duplicate(true)
			fault[key] = value
			bad_views.append({"chart": fault})
	for view: Variant in bad_views:
		map.view = view
		_check(_description(map).is_empty(), "invalid projection never returns stale geometry")
		map.view = {"chart": chart.duplicate(true)}
		_check(_description(map) == original, "projection recovers immediately")
	for key: String in ["position", "velocity"]:
		for bad: Variant in [null, true, "0,0", Vector3.ZERO, Vector2(NAN, 0), Vector2(0, INF)]:
			var snapshot: Dictionary = {"position": Vector2(10, 0), "velocity": Vector2(-1, 0)}
			snapshot[key] = bad
			map._snapshot = snapshot
			Markers.update_markers(map, good)
			_check(_description(map).is_empty() and not child.visible, "native finite vector required: " + key)
		var missing: Dictionary = {"position": Vector2(10, 0), "velocity": Vector2(-1, 0)}
		missing.erase(key)
		map._snapshot = missing
		Markers.update_markers(map, good)
		_check(_description(map).is_empty(), "missing " + key)
	# Binary64 endpoint intermediates may exceed float32 yet still project safely.
	map._snapshot = {"position": Vector2(3e38, 0), "velocity": Vector2(3e38, 0)}
	map.view = {"chart": chart.duplicate(true)}
	map.view.chart.scale = 1e-39
	Markers.update_markers(map, _span(0, 60))
	var extreme: Dictionary = _description(map)
	_check(extreme.markers.size() == 2 and extreme.markers[1].world_x > 3.4e38 and is_equal_approx(float(extreme.markers[1].position.x), 118.3), "promoted endpoint arithmetic before Vector2 conversion")
	map.view.chart.scale = 1e308
	_check(_description(map).is_empty(), "binary64 projection overflow fails closed")
	map.view.chart.scale = 1e-39
	_check(_description(map) == extreme, "overflow recovery uses retained scalar endpoints")
	map.view = {"chart": chart.duplicate(true)}
	map._snapshot = {"position": Vector2(10, 0), "velocity": Vector2(-1, 0)}
	Markers.update_markers(map, good)
	map.size = Vector2(400, 300)
	map.view.chart.center = Vector2(200, 150)
	map.view.chart.scale = 20
	map.view.chart.radius = 140
	map.view.chart.extent = 7
	await process_frame
	var resized: Dictionary = _description(map)
	_check(resized.markers.size() == 2 and resized.markers[0].position == Vector2(260, 150) and resized.markers[1].position == Vector2(140, 150), "resize reprojection from retained world scalars")
	_check(resized.markers[0].label_visible and resized.markers[1].label_visible, "separated labels fit after resize")
	Markers.update_markers(map, {})
	_check(_description(map).is_empty() and child.endpoints.is_empty(), "off clears retained geometry synchronously")
	map.size = Vector2(200, 200)
	map.view = {"chart": chart.duplicate(true)}
	map._snapshot = {"position": Vector2(10, 0), "velocity": Vector2(-1, 0)}
	Markers.update_markers(map, good)
	var none: Dictionary = {"status": "valid", "horizon_s": 60, "window_kind": "none", "window_start_s": null, "window_end_s": null, "window_duration_s": 0}
	Markers.update_markers(map, none)
	_check(_description(map).get("window_kind") == "none" and _description(map).get("markers", [1]).is_empty(), "valid none clears previous span without inventing endpoints")
	for change: Dictionary in [{"window_start_s": 0}, {"window_end_s": 60}, {"window_duration_s": 1}, {"window_duration_s": false}]:
		var fault: Dictionary = none.duplicate(true)
		fault.merge(change, true)
		Markers.update_markers(map, fault)
		_check(_description(map).is_empty(), "strict none invariant")
	for time: int in [0, 60]:
		var instant: Dictionary = {"status": "valid", "horizon_s": 60, "window_kind": "instant", "window_start_s": time, "window_end_s": time, "window_duration_s": 0}
		map._snapshot = {"position": Vector2.ZERO, "velocity": Vector2.ZERO}
		Markers.update_markers(map, instant)
		_check(_description(map).window_kind == "instant" and _description(map).markers[0].glyph == "diamond" and _description(map).markers[0].times_s == [float(time)], "closed horizon endpoint instant accepted")
		instant.window_duration_s = 1
		Markers.update_markers(map, instant)
		_check(_description(map).is_empty(), "instant must have zero duration")
	map._snapshot = {"position": Vector2(10, 0), "velocity": Vector2(-1, 0)}
	Markers.update_markers(map, good)
	map.view.chart.radius = 17.99
	_check(_description(map).is_empty(), "minimum chart radius respected")
	map.view.chart = chart.duplicate(true)
	map.view.chart.center = Vector2(-1, 100)
	_check(_description(map).is_empty(), "out-of-control chart center rejected")
	map.view.chart = chart.duplicate(true)
	# A disk extending past the control cannot make an incomplete glyph visible.
	map.view.chart.center = Vector2(5, 100)
	map.view.chart.radius = 1000
	map._snapshot = {"position": Vector2.ZERO, "velocity": Vector2.ZERO}
	Markers.update_markers(map, _span(0, 60))
	_check(_description(map).window_kind == "span" and _description(map).markers.is_empty(), "complete glyph must also fit Control bounds")
	map.view.chart = chart.duplicate(true)
	map._snapshot = {"position": Vector2(0, 8), "velocity": Vector2.ZERO}
	Markers.update_markers(map, _span(0, 60))
	var label_edge: Dictionary = _description(map)
	_check(label_edge.markers.size() == 1 and not label_edge.markers[0].label_visible and label_edge.markers[0].times_s == [0.0, 60.0], "edge glyph retains exact times when bounded label is omitted")
	map.view.chart = chart.duplicate(true)
	Markers.update_markers(map, {})
	map.view = {"chart": chart.duplicate(true)}
	map._snapshot = {"position": Vector2.ZERO, "velocity": Vector2(0.25, 0)}
	# End square center is (184.08,100). Path corner is (189.08,105),
	# but its outer stroke corner (189.83,105.75) lies beyond radius 90.
	Markers.update_markers(map, _span(0, 33.632))
	var rim: Dictionary = _description(map)
	_check(rim.markers.size() == 1 and rim.markers[0].glyph == "circle" and rim.markers[0].position == Vector2(100, 100), "square outer stroke corners must fit the disk")
	Markers.update_markers(map, _span(0, 33.2))
	rim = _description(map)
	_check(rim.markers.size() == 2 and rim.markers[1].position == Vector2(183, 100), "complete square immediately inside rim still draws at true anchor")
	Markers.update_markers(map, {})
	var blocked: MapFixture = MapFixture.new()
	blocked.size = Vector2(200, 200)
	root.add_child(blocked)
	var reserved: Label = Label.new()
	reserved.name = Markers.MARKERS_NODE
	reserved.text = "untouched"
	blocked.add_child(reserved)
	Markers.update_markers(blocked, good)
	Markers.update_markers(blocked, {})
	_check(blocked.get_child_count() == 1 and blocked.get_child(0) == reserved and reserved.text == "untouched" and not reserved.is_queued_for_deletion(), "incompatible reserved child untouched")
	map.free()
	blocked.free()
	await process_frame
	print("PASS stage99_hazard_course_window_markers checks=%d failures=%d; independent literal geometry and strict adapter checks" % [checks, failures])
	quit(0 if failures == 0 else 1)
