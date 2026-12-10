extends "res://tests/voyage_reference_test.gd"
## Pure transaction fixtures; the complete original reference suite runs below.


func _init() -> void:
	_atomic_ordering()
	_rejected_requests()
	_missing_measurement()
	_promotion_rollback()
	_reset_and_determinism()
	print("Stormline Stage57 terminal capture additions: %d checks, %d failures." % [checks, failures])
	super._init()


func _ready_reference() -> RefCounted:
	var ref := Reference.new()
	_check(ref.begin(_point(0.0, Vector2.ZERO, 80.0, 50.0, 20.0), "atomic voyage"), "initialized active voyage")
	ref.observe(_point(1.0, Vector2(3, 4), 79.0, 49.0, 21.0))
	return ref


func _terminal_point() -> Dictionary:
	var point := _point(2.0, Vector2(6, 8), 77.0, 46.0, 25.0, "success")
	point.wind = Vector2(7, -9)
	point.storm = 0.75
	return point


func _capture_bytes(ref: RefCounted) -> PackedByteArray:
	var observer = ref.get("_whole")
	return var_to_bytes([ref.view(), ref.get("_identity"), ref.get("_name"), ref.get("_candidate"),
		observer.get("_active"), observer.get("_records"), observer.get("_serial"),
		observer.get("_identity"), observer.get("_time")])


func _atomic_ordering() -> void:
	for outcome: String in ["success", "failed"]:
		var ref := _ready_reference()
		var terminal := _terminal_point()
		terminal.phase = outcome
		_check(ref.get("_whole").view().records.is_empty(), "no preobserved terminal record required")
		_check(ref.capture(terminal, [], 4), "capture itself observes the supplied " + outcome)
		var pending: Dictionary = ref.get("_candidate").duplicate(true)
		var whole: Dictionary = pending.reference.whole
		_check(pending.expected == 4 and pending.reference.outcome == outcome and whole.reason == "terminal", "exact expected revision and terminal reason")
		_check(whole.end.time == 2.0 and whole.elapsed_s == 2.0 and whole.distance_m == 10.0, "last 3-4-5 step counted once by observation rules")
		_check(whole.end.hull == 77.0 and whole.end.battery == 46.0 and whole.end.wind == Vector2(7, -9) and whole.end.storm == 0.75, "terminal values come from supplied endpoint")
		_check(whole.hull_delta_pp == -3.0 and whole.battery_delta_pp == -4.0 and whole.energy_spent_points == 5.0, "terminal deltas include final sample")
		_check(ref.view().reference.is_empty() and ref.get("_whole").view().active.is_empty(), "candidate stays unpromoted and observer commits only once")
		var frozen := _capture_bytes(ref)
		for attempt in range(4):
			terminal.hull = 1.0 + attempt
			terminal.time = 2.0 + attempt
			_check(not ref.capture(terminal, [], 4), "pending duplicate keeps established false convention")
			_check(_capture_bytes(ref) == frozen, "pending duplicate preserves first endpoint and all bookkeeping")
		_check(ref.promote(_saved(5, "token", outcome), 4), "exact saved event promotes the original candidate")
		_check(ref.view().reference.whole == whole, "promotion retains original observation")
		frozen = _capture_bytes(ref)
		for attempt in range(4):
			_check(not ref.capture(terminal, [], 4) and not ref.promote(_saved(5, "token", outcome), 4), "completed attempts cannot capture or promote again")
			_check(_capture_bytes(ref) == frozen, "completed attempts leave first result byte-identical")


func _reject_and_retry(bad: Dictionary, note: String, expected: int = 4) -> void:
	var ref := _ready_reference()
	var before := _capture_bytes(ref)
	_check(not ref.capture(bad, [], expected), "reject " + note)
	_check(_capture_bytes(ref) == before, "rejection rolls back complete observer/reference: " + note)
	_check(ref.capture(_terminal_point(), [], 4), "valid retry observes original last step: " + note)
	_check(ref.promote(_saved(5), 4) and ref.view().selected.distance_m == 10.0 and ref.view().selected.end.hull == 77.0, "retry retains full voyage: " + note)


func _rejected_requests() -> void:
	for key: String in ["expedition_token", "contract_id", "offer_id"]:
		var stale := _terminal_point()
		stale[key] = "stale"
		_reject_and_retry(stale, "stale " + key)
	for phase: String in ["approach", "return", "paused", "briefing", "debrief", ""]:
		var inactive := _terminal_point()
		inactive.phase = phase
		_reject_and_retry(inactive, "phase " + phase)
	for key: String in ["expedition_token", "contract_id", "offer_id", "phase", "position", "wind", "time", "hull", "battery", "storm"]:
		var incomplete := _terminal_point()
		incomplete.erase(key)
		_reject_and_retry(incomplete, "missing " + key)
	for fixture: Array in [["time", NAN], ["time", INF], ["time", -1.0], ["time", 0.5],
		["time", "2"], ["position", null], ["position", Vector2(INF, 0)], ["position", Vector2(1e30, 1e30)],
		["wind", Vector2(0, NAN)], ["wind", "north"], ["hull", -1.0], ["hull", 101.0],
		["battery", 101.0], ["battery", true], ["storm", 1.1], ["storm", null]]:
		var malformed := _terminal_point()
		malformed[fixture[0]] = fixture[1]
		_reject_and_retry(malformed, "malformed " + str(fixture[0]) + "=" + str(fixture[1]))
	_reject_and_retry(_terminal_point(), "negative CAS revision", -1)
	# A cached matching timestamp must not hide malformed supplied measurements.
	var cached := _ready_reference()
	cached.observe(_terminal_point())
	var before := _capture_bytes(cached)
	var malformed := _terminal_point()
	malformed.erase("wind")
	_check(not cached.capture(malformed, [], 4) and _capture_bytes(cached) == before, "validate supplied terminal even when cached terminal time matches")
	_check(cached.capture(_terminal_point(), [], 4) and cached.promote(_saved(5), 4), "valid preobserved terminal remains compatible")


func _missing_measurement() -> void:
	var never_started := Reference.new()
	var before := _capture_bytes(never_started)
	_check(not never_started.capture(_terminal_point(), [], 4) and _capture_bytes(never_started) == before, "terminal-only cannot invent a missing whole segment")
	for discard: String in ["cancel", "clear"]:
		var ref := _ready_reference()
		ref.get("_whole").call(discard)
		before = _capture_bytes(ref)
		_check(not ref.capture(_terminal_point(), [], 4), "missing required active whole segment: " + discard)
		_check(_capture_bytes(ref) == before, "missing segment rejection leaves identity/counters unchanged")
		_check(ref.begin(_point(0.0, Vector2.ZERO, 80.0, 50.0, 20.0), "reused"), "explicit begin recovers discarded measurement")
		_check(ref.capture(_terminal_point(), [], 4) and ref.promote(_saved(5), 4), "empty optional manual list stays valid after reuse")


func _promotion_rollback() -> void:
	var ref := _ready_reference()
	_check(ref.capture(_terminal_point(), [], 4) and ref.promote(_saved(5), 4), "seed real measured prior reference")
	ref.act("hide")
	var prior: Dictionary = ref.view()
	_check(ref.begin(_point(0.0, Vector2.ZERO, 80.0, 50.0, 20.0, "approach", "next"), "next"), "begin replacement without clearing prior")
	var terminal := _terminal_point()
	terminal.expedition_token = "next"
	terminal.phase = "failed"
	_check(ref.capture(terminal, [], 5) and ref.view() == prior, "unpersisted replacement keeps prior visible state exactly")
	var before := _capture_bytes(ref)
	for saved: Dictionary in [{}, {"ok": false, "state": {}}, {"revision": 6}, {"revision": 6, "history": []},
		{"revision": 6, "history": [null]}, _saved(7, "next", "failed"), _saved(6, "wrong", "failed"),
		_saved(6, "next", "success"), {"revision": 6, "history": [{"event": "abandon", "token": "next", "offer_id": "black-tide-survey-safe", "outcome": "failed"}]}]:
		_check(not ref.promote(saved, 5), "failed persistence or mismatched result cannot promote")
		_check(_capture_bytes(ref) == before and ref.view() == prior, "failed promotion preserves pending and prior reference byte-for-byte")
	_check(not ref.promote(_saved(6, "next", "failed"), 4) and _capture_bytes(ref) == before, "incorrect expected CAS is non-mutating")
	_check(ref.promote(_saved(6, "next", "failed"), 5), "persistence retry promotes original immutable pending once")
	_check(ref.view().visible and ref.view().choice == "whole" and ref.view().reference.token == "next", "established successful-promotion lifecycle retained")


func _reset_and_determinism() -> void:
	var oracle := PackedByteArray()
	var ref := Reference.new()
	for run in range(5):
		ref.clear()
		_check(ref.view().reference.is_empty() and ref.get("_candidate").is_empty() and ref.get("_identity").is_empty(), "explicit reset erases candidate and completion identity")
		_check(ref.begin(_point(0.0, Vector2.ZERO, 80.0, 50.0, 20.0), "deterministic"), "same identity can start after reset")
		ref.observe(_point(1.0, Vector2(3, 4), 79.0, 49.0, 21.0))
		_check(ref.capture(_terminal_point(), [], 4) and ref.promote(_saved(5), 4), "reset then reuse commits one exact terminal")
		var result := _capture_bytes(ref)
		if run == 0:
			oracle = result
		_check(result == oracle, "repeated identical execution yields identical complete state")
	ref.stop()
	_check(not ref.view().reference.is_empty(), "stop preserves established settled reference")
	ref.clear()
	_check(ref.view().reference.is_empty(), "clear removes settled reference")
