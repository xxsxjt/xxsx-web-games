extends RefCounted
## Stateless public geometry, metres. No model, scene, history or disk access.
## Guard order: selection, positions, complete hazard schema, coincidence,
## segment arithmetic, reef arithmetic, then no_reefs/available.
## unavailable: state/available/reason/text; coincident: state/available/text;
## no_reefs adds checked_reefs=0. Only available has clearance/limiting data.


static func project(public: Variant, selected: Variant) -> Dictionary:
	if not selected is Dictionary or not selected.get("active") is bool or not selected.active:
		return _unavailable("selection")
	if not public is Dictionary or not _point(public.get("position")) or not _point(selected.get("point")):
		return _unavailable("input")
	if not public.get("hazards") is Array:
		return _unavailable("hazards")
	var hazards: Array = public.hazards
	# Validate the entire publication before claiming a complete measurement.
	for entry: Variant in hazards:
		if not entry is Dictionary or not entry.get("kind", "reef") is String:
			return _unavailable("hazard")
		if entry.get("kind", "reef") != "reef":
			continue
		if not entry.get("name", "公开礁") is String or not _point(entry.get("position")) \
			or not _number(entry.get("radius", 0.0)) or float(entry.get("radius", 0.0)) < 0.0:
			return _unavailable("hazard")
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
		var offset: Vector2 = reef.position - public.position
		if not offset.is_finite():
			return _unavailable("arithmetic")
		var ox: float = float(reef.position.x) - float(public.position.x)
		var oy: float = float(reef.position.y) - float(public.position.y)
		var dot: float = ox * dx + oy * dy
		var fraction: float = dot / squared
		if not is_finite(dot) or not is_finite(fraction):
			return _unavailable("arithmetic")
		fraction = clampf(fraction, 0.0, 1.0)
		var rx: float = ox - fraction * dx
		var ry: float = oy - fraction * dy
		var distance_squared: float = rx * rx + ry * ry
		if not is_finite(rx) or not is_finite(ry) or not is_finite(distance_squared) or distance_squared < 0.0:
			return _unavailable("arithmetic")
		var distance: float = sqrt(distance_squared)
		var clearance: float = distance - float(reef.get("radius", 0.0))
		if not is_finite(distance) or not is_finite(clearance):
			return _unavailable("arithmetic")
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


static func _point(value: Variant) -> bool:
	return value is Vector2 and value.is_finite()


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _meters(value: float) -> String:
	if value != 0.0 and absf(value) < 0.1:
		return ("-<0.1 m（负值低于显示分辨率）" if value < 0.0 else "+<0.1 m（正值低于显示分辨率）")
	return ("+" if value > 0.0 else "") + "%.1f m" % value


static func _unavailable(reason: String) -> Dictionary:
	var detail: String = "请选公开航点" if reason == "selection" else "公开几何不可用"
	return {"state": "unavailable", "available": false, "reason": reason,
		"text": "航点直连几何 · " + detail}
