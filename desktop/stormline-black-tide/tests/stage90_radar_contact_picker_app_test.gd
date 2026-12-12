extends SceneTree
## Real HUD.present and native signal dispatch in a headless SubViewport.
## Overlap, lifecycle anomalies and delayed callbacks are synthetic fault injection.
const HUD = preload("res://src/storm_hud.gd")
const Sim = preload("res://src/storm_sim.gd")
const State = preload("res://src/expedition_state.gd")
const Pure = preload("res://tests/stage90_radar_contact_picker_test.gd")
var checks: int = 0
var failures: int = 0
var signals: int = 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage90 app: " + note)

func _closed(result: Dictionary, note: String) -> void:
	_check(result == {"status": "unavailable", "text": "接触读数不可用"}, note)

func _sync(hud: CanvasLayer, expected: String) -> void:
	var radar: Control = hud.get("_radar")
	var picker: OptionButton = hud.get("_contact_pick")
	var result: Dictionary = radar.contact_readout()
	_check(result.status == "valid" and result.name == expected, "shared readout " + expected)
	_check(radar.tooltip_text == result.text and picker.tooltip_text == result.text, "native tooltips share selected readout")
	_check(picker.selected > 0 and picker.get_item_text(picker.selected).ends_with(expected), "closed picker synchronized")
	_check(radar.selection_outline().visible, "outline projects a drawn marker")

func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless only")
	_check(Sim.CONTRACTS.keys() == ["black-tide", "needle-bank", "cross-current"], "exact quickplay catalog")
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(1440, 900)
	root.add_child(viewport)
	var hud := HUD.new()
	viewport.add_child(hud)
	hud.configure(Sim.CONTRACTS, {})
	var radar: Control = hud.get("_radar")
	var picker: OptionButton = hud.get("_contact_pick")
	picker.item_selected.connect(func(_index: int) -> void: signals += 1)
	var sim := Sim.new()
	for id: String in Sim.CONTRACTS:
		sim.reset(id)
		var fingerprint: PackedByteArray = var_to_bytes(sim.snapshot())
		var view: Dictionary = sim.snapshot().duplicate(true)
		view.screen = "running"
		hud.present(view)
		await process_frame
		_check(picker.item_count == 3 + view.hazards.size() and picker.selected == 0, "real snapshot choices without auto-select " + id)
		var callback: Callable = hud.get("_contact_picker_callback")
		var emitted: int = signals
		for repeat: int in range(4):
			hud.present(view)
		_check(hud.get("_contact_picker_callback") == callback and signals == emitted and picker.selected == 0, "identical refresh retains popup mapping and emits no selection")
		picker.item_selected.emit(3) # Programmatic native selection callback, not physical click.
		_sync(hud, view.hazards[0].name)
		var selected: Dictionary = radar.contact_readout()
		for repeat: int in range(3):
			hud.present(view)
		_check(radar.contact_readout() == selected and hud.get("_contact_picker_callback") == callback, "identical refresh keeps semantic choice")
		view.screen = "paused"
		hud.present(view)
		_sync(hud, view.hazards[0].name)
		view.screen = "running"
		hud.present(view)
		_sync(hud, view.hazards[0].name)
		# Existing _gui_input virtual path, with a synthetic local mouse event.
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		var chart: Dictionary = radar.projection().chart
		click.position = Vector2(chart.center) + (Vector2(view.harbor) - Vector2(chart.origin)) * float(chart.scale)
		radar._gui_input(click)
		_sync(hud, "港口")
		hud.get("_contact_clear").pressed.emit()
		_closed(radar.contact_readout(), "native clear does not select another contact")
		_check(picker.selected == 0 and not radar.selection_outline().visible, "clear picker and outline")
		view.scanned = true
		view.target_visible = false
		hud.present(view)
		picker.item_selected.emit(2)
		_sync(hud, "舱迹")
		_check(radar.selection_outline().position == radar.projection().cargo.plotted, "cargo outline uses actual marker projection")
		view.target_visible = true
		hud.present(view)
		_sync(hud, "回收舱")
		view.cargo_position = Vector2(5000, -5000)
		hud.present(view)
		_check(radar.projection().cargo.clipped and radar.selection_outline().position == radar.projection().cargo.plotted, "outline shares clipped edge cargo marker")
		_check(var_to_bytes(sim.snapshot()) == fingerprint, "real model snapshot fingerprint unchanged " + id)
		await _overlap_and_lifecycle(hud, view)
		await _layout(viewport, hud, view)
		_check(var_to_bytes(sim.snapshot()) == fingerprint, "all presentation actions preserve model " + id)
	for damage: bool in [false, true]:
		var state: Dictionary = State.new_campaign(damage)
		var encoded: String = JSON.stringify(state)
		var restored: Dictionary = JSON.parse_string(encoded)
		_check(State.validate(state) and State.validate(restored), "legacy/enabled v1 JSON validation")
		var before: PackedByteArray = var_to_bytes(state)
		var fields: Array = state.keys()
		var view: Dictionary = sim.snapshot()
		view.screen = "running"
		view.expedition_ui = true
		hud.present(view)
		picker.item_selected.emit(3)
		hud.get("_contact_clear").pressed.emit()
		_check(var_to_bytes(state) == before and state.keys() == fields and state.version == 1 and state.has("damage_control") == damage, "no persistent fields or actions")
		_check(JSON.stringify(restored) == encoded, "v1 JSON roundtrip unchanged")
	viewport.free()
	await process_frame
	print("PASS stage90_radar_contact_picker_app checks=%d failures=%d; real HUD/native signals/radar _gui_input, synthetic overlap/delay, programmatic bounds only; no visual or human acceptance" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _overlap_and_lifecycle(hud: CanvasLayer, base: Dictionary) -> void:
	var radar: Control = hud.get("_radar")
	var picker: OptionButton = hud.get("_contact_pick")
	var view: Dictionary = base.duplicate(true)
	var synthetic: Dictionary = Pure.fixture()
	view.merge(synthetic, true)
	view.time = 5.0
	view.beacon = view.harbor
	view.hazards[0].position = view.harbor
	view.hazards[1].position = view.harbor
	view.hazards[1].radius = 4.0 # Same name and center, distinct scalar tuple.
	hud.present(view)
	picker.item_selected.emit(3)
	_check(radar.contact_readout().radius == 3.0, "overlap first hazard separately selectable")
	picker.item_selected.emit(4)
	_check(radar.contact_readout().radius == 4.0, "overlap second hazard separately selectable")
	var chart: Dictionary = radar.projection().chart
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = Vector2(chart.center) + (Vector2(view.harbor) - Vector2(chart.origin)) * float(chart.scale)
	radar._gui_input(click)
	_sync(hud, "港口")
	var callback: Callable = hud.get("_contact_picker_callback")
	var frozen_rows: Array = hud.get("_contact_rows").duplicate(true)
	picker.get_popup().popup() # Headless native popup; no desktop interaction.
	_check(picker.get_popup().visible, "native popup opened headlessly")
	var first: Dictionary = view.hazards.pop_front()
	view.hazards.append(first)
	hud.present(view)
	_check(hud.get("_contact_picker_callback") == callback and hud.get("_contact_rows") == frozen_rows, "open popup row mapping frozen during reorder")
	picker.item_selected.emit(3)
	_check(radar.contact_readout().id == "hazard:2" and radar.contact_readout().radius == 3.0, "old displayed row resolves moved identity")
	_check(radar.tooltip_text == radar.contact_readout().text and picker.tooltip_text == radar.tooltip_text, "open popup tooltips synchronized")
	picker.get_popup().hide()
	await process_frame
	var current: Dictionary = radar.contact_readout()
	_check(current.radius == 3.0 and picker.selected == 5, "dismissal refresh remaps selected row")
	view.hazards.pop_back()
	hud.present(view)
	callback.call(3) # Delayed callback from frozen rows, not a real OS event.
	_closed(radar.contact_readout(), "removed tuple cannot retarget replacement slot")
	view.hazards = synthetic.hazards.duplicate(true)
	view.hazards[0].name = "重叠礁"
	hud.present(view)
	picker.item_selected.emit(3)
	callback = hud.get("_contact_picker_callback")
	picker.get_popup().popup()
	view.time = 0.0 # Synthetic voyage reset by existing monotonic model time.
	hud.present(view)
	_check(not picker.get_popup().visible, "reset closes old popup")
	_closed(radar.contact_readout(), "reset clears selection")
	picker.item_selected.emit(1)
	callback.call(3)
	_sync(hud, "港口")
	for screen: String in ["briefing", "debrief", "archive"]:
		view.screen = screen
		hud.present(view)
		_closed(radar.contact_readout(), "non-live context cleared " + screen)
		_check(radar.contact_choices().is_empty() and picker.item_count == 1, "non-live choices reset")
		view.screen = "running"
		hud.present(view)
		picker.item_selected.emit(1)
	for phase: String in ["success", "failed"]:
		view.phase = phase
		hud.present(view)
		_closed(radar.contact_readout(), "terminal running refresh cannot refill snapshot")
		_check(radar.contact_choices().is_empty() and not radar.selection_outline().visible, "terminal choices and outline suppressed")
		view.phase = "approach"
		hud.present(view)
	for key: String in ["scanned", "target_visible"]:
		picker.item_selected.emit(1)
		picker.get_popup().popup()
		var fault: Dictionary = view.duplicate(true)
		fault[key] = "false"
		hud.present(fault)
		_check(picker.disabled and radar.contact_choices().is_empty(), "HUD malformed flag hides even harbor " + key)
		_check(not picker.get_popup().visible and picker.item_count == 1, "bad flag closes old disclosed popup " + key)
		_closed(radar.select_contact("harbor"), "invalid HUD disclosure exact unavailable")
		hud.present(view)
	callback = hud.get("_contact_picker_callback")
	picker.get_popup().popup()
	radar.set_snapshot({})
	_check(not picker.get_popup().visible and picker.disabled, "direct radar context reset dismisses native popup")
	hud.present(view)
	picker.item_selected.emit(1)
	callback.call(3)
	_sync(hud, "港口")

func _layout(viewport: SubViewport, hud: CanvasLayer, base: Dictionary) -> void:
	var view: Dictionary = base.duplicate(true)
	view.screen = "running"
	view.phase = "approach"
	view.scanned = false
	var long_name: String = "礁石航标・潮汐・Δοκιμή・長い公開名称".repeat(8)
	view.hazards[0].name = long_name
	var picker: OptionButton = hud.get("_contact_pick")
	var radar: Control = hud.get("_radar")
	for dimensions: Vector2i in [Vector2i(1440, 900), Vector2i(1280, 720), Vector2i(960, 600), Vector2i(1920, 1080)]:
		viewport.size = dimensions
		hud.present(view)
		picker.item_selected.emit(3)
		for frame: int in range(4):
			await process_frame
		var bounds := Rect2(Vector2.ZERO, Vector2(dimensions))
		var row: Control = picker.get_parent()
		_check(bounds.encloses(picker.get_global_rect()) and bounds.encloses(hud.get("_contact_clear").get_global_rect()), "native controls within viewport " + str(dimensions))
		_check(row.get_global_rect().encloses(picker.get_global_rect()), "closed Unicode picker fits row")
		_check(picker.get_item_text(3) == "1 · " + long_name and picker.get_popup().get_item_tooltip(3) == "1 · " + long_name, "full Unicode popup text and tooltip retained")
		_check(picker.focus_mode == Control.FOCUS_NONE and hud.get("_contact_clear").focus_mode == Control.FOCUS_NONE, "existing HUD focus convention")
		var panels: Array[Control] = []
		for child: Node in hud.get("_live").get_children():
			if child is Control and child.visible:
				panels.append(child)
		for panel: Control in panels:
			_check(bounds.encloses(panel.get_global_rect()), "live panel bounds")
		for a: int in range(panels.size()):
			for b: int in range(a + 1, panels.size()):
				_check(not panels[a].get_global_rect().intersects(panels[b].get_global_rect()), "panels do not overlap")
		_check(radar.selection_outline().visible, "outline layout projection")
	var old_size: Vector2 = radar.size
	radar.size = Vector2(20, 20)
	_check(not radar.selection_outline().visible, "tiny chart suppresses marker and outline")
	radar.size = old_size
