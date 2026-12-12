extends RefCounted
## Stateless ground-velocity projection. The existing selector owns identity.

const HazardBoundary = preload("res://src/radar_hazard_boundary.gd")


static func unavailable() -> Dictionary:
	return {"status": "unavailable", "text": "圈运动读数不可用"}


static func evaluate(selected: Variant, ship_position: Variant, ship_velocity: Variant) -> Dictionary:
	var boundary: Dictionary = HazardBoundary.evaluate(selected, ship_position)
	if boundary.status != "valid" or not ship_velocity is Vector2:
		return unavailable()
	var velocity: Vector2 = ship_velocity
	if not velocity.is_finite():
		return unavailable()
	var ship: Vector2 = ship_position
	var center: Vector2 = selected.position
	# Convert each component BEFORE subtracting; Vector2 arithmetic is float32.
	var dx: float = float(ship.x) - float(center.x)
	var dy: float = float(ship.y) - float(center.y)
	var vx: float = float(velocity.x)
	var vy: float = float(velocity.y)
	if not is_finite(dx) or not is_finite(dy) or not is_finite(vx) or not is_finite(vy):
		return unavailable()
	if dx == 0.0 and dy == 0.0:
		var caption: String = "位于圆心 · 无唯一径向／切向分解"
		return {"status": "valid", "state": "center", "id": String(boundary.id), "name": String(boundary.name),
			"radial_mps": null, "tangential_speed_mps": null, "text": caption,
			"tooltip": "%s\n%s\n船舶当前地速相对公开圆心的分解；圆心处没有唯一径向和切向，不能赋予零速度。" % [boundary.name, caption]}
	var scale: float = maxf(absf(dx), absf(dy))
	if not is_finite(scale) or scale <= 0.0:
		return unavailable()
	var sx: float = dx / scale
	var sy: float = dy / scale
	var square_sum: float = sx * sx + sy * sy
	var distance: float = scale * sqrt(square_sum)
	if not is_finite(sx) or not is_finite(sy) or not is_finite(square_sum) or not is_finite(distance) or distance <= 0.0:
		return unavailable()
	var ox: float = dx / distance
	var oy: float = dy / distance
	var rx: float = ox * vx
	var ry: float = oy * vy
	var tx: float = ox * vy
	var ty: float = oy * vx
	var radial: float = rx + ry
	var tangential: float = absf(tx - ty)
	for value: float in [ox, oy, rx, ry, tx, ty, radial, tangential]:
		if not is_finite(value):
			return unavailable()
	var direction: String = "离心" if radial > 0.0 else ("向心" if radial < 0.0 else "径向")
	var text: String = "%s %s m/s · 切向 %s m/s" % [direction, _magnitude(absf(radial)), _magnitude(tangential)]
	return {"status": "valid", "state": "resolved", "id": String(boundary.id), "name": String(boundary.name),
		"radial_mps": radial, "tangential_speed_mps": tangential, "text": text,
		"tooltip": "%s\n%s\n船舶当前地速相对公开圆心的分解：正径向为离心，负径向为向心，切向为非负大小；单位 m/s。" % [boundary.name, text]}


static func _magnitude(value: float) -> String:
	if value > 0.0 and value < 0.1:
		return "<0.1"
	if value < 1000000.0:
		return "%.1f" % value
	# Bound the caption length, including when rounding crosses a power of ten.
	var exponent: int = int(floor(log(value) / log(10.0)))
	var mantissa: float = value / pow(10.0, exponent)
	if roundf(mantissa * 100.0) >= 1000.0:
		mantissa /= 10.0
		exponent += 1
	return "%.2fe%d" % [mantissa, exponent]
