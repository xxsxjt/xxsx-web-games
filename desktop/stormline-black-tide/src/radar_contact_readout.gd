extends RefCounted
## Presentation-only selection. Owns scalar identity fields, never a snapshot.
var _selection: Dictionary = {}


## Match the radar's existing absent-key defaults; present values must be bools.
static func disclosure_valid(value: Dictionary) -> bool:
	var scanned_valid: bool = value.get("scanned", false) is bool
	var visibility_valid: bool = value.get("target_visible", true) is bool
	return scanned_valid and visibility_valid


static func unavailable() -> Dictionary:
	return {"status": "unavailable", "text": "接触读数不可用"}


func clear() -> void:
	_selection.clear()


## Index IDs are accepted at selection time only, then bound to semantic identity.
func select(value: Dictionary, id: String) -> Dictionary:
	if not disclosure_valid(value):
		clear()
		return unavailable()
	clear()
	if id in ["harbor", "beacon", "cargo"]:
		_selection = {"id": id}
	elif id.begins_with("hazard:"):
		var suffix: String = id.trim_prefix("hazard:")
		var hazards: Variant = value.get("hazards")
		var length: int = suffix.length()
		if not hazards is Array or length == 0 or length > 19:
			return unavailable()
		if length > 1 and suffix[0] == "0":
			return unavailable()
		for offset: int in range(length):
			var digit: int = suffix.unicode_at(offset)
			if digit < 48 or digit > 57:
				return unavailable()
		# Canonical ASCII digits permit a lexical int64 bound before conversion.
		if length == 19 and suffix.casecmp_to("9223372036854775807") > 0:
			return unavailable()
		var index: int = suffix.to_int()
		if index >= hazards.size():
			return unavailable()
		var identity: Array = _hazard_identity(hazards[index])
		if identity.is_empty():
			return unavailable()
		_selection = {"id": "hazard", "identity": identity}
	return readout(value)


func readout(value: Dictionary) -> Dictionary:
	# Validate BOTH flags before selection dispatch, conversions or disclosure.
	if not disclosure_valid(value):
		clear()
		return unavailable()
	if _selection.is_empty():
		return unavailable()
	var id: String = _selection.id
	var point: Variant
	var name: String = ""
	var kind: String = id
	var radius: float = 0.0
	if id == "hazard":
		var found: int = _unique_hazard_index(value.get("hazards"), _selection.identity)
		if found == -1:
			clear()
			return unavailable()
		var identity: Array = _selection.identity
		kind = identity[0]
		name = identity[1]
		point = identity[2]
		radius = identity[3]
		id = "hazard:%d" % found
	elif id == "harbor":
		point = value.get("harbor")
		name = "港口"
	elif id == "beacon" and not value.get("scanned", false):
		point = value.get("beacon")
		name = "信号区中心"
	elif id == "cargo" and value.get("scanned", false):
		point = value.get("cargo_position")
		name = "回收舱" if value.get("target_visible", true) else "舱迹"
	var tug: Variant = value.get("position")
	if not point is Vector2 or not tug is Vector2 or not point.is_finite() or not tug.is_finite():
		clear()
		return unavailable()
	var offset: Vector2 = point - tug
	var distance: float = offset.length()
	if not offset.is_finite() or not is_finite(distance):
		clear()
		return unavailable()
	var bearing: Variant = null if distance == 0.0 else fposmod(rad_to_deg(atan2(offset.x, -offset.y)), 360.0)
	var bearing_text: String = "同位" if bearing == null else "北基准%03d°" % (int(roundf(bearing)) % 360)
	return {"status": "valid", "id": id, "kind": kind, "name": name,
		"position": point, "radius": radius, "range_m": distance, "bearing_degrees": bearing,
		"text": "%s · 船距%.1fm · %s" % [name, distance, bearing_text]}


static func _hazard_identity(raw: Variant) -> Array:
	if not raw is Dictionary:
		return []
	for key: String in ["kind", "name"]:
		if not raw.get(key) is String or raw[key].is_empty():
			return []
	if not raw.get("position") is Vector2 or not raw.position.is_finite():
		return []
	var radius: Variant = raw.get("radius")
	if not (radius is int or radius is float) or not is_finite(float(radius)) or float(radius) < 0.0:
		return []
	return [raw.kind, raw.name, raw.position, float(radius)]


## A match is usable only after every entry has passed identity validation.
static func _unique_hazard_index(hazards: Variant, identity: Array) -> int:
	if not hazards is Array:
		return -1
	var found: int = -1
	for index: int in range(hazards.size()):
		var candidate: Array = _hazard_identity(hazards[index])
		if candidate.is_empty():
			return -1
		if candidate == identity:
			if found != -1:
				return -1
			found = index
	return found


## Detached projection: a probe reuses every selector rejection rule.
## Hazard handles contain scalar identity copies, never remembered array slots.
static func choices(value: Dictionary) -> Array[Dictionary]:
	var rows: Array[Dictionary] = []
	if not disclosure_valid(value):
		return rows
	var ids: Array[String] = ["harbor", "cargo" if value.get("scanned", false) else "beacon"]
	var hazards: Variant = value.get("hazards")
	if hazards is Array:
		for index: int in range(hazards.size()):
			ids.append("hazard:%d" % index)
	var probe: RefCounted = load("res://src/radar_contact_readout.gd").new()
	for id: String in ids:
		var result: Dictionary = probe.select(value, id)
		if result.status != "valid":
			continue
		var handle: Dictionary = {"id": id}
		var label: String = result.name
		if id.begins_with("hazard:"):
			var index: int = id.trim_prefix("hazard:").to_int()
			handle = {"id": "hazard", "identity": _hazard_identity(hazards[index])}
			label = "%d · %s" % [index + 1, result.name]
		rows.append({"label": label, "handle": handle})
	return rows


## Resolve against NOW, including the selector's whole-list malformed policy.
static func resolve_handle(value: Dictionary, handle: Dictionary) -> String:
	if not disclosure_valid(value) or not handle.get("id") is String:
		return ""
	var id: String = handle.id
	if id == "hazard":
		var tuple: Variant = handle.get("identity")
		if not tuple is Array or tuple.size() != 4:
			return ""
		var identity: Array = _hazard_identity({"kind": tuple[0], "name": tuple[1], "position": tuple[2], "radius": tuple[3]})
		if identity.is_empty():
			return ""
		var found: int = _unique_hazard_index(value.get("hazards"), identity)
		if found == -1:
			return ""
		id = "hazard:%d" % found
	elif id not in ["harbor", "beacon", "cargo"]:
		return ""
	var probe: RefCounted = load("res://src/radar_contact_readout.gd").new()
	return id if probe.select(value, id).status == "valid" else ""
