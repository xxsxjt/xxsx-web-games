extends SceneTree
## Pure presentation fixtures; no scene/model writes or rendered interaction.
const Readout = preload("res://src/radar_contact_readout.gd")
const Radar = preload("res://src/radar.gd")
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage90: " + note)

func _closed(result: Dictionary, note: String) -> void:
	_check(result == {"status": "unavailable", "text": "接触读数不可用"}, note)

static func fixture() -> Dictionary:
	return {"position": Vector2.ZERO, "scanned": false, "target_visible": true,
		"harbor": Vector2(0, 20), "beacon": Vector2(0, -30), "cargo_position": Vector2(30, 0),
		"hazards": [{"kind": "reef", "name": "同名礁", "position": Vector2(0, -10), "radius": 3},
			{"kind": "reef", "name": "同名礁", "position": Vector2(20, 0), "radius": 3.0},
			{"kind": "current", "name": "潮流", "position": Vector2(-40, 0), "radius": 8.0}],
		"navigation": {"active": true, "point": Vector2.ONE},
		"tide_survey": {"stations": [Vector2.ONE]}, "storm_markers": [{"position": Vector2.ONE}]}

static func labels(rows: Array[Dictionary]) -> Array[String]:
	var result: Array[String] = []
	for row: Dictionary in rows:
		result.append(row.label)
	return result

static func malformed() -> Array:
	return [null, 0, 1, 0.0, 1.0, "false", "true", [], {}, Vector2.ZERO, &"true"]

func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless only")
	_disclosure()
	_handles()
	_ownership()
	print("PASS stage90_radar_contact_picker checks=%d failures=%d; pure synthetic presentation fixtures" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _disclosure() -> void:
	var value: Dictionary = fixture()
	_check(labels(Readout.choices(value)) == ["港口", "信号区中心", "1 · 同名礁", "2 · 同名礁", "3 · 潮流"], "literal order; excludes nav/survey/storm/unknown cargo")
	value.scanned = true
	_check(labels(Readout.choices(value)) == ["港口", "回收舱", "1 · 同名礁", "2 · 同名礁", "3 · 潮流"], "post-scan replaces beacon")
	value.target_visible = false
	_check(labels(Readout.choices(value))[1] == "舱迹", "sonar trace name preserved")
	value.erase("scanned")
	value.erase("target_visible")
	_check(labels(Readout.choices(value)) == ["港口", "信号区中心", "1 · 同名礁", "2 · 同名礁", "3 · 潮流"], "absent flags false/true")
	for key: String in ["scanned", "target_visible"]:
		for raw: Variant in malformed():
			value = fixture()
			value[key] = raw
			var before: PackedByteArray = var_to_bytes(value)
			_check(Readout.choices(value).is_empty(), "each bad flag hides even harbor " + key)
			_check(Readout.resolve_handle(value, {"id": "harbor"}) == "", "bad flag revalidated for harbor")
			_check(var_to_bytes(value) == before, "fault input untouched")
	for scanned: Variant in malformed():
		for visible: Variant in malformed():
			value = fixture()
			value.scanned = scanned
			value.target_visible = visible
			_check(Readout.choices(value).is_empty(), "both bad flags fail closed")
	value = fixture()
	value.hazards.append({"name": "broken"})
	_check(labels(Readout.choices(value)) == ["港口", "信号区中心"], "one malformed hazard suppresses all hazards per existing policy")
	for invalid: Variant in [null, {}, "bad"]:
		value.hazards = invalid
		_check(labels(Readout.choices(value)) == ["港口", "信号区中心"], "non-array hazard policy")
	value = fixture()
	value.hazards.append(value.hazards[0].duplicate(true))
	_check(labels(Readout.choices(value)) == ["港口", "信号区中心", "2 · 同名礁", "3 · 潮流"], "only duplicate tuples ambiguous; other valid identities retained")
	value = fixture()
	for index: int in range(value.hazards.size()):
		value.hazards[index].position = value.harbor
	value.hazards[1].radius = 4.0
	value.beacon = value.harbor
	value.cargo_position = value.harbor
	_check(Readout.choices(value).size() == 5, "overlap does not deduplicate contacts with distinct tuples")
	for row: Dictionary in Readout.choices(value):
		_check(Readout.resolve_handle(value, row.handle) != "", "every offered overlapping contact accepted by selector")

func _handles() -> void:
	var radar := Radar.new()
	var value: Dictionary = fixture()
	radar.set_snapshot(value)
	var handle: Dictionary = radar.contact_choices()[2].handle
	_check(handle.id == "hazard" and handle.identity == ["reef", "同名礁", Vector2(0, -10), 3.0], "semantic scalar tuple; no slot")
	var a: Dictionary = value.hazards[0].duplicate(true)
	var b: Dictionary = value.hazards[1].duplicate(true)
	var c: Dictionary = value.hazards[2].duplicate(true)
	value.hazards = [b, c, a]
	radar.set_snapshot(value)
	var selected: Dictionary = radar.select_contact_handle(handle)
	_check(selected.status == "valid" and selected.id == "hazard:2" and selected.position == Vector2(0, -10), "handle resolves current reordered snapshot")
	value.hazards = [c, a]
	radar.set_snapshot(value)
	_check(radar.select_contact_handle(handle).id == "hazard:1", "shortened retained identity")
	value.hazards = [b]
	radar.set_snapshot(value)
	_closed(radar.select_contact_handle(handle), "replacement never new occupant")
	for hazards: Array in [[], [b, c], [a, a], [a, null]]:
		value.hazards = hazards
		radar.set_snapshot(value)
		_closed(radar.select_contact_handle(handle), "removed/ambiguous/malformed stale handle")
	for key: String in ["kind", "name", "position", "radius"]:
		value = fixture()
		value.hazards[0][key] = {"kind": "current", "name": "changed", "position": Vector2.ONE, "radius": 4.0}[key]
		radar.set_snapshot(value)
		_closed(radar.select_contact_handle(handle), "changed tuple field " + key)
	for raw: Variant in [null, [], ["reef"], ["reef", "同名礁", Vector2(0, -10), -1], ["reef", "同名礁", Vector2.INF, 3]]:
		var corrupt: Dictionary = handle.duplicate(true)
		corrupt.identity = raw
		radar.set_snapshot(fixture())
		_closed(radar.select_contact_handle(corrupt), "malformed handle identity")
	radar.reset_contact_context()
	radar.set_snapshot(fixture())
	var current: Dictionary = radar.select_contact("harbor")
	_closed(radar.select_contact_handle(handle), "earlier context callback rejected")
	_check(radar.contact_readout() == current, "earlier context cannot replace current valid selection")
	_closed(radar.select_contact(""), "clear exact empty behavior")
	_check(not radar.selection_outline().visible and radar.tooltip_text == "接触读数不可用", "clear outline and tooltip")
	radar.free()

func _ownership() -> void:
	var radar := Radar.new()
	var source: Dictionary = fixture()
	var before: PackedByteArray = var_to_bytes(source)
	radar.set_snapshot(source)
	var selected: Dictionary = radar.select_contact("hazard:1")
	var tooltip: String = radar.tooltip_text
	var rows: Array[Dictionary] = radar.contact_choices()
	_check(radar.contact_readout() == selected and radar.tooltip_text == tooltip, "enumeration cannot change active selector")
	_check(var_to_bytes(source) == before, "projection input ownership")
	rows[2].label = "caller label"
	rows[2].handle.identity[1] = "caller name"
	rows[2].handle.context = -100
	_check(labels(radar.contact_choices()) == ["港口", "信号区中心", "1 · 同名礁", "2 · 同名礁", "3 · 潮流"], "returned nested handles detached")
	source.hazards[1].position = Vector2.ONE
	source.hazards.clear()
	_check(radar.contact_readout() == selected and radar.contact_choices().size() == 5, "radar owns deep snapshot")
	selected.position = Vector2.INF
	_check(radar.contact_readout().position == Vector2(20, 0), "readout result ownership")
	radar.set_snapshot({})
	_check(radar.contact_choices().is_empty() and radar.tooltip_text == "", "empty snapshot resets context and disclosure")
	radar.free()
