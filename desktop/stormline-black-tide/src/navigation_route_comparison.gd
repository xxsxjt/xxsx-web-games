extends RefCounted
## Stateless, owned comparison of the caller's complete public candidate list.
const Clearance = preload("res://src/navigation_clearance.gd")
const Preview = preload("res://src/navigation_route_preview.gd")
const Passages = preload("res://src/navigation_reef_passages.gd")
const BOUNDARY: String = "完整候选几何：均从同一冻结船位经候选第一点至末点，与剩余预览的手动进度口径不同。候选终点和点数可不同；保持原序，不排名或推荐，较短不表示更优。距离与接触统计仅来自公开参考折线；仍须手动驾驶及原 N 换线／B 下一点／C 清空。不提供时间、电量、成本估计、碰撞预测或安全保证。"


static func project(public: Variant, navigation: Variant) -> Dictionary:
	# Validate the entire publication before exposing even its first candidate.
	if not navigation is Dictionary or not navigation.get("route_id") is String \
		or not navigation.get("routes") is Array or navigation.routes.size() > 12:
		return _unavailable("routes")
	var identities: Dictionary = {}
	for candidate: Variant in navigation.routes:
		if not candidate is Dictionary or not Clearance.is_label(candidate.get("id")) \
			or identities.has(candidate.id) or not Clearance.is_label(candidate.get("label")) \
			or not candidate.get("points") is Array or candidate.points.is_empty() or candidate.points.size() > 3:
			return _unavailable("candidate")
		identities[candidate.id] = true
		for point: Variant in candidate.points:
			if not point is Dictionary or not Clearance.is_label(point.get("label")) or not Clearance.is_point(point.get("position")):
				return _unavailable("point")
	var rows: Array = []
	var lines: PackedStringArray = ["完整候选几何 · 原序公开候选 %d 条" % navigation.routes.size()]
	for candidate: Dictionary in navigation.routes:
		# No second route book or geometry algorithm: index zero is projection-only.
		var selection: Dictionary = {"routes": navigation.routes, "route_id": candidate.id,
			"index": 0, "active": true, "point": candidate.points[0].position}
		var preview: Dictionary = Preview.project(public, selection)
		var passages: Dictionary = Passages.project(public, preview)
		var points: Array = []
		for point: Dictionary in candidate.points:
			points.append({"label": point.label, "position": point.position})
		var row: Dictionary = {"route_id": candidate.id, "route_label": candidate.label,
			"current": candidate.id == navigation.route_id, "points": points,
			"distance_available": preview.available, "distance_m": null, "distance_reason": preview.reason,
			"contacts_available": passages.available, "contacts_reason": passages.reason,
			"penetrating_count": null, "tangent_count": null, "reef_count": null}
		var distance_text: String = "完整候选折线总距不可用"
		if preview.available:
			row.distance_m = preview.total_m
			distance_text = "完整候选折线总距 %s m" % Preview._meters(preview.total_m)
		var contact_text: String = "接触摘要不可用（不发布部分计数）"
		if passages.available:
			var penetrating: int = 0
			var tangent: int = 0
			var reefs: Dictionary = {}
			for contact: Dictionary in passages.contacts:
				if contact.relation == "penetrating":
					penetrating += 1
				elif contact.relation == "tangent":
					tangent += 1
				reefs[contact.hazard_index] = true
			row.penetrating_count = penetrating
			row.tangent_count = tangent
			row.reef_count = reefs.size()
			contact_text = "无接触记录（不同公开礁圈 0）" if passages.contacts.is_empty() else "穿入 %d／相切 %d 条接触记录 · 不同公开礁圈 %d" % [penetrating, tangent, reefs.size()]
		var order: PackedStringArray = ["冻结船位"]
		var origin: Variant = public.get("position") if public is Dictionary else null
		for i: int in range(candidate.points.size()):
			var point: Dictionary = candidate.points[i]
			order.append("%d. %s（%.1f, %.1f m）%s" % [i + 1, point.label, point.position.x, point.position.y,
				" · 同点／无方位／无参考线段" if point.position == origin else ""])
			origin = point.position
		row["text"] = "%s%s · %d 点 · 终点：%s\n%s\n%s\n%s" % [
			"当前路线 · " if row.current else "", candidate.label, candidate.points.size(), candidate.points.back().label,
			" → ".join(order), distance_text, contact_text]
		rows.append(row)
		lines.append(row.text)
	if rows.is_empty():
		lines.append("无公开候选")
	lines.append(BOUNDARY)
	var time: Variant = public.get("time") if public is Dictionary else null
	return {"state": "empty" if rows.is_empty() else "available", "available": true, "reason": "",
		"time": float(time) if Clearance.is_number(time) else null, "rows": rows, "text": "\n\n".join(lines)}


static func _unavailable(reason: String) -> Dictionary:
	return {"state": "unavailable", "available": false, "reason": reason, "time": null, "rows": [],
		"text": "公开航线对照不可用 · 候选列表无效（整份停用）\n" + BOUNDARY}
