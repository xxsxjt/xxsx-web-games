extends SceneTree
## Pure public-API fixtures; no scene, model, profile or private-helper calls.
const Readout = preload("res://src/radar_contact_readout.gd")
var checks: int = 0
var failures: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage92: " + note)


func _closed(result: Dictionary, note: String) -> void:
	_check(result == {"status": "unavailable", "text": "接触读数不可用"}, note + " exact closed payload")


static func _a() -> Dictionary:
	return {"kind": "reef", "name": "北岸礁・Δ🧭", "position": Vector2(0, -10), "radius": 3}


static func _b() -> Dictionary:
	return {"kind": "current", "name": "东流", "position": Vector2(20, 0), "radius": 6.0}


static func _c() -> Dictionary:
	return {"kind": "reef", "name": "北岸礁・Δ🧭", "position": Vector2(-40, 0), "radius": 8.0}


static func _fixture() -> Dictionary:
	return {"position": Vector2.ZERO, "scanned": false, "target_visible": true,
		"harbor": Vector2(0, 20), "beacon": Vector2(0, -30), "cargo_position": Vector2(30, 0),
		"hazards": [_a(), _b(), _c()]}


static func _a_result(id: String = "hazard:0") -> Dictionary:
	return {"status": "valid", "id": id, "kind": "reef", "name": "北岸礁・Δ🧭",
		"position": Vector2(0, -10), "radius": 3.0, "range_m": 10.0, "bearing_degrees": 0.0,
		"text": "北岸礁・Δ🧭 · 船距10.0m · 北基准000°"}


static func _b_result() -> Dictionary:
	return {"status": "valid", "id": "hazard:1", "kind": "current", "name": "东流",
		"position": Vector2(20, 0), "radius": 6.0, "range_m": 20.0, "bearing_degrees": 90.0,
		"text": "东流 · 船距20.0m · 北基准090°"}


static func _harbor() -> Dictionary:
	return {"status": "valid", "id": "harbor", "kind": "harbor", "name": "港口",
		"position": Vector2(0, 20), "radius": 0.0, "range_m": 20.0, "bearing_degrees": 180.0,
		"text": "港口 · 船距20.0m · 北基准180°"}


static func _beacon() -> Dictionary:
	return {"status": "valid", "id": "beacon", "kind": "beacon", "name": "信号区中心",
		"position": Vector2(0, -30), "radius": 0.0, "range_m": 30.0, "bearing_degrees": 0.0,
		"text": "信号区中心 · 船距30.0m · 北基准000°"}


static func _cargo(visible: bool = true) -> Dictionary:
	return {"status": "valid", "id": "cargo", "kind": "cargo", "name": "回收舱" if visible else "舱迹",
		"position": Vector2(30, 0), "radius": 0.0, "range_m": 30.0, "bearing_degrees": 90.0,
		"text": "回收舱 · 船距30.0m · 北基准090°" if visible else "舱迹 · 船距30.0m · 北基准090°"}


static func _handle() -> Dictionary:
	return {"id": "hazard", "identity": ["reef", "北岸礁・Δ🧭", Vector2(0, -10), 3.0]}


static func _base_choices() -> Array[Dictionary]:
	return [{"label": "港口", "handle": {"id": "harbor"}},
		{"label": "信号区中心", "handle": {"id": "beacon"}}]


static func _choices() -> Array[Dictionary]:
	return [{"label": "港口", "handle": {"id": "harbor"}},
		{"label": "信号区中心", "handle": {"id": "beacon"}},
		{"label": "1 · 北岸礁・Δ🧭", "handle": {"id": "hazard", "identity": ["reef", "北岸礁・Δ🧭", Vector2(0, -10), 3.0]}},
		{"label": "2 · 东流", "handle": {"id": "hazard", "identity": ["current", "东流", Vector2(20, 0), 6.0]}},
		{"label": "3 · 北岸礁・Δ🧭", "handle": {"id": "hazard", "identity": ["reef", "北岸礁・Δ🧭", Vector2(-40, 0), 8.0]}}]


func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless only")
	_indices()
	_identity_resolution()
	_whole_array_rejection()
	_disclosure_and_nonhazards()
	_ownership()
	print("PASS stage92_radar_selection_validation checks=%d failures=%d; pure public selector APIs" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _indices() -> void:
	var rule: RefCounted = Readout.new()
	var value: Dictionary = _fixture()
	_check(rule.select(value, "hazard:0") == _a_result(), "canonical zero and int radius")
	_check(rule.select(value, "hazard:1") == _b_result(), "canonical positive and float radius")
	_check(rule.select(value, "hazard:2") == {"status": "valid", "id": "hazard:2", "kind": "reef", "name": "北岸礁・Δ🧭",
		"position": Vector2(-40, 0), "radius": 8.0, "range_m": 40.0, "bearing_degrees": 270.0,
		"text": "北岸礁・Δ🧭 · 船距40.0m · 北基准270°"}, "canonical last index and west bearing")
	_check(Readout.choices(value) == _choices(), "literal ordering labels Unicode and normalized handles")
	var ten: Dictionary = _fixture()
	ten.hazards = [_b(), _b(), _b(), _b(), _b(), _b(), _b(), _b(), _b(), _b(), _a()]
	_check(rule.select(ten, "hazard:10") == _a_result("hazard:10"), "canonical multidigit; unrelated duplicates permitted")
	_check(Readout.resolve_handle(ten, _handle()) == "hazard:10", "multidigit handle resolution")
	var suffixes: Array[String] = ["", "+0", "-0", "+1", "-1", "00", "01", " 0", "0 ", "\t0", "0\n", "0\r",
		"０", "١", "१", "0١", "0.0", ".0", "0e0", "1E2", "0x0", "1_0", "0:0",
		"3", "9223372036854775806", "9223372036854775807", "9223372036854775808", "9223372036854775809",
		"9223372036854775810", "18446744073709551615", "10000000000000000000", "99999999999999999999",
		"９223372036854775807", "922337203685477580８", "9".repeat(4096), "0".repeat(4096), "0" + String.chr(0x200b)]
	for suffix: String in suffixes:
		var before: PackedByteArray = var_to_bytes(value)
		_check(rule.select(value, "hazard:0") == _a_result(), "seed before invalid suffix")
		_closed(rule.select(value, "hazard:" + suffix), "invalid or out-of-array index")
		_closed(rule.readout(value), "direct rejection clears selection")
		_check(Readout.resolve_handle(value, {"id": "hazard:" + suffix}) == "", "raw index handle never becomes selection authority")
		_check(rule.select(value, "hazard:1") == _b_result(), "explicit recovery after invalid suffix")
		_check(rule.readout(value) == _b_result(), "recovery remains selected")
		_check(var_to_bytes(value) == before, "index validation never mutates snapshot")
	for id: String in ["", "unknown", "Hazard:0", "hazard", "harbor:0"]:
		rule.select(value, "harbor")
		_closed(rule.select(value, id), "unknown direct id")
		_closed(rule.readout(value), "unknown id clears previous selection")


func _identity_resolution() -> void:
	var rule: RefCounted = Readout.new()
	var value: Dictionary = _fixture()
	var handle: Dictionary = _handle()
	_check(rule.select(value, "hazard:0") == _a_result(), "identity seed")
	value.hazards = [_c(), _b(), _a()]
	_check(rule.readout(value) == _a_result("hazard:2"), "reorder follows scalar tuple")
	_check(Readout.resolve_handle(value, handle) == "hazard:2", "handle reorders")
	value.hazards = [_b(), _a()]
	_check(rule.readout(value) == _a_result("hazard:1"), "shorter list retains identity")
	_check(Readout.resolve_handle(value, handle) == "hazard:1", "handle shortens")
	value.hazards = [_a()]
	value.hazards[0].radius = 3.0
	handle.identity[3] = 3
	var normalized: Dictionary = rule.readout(value)
	_check(normalized == _a_result() and normalized.radius is float, "int and float radii normalize to float")
	_check(Readout.resolve_handle(value, handle) == "hazard:0", "int handle matches float source")
	for key: String in ["kind", "name", "position", "radius"]:
		var changed: Dictionary = _a()
		var replacements: Dictionary = {"kind": "current", "name": "同槽新礁", "position": Vector2(0, -11), "radius": 4.0}
		changed[key] = replacements[key]
		rule.select(_fixture(), "hazard:0")
		value.hazards = [changed, _b()]
		_closed(rule.readout(value), "each tuple component participates in disappearance")
		_check(Readout.resolve_handle(value, _handle()) == "", "missing identity does not bind same slot")
		_closed(rule.readout(_fixture()), "reappearance never automatically rebinds")
		_check(rule.select(_fixture(), "hazard:0") == _a_result(), "explicit identity recovery")
	for bad_handle: Dictionary in [{}, {"id": 0}, {"id": "missing"}, {"id": "hazard:0"},
		{"id": "hazard"}, {"id": "hazard", "identity": {}}, {"id": "hazard", "identity": []},
		{"id": "hazard", "identity": ["reef", "北岸礁・Δ🧭", Vector2(0, -10)]},
		{"id": "hazard", "identity": ["reef", "北岸礁・Δ🧭", Vector2(0, -10), 3.0, 0]},
		{"id": "hazard", "identity": ["reef", "北岸礁・Δ🧭", Vector2(0, -10), true]}]:
		_check(Readout.resolve_handle(_fixture(), bad_handle) == "", "malformed handles rejected")
		_check(rule.readout(_fixture()) == _a_result(), "rejected handle cannot alter active selection")


static func _malformed_entries() -> Array:
	var result: Array = [null, {}, [], "reef", 1, true, Vector2.ZERO]
	var replacements: Dictionary = {"kind": [null, "", &"reef", 1], "name": [null, "", &"name", false],
		"position": [null, Vector3.ZERO, Vector2(INF, 0), Vector2(0, NAN)],
		"radius": [null, false, "3", -1, -0.01, INF, NAN]}
	for key: String in replacements:
		var missing: Dictionary = _a()
		missing.erase(key)
		result.append(missing)
		for raw: Variant in replacements[key]:
			var entry: Dictionary = _a()
			entry[key] = raw
			result.append(entry)
	return result


func _reject_list(value: Dictionary, id: String, note: String, remaining: Array[Dictionary] = []) -> void:
	var rule: RefCounted = Readout.new()
	var before: PackedByteArray = var_to_bytes(value)
	var expected: Array[Dictionary] = _base_choices()
	expected.append_array(remaining)
	_closed(rule.select(value, id), note + " direct")
	_check(Readout.resolve_handle(value, _handle()) == "", note + " handle")
	_check(Readout.choices(value) == expected, note + " exact remaining picker rows")
	rule.select(_fixture(), "hazard:0")
	_closed(rule.readout(value), note + " refresh")
	_closed(rule.readout(_fixture()), note + " stays cleared on restoration")
	_check(rule.select(_fixture(), "hazard:0") == _a_result(), note + " explicit recovery")
	_check(var_to_bytes(value) == before, note + " input unchanged")


func _whole_array_rejection() -> void:
	for raw: Variant in _malformed_entries():
		for after: bool in [false, true]:
			var value: Dictionary = _fixture()
			value.hazards = [_b(), _a(), raw] if after else [raw, _a(), _b()]
			_reject_list(value, "hazard:1", "malformed entry before/after candidate")
	for row: Dictionary in [{"entries": [_a(), _a(), _b()], "id": "hazard:1", "float_index": 0, "label": "3 · 东流"},
		{"entries": [_b(), _a(), _a()], "id": "hazard:1", "float_index": 2, "label": "1 · 东流"},
		{"entries": [_a(), _b(), _a()], "id": "hazard:0", "float_index": 2, "label": "2 · 东流"}]:
		var value: Dictionary = _fixture()
		value.hazards = row.entries
		# Normalize the duplicate differently to ensure equality is semantic.
		value.hazards[row.float_index].radius = 3.0
		_reject_list(value, row.id, "duplicate matching identities before/after candidate",
			[{"label": row.label, "handle": {"id": "hazard", "identity": ["current", "东流", Vector2(20, 0), 6.0]}}])
	for container: Variant in [null, {}, "hazards", false, 1, PackedVector2Array([Vector2.ZERO]), [], [_b()]]:
		var value: Dictionary = _fixture()
		value.hazards = container
		if container is Array and container.size() == 1:
			# A valid unrelated hazard remains a picker choice, but not the missing A.
			var rule: RefCounted = Readout.new()
			rule.select(_fixture(), "hazard:0")
			_closed(rule.readout(value), "identity absent in valid nonempty list")
			_check(Readout.resolve_handle(value, _handle()) == "", "handle absent in valid list")
		else:
			_reject_list(value, "hazard:0", "wrong or empty hazard container")
	var missing: Dictionary = _fixture()
	missing.erase("hazards")
	_reject_list(missing, "hazard:0", "missing hazards key")
	var unrelated: Dictionary = _fixture()
	unrelated.hazards = [_b(), _b(), _a()]
	var rule: RefCounted = Readout.new()
	_check(rule.select(unrelated, "hazard:2") == _a_result("hazard:2"), "only matching duplicates reject A")
	var expected: Array[Dictionary] = _base_choices()
	expected.append({"label": "3 · 北岸礁・Δ🧭", "handle": _handle()})
	_check(Readout.choices(unrelated) == expected, "ambiguous other identities omitted independently")


func _disclosure_and_nonhazards() -> void:
	var rule: RefCounted = Readout.new()
	for key: String in ["scanned", "target_visible"]:
		for raw: Variant in [null, 0, 1, 0.0, "false", &"true", {}, []]:
			var bad: Dictionary = _fixture()
			bad[key] = raw
			bad.hazards = "malformed unrelated hazards"
			bad.position = "not a vector"
			var before: PackedByteArray = var_to_bytes(bad)
			for id: String in ["harbor", "beacon", "cargo", "hazard:0", "hazard:9223372036854775808", "hazard:" + "9".repeat(4096), "unknown"]:
				rule.select(_fixture(), "hazard:0")
				_closed(rule.select(bad, id), "disclosure precedes dispatch and conversion")
				_closed(rule.readout(_fixture()), "bad disclosure clears direct selection")
			rule.select(_fixture(), "hazard:0")
			_closed(rule.readout(bad), "disclosure precedes refresh")
			_closed(rule.readout(_fixture()), "bad disclosure clears refresh")
			_check(Readout.choices(bad).is_empty(), "disclosure rejects all choices")
			_check(Readout.resolve_handle(bad, _handle()) == "", "disclosure rejects valid handle")
			_check(var_to_bytes(bad) == before, "disclosure rejection input unchanged")
	var defaults: Dictionary = _fixture()
	defaults.erase("scanned")
	defaults.erase("target_visible")
	_check(rule.select(defaults, "beacon") == _beacon(), "absent scanned defaults false")
	_closed(rule.select(defaults, "cargo"), "unscanned cargo stays closed")
	_check(Readout.choices(defaults) == _choices(), "absent flags preserve picker defaults")
	defaults.scanned = true
	_check(rule.select(defaults, "cargo") == _cargo(), "absent target_visible defaults true")
	_closed(rule.select(defaults, "beacon"), "scanned beacon stays closed")
	var containers: Array = [null, {}, "hazards", false, [], [null, _a()], [_a(), null], [_a(), _a()]]
	for hazards: Variant in containers:
		for scanned: bool in [false, true]:
			for visible: bool in [false, true]:
				var value: Dictionary = _fixture()
				value.hazards = hazards
				value.scanned = scanned
				value.target_visible = visible
				var before: PackedByteArray = var_to_bytes(value)
				_check(rule.select(value, "harbor") == _harbor(), "unrelated bad hazards never block harbor")
				_check(Readout.resolve_handle(value, {"id": "harbor"}) == "harbor", "harbor handle unaffected")
				var id: String = "cargo" if scanned else "beacon"
				var expected: Dictionary = _cargo(visible) if scanned else _beacon()
				_check(rule.select(value, id) == expected, "beacon/cargo uses strict valid flags")
				_check(rule.readout(value) == expected, "nonhazard refresh unaffected")
				_check(Readout.resolve_handle(value, {"id": id}) == id, "nonhazard handle unaffected")
				_check(Readout.choices(value) == [{"label": "港口", "handle": {"id": "harbor"}},
					{"label": expected.name, "handle": {"id": id}}], "nonhazard choice order and hidden-cargo label")
				_check(var_to_bytes(value) == before, "nonhazard input unchanged")
	var coincident: Dictionary = _fixture()
	coincident.position = Vector2(0, 20)
	_check(rule.select(coincident, "harbor") == {"status": "valid", "id": "harbor", "kind": "harbor", "name": "港口",
		"position": Vector2(0, 20), "radius": 0.0, "range_m": 0.0, "bearing_degrees": null,
		"text": "港口 · 船距0.0m · 同位"}, "literal coincident arithmetic and text preserved")


func _ownership() -> void:
	var rule: RefCounted = Readout.new()
	var source: Dictionary = _fixture()
	var before: PackedByteArray = var_to_bytes(source)
	var result: Dictionary = rule.select(source, "hazard:0")
	var rows: Array[Dictionary] = Readout.choices(source)
	var handle: Dictionary = rows[2].handle
	var handle_before: PackedByteArray = var_to_bytes(handle)
	_check(Readout.resolve_handle(source, handle) == "hazard:0", "owned handle resolves")
	_check(var_to_bytes(source) == before and var_to_bytes(handle) == handle_before, "all public reads preserve inputs")
	result.name = "caller result mutation"
	result.position = Vector2(999, 999)
	result.radius = -1
	result.clear()
	_check(rule.readout(source) == _a_result(), "result container never owns selector state")
	handle.identity[1] = "caller row mutation"
	rows[0].handle.id = "cargo"
	rows[1].label = "caller label mutation"
	rows.clear()
	_check(Readout.choices(source) == _choices(), "choice handles and labels are detached")
	_check(rule.readout(source) == _a_result(), "enumeration and mutated handles never select")
	_check(var_to_bytes(source) == before, "returned mutation cannot reach snapshot")
	source.hazards[0].name = "caller source mutation"
	source.hazards.clear()
	source.position = Vector2(999, 999)
	source.clear()
	_check(rule.readout(_fixture()) == _a_result(), "scalar identity survives original snapshot destruction")
	var fresh_handle: Dictionary = _handle()
	var now: Dictionary = _fixture()
	now.hazards = [_b(), _a()]
	_check(Readout.resolve_handle(now, fresh_handle) == "hazard:1", "handles remember no original snapshot or slot")
	_check(fresh_handle == _handle(), "resolution never rewrites handle")
	_check(rule.readout(now) == _a_result("hazard:1"), "readout remembers no original array binding")
	var closed: Dictionary = rule.select(now, "hazard:9223372036854775808")
	closed.status = "valid"
	closed.id = "harbor"
	_closed(rule.readout(_fixture()), "closed result mutation cannot restore selection")
