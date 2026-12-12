extends RefCounted
## Pure supplementary geometry. The existing selector owns contact identity.


static func unavailable() -> Dictionary:
	return {"status": "unavailable", "text": "圈边界读数不可用"}


static func evaluate(selected: Variant, ship_position: Variant) -> Dictionary:
	if not selected is Dictionary or not ship_position is Vector2:
		return unavailable()
	for key: String in ["status", "id", "kind", "name"]:
		if not selected.get(key) is String or selected[key].is_empty():
			return unavailable()
	if selected.status != "valid" or not selected.id.begins_with("hazard:"):
		return unavailable()
	# Syntax only: never resolve an array slot or remember a hazard identity here.
	var suffix: String = selected.id.trim_prefix("hazard:")
	# Reject overflow text before String.to_int(), which otherwise emits an error.
	if suffix.length() > 19 or (suffix.length() == 19 and suffix.casecmp_to("9223372036854775807") > 0):
		return unavailable()
	if not suffix.is_valid_int() or suffix.to_int() < 0 or str(suffix.to_int()) != suffix:
		return unavailable()
	var raw_center: Variant = selected.get("position")
	var raw_radius: Variant = selected.get("radius")
	if not raw_center is Vector2 or not (raw_radius is int or raw_radius is float):
		return unavailable()
	var center: Vector2 = raw_center
	var ship: Vector2 = ship_position
	var radius: float = float(raw_radius)
	if not center.is_finite() or not ship.is_finite() or not is_finite(radius) or radius < 0.0:
		return unavailable()
	# Convert BEFORE subtraction; Vector2 intermediates are single precision.
	var dx: float = float(center.x) - float(ship.x)
	var dy: float = float(center.y) - float(ship.y)
	if not is_finite(dx) or not is_finite(dy):
		return unavailable()
	var coincident: bool = dx == 0.0 and dy == 0.0
	var distance: float = 0.0
	if not coincident:
		var scale: float = maxf(absf(dx), absf(dy))
		if not is_finite(scale) or scale <= 0.0:
			return unavailable()
		var sx: float = dx / scale
		var sy: float = dy / scale
		distance = scale * sqrt(sx * sx + sy * sy)
	var clearance: float = distance - radius
	var boundary_distance: float = absf(clearance)
	if not is_finite(distance) or not is_finite(clearance) or not is_finite(boundary_distance):
		return unavailable()
	var relation: String = "outside" if clearance > 0.0 else ("inside" if clearance < 0.0 else "boundary")
	var caption: String = "圈外" if relation == "outside" else ("圈内" if relation == "inside" else "圈上")
	var bearing: Variant = null
	var direction_text: String = "已在圈边界 · 无方位"
	if relation != "boundary":
		if coincident:
			direction_text = "位于圆心 · 最近边界方向不唯一"
		else:
			if relation == "inside":
				dx = -dx
				dy = -dy
			var degrees: float = fposmod(rad_to_deg(atan2(dx, -dy)), 360.0)
			if not is_finite(degrees):
				return unavailable()
			# Floating point modulus can round a value just below 360 to 360.
			if degrees == 0.0 or degrees >= 360.0:
				degrees = 0.0
			bearing = degrees
			direction_text = "最近点北基准%03d°" % (int(roundf(degrees)) % 360)
	var distance_text: String = "<0.1 m" if boundary_distance > 0.0 and boundary_distance < 0.1 else "%.1f m" % boundary_distance
	var text: String = "%s %s · 公开圈边界 · %s" % [caption, distance_text, direction_text]
	var tooltip: String = "%s\n%s\n船位点至公开圆周：圈外朝圆心，圈内背离圆心；圈上无方位，正半径圆心方向不唯一。\n仅公开圆的点距，不是船体净距或碰撞安全判定。" % [selected.name, text]
	return {"status": "valid", "id": selected.id, "kind": selected.kind, "name": selected.name,
		"relation": relation, "signed_clearance_m": clearance, "boundary_distance_m": boundary_distance,
		"bearing_degrees": bearing, "text": text, "tooltip": tooltip}
