extends RefCounted
## Stateless public geometry, metres. No model, scene, history or disk access.
## Guard order: selection, positions, complete hazard schema, coincidence,
## segment arithmetic, reef arithmetic, then no_reefs/available.
## unavailable: state/available/reason/text; coincident: state/available/text;
## no_reefs adds checked_reefs=0. Only available has clearance/limiting data.


static func project(public: Variant, selected: Variant) -> Dictionary:
	if not selected is Dictionary or not selected.get("active") is bool or not selected.active:
		return _unavailable("selection")
	if not public is Dictionary or not is_point(public.get("position")) or not is_point(selected.get("point")):
		return _unavailable("input")
	var hazard_error: String = validate_hazards(public.get("hazards"))
	if not hazard_error.is_empty():
		return _unavailable(hazard_error)
	var hazards: Array = public.hazards
	if selected.point == public.position:
		return {"state": "coincident", "available": false,
			"text": "航点直连几何 · 与航点同点，无参考线段"}
	var segment: Vector2 = selected.point - public.position
	if not segment.is_finite():
		return _unavailable("arithmetic")
	# Scalar squares retain positive segments even below Vector2.length's precision.
	var dx: float = float(selected.point.x) - float(public.position.x)
	var dy: float = float(selected.point.y) - float(public.position.y)
	var squared: float = dx * dx + dy * dy
	if not is_finite(squared) or squared <= 0.0:
		return _unavailable("arithmetic")
	var checked: int = 0
	var penetrating: int = 0
	var tangent: int = 0
	var minimum: float = 0.0
	var limiting_index: int = -1
	var limiting_name: String = ""
	for index: int in range(hazards.size()):
		var reef: Dictionary = hazards[index]
		if reef.get("kind", "reef") != "reef":
			continue
		var geometry: Dictionary = reef_geometry(public.position, selected.point, reef)
		if not geometry.available:
			return _unavailable("arithmetic")
		var clearance: float = geometry.clearance_m
		checked += 1
		penetrating += 1 if clearance < 0.0 else 0
		tangent += 1 if clearance == 0.0 else 0
		# Strict comparison retains the earliest original hazard index on ties.
		if limiting_index == -1 or clearance < minimum:
			minimum = clearance
			limiting_index = index
			limiting_name = reef.get("name", "公开礁")
	if checked == 0:
		return {"state": "no_reefs", "available": false, "checked_reefs": 0,
			"text": "航点直连几何 · 无公开礁圈（已查 0 圈）"}
	var relation: String = "penetrating" if minimum < 0.0 else ("tangent" if minimum == 0.0 else "separated")
	var word: String = "穿入" if minimum < 0.0 else ("相切" if minimum == 0.0 else "分离")
	return {"state": "available", "available": true, "checked_reefs": checked,
		"penetrating_reefs": penetrating, "tangent_reefs": tangent, "clearance_m": minimum,
		"limiting_index": limiting_index, "limiting_name": limiting_name, "relation": relation,
		"text": "航点直连几何 · %s · 已查 %d 圈\n穿入 %d／相切 %d · %s %s\n当前直连段／公开圈；非预测轨迹、船体净距或安全走廊。" % [
			word, checked, penetrating, tangent, limiting_name, _meters(minimum)]}


static func is_point(value: Variant) -> bool:
	return value is Vector2 and value.is_finite()


static func is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func is_label(value: Variant) -> bool:
	return value is String and not value.is_empty()


## Preview and passage validation share this exact length/overflow policy.
## Clearance deliberately permits longer finite scalar segments, as before.
## NaN is an internal rejection sentinel; zero-length manual steps stay valid.
static func route_length(origin: Vector2, target: Vector2) -> float:
	var offset: Vector2 = target - origin
	var dx: float = float(target.x) - float(origin.x)
	var dy: float = float(target.y) - float(origin.y)
	var length_m: float = sqrt(dx * dx + dy * dy)
	if not offset.is_finite() or not is_finite(offset.length()) or not is_finite(length_m):
		return NAN
	return length_m


static func _meters(value: float) -> String:
	if value != 0.0 and absf(value) < 0.1:
		return ("-<0.1 m（负值低于显示分辨率）" if value < 0.0 else "+<0.1 m（正值低于显示分辨率）")
	return ("+" if value > 0.0 else "") + "%.1f m" % value


static func _unavailable(reason: String) -> Dictionary:
	var detail: String = "请选公开航点" if reason == "selection" else "公开几何不可用"
	return {"state": "unavailable", "available": false, "reason": reason,
		"text": "航点直连几何 · " + detail}


## Complete publication validation, including entries after a valid/limiting reef.
static func validate_hazards(hazards: Variant) -> String:
	if not hazards is Array:
		return "hazards"
	for entry: Variant in hazards:
		if not entry is Dictionary or not entry.get("kind", "reef") is String:
			return "hazard"
		if entry.get("kind", "reef") != "reef":
			continue
		if not entry.get("name", "公开礁") is String or not is_point(entry.get("position")) \
			or not is_number(entry.get("radius", 0.0)) or float(entry.get("radius", 0.0)) < 0.0:
			return "hazard"
	return ""


## Single finite segment/circle distance shared by both public projections.
## Interior distance uses a determinant, avoiding residual cancellation at 1/49.
## Endpoint distances use original coordinates; no epsilon changes classification.
static func reef_geometry(origin: Vector2, target: Vector2, reef: Dictionary) -> Dictionary:
	if not origin.is_finite() or not target.is_finite() or not validate_hazards([reef]).is_empty() \
		or reef.get("kind", "reef") != "reef" or origin == target:
		return {"available": false}
	var segment: Vector2 = target - origin
	var offset: Vector2 = reef.position - origin
	if not segment.is_finite() or not offset.is_finite():
		return {"available": false}
	var dx: float = float(target.x) - float(origin.x)
	var dy: float = float(target.y) - float(origin.y)
	var ox: float = float(reef.position.x) - float(origin.x)
	var oy: float = float(reef.position.y) - float(origin.y)
	var ex: float = float(reef.position.x) - float(target.x)
	var ey: float = float(reef.position.y) - float(target.y)
	var squared: float = dx * dx + dy * dy
	var dot: float = ox * dx + oy * dy
	var cross: float = ox * dy - oy * dx
	if not is_finite(squared) or squared <= 0.0 or not is_finite(dot) or not is_finite(cross):
		return {"available": false}
	var length_m: float = sqrt(squared)
	var perpendicular: float = absf(cross) / length_m
	var start_distance: float = sqrt(ox * ox + oy * oy)
	var end_distance: float = sqrt(ex * ex + ey * ey)
	var along: float = dot / length_m
	var distance: float = start_distance if dot <= 0.0 else (end_distance if dot >= squared else perpendicular)
	var clearance: float = distance - float(reef.get("radius", 0.0))
	for value: float in [length_m, perpendicular, start_distance, end_distance, along, distance, clearance]:
		if not is_finite(value):
			return {"available": false}
	return {"available": true, "length_m": length_m, "along_m": along,
		"perpendicular_m": perpendicular, "start_distance_m": start_distance, "end_distance_m": end_distance,
		"distance_m": distance, "clearance_m": clearance,
		"relation": "penetrating" if clearance < 0.0 else ("tangent" if clearance == 0.0 else "separated")}
