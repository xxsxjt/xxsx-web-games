extends RefCounted
## Presentation only: consume Stage97's interval, never recompute intersections.
const MARKERS_NODE: StringName = &"HazardCourseWindowMarkers"
const INK: Color = Color(0.77, 0.96, 1.0, 0.95)
const WIDTH: float = 1.5
const HALF_STROKE: float = WIDTH * 0.5
const CIRCLE_RADIUS: float = 5.0
const SQUARE_HALF: float = 5.0
const DIAMOND_RADIUS: float = 6.0
const COMPOUND_RADIUS: float = 6.0
const LABEL_WIDTH: float = 72.0
const LABEL_LINE_HEIGHT: float = 14.0
const FONT_SIZE: int = 10
const MAX_CONTROL_PX: float = 65536.0


static func _timing(data: Dictionary) -> Dictionary:
	if not data.get("status") is String or data.status != "valid":
		return {}
	for key: String in ["horizon_s", "window_duration_s"]:
		if not WindowMarkers.number(data.get(key)):
			return {}
	if float(data.horizon_s) != 60.0 or not data.get("window_kind") is String:
		return {}
	var kind: String = data.window_kind
	var duration: float = float(data.window_duration_s)
	if kind == "none":
		if not data.has("window_start_s") or not data.has("window_end_s") or data.window_start_s != null or data.window_end_s != null or duration != 0.0:
			return {}
		return {"window_kind": kind, "window_start_s": null, "window_end_s": null, "window_duration_s": 0.0}
	if kind not in ["instant", "span"] or not WindowMarkers.number(data.get("window_start_s")) or not WindowMarkers.number(data.get("window_end_s")):
		return {}
	var start: float = float(data.window_start_s)
	var end: float = float(data.window_end_s)
	if start < 0.0 or end > 60.0 or start > end or duration != end - start:
		return {}
	if (kind == "instant" and (start != end or duration != 0.0)) or (kind == "span" and (start >= end or duration <= 0.0)):
		return {}
	return {"window_kind": kind, "window_start_s": start, "window_end_s": end, "window_duration_s": duration}


class WindowMarkers extends Control:
	var timing: Dictionary = {}
	# Scalar WORLD endpoints survive resize without cached pixel coordinates.
	var endpoints: Array[Dictionary] = []

	static func number(value: Variant) -> bool:
		return (value is int or value is float) and is_finite(float(value))

	func clear() -> void:
		timing = {}
		endpoints.clear()
		hide()
		queue_redraw()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	static func _disk(x: float, y: float, chart: Dictionary, radius: float) -> bool:
		var dx: float = absf(x - float(chart.center.x))
		var dy: float = absf(y - float(chart.center.y))
		if not is_finite(dx) or not is_finite(dy) or radius < 0.0 or maxf(dx, dy) > radius:
			return false
		if radius == 0.0:
			return dx == 0.0 and dy == 0.0
		var normalized_x: float = dx / radius
		var normalized_y: float = dy / radius
		return normalized_x * normalized_x + normalized_y * normalized_y <= 1.0

	func _point_fits(x: float, y: float, chart: Dictionary, inset: float = 0.0) -> bool:
		return is_finite(x) and is_finite(y) and x >= inset and y >= inset and x <= float(size.x) - inset and y <= float(size.y) - inset and _disk(x, y, chart, float(chart.radius) - inset)

	func _glyph_fits(x: float, y: float, glyph: String, chart: Dictionary) -> bool:
		var half: float = DIAMOND_RADIUS if glyph == "diamond" else SQUARE_HALF + HALF_STROKE
		if glyph in ["circle", "compound"]:
			var radius: float = COMPOUND_RADIUS if glyph == "compound" else CIRCLE_RADIUS
			if not _point_fits(x, y, chart, radius + HALF_STROKE):
				return false
			if glyph == "circle":
				return true
		var offsets: Array[Vector2] = [Vector2(-half, -half), Vector2(half, -half), Vector2(half, half), Vector2(-half, half)]
		if glyph == "diamond":
			offsets = [Vector2(0, -half), Vector2(half, 0), Vector2(0, half), Vector2(-half, 0)]
		var inset: float = WIDTH * sqrt(0.5) if glyph == "diamond" else 0.0
		for offset: Vector2 in offsets:
			# Square corners include both outward half-strokes. Diamond joins
			# are bounded by the miter radius at its 90-degree vertices.
			if not _point_fits(x + float(offset.x), y + float(offset.y), chart, inset):
				return false
		return true

	func _rect_fits(rect: Rect2, chart: Dictionary) -> bool:
		for corner: Vector2 in [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y)]:
			if not _point_fits(float(corner.x), float(corner.y), chart):
				return false
		return true

	static func _seconds(time: float) -> String:
		return "<0.1" if time > 0.0 and time < 0.1 else "%.1f" % time

	func _validated_chart(map: Node) -> Dictionary:
		var view: Variant = map.call("projection")
		if not view is Dictionary or not view.get("chart") is Dictionary:
			return {}
		var chart: Dictionary = view.chart
		if not chart.get("origin") is Vector2 or not chart.get("center") is Vector2:
			return {}
		var origin: Vector2 = chart.origin
		var center: Vector2 = chart.center
		if not origin.is_finite() or not center.is_finite():
			return {}
		for key: String in ["scale", "radius", "extent"]:
			if not number(chart.get(key)) or float(chart[key]) <= 0.0:
				return {}
		if float(chart.radius) < 18.0 or center.x < 0.0 or center.y < 0.0 or center.x > size.x or center.y > size.y:
			return {}
		return chart

	func _project_endpoint(endpoint: Dictionary, chart: Dictionary) -> Dictionary:
		var origin: Vector2 = chart.origin
		var center: Vector2 = chart.center
		var x: float = float(center.x) + (float(endpoint.x) - float(origin.x)) * float(chart.scale)
		var y: float = float(center.y) + (float(endpoint.y) - float(origin.y)) * float(chart.scale)
		if not is_finite(x) or not is_finite(y):
			return {} # Never retain stale geometry after unsafe arithmetic.
		var point: Dictionary = {"x": x, "y": y}
		if _point_fits(x, y, chart):
			point["position"] = Vector2(x, y) # Construct after finite/bounds checks.
		return point

	func _place_labels(markers: Array[Dictionary], chart: Dictionary) -> void:
		# At most two fixed label rectangles. Start wins collisions; anchors stay.
		var labels: Array[Rect2] = []
		for marker: Dictionary in markers:
			var rect: Rect2 = Rect2(marker.position + Vector2(-LABEL_WIDTH * 0.5, 9.0), Vector2(LABEL_WIDTH, LABEL_LINE_HEIGHT * marker.label_lines.size()))
			var fits: bool = _rect_fits(rect, chart)
			for other: Dictionary in markers:
				fits = fits and not rect.intersects(Rect2(other.position - Vector2(8, 8), Vector2(16, 16)))
			for occupied: Rect2 in labels:
				fits = fits and not rect.intersects(occupied)
			if fits:
				marker.label_visible = true
				marker.label_rect = rect
				labels.append(rect)

	## Detached actual drawing description. Interval survives off-chart omissions.
	func projected_markers() -> Dictionary:
		var map: Node = get_parent()
		if timing.is_empty() or not visible or not is_instance_valid(map) or not map.has_method("projection") or not size.is_finite() or size.x <= 0.0 or size.y <= 0.0 or size.x > MAX_CONTROL_PX or size.y > MAX_CONTROL_PX:
			return {}
		var chart: Dictionary = _validated_chart(map)
		if chart.is_empty():
			return {}
		var raw: Array[Dictionary] = []
		for endpoint: Dictionary in endpoints:
			var point: Dictionary = _project_endpoint(endpoint, chart)
			if point.is_empty():
				return {}
			raw.append(point)
		var markers: Array[Dictionary] = []
		var compound: bool = raw.size() == 2 and raw[0].has("position") and raw[1].has("position") and raw[0].position == raw[1].position
		for index: int in range(raw.size()):
			if compound and index == 1:
				continue
			var glyph: String = "compound" if compound else ("diamond" if timing.window_kind == "instant" else ("circle" if index == 0 else "square"))
			var point: Dictionary = raw[index]
			if not point.has("position") or not _glyph_fits(point.x, point.y, glyph, chart):
				continue
			var at: Vector2 = point.position
			# Vector2 conversion may cross a boundary; both fit checks are required.
			if not _glyph_fits(float(at.x), float(at.y), glyph, chart):
				continue
			var times: Array = [timing.window_start_s, timing.window_end_s] if compound else [timing.window_start_s if index == 0 else timing.window_end_s]
			var lines: PackedStringArray = PackedStringArray()
			if compound:
				lines = PackedStringArray(["窗起" + _seconds(times[0]) + "s", "窗末" + _seconds(times[1]) + "s"])
			else:
				lines.append(("单时刻" if glyph == "diamond" else ("窗起" if index == 0 else "窗末")) + _seconds(times[0]) + "s")
			markers.append({"glyph": glyph, "position": at, "times_s": times, "world_x": endpoints[index].x, "world_y": endpoints[index].y,
				"label_lines": lines, "label_visible": false, "label_rect": Rect2()})
		_place_labels(markers, chart)
		var result: Dictionary = timing.duplicate(true)
		result["markers"] = markers
		return result

	func _draw() -> void:
		var description: Dictionary = projected_markers()
		for marker: Dictionary in description.get("markers", []):
			var at: Vector2 = marker.position
			var glyph: String = marker.glyph
			if glyph in ["circle", "compound"]:
				draw_arc(at, COMPOUND_RADIUS if glyph == "compound" else CIRCLE_RADIUS, 0.0, TAU, 32, INK, WIDTH, true)
			if glyph in ["square", "compound"]:
				draw_rect(Rect2(at - Vector2(SQUARE_HALF, SQUARE_HALF), Vector2(SQUARE_HALF * 2.0, SQUARE_HALF * 2.0)), INK, false, WIDTH)
			if glyph == "diamond":
				draw_polyline(PackedVector2Array([at + Vector2(0, -DIAMOND_RADIUS), at + Vector2(DIAMOND_RADIUS, 0), at + Vector2(0, DIAMOND_RADIUS), at + Vector2(-DIAMOND_RADIUS, 0), at + Vector2(0, -DIAMOND_RADIUS)]), INK, WIDTH, true)
			if marker.label_visible:
				var rect: Rect2 = marker.label_rect
				for line_index: int in range(marker.label_lines.size()):
					draw_string(ThemeDB.fallback_font, rect.position + Vector2(0, 11.0 + LABEL_LINE_HEIGHT * line_index), marker.label_lines[line_index], HORIZONTAL_ALIGNMENT_CENTER, LABEL_WIDTH, FONT_SIZE, INK)


## Once per existing HUD refresh, using its very same Stage97 readout.
static func update_markers(map: Node, data: Dictionary) -> void:
	if not is_instance_valid(map) or not map is Control or not map.has_method("projection"):
		return
	var existing: Node = map.get_node_or_null(NodePath(MARKERS_NODE))
	if is_instance_valid(existing) and not existing is WindowMarkers:
		return # Fail closed; never alter or free an incompatible reserved child.
	var drawer: WindowMarkers = existing as WindowMarkers
	if is_instance_valid(drawer):
		drawer.clear()
	var timing: Dictionary = _timing(data)
	if timing.is_empty():
		return
	var snapshot: Variant = map.get("_snapshot")
	if not snapshot is Dictionary or not snapshot.get("position") is Vector2 or not snapshot.get("velocity") is Vector2:
		return
	var ship: Vector2 = snapshot.position
	var velocity: Vector2 = snapshot.velocity
	if not ship.is_finite() or not velocity.is_finite():
		return
	var endpoints: Array[Dictionary] = []
	var times: Array = []
	if timing.window_kind != "none":
		times.append(timing.window_start_s)
		if timing.window_kind == "span":
			times.append(timing.window_end_s)
	for time: float in times:
		var x: float = float(ship.x) + float(velocity.x) * time
		var y: float = float(ship.y) + float(velocity.y) * time
		if not is_finite(x) or not is_finite(y):
			return
		endpoints.append({"x": x, "y": y})
	if not is_instance_valid(drawer):
		drawer = WindowMarkers.new()
		drawer.name = MARKERS_NODE
		drawer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		drawer.focus_mode = Control.FOCUS_NONE
		drawer.clip_contents = true
		map.add_child(drawer)
		drawer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	drawer.timing = timing
	drawer.endpoints = endpoints
	drawer.show()
	drawer.queue_redraw()
