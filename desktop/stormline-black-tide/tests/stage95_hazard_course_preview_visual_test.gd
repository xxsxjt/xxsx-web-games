extends SceneTree
## Independent world/pixel oracles; only the disposable draw adapter is mocked.
const Preview = preload("res://src/radar_hazard_course_preview.gd")
var checks: int = 0
var failures: int = 0

class MapFixture extends Control:
	var _snapshot: Dictionary = {}
	var chart: Dictionary = {"origin": Vector2.ZERO, "center": Vector2(180, 150), "radius": 120.0, "scale": 1.0}
	func projection() -> Dictionary:
		return {"chart": chart.duplicate(true)}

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
		printerr("FAIL Stage95 visual: " + note)

func _selected(center: Vector2 = Vector2.ZERO) -> Dictionary:
	return {"status": "valid", "id": "hazard:0", "kind": "reef", "name": "北岸礁・Δ🧭", "position": center, "radius": 3.0}

func _run() -> void:
	_check(Preview.TREND_COLOR == Color(1.0, 0.8, 0.0, 0.7), "specified amber and alpha")
	_check(Preview.TREND_WIDTH == 2.0, "two-pixel width")
	_check(Preview.TREND_DASH_LENGTH == 6.0, "thin dashed style")
	_check(Preview.unavailable() == {"status": "unavailable", "text": "直航圈距预览不可用"}, "existing closed schema")
	Preview.add_trend_indicator_line(null, {})
	_check(root.get_child_count() == 0, "null map creates nothing")
	var plain: Node = Node.new()
	Preview.add_trend_indicator_line(plain, {"status": "valid", "closest_time_s": 10.0})
	_check(plain.get_child_count() == 0, "unsupported Node ignored")
	plain.free()
	var map: MapFixture = MapFixture.new()
	map.size = Vector2(800, 600)
	root.add_child(map)
	var line: DrawRecorder = DrawRecorder.new()
	line.name = Preview.TREND_NODE
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(line)
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# 3 translations x 4 scales x 4 independent literal courses, 20 checks each.
	for offset: Vector2 in [Vector2.ZERO, Vector2(40, -20), Vector2(-11, 23)]:
		for scale: float in [0.5, 1.0, 2.0, 3.0]:
			for row: Array in [
				[Vector2(10, 5), Vector2(-1, 0), 10.0, Vector2(0, 5), 2.0],
				[Vector2(10, 3), Vector2(-1, 0), 10.0, Vector2(0, 3), 0.0],
				[Vector2(10, 0), Vector2(-1, 0), 10.0, Vector2.ZERO, -3.0],
				[Vector2(100, 0), Vector2(-1, 0), 60.0, Vector2(40, 0), 37.0]]:
				var selected: Dictionary = _selected(offset)
				var ship: Vector2 = Vector2(row[0]) + offset
				var end: Vector2 = Vector2(row[3]) + offset
				map._snapshot = {"position": ship, "velocity": row[1]}
				map.chart.origin = offset
				map.chart.scale = scale
				var source: PackedByteArray = var_to_bytes([selected, map._snapshot])
				var data: Dictionary = Preview.evaluate(selected, ship, row[1])
				var before: PackedByteArray = var_to_bytes(data)
				_check(data.status == "valid" and data.size() == 10, "valid unchanged scalar schema")
				_check(data.closest_time_s == row[2], "literal closest time")
				_check(data.minimum_signed_clearance_m == row[4], "literal signed minimum, including circle crossing")
				_check("60秒直航" in data.text, "compact caption retained")
				_check("60秒直航假设" in data.tooltip, "explicit frozen course assumption")
				_check("最小有符号圈距" in data.tooltip and "最小圆心距减半径" in data.tooltip and "圈外为正、圈上为零、圈内为负" in data.tooltip, "signed clearance semantics")
				_check(data.tooltip.begins_with(selected.name + "\n") and "保持当前地速" in data.tooltip and "不是到圆周的最小绝对距离" in data.tooltip and "实际碰撞判断" in data.tooltip, "Unicode and honest tooltip")
				Preview.add_trend_indicator_line(map, data)
				_check(map.get_node(NodePath(Preview.TREND_NODE)) == line and map.get_child_count() == 1, "one reused adapter")
				_check(line.active and line.visible, "active moving preview visible")
				_check(line.mouse_filter == Control.MOUSE_FILTER_IGNORE and line.owner == null, "input-transparent and not scene-persistent")
				_check(line.ship_x == float(ship.x) and line.ship_y == float(ship.y), "starts at actual ship")
				_check(line.closest_x == float(end.x) and line.closest_y == float(end.y), "ends at closest course point, not circumference")
				var points: PackedVector2Array = line.projected_points()
				_check(points.size() == 2, "drawable two-point segment")
				var expected_start: Vector2 = Vector2(180, 150) + Vector2(row[0]) * scale
				var expected_end: Vector2 = Vector2(180, 150) + Vector2(row[3]) * scale
				_check(points.size() == 2 and points[0].is_equal_approx(expected_start), "literal north-up pixel start")
				_check(points.size() == 2 and points[1].is_equal_approx(expected_end), "literal north-up pixel end")
				line.calls.clear()
				line._draw()
				_check(line.calls == [PackedVector2Array([expected_start, expected_end])], "draw dispatch uses projected segment")
				_check(var_to_bytes(data) == before and var_to_bytes([selected, map._snapshot]) == source, "all caller data immutable")
				Preview.add_trend_indicator_line(map, {})
				_check(not line.visible and not line.active, "close clears visibility synchronously")
				_check(line.projected_points().is_empty(), "close clears projected segment")
				line._draw()
				_check(line.calls.size() == 1, "closed preview never dispatches drawing")
	# Every malformed preview clears an already valid line, without mutating it.
	var bad_previews: Array = [{}, Preview.unavailable(), {"status": "valid"},
		{"status": "valid", "closest_time_s": null}, {"status": "valid", "closest_time_s": true},
		{"status": "valid", "closest_time_s": "10"}, {"status": "valid", "closest_time_s": []},
		{"status": "valid", "closest_time_s": {}}, {"status": "valid", "closest_time_s": Vector2.ONE},
		{"status": "valid", "closest_time_s": NAN}, {"status": "valid", "closest_time_s": INF},
		{"status": "valid", "closest_time_s": -INF}, {"status": "valid", "closest_time_s": -1.0},
		{"status": "valid", "closest_time_s": 60.01}, {"status": "valid", "closest_time_s": 10.0, "active": false},
		{"status": "unavailable", "closest_time_s": 10.0}, {"status": false, "closest_time_s": 10.0},
		{"status": null, "closest_time_s": 10.0}, {"status": "VALID", "closest_time_s": 10.0},
		{"status": "valid", "closest_time_s": -0.01}]
	map.chart.origin = Vector2.ZERO
	map.chart.scale = 1.0
	var good: Dictionary = Preview.evaluate(_selected(), Vector2(10, 5), Vector2(-1, 0))
	for bad: Dictionary in bad_previews:
		map._snapshot = {"position": Vector2(10, 5), "velocity": Vector2(-1, 0)}
		Preview.add_trend_indicator_line(map, good)
		var before: PackedByteArray = var_to_bytes(bad)
		Preview.add_trend_indicator_line(map, bad)
		_check(not line.visible and not line.active and line.projected_points().is_empty(), "invalid data removes old line " + str(bad))
		_check(var_to_bytes(bad) == before and map.get_child_count() == 1, "rejection is read-only and does not accumulate nodes")
	var bad_snapshots: Array = [{}, {"position": Vector2.ONE}, {"velocity": Vector2.ONE},
		{"position": null, "velocity": Vector2.ONE}, {"position": "0,0", "velocity": Vector2.ONE},
		{"position": Vector2(NAN, 0), "velocity": Vector2.ONE}, {"position": Vector2(INF, 0), "velocity": Vector2.ONE},
		{"position": Vector2.ONE, "velocity": null}, {"position": Vector2.ONE, "velocity": "1,0"},
		{"position": Vector2.ONE, "velocity": Vector3.ONE}, {"position": Vector2.ONE, "velocity": Vector2(NAN, 0)},
		{"position": Vector2.ONE, "velocity": Vector2(0, INF)}]
	for snapshot: Dictionary in bad_snapshots:
		map._snapshot = {"position": Vector2(10, 5), "velocity": Vector2(-1, 0)}
		Preview.add_trend_indicator_line(map, good)
		map._snapshot = snapshot
		var before: PackedByteArray = var_to_bytes(snapshot)
		Preview.add_trend_indicator_line(map, good)
		_check(not line.visible and not line.active and line.projected_points().is_empty(), "invalid source clears line")
		_check(var_to_bytes(snapshot) == before, "invalid source unchanged")
	# A stationary preview still has a valid readout; a receding/tangential
	# course has t=0 and draws no artificial direction or zero-length dash.
	for velocity: Vector2 in [Vector2.ZERO, Vector2(1, 0), Vector2(0, 1), Vector2(-0.0, -0.0)]:
		map._snapshot = {"position": Vector2(10, 0), "velocity": velocity}
		var data: Dictionary = Preview.evaluate(_selected(), Vector2(10, 0), velocity)
		Preview.add_trend_indicator_line(map, data)
		_check(data.status == "valid" and data.closest_time_s == 0.0, "static/current-point readout valid")
		_check(data.minimum_signed_clearance_m == 7.0, "static clearance retained")
		_check(line.active == (velocity != Vector2.ZERO) and line.visible == line.active, "only exact nonzero velocity enables adapter")
		_check(line.projected_points().is_empty(), "degenerate course creates no invented trend")
	for row: Array in [
		[-100.0, 120.0, 300.0, 120.0, PackedVector2Array([Vector2(0, 120), Vector2(300, 120)])],
		[20.0, -50.0, 20.0, 300.0, PackedVector2Array([Vector2(20, 0), Vector2(20, 240)])],
		[-20.0, -20.0, -10.0, -10.0, PackedVector2Array()],
		[100.0, 100.0, 100.0, 100.0, PackedVector2Array()]]:
		var points: PackedVector2Array = Preview.TrendIndicator._clip_segment(row[0], row[1], row[2], row[3], Vector2(320, 240))
		var expected: PackedVector2Array = row[4]
		_check(points.size() == expected.size(), "clipped segment cardinality")
		_check(points == expected, "independent literal clipping endpoints")
		var finite: bool = true
		var bounded: bool = true
		for point: Vector2 in points:
			finite = finite and point.is_finite()
			bounded = bounded and point.x >= 0.0 and point.x <= 320.0 and point.y >= 0.0 and point.y <= 240.0
		_check(finite, "finite pixels only")
		_check(bounded, "dashes bounded by chart size")
	map.free()
	print("PASS stage95_hazard_course_preview_visual checks=%d failures=%d; literal geometry, draw dispatch, tooltip and closed-state invariants" % [checks, failures])
	quit(0 if failures == 0 else 1)
