extends SceneTree
## Pure public-position fixtures; no simulation, disk or rendering.
const Trends = preload("res://src/storm_marker_trends.gd")
var checks: int = 0
var failures: int = 0


func _init() -> void:
	_lifecycle()
	_rejections()
	_ownership_and_replay()
	_multiple_markers()
	print("Stormline Stage 87 singleton storm trend: %d checks, %d failures; pure synthetic public records." % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL stage87: " + note)


func _point(sequence: int, time: float, position: Vector2) -> Dictionary:
	return {"sequence": sequence, "time": time, "position": position,
		"expedition_token": "stage87-voyage", "contract_id": "black-tide", "offer_id": "black-tide-survey-safe"}


func _neutral(trend: Dictionary, reason: String) -> void:
	_check(trend == {"sequence": trend.sequence, "valid": false, "reason": reason, "state": "neutral",
		"elapsed_s": 0.0, "displacement": Vector2.ZERO, "distance_m": 0.0,
		"bearing_valid": false, "bearing_degrees": 0.0, "speed_mps": 0.0,
		"reference_valid": false, "reference_sequence": 0, "radial_speed_mps": 0.0}, "exact neutral shape: " + reason)
	_check(Trends.describe(trend) == "趋势待观察", "neutral display: " + reason)


func _movement(trend: Dictionary, delta: Vector2, elapsed: float, bearing: float) -> void:
	_check(trend.valid and trend.reason == "observed", "new singleton produces observed movement")
	_check(trend.displacement == delta and trend.elapsed_s == elapsed, "immediately preceding accepted sample")
	_check(trend.distance_m == delta.length() and trend.speed_mps == delta.length() / elapsed, "independent distance and speed")
	_check(trend.bearing_valid == (delta != Vector2.ZERO) and is_equal_approx(trend.bearing_degrees, bearing), "north-zero clockwise bearing")
	_check(not trend.reference_valid and trend.reference_sequence == 0 and trend.radial_speed_mps == 0.0, "singleton does not invent a public reference")
	_check(trend.state == ("stationary" if delta.length() / elapsed <= 0.05 else "drifting"), "existing movement threshold")


func _lifecycle() -> void:
	var observer: RefCounted = Trends.new()
	var a: Dictionary = _point(1, 1, Vector2(-3, -4))
	var b: Dictionary = _point(2, 3, Vector2.ZERO)
	_neutral(observer.observe([a], true)[0], "baseline")
	_check(observer.retained_count() == 1, "first singleton retained")
	_movement(observer.observe([b], true)[0], Vector2(3, 4), 2.0, 143.130102)
	var retained: Dictionary = observer.get("_previous")
	var before: PackedByteArray = var_to_bytes(retained)
	for refresh: int in range(8):
		_neutral(observer.observe([b.duplicate(true)], true)[0], "duplicate")
		_check(is_same(observer.get("_previous"), retained), "exact duplicate does not replace owned history")
		_check(var_to_bytes(observer.get("_previous")) == before and observer.retained_count() == 1, "duplicate keeps sequence, position, identity and timestamp")
	_movement(observer.observe([_point(3, 4, Vector2(0, -2))], true)[0], Vector2(0, -2), 1.0, 0.0)
	_movement(observer.observe([_point(4, 6, Vector2(-4, -2))], true)[0], Vector2(-4, 0), 2.0, 270.0)
	_movement(observer.observe([_point(5, 8, Vector2(-4, -2))], true)[0], Vector2.ZERO, 2.0, 0.0)
	for speed: float in [0.0, 0.049, 0.05, 0.051]:
		observer.clear()
		observer.observe([_point(1, 0, Vector2.ZERO)], true)
		_movement(observer.observe([_point(2, 20, Vector2(speed * 20, 0))], true)[0], Vector2(speed * 20, 0), 20.0, 90.0 if speed > 0.0 else 0.0)


func _rejections() -> void:
	for case: Array in [[7, 9.0, Vector2.ONE, "time_regression"], [7, 11.0, Vector2.ONE, "invalid_sequence"],
			[8, 11.0, Vector2.ONE, "invalid_sequence"], [8, 10.0, Vector2.ONE, "conflicting_time"],
			[9, 10.0, Vector2.ONE, "conflicting_time"], [7, 10.0, Vector2.ZERO, "invalid_sequence"],
			[9, 10.0, Vector2.ZERO, "duplicate"], [8, 10.0, Vector2.ZERO, "duplicate"]]:
		var observer: RefCounted = Trends.new()
		observer.observe([_point(8, 10, Vector2.ZERO)], true)
		_neutral(observer.observe([_point(case[0], case[1], case[2])], true)[0], case[3])
		var recovered: Dictionary = observer.observe([_point(10, 12, Vector2(3, 4))], true)[0]
		if case[3] in ["invalid_sequence", "conflicting_time"]:
			_neutral(recovered, "baseline")
		else:
			_check(recovered.valid and recovered.elapsed_s == (3.0 if case[3] == "time_regression" else 2.0), "original rewind/duplicate recovery precedence")
	for field: String in ["sequence", "time", "position", "expedition_token", "contract_id", "offer_id"]:
		var values: Array = [null, true, [], {}, NAN, INF, -INF]
		if field == "sequence":
			values.append_array([0, -1, 2.0, "2"])
		elif field == "time":
			values.append_array([-1.0, 1.0e10, "2"])
		elif field == "position":
			values.append_array([Vector2(INF, 0), Vector2(0, NAN), Vector2(1.0e8, 0)])
		else:
			values.append_array(["", " padded", "x".repeat(129), "bad\nidentity"])
		for index: int in range(values.size() + 1):
			var observer: RefCounted = Trends.new()
			observer.observe([_point(1, 0, Vector2.ZERO)], true)
			var bad: Dictionary = _point(2, 1, Vector2.ONE)
			if index == values.size():
				bad.erase(field)
			else:
				bad[field] = values[index]
			_neutral(observer.observe([bad], true)[0], "invalid_sample")
			_check(observer.retained_count() == 0, "malformed singleton clears baseline: " + field)
			_neutral(observer.observe([_point(3, 2, Vector2.ONE)], true)[0], "baseline")
	for field: String in ["expedition_token", "contract_id", "offer_id"]:
		var observer: RefCounted = Trends.new()
		observer.observe([_point(1, 0, Vector2.ZERO)], true)
		var changed: Dictionary = _point(2, 1, Vector2(10, 10))
		changed[field] = "new-identity"
		_neutral(observer.observe([changed], true)[0], "baseline")
		var next: Dictionary = changed.duplicate(true)
		next.merge({"sequence": 3, "time": 3.0, "position": Vector2(13, 14)}, true)
		_movement(observer.observe([next], true)[0], Vector2(3, 4), 2.0, 143.130102)
		_neutral(observer.observe([_point(4, 4, Vector2.ZERO)], true)[0], "baseline")
	for absent: Variant in [[], null, false, {}, "missing"]:
		var observer: RefCounted = Trends.new()
		observer.observe([_point(1, 0, Vector2.ZERO)], true)
		_check(observer.observe(absent, true).is_empty() and observer.retained_count() == 0, "absent stream clears history")
		_neutral(observer.observe([_point(2, 1, Vector2.ONE)], true)[0], "baseline")
	var observer: RefCounted = Trends.new()
	observer.observe([_point(1, 0, Vector2.ZERO)], true)
	_neutral(observer.observe([_point(2, 1.0e-305, Vector2(1.0e7, 0))], true)[0], "unsafe_arithmetic")
	_check(observer.retained_count() == 0, "overflow speed drops unsafe baseline")


func _ownership_and_replay() -> void:
	var observer: RefCounted = Trends.new()
	var source: Array = [_point(1, 0, Vector2(-3, -4))]
	var first: Array[Dictionary] = observer.observe(source, true)
	source[0].position = Vector2(999, 999)
	source[0].expedition_token = "changed"
	source.clear()
	first[0].reason = "changed"
	first.clear()
	var b: Dictionary = _point(2, 2, Vector2.ZERO)
	var moved: Array[Dictionary] = observer.observe([b], true)
	_movement(moved[0], Vector2(3, 4), 2.0, 143.130102)
	var owned: Dictionary = moved[0].duplicate(true)
	var duplicate: Array[Dictionary] = observer.observe([b], true)
	duplicate[0].displacement = Vector2(INF, NAN)
	duplicate.clear()
	_check(moved[0] == owned, "later result mutation cannot change an earlier result")
	moved[0].state = "changed"
	b.position = Vector2(999, 999)
	_movement(observer.observe([_point(3, 3, Vector2(0, -2))], true)[0], Vector2(0, -2), 1.0, 0.0)
	# Different dictionary insertion order and refresh cadence, identical stream.
	for repeats: int in [0, 1, 5]:
		var left: RefCounted = Trends.new()
		var right: RefCounted = Trends.new()
		for tick: int in range(24):
			var point: Dictionary = _point(tick + 1, float(tick * 2), Vector2(tick * 3, tick * 4))
			var reversed: Dictionary = {}
			var keys: Array = point.keys()
			keys.reverse()
			for key: String in keys:
				reversed[key] = point[key]
			var actual: Array[Dictionary] = left.observe([point], true)
			_check(actual == right.observe([reversed], true), "dictionary order and duplicate refresh cadence do not affect output")
			if tick > 0:
				_movement(actual[0], Vector2(3, 4), 2.0, 143.130102)
			for refresh: int in range(repeats):
				_neutral(right.observe([reversed], true)[0], "duplicate")


func _multiple_markers() -> void:
	var observer: RefCounted = Trends.new()
	var rows: Array = []
	for index: int in range(25):
		rows.append(_point(index + 1, float(index * 2), Vector2(index * 3, index * 4)))
	var result: Array[Dictionary] = observer.observe(rows, true)
	_check(result.size() == 12 and result[0].sequence == 14 and observer.retained_count() == 12, "existing FIFO tail and retention bound")
	_neutral(result[0], "baseline")
	for index: int in range(1, 12):
		_check(result[index].valid and result[index].displacement == Vector2(3, 4) and result[index].speed_mps == 2.5, "multi-marker adjacent aggregation")
		_check(result[index].reference_sequence == (25 if index < 11 else 24) and result[index].state == ("approaching" if index < 11 else "receding"), "existing newest-other reference and radial classification")
	_check(observer.observe(rows, true) == result, "multi-row presentation replay remains stable")
	var continued: Dictionary = observer.observe([_point(26, 50, Vector2(75, 100))], true)[0]
	_movement(continued, Vector2(3, 4), 2.0, 143.130102)
	observer.clear()
	observer.observe([_point(1, 0, Vector2.ZERO), _point(2, 0, Vector2(10, 0))])
	var legacy: Array[Dictionary] = observer.observe([_point(1, 0, Vector2.ZERO), _point(2, 2, Vector2(8, 0))])
	_neutral(legacy[0], "duplicate")
	_check(legacy[1].valid and legacy[1].state == "approaching" and legacy[1].reference_sequence == 1, "legacy independently moving markers unchanged")
	var aliases: Array[Dictionary] = observer.observe([_point(1, 0, Vector2.ZERO), _point(1, 1, Vector2.ONE)], true)
	for trend: Dictionary in aliases:
		_neutral(trend, "duplicate_id")
	_check(observer.retained_count() == 0, "duplicate IDs drop every alias")
