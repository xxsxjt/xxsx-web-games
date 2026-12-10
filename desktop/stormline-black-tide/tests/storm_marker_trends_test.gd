extends SceneTree
## Public-projection inputs; modified positions are explicitly synthetic updates.
const Trends = preload("res://src/storm_marker_trends.gd")
const Markers = preload("res://src/observed_storm_markers.gd")
var checks := 0
var failures := 0


func _init() -> void:
	var observer := Trends.new()
	var baseline: Dictionary = _point(1, 0.0, Vector2(-3, -4))
	var original: Dictionary = baseline.duplicate(true)
	var first: Dictionary = observer.observe([baseline])[0]
	_check(not first.valid and first.reason == "baseline" and first.displacement == Vector2.ZERO, "first observation is a neutral baseline")
	baseline.position = Vector2(999, 999)
	first.state = "corrupted"
	var moved: Dictionary = observer.observe([_point(1, 2.0, Vector2.ZERO)])[0]
	_check(moved.valid and moved.elapsed_s == 2.0 and moved.displacement == Vector2(3, 4), "correct previous/current pair survives input and output mutation")
	_check(moved.distance_m == 5.0 and moved.speed_mps == 2.5 and moved.state == "drifting", "3-4-5 displacement and speed; no invented reference")
	_check(moved.bearing_valid and is_equal_approx(moved.bearing_degrees, 143.130102), "north-zero clockwise southeast bearing")
	_check(not moved.reference_valid and original.position == Vector2(-3, -4), "negative coordinates and absent reference preserved")
	var third: Dictionary = observer.observe([_point(1, 3.0, Vector2(0, -2))])[0]
	_check(third.displacement == Vector2(0, -2) and third.speed_mps == 2.0, "third sample compares to second, never original baseline")
	for case: Array in [[Vector2.UP, 0.0], [Vector2.RIGHT, 90.0], [Vector2.DOWN, 180.0], [Vector2.LEFT, 270.0]]:
		observer.clear()
		observer.observe([_point(1, 0.0, Vector2.ZERO)])
		var compass: Dictionary = observer.observe([_point(1, 1.0, case[0])])[0]
		_check(compass.bearing_degrees == case[1] and compass.bearing_valid, "four cardinal bearings")
	for case: Array in [[Vector2(9, 0), "approaching"], [Vector2(11, 0), "receding"], [Vector2(0, 10), "drifting"], [Vector2(10, 0), "stationary"]]:
		observer.clear()
		observer.observe([_point(1, 0.0, Vector2.ZERO), _point(2, 0.0, Vector2(10, 0))])
		var radial: Dictionary = observer.observe([_point(1, 0.0, Vector2.ZERO), _point(2, 2.0, case[0])])[1]
		_check(radial.valid and radial.state == case[1] and radial.reference_sequence == 1, "classification relative only to other public point: " + case[1])
		_check(radial.reference_valid and Trends.describe(radial).length() <= 60, "bounded readable public reference context")
		if case[1] == "stationary":
			_check(radial.distance_m == 0.0 and radial.speed_mps == 0.0 and not radial.bearing_valid, "zero distance has valid interval but no bearing")
	for distance: float in [0.049, 0.05, 0.051]:
		observer.clear()
		observer.observe([_point(1, 0.0, Vector2.ZERO)])
		var threshold: Dictionary = observer.observe([_point(1, 20.0, Vector2(distance * 20.0, 0))])[0]
		_check(threshold.state == ("stationary" if distance <= 0.05 else "drifting"), "stationary threshold is inclusive")
	for distance: float in [0.049, 0.05, 0.051, -0.049, -0.05, -0.051]:
		observer.clear()
		observer.observe([_point(1, 0.0, Vector2.ZERO), _point(2, 0.0, Vector2(10, 0))])
		# Finite Vector2 uses engine precision; a 20-second interval provides exact .05 boundary.
		var end: Vector2 = Vector2(10 + distance * 20.0, 0)
		var radial: Dictionary = observer.observe([_point(1, 0.0, Vector2.ZERO), _point(2, 20.0, end)])[1]
		_check(radial.state == ("stationary" if absf(distance) <= 0.05 else ("approaching" if distance < 0.0 else "receding")), "signed radial threshold boundary")
	observer.clear()
	observer.observe([_point(1, 5.0, Vector2.ZERO), _point(2, 5.0, Vector2.ZERO)])
	var duplicate: Array[Dictionary] = observer.observe([_point(1, 5.0, Vector2.ZERO), _point(2, 6.0, Vector2.ONE)])
	_check(not duplicate[0].valid and duplicate[0].reason == "duplicate" and duplicate[1].valid, "duplicate time is neutral and cannot invalidate another ID")
	var conflict: Dictionary = observer.observe([_point(1, 5.0, Vector2.ONE)])[0]
	_check(not conflict.valid and conflict.reason == "conflicting_time" and observer.retained_count() == 0, "changed position at zero interval drops affected baseline")
	_check(observer.observe([_point(1, 6.0, Vector2.ONE)])[0].reason == "baseline", "conflict recovery cannot bridge unsafe sample")
	var rewind: Dictionary = observer.observe([_point(1, 1.0, Vector2.ZERO)])[0]
	_check(not rewind.valid and rewind.reason == "time_regression", "negative interval resets to current valid baseline")
	_check(observer.observe([_point(1, 2.0, Vector2.ONE)])[0].elapsed_s == 1.0, "post-rewind interval begins at rewound point")
	for field: String in ["expedition_token", "contract_id", "offer_id"]:
		observer.clear()
		observer.observe([_point(1, 0.0, Vector2.ZERO), _point(2, 0.0, Vector2.ZERO)])
		var changed: Dictionary = _point(1, 1.0, Vector2.ONE)
		changed[field] = "different"
		var isolated: Array[Dictionary] = observer.observe([changed, _point(2, 1.0, Vector2.ONE)])
		_check(not isolated[0].valid and isolated[0].reason == "baseline" and isolated[1].valid, "observation identity resets only affected ID: " + field)
	observer.observe([])
	_check(observer.retained_count() == 0 and observer.observe([_point(1, 2.0, Vector2.ONE)])[0].reason == "baseline", "disappearance/reappearance never bridges history")
	_bad_samples(observer)
	_bounds_and_replay(observer)
	_stage46_transitions_and_references()
	_stage46_invalid_reference_fallback()
	_stage47_boundary_recovery()
	print("Stormline storm marker trends: %d checks, %d failures; public records and identified synthetic updates; no app or human play." % [checks, failures])
	quit(0 if failures == 0 else 1)


func _bad_samples(observer: RefCounted) -> void:
	for field: String in ["sequence", "expedition_token", "contract_id", "offer_id", "time", "position"]:
		var missing: Dictionary = _point(1, 1.0, Vector2.ONE)
		missing.erase(field)
		_bad(observer, missing, "missing " + field)
	for field: String in ["sequence", "time", "position", "expedition_token", "contract_id", "offer_id"]:
		for value: Variant in [null, true, "", "x".repeat(129), [], {}, NAN, INF, -INF]:
			var bad: Dictionary = _point(1, 1.0, Vector2.ONE)
			bad[field] = value
			_bad(observer, bad, "malformed " + field)
	for value: Variant in [Vector2(NAN, 0), Vector2(0, INF), Vector2(-INF, 0), Vector2(1.0e8, 0)]:
		var bad: Dictionary = _point(1, 1.0, Vector2.ONE)
		bad.position = value
		_bad(observer, bad, "unsafe coordinates")
	for time: float in [-1.0, 1.0e10]:
		var bad: Dictionary = _point(1, 1.0, Vector2.ONE)
		bad.time = time
		_bad(observer, bad, "unsafe time")
	for raw: Variant in [null, false, [], "not a record", 42]:
		_bad(observer, raw, "non-dictionary record")
	for id: Variant in [0, -1, 1.0, "1"]:
		var bad: Dictionary = _point(1, 1.0, Vector2.ONE)
		bad.sequence = id
		_bad(observer, bad, "nonpositive or noninteger marker ID")
	observer.clear()
	observer.observe([_point(1, 0.0, Vector2.ZERO)])
	var duplicate: Array[Dictionary] = observer.observe([_point(1, 1.0, Vector2.ONE), _point(1, 2.0, Vector2.ONE), _point(2, 1.0, Vector2.ZERO)])
	_check(duplicate[0].reason == "duplicate_id" and duplicate[1].reason == "duplicate_id" and observer.retained_count() == 1, "duplicate IDs invalidate all aliases deterministically")
	observer.clear()
	observer.observe([_point(1, 0.0, Vector2.ZERO)])
	var tiny: Dictionary = observer.observe([_point(1, 1.0e-310, Vector2(1.0e7, 0))])[0]
	_check(not tiny.valid and tiny.speed_mps == 0.0 and is_finite(tiny.speed_mps), "overflow interval produces finite neutral output")


func _bad(observer: RefCounted, bad: Variant, context: String) -> void:
	observer.clear()
	observer.observe([_point(1, 0.0, Vector2.ZERO), _point(2, 0.0, Vector2.ZERO)])
	var result: Array[Dictionary] = observer.observe([bad, _point(2, 1.0, Vector2.ONE)])
	_check(not result[0].valid and result[0].state == "neutral" and result[1].valid, context + " remains isolated")
	_check(observer.retained_count() == 1 and result[0].speed_mps == 0.0 and not result[0].bearing_valid, context + " cannot retain stale numbers")
	_check(observer.observe([_point(1, 2.0, Vector2.ONE)])[0].reason == "baseline", context + " recovers with a baseline")


func _bounds_and_replay(observer: RefCounted) -> void:
	observer.clear()
	var records: Array = []
	for id in range(1, 26):
		records.append(_point(id, float(id), Vector2(id, -id)))
	var bounded: Array[Dictionary] = observer.observe(records)
	_check(bounded.size() == 12 and bounded[0].sequence == 14 and observer.retained_count() == 12, "oversized input deterministically keeps newest twelve rows")
	_check(observer.observe([records[0]])[0].reason == "baseline", "evicted ID cannot resurrect")
	var replay := Trends.new()
	observer.clear()
	for tick in range(64):
		var sample: Array = [_point(8, float(tick), Vector2(-tick, tick)), _point(3, float(tick), Vector2(tick, -tick))]
		var before: Array = sample.duplicate(true)
		var result: Array[Dictionary] = observer.observe(sample)
		_check(result == replay.observe(sample), "deterministic replay")
		_check(result[0].sequence == 8 and result[1].sequence == 3 and sample == before, "caller ordering and input immutability")
		result[0].displacement = Vector2(999, 999)
		result.clear()
		_check(observer.retained_count() == 2, "returned arrays/dictionaries cannot mutate retention")
	observer.clear()
	_check(observer.retained_count() == 0, "clear removes every baseline")


func _point(id: int, time: float, position: Vector2) -> Dictionary:
	# Exercise the REAL Stage 44 whitelist, recording and public projection.
	var markers := Markers.new()
	var public := {"expedition_token": "voyage", "contract_id": "black-tide", "offer_id": "black-tide-chart-safe",
		"phase": "approach", "time": time, "position": position, "storm": 0.5, "wind": Vector2(0, 6), "event": "",
		"cargo_position": Vector2(999, 999), "private_storms": [{"secret": true}]}
	# Malformed numeric fixtures are applied after a valid real projection.
	if not is_finite(time) or time < 0.0 or time > 1.0e9:
		public.time = 0.0
	markers.begin(Markers.sample(public))
	markers.record(Markers.sample(public), Markers.sample(public))
	var point: Dictionary = markers.view().records[0]
	point.sequence = id
	point.time = time
	return point


func _stage46_transitions_and_references() -> void:
	var observer := Trends.new()
	var point: Dictionary = _point(7, 10.25, Vector2(4, -5))
	_check(observer.observe([point])[0].reason == "baseline" and observer.retained_count() == 1, "stage46 retains first valid snapshot")
	_check(observer.observe([point])[0].reason == "duplicate", "refresh cannot manufacture a positive interval")
	var update: Dictionary = observer.observe([_point(7, 12.75, Vector2(-2, 3))])[0]
	_check(update.valid and update.elapsed_s == 2.5 and update.displacement == Vector2(-6, 8), "fractional interval and signed east/south displacement use retained snapshot")
	_check(update.distance_m == 10.0 and update.speed_mps == 4.0 and is_equal_approx(update.bearing_degrees, 216.869898), "independent 6-8-10 movement oracle")
	var third: Dictionary = observer.observe([_point(7, 13.0, Vector2(-2, 2))])[0]
	_check(third.valid and third.elapsed_s == 0.25 and third.speed_mps == 4.0 and third.bearing_degrees == 0.0, "replacement occurs after second comparison")
	for interval: float in [0.0, -1.0, NAN, INF]:
		var previous: Dictionary = Trends._normalize(_point(1, 0.0, Vector2.ZERO))
		var current: Dictionary = previous.duplicate(true)
		current.time = interval
		var invalid: Dictionary = Trends._compare(previous, current, [], {})
		_check(invalid.reason == "invalid_interval", "comparison boundary rejects nonpositive/nonfinite interval")
		_stage46_neutral(invalid)
	observer.clear()
	observer.observe([_point(1, 0.0, Vector2.ZERO)])
	var overflow: Dictionary = observer.observe([_point(1, 1.0e-310, Vector2(1.0e7, 0))])[0]
	_stage46_neutral(overflow)
	_check(observer.retained_count() == 0 and observer.observe([_point(1, 2.0, Vector2.ONE)])[0].reason == "baseline", "unsafe arithmetic cannot seed the next comparison")
	# References are selected by timestamp, then sequence, independent of order.
	for reverse_order: bool in [false, true]:
		observer.clear()
		observer.observe([_point(1, 1.0, Vector2(10, 0))])
		var foreign: Dictionary = _point(6, 100.0, Vector2(999, 0))
		foreign.offer_id = "other-offer"
		var batch: Array = [_point(2, 9.0, Vector2(20, 0)), _point(1, 3.0, Vector2(8, 0)), _point(3, 9.0, Vector2.ZERO), _point(4, 8.0, Vector2(30, 0)), foreign]
		if reverse_order:
			batch.reverse()
		var trends: Array[Dictionary] = observer.observe(batch)
		var radial: Dictionary = trends[3 if reverse_order else 1]
		_check(radial.valid and radial.reference_sequence == 3 and radial.radial_speed_mps == -1.0 and radial.state == "approaching", "newest other marker with matching identity; timestamp/sequence tie breaker")
	for invalid_reference: String in ["conflict", "regression", "duplicate_id"]:
		observer.clear()
		observer.observe([_point(1, 1.0, Vector2(10, 0)), _point(3, 9.0, Vector2(20, 0))])
		var bad: Dictionary = _point(3, 9.0 if invalid_reference == "conflict" else 8.0, Vector2(30, 0))
		var batch: Array = [_point(1, 3.0, Vector2(8, 0)), _point(2, 2.0, Vector2.ZERO), bad]
		if invalid_reference == "duplicate_id":
			batch.append(bad.duplicate(true))
		var radial: Dictionary = observer.observe(batch)[0]
		_check(radial.valid and radial.reference_sequence == 2 and radial.state == "approaching", "invalid reference is excluded: " + invalid_reference)


func _stage46_neutral(value: Dictionary) -> void:
	_check(not value.valid and value.state == "neutral" and not value.bearing_valid and not value.reference_valid, "invalid result exposes no measured direction/reference")
	_check(value.displacement == Vector2.ZERO and value.reference_sequence == 0, "invalid displacement/reference placeholders are zero")
	for field: String in ["elapsed_s", "distance_m", "speed_mps", "bearing_degrees", "radial_speed_mps"]:
		_check(is_finite(float(value[field])) and float(value[field]) == 0.0, "finite zero invalid placeholder: " + field)


func _stage46_invalid_reference_fallback() -> void:
	for invalid_field: String in ["time", "position", "offer_id"]:
		var observer := Trends.new()
		observer.observe([_point(1, 1.0, Vector2(10, 0))])
		var reference: Dictionary = _point(3, 100.0, Vector2(20, 0))
		match invalid_field:
			"time": reference.time = NAN
			"position": reference.position = Vector2(INF, 0)
			"offer_id": reference.offer_id = ""
		var batch: Array = [_point(1, 3.0, Vector2(8, 0)), _point(2, 2.0, Vector2.ZERO), reference]
		var before: Array = batch.duplicate(true)
		var result: Array[Dictionary] = observer.observe(batch)
		_check(result[0].valid and result[0].reference_sequence == 2 and result[0].radial_speed_mps == -1.0, "malformed newest reference falls back to valid public reference: " + invalid_field)
		_stage46_neutral(result[2])
		_check(result[2].reason == "invalid_sample" and observer.retained_count() == 2, "invalid reference does not retain a baseline: " + invalid_field)
		_check(batch[0] == before[0] and batch[1] == before[1], "reference rejection leaves valid caller samples unchanged")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)


func _stage47_boundary_recovery() -> void:
	var observer := Trends.new()
	var markers := Markers.new()
	var sample: Dictionary = {"expedition_token": "voyage", "contract_id": "black-tide", "offer_id": "black-tide-chart-safe", "phase": "approach", "time": 1.0, "position": Vector2.ZERO, "storm": 0.5, "wind": Vector2.ONE, "event": ""}
	_check(markers.begin(sample) and markers.record(sample, sample) == "recorded", "stage47 establishes real collection baseline")
	var retained: Dictionary = markers.view()
	for field: String in Markers.FIELDS:
		for raw: Variant in [null, true, [], {}, NAN, INF, -INF]:
			var malformed: Dictionary = sample.duplicate(true)
			malformed[field] = raw
			_check(Markers.normalize(malformed).is_empty(), "malformed marker field rejected without coercion: " + field)
			_check(markers.record(malformed, sample) == "rejected", "malformed observation rejected at collection boundary: " + field)
			_check(markers.record(sample, malformed) == "rejected", "malformed current snapshot rejected at collection boundary: " + field)
			_check(not markers.begin(malformed), "failed begin cannot change identity: " + field)
			_check(markers.view() == retained, "rejected marker field preserves records, trends and FIFO sequence: " + field)
	for raw: Variant in [null, true, 42, "records", [], {}, PackedStringArray(["record"])]:
		observer.observe([_point(1, 0.0, Vector2.ZERO)])
		_check(observer.observe(raw).is_empty() and observer.retained_count() == 0, "empty or invalid container clears disappeared observation baseline")
		var baseline: Dictionary = observer.observe([_point(1, 5.0, Vector2.ONE)])[0]
		_check(baseline.reason == "baseline", "reappearance after invalid container cannot bridge history")
		_stage46_neutral(baseline)
		_check(Markers.sample(raw).is_empty() and Markers.normalize(raw).is_empty(), "invalid public sample container stays empty")
		_check(not markers.begin(raw) and markers.record(raw, sample) == "rejected" and markers.record(sample, raw) == "rejected", "invalid collection containers reject all mutation boundaries")
		_check(markers.view() == retained, "invalid container cannot reset an active collection")
	# Each public identity component independently prevents carrying old movement.
	for field: String in ["expedition_token", "contract_id", "offer_id"]:
		observer.clear()
		observer.observe([_point(1, 0.0, Vector2.ZERO)])
		var changed: Dictionary = _point(1, 1.0, Vector2.ONE)
		changed[field] = "new-identity"
		var baseline: Dictionary = observer.observe([changed])[0]
		_check(baseline.reason == "baseline", "identity change is neutral: " + field)
		_stage46_neutral(baseline)
		changed.time = 3.0
		changed.position = Vector2(4, 5)
		var moved: Dictionary = observer.observe([changed])[0]
		_check(moved.valid and moved.displacement == Vector2(3, 4) and moved.speed_mps == 2.5, "identity recovery uses only new baseline: " + field)
		changed.position = Vector2(999, 999)
		moved.displacement = Vector2(INF, NAN)
		observer.clear()
		_check(observer.retained_count() == 0 and observer.observe([_point(1, 8.0, Vector2.ZERO)])[0].reason == "baseline", "clear drops mutated output and all prior identities")
