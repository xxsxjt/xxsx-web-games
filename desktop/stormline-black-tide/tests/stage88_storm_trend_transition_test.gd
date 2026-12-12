extends SceneTree
## Independent transition tables over synthetic public records; no scene or disk.
const Trends = preload("res://src/storm_marker_trends.gd")
# Indexed by earlier/equal/later sequence, earlier/equal/later time, unmoved/moved.
# These literal expectations do not call the production classifier.
const REASONS: Array = [
	[["time_regression", "time_regression"], ["invalid_sequence", "invalid_sequence"], ["invalid_sequence", "invalid_sequence"]],
	[["time_regression", "time_regression"], ["duplicate", "conflicting_time"], ["invalid_sequence", "invalid_sequence"]],
	[["time_regression", "time_regression"], ["duplicate", "conflicting_time"], ["observed", "observed"]],
]
var checks: int = 0
var failures: int = 0


func _init() -> void:
	_transition_tables()
	_middle_gaps()
	_reference_and_commit_policies()
	_arithmetic_reference_eligibility()
	_identity_boundaries()
	_ownership_and_pruning()
	_legacy_markers()
	print("Stormline Stage 88 storm trend transitions: %d checks, %d failures; pure public-record fixtures." % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL stage88: " + note)


func _point(sequence: int, time: float, position: Vector2) -> Dictionary:
	return {"sequence": sequence, "time": time, "position": position,
		"expedition_token": "stage88-voyage", "contract_id": "black-tide", "offer_id": "black-tide-survey-safe"}


func _neutral(trend: Dictionary, sequence: int, reason: String, note: String) -> void:
	_check(trend == {"sequence": sequence, "valid": false, "reason": reason, "state": "neutral",
		"elapsed_s": 0.0, "displacement": Vector2.ZERO, "distance_m": 0.0,
		"bearing_valid": false, "bearing_degrees": 0.0, "speed_mps": 0.0,
		"reference_valid": false, "reference_sequence": 0, "radial_speed_mps": 0.0}, note + ": exact " + reason)


func _movement(trend: Dictionary, sequence: int, delta: Vector2, elapsed: float, note: String) -> void:
	_check(trend.sequence == sequence and trend.valid and trend.reason == "observed", note + ": observed identity")
	_check(trend.displacement == delta and trend.elapsed_s == elapsed, note + ": immediate predecessor displacement/time")


func _transition_tables() -> void:
	for replay: bool in [false, true]:
		for sequence_index: int in range(3):
			for time_index: int in range(3):
				for moved: bool in [false, true]:
					for changed_identity: bool in [false, true]:
						var observer: RefCounted = Trends.new()
						var first: Dictionary = _point(8, 10, Vector2.ZERO)
						var point: Dictionary = _point(7 + sequence_index, 9.0 + time_index, Vector2(3, 4) if moved else Vector2.ZERO)
						if changed_identity:
							point.expedition_token = "other-voyage"
						var expected: String = "baseline" if changed_identity else str(REASONS[sequence_index][time_index][int(moved)])
						var rows: Array = [first, point] if replay else [point]
						var note: String = "replay=%s sequence=%d time=%d moved=%s identity=%s" % [replay, sequence_index, time_index, moved, changed_identity]
						if replay and sequence_index == 1:
							# Equal IDs in one call precede even identity/time checks.
							expected = "duplicate_id"
						if not replay:
							_neutral(observer.observe([first], true)[0], 8, "baseline", note)
						var before: PackedByteArray = var_to_bytes(rows)
						var result: Array[Dictionary] = observer.observe(rows, true)
						_check(var_to_bytes(rows) == before and result.size() == rows.size(), note + ": input and row alignment")
						var trend: Dictionary = result.back()
						if expected == "observed":
							_movement(trend, int(point.sequence), point.position, 1.0, note)
						else:
							_neutral(trend, int(point.sequence), expected, note)
						if replay:
							_neutral(result[0], 8, "duplicate_id" if sequence_index == 1 else "baseline", note + ": first row")
							_check(observer.observe(rows, true) == result, note + ": exact multi-row replay")
						var cleared: bool = expected in ["invalid_sequence", "conflicting_time", "duplicate_id"]
						_check(observer.retained_count() == (0 if cleared else (2 if replay else 1)), note + ": commit/clear policy")
						var recovery: Dictionary = point.duplicate(true)
						recovery.merge({"sequence": 10, "time": 12.0, "position": point.position + Vector2(0, -2)}, true)
						var recovered: Dictionary = observer.observe([recovery], true)[0]
						if cleared:
							_neutral(recovered, 10, "baseline", note + ": rejection recovery")
						else:
							_movement(recovered, 10, Vector2(0, -2), 12.0 - float(point.time), note + ": retained/rewound recovery")
						var advance: Dictionary = recovery.duplicate(true)
						advance.merge({"sequence": 11, "time": 14.0, "position": recovery.position + Vector2(3, 4)}, true)
						_movement(observer.observe([advance], true)[0], 11, Vector2(3, 4), 2.0, note + ": recovery then accepted step")
	# Accepted equal-time higher sequence must itself become the predecessor.
	var observer: RefCounted = Trends.new()
	observer.observe([_point(8, 10, Vector2.ZERO)], true)
	_neutral(observer.observe([_point(9, 10, Vector2.ZERO)], true)[0], 9, "duplicate", "higher equal-time sequence")
	_neutral(observer.observe([_point(8, 12, Vector2.ONE)], true)[0], 8, "invalid_sequence", "duplicate committed sequence nine")
	_neutral(observer.observe([_point(10, 14, Vector2(3, 4))], true)[0], 10, "baseline", "invalid sequence cleared duplicate baseline")
	_movement(observer.observe([_point(11, 16, Vector2(6, 8))], true)[0], 11, Vector2(3, 4), 2.0, "duplicate sequence recovery")


func _middle_gaps() -> void:
	for aliases: bool in [false, true]:
		var observer: RefCounted = Trends.new()
		var bad: Dictionary = _point(2, 2, Vector2(100, 100))
		bad.time = "malformed"
		bad.expedition_token = "other-voyage"
		var rows: Array = [_point(1, 0, Vector2.ZERO), bad]
		if aliases:
			rows.append(_point(2, 3, Vector2.ONE))
		rows.append_array([_point(3, 4, Vector2(10, 0)), _point(4, 6, Vector2(13, 4))])
		var result: Array[Dictionary] = observer.observe(rows, true)
		_neutral(result[0], 1, "baseline", "middle gap start")
		_neutral(result[1], 2, "duplicate_id" if aliases else "invalid_sample", "malformation/identity precedence")
		if aliases:
			_neutral(result[2], 2, "duplicate_id", "valid alias also rejected")
		_neutral(result[-2], 3, "baseline", "middle gap breaks series")
		_movement(result[-1], 4, Vector2(3, 4), 2.0, "middle gap recovery")
		_check(result[-1].reference_sequence == 3 and result[-1].radial_speed_mps == 2.5, "gap reference resets independently")
		_check(observer.retained_count() == 2 and observer.observe(rows, true) == result, "only recovered suffix retained and replay stable")
		_movement(observer.observe([_point(5, 8, Vector2(13, 2))], true)[0], 5, Vector2(0, -2), 2.0, "middle gap next refresh")
	var observer: RefCounted = Trends.new()
	observer.observe([_point(1, 0, Vector2.ZERO)], true)
	var result: Array[Dictionary] = observer.observe([null, {}], true)
	_neutral(result[0], 0, "duplicate_id", "invalid IDs still count before normalization")
	_neutral(result[1], 0, "duplicate_id", "both invalid-ID aliases")
	_neutral(observer.observe([_point(2, 2, Vector2.ONE)], true)[0], 2, "baseline", "invalid-ID gap recovery")


func _reference_and_commit_policies() -> void:
	# The last row would be the newest OTHER reference for sequence four unless
	# filtered. Rewind still commits it in the result pass; conflict/order clears.
	var cases: Array = [
		[3, 9.0, Vector2(100, 0), "time_regression", false, 1, 1.0],
		[3, 11.0, Vector2(100, 0), "invalid_sequence", false, 1, 1.0],
		[3, 10.0, Vector2(100, 0), "invalid_sequence", false, 1, 1.0],
		[5, 10.0, Vector2(100, 0), "conflicting_time", false, 1, 1.0],
		[5, 10.0, Vector2(10, 0), "duplicate", false, 5, -1.0],
		[5, 11.0, Vector2(100, 0), "baseline", true, 1, 1.0],
	]
	for fixture: Array in cases:
		var observer: RefCounted = Trends.new()
		var last: Dictionary = _point(int(fixture[0]), float(fixture[1]), fixture[2])
		if bool(fixture[4]):
			last.expedition_token = "other-voyage"
		var reason: String = str(fixture[3])
		var rows: Array = [_point(1, 0, Vector2.ZERO), _point(4, 10, Vector2(10, 0)), last]
		var result: Array[Dictionary] = observer.observe(rows, true)
		_neutral(result[0], 1, "baseline", reason + ": reference start")
		_movement(result[1], 4, Vector2(10, 0), 10.0, reason + ": measured target")
		_check(result[1].reference_valid and result[1].reference_sequence == int(fixture[5]) and result[1].radial_speed_mps == float(fixture[6]), reason + ": independent reference filtering")
		_check(result[1].state == ("approaching" if reason == "duplicate" else "receding"), reason + ": reference direction")
		_neutral(result[2], int(last.sequence), reason, reason + ": terminal row")
		var recovery: Dictionary = last.duplicate(true)
		recovery.merge({"sequence": 6, "time": 13.0, "position": last.position + Vector2(3, 4)}, true)
		var recovered: Dictionary = observer.observe([recovery], true)[0]
		if reason in ["invalid_sequence", "conflicting_time"]:
			_neutral(recovered, 6, "baseline", reason + ": clears result predecessor")
		else:
			_movement(recovered, 6, Vector2(3, 4), 13.0 - float(last.time), reason + ": commits result predecessor")
		var next: Dictionary = recovery.duplicate(true)
		next.merge({"sequence": 7, "time": 15.0, "position": recovery.position + Vector2(3, 4)}, true)
		_movement(observer.observe([next], true)[0], 7, Vector2(3, 4), 2.0, reason + ": next accepted step")


func _arithmetic_reference_eligibility() -> void:
	# Marker two is eligible in the reference prepass even though its own later
	# comparison overflows. Moving arithmetic into that pass changes row one.
	var observer: RefCounted = Trends.new()
	observer.observe([_point(1, 0, Vector2.ZERO), _point(2, 0, Vector2(1.0e7, 0))])
	var result: Array[Dictionary] = observer.observe([_point(1, 1, Vector2(1, 0)), _point(2, 1.0e-305, Vector2.ZERO)])
	_movement(result[0], 1, Vector2(1, 0), 1.0, "arithmetic-independent reference eligibility")
	_check(result[0].reference_valid and result[0].reference_sequence == 2 and result[0].radial_speed_mps == 1.0, "unsafe candidate remains reference until arithmetic runs")
	_neutral(result[1], 2, "unsafe_arithmetic", "eligible candidate comparison overflow")
	result = observer.observe([_point(1, 2, Vector2(2, 0)), _point(2, 2, Vector2(3, 4))])
	_movement(result[0], 1, Vector2(1, 0), 1.0, "other legacy marker retained after unsafe peer")
	_neutral(result[1], 2, "baseline", "unsafe marker must restart")
	_movement(observer.observe([_point(2, 4, Vector2(6, 8))])[0], 2, Vector2(3, 4), 2.0, "unsafe marker recovery")


func _identity_boundaries() -> void:
	for field: String in ["expedition_token", "contract_id", "offer_id"]:
		var observer: RefCounted = Trends.new()
		observer.observe([_point(8, 10, Vector2.ZERO)], true)
		var changed: Dictionary = _point(7, 9, Vector2(10, 0))
		changed[field] = "other-identity"
		_neutral(observer.observe([changed], true)[0], 7, "baseline", field + ": identity precedes time/sequence")
		var next: Dictionary = changed.duplicate(true)
		next.merge({"sequence": 8, "time": 11.0, "position": Vector2(13, 4)}, true)
		_movement(observer.observe([next], true)[0], 8, Vector2(3, 4), 2.0, field + ": independent new identity")
		_neutral(observer.observe([_point(9, 12, Vector2.ZERO)], true)[0], 9, "baseline", field + ": old identity reappears")
		_movement(observer.observe([_point(10, 14, Vector2(3, 4))], true)[0], 10, Vector2(3, 4), 2.0, field + ": old identity restarts")


func _ownership_and_pruning() -> void:
	var observer: RefCounted = Trends.new()
	var first: Dictionary = _point(1, 0, Vector2(-3, -4))
	var current: Dictionary = _point(2, 2, Vector2.ZERO)
	_neutral(observer.observe([first], true)[0], 1, "baseline", "ownership start")
	var result: Array[Dictionary] = observer.observe([current], true)
	_movement(result[0], 2, Vector2(3, 4), 2.0, "ownership accepted step")
	var saved_result: Dictionary = result[0].duplicate(true)
	var retained: Dictionary = observer.get("_previous")
	var retained_point: Dictionary = retained[2]
	var retained_identity: Array = retained_point.identity
	var before: PackedByteArray = var_to_bytes(retained)
	# Equal normalized values, reordered raw keys, integer time and ignored data.
	var reordered: Dictionary = {"offer_id": current.offer_id, "contract_id": current.contract_id,
		"expedition_token": current.expedition_token, "position": Vector2.ZERO, "time": 2, "sequence": 2, "ignored": {"nested": [1]}}
	var raw_before: PackedByteArray = var_to_bytes(reordered)
	var duplicate: Array[Dictionary] = observer.observe([reordered], true)
	var another: Array[Dictionary] = observer.observe([current], true)
	_neutral(duplicate[0], 2, "duplicate", "normalized singleton duplicate")
	_neutral(another[0], 2, "duplicate", "independent repeated neutral")
	_check(is_same(observer.get("_previous"), retained) and is_same(retained[2], retained_point) and is_same(retained[2].identity, retained_identity), "exact singleton refresh retains owned dictionary and nested instances")
	_check(var_to_bytes(retained) == before and var_to_bytes(reordered) == raw_before, "duplicate leaves input and full retained bytes unchanged")
	_check(not is_same(duplicate, another) and not is_same(duplicate[0], another[0]), "neutral results independently owned")
	duplicate[0].reason = "caller mutation"
	duplicate[0].displacement = Vector2(INF, NAN)
	duplicate.clear()
	_neutral(another[0], 2, "duplicate", "peer neutral survives mutation")
	_check(result[0] == saved_result and var_to_bytes(retained) == before, "neutral mutation leaves measured result/history unchanged")
	result[0].elapsed_s = -1.0
	first.position = Vector2(999, 999)
	current.position = Vector2(-999, -999)
	current.expedition_token = "caller mutation"
	reordered.ignored.nested.clear()
	_movement(observer.observe([_point(3, 4, Vector2(3, 4))], true)[0], 3, Vector2(3, 4), 2.0, "source/result mutations cannot alter accepted baseline")
	_check(var_to_bytes(retained) == before, "frozen prior dictionary survives subsequent commit")
	observer.clear()
	var rows: Array = [_point(1, 0, Vector2.ZERO), _point(2, 2, Vector2(3, 4)), _point(3, 4, Vector2(6, 8))]
	var replay: Array[Dictionary] = observer.observe(rows, true)
	_movement(replay[2], 3, Vector2(3, 4), 2.0, "multi-row before pruning")
	retained = observer.get("_previous")
	before = var_to_bytes(retained)
	_neutral(observer.observe([rows[2]], true)[0], 3, "duplicate", "multi-row to equal singleton")
	_check(observer.retained_count() == 1 and not is_same(observer.get("_previous"), retained), "multi-row to singleton must commit FIFO pruning")
	_check(retained.size() == 3 and var_to_bytes(retained) == before, "pruning does not mutate previously owned dictionary")
	_movement(observer.observe([_point(4, 6, Vector2(9, 12))], true)[0], 4, Vector2(3, 4), 2.0, "pruned singleton continues from tail")
	_check(observer.observe([], true).is_empty() and observer.retained_count() == 0, "disappearance clears retained baseline")
	_neutral(observer.observe([_point(5, 8, Vector2.ZERO)], true)[0], 5, "baseline", "reappeared singleton baseline")
	_movement(observer.observe([_point(6, 10, Vector2(3, 4))], true)[0], 6, Vector2(3, 4), 2.0, "reappeared singleton recovery")


func _legacy_markers() -> void:
	var observer: RefCounted = Trends.new()
	observer.observe([_point(1, 10, Vector2.ZERO), _point(2, 10, Vector2(20, 0))])
	var result: Array[Dictionary] = observer.observe([_point(2, 12, Vector2(17, 4)), _point(1, 10, Vector2.ZERO)])
	_movement(result[0], 2, Vector2(-3, 4), 2.0, "legacy reordered independently moving marker")
	_check(result[0].reference_valid and result[0].reference_sequence == 1, "legacy newest OTHER same-voyage reference")
	_neutral(result[1], 1, "duplicate", "legacy stationary peer")
	result = observer.observe([_point(1, 12, Vector2(3, 4)), _point(2, 14, Vector2(17, 2))])
	_movement(result[0], 1, Vector2(3, 4), 2.0, "legacy duplicate retains its own predecessor")
	_movement(result[1], 2, Vector2(0, -2), 2.0, "legacy other marker advances independently")
	_movement(observer.observe([_point(2, 16, Vector2(17, 0))])[0], 2, Vector2(0, -2), 2.0, "legacy disappearance prunes peer")
	_neutral(observer.observe([_point(1, 14, Vector2(6, 8))])[0], 1, "baseline", "legacy disappeared peer cannot bridge")
	var changed: Dictionary = _point(1, 1, Vector2(10, 0))
	changed.expedition_token = "other-voyage"
	_neutral(observer.observe([changed])[0], 1, "baseline", "legacy changed identity precedes rewind")
	changed = changed.duplicate(true)
	changed.merge({"time": 3.0, "position": Vector2(13, 4)}, true)
	_movement(observer.observe([changed])[0], 1, Vector2(3, 4), 2.0, "legacy same sequence remains stable identity key")
