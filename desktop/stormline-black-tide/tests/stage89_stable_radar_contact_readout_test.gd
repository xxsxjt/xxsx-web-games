extends SceneTree
const Readout = preload("res://src/radar_contact_readout.gd")
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage89: " + note)

func _closed(result: Dictionary, note: String) -> void:
	_check(result == {"status": "unavailable", "text": "接触读数不可用"}, note + " exact closed schema, no contact fields")

static func fixture() -> Dictionary:
	return {"position": Vector2.ZERO, "scanned": true, "target_visible": true,
		"harbor": Vector2(0, 20), "beacon": Vector2(0, -30), "cargo_position": Vector2(30, 0),
		"hazards": [{"kind": "reef", "name": "A礁", "position": Vector2(0, -10), "radius": 3.0},
			{"kind": "current", "name": "B流", "position": Vector2(20, 0), "radius": 6.0},
			{"kind": "reef", "name": "C礁", "position": Vector2(-40, 0), "radius": 8.0}]}

static func malformed() -> Array:
	return [{}, {"private": "secret"}, [], [true], null, 0, 1, 0.0, 1.0, "false", "true", Vector2.ZERO, &"true"]

func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless only")
	_flags()
	_identity()
	_compatibility()
	print("PASS stage89_stable_radar_contact_readout checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _flags() -> void:
	var rule = Readout.new()
	for key: String in ["scanned", "target_visible"]:
		for raw: Variant in malformed():
			for id: String in ["harbor", "beacon", "cargo", "hazard:0", "hazard:99", "missing", ""]:
				var value: Dictionary = fixture()
				value[key] = raw
				var before: PackedByteArray = var_to_bytes(value)
				_check(not Readout.disclosure_valid(value), "non-bool rejected before dispatch " + key)
				_closed(rule.select(value, id), "malformed " + key + " selection " + id)
				rule.select(fixture(), "hazard:0")
				_closed(rule.readout(value), "malformed refresh " + key)
				_closed(rule.readout(fixture()), "rejection clears selection")
				_check(var_to_bytes(value) == before, "malformed input untouched")
	for scanned: Variant in malformed():
		for visible: Variant in malformed():
			for id: String in ["harbor", "hazard:0", "missing"]:
				var value: Dictionary = fixture()
				value.scanned = scanned
				value.target_visible = visible
				_closed(rule.select(value, id), "both malformed unrelated/missing selection " + id)
	for key: String in ["scanned", "target_visible"]:
		var value: Dictionary = fixture()
		value[key] = {}
		value.hazards = "not a list"
		value.erase("position")
		_closed(rule.select(value, "hazard:0"), "flag failure precedes malformed contact data")

func _identity() -> void:
	var rule = Readout.new()
	var source: Dictionary = fixture()
	var a: Dictionary = source.hazards[0].duplicate(true)
	var b: Dictionary = source.hazards[1].duplicate(true)
	var c: Dictionary = source.hazards[2].duplicate(true)
	_check(rule.select(source, "hazard:0").name == "A礁", "index interface selects A")
	source.hazards = [b, c, a]
	var result: Dictionary = rule.readout(source)
	_check(result.status == "valid" and result.name == "A礁" and result.id == "hazard:2", "reorder follows same identity at another slot")
	source.hazards = [c, a]
	_check(rule.readout(source).id == "hazard:1", "shortened list retains selected identity")
	source.hazards = [a]
	_check(rule.readout(source).name == "A礁", "same identity at sole remaining slot")
	source.hazards = [b]
	_closed(rule.readout(source), "old slot replacement cannot masquerade as A")
	source.hazards = [a]
	_closed(rule.readout(source), "reappearance requires explicit reselection")
	for replacement: Array in [[], [b, c], [a, a], [a, null]]:
		rule.select(fixture(), "hazard:0")
		source.hazards = replacement
		_closed(rule.readout(source), "removal/duplicate/malformed list invalidates refresh")
		_closed(rule.readout(fixture()), "invalidated selection stays cleared")
	for raw: Variant in [null, {}, "hazards"]:
		rule.select(fixture(), "hazard:0")
		source.hazards = raw
		_closed(rule.readout(source), "replaced non-array list")
	source = fixture()
	source.hazards = [a, a.duplicate(true)]
	_closed(rule.select(source, "hazard:0"), "duplicate semantic identity ambiguous at selection")
	source.hazards[1].position = Vector2(1, -10)
	_check(rule.select(source, "hazard:0").name == "A礁", "same name at distinct geometry is distinct identity")
	for key: String in ["kind", "name", "position", "radius"]:
		source = fixture()
		rule.select(source, "hazard:0")
		source.hazards[0][key] = {"kind": "current", "name": "different", "position": Vector2.ONE, "radius": 4.0}[key]
		_closed(rule.readout(source), "changed semantic field invalidates " + key)
	for id: String in ["hazard:-1", "hazard:01", "hazard:999", "hazard:x", "hazard:"]:
		_closed(rule.select(fixture(), id), "invalid index " + id)

func _compatibility() -> void:
	var rule = Readout.new()
	var source: Dictionary = fixture()
	var before: PackedByteArray = var_to_bytes(source)
	var expected: Dictionary = rule.select(source, "hazard:0")
	_check(expected.range_m == 10.0 and expected.bearing_degrees == 0.0 and expected.radius == 3.0 and expected.kind == "reef", "valid metric compatibility")
	_check(expected.text == "A礁 · 船距10.0m · 北基准000°", "deterministic text")
	for repeat: int in range(3):
		_check(rule.readout(source) == expected, "deterministic repeat")
	expected.position = Vector2.ONE
	expected.name = "changed"
	_check(rule.readout(source).position == Vector2(0, -10) and rule.readout(source).name == "A礁", "result ownership")
	_check(var_to_bytes(source) == before, "readout never writes caller snapshot")
	source.hazards[0].position = Vector2.ONE
	_closed(rule.readout(source), "caller mutation cannot mutate bound identity")
	for scanned: bool in [false, true]:
		for visible: bool in [false, true]:
			source = fixture()
			source.scanned = scanned
			source.target_visible = visible
			_check(Readout.disclosure_valid(source), "actual bool combinations accepted")
			_check(rule.select(source, "harbor").range_m == 20.0, "unrelated public harbor remains available")
			var cargo: Dictionary = rule.select(source, "cargo")
			if scanned:
				_check(cargo.range_m == 30.0 and cargo.name == ("回收舱" if visible else "舱迹"), "existing locked cargo/trace disclosure")
			else:
				_closed(cargo, "unscanned hidden cargo")
			var beacon: Dictionary = rule.select(source, "beacon")
			if scanned:
				_closed(beacon, "locked target replaces search region")
			else:
				_check(beacon.range_m == 30.0, "public search center")
	source = fixture()
	source.erase("scanned")
	source.erase("target_visible")
	_check(rule.select(source, "harbor").status == "valid", "existing absent-flag defaults")
	_closed(rule.select(source, "cargo"), "absent scan defaults to concealed")
	source.position = source.harbor
	_check(rule.select(source, "harbor").bearing_degrees == null, "coincident contact has no fabricated bearing")
	for raw: Variant in [null, {}, Vector2(INF, 0)]:
		source = fixture()
		source.position = raw
		_closed(rule.select(source, "hazard:0"), "invalid ship position")
