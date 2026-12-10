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
	_stage51_text_boundaries()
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


func _stage51_text_boundaries() -> void:
	# Explicit independent oracles: forbidden singletons/range endpoints,
	# with permitted neighbours EMBEDDED so edge-whitespace rules stay separate.
	# Godot cannot materialize NUL through chr/decoding/index replacement;
	# assert that construction boundary and exercise its actual empty String.
	_check(String.chr(0).is_empty(), "Godot NUL construction yields an empty String, not an embedded character")
	var characters: Array = [
		[0x0001, false], [0x001f, false], [0x0020, true],
		[0x007e, true], [0x007f, false], [0x009f, false], [0x00a0, true],
		[0x00ac, true], [0x00ad, false], [0x00ae, true],
		[0x061b, true], [0x061c, false], [0x061d, true],
		[0x180d, true], [0x180e, false], [0x180f, true],
		[0x200a, true], [0x200b, false], [0x200f, false], [0x2010, true],
		[0x2027, true], [0x2028, false], [0x202e, false], [0x202f, true],
		[0x205f, true], [0x2060, false], [0x206f, false], [0x2070, true],
		[0xfefe, true], [0xfeff, false], [0xff00, true],
		[0xfff8, true], [0xfff9, false], [0xfffb, false], [0xfffc, true],
		[0x1f30a, true],
	]
	# label, raw Variant, identity accepted, event accepted, expected event output.
	var cases: Array = [
		["NUL construction boundary", String.chr(0), false, true, ""],
		["Chinese", "黑潮公开观测", true, true, "黑潮公开观测"],
		["leading space", " 航次", false, true, "航次"],
		["trailing space", "航次 ", false, true, "航次"],
		["both edges", " 航次 ", false, true, "航次"],
		["spaces only", "   ", false, true, ""],
		["control whitespace", "\t航次\n", false, false, ""],
		["trim at raw limit", " " + "潮".repeat(119), false, true, "潮".repeat(119)],
		["trim cannot rescue overflow", " " + "潮".repeat(120), false, false, ""],
	]
	for character: Array in characters:
		var code: int = int(character[0])
		var text: String = "A" + String.chr(code) + "Z"
		_check(text.length() == 3 and text.unicode_at(1) == code, "Unicode fixture U+%04X retains its codepoint" % code)
		cases.append(["U+%04X" % code, text, bool(character[1]), bool(character[1]), text])
	for boundary: Array in [[0, false, true], [1, true, true], [119, true, true], [120, true, true], [121, true, false], [127, true, false], [128, true, false], [129, false, false]]:
		var text: String = "潮".repeat(int(boundary[0]))
		cases.append(["length %d" % int(boundary[0]), text, bool(boundary[1]), bool(boundary[2]), text])
	for wrong_type: Variant in [null, true, false, 7, 7.0, &"voyage", NodePath("voyage"), [], {}, PackedStringArray(["voyage"]), Vector2.ONE]:
		cases.append(["Variant type %d" % typeof(wrong_type), wrong_type, false, false, ""])
	for entry: Array in cases:
		for field: String in ["expedition_token", "contract_id", "offer_id", "event"]:
			var accepted: bool = bool(entry[3] if field == "event" else entry[2])
			_stage51_text_case(field, entry[1], accepted, str(entry[4]), str(entry[0]) + " / " + field)


func _stage51_text_case(field: String, value: Variant, accepted: bool, event_output: String, context: String) -> void:
	var markers := Markers.new()
	var seed: Dictionary = {"expedition_token": "voyage", "contract_id": "black-tide", "offer_id": "black-tide-chart-safe",
		"phase": "approach", "time": 0.0, "position": Vector2.ZERO, "storm": 0.5, "wind": Vector2.ONE, "event": "公开事件"}
	_check(markers.begin(seed) and markers.record(seed, seed) == "recorded", context + " real collection starts")
	var current: Dictionary = seed.duplicate(true)
	current.time = 1.0
	current.position = Vector2(3, 4)
	_check(markers.record(current, current) == "recorded" and markers.view().trends[1].valid, context + " retains a measured trend before rejection")
	var retained: Dictionary = markers.view()
	current.time = 2.0
	current.position = Vector2(6, 8)
	var sample: Dictionary = current.duplicate(true)
	sample[field] = value
	var original: Dictionary = sample.duplicate(true)
	var normalized: Dictionary = Markers.normalize(sample)
	_check(not normalized.is_empty() == accepted, context + " explicit normalize oracle")
	if accepted:
		var expected: Dictionary = sample.duplicate(true)
		if field == "event":
			expected.event = event_output
		_check(normalized == expected, context + " exact accepted output, only event edges trimmed")
		_check(markers.begin(sample) and markers.record(sample, sample) == "recorded", context + " accepted begin and record")
		expected.erase("phase")
		expected.sequence = 1
		var projected: Dictionary = markers.view()
		_check(projected.records == [expected] and projected.count == 1 and projected.evicted == 0 and projected.trends[0].reason == "baseline", context + " exact record shape and fresh collection baseline")
	else:
		_check(not markers.begin(sample) and markers.view() == retained, context + " rejected begin preserves records/trends/counters/identity")
		_check(markers.record(sample, sample) == "rejected" and markers.view() == retained, context + " rejected pair preserves collection")
		_check(markers.record(sample, current) == "rejected" and markers.view() == retained, context + " rejected observation preserves collection")
		_check(markers.record(current, sample) == "rejected" and markers.view() == retained, context + " rejected current preserves collection")
		_check(markers.record(current, current) == "recorded", context + " original identity and clock still accept next observation")
		var continued: Dictionary = markers.view()
		_check(continued.count == 3 and continued.evicted == 0 and continued.records[2].sequence == 3 and continued.trends[2].valid and continued.trends[2].elapsed_s == 1.0 and continued.trends[2].displacement == Vector2(3, 4), context + " sequence and measured predecessor survive every rejection")
	_check(sample == original, context + " collection never mutates caller input")
	# The observer intentionally ignores event/storm/wind: its record contract
	# stays narrower than collection validation, in BOTH legacy and FIFO modes.
	for ordered: bool in [false, true]:
		var observer := Trends.new()
		var point: Dictionary = sample.duplicate(true)
		point.erase("phase")
		point.sequence = 2 if ordered else 1
		var point_before: Dictionary = point.duplicate(true)
		var observer_accepts: bool = accepted or field == "event"
		var prior: Dictionary = point.duplicate(true) if observer_accepts else seed.duplicate(true)
		prior.time = 0.0
		prior.position = Vector2.ZERO
		prior.sequence = 1
		var first: Array[Dictionary] = observer.observe([prior], true) if ordered else observer.observe([prior])
		_check(first[0].reason == "baseline" and observer.retained_count() == 1, context + " observer baseline / ordered=%s" % ordered)
		var result: Array[Dictionary] = observer.observe([point], true) if ordered else observer.observe([point])
		if observer_accepts:
			_check(result[0].valid and result[0].elapsed_s == 2.0 and result[0].displacement == Vector2(6, 8) and result[0].distance_m == 10.0 and result[0].speed_mps == 5.0, context + " observer accepts unchanged record contract")
			result[0].displacement = Vector2(999, 999)
			var next: Dictionary = point.duplicate(true)
			next.sequence = 3 if ordered else 1
			next.time = 3.0
			next.position = Vector2(9, 12)
			var advanced: Array[Dictionary] = observer.observe([next], true) if ordered else observer.observe([next])
			_check(advanced[0].valid and advanced[0].elapsed_s == 1.0 and advanced[0].displacement == Vector2(3, 4), context + " returned mutation cannot alter next comparison")
		else:
			_check(result[0].reason == "invalid_sample" and observer.retained_count() == 0, context + " invalid identity drops retained baseline")
			_stage46_neutral(result[0])
			var recovery: Dictionary = prior.duplicate(true)
			recovery.sequence = 3 if ordered else 1
			recovery.time = 3.0
			recovery.position = Vector2(3, 4)
			var fresh: Array[Dictionary] = observer.observe([recovery], true) if ordered else observer.observe([recovery])
			_check(fresh[0].reason == "baseline" and not fresh[0].valid and observer.retained_count() == 1, context + " recovery starts a fresh baseline")
			recovery.sequence = 4 if ordered else 1
			recovery.time = 5.0
			recovery.position = Vector2(6, 8)
			var recovered: Array[Dictionary] = observer.observe([recovery], true) if ordered else observer.observe([recovery])
			_check(recovered[0].valid and recovered[0].elapsed_s == 2.0 and recovered[0].displacement == Vector2(3, 4) and recovered[0].speed_mps == 2.5, context + " recovery measures only the fresh pair")
		_check(point == point_before and sample == original, context + " both observer modes preserve caller input")
