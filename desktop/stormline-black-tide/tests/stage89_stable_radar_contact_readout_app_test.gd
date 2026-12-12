extends SceneTree
const HUD = preload("res://src/storm_hud.gd")
const Sim = preload("res://src/storm_sim.gd")
const State = preload("res://src/expedition_state.gd")
const Cases = preload("res://tests/stage89_stable_radar_contact_readout_test.gd")
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage89 app: " + note)

func _closed(result: Dictionary, note: String) -> void:
	_check(result == {"status": "unavailable", "text": "接触读数不可用"}, note + " no leaked fields")

func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless only")
	_check(Sim.CONTRACTS.keys() == ["black-tide", "needle-bank", "cross-current"], "exactly three original quickplay contracts")
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(1440, 900)
	root.add_child(viewport)
	var hud := HUD.new()
	viewport.add_child(hud)
	hud.configure(Sim.CONTRACTS, {})
	var radar: Control = hud.get("_radar")
	var sim := Sim.new()
	for id: String in Sim.CONTRACTS:
		sim.reset(id)
		var model: PackedByteArray = var_to_bytes(sim.snapshot())
		var view: Dictionary = sim.snapshot().duplicate(true)
		view.screen = "running"
		hud.present(view)
		var selected: Dictionary = radar.select_contact("hazard:0")
		_check(selected.status == "valid" and selected.name == view.hazards[0].name, "HUD public path selects real hazard " + id)
		var first: Dictionary = view.hazards.pop_front()
		view.hazards.append(first)
		hud.present(view)
		_check(radar.contact_readout().name == first.name and radar.contact_readout().id == "hazard:%d" % (view.hazards.size() - 1), "HUD reorder tracks identity " + id)
		_check(radar.tooltip_text == radar.contact_readout().text, "same readout drives native tooltip")
		view.hazards.pop_back()
		hud.present(view)
		_closed(radar.contact_readout(), "HUD removal " + id)
		view = sim.snapshot().duplicate(true)
		view.screen = "running"
		hud.present(view)
		_closed(radar.contact_readout(), "HUD reappearance cannot rebind silently")
		for key: String in ["scanned", "target_visible"]:
			for raw: Variant in Cases.malformed():
				var fault: Dictionary = view.duplicate(true)
				fault[key] = raw
				var before: PackedByteArray = var_to_bytes(fault)
				radar.select_contact("hazard:0")
				hud.present(fault)
				_closed(radar.contact_readout(), "HUD invalid refresh " + key)
				_closed(radar.select_contact("harbor"), "HUD unrelated contact still validates " + key)
				_check(radar.projection().cargo.is_empty(), "radar never discloses malformed target")
				_check(not radar.get("_snapshot").has("cargo_position"), "HUD filters hidden cargo")
				_check(var_to_bytes(fault) == before, "HUD input unchanged")
				await process_frame
				hud.present(view)
		for scanned: Variant in Cases.malformed():
			var fault: Dictionary = view.duplicate(true)
			fault.scanned = scanned
			fault.target_visible = {"hidden": true}
			hud.present(fault)
			_closed(radar.select_contact("hazard:0"), "both invalid through existing HUD")
			_closed(radar.select_contact("missing"), "both invalid and missing selection through HUD")
			await process_frame
		view = sim.snapshot().duplicate(true)
		view.screen = "running"
		view.scanned = true
		view.target_visible = false
		hud.present(view)
		_check(radar.select_contact("cargo").name == "舱迹" and not radar.projection().cargo.filled, "valid hidden visual target retains existing sonar trace")
		view.target_visible = true
		hud.present(view)
		_check(radar.contact_readout().name == "回收舱" and radar.projection().cargo.filled, "valid visibility refresh compatibility")
		_check(var_to_bytes(sim.snapshot()) == model, "all presentation leaves actual simulation unchanged " + id)
		var isolated: Dictionary = view.duplicate(true)
		hud.present(isolated)
		radar.select_contact("hazard:0")
		var accepted: Dictionary = radar.contact_readout()
		isolated.hazards[0].name = "caller mutation"
		_check(radar.contact_readout() == accepted, "existing radar snapshot deep ownership")
	for damage: bool in [false, true]:
		var state: Dictionary = State.new_campaign(damage)
		var before: PackedByteArray = var_to_bytes(state)
		_check(State.validate(state) and State.validate(JSON.parse_string(JSON.stringify(state))), "legacy/opt-in v1 projection roundtrip")
		hud.present(sim.snapshot())
		radar.select_contact("harbor")
		_check(var_to_bytes(state) == before and state.version == 1 and state.has("damage_control") == damage, "readout adds no persistent fields")
	viewport.free()
	await process_frame
	print("PASS stage89_stable_radar_contact_readout_app checks=%d failures=%d; public HUD.present/radar entry, synthetic headless projection, no human rendering acceptance" % [checks, failures])
	quit(0 if failures == 0 else 1)
