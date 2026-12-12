extends RefCounted
## Pure closed-disk interval for a frozen current ground velocity; no retained data.
const HazardBoundary = preload("res://src/radar_hazard_boundary.gd")
const HORIZON_S: float = 60.0


static func unavailable() -> Dictionary:
	return {"status": "unavailable", "text": "60秒圈内时窗不可用"}


static func evaluate(selected: Variant, ship_position: Variant, ship_velocity: Variant) -> Dictionary:
	var boundary: Dictionary = HazardBoundary.evaluate(selected, ship_position)
	if boundary.status != "valid" or not ship_velocity is Vector2:
		return unavailable()
	var velocity: Vector2 = ship_velocity
	if not velocity.is_finite():
		return unavailable()
	var ship: Vector2 = ship_position
	var center: Vector2 = selected.position
	# Native Vector2 is float32. Every arithmetic intermediate below is binary64.
	var px: float = float(ship.x) - float(center.x)
	var py: float = float(ship.y) - float(center.y)
	var vx: float = float(velocity.x)
	var vy: float = float(velocity.y)
	var radius: float = float(selected.radius)
	var end_x: float = px + vx * HORIZON_S
	var end_y: float = py + vy * HORIZON_S
	for value: float in [px, py, end_x, end_y]:
		if not is_finite(value):
			return unavailable()
	var initial: String = _relation(px, py, radius)
	var final: String = _end_relation(px, py, vx, vy, radius)
	# Convexity proves the entire segment is contained, even for DBL_MAX radii.
	# Do this before any radius products or root divisions.
	if initial != "outside" and final != "outside":
		return _result(boundary, "span", 0.0, HORIZON_S, initial, final)
	var scale: float = maxf(absf(vx), absf(vy))
	if scale == 0.0:
		return _result(boundary, "none", null, null, initial, final)
	var sx: float = vx / scale
	var sy: float = vy / scale
	var norm: float = sqrt(sx * sx + sy * sy)
	var speed: float = scale * norm
	var dot: Array[float] = _add(_product(px, vx), _product(py, vy))
	var along: float = _sum(dot) / speed
	if px == 0.0 and py == 0.0:
		var end: float = radius / speed
		if radius > 0.0 and end == 0.0:
			return unavailable()
		return _clipped(boundary, -end, end, radius == 0.0, initial, final)
	var cross: Array[float] = _subtract(_product(px, vy), _product(py, vx))
	if radius == 0.0:
		if _sign(cross) != 0:
			return _result(boundary, "none", null, null, initial, final)
		var time: float = -along / speed
		return _clipped(boundary, time, time, true, initial, final)
	# Endpoints already bound a remaining radius by native-coordinate *60.
	# Error-free product expansions preserve the sign at near-tangencies: a
	# rounded perpendicular distance equal to r does not prove an exact touch.
	var constant: float = _sum(_constant(px, py, radius))
	if initial == "boundary" and _sign(dot) == 0:
		return _clipped(boundary, 0.0, 0.0, true, initial, final)
	var chord: float = radius
	if initial != "outside":
		chord = _hypot(along, sqrt(-constant))
	elif _sign(cross) != 0:
		var rx: Array[float] = _product(radius, vx)
		var ry: Array[float] = _product(radius, vy)
		var discriminant: Array[float] = _subtract(_add(_multiply(rx, rx), _multiply(ry, ry)), _multiply(cross, cross))
		var sign: int = _sign(discriminant)
		if sign < 0:
			return _result(boundary, "none", null, null, initial, final)
		if sign == 0:
			var time: float = -along / speed
			return _clipped(boundary, time, time, true, initial, final)
		chord = sqrt(_sum(discriminant)) / speed
	if not is_finite(chord) or chord <= 0.0:
		return unavailable()
	# q is the root without subtracting nearly equal magnitudes. The other
	# root follows from C/q; neither the radius nor tiny speed is squared alone.
	var q: float = -along - chord if along >= 0.0 else -along + chord
	var other: float = 0.0 if initial == "boundary" else constant / q
	var first: float = minf(q, other) / speed
	var last: float = maxf(q, other) / speed
	return _clipped(boundary, first, last, false, initial, final)


static func _hypot(x: float, y: float) -> float:
	var scale: float = maxf(absf(x), absf(y))
	if scale == 0.0:
		return 0.0
	return scale * sqrt((x / scale) * (x / scale) + (y / scale) * (y / scale))


static func _relation(x: float, y: float, radius: float) -> String:
	var high: float = maxf(absf(x), absf(y))
	var low: float = minf(absf(x), absf(y))
	if high > radius:
		return "outside"
	if high == radius:
		return "boundary" if low == 0.0 else "outside"
	if radius > 2.0 * high:
		return "inside"
	var sign: int = _sign(_constant(x, y, radius))
	return "inside" if sign < 0 else ("boundary" if sign == 0 else "outside")


# Nonoverlapping binary64 expansions. Bounds above keep Dekker splitting and
# products finite. Zero cross is handled before products of a tiny radius;
# no epsilon changes a classification or turns nonzero motion into rest.
static func _product(a: float, b: float) -> Array[float]:
	var value: float = a * b
	var split_a: float = 134217729.0 * a
	var high_a: float = split_a - (split_a - a)
	var low_a: float = a - high_a
	var split_b: float = 134217729.0 * b
	var high_b: float = split_b - (split_b - b)
	var low_b: float = b - high_b
	var error: float = ((high_a * high_b - value) + high_a * low_b + low_a * high_b) + low_a * low_b
	return [error, value]


static func _grow(expansion: Array[float], value: float) -> Array[float]:
	var result: Array[float] = []
	var carry: float = value
	for part: float in expansion:
		var total: float = carry + part
		var virtual_part: float = total - carry
		var error: float = (carry - (total - virtual_part)) + (part - virtual_part)
		if error != 0.0:
			result.append(error)
		carry = total
	if carry != 0.0 or result.is_empty():
		result.append(carry)
	return result


static func _add(a: Array[float], b: Array[float]) -> Array[float]:
	var result: Array[float] = a.duplicate()
	for part: float in b:
		result = _grow(result, part)
	return result


static func _subtract(a: Array[float], b: Array[float]) -> Array[float]:
	var result: Array[float] = a.duplicate()
	for part: float in b:
		result = _grow(result, -part)
	return result


static func _multiply(a: Array[float], b: Array[float]) -> Array[float]:
	var result: Array[float] = [0.0]
	for x: float in a:
		for y: float in b:
			result = _add(result, _product(x, y))
	return result


static func _sum(expansion: Array[float]) -> float:
	var value: float = 0.0
	for part: float in expansion:
		value += part
	return value


static func _sign(expansion: Array[float]) -> int:
	for index: int in range(expansion.size() - 1, -1, -1):
		if expansion[index] != 0.0:
			return 1 if expansion[index] > 0.0 else -1
	return 0


static func _constant(x: float, y: float, radius: float) -> Array[float]:
	return _subtract(_add(_product(x, x), _product(y, y)), _product(radius, radius))


static func _end_relation(px: float, py: float, vx: float, vy: float, radius: float) -> String:
	var bound: float = maxf(maxf(absf(px), absf(py)), maxf(absf(vx), absf(vy)) * HORIZON_S)
	if radius > 4.0 * bound:
		return "inside"
	# Preserve motion smaller than an endpoint's binary64 ulp. In particular,
	# tiny outward motion from the boundary is never treated as stationary.
	var x: Array[float] = _grow([px], vx * HORIZON_S)
	var y: Array[float] = _grow([py], vy * HORIZON_S)
	if _sign(x) == 0 and _sign(y) == 0:
		return "boundary" if radius == 0.0 else "inside"
	var constant: Array[float] = _subtract(_add(_multiply(x, x), _multiply(y, y)), _product(radius, radius))
	var sign: int = _sign(constant)
	return "inside" if sign < 0 else ("boundary" if sign == 0 else "outside")



static func _clipped(boundary: Dictionary, first: float, last: float, single: bool, initial: String, final: String) -> Dictionary:
	if not is_finite(first) or not is_finite(last):
		return unavailable()
	# Exact endpoint membership outranks rounded irrational-speed divisions.
	if single and initial == "boundary":
		first = 0.0
		last = 0.0
	elif final == "boundary" and (single or first < last):
		if single:
			first = HORIZON_S
			last = HORIZON_S
		elif absf(first - HORIZON_S) < absf(last - HORIZON_S):
			first = HORIZON_S
		else:
			last = HORIZON_S
	if last < 0.0 or first > HORIZON_S:
		return _result(boundary, "none", null, null, initial, final)
	var start: float = maxf(0.0, first)
	var end: float = minf(HORIZON_S, last)
	if start == 0.0:
		start = 0.0 # Canonical positive zero, including an outward boundary point.
	if end == 0.0:
		end = 0.0
	if start > end:
		return unavailable()
	if (start == 0.0 and initial == "outside") or (end == HORIZON_S and final == "outside"):
		return unavailable() # A rounded endpoint cannot fabricate membership.
	if start == end:
		# Clipping an actual crossing at a horizon endpoint can be an instant.
		if not single and not ((start == 0.0 and initial == "boundary" and first < last) or (end == HORIZON_S and final == "boundary" and first < last)):
			return unavailable() # An unresolved positive interval is not a tangency.
		return _result(boundary, "instant", start, end, initial, final)
	return _result(boundary, "span", start, end, initial, final)


static func _seconds(value: float) -> String:
	if value == 0.0:
		return "0.0"
	return "<0.1" if value < 0.1 else "%.1f" % value


static func _result(boundary: Dictionary, kind: String, start: Variant, end: Variant, initial: String, final: String) -> Dictionary:
	var duration: float = float(end) - float(start) if kind == "span" else 0.0
	var text: String = "60秒圈内时窗 · 窗内无交集"
	if kind == "instant":
		text = "60秒圈内时窗 · 仅边界单一时刻 %s秒 · 持续 0.0秒" % _seconds(start)
	elif kind == "span":
		text = "60秒圈内时窗 · [%s, %s]秒（含边界）· 持续 %s秒" % [_seconds(start), _seconds(end), _seconds(duration)]
	var limits: String = ""
	if kind != "none" and start == 0.0:
		limits += "\n从当前时刻起算。"
	if kind != "none" and end == HORIZON_S:
		limits += "\n显示范围限于60秒视窗；不延伸判断窗外区间。"
	return {"status": "valid", "id": String(boundary.id), "name": String(boundary.name),
		"horizon_s": HORIZON_S, "window_kind": kind, "window_start_s": start, "window_end_s": end,
		"window_duration_s": duration, "initial_relation": initial, "final_relation": final, "text": text,
		"tooltip": "%s\n%s%s\n60秒直航假设：冻结当前地速，船位点沿直线运动，公开圆心和半径静止；闭区间[0,60]秒，圈内包含边界。\n区间端点仅属此假设，不代表实际到达／离开预测、碰撞判定、船体净距或安全路线。" % [boundary.name, text, limits]}
