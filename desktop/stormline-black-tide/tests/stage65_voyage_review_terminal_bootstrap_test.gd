extends SceneTree
## Independent public-API fixtures; no inherited assertions or private helpers.
const Review = preload("res://src/voyage_review.gd")
const LIMIT: int = 9007199254740991
const LAST_ID: int = 9223372036854775807
var _checks: int = 0
var _failures: int = 0


func _init() -> void:
	_non_terminal()
	_terminal_matrix()
	_failure_labels()
	_invalid_begins()
	_invalid_notifications()
	_expedition_identity()
	_copies_and_retention()
	print("Stormline Stage65 terminal review bootstrap: %d checks, %d failures; independent public API." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _snapshot(time: Variant = 0, phase: Variant = "approach") -> Dictionary:
	return {"contract_id": "black-tide", "time": time, "phase": phase,
		"event_id": 2, "event_kind": "", "event": "", "fail_reason": "测试终局",
		"hull": 71.5, "cargo_integrity": 62.0, "peak_tension": 1.2,
		"scanned": true, "tow_attached": true, "tension": 1.1, "overload": 0.4,
		"report": {"score": 80, "nested": [1, 2]}}


func _event(phase: String, time: Variant, event_id: Variant, reason: String = "测试终局") -> Dictionary:
	return {"kind": "docked" if phase == "success" else "failed", "time": time,
		"label": "船舱稳定靠港 · 回收完成" if phase == "success" else "失败 · " + reason,
		"evidence": "phase", "event_id": event_id}


func _non_terminal() -> void:
	for phase: Variant in ["approach", "towing", "SUCCESS", "failure", "", null, 4, {}]:
		var review := Review.new()
		var source: Dictionary = _snapshot(3.0, phase)
		var source_bytes: PackedByteArray = var_to_bytes(source)
		review.begin(source)
		var start: Dictionary = review.view()
		_check(start.active and not start.finished and start.contract_id == "black-tide", "nonterminal identity and lifecycle")
		_check(start.elapsed == 0.0 and start.hull_loss == 0.0 and start.cargo_loss == 0.0, "baseline measurements remain zero deltas")
		_check(start.peak_tension == 1.2 and start.events == [] and start.counts == {}, "baseline never invents edges, overload or notifications")
		_check(start.total_events == 0 and start.omitted_events == 0 and not start.notification_gap, "nonterminal counters unchanged")
		_check(start.replay.status == "empty" and start.replay.fingerprint == "" and start.timeline_text == "关键节点未记录。", "existing empty replay and timeline")
		var frozen: PackedByteArray = var_to_bytes(start)
		review.observe(source)
		_check(var_to_bytes(review.view()) == frozen and var_to_bytes(source) == source_bytes, "stale nonterminal observe and begin preserve bytes")
		var terminal: Dictionary = _snapshot(4.0, "success")
		terminal.event_id = 3
		review.observe(terminal)
		_check(review.view().finished and review.view().elapsed == 1.0, "ordinary later terminal still finishes")
		_check(review.view().events == [_event("success", 4.0, 3)], "ordinary endpoint keeps its existing raw time and ID")
	var review := Review.new()
	var source: Dictionary = _snapshot()
	source.scanned = false
	source.tow_attached = false
	source.tension = 0.0
	source.overload = 0.0
	review.begin(source)
	var terminal: Dictionary = _snapshot(1.25, "failed")
	terminal.event_kind = "collision"
	terminal.event = "船体碰撞：独立夹具"
	terminal.event_id = 3
	terminal.hull = 60.0
	terminal.cargo_integrity = 50.0
	review.observe(terminal)
	var result: Dictionary = review.view()
	var kinds: Array = []
	for entry: Dictionary in result.events:
		kinds.append(entry.kind)
		_check(entry.time == 1.25 and entry.event_id == 3, "normal same-tick events retain time and notification ID")
	_check(kinds == ["scan_locked", "tow_attached", "tug_collision", "overload", "failed"], "normal observation keeps presentation order and terminal last")
	_check(result.finished and result.hull_loss == 11.5 and result.cargo_loss == 12.0, "normal terminal measurements preserved")
	_check(result.replay.status == "verified" and result.replay.events == result.events, "normal mixed-event replay unchanged")


func _terminal_matrix() -> void:
	var negative_zero: float = PackedByteArray([0, 0, 0, 0, 0, 0, 0, 128]).decode_double(0)
	var times: Array = [0, negative_zero, 12, 12.0, 1.0 / 60.0, LIMIT, float(LIMIT)]
	var ids: Array = [null, 0, 2, 2.0, 2.25, LAST_ID]
	for phase: String in ["success", "failed"]:
		for time: Variant in times:
			for event_id: Variant in ids:
				var source: Dictionary = _snapshot(time, phase)
				source.event_id = event_id
				# A baseline collision is not evidence of a new collision.
				if event_id != null:
					source.event_kind = "collision"
					source.event = "船体碰撞：不重放基线通知"
				var before: PackedByteArray = var_to_bytes(source)
				var review := Review.new()
				review.begin(source)
				var result: Dictionary = review.view()
				var expected: Dictionary = _event(phase, time, event_id)
				_check(result.active and result.finished, "terminal begin immediately completes " + phase)
				_check(result.contract_id == source.contract_id and result.elapsed == 0, "terminal baseline uses its own identity and zero duration")
				_check(result.hull_loss == 0.0 and result.cargo_loss == 0.0 and result.peak_tension == 1.2, "no fabricated prebaseline loss")
				_check(result.events.size() == 1 and var_to_bytes(result.events[0]) == var_to_bytes(expected), "exact raw terminal event including time and ID types")
				_check(result.counts == {expected.kind: 1} and result.total_events == 1, "one endpoint with no synthetic historical edges")
				_check(result.omitted_events == 0 and not result.notification_gap, "terminal bootstrap does not invent omissions or ID gaps")
				_check(result.timeline_text.ends_with(expected.label) and result.coverage_text.contains("船0/舱0"), "canonical label and evidence coverage")
				var replay: Dictionary = result.replay
				_check(replay.keys() == ["status", "reason", "events", "payload", "fingerprint", "text"], "existing replay return shape")
				_check(replay.status == "verified" and replay.reason == "", "terminal replay immediately verifies")
				var normalized: Dictionary = expected.duplicate(true)
				if time is float and time == floor(time):
					normalized.time = int(time)
				_check(replay.events.size() == 1 and var_to_bytes(replay.events[0]) == var_to_bytes(normalized), "only exact integral timestamps normalize; ID representation survives")
				_check(replay.fingerprint == replay.payload.sha256_text() and replay.fingerprint.length() == 64, "fingerprint is derived from canonical payload")
				_check(Review.replay(result.events) == replay and Review.replay(result) == replay, "raw ledger and old review wrapper project identically")
				_check(Review.replay(replay.payload) == replay and result.replay_text == replay.text, "payload roundtrip and existing view label")
				var stable: PackedByteArray = var_to_bytes(result)
				review.observe(source.duplicate(true))
				_check(var_to_bytes(review.view()) == stable, "same frozen terminal is a complete no-op")
				var later: Dictionary = source.duplicate(true)
				later.time = time + 1 if time < LIMIT else time
				later.phase = "failed" if phase == "success" else "success"
				review.observe(later)
				_check(var_to_bytes(review.view()) == stable, "completed first terminal has precedence over later opposite endpoint")
				_check(var_to_bytes(review.view()) == stable and var_to_bytes(source) == before, "repeated view and observation preserve input bytes")
	# Freeze a literal payload independently of the producer and replay serializer.
	var review := Review.new()
	var source: Dictionary = _snapshot(12.0, "success")
	source.event_id = 7
	review.begin(source)
	var payload: String = '{"schema":"stormline-voyage-events/1","events":[{"kind":"docked","time":["i64","12"],"label":"船舱稳定靠港 · 回收完成","evidence":"phase","event_id":["i64","7"]}]}'
	_check(review.view().replay.payload == payload, "literal canonical terminal payload bytes")
	_check(review.view().replay.fingerprint == payload.sha256_text(), "literal terminal payload fingerprint")
	var first: Dictionary = review.view().replay
	source.event_id = 7.0
	review.begin(source)
	_check(review.view().replay.fingerprint != first.fingerprint, "numerically equal int and float IDs stay distinct")
	source.erase("event_id")
	review.begin(source)
	_check(review.view().events[0].event_id == null and review.view().replay.status == "verified", "missing optional ID keeps null terminal evidence")


func _failure_labels() -> void:
	for reason: Variant in ["触礁", "", null, 3, {}, "长".repeat(150)]:
		var source: Dictionary = _snapshot(4, "failed")
		source.fail_reason = reason
		var review := Review.new()
		review.begin(source)
		var label: String = "失败 · " + (reason if reason is String and not reason.is_empty() else "原因未记录")
		_check(review.view().events[0].label == label.left(120), "failure fallback and 120-character retention match normal path")
		_check(review.view().replay.status == "verified" and review.view().events[0].evidence == "phase", "failure evidence never depends on reason type")
		var normal := Review.new()
		normal.begin(_snapshot(0))
		normal.observe(source)
		_check(review.view().events == normal.view().events, "bootstrap uses exact ordinary failure terminal semantics")


func _invalid_begins() -> void:
	var bad_fields: Dictionary = {
		"contract_id": [null, "", 2, false, {}],
		"time": [null, "0", true, -1, NAN, INF, LIMIT + 1, float(LIMIT + 1)],
		"expedition_token": [null, "", 1, true, "bad space", "x".repeat(41), "黑潮"]}
	for key: String in bad_fields:
		for value: Variant in bad_fields[key]:
			for phase: String in ["success", "failed"]:
				var review := Review.new()
				review.begin(_snapshot(1, "success"))
				var source: Dictionary = _snapshot(2, phase)
				source[key] = value
				var before: PackedByteArray = var_to_bytes(source)
				review.begin(source)
				_check(review.view() == Review.new().view(), "invalid begin clears prior finished state without fallback")
				_check(var_to_bytes(source) == before, "invalid begin preserves malformed input")
	for missing: String in ["time", "contract_id"]:
		var review := Review.new()
		var source: Dictionary = _snapshot(0, "failed")
		source.erase(missing)
		review.begin(source)
		_check(not review.view().active and not review.view().finished and review.view().events == [], "missing required field cannot bootstrap")


func _invalid_notifications() -> void:
	var cases: Array = [{"event": {}}, {"event_kind": 2},
		{"event_kind": "collision", "event_id": null}, {"event_kind": "collision", "event_id": -1},
		{"event_kind": "collision", "event_id": NAN}]
	for phase: String in ["success", "failed"]:
		for patch: Dictionary in cases:
			var source: Dictionary = _snapshot(1, phase)
			source.merge(patch, true)
			var before: PackedByteArray = var_to_bytes(source)
			var review := Review.new()
			review.begin(source)
			var baseline: Dictionary = review.view()
			_check(baseline.active and not baseline.finished, "begin keeps existing core baseline acceptance for malformed notification")
			_check(baseline.events == [] and baseline.replay.status == "empty", "malformed notification cannot create a terminal event")
			review.observe(source)
			_check(review.view() == baseline and var_to_bytes(source) == before, "malformed frozen input is harmless and immutable")
			var valid: Dictionary = _snapshot(2, phase)
			review.observe(valid)
			_check(review.view().finished and review.view().events == [_event(phase, 2, 2)], "valid later observation can finish the preserved baseline")
	for invalid_id: Variant in [-1, true, "id", INF, {}]:
		var source: Dictionary = _snapshot(0, "failed")
		source.event_id = invalid_id
		var review := Review.new()
		review.begin(source)
		_check(review.view().finished and review.view().events[0].event_id == null, "noncollision invalid optional ID retains established null treatment")
		_check(review.view().replay.status == "verified", "null optional ID still permits phase evidence")


func _expedition_identity() -> void:
	for phase: String in ["success", "failed"]:
		for token: String in ["voyage:1-A_b", "T".repeat(40)]:
			var source: Dictionary = _snapshot(1.25, phase)
			source.expedition_token = token
			var before: PackedByteArray = var_to_bytes(source)
			var review := Review.new()
			review.begin(source)
			var stable: PackedByteArray = var_to_bytes(review.view())
			_check(review.view().finished and review.view().contract_id == "black-tide", "valid expedition token permits terminal bootstrap")
			_check(review.view().replay.status == "verified" and not review.view().has("expedition_token"), "identity binding does not change public replay or view shape")
			for foreign: Variant in [null, "voyage:2-A_b", "bad space", 2]:
				var other: Dictionary = _snapshot(2, "failed")
				if foreign != null:
					other.expedition_token = foreign
				review.observe(other)
				_check(var_to_bytes(review.view()) == stable, "foreign or missing token cannot mutate completed review")
			_check(var_to_bytes(source) == before, "expedition source unchanged")
			# Reentry must bind the new identity, still rejecting foreign terminal input.
			var next: Dictionary = _snapshot(0)
			next.expedition_token = "voyage:2"
			review.begin(next)
			var baseline: PackedByteArray = var_to_bytes(review.view())
			review.observe(source)
			_check(var_to_bytes(review.view()) == baseline, "new live identity rejects old terminal before any measurements")
			var terminal: Dictionary = _snapshot(1, phase)
			terminal.expedition_token = "voyage:2"
			review.observe(terminal)
			_check(review.view().finished and review.view().events == [_event(phase, 1, 2)], "matching new deployment can finish normally")
	var review := Review.new()
	review.begin(_snapshot())
	var foreign: Dictionary = _snapshot(1, "success")
	foreign.expedition_token = "voyage:1"
	var stable: PackedByteArray = var_to_bytes(review.view())
	review.observe(foreign)
	_check(var_to_bytes(review.view()) == stable, "token-bearing terminal cannot enter legacy quickplay review")
	foreign.erase("expedition_token")
	foreign.contract_id = "needle-bank"
	review.observe(foreign)
	_check(var_to_bytes(review.view()) == stable, "foreign quickplay contract cannot finish the review")
	foreign.contract_id = "black-tide"
	review.observe(foreign)
	_check(review.view().finished, "same legacy quickplay contract still completes")


func _copies_and_retention() -> void:
	var first := Review.new()
	var second := Review.new()
	var source: Dictionary = _snapshot(3, "success")
	first.begin(source)
	second.begin(source)
	var stable: PackedByteArray = var_to_bytes(first.view())
	var returned: Dictionary = first.view()
	returned.events[0].label = "caller mutation"
	returned.counts.docked = 99
	returned.replay.events[0].kind = "failed"
	_check(var_to_bytes(first.view()) == stable, "view events, counts and replay are detached copies")
	_check(var_to_bytes(second.view()) == stable, "independent reviews produce identical immutable results")
	source.report.nested.append(3)
	source.hull = 0
	_check(var_to_bytes(first.view()) == stable, "nested input and scalar mutations cannot alter retained state")
	first.clear()
	_check(not first.view().active and not first.view().finished and first.view().total_events == 0, "clear resets terminal bootstrap")
	_check(var_to_bytes(second.view()) == stable, "clearing one instance cannot clear another")
	# Normal retention still keeps the first four and last twelve of 26 events.
	var sample: Dictionary = _snapshot()
	sample.tension = 0.2
	first.begin(sample)
	for tick in range(1, 26):
		sample.time = tick
		sample.tension = 1.1 if tick % 2 else 0.2
		first.observe(sample)
	sample.time = 26
	sample.phase = "success"
	first.observe(sample)
	var result: Dictionary = first.view()
	_check(result.finished and result.total_events == 26 and result.events.size() == 16, "normal bounded retention unchanged")
	_check(result.omitted_events == 10 and result.counts.overload == 13 and result.counts.rated == 12, "retained event accounting unchanged")
	_check(result.events[3].time == 4 and result.events[4].time == 15 and result.events.back().kind == "docked", "first-four last-twelve retention and terminal order unchanged")
	_check(result.replay.status == "verified" and Review.replay(result.replay.payload) == result.replay, "retained terminal replay still roundtrips")
	first.begin(_snapshot(0, "failed"))
	_check(first.view().total_events == 1 and first.view().omitted_events == 0 and first.view().counts == {"failed": 1}, "terminal rebegin clears old counters and retained events")
	_check(var_to_bytes(second.view()) == stable, "other instance remains isolated across clear, retention and rebegin")


func _check(condition: bool, label: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		printerr("FAIL: Stage65 " + label)
