extends RefCounted
## Stateless public-snapshot projection. Metres, +X east, -Y north.
## Bow angle is [-PI, PI): clockwise/right positive; -PI is neutral astern.


static func project(public: Variant, selected: Variant) -> Dictionary:
	if not selected is Dictionary or not selected.get("active") is bool or not selected.active:
		return _unavailable("selection", "相对运动不可用 · 请选公开航点")
	if not public is Dictionary or not _point(selected.get("point")) \
		or not _point(public.get("position")) or not _point(public.get("velocity")) \
		or not _number(public.get("heading")):
		return _unavailable("input", "相对运动不可用 · 等待有效公开快照")
	var offset: Vector2 = selected.point - public.position
	if not offset.is_finite():
		return _unavailable("arithmetic", "相对运动不可用 · 几何无效")
	if offset == Vector2.ZERO:
		return {"state": "coincident", "available": false, "text": "与航点同点 · 无径向／船首角／速度投影"}
	# Scalar length avoids Vector2's squared-length underflow for positive near points.
	var dx: float = float(offset.x)
	var dy: float = float(offset.y)
	var distance: float = sqrt(dx * dx + dy * dy)
	if not is_finite(distance) or distance <= 0.0:
		return _unavailable("arithmetic", "相对运动不可用 · 几何无效")
	var unit: Vector2 = Vector2(dx / distance, dy / distance)
	if not unit.is_finite() or unit == Vector2.ZERO:
		return _unavailable("arithmetic", "相对运动不可用 · 几何无效")
	var right: Vector2 = Vector2(-unit.y, unit.x)
	var velocity: Vector2 = public.velocity
	var toward: float = velocity.dot(unit)
	var transverse: float = velocity.dot(right)
	# fmod preserves tiny signed headings; strict bounds avoid wrapf's endpoint snap.
	var heading: float = fmod(float(public.heading), TAU)
	heading = _fold_bounded_angle(heading)
	var bearing: float = atan2(unit.x, -unit.y)
	var angle: float = bearing - heading
	angle = _fold_bounded_angle(angle)
	var degrees: float = rad_to_deg(angle)
	if not is_finite(toward) or not is_finite(transverse) or not is_finite(heading) \
		or not is_finite(bearing) or not is_finite(angle) or not is_finite(degrees):
		return _unavailable("arithmetic", "相对运动不可用 · 投影无效")
	var bow: String = "ahead" if angle == 0.0 else ("astern" if angle == -PI else ("right" if angle > 0.0 else "left"))
	var bow_text: String = "船首方向" if bow == "ahead" else ("正后方" if bow == "astern" else ("右 " if bow == "right" else "左 ") + _magnitude(absf(degrees)) + "°")
	var toward_text: String = ("朝点 " if toward > 0.0 else ("离点 " if toward < 0.0 else "径向 ")) + _magnitude(absf(toward)) + " m/s"
	var transverse_text: String = ("横向右 " if transverse > 0.0 else ("横向左 " if transverse < 0.0 else "横向 ")) + _magnitude(absf(transverse)) + " m/s"
	return {"state": "available", "available": true, "distance_m": distance,
		"angle_radians": angle, "angle_degrees": degrees, "bow": bow,
		"toward_mps": toward, "transverse_mps": transverse,
		"bow_text": bow_text, "toward_text": toward_text, "transverse_text": transverse_text,
		"text": "船首相对：%s\n当前快照投影 · %s · %s" % [bow_text, toward_text, transverse_text]}


## Precondition: finite input already in [-TAU, TAU] from the two callers above.
## One strict fold only; this helper does not reduce arbitrary headings.
static func _fold_bounded_angle(angle: float) -> float:
	if angle < -PI:
		angle += TAU
	elif angle >= PI:
		angle -= TAU
	return angle


static func _point(value: Variant) -> bool:
	return value is Vector2 and value.is_finite()


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _magnitude(value: float) -> String:
	return "<0.1" if value > 0.0 and value < 0.1 else "%.1f" % value


static func _unavailable(reason: String, text: String) -> Dictionary:
	return {"state": "unavailable", "available": false, "reason": reason, "text": text}
