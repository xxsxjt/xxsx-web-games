extends RefCounted
## Owned public geometry only. No scene, mutable state, model, observer or disk.
const Clearance = preload("res://src/navigation_clearance.gd")
const MIN_SPAN_M: float = 40.0
const BOUNDARY: String = "图示候选（仅查看）与当前导航按 ID 独立。完整候选：冻结船位经第一点至末点，区别于剩余预览。北向固定朝上；公开参考几何，不表示安全走廊、预测或自动驾驶。N／B／C 仍为实际导航操作。"


static func compose(public: Variant, comparison: Variant) -> Dictionary:
	if not public is Dictionary or not Clearance.is_point(public.get("position")) or not Clearance.is_number(public.get("time")):
		return _unavailable("snapshot")
	if not comparison is Dictionary or not comparison.get("available") is bool or not comparison.available:
		return _unavailable("comparison")
	var checked: Dictionary = _rows(comparison.get("rows"))
	if not checked.available:
		return checked
	if not Clearance.validate_hazards(public.get("hazards")).is_empty():
		return _unavailable("hazards")
	var reefs: Array = []
	for index: int in range(public.hazards.size()):
		var entry: Dictionary = public.hazards[index]
		if entry.get("kind", "reef") == "reef":
			reefs.append({"hazard_index": index, "name": entry.get("name", "公开礁"),
				"position": entry.position, "radius": float(entry.get("radius", 0.0))})
	return {"available": true, "state": "empty" if checked.rows.is_empty() else "available", "reason": "",
		"position": public.position, "time": float(public.time), "rows": checked.rows, "reefs": reefs}


static func _rows(value: Variant) -> Dictionary:
	if not value is Array or value.size() > 12:
		return _unavailable("rows")
	var identities: Dictionary = {}
	var rows: Array = []
	var currents: int = 0
	for row: Variant in value:
		if not row is Dictionary or not Clearance.is_label(row.get("route_id")) or identities.has(row.route_id) \
			or not Clearance.is_label(row.get("route_label")) or not row.get("current") is bool \
			or not row.get("distance_available") is bool or not row.get("points") is Array \
			or row.points.is_empty() or row.points.size() > 3:
			return _unavailable("candidate")
		if row.distance_available:
			if not Clearance.is_number(row.get("distance_m")) or float(row.distance_m) < 0.0:
				return _unavailable("distance")
		elif row.get("distance_m") != null:
			return _unavailable("distance")
		identities[row.route_id] = true
		currents += 1 if row.current else 0
		if currents > 1:
			return _unavailable("current")
		var points: Array = []
		for point: Variant in row.points:
			if not point is Dictionary or not Clearance.is_label(point.get("label")) or not Clearance.is_point(point.get("position")):
				return _unavailable("point")
			points.append({"label": point.label, "position": point.position})
		rows.append({"route_id": row.route_id, "route_label": row.route_label, "current": row.current,
			"distance_available": row.distance_available, "distance_m": row.get("distance_m"), "points": points})
	return {"available": true, "rows": rows}


static func _world_valid(world: Variant) -> bool:
	if not world is Dictionary or not world.get("available") is bool or not world.available \
		or not Clearance.is_point(world.get("position")) or not Clearance.is_number(world.get("time")) \
		or not _rows(world.get("rows")).available or not world.get("reefs") is Array:
		return false
	var previous: int = -1
	for reef: Variant in world.reefs:
		if not reef is Dictionary or not reef.get("hazard_index") is int or reef.hazard_index <= previous \
			or not reef.get("name") is String or not Clearance.is_point(reef.get("position")) \
			or not Clearance.is_number(reef.get("radius")) or float(reef.radius) < 0.0:
			return false
		previous = reef.hazard_index
	return true


static func default_id(world: Dictionary) -> String:
	if not _world_valid(world) or world.rows.is_empty():
		return ""
	for row: Dictionary in world.rows:
		if row.current:
			return row.route_id
	return world.rows[0].route_id


static func legend(world: Dictionary, id: String) -> String:
	if not _world_valid(world):
		return "公开航线示意图不可用\n" + BOUNDARY
	if world.rows.is_empty():
		return "无公开候选\n" + BOUNDARY
	var chosen: Dictionary = {}
	var current: String = "未选"
	for i: int in range(world.rows.size()):
		var row: Dictionary = world.rows[i]
		if row.current:
			current = "原序 %d · %s（%s）" % [i + 1, row.route_label, row.route_id]
		if row.route_id == id:
			chosen = row
	if chosen.is_empty():
		return "图示候选已失效 · 不可用\n当前导航：%s\n%s" % [current, BOUNDARY]
	var lines: PackedStringArray = ["图示候选：%s（%s）\n当前导航：%s" % [chosen.route_label, id, current],
		"船 S · (%.3f, %.3f m) · 同次冻结时刻 %.3f s" % [world.position.x, world.position.y, world.time]]
	for i: int in range(chosen.points.size()):
		var point: Dictionary = chosen.points[i]
		lines.append("点 %d · %s · (%.3f, %.3f m)" % [i + 1, point.label, point.position.x, point.position.y])
	for reef: Dictionary in world.reefs:
		lines.append("礁 R%d · %s · (%.3f, %.3f m) · 原始半径 %s m" % [reef.hazard_index, reef.name,
			reef.position.x, reef.position.y, str(reef.radius)])
	lines.append("同点编号合并显示，零长步骤无额外线段；小于 1 px 或零半径礁以点符号表示，符号不是实际圈边界。")
	lines.append(BOUNDARY)
	return "\n".join(lines)


static func project(world: Variant, id: String, size: Vector2) -> Dictionary:
	if not _world_valid(world):
		return _unavailable("world")
	if world.rows.is_empty():
		return _unavailable("empty", "无公开候选")
	var chosen: Dictionary = {}
	for row: Dictionary in world.rows:
		if row.route_id == id:
			chosen = row
	if chosen.is_empty():
		return _unavailable("identity", "图示候选已失效 · 不可用")
	if not chosen.distance_available:
		return _unavailable("distance", "图示候选完整距离不可用")
	if not size.is_finite() or size.x < 96.0 or size.y < 116.0:
		return _unavailable("size")
	var left: float = world.position.x
	var right: float = left
	var top: float = world.position.y
	var bottom: float = top
	for point: Dictionary in chosen.points:
		left = minf(left, point.position.x)
		right = maxf(right, point.position.x)
		top = minf(top, point.position.y)
		bottom = maxf(bottom, point.position.y)
	for reef: Dictionary in world.reefs:
		left = minf(left, float(reef.position.x) - float(reef.radius))
		right = maxf(right, float(reef.position.x) + float(reef.radius))
		top = minf(top, float(reef.position.y) - float(reef.radius))
		bottom = maxf(bottom, float(reef.position.y) + float(reef.radius))
	var width: float = maxf(right - left, MIN_SPAN_M)
	var height: float = maxf(bottom - top, MIN_SPAN_M)
	var cx: float = left * 0.5 + right * 0.5
	var cy: float = top * 0.5 + bottom * 0.5
	if not Vector2(left, top).is_finite() or not Vector2(right, bottom).is_finite() \
		or not Vector2(width, height).is_finite() or not Vector2(cx, cy).is_finite():
		return _unavailable("bounds")
	var scale: float = minf((float(size.x) - 64.0) / width, (float(size.y) - 84.0) / height)
	if not is_finite(scale) or scale <= 0.0:
		return _unavailable("scale")
	var ship: Vector2 = _pixel(world.position, cx, cy, scale, size)
	if not ship.is_finite():
		return _unavailable("pixel")
	var points: Array = []
	var markers: Array = []
	var lines: Array = []
	var origin: Vector2 = ship
	var origin_world: Vector2 = world.position
	for i: int in range(chosen.points.size()):
		var point: Dictionary = chosen.points[i]
		var pixel: Vector2 = _pixel(point.position, cx, cy, scale, size)
		if not pixel.is_finite() or not is_finite(Clearance.route_length(origin_world, point.position)):
			return _unavailable("pixel")
		points.append(pixel)
		if point.position != origin_world:
			lines.append({"from": origin, "to": pixel})
		var found: bool = false
		for marker: Dictionary in markers:
			if marker.world == point.position:
				marker.numbers.append(i + 1)
				found = true
		if not found:
			markers.append({"world": point.position, "pixel": pixel, "numbers": [i + 1]})
		origin = pixel
		origin_world = point.position
	var reefs: Array = []
	for reef: Dictionary in world.reefs:
		var pixel: Vector2 = _pixel(reef.position, cx, cy, scale, size)
		var radius: float = float(reef.radius) * scale
		if not pixel.is_finite() or not is_finite(radius) or radius < 0.0 or (reef.radius > 0.0 and radius == 0.0):
			return _unavailable("radius")
		if pixel.x - radius < 31.99 or pixel.x + radius > size.x - 31.99 \
			or pixel.y - radius < 41.99 or pixel.y + radius > size.y - 41.99:
			return _unavailable("fit")
		reefs.append({"hazard_index": reef.hazard_index, "pixel": pixel, "radius_px": radius, "point_symbol": radius < 1.0})
	var desired_m: float = minf(100.0, (float(size.x) - 64.0) * 0.28) / scale
	if not is_finite(desired_m) or desired_m <= 0.0:
		return _unavailable("ruler")
	var base: float = pow(10.0, floor(log(desired_m) / log(10.0)))
	var ratio: float = desired_m / base
	var meters: float = base * (5.0 if ratio >= 5.0 else (2.0 if ratio >= 2.0 else 1.0))
	var ruler_px: float = meters * scale
	if not is_finite(meters) or meters <= 0.0 or not is_finite(ruler_px) or ruler_px <= 0.0 or ruler_px > size.x - 64.0:
		return _unavailable("ruler")
	return {"available": true, "state": "available", "reason": "", "text": "",
		"route_id": id, "ship": ship, "points": points, "markers": markers, "lines": lines, "reefs": reefs,
		"scale_px_per_m": scale, "center_world": Vector2(cx, cy), "ruler_m": meters, "ruler_px": ruler_px}


static func _pixel(point: Vector2, cx: float, cy: float, scale: float, size: Vector2) -> Vector2:
	# World north is -Y, east +X. One positive scalar for both axes.
	return Vector2((float(point.x) - cx) * scale + float(size.x) * 0.5,
		(float(point.y) - cy) * scale + float(size.y) * 0.5)


static func _unavailable(reason: String, message: String = "公开航线示意图不可用") -> Dictionary:
	return {"available": false, "state": "unavailable", "reason": reason, "text": message,
		"rows": [], "reefs": [], "points": [], "lines": [], "markers": []}
