extends SceneTree
## Independent public-API matrix; no inherited checks or production rule constants.
const Review = preload("res://src/voyage_review.gd")
const KIND_ORDER := ["scan_locked", "tow_attached", "tug_collision", "cargo_collision", "overload", "rated", "risk_clear", "docked", "failed"]
const EVIDENCE := {"scan_locked": "scanned", "tow_attached": "tow_attached",
	"tug_collision": "event_id", "cargo_collision": "event_id", "overload": "tension",
	"rated": "tension", "risk_clear": "overload", "docked": "phase", "failed": "phase"}
const PAYLOAD_EMPTY: String = '{"schema":"stormline-voyage-events/1","events":[]}'
const PAYLOAD_SINGLE: String = '{"schema":"stormline-voyage-events/1","events":[{"kind":"scan_locked","time":["i64","1"],"label":"规则节点","evidence":"scanned","event_id":null}]}'
const PAYLOAD_NEIGHBOR: String = '{"schema":"stormline-voyage-events/1","events":[{"kind":"tow_attached","time":["i64","1"],"label":"规则节点","evidence":"tow_attached","event_id":["i64","7"]},{"kind":"tug_collision","time":["i64","1"],"label":"规则节点","evidence":"event_id","event_id":["i64","7"]}]}'
const PAYLOAD_LATER: String = '{"schema":"stormline-voyage-events/1","events":[{"kind":"tug_collision","time":["i64","1"],"label":"规则节点","evidence":"event_id","event_id":["i64","7"]},{"kind":"cargo_collision","time":["i64","2"],"label":"规则节点","evidence":"event_id","event_id":["f64le","0000000000001c40"]},{"kind":"failed","time":["i64","3"],"label":"规则节点","evidence":"phase","event_id":null}]}'
var _checks: int = 0
var _failures: int = 0


func _init() -> void:
	_equal_time_matrix()
	_chronology_and_identity()
	_validation_precedence()
	_canonical_fixtures()
	_stability_and_copies()
	print("Stormline Stage64 voyage review replay rules: %d checks, %d failures; standalone public API, 81 ordered pairs in three representations." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _event(kind: String = "scan_locked", time: Variant = 1, id: Variant = 7) -> Dictionary:
	return {"kind": kind, "time": time, "label": "规则节点", "evidence": EVIDENCE[kind], "event_id": id}


func _tag(value: Variant) -> Variant:
	if value is int:
		return ["i64", str(value)]
	if value is float:
		var bytes: PackedByteArray = PackedByteArray()
		bytes.resize(8)
		bytes.encode_double(0, value)
		return ["f64le", bytes.hex_encode()]
	return value


func _wire(events: Array) -> Dictionary:
	var encoded: Array = events.duplicate(true)
	for entry: Variant in encoded:
		if entry is Dictionary:
			for key: String in ["time", "event_id"]:
				if entry.has(key):
					entry[key] = _tag(entry[key])
	return {"schema": "stormline-voyage-events/1", "events": encoded}


func _invalid(reason: String) -> Dictionary:
	return {"status": "invalid", "reason": reason, "events": [], "payload": "", "fingerprint": "",
		"text": "公开事件无法校验；原复盘保留。"}


func _representations(events: Array, reason: String, message: String,
		payload: String = "", fingerprint: String = "") -> void:
	var wire: Dictionary = _wire(events)
	var inputs: Array = [events, wire, JSON.stringify(wire)]
	var before: PackedByteArray = var_to_bytes(inputs)
	var expected: Array = events.duplicate(true)
	if reason.is_empty():
		# These accepted fixtures use small integral timestamps; their public
		# event values must normalize to int even when the caller supplied float.
		for entry: Dictionary in expected:
			if entry.time is float:
				entry.time = int(entry.time)
	var results: Array[Dictionary] = []
	for index in range(inputs.size()):
		var result: Dictionary = Review.replay(inputs[index])
		results.append(result)
		if reason.is_empty():
			_check(result.status == ("empty" if events.is_empty() else "verified")
				and result.reason == "" and result.events == expected,
				message + " accepted events, representation " + str(index))
		else:
			_check(result == _invalid(reason), message + " complete atomic rejection, representation " + str(index))
		if not payload.is_empty():
			_check(result.payload == payload and result.fingerprint == fingerprint,
				message + " literal canonical bytes and SHA-256, representation " + str(index))
	_check(var_to_bytes(inputs) == before, message + " all inputs remain byte-identical")
	_check(results[0] == results[1] and results[1] == results[2], message + " full results agree across representations")


func _equal_time_matrix() -> void:
	for first_index in range(KIND_ORDER.size()):
		for second_index in range(KIND_ORDER.size()):
			var first: String = KIND_ORDER[first_index]
			var second: String = KIND_ORDER[second_index]
			var reason: String = ""
			# Expectations use only this suite's literal names and presentation order.
			if first in ["docked", "failed"]:
				reason = "chronology"
			elif second_index <= first_index or [first, second] in [
					["tug_collision", "cargo_collision"], ["overload", "rated"]]:
				reason = "same_tick"
			_representations([_event(first), _event(second)], reason, first + " -> " + second)


func _chronology_and_identity() -> void:
	_representations([_event("scan_locked", 2), _event("tow_attached", 1)], "chronology", "decreasing time before same-tick order")
	_representations([_event("rated", 2), _event("overload", 1)], "chronology", "decreasing time before reverse presentation order")
	_representations([_event("scan_locked", 1), _event("scan_locked", 2)], "", "same kind on later tick")
	_representations([_event("rated", 1), _event("overload", 2)], "", "later tick resets presentation order")
	_representations([_event("tug_collision", 1), _event("cargo_collision", 2)], "", "collision exclusion is local to equal time")
	_representations([_event("overload", 1), _event("rated", 2)], "", "tension exclusion is local to equal time")
	_representations([_event("tug_collision", 1), _event("scan_locked", 2), _event("cargo_collision", 2)],
		"", "collision kinds elsewhere in the ledger do not exclude each other")
	_representations([_event("overload", 1), _event("tow_attached", 2), _event("rated", 2)],
		"", "tension kinds elsewhere in the ledger do not exclude each other")
	_representations([_event("scan_locked", 1), _event("tow_attached", 1.0)], "", "integral time representations normalize")
	_representations([_event("scan_locked", 1.0), _event("tow_attached", 1)], "", "previous time also normalizes")
	_representations([_event("scan_locked", 1, 7), _event("tow_attached", 1, 7.0)], "same_tick", "int then float ID identity")
	_representations([_event("scan_locked", 1, 7.0), _event("tow_attached", 1, 7)], "same_tick", "float then int ID identity")
	_representations([_event("scan_locked", 1, 7.0), _event("tow_attached", 1, 7.0)], "", "matching float ID representations")
	_representations([_event("scan_locked", 1, 7), _event("tow_attached", 1, 8)], "", "newer distinct ID starts another same-time observation")
	_representations([_event("scan_locked", 1, null), _event("tow_attached", 1, 7)], "same_tick", "null and numeric IDs differ")
	_representations([_event("scan_locked", 1, null), _event("tow_attached", 1, null)], "", "matching optional null IDs")
	_representations([_event("scan_locked", 1, 7), _event("tow_attached", 2, 7.0)], "", "ID representation may change on later tick")
	for terminal: String in ["docked", "failed"]:
		for time: int in [0, 1, 2]:
			_representations([_event(terminal, 1), _event("scan_locked", time)], "chronology", terminal + " followed at " + str(time))
		_representations([_event(terminal, 1), _event("failed", 2)], "chronology", terminal + " followed by later terminal")


func _validation_precedence() -> void:
	# Malformed trailing entries follow both a terminal/earlier-time prefix and a
	# same-tick reversed-order prefix: entry validation must win in both cases.
	for prefix: Dictionary in [_event("docked", 2), _event("rated", 1)]:
		var cases: Array = []
		var bad: Dictionary = _event("overload")
		bad.extra = true
		bad.kind = false
		cases.append([bad, "fields"])
		bad = _event("overload")
		bad.erase("label")
		cases.append([bad, "fields"])
		for field: String in ["kind", "label", "evidence"]:
			bad = _event("overload")
			bad[field] = false
			cases.append([bad, "scalar_type"])
		bad = _event("overload")
		bad.kind = "unknown"
		bad.label = ""
		cases.append([bad, "kind_evidence"])
		bad = _event("overload")
		bad.evidence = "phase"
		cases.append([bad, "kind_evidence"])
		for label: String in ["", "x".repeat(121)]:
			bad = _event("overload", -1, -1)
			bad.label = label
			cases.append([bad, "label_limit"])
		cases.append([_event("overload", -1, -1), "time"])
		cases.append([_event("overload", 9007199254740992), "time"])
		cases.append([_event("overload", 1, -1), "event_id"])
		cases.append([_event("tug_collision", 1, null), "event_id"])
		cases.append([123, "event_type"])
		for index in range(cases.size()):
			var row: Array = cases[index]
			_representations([prefix, row[0]], row[1], "trailing validation " + str(index) + " after " + String(prefix.kind))
		for field: String in ["time", "event_id"]:
			var wire: Dictionary = _wire([prefix, _event("overload")])
			wire.events[1][field] = ["i64", "01"]
			_invalid_inputs([wire, JSON.stringify(wire)], "scalar_tag", "malformed trailing " + field + " tag")


func _invalid_inputs(inputs: Array, reason: String, message: String) -> void:
	var before: PackedByteArray = var_to_bytes(inputs)
	for input: Variant in inputs:
		_check(Review.replay(input) == _invalid(reason), message + " complete atomic invalid result")
	_check(var_to_bytes(inputs) == before, message + " invalid input immutability")


func _canonical_fixtures() -> void:
	# Literal bytes and hashes verified on the pre-refactor implementation.
	_representations([], "", "canonical empty", PAYLOAD_EMPTY, "")
	_representations([_event("scan_locked", 1, null)], "", "canonical singleton", PAYLOAD_SINGLE, "a0b9e426f956502def1192ebf0358a6bc84c483d15b7714678929a43fc6d2f95")
	_representations([_event("tow_attached"), _event("tug_collision")], "", "canonical neighboring pair", PAYLOAD_NEIGHBOR, "685f68c317b66be90e060a5a5cde42145975f92e14614d8b45a84501cca7813f")
	_representations([_event("tug_collision", 1, 7), _event("cargo_collision", 2, 7.0), _event("failed", 3, null)],
		"", "canonical later collision and terminal", PAYLOAD_LATER, "0f81991d2983fc566139a94099f4021700f805d5d3bc1fd9a6bce0bee0aaf5e9")


func _stability_and_copies() -> void:
	var success: Array = [_event("scan_locked"), _event("tow_attached")]
	var failure: Array = [_event("docked"), _event("failed")]
	for events: Array in [success, failure]:
		var wire: Dictionary = _wire(events)
		for input: Variant in [events, wire, JSON.stringify(wire)]:
			var before: PackedByteArray = var_to_bytes(input)
			var first: Dictionary = Review.replay(input)
			var between: Dictionary = Review.replay([_event("risk_clear", 5, null)])
			_check(between.status == "verified" and Review.replay(input) == first,
				"interleaved public calls preserve repeated-call results")
			if first.status == "verified":
				first.events[0].label = "caller mutated result"
				var next: Dictionary = Review.replay(input)
				_check(next.events[0].label == "规则节点", "returned events never alias input or future results")
			else:
				first.events.append({"kind": "forged"})
				_check(Review.replay(input) == _invalid("chronology"), "invalid event arrays are fresh on repeated calls")
			_check(var_to_bytes(input) == before, "result mutation and repeat calls preserve input bytes")


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		push_error("FAIL: " + message)
