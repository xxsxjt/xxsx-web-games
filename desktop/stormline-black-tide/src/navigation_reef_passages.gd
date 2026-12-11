extends RefCounted
## Pure, owned projection of one frozen public snapshot and its remaining preview.
const Clearance = preload("res://src/navigation_clearance.gd")
const BOUNDARY: String = "米制 · 冻结快照 · 从船位沿剩余折线累计的几何参考；重叠圈不合并、不累计接触长度。非时间／电量估计、碰撞预测、安全走廊或自动驾驶；仍须手动 B 下一点，到点不完成目标。"


static func project(public: Variant, preview: Variant) -> Dictionary:
	if not preview is Dictionary or not preview.get("state") is String or not preview.get("available") is bool:
		return _empty("unavailable", "preview", preview)
	var state: String = preview.state
	if state in ["unselected", "finished", "unavailable"]:
		if preview.available or not preview.get("steps") is Array or not preview.steps.is_empty():
			return _empty("unavailable", "preview", preview)
		if state == "finished" and (not _identity(preview) or preview.index != preview.count):
			return _empty("unavailable", "identity", preview)
		if state == "unselected" and preview.get("route_id") != "":
			return _empty("unavailable", "identity", preview)
		return _empty(state, state, preview)
	if state != "available" or not preview.available or not _identity(preview) \
		or preview.index < 0 or preview.index >= preview.count or not preview.get("steps") is Array \
		or preview.steps.size() != preview.count - preview.index:
		return _empty("unavailable", "preview", preview)
	if not public is Dictionary or not _point(public.get("position")) or not _number(public.get("time")) \
		or not _number(preview.get("time")) or float(preview.time) != float(public.time) \
		or not _number(preview.get("total_m")) or float(preview.total_m) < 0.0:
		return _empty("unavailable", "snapshot", preview)
	var origin: Vector2 = public.position
	var total: float = 0.0
	# Validate every step before publishing any contact or cumulative distance.
	for i: int in range(preview.steps.size()):
		var step: Variant = preview.steps[i]
		if not step is Dictionary or not step.get("number") is int or step.number != preview.index + i + 1 \
			or not _label(step.get("label")) or not _point(step.get("origin")) or step.origin != origin \
			or not _point(step.get("target")) or not _number(step.get("distance_m")) \
			or not step.get("coincident") is bool or step.coincident != (origin == step.target) \
			or not step.get("geometric_reference") is bool or step.geometric_reference != (i > 0):
			return _empty("unavailable", "steps", preview)
		var offset: Vector2 = step.target - origin
		var dx: float = float(step.target.x) - float(origin.x)
		var dy: float = float(step.target.y) - float(origin.y)
		var length_m: float = sqrt(dx * dx + dy * dy)
		if not offset.is_finite() or not is_finite(offset.length()) or not is_finite(length_m) \
			or float(step.distance_m) != length_m:
			return _empty("unavailable", "arithmetic", preview)
		if not step.coincident and (not _number(step.get("bearing_degrees")) \
			or float(step.bearing_degrees) < 0.0 or float(step.bearing_degrees) >= 360.0):
			return _empty("unavailable", "steps", preview)
		total += length_m
		if not is_finite(total):
			return _empty("unavailable", "arithmetic", preview)
		origin = step.target
	if total != float(preview.total_m):
		return _empty("unavailable", "total", preview)
	var hazard_error: String = Clearance.validate_hazards(public.get("hazards"))
	if not hazard_error.is_empty():
		return _empty("unavailable", hazard_error, preview)
	var checked: int = 0
	for reef: Dictionary in public.hazards:
		if reef.get("kind", "reef") == "reef":
			checked += 1
	var steps: Array = []
	var contacts: Array = []
	var cumulative: float = 0.0
	var lines: PackedStringArray = [String(preview.route_label), "模拟时刻 %.3f s · 暂停冻结快照" % float(public.time)]
	for source: Dictionary in preview.steps:
		var step: Dictionary = {"number": source.number, "label": source.label,
			"origin": source.origin, "target": source.target, "distance_m": float(source.distance_m),
			"reference_start_m": cumulative, "reference_end_m": cumulative + float(source.distance_m), "contacts": []}
		if not source.coincident:
			for hazard_index: int in range(public.hazards.size()):
				var reef: Dictionary = public.hazards[hazard_index]
				if reef.get("kind", "reef") != "reef":
					continue
				var geometry: Dictionary = Clearance.reef_geometry(source.origin, source.target, reef)
				if not geometry.available:
					return _empty("unavailable", "arithmetic", preview)
				if geometry.relation == "separated":
					continue
				var interval: Dictionary = _interval(geometry, float(reef.get("radius", 0.0)), cumulative)
				if interval.is_empty():
					return _empty("unavailable", "interval", preview)
				interval.merge({"number": source.number, "hazard_index": hazard_index, "name": reef.get("name", "公开礁"),
					"clearance_m": geometry.clearance_m, "relation": geometry.relation})
				step.contacts.append(interval)
			step.contacts.sort_custom(_before)
		step["state"] = "coincident" if source.coincident else ("no_reefs" if checked == 0 else ("no_contact" if step.contacts.is_empty() else "contacts"))
		var detail: String = "同点／无参考线段，不生成穿越记录" if source.coincident else ("无公开礁圈" if checked == 0 else "公开礁圈与本段无接触")
		var rows: PackedStringArray = ["%d. %s · %s m" % [step.number, step.label, _meters(step.distance_m)]]
		if step.contacts.is_empty():
			rows.append(detail)
		for contact: Dictionary in step.contacts:
			var clipping: String = ""
			if contact.start_clipped:
				clipping += "；起端截取（起点已在圈内，非真实穿越边界）"
			if contact.end_clipped:
				clipping += "；终端截取（终点仍在圈内，非真实穿越边界）"
			rows.append("礁[%d] %s · %s · 最小有符号净距 %s\n段内 [%s, %s] m；累计参考 [%s, %s] m\n本圈区间参考长度 %s m%s" % [
				contact.hazard_index, contact.name, "穿入" if contact.relation == "penetrating" else "相切",
				Clearance._meters(contact.clearance_m), _meters(contact.start_m), _meters(contact.end_m),
				_meters(contact.reference_start_m), _meters(contact.reference_end_m), _meters(contact.span_m), clipping])
			contacts.append(contact.duplicate(true))
		step["text"] = "\n".join(rows)
		lines.append(step.text)
		steps.append(step)
		cumulative = step.reference_end_m
	lines.append(BOUNDARY)
	return {"state": "available", "available": true, "reason": "", "text": "\n\n".join(lines),
		"route_id": preview.route_id, "route_label": preview.route_label, "index": preview.index, "count": preview.count,
		"time": float(public.time), "steps": steps, "contacts": contacts, "checked_reefs": checked, "reference_total_m": total}


static func _interval(geometry: Dictionary, radius: float, cumulative: float) -> Dictionary:
	var length_m: float = geometry.length_m
	var along: float = geometry.along_m
	var start: float = clampf(along, 0.0, length_m)
	var end: float = start
	var span: float = 0.0
	var start_clipped: bool = geometry.start_distance_m < radius
	var end_clipped: bool = geometry.end_distance_m < radius
	if geometry.relation == "penetrating":
		# Factorised chord avoids subtracting two nearly equal squares and overflow.
		var difference: float = radius - float(geometry.perpendicular_m)
		var sum: float = radius + float(geometry.perpendicular_m)
		if difference <= 0.0 or not is_finite(sum):
			return {}
		var product: float = difference * sum
		var half: float = sqrt(product) if is_finite(product) and product > 0.0 else sqrt(difference) * sqrt(sum)
		if not is_finite(half) or half <= 0.0:
			return {}
		start = 0.0 if geometry.start_distance_m <= radius else clampf(along - half, 0.0, length_m)
		end = length_m if geometry.end_distance_m <= radius else clampf(along + half, 0.0, length_m)
		# Retain tiny positive spans even when along +/- half round to one endpoint.
		span = length_m if start_clipped and end_clipped else (end if start_clipped else (length_m - along + half if end_clipped else 2.0 * half))
		span = minf(length_m, span)
	var reference_start: float = cumulative + start
	var reference_end: float = cumulative + end
	for value: float in [start, end, span, reference_start, reference_end]:
		if not is_finite(value):
			return {}
	if start > end or span < 0.0 or (geometry.relation == "penetrating" and span <= 0.0):
		return {}
	return {"start_m": start, "end_m": end, "span_m": span, "reference_start_m": reference_start,
		"reference_end_m": reference_end, "start_clipped": start_clipped, "end_clipped": end_clipped}


static func _before(a: Dictionary, b: Dictionary) -> bool:
	return a.start_m < b.start_m or (a.start_m == b.start_m and a.hazard_index < b.hazard_index)


static func _identity(value: Dictionary) -> bool:
	return _label(value.get("route_id")) and _label(value.get("route_label")) \
		and value.get("index") is int and value.get("count") is int and value.count >= 1 and value.count <= 3


static func _empty(state: String, reason: String, preview: Variant) -> Dictionary:
	var detail: String = "未选路线" if state == "unselected" else ("路线已手动走完" if state == "finished" else "公开几何不可用")
	var result: Dictionary = {"state": state, "available": false, "reason": reason,
		"text": "逐礁接触区间 · " + detail, "route_id": "", "route_label": "", "index": -1, "count": 0,
		"time": null, "steps": [], "contacts": []}
	if preview is Dictionary:
		for key: String in ["route_id", "route_label", "index", "count"]:
			if (key in ["route_id", "route_label"] and preview.get(key) is String) \
				or (key in ["index", "count"] and preview.get(key) is int):
				result[key] = preview[key]
	return result


static func _point(value: Variant) -> bool:
	return value is Vector2 and value.is_finite()


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _label(value: Variant) -> bool:
	return value is String and not value.is_empty()


static func _meters(value: float) -> String:
	return "<0.1" if value > 0.0 and value < 0.1 else "%.1f" % value
