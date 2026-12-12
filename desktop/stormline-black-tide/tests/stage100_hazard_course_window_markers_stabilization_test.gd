extends SceneTree
## Adapter-only literal/analytic boundaries; no game scene or copied application suite.
const Markers = preload("res://src/radar_hazard_course_window_markers.gd")
var checks: int = 0
var failures: int = 0

class MapFixture extends Control:
	# Variant properties accept malformed fixtures without unsupported engine assignments.
	var _snapshot: Variant = {"position": Vector2(8, 4), "velocity": Vector2(-2, -1)}
	var view: Variant = {"chart": {"origin": Vector2.ZERO, "center": Vector2(100, 100), "scale": 1.0, "radius": 90.0, "extent": 90.0}}
	func projection() -> Variant:
		return view

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage100 adapter: " + note)

static func _span(start: float = 0.0, end: float = 2.0) -> Dictionary:
	return {"status": "valid", "horizon_s": 60.0, "window_kind": "span", "window_start_s": start, "window_end_s": end, "window_duration_s": end - start}

func _description(map: MapFixture) -> Dictionary:
	var child: Node = map.get_node_or_null(NodePath(Markers.MARKERS_NODE))
	return child.call("projected_markers") if is_instance_valid(child) else {}

func _update(map: MapFixture, data: Dictionary, note: String) -> Dictionary:
	var before: PackedByteArray = var_to_bytes([data, map._snapshot, map.view])
	Markers.update_markers(map, data)
	var result: Dictionary = _description(map)
	_check(var_to_bytes([data, map._snapshot, map.view]) == before, note + " update/read inputs immutable")
	return result

func _read(map: MapFixture, note: String) -> Dictionary:
	var before: PackedByteArray = var_to_bytes([map._snapshot, map.view])
	var result: Dictionary = _description(map)
	_check(var_to_bytes([map._snapshot, map.view]) == before, note + " projection inputs immutable")
	return result

func _same_child(map: MapFixture, child: Control) -> bool:
	return map.get_child_count() == 1 and map.get_node_or_null(NodePath(Markers.MARKERS_NODE)) == child

func _control_boundaries(map: MapFixture, child: Control, original: Dictionary) -> void:
	# Only finite, supported Control sizes are assigned. Zero is legal but undrawable.
	for bounds: Vector2 in [Vector2.ZERO, Vector2(0, 200), Vector2(200, 0), Vector2(65536, 200), Vector2(200, 65536), Vector2(65536, 65536), Vector2(65537, 200), Vector2(200, 65537)]:
		map.size = bounds
		await process_frame
		var description: Dictionary = _read(map, "size " + str(bounds))
		var valid: bool = bounds.x > 0.0 and bounds.y > 0.0 and bounds.x <= 65536.0 and bounds.y <= 65536.0
		_check(child.size == bounds and _same_child(map, child) and (description == original if valid else description.is_empty()), "inclusive finite size bounds; no stale description " + str(bounds))
	map.size = Vector2(200, 200)
	await process_frame
	_check(_description(map) == original and _same_child(map, child), "normal size restores retained world endpoints")

func _center_boundaries(map: MapFixture, child: Control, original: Dictionary) -> void:
	for row: Array in [[Vector2(0, 100), true], [Vector2(200, 100), true], [Vector2(100, 0), true], [Vector2(100, 200), true], [Vector2(-0.001953125, 100), false], [Vector2(200.001953125, 100), false], [Vector2(100, -0.001953125), false], [Vector2(100, 200.001953125), false]]:
		map.view.chart.center = row[0]
		var description: Dictionary = _read(map, "center " + str(row[0]))
		_check(_same_child(map, child) and (description.get("window_kind") == "span" if row[1] else description.is_empty()), "chart center inclusive Control bounds " + str(row[0]))
	map.view.chart.center = Vector2(100, 100)
	_check(_description(map) == original, "valid chart center recovers without refreshing inputs")

func _glyph_boundaries(map: MapFixture, child: Control) -> void:
	# Independent stroke envelopes: circle 5.75; compound 6.75; square corner
	# (d+5.75,5.75); diamond axial reach 6+1.5/sqrt(2).
	# Columns: glyph, disk in/out radial offset, Control in/out edge distance.
	for row: Array in [["circle", 84.25, 84.251953125, 5.75, 5.748046875], ["square", 84.0, 84.125, 5.75, 5.748046875], ["diamond", 82.9375, 82.94140625, 7.0625, 7.05859375], ["compound", 83.25, 83.251953125, 6.75, 6.748046875]]:
		var glyph: String = row[0]
		for axis: int in range(2):
			for direction: float in [-1.0, 1.0]:
				for boundary: String in ["disk", "Control"]:
					map.view.chart.radius = 90.0 if boundary == "disk" else 1000.0
					for outside: int in range(2):
						var offset: Vector2 = Vector2.ZERO
						var distance: float = float(row[1 + outside]) if boundary == "disk" else 100.0 - float(row[3 + outside])
						offset[axis] = direction * distance
						var data: Dictionary = _span(0, 1)
						if glyph == "circle":
							map._snapshot = {"position": offset, "velocity": Vector2(4096, 0)}
						elif glyph == "square":
							map._snapshot = {"position": offset - Vector2(4096, 0), "velocity": Vector2(4096, 0)}
						else:
							map._snapshot = {"position": offset, "velocity": Vector2.ZERO}
							if glyph == "diamond":
								data = {"status": "valid", "horizon_s": 60.0, "window_kind": "instant", "window_start_s": 0.0, "window_end_s": 0.0, "window_duration_s": 0.0}
						var note: String = "%s %s axis=%d direction=%s outside=%d" % [glyph, boundary, axis, direction, outside]
						var description: Dictionary = _update(map, data, note)
						var actual: Array = description.get("markers", [])
						var expected_times: Array = [0.0, 1.0] if glyph == "compound" else ([1.0] if glyph == "square" else [0.0])
						var fits: bool = actual.is_empty() if outside == 1 else (actual.size() == 1 and actual[0].glyph == glyph and actual[0].position == Vector2(100, 100) + offset and actual[0].times_s == expected_times)
						_check(fits and description.get("window_kind") == data.window_kind and _same_child(map, child), note + " whole stroke fits or independently omits endpoint without stale glyph")
	map.view.chart.radius = 90.0

func _conversion_boundaries(map: MapFixture, child: Control) -> void:
	map._snapshot = {"position": Vector2.ZERO, "velocity": Vector2(4, 0)}
	# Scalar 184.2500002 exceeds the 184.25 circle limit, but rounds onto it.
	_check(Vector2(184.2500002, 100).x == 184.25, "preconversion fixture rounds inward to exact rim")
	var description: Dictionary = _update(map, _span(21.06250005, 60), "scalar outside / converted inside")
	_check(description.get("window_kind") == "span" and description.get("markers", [1]).is_empty(), "scalar glyph check rejects before inward Vector2 rounding")
	# Scalar 184.250009 fits the 184.25001 limit, then rounds beyond it.
	map.view.chart.radius = 90.00001
	_check(float(Vector2(184.250009, 100).x) > 184.25001, "postconversion fixture rounds outward past rim")
	description = _update(map, _span(21.06250225, 60), "scalar inside / converted outside")
	_check(description.get("window_kind") == "span" and description.get("markers", [1]).is_empty() and _same_child(map, child), "converted glyph check rejects outward Vector2 rounding")
	map.view.chart.radius = 90.0

func _overflow_recovery(map: MapFixture, child: Control) -> void:
	for axis: int in range(2):
		var large: Vector2 = Vector2.ZERO
		large[axis] = 3e38
		map._snapshot = {"position": large, "velocity": large}
		map.view.chart.scale = 1e-39
		var original: Dictionary = _update(map, _span(0, 60), "large world axis=%d" % axis)
		var expected_start: Vector2 = Vector2(100.3, 100) if axis == 0 else Vector2(100, 100.3)
		var expected_end: Vector2 = Vector2(118.3, 100) if axis == 0 else Vector2(100, 118.3)
		var actual: Array = original.get("markers", [])
		_check(actual.size() == 2 and actual[0].position == expected_start and actual[1].position == expected_end and actual[0].times_s == [0.0] and actual[1].times_s == [60.0], "analytic 61x world displacement safely projects on axis=%d" % axis)
		var retained: PackedByteArray = var_to_bytes(child.endpoints)
		map.view.chart.scale = 1e308
		_check(_read(map, "overflow axis=%d" % axis).is_empty() and _same_child(map, child), "binary64 overflow clears entire description on axis=%d" % axis)
		map.view.chart.scale = 1e-39
		_check(_read(map, "recovery axis=%d" % axis) == original and var_to_bytes(child.endpoints) == retained and _same_child(map, child), "overflow recovery reprojects unchanged scalar endpoints on axis=%d" % axis)

func _run() -> void:
	var map: MapFixture = MapFixture.new()
	map.size = Vector2(200, 200)
	root.add_child(map)
	var good: Dictionary = _span()
	for data: Dictionary in [{}, {"status": "unavailable"}, {"status": "valid"}, {"status": "valid", "horizon_s": 60.0, "window_kind": "span", "window_start_s": 0.0, "window_end_s": 2.0, "window_duration_s": true}]:
		_check(_update(map, data, "timing before first use").is_empty() and map.get_child_count() == 0, "invalid timing before first use allocates no child")
	var malformed: Array = [null, false, 0, 1.0, "snapshot", [], [{"position": Vector2.ZERO}], Vector2.ZERO, {}]
	for snapshot: Variant in malformed:
		map._snapshot = snapshot
		_check(_update(map, good, "snapshot before first use").is_empty() and map.get_child_count() == 0, "malformed top-level snapshot before first use allocates no child")
	map._snapshot = {"position": Vector2(8, 4), "velocity": Vector2(-2, -1)}
	var original: Dictionary = _update(map, good, "first valid use")
	var child: Control = map.get_node(NodePath(Markers.MARKERS_NODE))
	var actual: Array = original.get("markers", [])
	_check(actual.size() == 2 and actual[0].position == Vector2(108, 104) and actual[1].position == Vector2(104, 102), "independent literal first-use anchors")
	for snapshot: Variant in malformed:
		map._snapshot = snapshot
		_check(_update(map, good, "malformed snapshot after use").is_empty() and not child.visible and child.endpoints.is_empty() and child.timing.is_empty() and _same_child(map, child), "malformed top-level snapshot clears stale retained data")
		map._snapshot = {"position": Vector2(8, 4), "velocity": Vector2(-2, -1)}
		_check(_update(map, good, "snapshot recovery") == original and _same_child(map, child), "valid-invalid-valid restores same child and exact description")
	await _control_boundaries(map, child, original)
	_center_boundaries(map, child, original)
	_glyph_boundaries(map, child)
	_conversion_boundaries(map, child)
	_overflow_recovery(map, child)
	var detached: Dictionary = _description(map)
	var retained_description: Dictionary = _description(map)
	detached.markers[0].times_s[0] = 59.0
	detached.markers[0].label_lines[0] = "caller edit"
	detached.markers.clear()
	_check(_description(map) == retained_description and _same_child(map, child), "descriptions remain detached after all invalid/recovery transitions")
	map.free()
	await process_frame
	print("PASS stage100_hazard_course_window_markers_stabilization checks=%d failures=%d; independent scalar, stroke and lifecycle boundaries" % [checks, failures])
	quit(0 if failures == 0 else 1)
