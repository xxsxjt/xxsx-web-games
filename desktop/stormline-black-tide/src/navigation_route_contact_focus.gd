extends RefCounted
## Private selection over validated Stage84 layers. No geometry, snapshots or disk.
var _binding: Dictionary = {}
var _identity: Dictionary = {}


func bind(world: Dictionary, id: String, source: Dictionary) -> void:
	var next: Dictionary = {"route_id": id, "world": world, "source": source}
	if next != _binding:
		_identity.clear()
	_binding = next.duplicate(true)


func clear() -> void:
	_identity.clear()
	_binding.clear()


func state() -> Dictionary:
	return {"binding": _binding.duplicate(true), "identity": _identity.duplicate(true)}


func restore(saved: Variant, contacts: Dictionary) -> bool:
	if not saved is Dictionary or saved.get("binding") != _binding:
		_identity.clear()
		return false
	# Stage84 reports projection only after validating the entire original source.
	# During a zero-size layout rebuild restore identity against those validated
	# records, never old pixels; all buttons remain disabled until projection fits.
	if contacts.get("reason") == "projection":
		for row: Dictionary in _binding.source.get("rows", []):
			if row.route_id == _binding.route_id and row.available:
				return select(saved.get("identity"), {"available": true, "contacts": row.contacts})
	return select(saved.get("identity"), contacts)


func _index(value: Variant, contacts: Dictionary) -> int:
	if not value is Dictionary or value.size() != 3 or not value.get("route_id") is String \
		or not value.get("number") is int or not value.get("hazard_index") is int \
		or value.route_id != _binding.get("route_id") or not bool(contacts.get("available", false)):
		return -1
	var records: Array = contacts.get("contacts", [])
	for i: int in range(records.size()):
		var record: Dictionary = records[i]
		if value == identity_of(record):
			return i
	return -1


static func identity_of(record: Dictionary) -> Dictionary:
	return {"route_id": record.route_id, "number": record.number, "hazard_index": record.hazard_index}


func select(value: Variant, contacts: Dictionary) -> bool:
	_identity.clear()
	if value is Dictionary and value.is_empty():
		return true
	if _index(value, contacts) < 0:
		return false
	_identity = value.duplicate(true)
	return true


func move(direction: int, contacts: Dictionary) -> void:
	if direction not in [-1, 1] or not bool(contacts.get("available", false)) or _binding.is_empty():
		return
	var records: Array = contacts.get("contacts", [])
	if records.is_empty():
		return
	var index: int = _index(_identity, contacts)
	if index < 0:
		index = 0 if direction == 1 else records.size() - 1
	else:
		index = clampi(index + direction, 0, records.size() - 1)
	_identity = identity_of(records[index])


func project(contacts: Dictionary, chart: Dictionary) -> Dictionary:
	var result: Dictionary = {"available": false, "identity": {}, "index": -1, "total": 0,
		"previous_enabled": false, "next_enabled": false, "clear_enabled": false,
		"text": "接触定位 · 不可用", "marker": {}}
	if _binding.is_empty() or not bool(contacts.get("available", false)) or not bool(chart.get("available", false)) \
		or contacts.get("route_id") != _binding.get("route_id"):
		if contacts.get("reason") != "projection":
			clear()
		if contacts.get("reason") == "empty":
			result.text = "接触定位 · 无公开候选"
		return result
	var records: Array = contacts.get("contacts", [])
	result.available = true
	result.total = records.size()
	if records.is_empty():
		_identity.clear()
		result.text = "接触定位 · 无公开礁圈" if contacts.get("state") == "no_reefs" else "接触定位 · 当前完整候选无接触；不代表安全"
		return result
	var index: int = _index(_identity, contacts)
	result.previous_enabled = index != 0
	result.next_enabled = index != records.size() - 1
	if index < 0:
		_identity.clear()
		result.text = "接触定位 · 未定位（共 %d 条）" % records.size()
		return result
	var record: Dictionary = records[index]
	var reef: Dictionary = {}
	for entry: Dictionary in chart.get("reefs", []):
		if entry.hazard_index == record.hazard_index:
			reef = entry.duplicate(true)
	if reef.is_empty():
		clear()
		result.available = false
		result.previous_enabled = false
		result.next_enabled = false
		return result
	result.identity = _identity.duplicate(true)
	result.index = index
	result.clear_enabled = true
	result.marker = {"contact": record.duplicate(true), "reef": reef}
	result.text = "接触定位 %d / %d · 步骤 %d / 礁 R%d\n%s · %s\n段内 [%s, %s] m；完整候选累计 [%s, %s] m\n原 span_m %s m；最小有符号净距 %s m\n起端圈内截取：%s；终端圈内截取：%s（截取非实际穿越边界）\n外侧角括号＝定位端点，礁圈外四向短线＝对应公开礁；原接触符号保留。" % [
		index + 1, records.size(), record.number, record.hazard_index, record.name,
		"穿入" if record.relation == "penetrating" else "相切", str(record.start_m), str(record.end_m),
		str(record.reference_start_m), str(record.reference_end_m), str(record.span_m), str(record.clearance_m),
		"是" if record.start_clipped else "否", "是" if record.end_clipped else "否"]
	return result.duplicate(true)
