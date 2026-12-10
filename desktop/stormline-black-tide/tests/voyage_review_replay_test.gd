extends SceneTree
const Review = preload("res://src/voyage_review.gd")
var _checks := 0
var _failures := 0


func _init() -> void:
	_canonical()
	_invalid()
	_ordering()
	_boundaries()
	_compatibility()
	print("Stormline voyage review replay: %d checks, %d failures; pure bounded public-event projection." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _event(kind: String = "scan_locked", time: Variant = 1.0, event_id: Variant = null) -> Dictionary:
	return {"kind": kind, "time": time, "label": "公开节点", "evidence": Review.REPLAY_EVIDENCE[Review.KINDS.find(kind)], "event_id": event_id}


func _canonical() -> void:
	var source := [_event()]
	var before := source.duplicate(true)
	var first := Review.replay(source)
	var expected := '{"schema":"stormline-voyage-events/1","events":[{"kind":"scan_locked","time":["i64","1"],"label":"公开节点","evidence":"scanned","event_id":null}]}'
	_check(first.status == "verified" and first.reason == "", "valid singleton verifies")
	_check(first.payload == expected, "canonical payload has explicit schema and exact field order")
	_check(first.fingerprint == expected.sha256_text() and first.fingerprint.length() == 64, "digest covers full canonical UTF-8 payload")
	_check(first.events[0].keys() == Review.REPLAY_FIELDS, "normalized events preserve explicit field order")
	var reverse := {}
	for key: String in ["event_id", "evidence", "label", "time", "kind"]:
		reverse[key] = source[0][key]
	_check(Review.replay([reverse]) == first, "dictionary insertion order cannot change replay")
	for iteration in range(32):
		_check(Review.replay(source) == first, "repeated evaluation %d is stable" % iteration)
	_check(source == before, "projection never normalizes caller-owned timestamps")
	var missing_id := source.duplicate(true)
	missing_id[0].erase("event_id")
	_check(Review.replay(missing_id) == first, "absent optional notification ID defaults to null")
	_check(Review.replay([_event("scan_locked", 1)]) == first, "exact integral int and float timestamps normalize equally")
	_check(Review.replay([_event("scan_locked", -0.0)]) == Review.replay([_event("scan_locked", 0)]), "timestamp signed zero normalizes")
	for key: String in Review.REPLAY_FIELDS:
		var changed := source.duplicate(true)
		match key:
			"kind":
				changed[0].kind = "tow_attached"
				changed[0].evidence = "tow_attached"
			"time": changed[0].time = 1.0000000000000002
			"label": changed[0].label += "！"
			"evidence":
				changed[0].kind = "overload"
				changed[0].evidence = "tension"
			"event_id": changed[0].event_id = 0
		var projected := Review.replay(changed)
		_check(projected.status == "verified" and projected.payload != first.payload and projected.fingerprint != first.fingerprint,
			"meaningful %s change affects payload and fingerprint" % key)
	_check(Review.replay([_event("scan_locked", 1, 1)]).fingerprint != Review.replay([_event("scan_locked", 1, 1.0)]).fingerprint,
		"Stage 40 integer/float notification ID identity survives canonicalization")
	_check(Review.replay([_event("scan_locked", 1, 1.25)]).status == "verified", "finite fractional notification IDs remain supported")
	_check(Review.replay([_event("scan_locked", 1, 9223372036854775807)]).fingerprint != Review.replay([_event("scan_locked", 1, 9223372036854775806)]).fingerprint,
		"adjacent int64 notification IDs never collapse through float conversion")
	var float_payload: String = Review.replay([_event("scan_locked", 1.25, 1.25)]).payload
	_check(float_payload.contains('["f64le","000000000000f43f"]'), "fractional doubles use explicit little-endian IEEE-754 encoding")
	var escaped := [_event()]
	escaped[0].label = "引号\"、换行\n、反斜线\\、海🌊"
	_check(JSON.parse_string(Review.replay(escaped).payload).events[0].label == escaped[0].label, "text is losslessly escaped, including multibyte labels")
	first.events[0].label = "outside mutation"
	first.events.append(_event())
	_check(source == before and Review.replay(source).payload == expected, "returned events are independent of caller and subsequent replay")
	source[0].label = "later caller mutation"
	_check(first.events[0].label == "outside mutation", "caller mutation cannot reach earlier projected events")


func _reject(data: Variant, message: String) -> void:
	var result := Review.replay(data)
	_check(result.status == "invalid" and result.payload == "" and result.fingerprint == ""
		and result.events.is_empty() and not result.reason.is_empty() and result.text.contains("原复盘保留"), message)
	_check(Review.replay(data) == result, message + " has stable failure state")


func _invalid() -> void:
	for value: Variant in [null, false, 0, 0.0, "events", PackedStringArray(), Vector2.ZERO]:
		_reject(value, "unsupported ledger type")
	for value: Variant in [null, false, 1, "event", [], Vector2.ZERO]:
		_reject([value], "non-dictionary event")
	for key: String in Review.REPLAY_FIELDS.slice(0, 4):
		var event := _event()
		event.erase(key)
		_reject([event], "missing required " + key)
	for key: Variant in ["unknown", 7, &"kind"]:
		var event := _event()
		event[key] = true
		_reject([event], "unknown or unsupported field key")
	for key: String in ["kind", "label", "evidence"]:
		for value: Variant in [null, false, 1, 1.0, [], {}, &"scan_locked"]:
			var event := _event()
			event[key] = value
			_reject([event], "non-string " + key)
	for value: Variant in [null, false, "1", [], {}, -1, -0.01, NAN, INF, -INF, 9007199254740992]:
		var event := _event()
		event.time = value
		_reject([event], "invalid or ambiguous timestamp")
	for value: Variant in [false, "1", [], {}, -1, -0.01, NAN, INF, -INF]:
		_reject([_event("scan_locked", 1, value)], "invalid notification sequence scalar")
	var unsupported := _event()
	unsupported.kind = "hidden_tick"
	_reject([unsupported], "unsupported event kind")
	unsupported = _event()
	unsupported.evidence = "phase"
	_reject([unsupported], "conflicting evidence")
	for label: String in ["", "礁".repeat(121)]:
		unsupported = _event()
		unsupported.label = label
		_reject([unsupported], "empty or oversized label")
	_reject([_event("tug_collision")], "collision requires public notification ID")
	_reject({"events": null}, "explicit null ledger is invalid")
	_reject([_event(), _event()], "duplicate event")
	var cyclic: Array = []
	cyclic.append(cyclic)
	_reject(cyclic, "recursive input is rejected without recursive traversal")
	cyclic.clear()


func _ordering() -> void:
	var events := [_event("scan_locked", 1, 3), _event("tow_attached", 1, 3),
		_event("cargo_collision", 1, 3), _event("overload", 1, 3), _event("rated", 2, 3),
		_event("risk_clear", 2, 3), _event("docked", 3, 4)]
	var result := Review.replay(events)
	_check(result.status == "verified" and result.events.size() == 7, "valid multi-event ledger retains same-tick presentation order")
	var reversed := events.duplicate(true)
	reversed.reverse()
	_reject(reversed, "reverse chronology cannot be silently sorted")
	var swapped := events.duplicate(true)
	var first: Dictionary = swapped[0]
	swapped[0] = swapped[1]
	swapped[1] = first
	_reject(swapped, "same-tick kind order is established by observer")
	_reject([_event("tug_collision", 1, 2), _event("cargo_collision", 1, 2)], "one sampled notification cannot name conflicting collisions")
	_reject([_event("overload", 1), _event("rated", 1)], "conflicting tension edges at same time")
	_reject([_event("scan_locked", 1, 2), _event("tow_attached", 1, 2.0)], "same-tick IDs must have identical scalar identity")
	_reject([_event("docked", 1), _event("scan_locked", 2)], "no events after terminal")
	_reject([_event("failed", 1), _event("docked", 1)], "conflicting terminal entries")
	var a := [_event("overload", 1), _event("rated", 2)]
	var b := [_event("rated", 1), _event("overload", 2)]
	_check(Review.replay(a).status == "verified" and Review.replay(b).status == "verified"
		and Review.replay(a).fingerprint != Review.replay(b).fingerprint, "different valid event ordering changes digest without inferring hidden state")
	_check(Review.replay([_event("scan_locked", 1, 10), _event("tow_attached", 2, 9)]).status == "verified",
		"state edges may retain stale snapshot IDs; replay does not invent notification chronology")


func _boundaries() -> void:
	var events: Array = []
	for index in range(Review.MAX_EVENTS):
		var event := _event("tug_collision", index, index)
		event.label = "礁".repeat(120)
		events.append(event)
	var result := Review.replay(events)
	_check(result.status == "verified" and result.events.size() == 16, "exact event and label limits accepted")
	_check(result.payload.to_utf8_buffer().size() < 20000, "canonical payload stays bounded at maximum label size")
	events.append(_event("tug_collision", 16, 16))
	_reject(events, "over event limit rejects whole replay, never silently truncates")
	var huge: Array = []
	huge.resize(100000)
	_reject(huge, "excessive ledger rejected before inspecting entries")
	_check(Review.replay([_event("scan_locked", 9007199254740991)]).status == "verified", "maximum exact integral timestamp accepted")
	_check(Review.replay([_event("scan_locked", 1.0e100)]).status == "invalid", "finite float timestamps beyond the safe replay range are rejected")
	var review := Review.new()
	var sample := {"contract_id": "black-tide", "time": 0, "event_id": 0}
	review.begin(sample)
	for index in range(1, 41):
		sample.time = index
		sample.event_id = index
		sample.event_kind = "collision"
		sample.event = "船体碰撞：礁圈"
		review.observe(sample)
	var view: Dictionary = review.view()
	_check(view.total_events == 40 and view.omitted_events == 24 and view.events.size() == 16
		and view.replay.status == "verified" and view.replay.events == view.events, "first-plus-tail replay preserves existing omission semantics")
	_check(view.replay_text.contains("仅保留节点") and view.timeline_text.contains("24"), "verification discloses retained scope without hiding omitted history")
	view.replay.events[0].label = "mutated"
	view.replay.events.clear()
	_check(review.view().events[0].label != "mutated" and review.view().replay.events.size() == 16,
		"review replay and historical events cannot mutate each other or private ledger")
	review.clear()
	_check(review.view().replay.status == "empty", "clear restores empty verification state")


func _compatibility() -> void:
	var empty := Review.replay([])
	_check(empty.status == "empty" and empty.fingerprint == "" and empty.events.is_empty()
		and JSON.parse_string(empty.payload).events == [], "empty ledger has canonical empty payload and no verification claim")
	_check(Review.replay({}) == empty and Review.replay({"events": []}) == empty, "old empty review without replay metadata remains usable")
	var legacy := {"events": [_event()], "timeline_text": "保留原事件", "counts": {"scan_locked": 1}}
	var before := legacy.duplicate(true)
	_check(Review.replay(legacy) == Review.replay(legacy.events) and legacy == before, "old review with no replay metadata verifies without modification")
	legacy.replay = {"status": "verified", "fingerprint": "forged"}
	_check(Review.replay(legacy).fingerprint != "forged", "caller replay metadata is ignored and recomputed")
	legacy.events.append({"bad": []})
	before = legacy.duplicate(true)
	_reject(legacy, "malformed replay input does not replace partial history")
	_check(legacy == before and legacy.timeline_text == "保留原事件" and legacy.events[0].kind == "scan_locked", "invalid input preserves valid historical events and review presentation")
	var review := Review.new()
	var snapshot := {"contract_id": "black-tide", "time": 0, "scanned": false}
	review.begin(snapshot)
	snapshot.time = 1
	snapshot.scanned = true
	review.observe(snapshot)
	var view: Dictionary = review.view()
	var old_fields := ["active", "finished", "contract_id", "elapsed", "hull_loss", "cargo_loss", "peak_tension", "events", "counts", "total_events", "omitted_events", "notification_gap", "summary_text", "coverage_text", "timeline_text", "advice_text"]
	_check(view.keys().slice(0, old_fields.size()) == old_fields, "all existing projection fields keep their order and replay is additive")
	_check(view.replay == Review.replay(view) and view.replay_text == view.replay.text, "view exposes one stable replay projection")
	view.replay.events[0].label = "mutated output"
	_check(view.events[0].label != "mutated output", "new replay events are deep copies independent of historical view events")
	var private_events: Array = review.get("_events")
	private_events[0].evidence = "unsupported"
	view = review.view()
	_check(view.replay.status == "invalid" and view.total_events == 1 and view.timeline_text.contains("声纳锁定")
		and view.events[0].kind == "scan_locked", "invalid verification degrades safely without hiding existing review history")


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + message)
