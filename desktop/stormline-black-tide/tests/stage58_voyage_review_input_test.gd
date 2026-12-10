extends "res://tests/voyage_review_replay_test.gd"
## Keep the complete existing replay suite; add atomic observer/input coverage.
const Sim = preload("res://src/storm_sim.gd")
const PRIVATE_FIELDS := ["_active", "_contract_id", "_previous", "_events", "_counts", "_total",
	"_notification_gap", "_last_event_id", "_has_last_event_id", "_start_hull",
	"_start_cargo", "_start_time", "_peak", "_finished"]

class ConversionTrap:
	extends RefCounted
	var conversions := 0
	func _to_string() -> String:
		conversions += 1
		return "船体碰撞：不可转换的对象"


func _init() -> void:
	_notification_matrix()
	_timestamp_matrix()
	_payload_matrix()
	_terminal_atomicity()
	_deterministic_observation()
	print("Stormline Stage58 voyage review input additions: %d checks, %d failures." % [_checks, _failures])
	super._init()


func _snapshot(time: Variant = 0) -> Dictionary:
	return {"contract_id": "black-tide", "time": time, "event_id": 0,
		"event_kind": "", "event": "", "phase": "approach", "scanned": false,
		"tow_attached": false, "tension": 0.0, "overload": 0.0,
		"hull": 100.0, "cargo_integrity": 100.0, "peak_tension": 0.0}


func _private_bytes(review: RefCounted) -> PackedByteArray:
	var values: Array = [review.view()]
	for key: String in PRIVATE_FIELDS:
		values.append(review.get(key))
	return var_to_bytes(values)


func _notification_matrix() -> void:
	var trap := ConversionTrap.new()
	var freed := Object.new()
	freed.free()
	var values: Array = [null, false, true, 0, 1.5, {}, [], [&"event"],
		&"船体碰撞：礁圈", Vector2.ZERO, PackedStringArray(["event"]),
		Callable(self, "_snapshot"), trap, freed]
	for phase: String in ["approach", "success", "failed"]:
		for key: String in ["event", "event_kind"]:
			for value: Variant in values:
				var review := Review.new()
				review.begin(_snapshot())
				var before := _private_bytes(review)
				var sample := _snapshot(1)
				sample.merge({"event_id": 4, "event_kind": "collision", "event": "船体碰撞：礁圈",
					"scanned": true, "tow_attached": true, "tension": 1.2, "peak_tension": 1.2,
					"hull": 50.0, "phase": phase, "fail_reason": "不得结算"}, true)
				sample[key] = value
				review.observe(sample)
				_check(_private_bytes(review) == before, "malformed %s/%s preserves every review field" % [key, phase])
				_check(trap.conversions == 0, "untrusted values never invoke String conversion")
				var valid := _snapshot(1)
				valid.event_id = 1
				valid.scanned = true
				review.observe(valid)
				_check(review.view().counts == {"scan_locked": 1} and not review.view().notification_gap
					and not review.view().finished and review.get("_last_event_id") == 1,
					"rejected input consumes neither observation time nor notification identity")
	for missing: String in ["event", "event_id"]:
		var review := Review.new()
		review.begin(_snapshot())
		var before := _private_bytes(review)
		var sample := _snapshot(1)
		sample.event_kind = "collision"
		sample.scanned = true
		sample.phase = "failed"
		sample.erase(missing)
		review.observe(sample)
		_check(_private_bytes(review) == before, "incomplete collision cannot finish or consume a sample")
	for bad_id: Variant in [null, false, {}, [], "1", NAN, INF, -1]:
		var review := Review.new()
		review.begin(_snapshot())
		var before := _private_bytes(review)
		var sample := _snapshot(1)
		sample.event_kind = "collision"
		sample.event_id = bad_id
		review.observe(sample)
		_check(_private_bytes(review) == before, "incomplete collision ID is rejected atomically")


func _timestamp_matrix() -> void:
	var unsafe: Array = [null, false, true, "1", &"1", [], {}, Vector2.ZERO,
		ConversionTrap.new(), -1, -0.25, NAN, INF, -INF, 9007199254740992,
		9007199254740992.0, 9223372036854775807, 1.0e100]
	for value: Variant in unsafe:
		var review := Review.new()
		review.begin(_snapshot())
		var before := _private_bytes(review)
		var sample := _snapshot(value)
		sample.scanned = true
		sample.phase = "failed"
		review.observe(sample)
		_check(_private_bytes(review) == before, "invalid time cannot change observation or terminal state")
		var result := Review.replay([_event("failed", value)])
		_check(result.status == "invalid" and result.reason == "time" and result.events.is_empty()
			and result.fingerprint.is_empty() and result.payload.is_empty(), "invalid time fails replay without partial output")
		var valid := _snapshot(1.0 / 60.0)
		valid.scanned = true
		review.observe(valid)
		_check(review.view().elapsed == valid.time and review.view().counts == {"scan_locked": 1},
			"invalid timestamp does not block the next real producer time")
		var inactive := Review.new()
		inactive.begin(sample)
		_check(not inactive.view().active, "unsafe initial time cannot start a review")
	# Simulation seconds are fractional by contract, unlike integral sequence IDs.
	for value: Variant in [0, -0.0, 1, 1.0, 1.0 / 60.0, 1.25, 1.0000000000000002,
		9007199254740990, float(9007199254740990), 9007199254740991, float(Review.MAX_REPLAY_INTEGER_TIME)]:
		var result := Review.replay([_event("scan_locked", value)])
		_check(result.status == "verified" and result.events[0].time == value,
			"safe timestamp boundary retains its exact value")
		var review := Review.new()
		review.begin(_snapshot(value))
		_check(review.view().active and review.view().elapsed == 0, "safe initial timestamp remains accepted")
	var review := Review.new()
	review.begin(_snapshot(2))
	for value: Variant in [0, 1.5, 2, 2.0]:
		var before := _private_bytes(review)
		var sample := _snapshot(value)
		sample.phase = "failed"
		review.observe(sample)
		_check(_private_bytes(review) == before, "equal and reversed time cannot finalize observation")
	var terminal := _snapshot(2.5)
	terminal.phase = "success"
	review.observe(terminal)
	_check(review.view().finished and review.view().elapsed == 0.5, "later valid terminal recovers from monotonic violations")
	var boundary := Review.new()
	boundary.begin(_snapshot(9007199254740990))
	# Construct the exact double from int64, avoiding decimal-literal rounding.
	var last := _snapshot(float(Review.MAX_REPLAY_INTEGER_TIME))
	last.phase = "failed"
	boundary.observe(last)
	_check(boundary.view().finished and boundary.view().elapsed == 1 and boundary.view().replay.status == "verified",
		"maximum safe float observation is accepted without overflow: %s" % boundary.view())


func _payload_matrix() -> void:
	var trap := ConversionTrap.new()
	for value: Variant in [null, {}, [], false, 1, Vector2.ZERO, trap]:
		var invalid_entry: Variant = value
		var result := Review.replay([_event(), invalid_entry])
		_check(result.status == "invalid" and result.events.is_empty() and result.fingerprint.is_empty(),
			"malformed retained event returns no partial replay")
	for key: String in Review.REPLAY_FIELDS:
		if key == "event_id":
			continue
		var entry := _event()
		entry.erase(key)
		_reject([entry], "incomplete retained payload " + key)
	for key: String in ["kind", "label", "evidence"]:
		for value: Variant in [null, {}, [], false, 1, trap, &"scan_locked"]:
			var entry := _event()
			entry[key] = value
			_reject([entry], "malformed replay scalar is never converted: " + key)
	_check(trap.conversions == 0, "replay validation does not stringify objects")
	for events: Array in [[_event("scan_locked", 2), _event("tow_attached", 1)],
		[_event("tow_attached", 1), _event("scan_locked", 1)],
		[_event("failed", 1), _event("docked", 2)],
		[_event("docked", 1), _event("failed", 1)]]:
		_reject(events, "invalid chronology or terminal order fails atomically")
	var valid := [_event("scan_locked", 1), _event("tow_attached", 1), _event("failed", 2)]
	_check(Review.replay(valid).status == "verified", "invalid ledgers cannot poison a later independent valid replay")


func _terminal_atomicity() -> void:
	for requests: Array in [["timeout", "power_lost", "hull"], ["hull", "power_lost", "timeout"]]:
		var sim := Sim.new()
		var review := Review.new()
		review.begin(sim.snapshot())
		sim.mission_time = 1.25
		for cause: String in requests:
			sim._request_failure(cause)
		sim._resolve_failures()
		var terminal := sim.snapshot()
		var before := _private_bytes(review)
		for key: String in ["event", "event_kind", "time"]:
			var malformed := terminal.duplicate(true)
			malformed[key] = {} if key != "time" else 9007199254740992.0
			review.observe(malformed)
			_check(_private_bytes(review) == before, "bad terminal input cannot consume the precedence winner")
		review.observe(terminal)
		var finished := _private_bytes(review)
		_check(review.view().finished and review.view().events.size() == 1
			and review.view().events[0].kind == "failed" and review.view().events[0].label == "失败 · " + terminal.fail_reason
			and terminal.event_kind == "collision" and terminal.fail_reason.contains("船体耐久"),
			"unchanged storm precedence supplies the one authoritative terminal")
		for attempt in range(3):
			review.observe(terminal)
			var later := _snapshot(3 + attempt)
			later.phase = "success"
			review.observe(later)
			_check(_private_bytes(review) == finished, "finalized review ignores duplicates and later conflicting terminals")
		review.clear()
		_check(not review.view().active and review.view().events.is_empty(), "cleanup clears finished state")
		review.begin(_snapshot())
		var valid := _snapshot(1)
		valid.phase = "success"
		review.observe(valid)
		_check(review.view().events.size() == 1 and review.view().events[0].kind == "docked", "clean re-entry does not retain terminal lock")


func _deterministic_observation() -> void:
	var expected: Dictionary = {}
	for iteration in range(5):
		var review := Review.new()
		review.begin(_snapshot())
		var sample := _snapshot(1.0 / 60.0)
		sample.scanned = true
		sample.tow_attached = true
		sample.event_id = 1
		sample.event_kind = "collision"
		sample.event = "船体碰撞：礁圈"
		review.observe(sample)
		if iteration > 0:
			var malformed := sample.duplicate(true)
			malformed.time = 0.5
			malformed.event = []
			review.observe(malformed)
		sample.time = 2.0 / 60.0
		sample.phase = "success"
		review.observe(sample)
		var view: Dictionary = review.view()
		if expected.is_empty():
			expected = view
		_check(view == expected and Review.replay(view.events) == view.replay
			and view.events.map(func(item: Dictionary) -> String: return item.kind) == ["scan_locked", "tow_attached", "tug_collision", "docked"],
			"identical valid samples yield identical views/order/fingerprint despite invalid interleavings")
