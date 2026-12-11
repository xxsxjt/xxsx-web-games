extends SceneTree
## Independent behavioral expectations; no inherited suites or helper calls.
const Review = preload("res://src/voyage_review.gd")
const PAYLOAD: String = '{"schema":"stormline-voyage-events/1","events":[{"kind":"tug_collision","time":["i64","1"],"label":"船体碰撞：夹具","evidence":"event_id","event_id":["i64","1"]},{"kind":"docked","time":["i64","1"],"label":"船舱稳定靠港 · 回收完成","evidence":"phase","event_id":["i64","2"]}]}'
var _checks: int = 0
var _failures: int = 0


func _init() -> void:
	_numeric_sequences()
	_optional_ids()
	_noncollision_cursor()
	_rejected_inputs()
	_terminal_boundaries()
	_bootstrap_and_reset()
	_replay_and_ownership()
	print("Stormline Stage76 review notification cursor: %d checks, %d failures; independent behavior cases." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL: Stage76 " + note)


func _sample(time: Variant = 0, id: Variant = 0) -> Dictionary:
	return {"contract_id": "black-tide", "expedition_token": "voyage76", "time": time,
		"event_id": id, "event_kind": "", "event": "", "phase": "return",
		"scanned": false, "tow_attached": false, "tension": 0.0, "overload": 0.0,
		"hull": 100.0, "cargo_integrity": 100.0, "peak_tension": 0.25}


func _collision(time: Variant, id: Variant, cargo: bool = false) -> Dictionary:
	var result: Dictionary = _sample(time, id)
	result.event_kind = "collision"
	result.event = "舱体擦碰：夹具" if cargo else "船体碰撞：夹具"
	return result


func _deliver(review: RefCounted, sample: Dictionary, method: String = "observe") -> void:
	var before: PackedByteArray = var_to_bytes(sample)
	review.call(method, sample)
	_check(var_to_bytes(sample) == before, method + " preserves caller input")


func _expect(review: RefCounted, ids: Array, gap: bool, tug: int, cargo: int = 0) -> void:
	var result: Dictionary = review.view()
	var actual: Array = []
	for event: Dictionary in result.events:
		actual.append(event.event_id)
	_check(var_to_bytes(actual) == var_to_bytes(ids), "retained IDs preserve exact values, types and zero sign")
	_check(result.notification_gap == gap, "only expected integer skips latch gap")
	_check(int(result.counts.get("tug_collision", 0)) == tug and int(result.counts.get("cargo_collision", 0)) == cargo,
		"freshness gates exact collision counts")
	_check(result.total_events == ids.size(), "no extra retained events")


func _numeric_sequences() -> void:
	var negative_zero: float = "0000000000000080".hex_decode().decode_double(0)
	# Every prefix has a literal expected ledger; no production comparator oracle.
	var cases: Array = [
		[10, [11, 12, 12, 9, 13], [[11], [11, 12], [11, 12], [11, 12], [11, 12, 13]], false],
		[10, [12, 13, 12, 14], [[12], [12, 13], [12, 13], [12, 13, 14]], true],
		[1.25, [1.5, 3.75, 3.75, 3.5, 4.0], [[1.5], [1.5, 3.75], [1.5, 3.75], [1.5, 3.75], [1.5, 3.75, 4.0]], false],
		[7, [7.0, 7, 7.0, 6, 8], [[7.0], [7.0, 7], [7.0, 7, 7.0], [7.0, 7, 7.0], [7.0, 7, 7.0, 8]], false],
		[negative_zero, [0.0, 0, negative_zero, 0.0, 2.0], [[], [0], [0, negative_zero], [0, negative_zero], [0, negative_zero, 2.0]], false],
		[0.0, [negative_zero, 1.0], [[], [1.0]], false],
		[9223372036854775804, [9223372036854775805, 9223372036854775806, 9223372036854775807, 9223372036854775807, 9223372036854775805],
			[[9223372036854775805], [9223372036854775805, 9223372036854775806], [9223372036854775805, 9223372036854775806, 9223372036854775807],
			[9223372036854775805, 9223372036854775806, 9223372036854775807], [9223372036854775805, 9223372036854775806, 9223372036854775807]], false],
		[9223372036854775804, [9223372036854775806, 9223372036854775807],
			[[9223372036854775806], [9223372036854775806, 9223372036854775807]], true],
	]
	for row: Array in cases:
		var review: RefCounted = Review.new()
		_deliver(review, _sample(0, row[0]), "begin")
		for index: int in range(row[1].size()):
			_deliver(review, _collision(index + 1, row[1][index]))
			var expected: Array = row[2][index]
			_expect(review, expected, row[3], expected.size())
			_check(review.view().elapsed == index + 1, "stale IDs still accept advancing ordinary measurements")
		_check(review.view().replay.status == ("empty" if row[2].back().is_empty() else "verified"), "later-time numeric sequence remains replayable")


func _optional_ids() -> void:
	var options: Array = [{}, {"event_id": null}, {"event_id": true}, {"event_id": "11"},
		{"event_id": -1}, {"event_id": NAN}, {"event_id": INF}, {"event_id": []}, {"event_id": {}}]
	for option: Dictionary in options:
		var review: RefCounted = Review.new()
		_deliver(review, _sample(0, 10), "begin")
		var sample: Dictionary = _sample(1)
		sample.erase("event_id")
		sample.merge(option, true)
		sample.scanned = true
		sample.hull = 90.0
		_deliver(review, sample)
		_expect(review, [null], false, 0)
		_check(review.view().events[0].kind == "scan_locked" and review.view().elapsed == 1 and review.view().hull_loss == 10.0,
			"invalid optional ID normalizes to null without rejecting ordinary sample")
		_deliver(review, _collision(2, 11))
		_expect(review, [null, 11], false, 1)
		# The same optional representation at begin must not establish a cursor.
		sample.time = 0
		_deliver(review, sample, "begin")
		_deliver(review, _collision(1, 0))
		_expect(review, [0], false, 1)


func _noncollision_cursor() -> void:
	var review: RefCounted = Review.new()
	_deliver(review, _sample(0, 10), "begin")
	_deliver(review, _sample(1, 11))
	_deliver(review, _collision(2, 11))
	_expect(review, [], false, 0)
	_deliver(review, _collision(3, 12))
	_expect(review, [12], false, 1)
	_deliver(review, _sample(4, 15))
	_expect(review, [12], true, 1)
	_deliver(review, _collision(5, 15))
	_expect(review, [12], true, 1)
	_deliver(review, _collision(6, 16, true))
	_expect(review, [12, 16], true, 1, 1)


func _rejected_inputs() -> void:
	var patches: Array = [{"contract_id": "other"}, {"expedition_token": "other"}, {"expedition_token": "bad token"},
		{"time": 0}, {"time": 1}, {"time": "2"}, {"time": NAN}, {"event": null}, {"event_kind": 7},
		{"event_id": null}, {"event_id": true}, {"event_id": "12"}, {"event_id": -1}, {"event_id": NAN}, {"event_id": INF},
		{"event_id": []}, {"event_id": {}}, {"erase": "event"}, {"erase": "event_id"}, {"erase": "expedition_token"}]
	for method: String in ["observe", "_reconcile_terminal"]:
		for patch: Dictionary in patches:
			var review: RefCounted = Review.new()
			_deliver(review, _sample(0, 10), "begin")
			_deliver(review, _sample(1, 11))
			var before: PackedByteArray = var_to_bytes(review.view())
			var bad: Dictionary = _collision(2 if method == "observe" else 1, 12)
			bad.phase = "return" if method == "observe" else "success"
			bad.hull = 1.0
			bad.cargo_integrity = 2.0
			bad.peak_tension = 9.0
			bad.scanned = true
			if patch.has("erase"):
				bad.erase(patch.erase)
			else:
				bad.merge(patch, true)
			# At the terminal boundary, a later clock is rejected instead of equal time.
			if method == "_reconcile_terminal" and patch == {"time": 1}:
				bad.time = 2
			_deliver(review, bad, method)
			_check(var_to_bytes(review.view()) == before, method + " rejects atomically before cursor or measurement changes")
			_deliver(review, _collision(2, 12, true))
			_expect(review, [12], false, 0, 1)
			_deliver(review, _collision(3, 13))
			_expect(review, [12, 13], false, 1, 1)
	# An otherwise valid nonterminal cannot use the same-time terminal entry point.
	var review: RefCounted = Review.new()
	review.begin(_sample(0, 10))
	var before: Dictionary = review.view()
	_deliver(review, _collision(0, 11), "_reconcile_terminal")
	_check(review.view() == before, "nonterminal reconciliation is rejected")
	_deliver(review, _collision(1, 11))
	_expect(review, [11], false, 1)


func _terminal_boundaries() -> void:
	for phase: String in ["success", "failed"]:
		var review: RefCounted = Review.new()
		_deliver(review, _sample(4, 20), "begin")
		_deliver(review, _collision(5, 21))
		var terminal: Dictionary = _collision(5, 23)
		terminal.merge({"phase": phase, "hull": 60.0, "cargo_integrity": 50.0,
			"peak_tension": 1.5, "scanned": true, "tow_attached": true, "tension": 1.2, "fail_reason": "夹具"}, true)
		_deliver(review, terminal, "_reconcile_terminal")
		_expect(review, [21, 23], true, 1)
		var result: Dictionary = review.view()
		_check(result.finished and result.events[1].kind == ("docked" if phase == "success" else "failed"), "one authoritative terminal endpoint")
		_check(result.elapsed == 1 and result.hull_loss == 40.0 and result.cargo_loss == 50.0 and result.peak_tension == 1.5,
			"same-time terminal reconciles exact endpoint measurements")
		_check(result.replay.status == "verified", "strictly newer terminal identity remains replayable")
		terminal.event_id = 24
		terminal.hull = 0.0
		_deliver(review, terminal, "_reconcile_terminal")
		_deliver(review, _collision(6, 24))
		_check(review.view() == result, "repeated terminal and later observations freeze ledger and measurements")
	# Terminal labels retain normalized IDs even when the cursor does not advance.
	var cases: Array = [[10, 11, false], [10, 12, true], [12, 12, false], [12, 11, false],
		[10, 12.0, false], [7, 7.0, false], [7.0, 7, false],
		[9223372036854775806, 9223372036854775807, false], [9223372036854775804, 9223372036854775806, true],
		[10, null, false], [10, "12", false]]
	for row: Array in cases:
		var review: RefCounted = Review.new()
		review.begin(_sample(0, row[0]))
		var terminal: Dictionary = _sample(0, row[1])
		terminal.phase = "success"
		_deliver(review, terminal, "_reconcile_terminal")
		_expect(review, [null if row[1] is String else row[1]], row[2], 0)
		_check(review.view().finished and review.view().replay.status == "verified", "terminal accepts valid optional-ID normalization without collision inference")


func _bootstrap_and_reset() -> void:
	var review: RefCounted = Review.new()
	for phase: String in ["success", "failed"]:
		for id: Variant in [31, null, "invalid"]:
			var terminal: Dictionary = _sample(3, id)
			terminal.phase = phase
			terminal.hull = 40.0
			terminal.peak_tension = 1.25
			_deliver(review, terminal, "begin")
			_expect(review, [null if id is String else id], false, 0)
			var result: Dictionary = review.view()
			_check(result.finished and result.elapsed == 0 and result.hull_loss == 0.0 and result.peak_tension == 1.25,
				"terminal bootstrap establishes baseline without earlier events or gap")
			_deliver(review, terminal, "_reconcile_terminal")
			_check(review.view() == result, "bootstrap terminal delivery is idempotent")
			review.clear()
			result = review.view()
			_check(not result.active and not result.finished and result.events.is_empty() and result.counts.is_empty()
				and not result.notification_gap and result.elapsed == null and result.hull_loss == null and result.peak_tension == null,
				"clear resets ledger, cursor-derived gap and measurements")
			_deliver(review, _collision(1, 1))
			_check(review.view() == result, "inactive observations remain inert")
			review.begin(_sample(0, 0))
			_deliver(review, _collision(1, 1))
			_expect(review, [1], false, 1)
	review.begin(_sample(0, 0))
	review.observe(_collision(1, 3))
	_check(review.view().notification_gap, "gap established before direct rebegin")
	review.begin(_sample(0, 100))
	review.observe(_collision(1, 101))
	_expect(review, [101], false, 1)


func _replay_and_ownership() -> void:
	var review: RefCounted = Review.new()
	var caller: Dictionary = _sample(0, 0)
	_deliver(review, caller, "begin")
	var initial: Dictionary = review.view()
	caller.time = 99
	caller.hull = 1.0
	_check(review.view() == initial, "begin retains owned scalar baseline")
	caller = _collision(1, 1)
	_deliver(review, caller)
	var observed: Dictionary = review.view()
	caller.event = "external"
	caller.time = 99
	_check(review.view() == observed, "observe retains owned event and measurement samples")
	caller = _sample(1, 2)
	caller.merge({"phase": "success", "hull": 80.0, "cargo_integrity": 70.0, "peak_tension": 0.75}, true)
	_deliver(review, caller, "_reconcile_terminal")
	var result: Dictionary = review.view()
	_check(result.replay.payload == PAYLOAD, "literal canonical payload bytes remain stable")
	_check(result.replay.fingerprint == "68285eac2e623db23a7bdada50db5c118a53bb457bb945ec24b9fa37a4c7d778", "literal independent SHA-256 fixture remains stable")
	_check(result.elapsed == 1 and result.hull_loss == 20.0 and result.cargo_loss == 30.0 and result.peak_tension == 0.75,
		"caller mutation cannot alter terminal baseline measurements")
	_check(Review.replay(PAYLOAD) == result.replay, "canonical payload roundtrip remains stable")
	caller.hull = 0.0
	caller.event_id = 500
	var external: Dictionary = review.view()
	external.events[0].label = "external"
	external.counts.clear()
	external.replay.events[0].event_id = 999
	_check(review.view() == result, "terminal caller and nested public views cannot mutate retained state")
	# Observer freshness accepts equal mixed types; replay requires strict numeric
	# advancement between different encoded identities at the same timestamp.
	var negative_zero: float = "0000000000000080".hex_decode().decode_double(0)
	for pair: Array in [[7, 7.0], [7.0, 7], [negative_zero, 0.0]]:
		var baseline: Dictionary = _sample()
		baseline.erase("event_id")
		review.begin(baseline)
		review.observe(_collision(1, pair[0]))
		var terminal: Dictionary = _sample(1, pair[1])
		terminal.phase = "failed"
		_deliver(review, terminal, "_reconcile_terminal")
		_expect(review, pair, false, 1)
		result = review.view()
		_check(result.finished and result.replay.status == "invalid" and result.replay.reason == "same_tick",
			"observer and encoded replay identity rules remain distinct")
