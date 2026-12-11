extends RefCounted
## Stateless projection of the current public route, never a captured itinerary.
const Clearance = preload("res://src/navigation_clearance.gd")
const BOUNDARY: String = "后续航段与总距仅为几何参考；非已航距离、时间或电量估计、碰撞预测或安全走廊。仍须手动驾驶并按 B 下一点；到点不自动推进。"


static func project(public: Variant, navigation: Variant) -> Dictionary:
	if not navigation is Dictionary or not navigation.get("route_id") is String \
		or not navigation.get("active") is bool or not navigation.get("index") is int:
		return _empty("unavailable", "selection", "剩余航线不可用 · 选择数据无效")
	var id: String = navigation.route_id
	var index: int = navigation.index
	if id.is_empty():
		return _empty("unselected", "unselected", "剩余航线未选 · N 换线；仍须手动 B") if not navigation.active else _empty("unavailable", "selection", "剩余航线不可用 · 选择数据无效")
	if not navigation.get("routes") is Array:
		return _empty("unavailable", "routes", "剩余航线不可用 · 路线列表无效")
	var matches: int = 0
	var route: Dictionary = {}
	for candidate: Variant in navigation.routes:
		if not candidate is Dictionary or not candidate.get("id") is String:
			return _empty("unavailable", "routes", "剩余航线不可用 · 路线列表无效")
		if candidate.id == id:
			matches += 1
			route = candidate
	if matches != 1:
		return _empty("unavailable", "identity", "剩余航线不可用 · 路线失效或身份不唯一")
	if not _label(route.get("label")) or not route.get("points") is Array:
		return _empty("unavailable", "route", "剩余航线不可用 · 路线几何无效")
	var points: Array = route.points
	if points.is_empty() or points.size() > 3:
		return _empty("unavailable", "route", "剩余航线不可用 · 路线几何无效")
	for point: Variant in points:
		if not point is Dictionary or not _label(point.get("label")) or not _point(point.get("position")):
			return _empty("unavailable", "route", "剩余航线不可用 · 路线几何无效")
	if index == points.size() and not navigation.active:
		var finished: Dictionary = _empty("finished", "finished", "路线已手动走完 · N 换线；预览不完成目标")
		finished.merge({"route_id": id, "route_label": route.label, "index": index, "count": points.size()}, true)
		return finished
	if index < 0 or index >= points.size() or not navigation.active:
		return _empty("unavailable", "index", "剩余航线不可用 · 手动序号或启用状态无效")
	if not _point(navigation.get("point")) or navigation.point != points[index].position:
		return _empty("unavailable", "point", "剩余航线不可用 · 当前航点与路线不一致")
	if not public is Dictionary or not _point(public.get("position")) or not _number(public.get("time")):
		return _empty("unavailable", "snapshot", "剩余航线不可用 · 船位或模拟时刻无效")
	var steps: Array = []
	var origin: Vector2 = public.position
	var total: float = 0.0
	for current: int in range(index, points.size()):
		var target: Vector2 = points[current].position
		var offset: Vector2 = target - origin
		# Check native offset overflow, then scalar squares to retain tiny lengths.
		var dx: float = float(target.x) - float(origin.x)
		var dy: float = float(target.y) - float(origin.y)
		var length_m: float = sqrt(dx * dx + dy * dy)
		if not offset.is_finite() or not is_finite(offset.length()) or not is_finite(length_m):
			return _empty("unavailable", "arithmetic", "剩余航线不可用 · 距离运算溢出")
		total += length_m
		if not is_finite(total):
			return _empty("unavailable", "arithmetic", "剩余航线不可用 · 总距运算溢出")
		var step: Dictionary = {"number": current + 1, "label": points[current].label,
			"origin": origin, "target": target, "distance_m": length_m, "coincident": target == origin,
			"geometric_reference": current != index}
		if not step.coincident:
			var bearing: float = fposmod(rad_to_deg(atan2(dx, -dy)), 360.0)
			step["bearing_degrees"] = 0.0 if bearing == 0.0 else bearing
		steps.append(step)
		origin = target
	var lines: PackedStringArray = [String(route.label), "模拟时刻 %.3f s · 暂停快照" % float(public.time)]
	for step: Dictionary in steps:
		# Only required public fields enter clearance; retain the complete hazard array
		# and its original indices, including malformed entries and non-reef kinds.
		var clearance: Dictionary = Clearance.project({"position": step.origin, "hazards": public.get("hazards")}, {"active": true, "point": step.target})
		if step.geometric_reference:
			# Replace only generated framing; reef names may contain those words too.
			clearance.text = "后续直线参考段几何" + String(clearance.text).trim_prefix("航点直连几何")
			if clearance.get("state") == "available":
				clearance.text = String(clearance.text).trim_suffix("当前直连段／公开圈；非预测轨迹、船体净距或安全走廊。") + "后续直线参考段／公开圈；非预测轨迹、船体净距或安全走廊。"
		step["clearance"] = clearance
		step["text"] = "%d. %s · %s\n%s m · %s\n%s" % [step.number, step.label,
			"后续直线几何参考" if step.geometric_reference else "冻结船位至当前航点",
			_meters(step.distance_m), "同点／无方位" if step.coincident else "北基准 %03d°" % (roundi(step.bearing_degrees) % 360), clearance.text]
		lines.append(step.text)
	lines.append("剩余直线参考总距 %s m（几何参考）" % _meters(total))
	lines.append(BOUNDARY)
	return {"state": "available", "available": true, "reason": "", "text": "\n\n".join(lines),
		"route_id": id, "route_label": route.label, "index": index, "count": points.size(),
		"time": float(public.time), "steps": steps, "total_m": total}


static func _empty(state: String, reason: String, text: String) -> Dictionary:
	return {"state": state, "available": false, "reason": reason, "text": text,
		"route_id": "", "route_label": "", "index": -1, "count": 0, "time": null, "steps": []}


static func _point(value: Variant) -> bool:
	return value is Vector2 and value.is_finite()


static func _label(value: Variant) -> bool:
	return value is String and not value.is_empty()


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _meters(value: float) -> String:
	return "<0.1" if value > 0.0 and value < 0.1 else "%.1f" % value
