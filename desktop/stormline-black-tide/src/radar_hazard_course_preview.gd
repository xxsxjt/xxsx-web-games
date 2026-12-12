extends RefCounted
## Stateless closest-center calculation, with an optional radar-owned visual.
const HazardBoundary = preload("res://src/radar_hazard_boundary.gd")
const HORIZON_S: float = 60.0


static func unavailable() -> Dictionary:
	return {"status": "unavailable", "text": "直航圈距预览不可用"}


static func evaluate(selected: Variant, ship_position: Variant, ship_velocity: Variant) -> Dictionary:
	var boundary: Dictionary = HazardBoundary.evaluate(selected, ship_position)
	if boundary.status != "valid" or not ship_velocity is Vector2:
		return unavailable()
	var velocity: Vector2 = ship_velocity
	if not velocity.is_finite():
		return unavailable()
	var ship: Vector2 = ship_position
	var center: Vector2 = selected.position
	# Convert BEFORE subtraction, and keep all subsequent geometry in binary64.
	var px: float = float(ship.x) - float(center.x)
	var py: float = float(ship.y) - float(center.y)
	var vx: float = float(velocity.x)
	var vy: float = float(velocity.y)
	var radius: float = float(selected.radius)
	for value: float in [px, py, vx, vy, radius]:
		if not is_finite(value):
			return unavailable()
	var closest: float = 0.0
	var distance: float = _hypot(px, py)
	var scale: float = maxf(absf(vx), absf(vy))
	if scale > 0.0: # Exact zero only: even subnormal Vector2 speeds are moving.
		var sx: float = vx / scale
		var sy: float = vy / scale
		var norm: float = sqrt(sx * sx + sy * sy)
		var ux: float = sx / norm
		var uy: float = sy / norm
		var speed: float = scale * norm
		# Factor the normalization out of the dot product so exact perpendicular
		# scalar inputs cancel before the direction normalization rounds them.
		var projection: float = (px * sx + py * sy) / norm
		var candidate: float = -projection / speed
		for value: float in [scale, sx, sy, norm, ux, uy, speed, projection, candidate]:
			if not is_finite(value):
				return unavailable()
		closest = clampf(candidate, 0.0, HORIZON_S)
		if closest <= 0.0:
			closest = 0.0 # Canonical zero, including an initial perpendicular course.
		elif closest >= HORIZON_S:
			var end_x: float = px + vx * HORIZON_S
			var end_y: float = py + vy * HORIZON_S
			if not is_finite(end_x) or not is_finite(end_y):
				return unavailable()
			distance = _hypot(end_x, end_y)
		else:
			# Avoid cancellation in p + v*t at the interior closest-center point.
			distance = absf(px * uy - py * ux)
	var clearance: float = distance - radius
	if not is_finite(closest) or not is_finite(distance) or not is_finite(clearance) or distance < 0.0:
		return unavailable()
	var relation: String = "outside" if clearance > 0.0 else ("inside" if clearance < 0.0 else "boundary")
	var caption: String = "圈外" if relation == "outside" else ("圈内" if relation == "inside" else "圈上")
	var text: String = "60秒直航 · %s秒距圆心最近 · %s %s m" % [_magnitude(closest), caption, _magnitude(absf(clearance))]
	return {"status": "valid", "id": String(boundary.id), "name": String(boundary.name),
		"horizon_s": HORIZON_S, "closest_time_s": closest, "minimum_center_distance_m": distance,
		"minimum_signed_clearance_m": clearance, "relation": relation, "text": text,
		"tooltip": "%s\n%s\n60秒直航假设：未来闭区间[0,60]秒保持当前地速，公开圆心和半径不动；最近点按圆心距离最小定义，等距取最早时刻。\n圈距按船位点计算，最小有符号圈距为最小圆心距减半径（圈外为正、圈上为零、圈内为负），虚线连接当前船位与该最近点；不是到圆周的最小绝对距离、到达时间、实际碰撞判断、船体净距或安全路线。" % [boundary.name, text]}


static func _hypot(x: float, y: float) -> float:
	var scale: float = maxf(absf(x), absf(y))
	if scale == 0.0:
		return 0.0
	var sx: float = x / scale
	var sy: float = y / scale
	return scale * sqrt(sx * sx + sy * sy)


static func _magnitude(value: float) -> String:
	if value == 0.0:
		return "0.0"
	if value < 0.1:
		return "<0.1"
	if value < 1000000.0:
		return "%.1f" % value
	var exponent: int = int(floor(log(value) / log(10.0)))
	var mantissa: float = value / pow(10.0, exponent)
	if roundf(mantissa * 100.0) >= 1000.0:
		mantissa /= 10.0
		exponent += 1
	return "%.2fe%d" % [mantissa, exponent]


const TREND_COLOR: Color = Color(1.0, 0.8, 0.0, 0.7)
const TREND_WIDTH: float = 2.0
const TREND_DASH_LENGTH: float = 6.0
const TREND_NODE: StringName = &"HazardCourseTrendIndicator"


## A disposable presentation child, never a model field or a saved course.
class TrendIndicator extends Control:
	var active: bool = false
	var ship_x: float = 0.0
	var ship_y: float = 0.0
	var closest_x: float = 0.0
	var closest_y: float = 0.0

	static func _is_finite_number(value: Variant) -> bool:
		return (value is float or value is int) and is_finite(float(value))

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			queue_redraw()

	func projected_points() -> PackedVector2Array:
		var map: Node = get_parent()
		if not active or not visible or not is_instance_valid(map) or not map.has_method("projection"):
			return PackedVector2Array()
		var view: Variant = map.call("projection")
		if not view is Dictionary or not view.get("chart") is Dictionary:
			return PackedVector2Array()
		var chart: Dictionary = view.chart
		if not chart.get("origin") is Vector2 or not chart.get("center") is Vector2:
			return PackedVector2Array()
		var origin: Vector2 = chart.origin
		var center: Vector2 = chart.center
		var raw_scale: Variant = chart.get("scale")
		var raw_radius: Variant = chart.get("radius")
		if not _is_finite_number(raw_scale) or not _is_finite_number(raw_radius):
			return PackedVector2Array()
		var scale: float = float(raw_scale)
		var radius: float = float(raw_radius)
		if not origin.is_finite() or not center.is_finite() or scale <= 0.0 or radius < 18.0:
			return PackedVector2Array()
		# Project in binary64 and clip BEFORE constructing float32 Vector2s.
		return _clip_segment(float(center.x) + (ship_x - float(origin.x)) * scale,
			float(center.y) + (ship_y - float(origin.y)) * scale,
			float(center.x) + (closest_x - float(origin.x)) * scale,
			float(center.y) + (closest_y - float(origin.y)) * scale, size)

	func _draw() -> void:
		var points: PackedVector2Array = projected_points()
		if points.size() == 2:
			_draw_segment(points[0], points[1])

	func _draw_segment(from: Vector2, to: Vector2) -> void:
		draw_dashed_line(from, to, TREND_COLOR, TREND_WIDTH, TREND_DASH_LENGTH)


	## Liang-Barsky rectangle clipping bounds dash work by the radar's pixel size.
	static func _clip_segment(x0: float, y0: float, x1: float, y1: float, bounds: Vector2) -> PackedVector2Array:
		if not bounds.is_finite() or bounds.x <= 0.0 or bounds.y <= 0.0:
			return PackedVector2Array()
		for value: float in [x0, y0, x1, y1]:
			if not is_finite(value):
				return PackedVector2Array()
		var dx: float = x1 - x0
		var dy: float = y1 - y0
		# Finite endpoints can still have unrepresentable binary64 differences.
		if not is_finite(dx) or not is_finite(dy):
			return PackedVector2Array()
		var first: float = 0.0
		var last: float = 1.0
		var directions: Array[float] = [-dx, dx, -dy, dy]
		var margins: Array[float] = [x0, float(bounds.x) - x0, y0, float(bounds.y) - y0]
		for index: int in range(4):
			var direction: float = directions[index]
			var margin: float = margins[index]
			if not is_finite(margin):
				return PackedVector2Array()
			if direction == 0.0:
				if margin < 0.0:
					return PackedVector2Array()
				continue
			var crossing: float = margin / direction
			if direction < 0.0:
				first = maxf(first, crossing)
			else:
				last = minf(last, crossing)
			if first > last:
				return PackedVector2Array()
		var start_x: float = x0 + first * dx
		var start_y: float = y0 + first * dy
		var end_x: float = x0 + last * dx
		var end_y: float = y0 + last * dy
		for value: float in [start_x, start_y, end_x, end_y]:
			if not is_finite(value):
				return PackedVector2Array()
		var start: Vector2 = Vector2(clampf(start_x, 0.0, bounds.x), clampf(start_y, 0.0, bounds.y))
		var end: Vector2 = Vector2(clampf(end_x, 0.0, bounds.x), clampf(end_y, 0.0, bounds.y))
		return PackedVector2Array() if start == end else PackedVector2Array([start, end])


## Call with the current evaluate() result only while the native preview is on;
## an empty/unavailable dictionary clears the existing child synchronously.
## Radar owns its deep snapshot; this optional drawer only reads position/velocity.
static func add_trend_indicator_line(map: Node, preview_data: Dictionary) -> void:
	if not is_instance_valid(map) or not map is Control or not map.has_method("projection"):
		return
	var existing: Node = map.get_node_or_null(NodePath(TREND_NODE))
	if is_instance_valid(existing) and not existing is TrendIndicator:
		return
	var line: TrendIndicator = existing as TrendIndicator
	if is_instance_valid(line):
		line.active = false
		line.hide()
		line.queue_redraw()
	var status: Variant = preview_data.get("status")
	var preview_active: Variant = preview_data.get("active", true)
	if not status is String or String(status) != "valid" or not preview_active is bool or not bool(preview_active):
		return
	var raw_time: Variant = preview_data.get("closest_time_s")
	if not TrendIndicator._is_finite_number(raw_time):
		return
	var time: float = float(raw_time)
	if time < 0.0 or time > HORIZON_S:
		return
	var snapshot: Variant = map.get("_snapshot")
	if not snapshot is Dictionary or not snapshot.get("position") is Vector2 or not snapshot.get("velocity") is Vector2:
		return
	var ship: Vector2 = snapshot.position
	var velocity: Vector2 = snapshot.velocity
	if not ship.is_finite() or not velocity.is_finite() or velocity == Vector2.ZERO:
		return
	var end_x: float = float(ship.x) + float(velocity.x) * time
	var end_y: float = float(ship.y) + float(velocity.y) * time
	if not is_finite(end_x) or not is_finite(end_y):
		return
	if not is_instance_valid(line):
		line = TrendIndicator.new()
		line.name = TREND_NODE
		line.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.clip_contents = true
		map.add_child(line)
		line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	line.ship_x = float(ship.x)
	line.ship_y = float(ship.y)
	line.closest_x = end_x
	line.closest_y = end_y
	line.active = true
	line.show()
	line.queue_redraw()
