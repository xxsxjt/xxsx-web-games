extends SceneTree
## Deliberate State rule inputs, not simulated deliveries or desktop play.

const State = preload("res://src/expedition_state.gd")
const Catalog = preload("res://src/expedition_catalog.gd")
const Damage = preload("res://src/damage_control.gd")
var _checks: int = 0
var _failures: int = 0


func _init() -> void:
	for damage_enabled in [false, true]:
		_campaign(damage_enabled)
	print("Stormline Stage67 expedition success terminal integrity: %d checks, %d failures; pure State rule fixtures, NOT natural driving or desktop play." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _campaign(damage_enabled: bool) -> void:
	var s: Dictionary = State.new_campaign(damage_enabled)
	s = _setup(s, "buy", {"module_id": "tow"})
	s = _setup(s, "equip", {"module_id": "tow"})
	if damage_enabled:
		s = _setup(s, "prepare_kit")
	for deployment in range(6):
		var choices: Array = State.offers(s)
		_check(not choices.is_empty(), "campaign has its next legal offer")
		if choices.is_empty():
			return
		var offer: Dictionary = choices[0]
		# Include the existing chart completion requirement in the legitimate journey.
		if deployment == 2:
			for choice in choices:
				if String(choice.id).contains("-chart-"):
					offer = choice
		s = _setup(s, "launch", {"offer_id": offer.id})
		var snap: Dictionary = _success(s)
		if deployment in [0, 5]:
			_boundaries(s, snap)
			var reason: Dictionary = snap.duplicate(true)
			reason.fail_reason = "Failure reason cannot accompany success."
			_result(s, reason, false, "otherwise valid success with failure reason")
			_rejected_copy(s, snap)
		var paid: Dictionary = _result(s, snap, true, "ordinary successful delivery")
		if not paid.ok:
			return
		s = paid.state
	_check(s.status == "completed" and s.path.size() == 6, "six valid deliveries still complete the expedition")
	_check(s.has("damage_control") == damage_enabled and int(s.version) == 1, "legacy and damage-enabled v1 formats preserved")


func _boundaries(s: Dictionary, base: Dictionary) -> void:
	var contract: Dictionary = State.launch_spec(s).contract
	# Exact production failure boundaries, independent of its predicate implementation.
	var boundaries: Array = [
		["overload", 1.0], ["hull", 0.0], ["battery", 0.0],
		["cargo_integrity", 0.0], ["time", float(contract.deadline)]
	]
	if s.has("damage_control"):
		boundaries.append(["water", 100.0])
	for boundary in boundaries:
		var key: String = String(boundary[0])
		var limit: float = float(boundary[1])
		var zero_limit: bool = limit == 0.0
		for side in [-1, 0, 1]:
			var value: float = limit if side == 0 else _neighbor(limit, side > 0)
			_check(value == limit if side == 0 else (value < limit if side < 0 else value > limit), key + " exact adjacent float fixture")
			var snap: Dictionary = base.duplicate(true)
			if key == "water":
				snap.damage_control.water = value
				snap.damage_control.propulsion_response = 1.0 - value * Damage.PROPULSION_WATER_FACTOR
				snap.damage_control.propulsion_energy_multiplier = 1.0 + value * Damage.PROPULSION_WATER_FACTOR
			else:
				snap[key] = value
			var label: String = "%s side=%d damage=%s path=%d" % [key, side, s.has("damage_control"), s.path.size()]
			var success_ok: bool = side > 0 if zero_limit else side < 0
			_result(s, snap, success_ok, "success " + label)
			snap.phase = "failed"
			snap.fail_reason = "Explicit terminal failure rule fixture."
			# Adjacent negatives and overload/water above their range are invalid
			# even for failure. Time just above the deadline is still in its range.
			var failure_ok: bool = side == 0 or (key == "time" and side > 0)
			_result(s, snap, failure_ok, "failed " + label)
			if side == 0:
				snap.fail_reason = ""
				_result(s, snap, false, "failed threshold without reason " + label)
		# Return/abandon keeps its strict nonterminal side of the same boundary.
		if key == "overload":
			for value in [_neighbor(limit, false), limit]:
				var returning: Dictionary = base.duplicate(true)
				returning.phase = "return"
				returning.dock = 0.0
				returning.overload = value
				var before: Dictionary = s.duplicate(true)
				var abandoned: Dictionary = State.act(s, "abandon", {"token": s.active.token, "snapshot": returning})
				_check(bool(abandoned.ok) == (value < limit), "abandon overload boundary unchanged")
				_check(s == before, "abandon does not mutate active input")
				if not abandoned.ok:
					_check(abandoned.state == before, "terminal overload cannot create partial abandonment")


func _success(s: Dictionary) -> Dictionary:
	var spec: Dictionary = State.launch_spec(s)
	var snap: Dictionary = {
		"expedition_token": spec.token, "offer_id": spec.offer_id,
		"contract_id": spec.contract.base_contract, "phase": "success",
		"hull": float(s.active.hull) - 2.0, "battery": float(s.active.battery) - 3.0,
		"cargo_integrity": 88.0, "time": float(spec.contract.deadline) * 0.5,
		"scanned": true, "tow_attached": true, "dock": 1.0,
		"overload": 0.0, "fail_reason": ""
	}
	if spec.contract.has("tide_stations"):
		snap["tide_survey"] = {"completed": spec.contract.tide_stations.size()}
	if s.has("damage_control"):
		snap["damage_control"] = Damage.new(s.active.damage_control).snapshot()
	return snap


func _result(s: Dictionary, snap: Dictionary, accepted: bool, label: String) -> Dictionary:
	var before: Dictionary = s.duplicate(true)
	var sample: Dictionary = snap.duplicate(true)
	var result: Dictionary = State.act(s, "settle", {"token": s.active.token, "snapshot": snap})
	_check(bool(result.ok) == accepted, label + ": acceptance")
	_check(result.size() == 3 and result.has_all(["ok", "state", "message"]) and result.message is String, label + ": unchanged public return shape")
	_check(s == before and snap == sample, label + ": state and snapshot inputs deeply unchanged")
	if not accepted:
		# Full dictionary equality covers economy, revision, active contract/token,
		# path/sector/leg/status, history, modules and optional persistent damage.
		_check(result.state == before, label + ": rejection returns the complete original state without partial settlement")
	elif result.ok:
		var after: Dictionary = result.state
		var success: bool = snap.phase == "success"
		var offer: Dictionary = Catalog.build_contract(s.active.offer_id, int(s.active.pressure), s.path)
		var credits: int = floori(float(offer.reward) * float(snap.cargo_integrity) / 100.0) if success else 0
		var parts: int = int(offer.parts_reward) if success else 0
		_check(int(after.credits) == int(before.credits) + credits and int(after.parts) == int(before.parts) + parts, label + ": exact reward or no failure reward")
		_check(after.hull == (float(snap.hull) if success else maxf(0.0, float(snap.hull) - State.FAILED_HULL_LOSS)) and after.battery == snap.battery, label + ": actual resources and original failure rescue loss")
		var path: Array = before.path.duplicate()
		if success:
			path.append(before.active.offer_id)
		_check(after.path == path and int(after.sector) == mini(3, int(path.size() / 2) + 1) and int(after.leg) == (1 if path.size() == 6 else path.size() % 2), label + ": exact path and sector progression")
		_check(after.status == ("completed" if path.size() == 6 else "dock") and after.active.is_empty() and int(after.revision) == int(before.revision) + 1 and after.deployment == before.deployment, label + ": one terminal transition and revision")
		_check(int(after.pressure) == mini(99, int(before.pressure) + (State.SUCCESS_PRESSURE if success else State.FAILED_PRESSURE)), label + ": unchanged outcome pressure")
		var history: Array = before.history.duplicate(true)
		var event: Dictionary = {"event": "settle", "offer_id": before.active.offer_id, "token": before.active.token,
			"outcome": snap.phase, "credits_delta": credits, "parts_delta": parts,
			"hull": after.hull, "battery": after.battery, "pressure": after.pressure}
		if before.has("damage_control"):
			event["damage_control"] = Damage.persistent(snap.damage_control)
			_check(after.damage_control == event.damage_control, label + ": existing damage projection")
		history.append(event)
		while history.size() > State.HISTORY_LIMIT:
			history.pop_front()
		_check(after.history == history, label + ": one exact settlement event and intact prior history")
		_check(State.validate(after) and after.owned == before.owned and after.equipped == before.equipped and after.campaign_id == before.campaign_id, label + ": valid v1 state and unchanged identity/loadout")
	return result


func _rejected_copy(s: Dictionary, base: Dictionary) -> void:
	var snap: Dictionary = base.duplicate(true)
	snap.overload = 1.0
	var before: Dictionary = s.duplicate(true)
	var first: Dictionary = _result(s, snap, false, "audited overload threshold")
	var again: Dictionary = State.act(s, "settle", {"token": s.active.token, "snapshot": snap})
	_check(first == again, "repeated invalid success stays rejected without payout or progress")
	first.state.active.loadout.clear()
	first.state.path.append("mutated-return")
	first.state.history[0].credits_delta = 999
	first.state.owned.clear()
	if first.state.has("damage_control"):
		first.state.damage_control.kits = 0
	_check(s == before and again.state == before, "rejected returned state cannot alias active contract, path, history, loadout or damage")


func _setup(s: Dictionary, action: String, payload: Dictionary = {}) -> Dictionary:
	var result: Dictionary = State.act(s, action, payload)
	_check(bool(result.ok), "legal campaign setup " + action)
	return result.state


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
		print("FAIL Stage67 expedition success terminal integrity: " + message)
