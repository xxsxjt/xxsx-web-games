extends SceneTree
const MainScene = preload("res://scenes/main.tscn")
const State = preload("res://src/expedition_state.gd")
const Store = preload("res://src/expedition_store.gd")
const Sim = preload("res://src/storm_sim.gd")
const Records = preload("res://src/storm_records.gd")
const Nav = preload("res://src/public_navigation.gd")
const Motion = preload("res://src/navigation_motion.gd")
const DT: float = 1.0 / 30.0
const SIZES: Array[Vector2i] = [Vector2i(960, 600), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var _checks: int = 0
var _failures: int = 0
var _folder: String = ""
var _records: String = ""
var _scores: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL stage71 app: " + note)


func _bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


func _inventory(prefix: String) -> Dictionary:
	var files: Dictionary = {}
	for name: String in DirAccess.get_files_at(_folder):
		if name.begins_with(prefix):
			files[name] = _bytes(_folder.path_join(name))
	return files


func _open(path: String) -> Node:
	var viewport: SubViewport = SubViewport.new()
	viewport.size = Vector2i(1440, 900)
	viewport.own_world_3d = true
	root.add_child(viewport)
	var app: Node = MainScene.instantiate()
	app.set("expedition_file", path)
	app.set("records_file", _records)
	viewport.add_child(app)
	app.set_physics_process(false)
	app.set_process(false)
	app.call("_on_expedition_requested")
	_check(app.get("screen") == "archive", "real MainScene archive entry")
	return app


func _press(app: Node, id: String) -> void:
	var buttons: Dictionary = app.get("expedition_hud").get("_buttons")
	_check(buttons.has(id), "native action exists: " + id)
	if buttons.has(id):
		_check(not buttons[id].disabled, "native action enabled: " + id)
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
	_check(index >= 0, "native selector has public route " + id)
	if index >= 0:
		hud.get("_navigation_pick").item_selected.emit(index)


func _label(app: Node) -> Label:
	return app.get("hud").get("_navigation_motion")


func _hidden(app: Node, note: String) -> void:
	_check(not _label(app).visible and _label(app).text.is_empty(), "no retained instrument: " + note)


func _magnitude(value: float) -> String:
	if value == 0.0:
		return "0.0"
	return "<0.1" if value < 0.1 else "%.1f" % value


func _readout(app: Node) -> void:
	var public: Dictionary = app.get("sim").snapshot()
	var selected: Dictionary = Nav.project(public, String(app.get("_nav_route")), int(app.get("_nav_index")))
	if not selected.active:
		_check(_label(app).text == "相对运动不可用 · 请选公开航点", "inactive selection clears old text immediately")
		return
	# Independent scalar oracle for the displayed numbers and direction words.
	var offset: Vector2 = selected.point - public.position
	var dx: float = float(offset.x)
	var dy: float = float(offset.y)
	var length: float = sqrt(dx * dx + dy * dy)
	if length == 0.0:
		_check(_label(app).text == "与航点同点 · 无径向／船首角／速度投影", "coincident text has no invented projections")
		return
	var toward: float = (float(public.velocity.x) * dx + float(public.velocity.y) * dy) / length
	var transverse: float = (-float(public.velocity.x) * dy + float(public.velocity.y) * dx) / length
	var angle: float = fposmod(atan2(dy, dx) + PI / 2.0 - float(public.heading) + PI, TAU) - PI
	var bow: String = "船首方向" if angle == 0.0 else ("正后方" if angle == -PI else ("右 " if angle > 0.0 else "左 ") + _magnitude(absf(rad_to_deg(angle))) + "°")
	var radial: String = ("朝点 " if toward > 0.0 else ("离点 " if toward < 0.0 else "径向 ")) + _magnitude(absf(toward)) + " m/s"
	var cross: String = ("横向右 " if transverse > 0.0 else ("横向左 " if transverse < 0.0 else "横向 ")) + _magnitude(absf(transverse)) + " m/s"
	_check(_label(app).text == "船首相对：%s\n当前快照投影 · %s · %s" % [bow, radial, cross], "native text equals independently calculated current projections")
	_check(_label(app).visible and not public.has("navigation_motion"), "expedition-only presentation leaves snapshot unchanged")


func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless native controls only")
	_folder = OS.get_environment("TMP").path_join("stage71-fixtures")
	_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "isolated runtime fixtures")
	_records = _folder.path_join("best.json")
	var records: RefCounted = Records.new(_records)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "genuine quickplay record seed")
	_scores = _inventory("best")
	_check(_scores.size() == 4 and Sim.CONTRACTS.size() == 3, "three contracts, original records and sidecars")
	await _journey(false)
	await _journey(true)
	await _conflict()
	_check(_inventory("best") == _scores, "all navigation/lifecycle actions preserve records and sidecar bytes")
	print("PASS stage71_navigation_motion_app checks=%d failures=%d; native geometry only, no desktop rendering" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _journey(damage: bool) -> void:
	var prefix: String = "damage" if damage else "legacy"
	var path: String = _folder.path_join(prefix + ".json")
	if not damage:
		_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "genuine legacy v1 initial Store save")
	var app: Node = _open(path)
	_hidden(app, "archive")
	app.call("_on_expedition_action", "launch", "")
	_check(app.get("screen") == "archive" and app.get("_confirmation") == "", "archive rejects launch without creating instrument")
	_hidden(app, "rejected archive launch")
	_press(app, "new" if damage else "continue")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-survey-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_reef-0-1")
	_hidden(app, "dock public preselection")
	var saved: Dictionary = _inventory(prefix)
	_press(app, "launch")
	_press(app, "cancel")
	_hidden(app, "cancelled launch")
	_check(_inventory(prefix) == saved, "cancel preserves complete archive bytes")
	var block: String = path + ".bak"
	_check(DirAccess.make_dir_absolute(block) == OK, "real blocked backup fixture")
	var file: FileAccess = FileAccess.open(block.path_join("keep.txt"), FileAccess.WRITE)
	file.store_string("block")
	file.close()
	_press(app, "launch")
	_press(app, "confirm")
	_hidden(app, "failed Store launch")
	_check(app.get("screen") == "dock" and _inventory(prefix) == saved, "failed launch does not save or start")
	DirAccess.remove_absolute(block.path_join("keep.txt"))
	DirAccess.remove_absolute(block)
	_press(app, "launch")
	_press(app, "confirm")
	var public: Dictionary = app.get("sim").snapshot()
	var departure_position: Vector2 = public.position
	var state: Dictionary = app.get("expedition_state")
	_check(app.get("screen") == "running" and state.status == "active" and state.revision == 1 and state.has("damage_control") == damage and public.has("damage_control") == damage, "paid saved launch initializes correct legacy/opt-in model")
	var oracle: RefCounted = Sim.new()
	_check(oracle.reset_expedition(State.launch_spec(state)) and oracle.snapshot() == public, "independent unchanged Sim initialized from actual saved launch")
	saved = _inventory(prefix)
	_readout(app)
	app.get("hud").get("_segment_buttons").start.pressed.emit()
	for tick: int in range(90):
		var controls: Dictionary = {"throttle": 1.0 if tick < 60 else -0.5, "steer": 0.3 if tick >= 30 and tick < 60 else 0.0, "power": 0}
		app.call("_advance_simulation", DT, controls)
		public = app.get("sim").snapshot()
		_check(oracle.step(DT, controls) == public, "every legal driving step equals independent Sim")
		app.call("_publish", 0.0)
		_readout(app)
	_check(public.position != departure_position and float(public.time) > 2.9, "genuine public position and simulation clock advance")
	var before: Dictionary = public.duplicate(true)
	_edge(app, KEY_C)
	_readout(app)
	_edge(app, KEY_N)
	_check(app.get("_nav_route") == "harbor", "accepted N chooses first public route")
	_readout(app)
	_edge(app, KEY_B)
	_readout(app)
	_select(app, "reef-0-1")
	_readout(app)
	_edge(app, KEY_B)
	_check(app.get("_nav_index") == 1, "manual B retargets to next public point")
	_readout(app)
	_select(app, "search")
	_readout(app)
	_select(app, "reef-0-1")
	for index: int in range(3):
		_edge(app, KEY_B)
		_readout(app)
	_check(_inventory(prefix) == saved and app.get("sim").snapshot() == before, "all accepted navigation actions preserve archive and simulation bytes")
	_select(app, "search")
	var frozen_text: String = _label(app).text
	var approach: Dictionary = app.get("navigation_approach").view()
	var segments: Dictionary = app.get("segments").view()
	var review: Dictionary = app.get("review").view()
	var reference: Dictionary = app.get("voyage_reference").view()
	var markers: Dictionary = app.get("storm_markers").view()
	app.call("_on_focus_exited")
	_check(app.get("screen") == "paused", "focus loss pauses real application")
	var held: InputEventKey = InputEventKey.new()
	held.keycode = KEY_B
	held.pressed = true
	app.call("_input", held)
	for repeat: int in range(3):
		app.call("_advance_simulation", 10.0, {"throttle": 1.0})
		app.call("_publish", 30.0)
		_check(app.get("sim").snapshot() == before and _label(app).text == frozen_text and app.get("navigation_approach").view() == approach and app.get("segments").view() == segments, "pause/republication freezes model, projections and existing observers")
		_check(app.get("review").view() == review and app.get("voyage_reference").view() == reference and app.get("storm_markers").view() == markers, "pause publication leaves review/reference/storm observers frozen")
	app.call("_on_pause_requested")
	app.call("_input", held)
	_check(_label(app).text == frozen_text and app.get("_nav_index") == 0, "paused held B cannot replay after resume")
	held.pressed = false
	app.call("_input", held)
	for repeat: int in range(3):
		app.call("_publish", 20.0)
		_check(_label(app).text == frozen_text and app.get("sim").snapshot() == before and app.get("navigation_approach").view() == approach, "same-snapshot publication deterministic and side-effect-free")
	_check(_inventory(prefix) == saved and _inventory("best") == _scores, "observational journey preserves archive, scores and sidecars")
	if damage:
		await _geometry(app)
		# Genuine legal controls to a natural terminal; no terminal payload fabrication.
		var ticks: int = 0
		while app.get("screen") == "running" and ticks < 20000:
			var controls: Dictionary = {"throttle": 1.0, "steer": 0.0, "scan": true, "power": 2}
			app.call("_advance_simulation", DT, controls)
			_check(oracle.step(DT, controls) == app.get("sim").snapshot(), "natural terminal journey remains exactly observation-free Sim")
			if ticks % 120 == 0 and app.get("screen") == "running":
				app.call("_publish", 0.0)
				_readout(app)
			ticks += 1
		_check(app.get("screen") == "debrief" and app.get("sim").snapshot().phase == "failed" and app.get("expedition_state").status == "dock", "real natural failure settles through original State/Store")
		_hidden(app, "real terminal transition")
		print("APP stage71 natural terminal: %d legal steps, %.3fs" % [ticks, float(app.get("sim").snapshot().time)])
		_press(app, "dock")
	else:
		app.call("_on_pause_requested")
		_press(app, "abandon")
		_press(app, "confirm")
	_hidden(app, "return to dock")
	_press(app, "retreat")
	_press(app, "confirm")
	_press(app, "restart")
	_press(app, "confirm")
	_hidden(app, "successful campaign restart")
	_check(app.get("expedition_state").has("damage_control") == damage, "restart preserves legacy opt-in boundary")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-survey-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_search")
	app.call("_on_expedition_action", "reload", "")
	_hidden(app, "reload")
	_check(app.get("_nav_route") == "", "reload clears selected route")
	_press(app, "desk")
	for id: String in Sim.CONTRACTS:
		app.call("_on_contract_selected", id)
		app.call("_on_start_requested")
		_edge(app, KEY_N)
		_hidden(app, "quickplay " + id)
		_check(not app.get("hud").get("_navigation_leg").visible and not app.get("hud").get("_navigation_approach").visible, "existing quickplay instrument visibility retained")
		var quick_oracle: RefCounted = Sim.new()
		quick_oracle.reset(id)
		_check(quick_oracle.snapshot() == app.get("sim").snapshot(), "quickplay starts from unchanged contract")
		for tick: int in range(3):
			var controls: Dictionary = {"throttle": 1.0, "steer": 0.1}
			app.call("_advance_simulation", DT, controls)
			_check(quick_oracle.step(DT, controls) == app.get("sim").snapshot(), "all three quickplay contracts retain driving model")
		app.call("_on_restart_requested")
		_hidden(app, "quickplay restart")
		app.call("_on_pause_requested")
		app.call("_on_briefing_requested")
	app.get_viewport().queue_free()
	await process_frame


func _geometry(app: Node) -> void:
	var hud: Node = app.get("hud")
	var view: Dictionary = app.get("sim").snapshot()
	view["screen"] = "running"
	view["expedition_ui"] = true
	# Presentation fixture only: test simultaneous docking, damage, energy and long labels.
	view.position = view.harbor + Vector2(1, -1)
	view.cargo_position = view.harbor
	view.scanned = true
	view.tow_attached = true
	view["navigation"] = Nav.project(view, "harbor", 0)
	view.navigation.summary = "公开礁圈东侧参考→搜索区中心→港心 · 长路线标签换行检查"
	view["navigation_leg"] = Nav.leg_geometry(view.harbor + Vector2(100, 0), view.harbor, view.position)
	view["navigation_approach"] = app.get("navigation_approach").view()
	view["navigation_motion"] = Motion.project(view, view.navigation)
	view["segments"] = app.get("segments").view()
	view["storm_markers"] = app.get("storm_markers").view()
	view["storm_marker_summary"] = "船位风暴标记 1/12 · 仅公开观测"
	hud.present(view)
	_check(hud.get("_dock").visible and hud.get("_damage_status").visible and view.has("energy_budget") and hud.get("_segment_panel").visible, "simultaneous native docking/damage/energy/segment fixture")
	for size: Vector2i in SIZES:
		app.get_viewport().size = size
		await process_frame
		await process_frame
		var bounds: Rect2 = Rect2(Vector2.ZERO, Vector2(size)).grow(1.0)
		var nav: Control = hud.get("_navigation_panel")
		var segment: Control = hud.get("_segment_panel")
		var dock: Control = hud.get("_dock")
		for card: Control in [nav, segment, dock]:
			_check(bounds.encloses(card.get_global_rect()), "native card fits viewport " + str(size))
		_check(not nav.get_global_rect().intersects(segment.get_global_rect()) and not nav.get_global_rect().intersects(dock.get_global_rect()) and not segment.get_global_rect().intersects(dock.get_global_rect()), "navigation/segment/dock geometry separated " + str(size))
		for field: String in ["_navigation_summary", "_navigation_detail", "_navigation_leg", "_navigation_approach", "_navigation_motion", "_navigation_note"]:
			var label: Label = hud.get(field)
			_check(nav.get_global_rect().grow(1.0).encloses(label.get_global_rect()) and label.size.y >= label.get_minimum_size().y, "all native navigation text fits " + field + str(size))
		var pick: OptionButton = hud.get("_navigation_pick")
		_check(pick.focus_mode == Control.FOCUS_NONE and nav.get_global_rect().grow(1.0).encloses(pick.get_global_rect()), "selector retains driving focus and bounds " + str(size))
		var commands: Control = pick.get_parent().get_child(pick.get_index() + 1)
		for button: Button in commands.get_children():
			_check(button.focus_mode == Control.FOCUS_NONE and nav.get_global_rect().grow(1.0).encloses(button.get_global_rect()), "N/B/C focus and geometry unchanged " + str(size))
		for child: Control in hud.get("_live").get_children():
			if child not in [nav, segment, dock] and child.visible:
				_check(not nav.get_global_rect().intersects(child.get_global_rect()), "new readout clears other native information " + str(size))
	var broken: Dictionary = view.duplicate(true)
	broken.velocity = null
	view.navigation_motion = Motion.project(broken, view.navigation)
	hud.present(view)
	_check(_label(app).text == "相对运动不可用 · 等待有效公开快照", "invalid projection replaces old native telemetry neutrally")
	broken = view.duplicate(true)
	broken.position = broken.harbor
	view.navigation_motion = Motion.project(broken, view.navigation)
	hud.present(view)
	_check(_label(app).text == "与航点同点 · 无径向／船首角／速度投影", "coincident projection replaces old native telemetry neutrally")
	app.call("_publish", 0.0)
	_readout(app)


func _conflict() -> void:
	var path: String = _folder.path_join("conflict.json")
	_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "real conflict initial save")
	var app: Node = _open(path)
	_press(app, "continue")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-survey-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_search")
	_press(app, "launch")
	var rival: RefCounted = Store.new(path)
	var current: Dictionary = rival.load_state()
	var change: Dictionary = State.act(current.state, "buy", {"module_id": "sonar"})
	_check(change.ok and rival.save_state(change.state, int(current.state.revision)).ok, "genuine competing State/Store commit")
	var winning: Dictionary = _inventory("conflict")
	var sim_before: Dictionary = app.get("sim").snapshot()
	_press(app, "confirm")
	_hidden(app, "conflicted launch")
	_check(app.get("screen") == "dock" and app.get("_expedition_conflict") and app.get("sim").snapshot() == sim_before and _inventory("conflict") == winning, "CAS conflict preserves winner and cannot initialize instrument")
	app.call("_on_expedition_action", "reload", "")
	_hidden(app, "conflict reload")
	app.get_viewport().queue_free()
	await process_frame
