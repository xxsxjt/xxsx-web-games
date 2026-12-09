extends SceneTree
## Actual main/HUD and public snapshot path. No sim-field or resource writes.
const Main = preload("res://scenes/main.tscn")
const Sim = preload("res://src/storm_sim.gd")
const Outlook = preload("res://src/storm_outlook.gd")
const State = preload("res://src/expedition_state.gd")
const Store = preload("res://src/expedition_store.gd")
const Records = preload("res://src/storm_records.gd")
const DT := 1.0 / 60.0
var checks := 0
var failures := 0
var _folder := ""


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	_folder = ProjectSettings.globalize_path("user://storm-outlook-qa")
	_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "isolated fixture directory in supplied user profile")
	var records := Records.new(_folder.path_join("scores.json"))
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "seed isolated score and sidecars")
	var original_records := _bytes("scores")
	var contracts: Dictionary = Sim.CONTRACTS.duplicate(true)
	var app := _open("expedition.json")
	_check(Sim.CONTRACTS.size() == 3 and _view(app).count == 0, "three unchanged quickplay contracts; briefing has no observations")
	for id: String in Sim.CONTRACTS:
		app.call("_on_contract_selected", id)
		app.call("_on_start_requested")
		_check(_view(app).count == 1 and _label(app).text.contains("观察不足"), "fresh quickplay shows useful waiting state")
		var shadow := Sim.new()
		shadow.reset(id)
		var oracle := Outlook.new()
		oracle.observe(shadow.snapshot())
		var agree := true
		for tick in 181:
			var controls := {"throttle": 0.2, "power": 1}
			app.call("_advance_simulation", DT, controls)
			var expected := shadow.step(DT, controls)
			var snapshot: Dictionary = app.get("sim").snapshot()
			app.call("_publish", 0.0)
			oracle.observe(expected)
			agree = agree and snapshot == expected and app.get("sim").snapshot() == snapshot and _view(app) == oracle.view()
		_check(agree and _view(app).count == 4 and _view(app).state != "insufficient", "actual public stream matches isolated helper and independent sim at every tick: " + id)
		_check(not app.get("sim").snapshot().has("storm_outlook") and not FileAccess.file_exists(_folder.path_join("expedition.json")), "quickplay advisory stays outside model and expedition save")
		await _geometry(app, "actual quickplay " + id)
		await _paused(app)
		app.call("_on_restart_requested")
		_check(_view(app).count == 1 and _view(app).state == "insufficient", "same-contract restart cannot reuse old identity window")
		app.call("_on_pause_requested")
		app.call("_on_briefing_requested")
		_check(_view(app).count == 0 and not _label(app).is_visible_in_tree(), "return to briefing clears and hides observations")
	app.call("_on_expedition_requested")
	_check(_view(app).count == 0 and app.get("mode") == "expedition", "mode change starts empty and creates no archive")
	_action(app, "new")
	_action(app, "offer", "black-tide-survey-safe")
	_action(app, "launch")
	_action(app, "confirm")
	_check(app.get("screen") == "running" and _view(app).count == 1, "real paid persisted deployment starts fresh observations")
	var saved: Dictionary = app.get("expedition_state").duplicate(true)
	var archive := _bytes("expedition")
	var shadow := Sim.new()
	_check(shadow.reset_expedition(State.launch_spec(saved)), "independent expedition uses only actual saved launch spec")
	var agree := true
	for tick in 601:
		app.call("_advance_simulation", DT, {"power": 1})
		var expected := shadow.step(DT, {"power": 1})
		var before: Dictionary = app.get("sim").snapshot().duplicate(true)
		app.call("_publish", DT)
		agree = agree and before == expected and app.get("sim").snapshot() == before
	_check(agree and _view(app).count == Outlook.CAPACITY and _view(app).span_s < 8.1, "real ten-second expedition has bounded recent window; every complete sim snapshot unchanged")
	_check(_bytes("expedition") == archive and app.get("expedition_state") == saved, "sampling/repaint cannot consume resources or save")
	_check(_label(app).text.contains("近期观测估计") and _label(app).text.contains("非预报") and _label(app).text.contains("风速"), "actual helm states observation estimate with wind context")
	await _geometry(app, "actual damage-control expedition")
	# Explicit presentation fixture: worst-case existing towing, damage and dock UI.
	# Only a copied HUD view is changed; this is not natural docking evidence.
	var fixture: Dictionary = app.get("sim").snapshot().duplicate(true)
	fixture.screen = "running"
	fixture.expedition_ui = true
	fixture.storm_outlook = _view(app)
	fixture.scanned = true
	fixture.tow_attached = true
	fixture.phase = "return"
	fixture.position = fixture.harbor
	fixture.cargo_position = fixture.harbor
	fixture.tension = 1.2
	app.get("hud").present(fixture)
	await _geometry(app, "synthetic worst-case docking/tow presentation")
	app.call("_publish", 0.0)
	_check(app.get("sim").snapshot() == shadow.snapshot() and _bytes("expedition") == archive, "synthetic layout fixture never mutates real voyage or archive")
	await _paused(app)
	# A real idle-input voyage reaches its own terminal state. No phase/time edits.
	for tick in ceili(float(shadow.snapshot().deadline) / DT) + 2:
		if app.get("screen") != "running":
			break
		app.call("_advance_simulation", DT, {"power": 1})
		if tick % 60 == 0:
			app.call("_publish", 0.0)
	_check(app.get("screen") == "debrief" and _view(app).count == 0, "natural expedition terminal clears live estimate")
	var terminal: Dictionary = app.get("sim").snapshot().duplicate(true)
	var settled := _bytes("expedition")
	for delta: float in [0.0, DT, 60.0]:
		app.call("_advance_simulation", delta, {"throttle": 1.0})
		app.call("_publish", delta)
	_check(app.get("sim").snapshot() == terminal and _bytes("expedition") == settled and _view(app).count == 0, "terminal refresh cannot extrapolate, resettle or collect")
	_action(app, "dock")
	_action(app, "reload")
	_check(_view(app).count == 0 and app.get("screen") == "archive", "return dock and actual Store reload clear transient outlook")
	_action(app, "desk")
	app.call("_on_start_requested")
	_check(_view(app).count == 1 and not app.get("sim").snapshot().has("expedition_token"), "mode return to quickplay cannot inherit deployment observations")
	_check(_bytes("scores") == original_records and Sim.CONTRACTS == contracts, "all quickplay scores/sidecars and contract definitions unchanged")
	await _close(app)
	# Legitimate v1 pre-damage archive still launches without opt-in or new fields.
	var old := State.new_campaign()
	_check(Store.new(_folder.path_join("old.json")).save_state(old, -1).ok, "write legitimate old-shape v1 fixture")
	app = _open("old.json")
	_check(_view(app).count == 0, "new main instance has no retained samples")
	app.call("_on_expedition_requested")
	_action(app, "continue")
	_action(app, "offer", "black-tide-survey-safe")
	_action(app, "launch")
	_action(app, "confirm")
	var old_saved: Dictionary = app.get("expedition_state").duplicate(true)
	for tick in 181:
		app.call("_advance_simulation", DT, {"power": 1})
		app.call("_publish", 0.0)
	_check(_view(app).count == 4 and not old_saved.has("damage_control") and not old_saved.has("storm_outlook") and app.get("expedition_state") == old_saved, "old v1 observes without new persistent fields or damage opt-in")
	app.call("_on_pause_requested")
	_action(app, "abandon")
	_action(app, "confirm")
	_check(app.get("screen") == "dock" and _view(app).count == 0, "actual abandoned deployment clears observations")
	await _close(app)
	print("Stormline storm outlook app: %d checks, %d failures; actual main/public snapshots, synthetic layout fixture identified; no GUI/human play." % [checks, failures])
	quit(0 if failures == 0 else 1)


func _open(filename: String) -> Node:
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1440, 900)
	viewport.disable_3d = true
	root.add_child(viewport)
	var app: Node = Main.instantiate()
	app.set("records_file", _folder.path_join("scores.json"))
	app.set("expedition_file", _folder.path_join(filename))
	viewport.add_child(app)
	app.set_process(false)
	app.set_physics_process(false)
	return app


func _close(app: Node) -> void:
	app.get_viewport().queue_free()
	await process_frame
	await process_frame


func _action(app: Node, action: String, value := "") -> void:
	app.call("_on_expedition_action", action, value)


func _view(app: Node) -> Dictionary:
	return app.get("storm_outlook").view()


func _label(app: Node) -> Label:
	return app.get("hud").get("_storm_outlook")


func _paused(app: Node) -> void:
	var snapshot: Dictionary = app.get("sim").snapshot().duplicate(true)
	var observed := _view(app)
	app.call("_on_pause_requested")
	for delta: float in [0.0, DT, 2.0, 60.0]:
		app.call("_advance_simulation", delta, {"throttle": 1.0})
		app.call("_physics_process", delta)
		app.call("_publish", delta)
	_check(app.get("sim").snapshot() == snapshot and _view(app) == observed, "pause freezes simulation and observation; no wall-clock samples")
	app.call("_on_pause_requested")
	app.call("_on_focus_exited")
	app.call("_publish", 60.0)
	_check(app.get("screen") == "paused" and _view(app) == observed, "focus loss has identical freeze behavior")
	app.call("_on_pause_requested")
	app.call("_publish", 60.0)
	_check(_view(app) == observed, "resume/repeated timestamp adds no readings or extrapolation")
	await process_frame


func _geometry(app: Node, context: String) -> void:
	var viewport := app.get_viewport() as SubViewport
	var hud: CanvasLayer = app.get("hud")
	for dimensions: Vector2i in [Vector2i(960, 600), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
		viewport.size = dimensions
		for frame in 4:
			await process_frame
		var bounds := Rect2(Vector2.ZERO, Vector2(dimensions))
		var panels: Array[Control] = []
		for child in hud.get("_live").get_children():
			if child is Control and child.is_visible_in_tree():
				panels.append(child)
		for panel: Control in panels:
			_check(bounds.grow(1).encloses(_rect(panel)), context + " live bounds " + str(dimensions))
		for a in panels.size():
			for b in range(a + 1, panels.size()):
				_check(not _rect(panels[a]).intersects(_rect(panels[b])), context + " live panels do not overlap " + str(dimensions))
		var label := _label(app)
		_check(label.is_visible_in_tree() and label.get_theme_font_size("font_size") == 16 and bounds.encloses(_rect(label)), context + " legible integrated outlook bounds " + str(dimensions))
		_check(_rect(label.get_parent().get_parent()).grow(1).encloses(_rect(label)), context + " outlook enclosed by existing helm " + str(dimensions))
		var font := label.get_theme_font("font")
		for line: String in label.text.split("\n"):
			_check(font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x <= label.size.x + 1, context + " outlook text has no horizontal clipping " + str(dimensions))
	viewport.size = Vector2i(1440, 900)


func _rect(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


func _bytes(prefix: String) -> Dictionary:
	var result := {}
	for name: String in DirAccess.get_files_at(_folder):
		if name.begins_with(prefix):
			result[name] = FileAccess.get_file_as_bytes(_folder.path_join(name))
	return result


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
