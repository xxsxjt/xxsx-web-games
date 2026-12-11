extends RefCounted
## Owned full-candidate adapter. Geometry and interval policy remain in Preview/Passages.
const Chart = preload("res://src/navigation_route_chart.gd")
const Clearance = preload("res://src/navigation_clearance.gd")
const Preview = preload("res://src/navigation_route_preview.gd")
const Passages = preload("res://src/navigation_reef_passages.gd")
const FIELDS: Array[String] = ["number", "hazard_index", "name", "relation", "start_m", "end_m",
	"reference_start_m", "reference_end_m", "span_m", "clearance_m", "start_clipped", "end_clipped"]
const SYMBOLS: String = "图示逐礁接触 · 完整候选，累计从同次冻结船位起算，与手动剩余路线不同。橙红虚线＝穿入，菱形＝相切，方框＝圈内端点截取；亚像素／重合穿入用圆点，符号不表示实际区间长度。重名、重叠和接点记录独立，不合并或累计重叠长度。公开几何无接触不代表安全；非碰撞预测或自动驾驶。"


static func compose(public: Variant, comparison: Variant) -> Dictionary:
	var world: Dictionary = Chart.compose(public, comparison)
	if not world.available:
		return _empty(world.reason)
	if not Clearance.is_number(comparison.get("time")) or float(comparison.time) != world.time:
		return _empty("time")
	var routes: Array = []
	for row: Dictionary in world.rows:
		routes.append({"id": row.route_id, "label": row.route_label, "points": row.points.duplicate(true)})
	var rows: Array = []
	for row: Dictionary in world.rows:
		var result: Dictionary = {"route_id": row.route_id, "available": false, "reason": "distance", "steps": [], "contacts": []}
		if row.distance_available:
			var preview: Dictionary = Preview.project(public, {"routes": routes, "route_id": row.route_id,
				"index": 0, "active": true, "point": row.points[0].position})
			var passages: Dictionary = Passages.project(public, preview)
			result.reason = passages.reason
			if passages.available:
				result.available = true
				for step: Dictionary in passages.steps:
					var owned: Dictionary = {}
					for field: String in ["number", "label", "origin", "target", "distance_m", "reference_start_m", "reference_end_m", "state"]:
						owned[field] = step[field]
					owned["contacts"] = []
					for contact: Dictionary in step.contacts:
						var record: Dictionary = {"route_id": row.route_id}
						for field: String in FIELDS:
							record[field] = contact[field]
						owned.contacts.append(record)
						result.contacts.append(record.duplicate(true))
					result.steps.append(owned)
		rows.append(result)
	return {"available": true, "state": world.state, "reason": "", "world": world, "rows": rows}


static func _empty(reason: String, message: String = "图示逐礁接触不可用") -> Dictionary:
	return {"available": false, "state": "unavailable", "reason": reason,
		"text": message + "\n" + SYMBOLS, "world": {}, "rows": [], "contacts": []}


static func _valid(source: Variant, world: Dictionary) -> bool:
	if not source is Dictionary or not source.get("available") is bool or not source.available \
		or not Chart._world_valid(world) or source.get("world") != world \
		or not source.get("rows") is Array or source.rows.size() != world.rows.size():
		return false
	for i: int in range(source.rows.size()):
		var row: Variant = source.rows[i]
		var route: Dictionary = world.rows[i]
		if not row is Dictionary or row.get("route_id") != route.route_id or not row.get("available") is bool \
			or not row.get("reason") is String or not row.get("steps") is Array or not row.get("contacts") is Array:
			return false
		if not row.available:
			if not row.steps.is_empty() or not row.contacts.is_empty():
				return false
			continue
		if not route.distance_available or row.steps.size() != route.points.size():
			return false
		var origin: Vector2 = world.position
		var cumulative: float = 0.0
		var records: Array = []
		for j: int in range(row.steps.size()):
			var step: Variant = row.steps[j]
			if not step is Dictionary or not step.get("number") is int or step.number != j + 1 \
				or step.get("origin") != origin or step.get("target") != route.points[j].position \
				or step.get("label") != route.points[j].label or not step.get("state") is String \
				or not step.get("contacts") is Array or not Clearance.is_number(step.get("distance_m")) \
				or step.distance_m < 0.0 or step.distance_m != Clearance.route_length(origin, route.points[j].position) \
				or not Clearance.is_number(step.get("reference_start_m")) \
				or not Clearance.is_number(step.get("reference_end_m")) or step.reference_start_m != cumulative \
				or step.get("reference_end_m") != cumulative + step.distance_m:
				return false
			var previous_start: float = -1.0
			var previous_index: int = -1
			for contact: Variant in step.contacts:
				if not _contact_valid(contact, step, row.route_id, world.reefs):
					return false
				if contact.start_m < previous_start or (contact.start_m == previous_start and contact.hazard_index <= previous_index):
					return false
				previous_start = contact.start_m
				previous_index = contact.hazard_index
				records.append(contact)
			origin = step.target
			cumulative = step.reference_end_m
		if not is_finite(cumulative) or cumulative != route.distance_m or records != row.contacts:
			return false
	return true


static func _contact_valid(contact: Variant, step: Dictionary, id: String, reefs: Array) -> bool:
	if not contact is Dictionary or contact.get("route_id") != id or not contact.get("number") is int \
		or contact.number != step.number or not contact.get("hazard_index") is int \
		or not contact.get("name") is String or contact.get("relation") not in ["penetrating", "tangent"] \
		or not contact.get("start_clipped") is bool or not contact.get("end_clipped") is bool:
		return false
	var found: bool = false
	for reef: Dictionary in reefs:
		if reef.hazard_index == contact.hazard_index and reef.name == contact.name:
			found = true
	if not found:
		return false
	for field: String in ["start_m", "end_m", "span_m", "reference_start_m", "reference_end_m", "clearance_m"]:
		if not Clearance.is_number(contact.get(field)):
			return false
	return step.distance_m > 0.0 and contact.start_m >= 0.0 and contact.start_m <= contact.end_m \
		and contact.end_m <= step.distance_m and contact.span_m <= step.distance_m \
		and contact.reference_start_m == step.reference_start_m + contact.start_m \
		and contact.reference_end_m == step.reference_start_m + contact.end_m \
		and ((contact.relation == "penetrating" and contact.span_m > 0.0 and contact.clearance_m < 0.0) \
			or (contact.relation == "tangent" and contact.span_m == 0.0 and contact.start_m == contact.end_m \
				and contact.clearance_m == 0.0 and not contact.start_clipped and not contact.end_clipped))


static func project(source: Variant, world: Dictionary, id: String, size: Vector2) -> Dictionary:
	return project_layers(source, world, id, size).contacts


## Raw frozen sources only: one owned base projection serves both native layers.
static func project_layers(source: Variant, world: Dictionary, id: String, size: Vector2) -> Dictionary:
	var base: Dictionary = Chart.project(world, id, size)
	return {"chart": base, "contacts": _project_contacts(source, world, id, size, base)}


static func _project_contacts(source: Variant, world: Dictionary, id: String, size: Vector2, base: Dictionary) -> Dictionary:
	if not _valid(source, world):
		return _empty("source")
	if world.rows.is_empty():
		return _empty("empty", "图示逐礁接触 · 无公开候选")
	var chosen: Dictionary = {}
	for row: Dictionary in source.rows:
		if row.route_id == id:
			chosen = row
	if chosen.is_empty():
		return _empty("identity", "图示逐礁接触 · 图示候选已失效，不可用")
	if not chosen.available:
		return _empty(chosen.reason)
	# Exactly the base chart's fit and transform. No independent contact fitting.
	if not base.available:
		return _empty("projection")
	var contacts: Array = []
	for step: Dictionary in chosen.steps:
		for contact: Dictionary in step.contacts:
			var ends: Array[Vector2] = []
			for distance: float in [contact.start_m, contact.end_m]:
				var fraction: float = distance / float(step.distance_m)
				var point: Vector2 = Vector2(float(step.origin.x) + (float(step.target.x) - float(step.origin.x)) * fraction,
					float(step.origin.y) + (float(step.target.y) - float(step.origin.y)) * fraction)
				var pixel: Vector2 = Chart._pixel(point, base.center_world.x, base.center_world.y, base.scale_px_per_m, size)
				if not point.is_finite() or not pixel.is_finite():
					return _empty("pixel")
				ends.append(pixel)
			var record: Dictionary = contact.duplicate(true)
			record.merge({"from": ends[0], "to": ends[1],
				"point_symbol": contact.relation == "tangent" or ends[0].distance_to(ends[1]) < 1.0})
			contacts.append(record)
	return {"available": true, "route_id": id, "contacts": contacts, "reason": "",
		"state": "no_reefs" if world.reefs.is_empty() else ("no_contact" if contacts.is_empty() else "contacts"),
		"text": _details(chosen)}


static func _details(row: Dictionary) -> String:
	var lines: PackedStringArray = [SYMBOLS, "图示 ID：" + row.route_id]
	for step: Dictionary in row.steps:
		lines.append("步骤 %d · %s · %s m" % [step.number, step.label, str(step.distance_m)])
		if step.contacts.is_empty():
			lines.append("零长步骤，不生成接触记录" if step.state == "coincident" else ("无公开礁圈" if step.state == "no_reefs" else "本段与公开礁圈无接触"))
		for contact: Dictionary in step.contacts:
			var clipping: String = ""
			if contact.start_clipped:
				clipping += "；起端截取：起点严格在圈内，非实际穿越边界"
			if contact.end_clipped:
				clipping += "；终端截取：终点严格在圈内，非实际穿越边界"
			lines.append("步骤 %d / 礁 R%d · %s · %s\n段内 [%s, %s] m；完整候选累计 [%s, %s] m\n原区间长度 %s m；最小有符号净距 %s m%s" % [
				contact.number, contact.hazard_index, contact.name, "穿入" if contact.relation == "penetrating" else "相切",
				str(contact.start_m), str(contact.end_m), str(contact.reference_start_m), str(contact.reference_end_m),
				str(contact.span_m), str(contact.clearance_m), clipping])
	return "\n".join(lines)
