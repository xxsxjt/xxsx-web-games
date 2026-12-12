extends SceneTree
## Actual HUD/Radar/native signals, headless SubViewport; never the main scene.
const HUD = preload("res://src/storm_hud.gd")
const Sim = preload("res://src/storm_sim.gd")
const State = preload("res://src/expedition_state.gd")
const Readout = preload("res://src/radar_contact_readout.gd")
var checks: int = 0
var failures: int = 0
var signals: Dictionary = {"toggle": 0, "contact": 0, "pick": 0, "other": 0}

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage94 app: " + note)

func _empty(hud: CanvasLayer, note: String) -> void:
	var button: Button = hud.get("_hazard_course_preview")
	var label: Label = hud.get("_hazard_boundary")
	var other: Button = hud.get("_hazard_motion")
	_check(other.disabled and not other.button_pressed, note + " original motion reset")
	_check(button.disabled and not button.button_pressed, note + " disabled/reset")
	_check(label.text == "" and label.tooltip_text == "", note + " stale caption/tooltip cleared")
	_check(hud.get("_radar").hazard_course_preview_readout() == {"status": "unavailable", "text": "直航圈距预览不可用"}, note + " exact unavailable")

func _preview(hud: CanvasLayer, note: String) -> Dictionary:
	var radar: Control = hud.get("_radar")
	var button: Button = hud.get("_hazard_course_preview")
	var label: Label = hud.get("_hazard_boundary")
	var picker: OptionButton = hud.get("_contact_pick")
	var value: Dictionary = radar.hazard_course_preview_readout()
	_check(not button.disabled and button.button_pressed, note + " mode on")
	_check(value.get("status") == "valid", note + " valid motion")
	_check(label.text == value.text and label.tooltip_text == value.get("tooltip", ""), note + " same snapshot caption/tooltip")
	_check(radar.tooltip_text == radar.contact_readout().text and picker.tooltip_text == radar.tooltip_text, note + " both original center tooltips")
	var stored: Dictionary = radar.get("_snapshot")
	var probe = Readout.new()
	_check(probe.select(stored, radar.contact_readout().id) == radar.contact_readout(), note + " original selector schema")
	var before: PackedByteArray = var_to_bytes(stored)
	var stable: Dictionary = value.duplicate(true)
	value.name = "caller edit"
	value.text = "caller edit"
	_check(radar.hazard_course_preview_readout() == stable and var_to_bytes(stored) == before, note + " return/snapshot ownership")
	return stable

func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless backend")
	_check(Sim.CONTRACTS.keys() == ["black-tide", "needle-bank", "cross-current"], "three real quickplay contracts")
	var viewport := SubViewport.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(1440, 900)
	root.add_child(viewport)
	var hud := HUD.new()
	viewport.add_child(hud)
	hud.configure(Sim.CONTRACTS, {})
	var radar: Control = hud.get("_radar")
	var picker: OptionButton = hud.get("_contact_pick")
	var button: Button = hud.get("_hazard_course_preview")
	var other: Button = hud.get("_hazard_motion")
	button.toggled.connect(func(_pressed: bool) -> void: signals.toggle += 1)
	other.toggled.connect(func(_pressed: bool) -> void: signals.other += 1)
	radar.contact_changed.connect(func() -> void: signals.contact += 1)
	picker.item_selected.connect(func(_index: int) -> void: signals.pick += 1)
	_check(button.text == "直航" and button.toggle_mode and button.focus_mode == Control.FOCUS_NONE, "compact native toggle")
	_empty(hud, "initial")
	var sim := Sim.new()
	for id: String in Sim.CONTRACTS:
		sim.reset(id)
		var model: PackedByteArray = var_to_bytes(sim.snapshot())
		var view: Dictionary = sim.snapshot().duplicate(true)
		view.screen = "running"
		view.time = 5.0
		view.phase = "approach"
		view.position = Vector2(10, 0)
		view.velocity = Vector2(3, 4)
		view.hazards = [{"kind": "reef", "name": "北岸礁・Δ🧭", "position": Vector2.ZERO, "radius": 5.0}, {"kind": "current", "name": "东流", "position": Vector2(30, 0), "radius": 3.0}]
		hud.present(view)
		picker.item_selected.emit(3)
		_check(not button.disabled and not button.button_pressed, "default distance " + id)
		var boundary: Dictionary = radar.hazard_boundary_readout()
		_check(hud.get("_hazard_boundary").text == boundary.text and hud.get("_hazard_boundary").tooltip_text == boundary.tooltip, "exact original distance result")
		var projection: PackedByteArray = var_to_bytes(radar.projection())
		var center: Dictionary = radar.contact_readout()
		var contacts_before: int = signals.contact
		button.button_pressed = true # Native toggled, no private callback.
		var motion: Dictionary = _preview(hud, "real contract " + id)
		_check(motion.closest_time_s == 0.0 and motion.minimum_signed_clearance_m == 5.0, "literal ground speed")
		_check(radar.contact_readout() == center and var_to_bytes(radar.projection()) == projection and signals.contact == contacts_before, "toggle preserves selection/plot, no recursion")
		var before_mutual: Dictionary = signals.duplicate(true)
		other.button_pressed = true
		_check(not button.button_pressed and other.button_pressed and signals.toggle == before_mutual.toggle, "motion silently closes course")
		_check(hud.get("_hazard_boundary").text == radar.hazard_motion_readout().text, "original motion result retained")
		button.button_pressed = true
		_check(not other.button_pressed and button.button_pressed and signals.other == before_mutual.other + 1, "course silently closes motion")
		_check(signals.toggle == before_mutual.toggle + 1 and signals.contact == before_mutual.contact and signals.pick == before_mutual.pick, "exactly user toggles; no fake selection signals")
		var toggles_before: int = signals.toggle
		var picks_before: int = signals.pick
		hud.present(view)
		_check(signals.toggle == toggles_before and signals.pick == picks_before, "refresh emits no user action")
		view.velocity = Vector2(-5, 2)
		hud.present(view)
		_check(absf(float(_preview(hud, "velocity-only").closest_time_s) - 1.724137931034483) < 1.0e-12, "velocity-only immediate refresh")
		view.heading = 2.2
		view.wind = Vector2(100, -100)
		view.throttle = -1.0
		hud.present(view)
		var frozen: Dictionary = _preview(hud, "heading/wind/throttle")
		_check(absf(float(frozen.minimum_center_distance_m) - 3.713906763541037) < 1.0e-12, "no inferred velocity")
		view.screen = "paused"
		hud.present(view)
		await process_frame
		_check(_preview(hud, "pause") == frozen, "pause frozen snapshot and mode")
		view.screen = "running"
		hud.present(view)
		_check(_preview(hud, "resume") == frozen, "resume keeps mode")
		var owned: Dictionary = view.duplicate(true)
		var input_before: PackedByteArray = var_to_bytes(view)
		_preview(hud, "ownership")
		_check(var_to_bytes(view) == input_before, "caller immutable")
		view.hazards[0].name = "caller edit"
		view.velocity = Vector2(99, 99)
		_check(radar.hazard_course_preview_readout() == frozen, "deep snapshot survives caller edit")
		view = owned
		var snapshot: Dictionary = radar.get("_snapshot").duplicate(true)
		snapshot.velocity = Vector2(0, 6)
		radar.set_snapshot(snapshot)
		_check(_preview(hud, "contact_changed").closest_time_s == 0.0, "snapshot-only refresh without timer")
		for bad: Variant in [null, "3,4", 8, false, [], {}, Vector3(3, 4, 0), Vector2(NAN, 0), Vector2(0, INF)]:
			var fault: Dictionary = view.duplicate(true)
			fault.velocity = bad
			hud.present(fault)
			_check(not button.disabled and button.button_pressed, "boundary keeps unavailable mode")
			_check(radar.hazard_course_preview_readout() == {"status": "unavailable", "text": "直航圈距预览不可用"}, "bad raw velocity strictly rejected")
			_check(hud.get("_hazard_boundary").text == "直航圈距预览不可用" and hud.get("_hazard_boundary").tooltip_text == "", "no stale speed/tooltip")
			_check(typeof(radar.get("_snapshot").velocity) == typeof(bad), "raw bad type passed unchanged")
		var missing: Dictionary = view.duplicate(true)
		missing.erase("velocity")
		hud.present(missing)
		_check(not radar.get("_snapshot").has("velocity") and radar.hazard_course_preview_readout() == {"status": "unavailable", "text": "直航圈距预览不可用"}, "missing velocity never zero-filled")
		_check(hud.get("_hazard_boundary").text == "直航圈距预览不可用" and hud.get("_hazard_boundary").tooltip_text == "", "missing clears old text")
		hud.present(view)
		_check(_preview(hud, "velocity recovery") == frozen, "recovery preserves mode")
		button.button_pressed = false
		_check(hud.get("_hazard_boundary").text == radar.hazard_boundary_readout().text and hud.get("_hazard_boundary").tooltip_text == radar.hazard_boundary_readout().tooltip, "off restores original boundary tooltip")
		view.hazards[0].radius = 12.0
		hud.present(view)
		_empty(hud, "radius change uses original identity invalidation")
		picker.item_selected.emit(3)
		button.button_pressed = true
		_check(absf(float(_preview(hud, "new radius").minimum_signed_clearance_m) + 8.286093236458963) < 1.0e-12, "radius is not a speed source")
		await _layouts(viewport, hud, view)
		_check(var_to_bytes(sim.snapshot()) == model, "real simulation immutable " + id)
	await _lifecycle(hud, sim.snapshot().duplicate(true))
	for enabled: bool in [false, true]:
		var state: Dictionary = State.new_campaign(enabled)
		var bytes: PackedByteArray = var_to_bytes(state)
		var encoded: String = JSON.stringify(state)
		var restored: Dictionary = JSON.parse_string(encoded)
		_check(State.validate(state) and State.validate(restored), "old/explicit damage v1 JSON validate")
		var view: Dictionary = sim.snapshot().duplicate(true)
		view.screen = "running"
		view.expedition_ui = true
		view.expedition = state.duplicate(true)
		view.expedition.profile = {"thrust": 1.0, "rating": 1.0, "sensors": 1.0}
		view.expedition.name = "远征只读夹具"
		view.expedition.loadout = []
		hud.present(view)
		picker.item_selected.emit(3)
		button.button_pressed = true
		_preview(hud, "v1 display")
		hud.get("_contact_clear").pressed.emit()
		_check(var_to_bytes(state) == bytes and JSON.stringify(state) == encoded and JSON.stringify(restored) == encoded, "no state/economy/history mutation")
		_check(state.version == 1 and state.has("damage_control") == enabled, "v1 optional extension unchanged")
	viewport.free()
	await process_frame
	print("PASS stage94_hazard_course_preview_app checks=%d failures=%d; real HUD/radar/native signals; synthetic snapshots/headless geometry, no desktop visual acceptance" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _lifecycle(hud: CanvasLayer, base: Dictionary) -> void:
	var radar: Control = hud.get("_radar")
	var picker: OptionButton = hud.get("_contact_pick")
	var button: Button = hud.get("_hazard_course_preview")
	var view: Dictionary = base.duplicate(true)
	view.screen = "running"
	view.phase = "approach"
	view.time = 10.0
	view.scanned = false
	view.target_visible = true
	view.position = Vector2(10, 0)
	view.velocity = Vector2(3, 4)
	view.harbor = Vector2(0, 40)
	view.beacon = Vector2(40, 0)
	var a: Dictionary = {"kind": "reef", "name": "北岸礁・Δ🧭", "position": Vector2.ZERO, "radius": 5.0}
	var b: Dictionary = {"kind": "current", "name": "东流", "position": Vector2(30, 0), "radius": 3.0}
	view.hazards = [a.duplicate(true), b.duplicate(true)]
	hud.present(view)
	picker.item_selected.emit(3)
	button.button_pressed = true
	var expected: Dictionary = _preview(hud, "before reorder")
	var frozen_callback: Callable = hud.get("_contact_picker_callback")
	picker.get_popup().popup()
	view.hazards = [b.duplicate(true), a.duplicate(true)]
	hud.present(view)
	picker.item_selected.emit(3)
	_check(_preview(hud, "unique reorder").id == "hazard:1", "mode follows identity not slot")
	_check(radar.hazard_course_preview_readout().closest_time_s == expected.closest_time_s, "reorder keeps speed")
	picker.get_popup().hide()
	await process_frame
	for hazards: Array in [[b.duplicate(true)], [b.duplicate(true), b.duplicate(true)], [a.duplicate(true), a.duplicate(true)], [a.duplicate(true), {"bad": true}]]:
		view.hazards = hazards
		hud.present(view)
		_empty(hud, "delete/replace/duplicate/malformed")
		view.hazards = [a.duplicate(true), b.duplicate(true)]
		hud.present(view)
		_empty(hud, "reappearance requires selection")
		picker.item_selected.emit(3)
		button.button_pressed = true
	for key: String in ["scanned", "target_visible"]:
		var fault: Dictionary = view.duplicate(true)
		fault[key] = "false"
		hud.present(fault)
		_empty(hud, "bad disclosure " + key)
		_check(picker.disabled, "invalid disclosure disables list")
		hud.present(view)
		_empty(hud, "disclosure recovery")
		picker.item_selected.emit(3)
		button.button_pressed = true
	for index: int in [1, 2]:
		picker.item_selected.emit(index)
		_empty(hud, "nonhazard harbor/beacon")
		picker.item_selected.emit(3)
		button.button_pressed = true
	view.scanned = true
	view.target_visible = false
	hud.present(view)
	picker.item_selected.emit(2)
	_empty(hud, "cargo trace")
	_check(radar.contact_readout().name == "舱迹", "original trace disclosure")
	view.target_visible = true
	hud.present(view)
	_empty(hud, "visible cargo")
	_check(radar.contact_readout().name == "回收舱", "original cargo semantics")
	picker.item_selected.emit(3)
	button.button_pressed = true
	hud.get("_contact_clear").pressed.emit()
	_empty(hud, "native clear")
	view.scanned = false
	hud.present(view)
	await process_frame
	var chart: Dictionary = radar.projection().chart
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	mouse.position = Vector2(chart.center) + (Vector2(a.position) - Vector2(chart.origin)) * float(chart.scale)
	radar._gui_input(mouse)
	_check(picker.selected == 3 and not button.button_pressed and not button.disabled, "chart/list share selection and default distance")
	button.button_pressed = true
	_check(_preview(hud, "chart selection").name == a.name, "same selected motion")
	var old_handle: Dictionary = radar.contact_choices()[2].handle.duplicate(true)
	view.time = 0.0
	hud.present(view)
	_empty(hud, "restart")
	picker.item_selected.emit(4)
	button.button_pressed = true
	expected = _preview(hud, "new voyage")
	frozen_callback.call(3)
	_check(radar.select_contact_handle(old_handle) == Readout.unavailable(), "old context handle rejects")
	_check(_preview(hud, "stale callback") == expected, "old callback cannot change mode/selection")
	view.contract_id = "black-tide"
	hud.present(view)
	_empty(hud, "contract change")
	picker.item_selected.emit(3)
	button.button_pressed = true
	for screen: String in ["briefing", "debrief", "archive", "expedition"]:
		view.screen = screen
		hud.present(view)
		_empty(hud, "nonlive/dock " + screen)
		view.screen = "running"
		hud.present(view)
		picker.item_selected.emit(3)
		button.button_pressed = true
	for phase: String in ["success", "failed"]:
		view.phase = phase
		hud.present(view)
		_empty(hud, "terminal " + phase)
		view.phase = "approach"
		hud.present(view)
		picker.item_selected.emit(3)
		button.button_pressed = true
	radar.reset_contact_context()
	_empty(hud, "direct context reset")

func _layouts(viewport: SubViewport, hud: CanvasLayer, base: Dictionary) -> void:
	var picker: OptionButton = hud.get("_contact_pick")
	var radar: Control = hud.get("_radar")
	var button: Button = hud.get("_hazard_course_preview")
	var clear: Button = hud.get("_contact_clear")
	var other: Button = hud.get("_hazard_motion")
	var label: Label = hud.get("_hazard_boundary")
	var box: VBoxContainer = label.get_parent()
	var card: Control = box.get_parent()
	var long_name: String = "长名称・Δοκιμή・潮汐・北岸礁🧭".repeat(12)
	for expedition: bool in [false, true]:
		var view: Dictionary = base.duplicate(true)
		view.hazards[0].name = long_name
		view.expedition_ui = expedition
		if expedition:
			view.expedition = {"name": "只读远征布局", "loadout": [], "profile": {"thrust": 1.0, "rating": 1.0, "sensors": 1.0}}
		for dimensions: Vector2i in [Vector2i(960, 600), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
			viewport.size = dimensions
			hud.present(view)
			clear.pressed.emit()
			for frame: int in range(4):
				await process_frame
			var empty_card: Rect2 = card.get_global_rect()
			var empty_radar: float = radar.custom_minimum_size.y
			picker.item_selected.emit(3)
			for frame: int in range(3):
				await process_frame
			var distance_card: Rect2 = card.get_global_rect()
			var distance_radar: Rect2 = radar.get_global_rect()
			var distance_row: Rect2 = label.get_global_rect()
			var picker_bounds: Rect2 = picker.get_global_rect()
			var ranges: String = hud.get("_ranges").text
			var plot: PackedByteArray = var_to_bytes(radar.projection())
			button.button_pressed = true
			for frame: int in range(3):
				await process_frame
			var tag: String = str(dimensions) + " expedition=" + str(expedition) + " " + String(view.contract_id)
			_preview(hud, "layout " + tag)
			_check(var_to_bytes(radar.projection()) == plot, "course keeps original projection " + tag)
			_check(other.size.x >= 42.0 and button.size.x >= 42.0 and clear.size.x >= 58.0, "both toggles and clear fully visible " + tag)
			_check(card.get_global_rect().encloses(other.get_global_rect()) and card.get_global_rect().encloses(button.get_global_rect()) and card.get_global_rect().encloses(clear.get_global_rect()), "native buttons within card " + tag)
			_check(not other.get_global_rect().intersects(button.get_global_rect()) and not clear.get_global_rect().intersects(other.get_global_rect()) and not picker.get_global_rect().intersects(other.get_global_rect()), "two toggles do not overlap " + tag)
			_check(card.get_global_rect() == empty_card and card.get_global_rect() == distance_card, "same card with/without row " + tag)
			_check(radar.get_global_rect() == distance_radar and label.get_global_rect() == distance_row and picker.get_global_rect() == picker_bounds, "toggle geometry unchanged " + tag)
			_check(empty_radar - radar.custom_minimum_size.y == 24.0 and label.size.y == 18.0 and label.size.y + box.get_theme_constant("separation") == 24.0, "single 24px budget " + tag)
			var cross: bool = view.contract_id == "cross-current"
			var expected_height: float = (194.0 if cross else 238.0) - (44.0 if expedition else 0.0) - (38.0 if cross or expedition else 0.0) - 24.0
			_check(radar.custom_minimum_size.y == expected_height, "original chart budget " + tag)
			_check(picker.size.x >= 120.0 and clear.size.x >= 58.0 and button.size.x <= 48.0, "usable picker/clear, small toggle " + tag + " widths=" + str([picker.size.x, clear.size.x, other.size.x, button.size.x]))
			_check(label.clip_text and label.max_lines_visible == 1 and label.text_overrun_behavior == TextServer.OVERRUN_TRIM_ELLIPSIS, "one clipped line")
			_check(label.tooltip_text.begins_with(long_name + "\n") and picker.get_popup().get_item_tooltip(3) == "1 · " + long_name, "complete Unicode tooltips")
			_check(hud.get("_ranges").text == ranges, "range/survey unchanged")
			_check(card.get_global_rect().encloses(label.get_global_rect()) and card.get_global_rect().encloses(radar.get_global_rect()), "card contains row/radar")
			_check(not label.get_global_rect().intersects(radar.get_global_rect()) and not label.get_global_rect().intersects(picker.get_global_rect()), "row nonoverlap")
			_check(not picker.get_global_rect().intersects(clear.get_global_rect()) and not clear.get_global_rect().intersects(button.get_global_rect()), "native controls nonoverlap")
			var bounds := Rect2(Vector2.ZERO, Vector2(dimensions))
			var panels: Array[Control] = []
			for child: Node in hud.get("_live").get_children():
				if child is Control and child.visible:
					panels.append(child)
			for panel: Control in panels:
				_check(bounds.encloses(panel.get_global_rect()), "live card bounds " + tag)
			for a: int in range(panels.size()):
				for b: int in range(a + 1, panels.size()):
					_check(not panels[a].get_global_rect().intersects(panels[b].get_global_rect()), "live card separation " + tag)
			button.button_pressed = false
			await process_frame
			_check(label.text == radar.hazard_boundary_readout().text and card.get_global_rect() == distance_card and radar.get_global_rect() == distance_radar, "off restores distance and geometry")
			clear.pressed.emit()
			await process_frame
			_check(radar.custom_minimum_size.y == empty_radar and card.get_global_rect() == empty_card, "clear restores empty budget")
