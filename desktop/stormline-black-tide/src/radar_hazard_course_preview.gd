extends RefCounted
## Stateless closest-center point on the frozen public circle's 60-second course.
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
		"tooltip": "%s\n%s\n未来闭区间[0,60]秒保持当前地速，公开圆心和半径不动；最近点按圆心距离最小定义，等距取最早时刻。\n圈距按船位点计算，为最小圆心距减半径（圈内为负），不是到圆周的最小绝对距离、到达时间、实际碰撞判断、船体净距或安全路线。" % [boundary.name, text]}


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
