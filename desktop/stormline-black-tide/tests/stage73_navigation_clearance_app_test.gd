extends SceneTree
const MainScene = preload("res://scenes/main.tscn")
const State = preload("res://src/expedition_state.gd")
const Store = preload("res://src/expedition_store.gd")
const Sim = preload("res://src/storm_sim.gd")
const Records = preload("res://src/storm_records.gd")
const Nav = preload("res://src/public_navigation.gd")
const Motion = preload("res://src/navigation_motion.gd")
const Clearance = preload("res://src/navigation_clearance.gd")
const DT: float = 1.0 / 30.0
const SIZES: Array[Vector2i] = [Vector2i(960, 600), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var _checks: int = 0
var _failures: int = 0
var _folder: String = ""
var _records: String = ""


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL stage73 app: " + note)


func _inventory() -> Dictionary:
	var result: Dictionary = {}
	for name: String in DirAccess.get_files_at(_folder):
		result[name] = FileAccess.get_file_as_bytes(_folder.path_join(name))
	return result


func _press(app: Node, id: String) -> void:
	var buttons: Dictionary = app.get("expedition_hud").get("_buttons")
	_check(buttons.has(id), "ordinary native action " + id)
	if buttons.has(id):
		_check(not buttons[id].disabled, "enabled native action " + id)
		buttons[id].pressed.emit()


func _edge(app: Node, key: int) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.keycode = key
	event.pressed = true
	app.call("_input", event)
	event.pressed = false
	app.call("_input", event)


func _select(app: Node, id: String) -> void:
	var hud: Node = app.get("hud")
	var ids: Array = hud.get("_navigation_ids")
	var index: int = ids.find(id)
	_check(index >= 0, "ordinary selector contains " + id)
	if index >= 0:
		hud.get("_navigation_pick").item_selected.emit(index)


func _label(app: Node) -> Label:
	return app.get("hud").get("_navigation_clearance")


func _hidden(app: Node, note: String) -> void:
	_check(not _label(app).visible and _label(app).text.is_empty(), "hidden and empty: " + note)


func _readout(app: Node) -> void:
	var public: Dictionary = app.get("sim").snapshot()
	var selected: Dictionary = Nav.project(public, String(app.get("_nav_route")), int(app.get("_nav_index")))
	_check(not public.has("navigation_clearance"), "HUD projection never added to Sim snapshot")
	_check(_label(app).visible, "eligible expedition label visible")
	if not selected.active:
		_check(_label(app).text == "航点直连几何 · 请选公开航点", "inactive/vanished target replaces old reef")
		return
	var a: Vector2 = public.position
	var b: Vector2 = selected.point
	if a == b:
		_check(_label(app).text == "航点直连几何 · 与航点同点，无参考线段", "no direction or clearance at coincidence")
		return
	# Independent oracle: dot tests select an endpoint; interior uses triangle area.
	var dx: float = float(b.x) - float(a.x)
	var dy: float = float(b.y) - float(a.y)
	var length: float = sqrt(dx * dx + dy * dy)
	var minimum: float = INF
	var name: String = ""
	var checked: int = 0
	var penetrating: int = 0
	var tangent: int = 0
	for reef: Dictionary in public.hazards:
		if reef.get("kind", "reef") != "reef":
			continue
		var cx: float = float(reef.position.x) - float(a.x)
		var cy: float = float(reef.position.y) - float(a.y)
		var ex: float = float(reef.position.x) - float(b.x)
		var ey: float = float(reef.position.y) - float(b.y)
		var distance: float = absf(dx * cy - dy * cx) / length
		if cx * dx + cy * dy <= 0.0:
			distance = sqrt(cx * cx + cy * cy)
		elif ex * dx + ey * dy >= 0.0:
			distance = sqrt(ex * ex + ey * ey)
		var clearance: float = distance - float(reef.get("radius", 0.0))
		checked += 1
		penetrating += 1 if clearance < 0.0 else 0
		tangent += 1 if clearance == 0.0 else 0
		if clearance < minimum:
			minimum = clearance
			name = reef.get("name", "公开礁")
	if checked == 0:
		_check(_label(app).text == "航点直连几何 · 无公开礁圈（已查 0 圈）", "explicit empty publication replaces reef telemetry")
		return
	var word: String = "穿入" if minimum < 0.0 else ("相切" if minimum == 0.0 else "分离")
	var meters: String = ("+" if minimum > 0.0 else "") + "%.1f m" % minimum
	if minimum != 0.0 and absf(minimum) < 0.1:
		meters = "+<0.1 m（正值低于显示分辨率）" if minimum > 0 else "-<0.1 m（负值低于显示分辨率）"
	var expected: String = "航点直连几何 · %s · 已查 %d 圈\n穿入 %d／相切 %d · %s %s\n当前直连段／公开圈；非预测轨迹、船体净距或安全走廊。" % [word, checked, penetrating, tangent, name, meters]
	_check(_label(app).text == expected, "production Main/HUD equals independent current-snapshot geometry")


func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "native headless controls, no desktop rendering")
	_folder = OS.get_environment("TMP").path_join("stage73-fixtures")
	_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "fresh isolated fixtures")
	_records = _folder.path_join("best.json")
	var records: RefCounted = Records.new(_records)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "seed genuine quickplay record/sidecars")
	var scores: Dictionary = _inventory()
	_check(scores.size() == 4 and Sim.CONTRACTS.size() == 3, "three original contracts and four record files")
	await _journey(false)
	await _journey(true)
	var final_files: Dictionary = _inventory()
	for file: String in scores:
		_check(final_files.get(file) == scores[file], "record/sidecar bytes preserved " + file)
	print("PASS stage73_navigation_clearance_app checks=%d failures=%d; native geometry only, no desktop rendering" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _journey(damage: bool) -> void:
	var path: String = _folder.path_join("damage.json" if damage else "legacy.json")
	if not damage:
		_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "genuine legacy v1 save")
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1440, 900)
	viewport.own_world_3d = true
	root.add_child(viewport)
	var app: Node = MainScene.instantiate()
	app.set("expedition_file", path)
	app.set("records_file", _records)
	viewport.add_child(app)
	app.set_process(false)
	app.set_physics_process(false)
	app.call("_on_expedition_requested")
	_hidden(app, "archive")
	app.call("_on_expedition_action", "launch", "")
	_hidden(app, "ineligible archive launch")
	_press(app, "new" if damage else "continue")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-survey-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_reef-0-1")
	_hidden(app, "dock selection")
	_press(app, "launch")
	_press(app, "cancel")
	_hidden(app, "cancelled launch")
	_press(app, "launch")
	_press(app, "confirm")
	var state: Dictionary = app.get("expedition_state")
	_check(app.get("screen") == "running" and state.status == "active" and state.revision == 1, "actual paid saved expedition launch")
	_check(state.has("damage_control") == damage and app.get("sim").snapshot().has("damage_control") == damage, "legacy/opt-in eligibility without enabling extension")
	var oracle: RefCounted = Sim.new()
	_check(oracle.reset_expedition(State.launch_spec(state)), "independent legal expedition initialization")
	_check(oracle.snapshot() == app.get("sim").snapshot(), "unchanged departure model")
	_readout(app)
	for tick: int in range(18):
		var controls: Dictionary = {"throttle": 1.0, "steer": 0.2 if tick > 8 else 0.0, "power": 0}
		app.call("_advance_simulation", DT, controls)
		_check(oracle.step(DT, controls) == app.get("sim").snapshot(), "identical legal inputs preserve independent Sim evolution")
		app.call("_publish", 0.0)
		_readout(app)
	var before: Dictionary = app.get("sim").snapshot().duplicate(true)
	var saved: Dictionary = _inventory()
	var state_bytes: PackedByteArray = var_to_bytes(app.get("expedition_state"))
	_edge(app, KEY_C)
	_readout(app)
	_edge(app, KEY_N)
	_check(app.get("_nav_route") == "harbor", "cycle uses unchanged first route")
	_readout(app)
	_edge(app, KEY_B)
	_readout(app)
	_select(app, "reef-0-1")
	_readout(app)
	for index: int in range(3):
		_edge(app, KEY_B)
		_readout(app)
	_select(app, "search")
	_readout(app)
	_select(app, "reef-0-1")
	# Public-publication fixture, never driven: losing the selected reef must clear it.
	var model: RefCounted = app.get("sim")
	var original: Dictionary = model.contract
	model.contract = original.duplicate(true)
	model.contract.hazards = []
	app.call("_publish", 0.0)
	_readout(app)
	_select(app, "harbor")
	_readout(app)
	model.contract = original
	app.call("_publish", 0.0)
	_readout(app)
	_check(model.snapshot() == before, "publication fixture restores exact public model")
	var frozen: String = _label(app).text
	var observers: PackedByteArray = var_to_bytes([app.get("review").view(), app.get("segments").view(), app.get("voyage_reference").view(), app.get("navigation_approach").view(), app.get("storm_markers").view()])
	app.call("_on_focus_exited")
	_check(app.get("screen") == "paused", "focus loss enters ordinary pause")
	var held: InputEventKey = InputEventKey.new()
	held.keycode = KEY_B
	held.pressed = true
	app.call("_input", held)
	app.call("_advance_simulation", 1.0, {"throttle": 1.0})
	app.call("_publish", 1.0)
	_check(model.snapshot() == before and _label(app).text == frozen, "paused presentation freezes model and current clearance")
	_check(var_to_bytes([app.get("review").view(), app.get("segments").view(), app.get("voyage_reference").view(), app.get("navigation_approach").view(), app.get("storm_markers").view()]) == observers, "pause/focus creates no observer history")
	app.call("_on_pause_requested")
	app.call("_input", held)
	_check(app.get("_nav_index") == 0 and _label(app).text == frozen, "held advance cannot replay after resume")
	held.pressed = false
	app.call("_input", held)
	app.call("_publish", 0.0)
	_readout(app)
	_check(_inventory() == saved and var_to_bytes(app.get("expedition_state")) == state_bytes, "presentation/navigation preserves exact State/Store/record bytes")
	if damage:
		await _geometry(app)
		var ticks: int = 0
		while app.get("screen") == "running" and ticks < 10000:
			var controls: Dictionary = {"throttle": 1.0, "steer": 0.0, "scan": true, "power": 2}
			app.call("_advance_simulation", DT, controls)
			_check(oracle.step(DT, controls) == model.snapshot(), "natural terminal legal steps identical to uninstrumented Sim")
			ticks += 1
		_check(app.get("screen") == "debrief" and model.snapshot().phase == "failed" and app.get("expedition_state").status == "dock", "natural terminal through original settlement")
		_hidden(app, "terminal/debrief")
		print("APP stage73 natural terminal: %d legal steps, %.3fs" % [ticks, float(model.snapshot().time)])
		_press(app, "dock")
	else:
		app.call("_on_pause_requested")
		_press(app, "abandon")
		_press(app, "confirm")
	_hidden(app, "returned to dock")
	_press(app, "retreat")
	_press(app, "confirm")
	_press(app, "restart")
	_press(app, "confirm")
	_hidden(app, "campaign restart")
	_check(app.get("expedition_state").has("damage_control") == damage, "restart preserves legacy boundary")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-survey-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_search")
	app.call("_on_expedition_action", "reload", "")
	_hidden(app, "reload")
	_check(app.get("_nav_route") == "", "reload clears route")
	_press(app, "desk")
	for id: String in Sim.CONTRACTS:
		app.call("_on_contract_selected", id)
		app.call("_on_start_requested")
		_edge(app, KEY_N)
		_hidden(app, "quickplay " + id)
		var quick: RefCounted = Sim.new()
		quick.reset(id)
		_check(quick.snapshot() == model.snapshot() and not model.snapshot().has("damage_control"), "original quickplay contract without extension")
		var controls: Dictionary = {"throttle": 1.0, "steer": 0.1}
		app.call("_advance_simulation", DT, controls)
		_check(quick.step(DT, controls) == model.snapshot(), "quickplay legal evolution unchanged")
		app.call("_on_restart_requested")
		_hidden(app, "quickplay restart")
		app.call("_on_pause_requested")
		app.call("_on_briefing_requested")
	viewport.queue_free()
	await process_frame


func _geometry(app: Node) -> void:
	var hud: Node = app.get("hud")
	var view: Dictionary = app.get("sim").snapshot().duplicate(true)
	view["screen"] = "running"
	view["expedition_ui"] = true
	view.position = view.harbor + Vector2(1, -1)
	view.cargo_position = view.harbor
	view.scanned = true
	view.tow_attached = true
	view.hazards = [{"position": view.harbor + Vector2(0.5, -0.5), "radius": 0.0001, "name": "公开礁圈长名称换行几何检查"}]
	view["navigation"] = Nav.project(view, "harbor", 0)
	view.navigation.summary = "公开礁圈东侧参考→搜索区中心→港心 · 长路线标签换行检查"
	view["navigation_leg"] = Nav.leg_geometry(view.harbor + Vector2(100, 0), view.harbor, view.position)
	view["navigation_approach"] = app.get("navigation_approach").view()
	view["navigation_motion"] = Motion.project(view, view.navigation)
	view["navigation_clearance"] = Clearance.project(view, view.navigation)
	view["segments"] = app.get("segments").view()
	view["storm_markers"] = app.get("storm_markers").view()
	hud.present(view)
	_check(_label(app).autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and _label(app).text.contains("-<0.1"), "native label wraps long reef and signed subresolution text")
	_check(hud.get("_dock").visible and hud.get("_damage_status").visible and hud.get("_segment_panel").visible and view.has("energy_budget"), "simultaneous existing live cards retained")
	for size: Vector2i in SIZES:
		app.get_viewport().size = size
		await process_frame
		await process_frame
		var bounds: Rect2 = Rect2(Vector2.ZERO, Vector2(size)).grow(1.0)
		var nav: Control = hud.get("_navigation_panel")
		var segment: Control = hud.get("_segment_panel")
		var dock: Control = hud.get("_dock")
		for card: Control in [nav, segment, dock]:
			_check(bounds.encloses(card.get_global_rect()), "native card fits " + str(size) + str(card.get_global_rect()))
		_check(not nav.get_global_rect().intersects(segment.get_global_rect()) and not nav.get_global_rect().intersects(dock.get_global_rect()) and not segment.get_global_rect().intersects(dock.get_global_rect()), "native card separation " + str(size))
		for field: String in ["_navigation_summary", "_navigation_detail", "_navigation_leg", "_navigation_approach", "_navigation_motion", "_navigation_clearance", "_navigation_note"]:
			var label: Label = hud.get(field)
			_check(nav.get_global_rect().grow(1.0).encloses(label.get_global_rect()) and label.size.y >= label.get_minimum_size().y, "wrapped text contained " + field + str(size))
		var pick: OptionButton = hud.get("_navigation_pick")
		_check(pick.focus_mode == Control.FOCUS_NONE and nav.get_global_rect().grow(1.0).encloses(pick.get_global_rect()), "selector focus and geometry " + str(size))
		for button: Button in pick.get_parent().get_child(pick.get_index() + 1).get_children():
			_check(button.focus_mode == Control.FOCUS_NONE and nav.get_global_rect().grow(1.0).encloses(button.get_global_rect()), "N/B/C focus and geometry " + str(size))
		for child: Control in hud.get("_live").get_children():
			if child not in [nav, segment, dock] and child.visible:
				_check(not nav.get_global_rect().intersects(child.get_global_rect()), "new label clears other information " + str(size))
	var invalid: Dictionary = view.duplicate(true)
	invalid.hazards = [null]
	view.navigation_clearance = Clearance.project(invalid, view.navigation)
	hud.present(view)
	_check(_label(app).text == "航点直连几何 · 公开几何不可用", "malformed publication removes old name and number")
	app.call("_publish", 0.0)
	_readout(app)
