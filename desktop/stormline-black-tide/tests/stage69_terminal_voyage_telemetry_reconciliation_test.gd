extends "res://tests/stage66_reference_measurement_availability_test.gd"
## Retain the complete reference/capture/availability tests without editing them.
const Review69 = preload("res://src/voyage_review.gd")
var _stage69_checks: int = 0


func _init() -> void:
	_endpoints69()
	_energy69()
	_reference69()
	_review69()
	_rejections69()
	print("Stormline Stage69 terminal telemetry additions: %d checks, %d failures." % [_stage69_checks, failures])
	super._init()


func _sample69(time: float, phase: String = "return") -> Dictionary:
	return {"time": time, "phase": phase, "expedition_token": "token", "contract_id": "black-tide",
		"offer_id": "black-tide-survey-safe", "position": Vector2(3, 4), "wind": Vector2(1, -2),
		"hull": 80.0, "battery": 60.0, "storm": 0.25, "cargo_integrity": 90.0,
		"peak_tension": 0.5, "scanned": false, "tow_attached": false, "tension": 0.0, "overload": 0.0,
		"event_id": 2, "event_kind": "", "event": "", "fail_reason": "terminal fixture",
		"energy_budget": {"spent": {"total": 10.0}}, "hidden_target": Vector2(900, 900)}


func _terminal69(time: float, phase: String) -> Dictionary:
	var terminal: Dictionary = _sample69(time, phase)
	terminal.merge({"position": Vector2(-6, -8), "wind": Vector2(-7, 9), "hull": 37.0,
		"battery": 21.0, "storm": 0.875, "cargo_integrity": 42.0, "peak_tension": 1.5}, true)
	terminal.energy_budget.spent.total = 16.0
	return terminal


func _observer_bytes69(observer: RefCounted) -> PackedByteArray:
	return var_to_bytes([observer.view(), observer.get("_active"), observer.get("_records"),
		observer.get("_serial"), observer.get("_identity"), observer.get("_time")])


func _reference_bytes69(ref: RefCounted) -> PackedByteArray:
	return var_to_bytes([_capture_bytes(ref), ref.get("_bound"), ref.get("_measurement_lost")])


func _endpoints69() -> void:
	for phase: String in ["success", "failed"]:
		for ending: String in ["observe", "finish"]:
			for zero_duration: bool in [false, true]:
				var observer := Segments.new()
				var first: Dictionary = _sample69(0.0)
				first.position = Vector2.ZERO
				_assert69(observer.start(first), "running baseline accepted")
				if not zero_duration:
					observer.observe(_sample69(1.0))
				var time: float = 0.0 if zero_duration else 1.0
				var duplicate: Dictionary = _terminal69(time, "return")
				var before: PackedByteArray = _observer_bytes69(observer)
				observer.observe(duplicate)
				_assert69(_observer_bytes69(observer) == before, "altered equal-time nonterminal remains ignored")
				var terminal: Dictionary = _terminal69(time, phase)
				var source: PackedByteArray = var_to_bytes(terminal)
				if ending == "finish":
					_assert69(observer.finish(terminal), "terminal finish reports exactly one retention")
				else:
					observer.observe(terminal)
				var records: Array = observer.view().records
				_assert69(records.size() == 1 and observer.view().active.is_empty(), "one terminal record and no active segment")
				if records.size() != 1:
					continue
				var record: Dictionary = records[0]
				var expected_end: Dictionary = {"identity": ["token", "black-tide", "black-tide-survey-safe"],
					"time": time, "position": Vector2(-6, -8), "hull": 37.0, "battery": 21.0,
					"wind": Vector2(-7, 9), "storm": 0.875, "energy_spent": 16.0}
				_assert69(record.end == expected_end, "complete supported endpoint equals terminal, including position")
				_assert69(record.start.position == Vector2.ZERO and record.start.hull == 80.0, "start remains original")
				_assert69(record.elapsed_s == time and record.distance_m == (0.0 if zero_duration else 5.0), "equal-time reconciliation adds no elapsed time or travel")
				_assert69(record.hull_delta_pp == -43.0 and record.battery_delta_pp == -39.0 and record.energy_spent_points == 6.0, "terminal deltas use literal arithmetic oracle")
				_assert69(record.reason == "terminal" and record.number == 1, "existing reason and numbering retained")
				_assert69(var_to_bytes(terminal) == source and not record.end.has("hidden_target") and not record.end.has("cargo_integrity"), "input immutable and endpoint whitelist unchanged")
				var frozen: PackedByteArray = _observer_bytes69(observer)
				for repeat in range(3):
					terminal.hull = float(repeat)
					observer.observe(terminal)
					_assert69(not observer.finish(terminal) and _observer_bytes69(observer) == frozen, "first terminal wins without another serial")
				records[0].end.identity[0] = "external"
				_assert69(_observer_bytes69(observer) == frozen, "returned nested endpoint is isolated")
	# A later terminal still includes exactly one physical displacement.
	var observer := Segments.new()
	var first: Dictionary = _sample69(0.0)
	first.position = Vector2.ZERO
	_assert69(observer.start(first), "forward control starts")
	observer.observe(_sample69(1.0))
	observer.observe(_terminal69(2.0, "failed"))
	_assert69(observer.view().records[0].distance_m == 20.0 and observer.view().records[0].elapsed_s == 2.0, "forward terminal retains 5+15 meter path")


func _energy69() -> void:
	for phase: String in ["success", "failed"]:
		for kind: String in ["present", "zero", "absent", "missing_start", "missing_middle", "rollback", "nan", "negative", "wrong_type"]:
			var first: Dictionary = _sample69(0.0)
			var middle: Dictionary = _sample69(1.0)
			var terminal: Dictionary = _terminal69(1.0, phase)
			middle.energy_budget.spent.total = 12.0
			match kind:
				"zero":
					first.energy_budget.spent.total = 0.0
					middle.energy_budget.spent.total = 0.0
					terminal.energy_budget.spent.total = 0.0
				"absent": terminal.erase("energy_budget")
				"missing_start": first.erase("energy_budget")
				"missing_middle": middle.erase("energy_budget")
				"rollback": terminal.energy_budget.spent.total = 11.0
				"nan": terminal.energy_budget.spent.total = NAN
				"negative": terminal.energy_budget.spent.total = -1.0
				"wrong_type": terminal.energy_budget.spent.total = true
			var observer := Segments.new()
			_assert69(observer.start(first), "optional energy never blocks baseline")
			observer.observe(middle)
			observer.observe(terminal)
			var record: Dictionary = observer.view().records[0]
			var expected: Variant = 6.0 if kind == "present" else (0.0 if kind == "zero" else null)
			_assert69(record.energy_spent_points == expected, "continuous optional energy availability: " + kind)
			_assert69(record.end.hull == 37.0 and record.battery_delta_pp == -39.0, "unavailable energy never prevents other terminal measurements")
			_assert69(record.end.energy_spent == (null if kind in ["absent", "nan", "negative", "wrong_type"] else terminal.energy_budget.spent.total), "terminal energy endpoint remains literal or unavailable")


func _reference69() -> void:
	for phase: String in ["success", "failed"]:
		for preobserved: bool in [false, true]:
			var ref := Reference.new()
			var first: Dictionary = _sample69(0.0)
			first.position = Vector2.ZERO
			_assert69(ref.begin(first, "terminal reconciliation"), "whole voyage begins")
			ref.observe(_sample69(1.0))
			var terminal: Dictionary = _terminal69(1.0, phase)
			var manual := Segments.new()
			_assert69(manual.start(first), "independent manual segment begins")
			manual.observe(_sample69(1.0))
			manual.observe(terminal)
			if preobserved:
				ref.observe(terminal)
			_assert69(ref.prepare(terminal, manual.view().records, 4) == Reference.CAPTURED, "same-time terminal capture accepted with/without preobservation")
			var pending: Dictionary = ref.get("_candidate").duplicate(true)
			_assert69(ref.view().reference.is_empty() and pending.reference.segments.size() == 1, "pending remains invisible and manual record retained")
			var whole: Dictionary = pending.reference.whole
			_assert69(whole.end.hull == 37.0 and whole.end.battery == 21.0 and whole.end.wind == Vector2(-7, 9) and whole.end.storm == 0.875, "reference whitelist consumes authoritative endpoint")
			_assert69(whole.hull_delta_pp == -43.0 and whole.battery_delta_pp == -39.0 and whole.energy_spent_points == 6.0 and whole.distance_m == 5.0, "reference deltas and physical travel reconcile")
			_assert69(whole.keys().size() == 8 and whole.end.keys().size() == 6 and not whole.end.has("position"), "reference public shape and position privacy unchanged")
			var frozen: PackedByteArray = _reference_bytes69(ref)
			_assert69(not ref.promote(_saved(6, "token", phase), 4) and _reference_bytes69(ref) == frozen, "failed persistence-shaped promotion preserves candidate")
			_assert69(ref.promote(_saved(5, "token", phase), 4), "original exact settlement promotes")
			_assert69(ref.view().selected == whole and ref.view().reference.segments[0].end == whole.end, "whole and manual reference endpoints agree")
			frozen = _reference_bytes69(ref)
			_assert69(not ref.capture(terminal, [], 4) and not ref.promote(_saved(5, "token", phase), 4) and _reference_bytes69(ref) == frozen, "completed attempts cannot replace terminal")


func _review69() -> void:
	for phase: String in ["success", "failed"]:
		for time: float in [0.0, 1.0]:
			var review := Review69.new()
			review.begin(_sample69(0.0))
			if time > 0.0:
				review.observe(_sample69(time))
			var terminal: Dictionary = _terminal69(time, phase)
			var before: PackedByteArray = var_to_bytes(review.view())
			review.observe(terminal)
			_assert69(var_to_bytes(review.view()) == before, "ordinary review observe preserves strict equal-time rejection")
			var source: PackedByteArray = var_to_bytes(terminal)
			review._reconcile_terminal(terminal)
			var result: Dictionary = review.view()
			_assert69(result.finished and result.elapsed == time and result.hull_loss == 43.0 and result.cargo_loss == 48.0 and result.peak_tension == 1.5, "explicit terminal boundary reconciles all review measurements")
			_assert69(result.events.size() == 1 and result.events[0].kind == ("docked" if phase == "success" else "failed") and result.events[0].time == time, "one terminal event without inventing repeated state edges")
			_assert69(result.replay.status == "verified" and Review69.replay(result.replay.payload) == result.replay, "terminal replay retains canonical roundtrip")
			var frozen: PackedByteArray = var_to_bytes(result)
			review._reconcile_terminal(terminal)
			review.observe(_terminal69(time + 1.0, phase))
			_assert69(var_to_bytes(review.view()) == frozen and var_to_bytes(terminal) == source, "finished review and input bytes immutable")
	# Same-tick event rules are retained, including truthful rejection of conflicting IDs.
	for conflict: bool in [false, true]:
		var review := Review69.new()
		review.begin(_sample69(0.0))
		var middle: Dictionary = _sample69(1.0)
		middle.scanned = true
		review.observe(middle)
		var terminal: Dictionary = _terminal69(1.0, "success")
		terminal.scanned = true
		terminal.event_id = 3 if conflict else 2
		review._reconcile_terminal(terminal)
		_assert69(review.view().counts == {"scan_locked": 1, "docked": 1}, "reconciliation preserves retained events and adds only terminal")
		_assert69(review.view().replay.status == ("invalid" if conflict else "verified"), "existing same-tick ID validation is never relaxed")


func _rejections69() -> void:
	var bad_points: Array[Dictionary] = []
	for field: String in ["expedition_token", "contract_id", "offer_id", "phase", "time", "position", "wind", "hull", "battery", "storm"]:
		var missing: Dictionary = _terminal69(1.0, "failed")
		missing.erase(field)
		bad_points.append(missing)
	for fixture: Array in [["expedition_token", "other"], ["contract_id", "other"], ["offer_id", "other"],
		["phase", "paused"], ["phase", "return"], ["time", 0.5], ["time", NAN], ["time", INF], ["time", true],
		["position", Vector2(INF, 0)], ["wind", Vector2(0, NAN)], ["hull", -1.0], ["hull", 101.0],
		["battery", NAN], ["battery", 101.0], ["storm", 1.1]]:
		var bad: Dictionary = _terminal69(1.0, "failed")
		bad[fixture[0]] = fixture[1]
		bad_points.append(bad)
	for bad: Dictionary in bad_points:
		var ref := Reference.new()
		_assert69(ref.begin(_sample69(0.0), "rejection retry"), "rejection fixture begins")
		ref.observe(_sample69(1.0))
		var before: PackedByteArray = _reference_bytes69(ref)
		var source: PackedByteArray = var_to_bytes(bad)
		_assert69(ref.prepare(bad, [], 4) == Reference.REJECTED and _reference_bytes69(ref) == before, "bad terminal rejects atomically with all observer bookkeeping")
		_assert69(var_to_bytes(bad) == source, "rejected input remains byte-identical including NaN")
		_assert69(ref.prepare(_terminal69(1.0, "failed"), [], 4) == Reference.CAPTURED, "valid equal-time retry remains available")
	for fixture: Array in [["contract_id", "other"], ["expedition_token", "other"], ["phase", "return"],
		["time", 0.5], ["time", INF], ["time", true], ["event", {}], ["event_kind", []], ["event_id", NAN]]:
		var review := Review69.new()
		review.begin(_sample69(0.0))
		review.observe(_sample69(1.0))
		var terminal: Dictionary = _terminal69(1.0, "failed")
		terminal[fixture[0]] = fixture[1]
		if fixture[0] == "event_id":
			terminal.event_kind = "collision" # Only collision IDs are required by Review.
		var before: PackedByteArray = var_to_bytes([review.view(), review.get("_previous"), review.get("_last_event_id")])
		review._reconcile_terminal(terminal)
		_assert69(var_to_bytes([review.view(), review.get("_previous"), review.get("_last_event_id")]) == before, "internal terminal boundary preserves review validation and atomic rejection")
		review._reconcile_terminal(_terminal69(1.0, "failed"))
		_assert69(review.view().finished and review.view().hull_loss == 43.0, "valid review terminal can follow rejection")
	var observer := Segments.new()
	_assert69(observer.start(_sample69(0.0)), "invalid stream control begins")
	var incomplete: Dictionary = _sample69(1.0)
	incomplete.erase("position")
	observer.observe(incomplete)
	_assert69(observer.view().active.is_empty(), "ordinary malformed stream still discards unmeasurable segment")


func _assert69(ok: bool, note: String) -> void:
	_stage69_checks += 1
	_check(ok, "Stage69: " + note)
