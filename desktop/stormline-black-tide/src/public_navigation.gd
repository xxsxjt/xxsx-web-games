extends RefCounted
## Bounded, memory-only navigation projection. Never reads target/cargo state.
const LIMIT := 12
const NEAR_METERS := 8.0


static func routes(public: Dictionary) -> Array:
	var result: Array = []
	var return_points: Array = []
	var harbor: Dictionary = {}
	if is_point(public.get("harbor")):
		harbor = _point("港心（非交付判定）", public.harbor)
		result.append(_route("harbor", "港心", [harbor]))
	if is_point(public.get("beacon")):
		var beacon := _point("搜索区中心（非舱位）", public.beacon)
		result.append(_route("search", "搜索区中心（非舱位）", [beacon]))
		return_points.append(beacon)
	if not harbor.is_empty():
		return_points.append(harbor)
	var survey := survey_data(public.get("tide_survey"))
	var stations: Array = survey.get("stations", [])
	var current := int(survey.get("completed", 0))
	if current >= 0 and current < stations.size() and is_point(stations[current]):
		var label := "潮站 %s（仍须 E 取样）" % ("A" if current == 0 else "B")
		result.append(_route("tide-%d" % current, label, [_point(label, stations[current])]))
	var hazards := hazard_entries(public.get("hazards"))
	for index in range(mini(hazards.size(), 8)):
		if not is_hazard(hazards[index]):
			continue
		var hazard: Dictionary = hazards[index]
		if hazard.get("kind") != "reef":
			continue
		for side in [-1, 1]:
			if result.size() >= LIMIT:
				break
			var label := String(hazard.get("name", "公开礁")) + ("西侧参考" if side == -1 else "东侧参考")
			var point: Vector2 = hazard.position + Vector2(side * (maxf(0.0, float(hazard.get("radius", 0.0))) + 18.0), 0)
			if not is_point(point):
				continue
			var points := [_point(label, point)]
			points.append_array(return_points)
			result.append(_route("reef-%d-%d" % [index, side], label + "→搜索→港", points))
	return result


static func project(public: Dictionary, route_id: String, index: int) -> Dictionary:
	var options := routes(public)
	var route: Dictionary = {}
	for option in options:
		if option.id == route_id:
			route = option
			break
	var view := {"routes": options, "route_id": route_id, "index": index, "active": false,
		"summary": "导航未选 · N 换线 / B 下一点 / C 清空", "detail": "仅公开参考；不自动驾驶或保证避礁。"}
	if route_id.is_empty():
		if options.is_empty():
			view.summary = "公开航点不可用 · N 换线 / C 清空"
		return view
	if route.is_empty():
		view.summary = "航点已不可用 · N 换线 / C 清空"
		return view
	# routes() owns validation and the bounded, public-only point shape.
	var points: Array = route.points
	if index < 0 or index >= points.size():
		view.summary = "路线已手动走完 · N 换线 / C 清空"
		return view
	var point: Dictionary = points[index]
	view.merge({"active": true, "point": point.position, "label": point.label, "count": points.size()}, true)
	view.summary = "%d/%d %s" % [index + 1, points.size(), point.label]
	view.detail = "船位不可用 · 仅公开参考；仍须手动驾驶。"
	if is_point(public.get("position")):
		var offset: Vector2 = point.position - Vector2(public.position)
		var distance := offset.length()
		if not offset.is_finite() or not is_finite(distance):
			return view
		var bearing := 0.0 if distance == 0.0 else fposmod(rad_to_deg(atan2(offset.x, -offset.y)), 360.0)
		var range_text := "<0.1" if distance > 0.0 and distance < 0.1 else "%.1f" % distance
		view.merge({"distance_m": distance, "bearing_degrees": bearing, "coincident": distance == 0.0, "near": distance <= NEAR_METERS})
		view.detail = "船距 %sm · %s%s" % [range_text, "同点／无方位" if distance == 0.0 else "北基准 %03d°" % (roundi(bearing) % 360), " · 近点，仍须手动 B" if distance <= NEAR_METERS else ""]
	return view


static func _point(label: String, position: Vector2) -> Dictionary:
	return {"label": label, "position": position}


static func _route(id: String, label: String, points: Array) -> Dictionary:
	var available: Array = []
	for index in range(mini(points.size(), 3)):
		var point: Variant = points[index]
		if _is_route_point(point):
			available.append(_point(point.label, point.position))
	return {"id": id, "label": label, "points": available}


## Shared public presentation guards. Missing data never triggers a model lookup.
static func is_point(value: Variant) -> bool:
	return value is Vector2 and value.is_finite()


static func is_number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func hazard_entries(value: Variant) -> Array:
	return value if value is Array else []


static func is_hazard(value: Variant) -> bool:
	return value is Dictionary and is_point(value.get("position")) \
		and is_number(value.get("radius", 0.0)) \
		and value.get("kind", "reef") is String and value.get("name", "公开礁") is String


static func survey_data(value: Variant) -> Dictionary:
	if not value is Dictionary or not value.get("stations", []) is Array:
		return {}
	var stations: Array = value.get("stations", [])
	var completed: Variant = value.get("completed", 0)
	if not completed is int or completed < 0 or completed > stations.size():
		return {}
	# Keep original station indices, including unavailable entries. Never retarget B to A.
	var public_stations: Array = []
	for station in stations:
		public_stations.append(station if is_point(station) else null)
	var result := {"stations": public_stations, "completed": completed}
	for field: String in ["radius", "progress", "speed_limit"]:
		var number: Variant = value.get(field, 0.0)
		result[field] = float(number) if is_number(number) else 0.0
	return result


static func can_sample(survey: Dictionary) -> bool:
	var stations: Variant = survey.get("stations")
	var current: Variant = survey.get("completed")
	return stations is Array and current is int and current >= 0 and current < stations.size() \
		and is_point(stations[current]) and is_number(survey.get("radius")) \
		and float(survey.radius) > 0.0 and is_number(survey.get("speed_limit")) and float(survey.speed_limit) > 0.0


static func _is_route_point(value: Variant) -> bool:
	return value is Dictionary and value.get("label") is String and is_point(value.get("position"))
