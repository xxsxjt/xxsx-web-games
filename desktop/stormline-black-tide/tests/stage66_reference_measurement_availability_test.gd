extends "res://tests/stage57_terminal_voyage_capture_test.gd"
## New independent disposition assertions; retained Stage57 tests execute unchanged.
var _new_checks := 0


func _init() -> void:
	_availability()
	_rejections_after_loss()
	_lifecycle()
	_legacy_and_candidates()
	print("Stormline Stage66 reference availability NEW: %d checks, %d failures." % [_new_checks, failures])
	super._init()


func _assert66(ok: bool, message: String) -> void:
	_new_checks += 1
	_check(ok, "Stage66 " + message)


func _all(ref: RefCounted) -> PackedByteArray:
	return var_to_bytes([_capture_bytes(ref), ref.get("_bound"), ref.get("_measurement_lost")])


func _lost(kind: String = "missing") -> RefCounted:
	var ref := _ready_reference()
	var invalid := _point(1.5, Vector2(4, 5), 78.0, 48.0, 22.0)
	match kind:
		"missing": invalid.erase("wind")
		"foreign": invalid.expedition_token = "foreign"
		"stale": invalid.time = 0.5
		"arithmetic": invalid.position = Vector2(1e30, 1e30)
	ref.observe(invalid)
	# A later valid sample cannot restart or bridge the missing whole voyage.
	ref.observe(_point(1.75, Vector2(5, 6), 78.0, 47.0, 23.0))
	return ref


func _availability() -> void:
	for cause: String in ["missing", "foreign", "stale", "arithmetic"]:
		for outcome: String in ["success", "failed"]:
			var ref := _lost(cause)
			var endpoint := _terminal_point()
			endpoint.phase = outcome
			var frozen := _all(ref)
			_assert66(ref.get("_measurement_lost") and ref.get("_whole").view().active.is_empty() and ref.get("_whole").view().records.is_empty(), "prior " + cause + " discard stays truthful: " + outcome)
			_assert66(not ref.capture(endpoint, [], 4) and _all(ref) == frozen, "bool capture retains rejection and atomicity after loss")
			_assert66(ref.prepare(endpoint, [], 4) == Reference.UNAVAILABLE, "valid bound " + outcome + " unavailable after " + cause)
			_assert66(_all(ref) == frozen and ref.view().reference.is_empty() and ref.get("_candidate").is_empty(), "unavailable does not synthesize a candidate or partial whole")
			_assert66(not ref.promote(_saved(5, "token", outcome), 4), "unavailable cannot be promoted as a captured candidate")
			var exported: Dictionary = ref.view()
			exported.reference["fake"] = {"whole": {"time": 99}}
			exported.selected["time"] = 88
			exported.visible = false
			_assert66(_all(ref) == frozen and ref.view().keys() == ["reference", "visible", "choice", "selected", "policy"], "returned copies and public shape unchanged after loss")
	# Finite required input can still fail arithmetic on the terminal itself.
	var ref := _ready_reference()
	var terminal := _terminal_point()
	terminal.position = Vector2(1e30, 1e30)
	var before := _all(ref)
	_assert66(ref.prepare(terminal, [], 4) == Reference.REJECTED and _all(ref) == before, "terminal-only arithmetic failure is rejected, never unavailable")
	_assert66(ref.prepare(_terminal_point(), [], 4) == Reference.CAPTURED, "valid terminal retry still captures the full original voyage")
	var candidate: Dictionary = ref.get("_candidate").duplicate(true)
	ref = _lost()
	ref.observe(terminal)
	before = _all(ref)
	_assert66(ref.prepare(terminal, [], 4) == Reference.REJECTED and _all(ref) == before, "preobserved unmeasurable terminal cannot replace independent validation evidence after loss")
	_assert66(ref.prepare(_terminal_point(), [], 4) == Reference.UNAVAILABLE, "valid terminal retry remains available after rejected preobserved terminal")
	ref = _lost()
	ref.set("_candidate", candidate)
	before = _all(ref)
	_assert66(ref.prepare(_terminal_point(), [], 4) == Reference.REJECTED and _all(ref) == before, "existing candidate blocks unavailable even with genuine prior measurement loss")


func _reject_loss(bad: Dictionary, expected: int, reason: String) -> void:
	var ref := _lost()
	var before := _all(ref)
	_assert66(ref.prepare(bad, [], expected) == Reference.REJECTED, "hard reject after loss: " + reason)
	_assert66(_all(ref) == before, "hard rejection changes no evidence, observer, reference or candidate: " + reason)
	_assert66(ref.prepare(_terminal_point(), [], 4) == Reference.UNAVAILABLE, "valid original endpoint remains settleable after rejection: " + reason)


func _rejections_after_loss() -> void:
	for key: String in ["expedition_token", "contract_id", "offer_id", "phase", "position", "wind", "time", "hull", "battery", "storm"]:
		var missing := _terminal_point()
		missing.erase(key)
		_reject_loss(missing, 4, "missing " + key)
	for key: String in ["expedition_token", "contract_id", "offer_id"]:
		for value: Variant in ["foreign", "", null, 9, true]:
			var malformed := _terminal_point()
			malformed[key] = value
			_reject_loss(malformed, 4, "identity " + key + " " + str(value))
	for fixture: Array in [["phase", "return"], ["phase", "debrief"], ["phase", false],
		["time", 1.7], ["time", -1.0], ["time", NAN], ["time", INF], ["time", "2"], ["time", true],
		["position", Vector2(INF, 0)], ["position", Vector2(1e30, 1e30)], ["position", null],
		["wind", Vector2(0, NAN)], ["wind", "north"], ["hull", NAN], ["hull", -1.0], ["hull", 101.0],
		["battery", INF], ["battery", true], ["storm", -0.1], ["storm", 1.1]]:
		var bad := _terminal_point()
		bad[fixture[0]] = fixture[1]
		_reject_loss(bad, 4, str(fixture[0]) + " malformed/stale")
	for revision: int in [-1, 1000000, 1000001]:
		_reject_loss(_terminal_point(), revision, "invalid revision " + str(revision))
	# Time evidence survives an invalid required field in that observation.
	var ref := _ready_reference()
	var bad_sample := _point(8.0, Vector2.ONE, 78.0, 48.0, 22.0)
	bad_sample.erase("wind")
	ref.observe(bad_sample)
	var before := _all(ref)
	_assert66(ref.prepare(_terminal_point(), [], 4) == Reference.REJECTED and _all(ref) == before, "cannot regress behind the timestamp of the discarded sample")
	var endpoint := _terminal_point()
	endpoint.time = 8.0
	_assert66(ref.prepare(endpoint, [], 4) == Reference.UNAVAILABLE, "same timestamp remains valid under established observer semantics")
	ref = Reference.new()
	var future_start := _point(10.0, Vector2.ZERO, 80.0, 50.0, 20.0)
	_assert66(ref.begin(future_start, "late initialized voyage"), "begin binds original nonzero time")
	var stale := future_start.duplicate(true)
	stale.time = 1.0
	stale.erase("wind")
	ref.observe(stale)
	_assert66(ref.prepare(_terminal_point(), [], 4) == Reference.REJECTED, "discard cannot erase original begin-time bound")


func _lifecycle() -> void:
	for reset: String in ["stop", "clear", "begin", "failed_begin"]:
		var ref := _lost()
		match reset:
			"begin": ref.begin(_point(0.0, Vector2.ZERO, 80.0, 50.0, 20.0), "fresh")
			"failed_begin": ref.begin({}, "invalid")
			_: ref.call(reset)
		_assert66(not ref.get("_measurement_lost"), reset + " resets prior-loss evidence")
		if reset == "begin":
			_assert66(ref.prepare(_terminal_point(), [], 4) == Reference.CAPTURED, "fresh begin measures a fresh complete voyage")
		else:
			_assert66(ref.get("_bound").is_empty() and ref.prepare(_terminal_point(), [], 4) == Reference.REJECTED, reset + " cannot reuse old voyage identity/time")
	for external: String in ["cancel", "clear"]:
		var ref := _ready_reference()
		ref.get("_whole").call(external)
		var before := _all(ref)
		_assert66(ref.prepare(_terminal_point(), [], 4) == Reference.REJECTED and _all(ref) == before, "missing measurement alone is not proof of earlier observer loss: " + external)
	var never := Reference.new()
	never.observe(_point(1.0, Vector2.ONE, 80.0, 50.0, null))
	_assert66(never.prepare(_terminal_point(), [], 4) == Reference.REJECTED, "unbegun observer cannot qualify")


func _legacy_and_candidates() -> void:
	var ref := Reference.new()
	_assert66(ref.begin(_point(0.0, Vector2.ZERO, 80.0, 50.0, null), "legacy no energy"), "optional energy absent at begin remains legal")
	ref.observe(_point(1.0, Vector2(3, 4), 79.0, 49.0, null))
	var endpoint := _terminal_point()
	endpoint.erase("energy_budget")
	_assert66(ref.prepare(endpoint, [], 4) == Reference.CAPTURED and not ref.get("_measurement_lost"), "continuous legacy voyage captures despite missing optional energy")
	var before := _all(ref)
	for outcome: String in ["success", "failed"]:
		endpoint.phase = outcome
		_assert66(ref.prepare(endpoint, [], 4) == Reference.REJECTED and _all(ref) == before, "pending candidate cannot switch outcome/disposition")
		_assert66(ref.prepare(endpoint, [], 5) == Reference.REJECTED and _all(ref) == before, "pending candidate cannot switch revision")
	_assert66(ref.promote(_saved(5), 4), "unchanged exact-candidate promotion")
	_assert66(ref.view().selected.distance_m == 10.0 and ref.view().selected.elapsed_s == 2.0 and ref.view().selected.energy_spent_points == null and ref.view().selected.hull_delta_pp == -3.0, "original complete output and unavailable energy reading retained")
	ref.act("hide")
	var prior: Dictionary = ref.view()
	_assert66(ref.begin(_point(0.0, Vector2.ZERO, 80.0, 50.0, 0.0, "approach", "next"), "replacement"), "new bound voyage keeps prior reference")
	var broken := _point(1.0, Vector2.ONE, 79.0, 49.0, 1.0, "approach", "next")
	broken.erase("wind")
	ref.observe(broken)
	endpoint = _point(2.0, Vector2.ONE, 78.0, 48.0, 2.0, "failed", "next")
	_assert66(ref.prepare(endpoint, [], 5) == Reference.UNAVAILABLE and ref.view() == prior, "unavailable replacement leaves prior hidden reference untouched")
	var exported: Dictionary = ref.view()
	exported.reference.whole.start.time = 999.0
	exported.selected.end.time = 888.0
	_assert66(ref.view() == prior, "nested previous-reference copies stay isolated after unavailable preparation")
	ref.stop()
	_assert66(ref.view() == prior and ref.get("_bound").is_empty(), "successful unavailable cleanup preserves visibility and selection")
