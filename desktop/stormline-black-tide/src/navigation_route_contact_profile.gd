extends RefCounted
## Distance-field adapter only. Call after the full Stage84 source AND projection pass.
## No geometry, cumulative summation, snapshots, nodes or disk.
const NOTE: String = "累计里程接触剖面 · 完整候选，从同次冻结船位起算，区别于实际剩余导航。横轴单位：米。穿入＝区间带（投影重合仍为穿入圆点），相切＝菱形，方框＝圈内端点截取；白色轮廓及已定位文字＝当前定位。公开几何不代表安全。各接触独立，不合并或累计重叠长度。"

static func unavailable(reason: String) -> Dictionary:
	var message: String = "非法源，剖面不可用"
	match reason:
		"empty": message = "无公开候选"
		"identity": message = "图示候选已失效"
		"distance": message = "完整候选距离不可用"
		"projection", "pixel": message = "绘制尺寸或当前投影不可用；行按钮禁用"
	return {"available": false, "reason": reason, "text": NOTE + "\n" + message, "steps": [], "contacts": []}

static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))

static func _range(value: Variant, total: float) -> bool:
	return _number(value) and float(value) >= 0.0 and float(value) <= total

static func _fraction(value: float, total: float) -> float:
	# A legal zero-distance route has only zero references; never divide it.
	return 0.0 if total == 0.0 else value / total

static func build(route: Variant, row: Variant, state: String = "contacts") -> Dictionary:
	if not route is Dictionary or not row is Dictionary or not route.get("route_id") is String \
		or route.route_id.is_empty() or row.get("route_id") != route.route_id \
		or not route.get("distance_available") is bool or not row.get("available") is bool:
		return unavailable("source")
	if not route.distance_available or not row.available:
		return unavailable("distance")
	if not _number(route.get("distance_m")) or float(route.distance_m) < 0.0 \
		or not row.get("steps") is Array or row.steps.is_empty() or not row.get("contacts") is Array:
		return unavailable("source")
	var total: float = float(route.distance_m)
	var steps: Array = []
	var contacts: Array = []
	var previous: float = 0.0
	var identities: Array = []
	var lines: PackedStringArray = [NOTE, "横轴：0 至 %s m（完整候选累计距离）" % str(route.distance_m)]
	for raw: Variant in row.steps:
		if not raw is Dictionary or not raw.get("number") is int or raw.number != steps.size() + 1 \
			or not raw.get("label") is String or not raw.get("contacts") is Array \
			or not _range(raw.get("reference_start_m"), total) or not _range(raw.get("reference_end_m"), total) \
			or raw.reference_start_m != previous or raw.reference_end_m < raw.reference_start_m \
			or not _range(raw.get("distance_m"), total):
			return unavailable("source")
		var step: Dictionary = raw.duplicate(true)
		step["fraction"] = _fraction(float(raw.reference_end_m), total)
		steps.append(step)
		previous = float(raw.reference_end_m)
		lines.append("步骤 %d · %s · 原长度 %s m；累计 [%s, %s] m（终点）" % [raw.number, raw.label, str(raw.distance_m), str(raw.reference_start_m), str(raw.reference_end_m)])
		for record: Variant in raw.contacts:
			if not record is Dictionary or raw.distance_m <= 0.0 or record.get("route_id") != route.route_id \
				or not record.get("number") is int or record.number != raw.number \
				or not record.get("hazard_index") is int or record.hazard_index < 0 \
				or not record.get("name") is String or record.get("relation") not in ["penetrating", "tangent"] \
				or not record.get("start_clipped") is bool or not record.get("end_clipped") is bool \
				or not _range(record.get("reference_start_m"), total) or not _range(record.get("reference_end_m"), total) \
				or record.reference_start_m < raw.reference_start_m or record.reference_end_m > raw.reference_end_m \
				or record.reference_end_m < record.reference_start_m or not _range(record.get("span_m"), float(raw.distance_m)):
				return unavailable("source")
			if (record.relation == "penetrating" and record.span_m <= 0.0) \
				or (record.relation == "tangent" and (record.span_m != 0.0 or record.reference_start_m != record.reference_end_m or record.start_clipped or record.end_clipped)):
				return unavailable("source")
			var identity: Dictionary = identity_of(record)
			if identity in identities:
				return unavailable("source")
			identities.append(identity)
			var contact: Dictionary = record.duplicate(true)
			contact["start_fraction"] = _fraction(float(record.reference_start_m), total)
			contact["end_fraction"] = _fraction(float(record.reference_end_m), total)
			contacts.append(contact)
	if previous != total:
		return unavailable("source")
	var originals: Array = []
	for step: Dictionary in row.steps:
		originals.append_array(step.contacts)
	if originals != row.contacts:
		return unavailable("source")
	if total == 0.0:
		lines.append("合法零总长：所有步骤终点均在 0 m；无接触，不代表安全。")
	if state == "no_reefs":
		lines.append("无公开礁圈。")
	elif contacts.is_empty():
		lines.append("当前完整候选无接触；不代表安全。")
	return {"available": true, "reason": "", "route_id": route.route_id, "distance_m": route.distance_m,
		"state": state, "text": "\n".join(lines), "steps": steps, "contacts": contacts}

static func identity_of(record: Dictionary) -> Dictionary:
	return {"route_id": record.route_id, "number": record.number, "hazard_index": record.hazard_index}

static func project(profile: Dictionary, width: Variant) -> Dictionary:
	if not bool(profile.get("available", false)):
		return profile.duplicate(true)
	if not _number(width) or float(width) <= 0.0:
		return unavailable("projection")
	var result: Dictionary = profile.duplicate(true)
	result["width"] = float(width)
	for step: Dictionary in result.steps:
		if not _range(step.get("fraction"), 1.0):
			return unavailable("source")
		step["x"] = float(step.fraction) * float(width)
	for contact: Dictionary in result.contacts:
		if not _range(contact.get("start_fraction"), 1.0) or not _range(contact.get("end_fraction"), 1.0) or contact.start_fraction > contact.end_fraction:
			return unavailable("source")
		# Divide before multiplying: even enormous finite metre fields stay finite.
		contact["from_x"] = float(contact.start_fraction) * float(width)
		contact["to_x"] = float(contact.end_fraction) * float(width)
		contact["point_symbol"] = contact.relation == "penetrating" and contact.to_x - contact.from_x < 1.0
	return result
