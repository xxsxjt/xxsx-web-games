extends SceneTree
## Independent public State.act fixtures; no scene, disk, simulation or inherited suite.

const State = preload("res://src/expedition_state.gd")
const Damage = preload("res://src/damage_control.gd")
const REQUIRED := ["expedition_token", "offer_id", "contract_id", "phase", "hull", "battery", "cargo_integrity", "time", "scanned", "tow_attached", "dock", "overload", "fail_reason"]
const SETTLE_REJECTION := "拒绝结算：令牌、任务身份、终态或快照字段不合法。"
const ABANDON_REJECTION := "拒绝放弃：需当前部署令牌及真实非终态快照。"
var _checks: int = 0
var _failures: int = 0
var _rejected_cases: int = 0
var _accepted_cases: int = 0


func _init() -> void:
	for damage_enabled in [false, true]:
		var fixture: Dictionary = _fixture(damage_enabled)
		var s: Dictionary = fixture.state
		for action in ["settle", "abandon"]:
			_payload_guards(s, action, fixture.stale_token)
			_snapshot_guards(s, action)
			_damage_guards(s, action)
		_action_boundaries(s)
		_controls(s)
		_precedence(s)
		_chart_guards(_fixture(damage_enabled, true).state)
	print("Stormline Stage68 expedition snapshot payload guards: %d checks, %d failures; %d rejected and %d accepted cases; independent State rules, NOT driving or desktop play." % [_checks, _failures, _rejected_cases, _accepted_cases])
	quit(0 if _failures == 0 else 1)


func _fixture(damage_enabled: bool, chart: bool = false) -> Dictionary:
	var s: Dictionary = State.new_campaign(damage_enabled)
	s = _setup(s, "buy", {"module_id": "tow"})
	s = _setup(s, "equip", {"module_id": "tow"})
	if damage_enabled:
		s = _setup(s, "prepare_kit")
		s = _setup(s, "prepare_kit")
	s = _launch(s)
	var stale_token: String = String(State.launch_spec(s).token)
	var seed: Dictionary = _snapshot(s, "success")
	if damage_enabled:
		seed.damage_control.breach = 0.5
		seed.damage_control.kits = 1
		seed.damage_control.patches_used = 1
		seed.damage_control.inflow = 0.375
	s = _accept(s, "settle", _payload(s, seed), "seed paid voyage with retained resources and path")
	s = _launch(s)
	if chart:
		s = _accept(s, "settle", _payload(s, _snapshot(s, "success")), "legal recovery before next sector chart")
		s = _launch(s, true)
	_check(State.validate(s) and not s.path.is_empty() and s.active.token != stale_token, "active fixture has real prior path, history and stale deployment token")
	return {"state": s, "stale_token": stale_token}


func _launch(s: Dictionary, chart: bool = false) -> Dictionary:
	var choices: Array = State.offers(s)
	var offer: Dictionary = choices[0]
	if chart:
		for choice in choices:
			if String(choice.id).contains("-chart-"):
				offer = choice
				break
	var active: Dictionary = _setup(s, "launch", {"offer_id": offer.id})
	_check(int(active.credits) == int(s.credits) - int(offer.launch_cost), "fixture launch pays the public offer cost")
	return active


func _snapshot(s: Dictionary, phase: String) -> Dictionary:
	var spec: Dictionary = State.launch_spec(s)
	var snap: Dictionary = {"expedition_token": spec.token, "offer_id": spec.offer_id,
		"contract_id": spec.contract.base_contract, "phase": phase,
		"hull": float(spec.hull) - 7.0, "battery": float(spec.battery) - 11.0,
		"cargo_integrity": 87.5, "time": 1.0, "scanned": phase != "approach",
		"tow_attached": phase != "approach", "dock": 1.0 if phase == "success" else 0.0,
		"overload": 0.0, "fail_reason": ""}
	if spec.contract.has("tide_stations"):
		snap["tide_survey"] = {"completed": spec.contract.tide_stations.size()}
	if spec.has("damage_control"):
		snap["damage_control"] = Damage.new(spec.damage_control).snapshot()
		# An existing breach needs a legal live inflow, even in a rule-only fixture.
		snap.damage_control.inflow = float(snap.damage_control.breach) * 0.75
	return snap


func _payload(s: Dictionary, snap: Variant) -> Dictionary:
	return {"token": State.launch_spec(s).token, "snapshot": snap}


func _payload_guards(s: Dictionary, action: String, stale_token: String) -> void:
	var snap: Dictionary = _snapshot(s, "success" if action == "settle" else "approach")
	for payload in [{}, {"token": s.active.token}, {"snapshot": snap},
			{"token": s.active.token, "other": snap},
			{"token": s.active.token, "snapshot": snap, "extra": true},
			{"token": s.active.token, "snapshot": null, "extra": true},
			{"token": true, "snapshot": null, "extra": true}]:
		_reject(s, action, payload, "exact outer payload keys")
	for token in ["foreign-token", "", stale_token, null]:
		_reject(s, action, {"token": token, "snapshot": snap}, "outer token identity/type/staleness")
	# These guarded poison values diagnose reordered evaluation without widening
	# the existing Godot string-identity comparison domain.
	var guarded: Dictionary = snap.duplicate(true)
	guarded.expedition_token = true
	_reject(s, action, {"token": "foreign-token", "snapshot": guarded}, "outer token mismatch short-circuits snapshot validation")
	for value in [null, false, 0, 1.5, "snapshot", [], PackedByteArray()]:
		_reject(s, action, _payload(s, value), "snapshot must be a Dictionary")
	var stale: Dictionary = snap.duplicate(true)
	stale.expedition_token = stale_token
	_reject(s, action, _payload(s, stale), "current outer token cannot admit a stale snapshot")


func _snapshot_guards(s: Dictionary, action: String) -> void:
	var base: Dictionary = _snapshot(s, "success" if action == "settle" else "approach")
	for key in REQUIRED:
		var missing: Dictionary = base.duplicate(true)
		missing.erase(key)
		_reject(s, action, _payload(s, missing), "missing required snapshot field " + key)
	for key in ["expedition_token", "offer_id", "contract_id"]:
		for value in ["foreign-identity", null]:
			_changed(s, action, base, key, value, "foreign or null snapshot identity")
	var wrong_phases: Array = ["", "dock", null, true, 0, {}, []]
	wrong_phases.append_array(["approach", "return"] if action == "settle" else ["success", "failed"])
	for value in wrong_phases:
		_changed(s, action, base, "phase", value, "wrong phase or phase type")
	var spec: Dictionary = State.launch_spec(s)
	var highs: Dictionary = {"hull": spec.hull, "battery": spec.battery, "cargo_integrity": 100.0,
		"time": float(spec.contract.deadline) + 1.0, "dock": 1.0, "overload": 1.0}
	for key in ["hull", "battery", "cargo_integrity", "time", "dock", "overload"]:
		for value in ["1", null, {}, [], true, false, NAN, INF, -INF]:
			_changed(s, action, base, key, value, "numeric field rejects coercion and nonfinite values")
		_changed(s, action, base, key, _neighbor(0.0, false), "numeric field below validated range")
		_changed(s, action, base, key, _neighbor(float(highs[key]), true), "numeric field above validated range")
	for key in ["scanned", "tow_attached"]:
		for value in [null, 0, 1, "true", [], {}]:
			_changed(s, action, base, key, value, "scan/tow flags require actual booleans")
	for value in [null, true, 1, [], {}, "x".repeat(257), "unexpected failure reason"]:
		_changed(s, action, base, "fail_reason", value, "reason type, length and nonterminal/success emptiness")


func _damage_guards(s: Dictionary, action: String) -> void:
	var base: Dictionary = _snapshot(s, "success" if action == "settle" else "approach")
	if not s.has("damage_control"):
		_changed(s, action, base, "damage_control", Damage.new({"breach": 0.0, "kits": 0}).snapshot(), "legacy snapshot cannot add the optional extension")
		return
	var absent: Dictionary = base.duplicate(true)
	absent.erase("damage_control")
	_reject(s, action, _payload(s, absent), "enabled damage extension is required")
	for value in [null, false, [], "damage"]:
		_changed(s, action, base, "damage_control", value, "damage extension type")
	for key in base.damage_control.keys():
		var missing: Dictionary = base.duplicate(true)
		missing.damage_control.erase(key)
		_reject(s, action, _payload(s, missing), "required live damage field " + String(key))
	var extra: Dictionary = base.duplicate(true)
	extra.damage_control["extra"] = true
	_reject(s, action, _payload(s, extra), "live damage retains its existing exact schema")
	for key in ["breach", "kits", "water", "sealed", "inflow", "propulsion_response", "propulsion_energy_multiplier"]:
		for value in ["1", true, NAN, INF, -INF]:
			var invalid: Dictionary = base.duplicate(true)
			invalid.damage_control[key] = value
			_reject(s, action, _payload(s, invalid), "live damage numeric guard " + key)
	for pair in [["breach", _neighbor(float(s.active.damage_control.breach), false)],
			["kits", int(s.active.damage_control.kits) + 1], ["pump_on", 1], ["pump_active", "false"]]:
		var invalid: Dictionary = base.duplicate(true)
		invalid.damage_control[pair[0]] = pair[1]
		_reject(s, action, _payload(s, invalid), "live damage launch-relative and boolean guard")


func _action_boundaries(s: Dictionary) -> void:
	for scanned in [false, true]:
		for attached in [false, true]:
			var approach: Dictionary = _snapshot(s, "approach")
			approach.scanned = scanned
			approach.tow_attached = attached
			_accept(s, "abandon", _payload(s, approach), "approach retains its existing scan/tow state")
			var returning: Dictionary = approach.duplicate(true)
			returning.phase = "return"
			if scanned and attached:
				_accept(s, "abandon", _payload(s, returning), "return abandonment with scan and tow")
			else:
				_reject(s, "abandon", _payload(s, returning), "return abandonment requires both scan and tow")
	for phase in ["approach", "return"]:
		for dock in [_neighbor(0.0, true), _neighbor(1.0, false), 1.0, _neighbor(1.0, true)]:
			var snap: Dictionary = _snapshot(s, phase)
			snap.dock = dock
			if dock < 1.0:
				_accept(s, "abandon", _payload(s, snap), "abandon dock strictly below one")
			else:
				_reject(s, "abandon", _payload(s, snap), "abandon dock at or above one")
	# Existing approximate-success tolerance is 0.00001, inside the [0, 1] range.
	# The rounded subtraction is just inside; its immediate binary64 predecessor is outside.
	var edge: float = 1.0 - 0.00001
	for dock in [_neighbor(edge, false), edge, _neighbor(edge, true), _neighbor(1.0, false), 1.0, _neighbor(1.0, true)]:
		var snap: Dictionary = _snapshot(s, "success")
		snap.dock = dock
		if dock >= edge and dock <= 1.0:
			_accept(s, "settle", _payload(s, snap), "success approximate dock comparison inside validated range")
		else:
			_reject(s, "settle", _payload(s, snap), "success dock outside tolerance or validated range")
	for key in ["scanned", "tow_attached"]:
		_changed(s, "settle", _snapshot(s, "success"), key, false, "success still requires both scan and tow")


func _controls(s: Dictionary) -> void:
	for action in ["settle", "abandon"]:
		var snap: Dictionary = _snapshot(s, "success" if action == "settle" else "approach")
		snap.hull = 48
		snap.battery = 37
		snap.cargo_integrity = 80
		snap.time = 1
		snap.dock = 1 if action == "settle" else 0
		snap.overload = 0
		snap["public_extra"] = {"samples": [1, {"label": "kept"}]}
		_accept(s, action, _payload(s, snap), "extra public snapshot fields and integer numeric values remain accepted and untouched")
	var failed: Dictionary = _snapshot(s, "failed")
	failed.hull = 6.0
	failed.battery = 5.0
	failed.overload = 1.0
	failed.fail_reason = "Explicit terminal failure rule fixture."
	_accept(s, "settle", _payload(s, failed), "explicit failure uses actual resources and clamps rescue hull loss")
	var abandoned: Dictionary = _snapshot(s, "approach")
	abandoned.hull = 6.0
	abandoned.battery = 5.0
	if s.has("damage_control"):
		abandoned.damage_control.breach = 0.75
		abandoned.damage_control.kits = 0
		abandoned.damage_control.patches_used = 1
		abandoned.damage_control.inflow = 0.5625
	_accept(s, "abandon", _payload(s, abandoned), "abandon projects actual damage and clamps actual resource penalties")
	_accept(s, "recover_interrupted", {}, "interrupted recovery uses launch resources and loses all prepared kits")
	for payload in [{"token": s.active.token}, {"snapshot": abandoned}, _payload(s, abandoned), {"extra": true}]:
		_reject(s, "recover_interrupted", payload, "recovery keeps its empty-payload path", "中断恢复不接受额外数据。")


func _chart_guards(s: Dictionary) -> void:
	var base: Dictionary = _snapshot(s, "success")
	var spec: Dictionary = State.launch_spec(s)
	_check(spec.contract.has("tide_stations"), "chart fixture identity comes from launch_spec")
	var missing: Dictionary = base.duplicate(true)
	missing.erase("tide_survey")
	_reject(s, "settle", _payload(s, missing), "chart success requires survey completion")
	for value in [null, [], false, {}, {"completed": "2"}, {"completed": true},
			{"completed": NAN}, {"completed": INF}, {"completed": -INF},
			{"completed": spec.contract.tide_stations.size() - 1}, {"completed": spec.contract.tide_stations.size() + 1}]:
		_changed(s, "settle", base, "tide_survey", value, "chart success completion count and type")
	base.tide_survey.completed = float(spec.contract.tide_stations.size())
	base.tide_survey["public_extra"] = ["accepted"]
	_accept(s, "settle", _payload(s, base), "chart success retains integral-float completion and extra survey fields")
	for phase in ["approach", "return", "failed"]:
		var snap: Dictionary = _snapshot(s, phase)
		if phase == "failed":
			snap.overload = 1.0
			snap.fail_reason = "Explicit chart failure."
		var action: String = "settle" if phase == "failed" else "abandon"
		snap.erase("tide_survey")
		_accept(s, action, _payload(s, snap), "survey completion is success-only: missing survey")
		snap["tide_survey"] = {"completed": "unfinished"}
		_accept(s, action, _payload(s, snap), "survey completion is success-only: malformed survey")


func _precedence(s: Dictionary) -> void:
	var invalid: Dictionary = s.duplicate(true)
	invalid.version = 2
	var exhausted: Dictionary = s.duplicate(true)
	exhausted.revision = 1000000
	var dock: Dictionary = State.act(s, "recover_interrupted").state
	var ended: Dictionary = _setup(dock, "retreat")
	for action in ["settle", "abandon", "recover_interrupted"]:
		_reject(invalid, action, {}, "invalid state precedes payload guard", "远征档案无效，未作修改。")
		_reject(exhausted, action, {}, "revision limit precedes payload guard", "档案修订号已达上限。")
		_reject(dock, action, {}, "active requirement precedes payload guard", "没有可处理的出航；终态不能重复结算。")
		_reject(ended, action, {}, "ended campaign precedes active/payload guard", "远征已结束，请新开远征。")


func _changed(s: Dictionary, action: String, base: Dictionary, key: String, value: Variant, label: String) -> void:
	var snap: Dictionary = base.duplicate(true)
	snap[key] = value
	_reject(s, action, _payload(s, snap), label + " (" + key + ")")


func _reject(s: Dictionary, action: String, payload: Dictionary, label: String, message: String = "") -> void:
	_rejected_cases += 1
	var before: PackedByteArray = var_to_bytes(s)
	var input: PackedByteArray = var_to_bytes(payload)
	var result: Dictionary = State.act(s, action, payload)
	var expected_message: String = message if not message.is_empty() else (SETTLE_REJECTION if action == "settle" else ABANDON_REJECTION)
	_check(_shape(result), label + ": exact typed public result shape")
	_check(result.ok == false and result.message == expected_message, label + ": rejection and unchanged message precedence")
	_check(var_to_bytes(s) == before, label + ": complete original state unchanged")
	_check(var_to_bytes(result.state) == before, label + ": returned state preserves revision, active identity, resources, path, history and damage")
	_check(var_to_bytes(payload) == input, label + ": payload/snapshot preserved including nonfinite bytes")
	var again: Dictionary = State.act(s, action, payload)
	_check(var_to_bytes(again) == var_to_bytes(result), label + ": repeated rejection is identical")
	_mutate_returned(result.state)
	_check(var_to_bytes(s) == before and var_to_bytes(again.state) == before, label + ": nested returned data is deeply isolated")
	_check(var_to_bytes(payload) == input, label + ": returned mutation cannot alias the snapshot/payload")


func _accept(s: Dictionary, action: String, payload: Dictionary, label: String) -> Dictionary:
	_accepted_cases += 1
	var before: PackedByteArray = var_to_bytes(s)
	var input: PackedByteArray = var_to_bytes(payload)
	var expected: Dictionary = s.duplicate(true)
	var snap: Dictionary = payload.get("snapshot", {})
	var success: bool = action == "settle" and snap.phase == "success"
	var credits: int = 0
	var parts: int = 0
	if success:
		var contract: Dictionary = State.launch_spec(s).contract
		credits = floori(float(contract.reward) * float(snap.cargo_integrity) / 100.0)
		parts = int(contract.parts_reward)
		expected.path.append(s.active.offer_id)
		expected.sector = int(expected.path.size() / 2) + 1
		expected.leg = expected.path.size() % 2
	var hull_source: float = float(s.active.hull) if action == "recover_interrupted" else float(snap.hull)
	var battery_source: float = float(s.active.battery) if action == "recover_interrupted" else float(snap.battery)
	expected.hull = maxf(0.0, hull_source - (0.0 if success else (8.0 if action == "settle" else 15.0)))
	expected.battery = maxf(0.0, battery_source - (0.0 if action == "settle" else 20.0))
	expected.credits = int(s.credits) + credits
	expected.parts = int(s.parts) + parts
	expected.pressure = int(s.pressure) + (1 if success else 2)
	expected.status = "dock"
	expected.active = {}
	expected.revision = int(s.revision) + 1
	var event: Dictionary = {"event": action, "offer_id": s.active.offer_id, "token": s.active.token,
		"outcome": String(snap.phase) if action == "settle" else "interrupted", "credits_delta": credits,
		"parts_delta": parts, "hull": expected.hull, "battery": expected.battery, "pressure": expected.pressure}
	if s.has("damage_control"):
		expected.damage_control = {"breach": minf(3.0, float(s.active.damage_control.breach) + 0.35), "kits": 0} if action == "recover_interrupted" else {"breach": float(snap.damage_control.breach), "kits": int(snap.damage_control.kits)}
		event["damage_control"] = expected.damage_control.duplicate(true)
	expected.history.append(event)
	var result: Dictionary = State.act(s, action, payload)
	_check(_shape(result) and result.ok == true, label + ": accepted with unchanged typed return shape")
	_check(var_to_bytes(result.state) == var_to_bytes(expected), label + ": exact independently expected state/resources/consequences")
	_check(State.validate(result.state) and int(result.state.version) == 1, label + ": valid v1 output")
	_check(int(result.state.revision) == int(s.revision) + 1 and result.state.history.size() == s.history.size() + 1, label + ": one revision and one history event")
	_check(var_to_bytes(s) == before and var_to_bytes(payload) == input, label + ": all caller-owned state and payload bytes unchanged")
	var accepted: Dictionary = result.state.duplicate(true)
	_mutate_returned(result.state)
	_check(var_to_bytes(s) == before and var_to_bytes(payload) == input and var_to_bytes(accepted) == var_to_bytes(expected), label + ": accepted nested state and damage do not alias caller data")
	return accepted


func _mutate_returned(s: Dictionary) -> void:
	s.path.append("returned-copy-only")
	s.owned.clear()
	s.equipped.clear()
	s.history[0].credits_delta = -999
	if not s.active.is_empty():
		s.active.path.append("returned-active-only")
		s.active.loadout.clear()
		if s.active.has("damage_control"):
			s.active.damage_control.kits = -1
	if s.has("damage_control"):
		s.damage_control.breach = -1.0
		s.history.back().damage_control.kits = -1


func _setup(s: Dictionary, action: String, payload: Dictionary = {}) -> Dictionary:
	var result: Dictionary = State.act(s, action, payload)
	_check(result.ok == true and State.validate(result.state), "valid normal fixture action " + action)
	return result.state


func _shape(result: Dictionary) -> bool:
	return result.size() == 3 and result.has_all(["ok", "state", "message"]) and result.ok is bool and result.state is Dictionary and result.message is String


static func _neighbor(value: float, higher: bool) -> float:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(8)
	if value == 0.0:
		bytes.encode_u64(0, 1)
		return bytes.decode_double(0) if higher else -bytes.decode_double(0)
	bytes.encode_double(0, value)
	bytes.encode_u64(0, bytes.decode_u64(0) + (1 if higher else -1))
	return bytes.decode_double(0)


func _check(condition: bool, message: String) -> void:
	_checks += 1
	if not condition:
		_failures += 1
		print("FAIL Stage68 snapshot payload guards: " + message)
