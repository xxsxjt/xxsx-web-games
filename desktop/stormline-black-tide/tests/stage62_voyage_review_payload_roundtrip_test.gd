extends SceneTree
## Standalone, memory-only public API checks. No inherited assertion counts.
const Review = preload("res://src/voyage_review.gd")
const SCHEMA: String = "stormline-voyage-events/1"
var _checks: int = 0
var _failures: int = 0


func _init() -> void:
	_canonical()
	_scalar_boundaries()
	_envelopes()
	_malformed_scalars()
	_validation()
	_limits_and_legacy()
	_view_integration()
	print("Stormline Stage62 voyage review payload roundtrip: %d checks, %d failures; standalone memory-only public API." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _event(time: Variant = 1, id: Variant = null, kind: String = "scan_locked") -> Dictionary:
	return {"kind": kind, "time": time, "label": "公开节点", "evidence": Review.REPLAY_EVIDENCE[Review.KINDS.find(kind)], "event_id": id}


func _bits(value: float) -> String:
	var bytes := PackedByteArray()
	bytes.resize(8)
	bytes.encode_double(0, value)
	return bytes.hex_encode()


func _double(hex: String) -> float:
	return hex.hex_decode().decode_double(0)


func _tag(value: Variant) -> Variant:
	if value is int:
		return ["i64", str(value)]
	if value is float:
		return ["f64le", _bits(value)]
	return value


func _wire(events: Array) -> Dictionary:
	# Independent transport fixture; production replay must still validate all fields.
	var encoded: Array = events.duplicate(true)
	for event: Dictionary in encoded:
		if event.has("time"):
			event.time = _tag(event.time)
		if event.has("event_id"):
			event.event_id = _tag(event.event_id)
	return {"schema": SCHEMA, "events": encoded}


func _roundtrip(events: Array, message: String) -> Dictionary:
	var before: Array = events.duplicate(true)
	var original: Dictionary = Review.replay(events)
	_check(original.status == ("empty" if events.is_empty() else "verified"), message + " raw status")
	if original.status == "invalid":
		return original
	var parsed: Dictionary = JSON.parse_string(original.payload)
	var parsed_before: Dictionary = parsed.duplicate(true)
	var from_string: Dictionary = Review.replay(original.payload)
	var from_dictionary: Dictionary = Review.replay(parsed)
	_check(from_string == original, message + " String agrees with original retained events")
	_check(from_dictionary == original, message + " Dictionary agrees with original retained events")
	_check(from_string.payload == original.payload and from_dictionary.payload == original.payload,
		message + " payload bytes survive both paths")
	_check(original.fingerprint == ("" if events.is_empty() else original.payload.sha256_text()), message + " SHA-256 contract")
	_check(from_string.fingerprint == original.fingerprint and from_dictionary.fingerprint == original.fingerprint,
		message + " fingerprints survive both paths")
	_check(Review.replay(from_string.payload) == original and Review.replay(from_dictionary.payload) == original,
		message + " successive re-encoding is deterministic")
	_check(parsed == parsed_before and events == before, message + " caller input remains unchanged")
	for index in range(original.events.size()):
		for field: String in ["time", "event_id"]:
			var expected: Variant = original.events[index][field]
			var actual: Variant = from_dictionary.events[index][field]
			_check(typeof(expected) == typeof(actual), message + " decoded scalar type " + field)
			if expected is float:
				_check(_bits(expected) == _bits(actual), message + " all IEEE-754 bits " + field)
	if not events.is_empty():
		from_dictionary.events[0].label = "returned mutation"
		_check(parsed == parsed_before and events == before and original.events[0].label == before[0].label,
			message + " returned event mutation cannot reach input or earlier result")
	return original


func _reject(data: Variant, reason: String, message: String) -> void:
	var result: Dictionary = Review.replay(data)
	_check(result == {"status": "invalid", "reason": reason, "events": [], "payload": "", "fingerprint": "",
		"text": "公开事件无法校验；原复盘保留。"}, message + " stable atomic invalid result")
	_check(Review.replay(data) == result, message + " repeat rejection is deterministic")


func _reject_wire(wire: Dictionary, reason: String, message: String) -> void:
	var before: Dictionary = wire.duplicate(true)
	_reject(wire, reason, message + " Dictionary")
	_reject(JSON.stringify(wire), reason, message + " String")
	_check(wire == before, message + " invalid envelope is never mutated")


func _canonical() -> void:
	_roundtrip([], "empty ledger")
	var singleton: Dictionary = _roundtrip([_event()], "singleton null ID")
	var expected: String = '{"schema":"stormline-voyage-events/1","events":[{"kind":"scan_locked","time":["i64","1"],"label":"公开节点","evidence":"scanned","event_id":null}]}'
	_check(singleton.payload == expected, "pre-existing canonical singleton bytes are unchanged")
	var events: Array = [_event(1, 3), _event(1, 3, "tow_attached"), _event(1, 3, "cargo_collision"),
		_event(1, 3, "overload"), _event(2, 3, "rated"), _event(2, 3, "risk_clear"), _event(3, 4, "docked")]
	_roundtrip(events, "same-tick multi-event ledger")
	events = [_event(1.0 / 60.0, null), _event(0.25, 1.25, "tow_attached"), _event(1.25, 2, "failed")]
	events[0].label = "引号\"、换行\n、反斜线\\、海🌊"
	_roundtrip(events, "fractional timestamps and escaped Unicode")
	var reordered: Dictionary = {"events": [{"event_id": null, "evidence": "scanned", "label": "公开节点",
		"time": ["i64", "1"], "kind": "scan_locked"}], "schema": SCHEMA}
	_check(Review.replay(reordered) == singleton, "parsed key insertion order cannot change canonical output")
	reordered.status = "invalid"
	reordered.fingerprint = "forged"
	reordered.replay = {"status": "verified", "events": [], "payload": "forged"}
	_check(Review.replay(reordered) == singleton, "versioned caller metadata is recomputed from events")
	_check(Review.replay(JSON.stringify(reordered, "\t")) == singleton, "valid formatted JSON and ignored metadata remain accepted")
	var numeric_metadata: Dictionary = {"schema": SCHEMA, "events": [], "ignored": [-1, 1.25, 1.0e20, true, false, null]}
	_check(Review.replay(JSON.stringify(numeric_metadata)) == Review.replay([]), "valid JSON numeric and literal metadata is ignored")


func _scalar_boundaries() -> void:
	for id: Variant in [null, 0, 1, 9223372036854775806, 9223372036854775807,
		_double("0000000000000000"), _double("0000000000000080"), 1.0, 1.25,
		_double("0100000000000000"), _double("ffffffffffffef7f"), _double("010000000000f03f")]:
		_roundtrip([_event(1.25, id)], "ID boundary " + str(id))
	for time: Variant in [0, 1.0, 1.0 / 60.0, _double("0100000000000000"),
		_double("ffffffffffffef3f"), 9007199254740990, 9007199254740991]:
		_roundtrip([_event(time)], "time boundary " + str(time))
	var positive: Dictionary = Review.replay(_wire([_event(1, _double("0000000000000000"))]))
	var negative: Dictionary = Review.replay(_wire([_event(1, _double("0000000000000080"))]))
	_check(positive.fingerprint != negative.fingerprint, "notification signed-zero bits remain distinct")
	_check(negative.payload.contains('["f64le","0000000000000080"]'), "negative-zero ID retains sign bit")
	_check(Review.replay(_wire([_event(_double("0000000000000080"))])) == Review.replay([_event(0)]),
		"timestamp signed zero retains legacy integral normalization")
	_check(Review.replay(_wire([_event(1, 1)])).fingerprint != Review.replay(_wire([_event(1, 1.0)])).fingerprint,
		"integer and float notification representations remain distinct")
	_check(Review.replay(_wire([_event(1, 9223372036854775806)])).fingerprint
		!= Review.replay(_wire([_event(1, 9223372036854775807)])).fingerprint, "adjacent int64 IDs never round through a double")
	var uppercase: Dictionary = _wire([_event(1, 1.25)])
	uppercase.events[0].event_id[1] = "000000000000F43F"
	_check(Review.replay(uppercase) == Review.replay([_event(1, 1.25)]), "sixteen hexadecimal digits also decode uppercase")
	for field: String in ["time", "event_id"]:
		for scalar: Array in [["i64", "-9223372036854775808"], ["i64", "-1"],
			["f64le", "000000000000f0bf"], ["f64le", "000000000000f07f"],
			["f64le", "000000000000f0ff"], ["f64le", "010000000000f87f"]]:
			var wire: Dictionary = _wire([_event()])
			wire.events[0][field] = scalar
			_reject_wire(wire, field, "decoded scalar still obeys domain " + field)
	for value: Variant in [9007199254740992, 9223372036854775807, _double("0000000000004043")]:
		_reject_wire(_wire([_event(value)]), "time", "decoded timestamp cannot exceed exact ceiling")


func _envelopes() -> void:
	for schema: Variant in ["", "stormline-voyage-events/0", "stormline-voyage-events/2", "stormline-voyage-events/1 ",
		"Stormline-voyage-events/1", null, 1, true, [], {}]:
		_reject_wire({"schema": schema, "events": null}, "schema", "schema rejected before malformed events")
	_reject({"schema": &"stormline-voyage-events/1", "events": []}, "schema", "StringName is not schema String")
	_reject_wire({"schema": SCHEMA}, "envelope", "versioned events field is required")
	for events: Variant in [null, false, 1, "[]", {}]:
		_reject_wire({"schema": SCHEMA, "events": events}, "ledger_type", "versioned events must be Array")
	for text: String in ["", "{", "not JSON", '{"schema":', '{"schema":"stormline-voyage-events/1","events":[',
		'{"schema":"stormline-voyage-events/1","events":[]']:
		_reject(text, "json", "malformed JSON is atomic")
	for text: String in ['{}', '{"events":[]}', '[]', 'null', '42', '"ledger"']:
		_reject(text, "schema", "JSON roots cannot silently become legacy wrappers")
	for text: String in ['{"schema":"stormline-voyage-events/1","events":[],}',
		'{"schema":"stormline-voyage-events/1","events":[null,]}',
		'{"schema":"stormline-voyage-events/1","events":[]} trailing',
		'{"schema":"stormline-voyage-events/1","events":[]} {}',
		'{"schema":"stormline-voyage-events/1","events":[],"ignored":01}',
		'{"schema":"stormline-voyage-events/1","events":[],"ignored":1.}',
		'{"schema":"stormline-voyage-events/1","events":[],"ignored":.1}',
		'{"schema":"stormline-voyage-events/1","events":[],"ignored":"raw\nnewline"}',
		'{"schema":"stormline-voyage-events/1","events":[],"ignored":"raw\ttab"}',
		'{"schema":"stormline-voyage-events/1","events":[],"ignored":"bad\\xescape"}',
		'{"schema":"stormline-voyage-events/1","events":[],"ignored":1e}',
		'{"schema":"stormline-voyage-events/1","events":[],"ignored":"bad\\u12xy"}']:
		_reject(text, "json", "non-standard JSON cannot exploit Godot parser tolerance")
	_check(Review.replay({}) == Review.replay([]), "missing schema Dictionary preserves legacy empty default")
	_check(Review.replay({"events": []}) == Review.replay([]), "legacy empty event wrapper remains accepted")
	_reject({"events": _wire([_event()]).events}, "time", "missing schema never guesses tagged legacy scalars")


func _malformed_scalars() -> void:
	var malformed: Array = [true, 1, 1.0, "1", {}, [], ["i64"], ["i64", "1", "extra"], [1, "1"],
		["i64", 1], ["i64", null], ["i64", ""], ["i64", "+1"], ["i64", "01"], ["i64", "-0"],
		["i64", "-01"], ["i64", "1.0"], ["i64", "1e0"], ["i64", " 1"], ["i64", "1\n"],
		["i64", "１"], ["i64", "-"], ["i64", "9223372036854775808"], ["i64", "-9223372036854775809"],
		["i64", "999999999999999999999999999"], ["u64", "1"], ["F64LE", "0000000000000000"],
		["f64le", ""], ["f64le", "000000000000000"], ["f64le", "00000000000000000"],
		["f64le", "000000000000000g"], ["f64le", "00000000000000 0"], ["f64le", "０００００００００００００００００"],
		["f64le", 0], ["f64le", ["0000000000000000"]]]
	for field: String in ["time", "event_id"]:
		for value: Variant in malformed:
			var wire: Dictionary = _wire([_event(1), _event(2)])
			wire.events[1][field] = value
			_reject_wire(wire, "scalar_tag", "malformed tagged " + field + " discards valid prefix")
	_reject_wire(_wire([_event(null)]), "time", "null is not a timestamp")
	_reject_wire(_wire([_event(1, null, "tug_collision")]), "event_id", "collision still requires non-null ID")


func _validation() -> void:
	for key: String in ["kind", "time", "label", "evidence"]:
		var wire: Dictionary = _wire([_event()])
		wire.events[0].erase(key)
		_reject_wire(wire, "fields", "missing event field " + key)
	var cases: Array = [["kind", "hidden", "kind_evidence"], ["evidence", "phase", "kind_evidence"],
		["label", "", "label_limit"], ["label", "礁".repeat(121), "label_limit"],
		["kind", false, "scalar_type"], ["label", 7, "scalar_type"], ["evidence", [], "scalar_type"],
		["extra", true, "fields"]]
	for row: Array in cases:
		var wire: Dictionary = _wire([_event(1), _event(2)])
		wire.events[1][row[0]] = row[1]
		_reject_wire(wire, row[2], "versioned event retains field validation")
	_reject_wire({"schema": SCHEMA, "events": [null]}, "event_type", "non-event is not decoded")
	var bad_sequences: Array = [[_event(2), _event(1)], [_event(1), _event(1)],
		[_event(1, 1, "tow_attached"), _event(1, 1)],
		[_event(1, 1), _event(1, 1.0, "tow_attached")],
		[_event(1, 1, "tug_collision"), _event(1, 1, "cargo_collision")],
		[_event(1, null, "overload"), _event(1, null, "rated")],
		[_event(1, null, "docked"), _event(2)], [_event(1, null, "failed"), _event(1, null, "docked")]]
	for index in range(bad_sequences.size()):
		_reject_wire(_wire(bad_sequences[index]), "chronology" if index in [0, 6, 7] else "same_tick",
			"chronology, same-tick or terminal-order violation")


func _limits_and_legacy() -> void:
	var events: Array = []
	for index in range(Review.MAX_EVENTS):
		var event: Dictionary = _event(index, index, "tug_collision")
		event.label = "礁".repeat(120)
		events.append(event)
	_roundtrip(events, "maximum ledger and label lengths")
	events.append(_event(Review.MAX_EVENTS, Review.MAX_EVENTS, "tug_collision"))
	var too_many: Dictionary = _wire(events)
	_reject_wire(too_many, "event_limit", "17th event rejects entire envelope")
	too_many.events[0] = null
	_reject_wire(too_many, "event_limit", "event limit checked before first event inspection")
	for ledger: Array in [[], [_event()], [_event(1, 1), _event(2, 2, "failed")]]:
		var baseline: Dictionary = Review.replay(ledger)
		var legacy: Dictionary = {"events": ledger.duplicate(true), "timeline_text": "原复盘", "status": "forged",
			"replay": {"schema": "unsupported", "status": "verified", "fingerprint": "forged"}, "payload": "forged"}
		var before: Dictionary = legacy.duplicate(true)
		_check(Review.replay(legacy) == baseline, "no-schema wrapper still ignores all replay metadata")
		_check(legacy == before, "legacy wrapper remains immutable")
		_check(Review.replay(baseline) == baseline, "replay result remains a compatible legacy wrapper")
		_check(Review.replay(baseline.payload) == baseline, "payload and legacy wrapper agree")


func _view_integration() -> void:
	for phase: String in ["success", "failed"]:
		var review := Review.new()
		var snapshot: Dictionary = {"contract_id": "black-tide", "time": 0, "event_id": 0,
			"scanned": false, "tow_attached": false, "tension": 0.0, "overload": 0.0}
		review.begin(snapshot)
		_check(Review.replay(review.view().replay.payload) == review.view().replay, "active empty view roundtrip")
		snapshot.merge({"time": 0.25, "event_id": 1, "scanned": true, "tow_attached": true,
			"event_kind": "collision", "event": "船体碰撞：礁圈", "tension": 1.2, "overload": 1.0}, true)
		review.observe(snapshot)
		snapshot.merge({"time": 0.5, "tension": 0.2, "overload": 0.0}, true)
		review.observe(snapshot)
		snapshot.merge({"time": 0.75, "phase": phase, "fail_reason": "夹具"}, true)
		review.observe(snapshot)
		var view: Dictionary = review.view()
		var before: Dictionary = view.duplicate(true)
		_check(view.finished and view.events.size() == 7, "observer emits ordered terminal ledger")
		_check(_roundtrip(view.events, "actual " + phase + " view ledger") == view.replay, "view and retained events agree")
		_check(Review.replay(view.replay.payload) == view.replay, "view canonical String replays")
		_check(Review.replay(JSON.parse_string(view.replay.payload)) == view.replay, "view canonical Dictionary replays")
		_check(view.replay_text == view.replay.text and review.view() == before, "decoding preserves view text and memory")
		var decoded: Dictionary = Review.replay(view.replay.payload)
		decoded.events[0].label = "external mutation"
		_check(review.view() == before, "decoded events cannot mutate observer")
		review.clear()
		_check(_roundtrip(review.view().events, "cleared view") == review.view().replay, "clear keeps canonical empty replay")
	var review := Review.new()
	var snapshot: Dictionary = {"contract_id": "black-tide", "time": 0, "event_id": 0}
	review.begin(snapshot)
	for index in range(1, 41):
		snapshot.merge({"time": index, "event_id": index, "event_kind": "collision", "event": "船体碰撞：礁圈"}, true)
		review.observe(snapshot)
	var view: Dictionary = review.view()
	_check(view.total_events == 40 and view.omitted_events == 24 and view.events.size() == 16, "view keeps first-plus-tail retention")
	_check(_roundtrip(view.events, "retained maximum observer ledger") == view.replay, "roundtrip does not invent omitted events")


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + message)
