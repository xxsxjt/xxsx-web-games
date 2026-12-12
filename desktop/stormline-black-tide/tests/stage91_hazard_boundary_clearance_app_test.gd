extends SceneTree
## Real HUD.present/radar/native signals in a headless SubViewport.
## Snapshot movement, geometry, mouse events and delayed callbacks are synthetic.
const HUD = preload("res://src/storm_hud.gd")
const Sim = preload("res://src/storm_sim.gd")
const State = preload("res://src/expedition_state.gd")
const Readout = preload("res://src/radar_contact_readout.gd")
const Boundary = preload("res://src/radar_hazard_boundary.gd")
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage91 app: " + note)

func _empty(hud: CanvasLayer, note: String) -> void:
	var radar: Control = hud.get("_radar")
	var label: Label = hud.get("_hazard_boundary")
	_check(radar.hazard_boundary_readout() == {"status": "unavailable", "text": "圈边界读数不可用"}, note + " exact unavailable")
	_check(label.text == "" and label.tooltip_text == "", note + " supplementary caption and tooltip clear")
	_check(label.visible, note + " row remains allocated")

func _sync(hud: CanvasLayer, note: String) -> Dictionary:
	var radar: Control = hud.get("_radar")
	var picker: OptionButton = hud.get("_contact_pick")
	var label: Label = hud.get("_hazard_boundary")
	var selected: Dictionary = radar.contact_readout()
	var snapshot: Dictionary = radar.get("_snapshot")
	var before: PackedByteArray = var_to_bytes(snapshot)
	var boundary: Dictionary = radar.hazard_boundary_readout()
	_check(boundary.status == "valid", note + " boundary valid")
	var original = Readout.new()
	_check(original.select(snapshot, selected.id) == selected, note + " original contact dictionary retained")
	_check(radar.tooltip_text == selected.text and picker.tooltip_text == selected.text, note + " both original tooltips retain center readout")
	_check(boundary == Boundary.evaluate(selected, snapshot.position), note + " same resolved contact and owned ship")
	_check(label.text == boundary.text and label.tooltip_text == boundary.tooltip, note + " signal refresh synchronizes supplementary row")
	_check(label.tooltip_text.begins_with(selected.name + "\n") and "不是船体净距" in label.tooltip_text, note + " complete Unicode public-circle explanation")
	_check(var_to_bytes(snapshot) == before, note + " measurement read leaves snapshot untouched")
	var second: Dictionary = radar.hazard_boundary_readout()
	boundary.text = "mutated caller result"
	_check(radar.hazard_boundary_readout() == second, note + " independent radar return containers")
	return second

func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless only")
	_check(Sim.CONTRACTS.keys() == ["black-tide", "needle-bank", "cross-current"], "three exact quickplay contracts")
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(1440, 900)
	root.add_child(viewport)
	var hud := HUD.new()
	viewport.add_child(hud)
	hud.configure(Sim.CONTRACTS, {})
	var radar: Control = hud.get("_radar")
	var picker: OptionButton = hud.get("_contact_pick")
	var sim := Sim.new()
	for id: String in Sim.CONTRACTS:
		sim.reset(id)
		var model: PackedByteArray = var_to_bytes(sim.snapshot())
		var view: Dictionary = sim.snapshot().duplicate(true)
		view.screen = "running"
		hud.present(view)
		var input_before: PackedByteArray = var_to_bytes(view)
		picker.item_selected.emit(3) # Real native signal; programmatic selection.
		var initial: Dictionary = _sync(hud, "real contract " + id)
		_check(var_to_bytes(view) == input_before, "caller snapshot immutable " + id)
		var range_text: String = hud.get("_ranges").text
		var projection: PackedByteArray = var_to_bytes(radar.projection())
		var original: Dictionary = radar.contact_readout()
		_check(original.name == view.hazards[0].name, "picker selects actual published hazard " + id)
		_check(hud.get("_ranges").text == range_text and var_to_bytes(radar.projection()) == projection, "selection leaves survey/range/plot projection unchanged " + id)
		view.position = Vector2(view.position) + Vector2(1, -2) # Synthetic movement only.
		hud.present(view)
		var moved: Dictionary = _sync(hud, "snapshot movement " + id)
		_check(moved.name == initial.name and moved.signed_clearance_m != initial.signed_clearance_m, "movement refreshes stable selection " + id)
		view.screen = "paused"
		hud.present(view)
		_check(_sync(hud, "paused " + id) == moved, "pause keeps same geometry " + id)
		view.screen = "running"
		hud.present(view)
		_check(_sync(hud, "resumed " + id) == moved, "resume keeps same geometry " + id)
		await _layouts(viewport, hud, view)
		_check(var_to_bytes(sim.snapshot()) == model, "all HUD actions preserve actual model fingerprint " + id)
	await _lifecycle(hud, sim.snapshot().duplicate(true))
	for enabled: bool in [false, true]:
		var state: Dictionary = State.new_campaign(enabled)
		var before: PackedByteArray = var_to_bytes(state)
		var encoded: String = JSON.stringify(state)
		var restored: Dictionary = JSON.parse_string(encoded)
		_check(State.validate(state) and State.validate(restored), "legacy/explicit damage-control v1 JSON validate")
		var view: Dictionary = sim.snapshot().duplicate(true)
		view.screen = "running"
		view.expedition_ui = true
		view.expedition = state.duplicate(true) # Read-only fixture, no launch/save.
		view.expedition.profile = {"thrust": 1.0, "rating": 1.0, "sensors": 1.0}
		view.expedition.name = "远征投影"
		view.expedition.loadout = []
		hud.present(view)
		picker.item_selected.emit(3)
		_sync(hud, "v1 projection enabled=" + str(enabled))
		hud.get("_contact_clear").pressed.emit()
		_empty(hud, "v1 clear")
		_check(var_to_bytes(state) == before and JSON.stringify(state) == encoded, "no state/history/economic/projection mutation")
		_check(JSON.stringify(restored) == encoded and state.version == 1 and state.has("damage_control") == enabled, "v1 JSON and optional extension preserved exactly")
	viewport.free()
	await process_frame
	print("PASS stage91_hazard_boundary_clearance_app checks=%d failures=%d; real HUD/radar/native signals; synthetic geometry/movement/mouse/delayed callbacks; headless bounds only, no desktop rendering or human acceptance" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _lifecycle(hud: CanvasLayer, base: Dictionary) -> void:
	var radar: Control = hud.get("_radar")
	var picker: OptionButton = hud.get("_contact_pick")
	var view: Dictionary = base.duplicate(true)
	view.screen = "running"
	view.phase = "approach"
	view.time = 5.0
	view.scanned = false
	view.target_visible = true
	view.position = Vector2.ZERO
	view.harbor = Vector2(0, 40)
	view.beacon = Vector2(40, 0)
	view.cargo_position = Vector2(30, 0)
	var a: Dictionary = {"kind": "reef", "name": "北岸礁・Δ🧭", "position": Vector2(0, -10), "radius": 3.0}
	var b: Dictionary = {"kind": "current", "name": "东流", "position": Vector2(20, 0), "radius": 6.0}
	view.hazards = [a.duplicate(true), b.duplicate(true)]
	hud.present(view)
	picker.item_selected.emit(3)
	_check(radar.contact_readout().text == "北岸礁・Δ🧭 · 船距10.0m · 北基准000°", "literal original center-distance text unchanged")
	_check(_sync(hud, "synthetic outside").signed_clearance_m == 7.0, "literal 7m boundary clearance")
	var snapshot: Dictionary = radar.get("_snapshot").duplicate(true)
	snapshot.position = Vector2(0, -2)
	radar.set_snapshot(snapshot) # Snapshot-only movement: no HUD.present call.
	_check(_sync(hud, "radar snapshot-only movement").signed_clearance_m == 5.0, "movement signal updates label")
	var accepted: Dictionary = radar.hazard_boundary_readout()
	snapshot.position = Vector2.ZERO
	snapshot.hazards[0].name = "caller overwrite"
	_check(radar.hazard_boundary_readout() == accepted, "radar deep ownership retained")
	hud.present(view)
	var frozen: Callable = hud.get("_contact_picker_callback")
	picker.get_popup().popup() # Headless native popup, not OS interaction.
	view.hazards = [b.duplicate(true), a.duplicate(true)]
	hud.present(view)
	picker.item_selected.emit(3)
	_check(_sync(hud, "reorder while native popup open").id == "hazard:1", "frozen row resolves original semantic identity")
	picker.get_popup().hide()
	await process_frame
	view.hazards = [b.duplicate(true)]
	hud.present(view)
	_empty(hud, "selected hazard removed")
	_check(radar.contact_readout() == Readout.unavailable() and radar.tooltip_text == "接触读数不可用" and picker.tooltip_text == "选择公开接触", "original exact unavailable and tooltip contracts")
	view.hazards = [a.duplicate(true), b.duplicate(true)]
	hud.present(view)
	_empty(hud, "reappearance cannot rebind")
	frozen.call(3) # Synthetic delayed explicit activation, same context.
	_sync(hud, "same-context callback uses semantic handle")
	view.hazards = [a.duplicate(true), a.duplicate(true)]
	hud.present(view)
	_empty(hud, "duplicate identity ambiguity")
	_check(radar.select_contact("hazard:0") == Readout.unavailable(), "selector remains sole rejection authority")
	view.hazards = [a.duplicate(true), b.duplicate(true)]
	hud.present(view)
	for key: String in ["scanned", "target_visible"]:
		picker.item_selected.emit(3)
		var fault: Dictionary = view.duplicate(true)
		fault[key] = "false"
		hud.present(fault)
		_empty(hud, "invalid disclosure " + key)
		_check(radar.contact_readout() == Readout.unavailable() and picker.disabled, "original disclosure rejection " + key)
		hud.present(view)
		_empty(hud, "disclosure recovery requires reselection")
	for index: int in [1, 2]:
		picker.item_selected.emit(3)
		picker.item_selected.emit(index)
		_empty(hud, "nonhazard harbor/beacon")
		_check(radar.tooltip_text == radar.contact_readout().text and picker.tooltip_text == radar.tooltip_text, "original nonhazard tooltips remain center readings")
	view.scanned = true
	view.target_visible = false
	hud.present(view)
	picker.item_selected.emit(3)
	picker.item_selected.emit(2)
	_empty(hud, "nonhazard cargo trace")
	_check(radar.contact_readout().name == "舱迹" and picker.tooltip_text == radar.contact_readout().text, "original cargo trace contract")
	view.target_visible = true
	hud.present(view)
	_empty(hud, "nonhazard visible cargo")
	_check(radar.contact_readout().name == "回收舱", "visible cargo original contact unchanged")
	picker.item_selected.emit(3)
	hud.get("_contact_clear").pressed.emit()
	_empty(hud, "native clear signal")
	_check(radar.tooltip_text == "接触读数不可用" and picker.tooltip_text == "选择公开接触", "clear preserves both original tooltips")
	view.scanned = false
	hud.present(view)
	await process_frame
	var chart: Dictionary = radar.projection().chart
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = Vector2(chart.center) + (Vector2(a.position) - Vector2(chart.origin)) * float(chart.scale)
	radar._gui_input(mouse) # Synthetic mouse through original entry point.
	_check(_sync(hud, "synthetic chart mouse").name == a.name, "chart selection drives same label")
	var stale: Callable = hud.get("_contact_picker_callback")
	var old_handle: Dictionary = radar.contact_choices()[2].handle.duplicate(true)
	view.time = 0.0 # Synthetic existing lifecycle reset.
	hud.present(view)
	_empty(hud, "new voyage context")
	picker.item_selected.emit(4)
	accepted = _sync(hud, "new valid selection")
	stale.call(3) # Synthetic old-context callback.
	_check(radar.select_contact_handle(old_handle) == Readout.unavailable(), "old-context handle rejected")
	_check(_sync(hud, "after stale callback") == accepted, "old callback cannot overwrite newer boundary selection")
	for screen: String in ["briefing", "debrief", "archive"]:
		view.screen = screen
		hud.present(view)
		_empty(hud, "non-live " + screen)
		_check(radar.contact_readout() == Readout.unavailable(), "non-live original selector clears")
		view.screen = "running"
		hud.present(view)
		picker.item_selected.emit(3)
	for phase: String in ["success", "failed"]:
		view.phase = phase
		hud.present(view)
		_empty(hud, "terminal " + phase)
		_check(radar.contact_choices().is_empty(), "terminal does not refill choices")
		view.phase = "approach"
		hud.present(view)
		picker.item_selected.emit(3)
	radar.reset_contact_context()
	_empty(hud, "direct context reset")
	_check(radar.tooltip_text == "" and picker.tooltip_text == "选择公开接触", "reset original tooltips unchanged")

func _layouts(viewport: SubViewport, hud: CanvasLayer, base: Dictionary) -> void:
	var picker: OptionButton = hud.get("_contact_pick")
	var radar: Control = hud.get("_radar")
	var label: Label = hud.get("_hazard_boundary")
	var box: VBoxContainer = label.get_parent()
	var card: Control = box.get_parent()
	var long_name: String = "长名称・Δοκιμή・潮汐・北岸礁🧭".repeat(12)
	for expedition: bool in [false, true]:
		var view: Dictionary = base.duplicate(true)
		view.screen = "running"
		view.phase = "approach"
		view.hazards[0].name = long_name
		view.expedition_ui = expedition
		if expedition:
			view.expedition = {"name": "合成远征布局", "loadout": [], "profile": {"thrust": 1.0, "rating": 1.0, "sensors": 1.0}}
		for dimensions: Vector2i in [Vector2i(960, 600), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
			viewport.size = dimensions
			hud.present(view)
			hud.get("_contact_clear").pressed.emit()
			for frame: int in range(4):
				await process_frame
			var empty_size: Vector2 = card.size
			var empty_height: float = label.size.y
			var ranges: String = hud.get("_ranges").text
			picker.item_selected.emit(3)
			for frame: int in range(3):
				await process_frame
			var tag: String = str(dimensions) + " expedition=" + str(expedition) + " " + String(view.contract_id)
			_sync(hud, "layout " + tag)
			_check(card.size == empty_size and label.size.y == empty_height, "selection never resizes card/row " + tag)
			_check(label.size.y == 18.0 and float(box.get_theme_constant("separation")) + label.size.y == 24.0, "fixed <=24 logical pixels including gap " + tag)
			_check(label.get_index() == picker.get_parent().get_index() + 1 and radar.get_index() == label.get_index() + 1, "native label directly below picker before radar")
			var cross: bool = view.contract_id == "cross-current"
			var expected_height: float = (194.0 if cross else 238.0) - (44.0 if expedition else 0.0) - (38.0 if cross or expedition else 0.0) - 24.0
			_check(radar.custom_minimum_size.y == expected_height and float(radar.projection().chart.radius) >= 18.0, "same row budget deducted, readable chart radius " + tag)
			_check(label.clip_text and label.max_lines_visible == 1 and label.autowrap_mode == TextServer.AUTOWRAP_OFF and label.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS, "clipped single-line label")
			_check(label.tooltip_text.begins_with(long_name + "\n") and picker.get_popup().get_item_tooltip(3) == "1 · " + long_name, "complete Unicode tooltip and original popup tooltip")
			_check(hud.get("_ranges").text == ranges, "existing range and survey rows retained")
			_check(not label.get_global_rect().intersects(radar.get_global_rect()) and not label.get_global_rect().intersects(picker.get_global_rect()), "row/control non-overlap")
			_check(card.get_global_rect().encloses(label.get_global_rect()) and card.get_global_rect().encloses(radar.get_global_rect()), "chart owns row and radar bounds")
			var bounds := Rect2(Vector2.ZERO, Vector2(dimensions))
			var panels: Array[Control] = []
			for child: Node in hud.get("_live").get_children():
				if child is Control and child.visible:
					panels.append(child)
			for panel: Control in panels:
				_check(bounds.encloses(panel.get_global_rect()), "live panel bounds " + tag)
			for a: int in range(panels.size()):
				for b: int in range(a + 1, panels.size()):
					_check(not panels[a].get_global_rect().intersects(panels[b].get_global_rect()), "live panels separated " + tag)
			hud.get("_contact_clear").pressed.emit()
			await process_frame
			_check(card.size == empty_size and label.size.y == empty_height, "clear preserves chart geometry " + tag)
