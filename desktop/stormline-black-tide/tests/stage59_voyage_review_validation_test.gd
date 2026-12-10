extends SceneTree
## Standalone public-API checks: no inherited suites or private predicate calls.
const Review = preload("res://src/voyage_review.gd")
const TIME_LIMIT: int = 9007199254740991
const LAST_ID: int = 9223372036854775807
var _checks: int = 0
var _failures: int = 0

class ConversionTrap:
	extends RefCounted
	var conversions: int = 0
	func _to_string() -> String:
		conversions += 1
		return "unexpected conversion"


func _init() -> void:
	_timestamps()
	_rejected_timestamps()
	_rejected_notifications()
	_identities()
	_sparse_signed_measurements()
	_canonical_fixtures()
	_malformed_ledgers()
	_copies_retention_and_reentry()
	print("Stormline Stage59 voyage review validation: %d checks, %d failures; standalone public API." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _snapshot(time: Variant = 0) -> Dictionary:
	return {"contract_id": "black-tide", "time": time, "event_id": 0,
		"event_kind": "", "event": "", "phase": "approach", "scanned": false,
		"tow_attached": false, "tension": 0.0, "overload": 0.0,
		"hull": 100.0, "cargo_integrity": 100.0, "peak_tension": 0.0}


func _event(time: Variant = 1, event_id: Variant = null, kind: String = "scan_locked") -> Dictionary:
	var evidence: String = "scanned"
	match kind:
		"tow_attached": evidence = "tow_attached"
		"tug_collision", "cargo_collision": evidence = "event_id"
		"overload", "rated": evidence = "tension"
		"docked", "failed": evidence = "phase"
	return {"kind": kind, "time": time, "label": "fixture", "evidence": evidence, "event_id": event_id}


func _zero(negative: bool) -> float:
	# Godot can pool equal float literals; construct the sign bit explicitly.
	return PackedByteArray([0, 0, 0, 0, 0, 0, 0, 128 if negative else 0]).decode_double(0)


func _timestamps() -> void:
	# Every boundary double comes from the exact int64, not a rounded decimal literal.
	var cases: Array = [[0, TYPE_INT], [_zero(true), TYPE_INT], [1, TYPE_INT], [1.0, TYPE_INT],
		[1.0 / 60.0, TYPE_FLOAT], [0.25, TYPE_FLOAT], [1.25, TYPE_FLOAT],
		[TIME_LIMIT - 1, TYPE_INT], [float(TIME_LIMIT - 1), TYPE_INT],
		[TIME_LIMIT, TYPE_INT], [float(TIME_LIMIT), TYPE_INT]]
	for row: Array in cases:
		var value: Variant = row[0]
		var result: Dictionary = Review.replay([_event(value)])
		_check(result.status == "verified" and result.events[0].time == value,
			"valid fractional or boundary time retains its exact value")
		_check(typeof(result.events[0].time) == row[1], "only integral timestamp floats normalize")
		var review := Review.new()
		review.begin(_snapshot(value))
		_check(review.view().active and review.view().elapsed == 0, "valid initial time starts a review")
		if value > 0:
			review.begin(_snapshot())
			var sample: Dictionary = _snapshot(value)
			sample.scanned = true
			review.observe(sample)
			_check(review.view().elapsed == value and review.view().events[0].time == value
				and review.view().replay.status == "verified", "observe accepts the same valid timestamp domain")
	for endpoints: Array in [[TIME_LIMIT - 1, float(TIME_LIMIT)], [float(TIME_LIMIT - 1), TIME_LIMIT]]:
		var review := Review.new()
		review.begin(_snapshot(endpoints[0]))
		var terminal: Dictionary = _snapshot(endpoints[1])
		terminal.phase = "success"
		review.observe(terminal)
		_check(review.view().finished and review.view().elapsed == 1
			and review.view().replay.status == "verified", "mixed time representations reach the exact ceiling")
	var review := Review.new()
	review.begin(_snapshot(1.25))
	for time: Variant in [0.25, 1.25]:
		var before: PackedByteArray = var_to_bytes(review.view())
		var sample: Dictionary = _snapshot(time)
		sample.phase = "failed"
		review.observe(sample)
		_check(var_to_bytes(review.view()) == before, "observation time remains strictly increasing")
	var later: Dictionary = _snapshot(1.5)
	later.phase = "success"
	review.observe(later)
	_check(review.view().finished and review.view().elapsed == 0.25, "later fractional sample remains available")


func _rejected_timestamps() -> void:
	var trap := ConversionTrap.new()
	var values: Array = [null, false, true, "1", &"1", [], {}, PackedFloat64Array([1.0]),
		Vector2.ZERO, Callable(self, "_snapshot"), trap, -1, -0.25, NAN, INF, -INF,
		TIME_LIMIT + 1, float(TIME_LIMIT + 1), LAST_ID, 1.0e100]
	for value: Variant in values:
		var review := Review.new()
		review.begin(_snapshot())
		var before: PackedByteArray = var_to_bytes(review.view())
		var sample: Dictionary = _snapshot(value)
		sample.scanned = true
		sample.phase = "failed"
		review.observe(sample)
		_check(var_to_bytes(review.view()) == before, "invalid time preserves all observable state")
		var result: Dictionary = Review.replay([_event(0), _event(value, null, "failed")])
		_check(result.status == "invalid" and result.reason == "time", "unsupported or out-of-range time keeps its rejection reason")
		_check(result.events.is_empty() and result.payload.is_empty() and result.fingerprint.is_empty(),
			"invalid trailing timestamp never exposes a partial replay")
		var valid: Dictionary = _snapshot(0.125)
		valid.scanned = true
		review.observe(valid)
		_check(review.view().elapsed == 0.125 and review.view().counts == {"scan_locked": 1},
			"invalid time consumes no later valid simulation sample")
		review.begin(sample)
		_check(not review.view().active and review.view().events.is_empty(), "invalid begin resets the earlier voyage")
	_check(trap.conversions == 0, "timestamp validation never converts unsupported objects")


func _rejected_notifications() -> void:
	var trap := ConversionTrap.new()
	for key: String in ["event", "event_kind"]:
		for value: Variant in [null, true, 1.25, {}, [], &"collision", trap]:
			var sample: Dictionary = _snapshot(1.25)
			sample[key] = value
			_atomic_rejection(sample)
	for identity: Variant in [null, false, true, "1", &"1", [], {}, -1, -0.25, NAN, INF, -INF, trap]:
		var sample: Dictionary = _snapshot(1.25)
		sample.event_kind = "collision"
		sample.event = "船体碰撞：礁圈"
		sample.event_id = identity
		_atomic_rejection(sample)
	var incomplete: Dictionary = _snapshot(1.25)
	incomplete.event_kind = "collision"
	incomplete.erase("event")
	_atomic_rejection(incomplete)
	_check(trap.conversions == 0, "notification validation rejects objects before conversion")
	var review := Review.new()
	review.begin(_snapshot())
	var sample: Dictionary = _snapshot(1)
	sample.merge({"event_kind": "collision", "event": "unknown prefix", "event_id": 1}, true)
	review.observe(sample)
	_check(review.view().elapsed == 1 and review.view().events.is_empty(), "unknown prefix is valid but emits no collision")
	sample.time = 2
	sample.event = "船体碰撞：礁圈"
	review.observe(sample)
	_check(review.view().events.is_empty(), "a recognized prefix still needs a fresh notification ID")
	sample.time = 3
	sample.event_id = 2
	sample.event = "舱体擦碰：礁圈"
	review.observe(sample)
	_check(review.view().counts == {"cargo_collision": 1}, "fresh cargo prefix retains its collision kind")


func _atomic_rejection(sample: Dictionary) -> void:
	var review := Review.new()
	review.begin(_snapshot())
	var before: PackedByteArray = var_to_bytes(review.view())
	sample.merge({"phase": "failed", "scanned": true, "tow_attached": true,
		"tension": 1.25, "peak_tension": 1.25, "hull": 75.0, "cargo_integrity": 90.0}, true)
	review.observe(sample)
	_check(var_to_bytes(review.view()) == before, "bad notification cannot consume edges, losses, peak, IDs or terminal")
	var valid: Dictionary = sample.duplicate(true)
	valid.merge({"event_kind": "collision", "event": "船体碰撞：礁圈", "event_id": 1, "phase": "success"}, true)
	review.observe(valid)
	var view: Dictionary = review.view()
	_check(view.finished and view.elapsed == 1.25 and view.counts == {"scan_locked": 1,
		"tow_attached": 1, "tug_collision": 1, "overload": 1, "docked": 1},
		"valid replacement at the rejected timestamp consumes every edge exactly once")
	_check(view.hull_loss == 25.0 and view.cargo_loss == 10.0 and view.peak_tension == 1.25
		and not view.notification_gap and view.replay.status == "verified", "rejected terminal leaves evidence and notification sequence intact")


func _identities() -> void:
	for identity: Variant in [0, _zero(true), 0.5, float(TIME_LIMIT + 1), 1.0e100, LAST_ID - 1, LAST_ID]:
		var result: Dictionary = Review.replay([_event(1, identity)])
		_check(result.status == "verified" and var_to_bytes(result.events[0].event_id) == var_to_bytes(identity),
			"nonnegative finite IDs keep their type and bits independently of the timestamp ceiling")
		var review := Review.new()
		var start: Dictionary = _snapshot()
		start.erase("event_id")
		review.begin(start)
		var sample: Dictionary = _snapshot(1)
		sample.merge({"event_id": identity, "event_kind": "collision", "event": "船体碰撞：礁圈"}, true)
		review.observe(sample)
		_check(review.view().counts == {"tug_collision": 1}, "observer accepts the independent ID domain")
		sample.time = 2
		review.observe(sample)
		_check(review.view().elapsed == 2 and review.view().counts == {"tug_collision": 1}, "same-type duplicate ID adds no collision")
	var review := Review.new()
	review.begin(_snapshot())
	var sample: Dictionary = _snapshot()
	sample.event_kind = "collision"
	sample.event = "船体碰撞：礁圈"
	var times: int = 0
	for row: Array in [[1, 1], [1.0, 2], [1, 3], [1, 3]]:
		times += 1
		sample.time = times
		sample.event_id = row[0]
		review.observe(sample)
		_check(review.view().counts.tug_collision == row[1], "equal mixed-type IDs are distinct; equal same-type IDs repeat")
	review.begin(_snapshot())
	for identity: int in [LAST_ID - 1, LAST_ID]:
		sample.time = 1 if identity == LAST_ID - 1 else 2
		sample.event_id = identity
		review.observe(sample)
	var view: Dictionary = review.view()
	_check(view.counts.tug_collision == 2 and view.events[0].event_id == LAST_ID - 1
		and view.events[1].event_id == LAST_ID, "adjacent int64 IDs never collapse during observation")
	_check(Review.replay([_event(1, LAST_ID - 1)]).fingerprint != Review.replay([_event(1, LAST_ID)]).fingerprint,
		"adjacent int64 IDs keep different canonical fingerprints")
	_check(Review.replay([_event(0, _zero(true))]).payload != Review.replay([_event(0, _zero(false))]).payload,
		"ID signed zero retains its IEEE representation")
	review.begin(_snapshot())
	sample.time = 1
	sample.event_id = _zero(true)
	review.observe(sample)
	_check(review.view().counts.tug_collision == 1, "integer zero and float negative zero are distinct notification identities")
	sample.time = 2
	sample.event_id = _zero(false)
	review.observe(sample)
	_check(review.view().counts.tug_collision == 1, "same-type signed zeros compare equal for duplicate suppression")
	_check(Review.replay([_event(1, 1), _event(1, 1.0, "tow_attached")]).reason == "same_tick",
		"same-tick replay requires identical ID representation")


func _sparse_signed_measurements() -> void:
	var review := Review.new()
	var start: Dictionary = {"contract_id": "black-tide", "time": 0, "scanned": false,
		"tow_attached": false, "hull": -10, "cargo_integrity": -20.0, "tension": -0.5,
		"overload": -1.0, "peak_tension": -2.0}
	review.begin(start)
	var sample: Dictionary = {"contract_id": "black-tide", "time": 0.25, "scanned": true,
		"tow_attached": true, "hull": -20, "cargo_integrity": -30.0, "tension": -0.25,
		"overload": 0.5, "peak_tension": -1.0}
	review.observe(sample)
	var view: Dictionary = review.view()
	_check(view.hull_loss == 10.0 and view.cargo_loss == 10.0 and view.peak_tension == 0.0,
		"finite signed measurements remain known under existing loss and peak rules")
	_check(view.counts == {"scan_locked": 1, "tow_attached": 1} and view.events[0].event_id == null
		and view.replay.status == "verified", "absent notification fields still allow public boolean edges")
	sample.time = 0.5
	sample.tension = 1.25
	review.observe(sample)
	_check(review.view().counts.overload == 1, "signed prior tension remains a known low sample")
	sample.time = 0.75
	sample.tension = -0.125
	sample.overload = 0
	review.observe(sample)
	_check(review.view().counts.rated == 1 and review.view().counts.risk_clear == 1,
		"signed low tension and nonnegative risk transition retain their separate rules")
	var trap := ConversionTrap.new()
	for bad: Variant in [true, "-1", [], {}, NAN, INF, -INF, trap]:
		var invalid: Dictionary = start.duplicate(true)
		for key: String in ["hull", "cargo_integrity", "tension", "overload", "peak_tension"]:
			invalid[key] = bad
		review.begin(invalid)
		invalid.time = 1
		review.observe(invalid)
		_check(review.view().active and review.view().elapsed == 1 and review.view().hull_loss == null
			and review.view().cargo_loss == null and review.view().peak_tension == null,
			"unsupported or nonfinite optional measurements stay unknown without rejecting time")
	_check(trap.conversions == 0, "measurement validation never converts unsupported objects")
	var sparse: Dictionary = _event(0.25)
	sparse.erase("event_id")
	_check(Review.replay([sparse]).events[0].event_id == null, "missing replay ID remains optional for non-collision evidence")


func _canonical_fixtures() -> void:
	# Literal canonical bytes and independent SHA-256 expectations, not encoder-derived oracles.
	var fixtures: Array = [
		[1.25, 0.5, '{"schema":"stormline-voyage-events/1","events":[{"kind":"scan_locked","time":["f64le","000000000000f43f"],"label":"fixture","evidence":"scanned","event_id":["f64le","000000000000e03f"]}]}', "f50d91e1cd0ca172686037ed6a3656161e4293f65ef11e501209869895e2dd06"],
		[1.0 / 60.0, null, '{"schema":"stormline-voyage-events/1","events":[{"kind":"scan_locked","time":["f64le","111111111111913f"],"label":"fixture","evidence":"scanned","event_id":null}]}', "a61d5969f7105235ea57a99524b6f2c6c892712ee7861a5ea7e591b52f89af5a"],
		[float(TIME_LIMIT), LAST_ID, '{"schema":"stormline-voyage-events/1","events":[{"kind":"scan_locked","time":["i64","9007199254740991"],"label":"fixture","evidence":"scanned","event_id":["i64","9223372036854775807"]}]}', "90b25438c4101a1ce33ca352434d3f4f36c08d100cc3f30d9cb45ed32beab0b8"],
		[_zero(true), _zero(true), '{"schema":"stormline-voyage-events/1","events":[{"kind":"scan_locked","time":["i64","0"],"label":"fixture","evidence":"scanned","event_id":["f64le","0000000000000080"]}]}', "37a7c386cf4b27537d3da4dbfb42c942943ff7bfe8de2fd0b435e95c8148554f"],
		[1.0, 1.0e100, '{"schema":"stormline-voyage-events/1","events":[{"kind":"scan_locked","time":["i64","1"],"label":"fixture","evidence":"scanned","event_id":["f64le","7dc39425ad49b254"]}]}', "14243a58158db6de2a1c13fc759fdc225110e57b705d40f9ef4024315308e78e"]]
	for fixture: Array in fixtures:
		var source: Array = [_event(fixture[0], fixture[1])]
		var before: PackedByteArray = var_to_bytes(source)
		var result: Dictionary = Review.replay(source)
		_check(result.status == "verified" and result.payload == fixture[2], "canonical fixture retains exact numeric tags, bits and field order")
		_check(result.fingerprint == fixture[3], "canonical fixture retains its fixed SHA-256")
		_check(result.events[0].keys() == ["kind", "time", "label", "evidence", "event_id"], "normalized public event fields keep their order")
		_check(var_to_bytes(source) == before, "normalization never changes caller-owned number representations")
	_check(Review.replay([_event(_zero(true), _zero(true))]) == Review.replay([_event(0, _zero(true))]),
		"timestamp signed zero normalizes while ID signed zero stays unchanged")


func _malformed_ledgers() -> void:
	var missing: Dictionary = _event(1)
	missing.erase("label")
	var extra: Dictionary = _event(1)
	extra.extra = true
	var scalar: Dictionary = _event(1)
	scalar.label = &"fixture"
	var label: Dictionary = _event(1)
	label.label = ""
	var wrong_kind: Dictionary = _event(1)
	wrong_kind.evidence = "phase"
	var oversized: Array = []
	for index: int in range(17):
		oversized.append(_event(index))
	var cases: Array = [[true, "ledger_type"], [oversized, "event_limit"],
		[[_event(0), null], "event_type"], [[_event(0), missing], "fields"],
		[[_event(0), extra], "fields"], [[_event(0), scalar], "scalar_type"],
		[[_event(0), label], "label_limit"], [[_event(0), wrong_kind], "kind_evidence"],
		[[_event(0), _event(false)], "time"], [[_event(0), _event(1, true)], "event_id"],
		[[_event(0), _event(1, null, "tug_collision")], "event_id"],
		[[_event(2), _event(1)], "chronology"],
		[[_event(0, null, "failed"), _event(1)], "chronology"],
		[[_event(1), _event(1)], "same_tick"],
		[[_event(1, 1, "tug_collision"), _event(1, 1, "cargo_collision")], "same_tick"],
		[[_event(1, null, "overload"), _event(1, null, "rated")], "same_tick"],
		[[_event(1, _zero(true)), _event(1, _zero(false), "tow_attached")], "same_tick"]]
	for row: Array in cases:
		var result: Dictionary = Review.replay(row[0])
		_check(result.status == "invalid" and result.reason == row[1], "malformed retained ledger keeps its specific rejection reason")
		_check(result.events.is_empty() and result.payload.is_empty() and result.fingerprint.is_empty(),
			"malformed retained ledger returns no normalized prefix or partial verification")
	var ordered: Array = [_event(1.25, 0.5), _event(1.25, 0.5, "tow_attached"),
		_event(1.25, 0.5, "tug_collision"), _event(1.25, 0.5, "overload"), _event(1.25, 0.5, "docked")]
	_check(Review.replay(ordered).status == "verified", "legal ordered same-tick evidence and terminal remain replayable")


func _copies_retention_and_reentry() -> void:
	var review := Review.new()
	var empty: PackedByteArray = var_to_bytes(review.view())
	var start: Dictionary = _snapshot()
	review.begin(start)
	start.hull = 1
	start.scanned = true
	var sample: Dictionary = _snapshot(0.25)
	sample.scanned = true
	sample.hull = 90
	review.observe(sample)
	sample.hull = 0
	var view: Dictionary = review.view()
	_check(view.hull_loss == 10.0 and view.counts == {"scan_locked": 1}, "begin and observe retain copies of scalar evidence")
	var before: PackedByteArray = var_to_bytes(view)
	view.events[0].label = "changed"
	view.counts.scan_locked = 99
	view.replay.events[0].time = 99
	_check(var_to_bytes(review.view()) == before, "view event, count and replay copies cannot mutate the observer")
	var ledger: Array = [_event(0.25)]
	var replayed: Dictionary = Review.replay(ledger)
	replayed.events[0].label = "changed"
	_check(ledger[0].label == "fixture", "replay results cannot mutate caller-owned ledger entries")
	review.begin(_snapshot())
	for index: int in range(1, 26):
		var collision: Dictionary = _snapshot(index)
		collision.merge({"event_id": index, "event_kind": "collision", "event": "船体碰撞：礁圈"}, true)
		review.observe(collision)
	view = review.view()
	_check(view.total_events == 25 and view.omitted_events == 9 and view.events.size() == 16,
		"retention keeps sixteen nodes with exact omission accounting")
	_check(view.events.map(func(item: Dictionary) -> Variant: return item.time) == [1, 2, 3, 4, 14, 15, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25],
		"retention keeps the first four and latest twelve in original order")
	_check(view.counts == {"tug_collision": 25} and not view.notification_gap and view.replay.status == "verified",
		"retained replay leaves total counts and observed notification continuity intact")
	var terminal: Dictionary = _snapshot(26)
	terminal.merge({"event_id": 30, "phase": "failed", "fail_reason": "fixture"}, true)
	review.observe(terminal)
	view = review.view()
	_check(view.finished and view.notification_gap and view.total_events == 26
		and view.events[-1].kind == "failed" and view.events[-1].label == "失败 · fixture",
		"terminal and integer notification gaps retain their original evidence")
	before = var_to_bytes(view)
	terminal.time = 27
	terminal.phase = "success"
	review.observe(terminal)
	_check(var_to_bytes(review.view()) == before, "later conflicting terminal cannot overwrite final evidence")
	review.clear()
	_check(var_to_bytes(review.view()) == empty, "clear restores the complete inactive public view")
	review.clear()
	_check(var_to_bytes(review.view()) == empty, "clear remains idempotent")
	review.begin(_snapshot())
	terminal.time = 0.5
	terminal.event_id = 1
	review.observe(terminal)
	_check(review.view().finished and not review.view().notification_gap and review.view().counts == {"docked": 1},
		"re-entry resets retained events, notification identity and terminal lock")
	review.begin({"contract_id": "", "time": 0})
	_check(var_to_bytes(review.view()) == empty, "invalid begin clears a completed review without retaining its identity")


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + message)
