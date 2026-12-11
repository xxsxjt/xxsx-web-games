extends "res://tests/stage64_voyage_review_replay_rules_test.gd"
## Independent Stage75 expectations; inherited Stage64 assertions still run.
const IdentityReview = preload("res://src/voyage_review.gd")
const TIMES75 := [0, 0.125, 1.0, 2048.5, 99999, 9007199254740989]
const IDS75 := [[0, 1], [1.25, 1.5], [9223372036854775805, 9223372036854775806]]
var additions75: int = 0


func _init() -> void:
	_pairs75()
	_groups75()
	_malformed75()
	_lifecycle75()
	print("Stormline Stage75 terminal replay event identity additions: %d checks, %d failures; inherited counts below include additions." % [additions75, _failures])
	super._init()


func _assert75(ok: bool, note: String) -> void:
	additions75 += 1
	_check(ok, "Stage75 " + note)


func _inputs75(events: Array) -> Array:
	var wire: Dictionary = _wire(events)
	return [events, {"events": events, "replay": {"status": "forged"}}, wire, JSON.stringify(wire)]


func _verify75(events: Array, reason: String, note: String) -> void:
	var expected: Array = events.duplicate(true)
	if reason.is_empty():
		for event: Dictionary in expected:
			if event.time is float and event.time == floor(event.time):
				event.time = int(event.time)
	for input: Variant in _inputs75(events):
		var before: PackedByteArray = var_to_bytes(input)
		var result: Dictionary = IdentityReview.replay(input)
		_assert75(result.status == ("verified" if reason.is_empty() else "invalid") and result.reason == reason, note + " classification")
		_assert75(result.events == (expected if reason.is_empty() else []), note + " event order or atomic rejection")
		_assert75(var_to_bytes(input) == before, note + " caller ownership")
		if reason.is_empty():
			_assert75(result.payload.begins_with('{"schema":"stormline-voyage-events/1","events":[') and result.fingerprint == result.payload.sha256_text(), note + " canonical schema and digest")
			_assert75(IdentityReview.replay(result.payload) == result, note + " lossless wire roundtrip")
			result.events[0].label = "external mutation"
			_assert75(IdentityReview.replay(input).events == expected, note + " deep-copy isolation")
		else:
			_assert75(result.payload == "" and result.fingerprint == "", note + " no partial encoded result")
			_assert75(result.text == "公开事件无法校验；原复盘保留。", note + " existing rejection presentation")
			result.events.append({"kind": "forged"})
			_assert75(IdentityReview.replay(input) == _invalid(reason), note + " repeat rejection isolation")


func _pairs75() -> void:
	for time: Variant in TIMES75:
		for ids: Array in IDS75:
			for terminal: String in ["docked", "failed"]:
				var first: Dictionary = _event("scan_locked", time, ids[0])
				var ending: Dictionary = _event(terminal, time, ids[1])
				_verify75([first, ending], "", "newer terminal at " + str(time))
				var later: Dictionary = ending.duplicate(true)
				later.time = time + 1
				var same: Dictionary = IdentityReview.replay([first, ending])
				var forward: Dictionary = IdentityReview.replay([first, later])
				_assert75(same.status == forward.status and same.events[0] == forward.events[0] and same.events[1].kind == forward.events[1].kind and same.events[1].event_id == forward.events[1].event_id, "same-time status/order equivalent to advancing clock")
				_verify75([first, first.duplicate(true), ending], "same_tick", "exact duplicate before terminal")
				var reversed: Dictionary = _event("tow_attached", time, ids[0])
				_verify75([_event("scan_locked", time, ids[1]), reversed, ending], "same_tick", "reversed identity")
				_verify75([first, _event(terminal, time, ids[0])], "", "same-identity terminal group retains old order")
				_verify75([later, ending], "chronology", "terminal precedence before identity")
				# Existing later-time state edges may carry stale notification IDs.
				_verify75([_event("tow_attached", time, ids[1]), _event(terminal, time + 1, ids[0])], "", "legacy later-time state-edge identity")


func _groups75() -> void:
	for time: Variant in TIMES75:
		for terminal: String in ["docked", "failed"]:
			for count: int in [2, 3, 5]:
				var events: Array = [_event("scan_locked", time, 10), _event("tow_attached", time, 10)]
				for index: int in range(count):
					events.append(_event("cargo_collision" if index % 2 == 0 else "tug_collision", time, 11 + index))
				events.append(_event(terminal, time, 11 + count))
				_verify75(events, "", "multiple same-time observations " + str(count))
				var baseline: Dictionary = IdentityReview.replay(events)
				var copied: Array = events.duplicate(true)
				copied[1].label = "copy changed"
				_assert75(IdentityReview.replay(events) == baseline and IdentityReview.replay(copied).fingerprint != baseline.fingerprint, "deep copied ledger has independent canonical identity")
				var swapped: Array = events.duplicate(true)
				swapped[2] = events[3].duplicate(true)
				swapped[3] = events[2].duplicate(true)
				_verify75(swapped, "same_tick", "insertion order cannot be sorted to repair reversal")
				var after: Array = events.duplicate(true)
				after.append(_event("scan_locked", time, 100))
				_verify75(after, "chronology", "no identity overrides terminal lock")
	# Equal numeric IDs with different representation still lack an advancing
	# same-time sequence; signed zero and unknown optional IDs keep old rules.
	for ids: Array in [[7, 7.0], [7.0, 7], [null, 7], [7, null], [0.0, PackedByteArray([0, 0, 0, 0, 0, 0, 0, 128]).decode_double(0)]]:
		_verify75([_event("scan_locked", 1, ids[0]), _event("tow_attached", 1, ids[1])], "same_tick", "non-advancing representation boundary")
	_verify75([_event("overload", 1, 1), _event("rated", 1, 2), _event("failed", 1, 3)], "", "new observation resets within-group tension exclusion")
	_verify75([_event("overload", 1, 1), _event("rated", 1, 1)], "same_tick", "same observation tension exclusion preserved")


func _malformed75() -> void:
	for terminal: String in ["docked", "failed"]:
		for field: String in ["time", "event_id"]:
			for value: Variant in [NAN, INF, -INF, -1, true, "1", [], {}, null]:
				var events: Array = [_event("scan_locked", 1, 1), _event(terminal, 1, 2)]
				events[1][field] = value
				var reason: String = "time" if field == "time" else "event_id"
				# Optional null ID is structurally legal, but cannot identify a new group.
				if field == "event_id" and value == null:
					reason = "same_tick"
				for input: Variant in [events, {"events": events}]:
					_assert75(IdentityReview.replay(input) == _invalid(reason), "malformed raw " + field)
				var wire: Dictionary = _wire(events)
				if value != null and not (value is int or value is float):
					reason = "scalar_tag"
				for input: Variant in [wire, JSON.stringify(wire)]:
					_assert75(IdentityReview.replay(input) == _invalid(reason), "malformed tagged " + field)
		for tag: Variant in [["i64", "01"], ["i64", "9223372036854775808"], ["f64le", "nothex"], ["unknown", "2"], ["i64"], {}, false]:
			var wire: Dictionary = _wire([_event("scan_locked", 1, 1), _event(terminal, 1, 2)])
			wire.events[1].event_id = tag
			for input: Variant in [wire, JSON.stringify(wire)]:
				_assert75(IdentityReview.replay(input) == _invalid("scalar_tag"), "malformed scalar identity tag")
		for field: String in ["kind", "label", "evidence", "time"]:
			var entry: Dictionary = _event(terminal, 1, 2)
			entry.erase(field)
			_verify75([_event("scan_locked", 1, 1), entry], "fields", "missing required field wins over same-time identity")


func _snapshot75(time: Variant, id: Variant, token: Variant) -> Dictionary:
	var sample: Dictionary = {"contract_id": "black-tide", "time": time, "event_id": id,
		"phase": "approach", "scanned": false, "tow_attached": false, "tension": 0.0,
		"overload": 0.0, "peak_tension": 0.0, "hull": 100.0, "cargo_integrity": 100.0,
		"event_kind": "", "event": "", "fail_reason": "fixture"}
	if token != null:
		sample.expedition_token = token
	return sample


func _lifecycle75() -> void:
	for phase: String in ["success", "failed"]:
		for token: Variant in [null, "legacy-token", "damage-token"]:
			for time: float in [0.125, 1.0, 100.5]:
				var review: RefCounted = IdentityReview.new()
				review.begin(_snapshot75(0, 0, token))
				var observed: Dictionary = _snapshot75(time, 1, token)
				observed.scanned = true
				observed.tow_attached = true
				review.observe(observed)
				var terminal: Dictionary = observed.duplicate(true)
				terminal.merge({"event_id": 2, "phase": phase, "hull": 61.0, "cargo_integrity": 52.0}, true)
				var source: PackedByteArray = var_to_bytes(terminal)
				var before: PackedByteArray = var_to_bytes(review.view())
				review.observe(terminal)
				_assert75(var_to_bytes(review.view()) == before, "ordinary observation keeps strict chronology")
				var wrong: Dictionary = terminal.duplicate(true)
				wrong.contract_id = "needle-bank"
				review._reconcile_terminal(wrong)
				_assert75(var_to_bytes(review.view()) == before, "contract isolation before reconciliation")
				wrong = terminal.duplicate(true)
				wrong.expedition_token = "foreign-token"
				review._reconcile_terminal(wrong)
				_assert75(var_to_bytes(review.view()) == before, "expedition isolation before reconciliation")
				review._reconcile_terminal(terminal)
				var result: Dictionary = review.view()
				_assert75(result.finished and result.total_events == 3 and result.events.size() == 3, "two observed edges and one terminal retained")
				_assert75(result.events[0].event_id == 1 and result.events[1].event_id == 1 and result.events[2].event_id == 2, "event identity survives view")
				_assert75(result.replay.status == "verified" and IdentityReview.replay(result.replay.payload) == result.replay, "terminal identity wire roundtrip")
				_assert75(result.hull_loss == 39.0 and result.cargo_loss == 48.0 and result.elapsed == time, "authoritative terminal measurements unchanged")
				_assert75(result.replay_text.contains("公开事件校验通过") and result.timeline_text.contains("回收完成" if phase == "success" else "失败"), "existing review presentation reflects validity")
				for iteration: int in range(3):
					var frozen: PackedByteArray = var_to_bytes(review.view())
					review._reconcile_terminal(terminal)
					review.observe(terminal)
					_assert75(var_to_bytes(review.view()) == frozen and var_to_bytes(terminal) == source, "terminal lock and input isolation")
					result.events[0].label = "external"
					result.replay.events[0].event_id = 999
					_assert75(var_to_bytes(review.view()) == frozen, "view/replay deep copies remain separate")
				var bootstrap: RefCounted = IdentityReview.new()
				bootstrap.begin(terminal)
				_assert75(bootstrap.view().finished and bootstrap.view().events == [review.view().events.back()], "bootstrap keeps exact authoritative event identity")
				_assert75(bootstrap.view().elapsed == 0 and IdentityReview.replay(bootstrap.view().replay.payload) == bootstrap.view().replay, "bootstrap canonical endpoint without invented history")
				review.clear()
				_assert75(not review.view().active and review.view().events.is_empty() and review.view().replay.status == "empty", "cleanup removes identity and terminal")
				review.begin(_snapshot75(0, 0, token))
				review.observe(observed)
				review._reconcile_terminal(terminal)
				_assert75(review.view().events.size() == 3 and review.view().replay.status == "verified", "new voyage reuses identity only after cleanup")
