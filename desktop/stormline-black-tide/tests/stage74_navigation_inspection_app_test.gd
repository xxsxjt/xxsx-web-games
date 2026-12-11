extends SceneTree
## Real paid journeys below; synthetic layout publications are explicitly separate.
const MainScene = preload("res://scenes/main.tscn")
const State = preload("res://src/expedition_state.gd")
const Store = preload("res://src/expedition_store.gd")
const Sim = preload("res://src/storm_sim.gd")
const Records = preload("res://src/storm_records.gd")
const Nav = preload("res://src/public_navigation.gd")
const Inspection = preload("res://src/navigation_inspection.gd")
const DT: float = 1.0 / 30.0
const SIZES: Array[Vector2i] = [Vector2i(960, 600), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var checks: int = 0
var failures: int = 0
var folder: String = ""
var records_path: String = ""


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL stage74 app: " + note)


func _files() -> Dictionary:
	var result: Dictionary = {}
	for file: String in DirAccess.get_files_at(folder):
		result[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return result


func _press(app: Node, id: String) -> void:
	var buttons: Dictionary = app.get("expedition_hud").get("_buttons")
	_check(buttons.has(id), "native control exists " + id)
	if buttons.has(id):
		var button: Button = buttons[id]
		_check(button.is_visible_in_tree() and not button.disabled, "native control accessible " + id)
		button.pressed.emit()


func _edge(app: Node, key: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	app.call("_input", event)
	app.call("_unhandled_input", event)
	event.pressed = false
	app.call("_input", event)


func _observers(app: Node) -> PackedByteArray:
	return var_to_bytes([app.get("review").view(), app.get("segments").view(), app.get("voyage_reference").view(),
		app.get("navigation_approach").view(), app.get("storm_markers").view(), app.get("_nav_leg"), app.get("_nav_leg_view"), app.get("_nav_route"), app.get("_nav_index")])


func _store_bytes(app: Node) -> PackedByteArray:
	var store: RefCounted = app.get("_expedition_store")
	return var_to_bytes([store.get("_path"), store.get("_observed"), store.get("_exists"), store.get("_digest"), store.get("_size")])


func _settle() -> void:
	for frame: int in range(8):
		await process_frame


func _closed(app: Node, note: String) -> void:
	var hud: Node = app.get("expedition_hud")
	_check(not hud.get("_inspection_open") and hud.get("_inspection_body") == null, "inspector cleared " + note)
	if not hud.visible:
		_check(hud.get("_buttons").is_empty() and hud.get("_view").is_empty(), "hidden controls/content detached " + note)


func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless native geometry only")
	folder = OS.get_environment("TMP").path_join("stage74-fixtures")
	_check(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolated fixture directory")
	records_path = folder.path_join("best.json")
	var records: RefCounted = Records.new(records_path)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "genuine records and sidecars seed")
	var scores: Dictionary = _files()
	_check(scores.size() == 4 and Sim.CONTRACTS.size() == 3, "three quickplay contracts and four score files")
	await _journey(false)
	await _journey(true)
	var after: Dictionary = _files()
	for file: String in scores:
		_check(after.get(file) == scores[file], "record/sidecar byte preservation " + file)
	print("PASS stage74_navigation_inspection_app checks=%d failures=%d; headless native layout, no desktop playtest" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _journey(damage: bool) -> void:
	var path: String = folder.path_join("damage.json" if damage else "legacy.json")
	if not damage:
		_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "legacy v1 seed without damage opt-in")
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1440, 900)
	viewport.own_world_3d = true
	root.add_child(viewport)
	var app: Node = MainScene.instantiate()
	app.set("expedition_file", path)
	app.set("records_file", records_path)
	viewport.add_child(app)
	app.set_process(false)
	app.set_physics_process(false)
	app.call("_on_expedition_requested")
	_closed(app, "archive")
	_press(app, "new" if damage else "continue")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-survey-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_reef-0-1")
	_press(app, "launch")
	_closed(app, "launch confirmation")
	_press(app, "confirm")
	var model: RefCounted = app.get("sim")
	var state: Dictionary = app.get("expedition_state")
	_check(app.get("screen") == "running" and state.status == "active" and state.revision == 1, "real paid State/Store launch")
	_check(state.has("damage_control") == damage and model.snapshot().has("damage_control") == damage, "unchanged expedition eligibility")
	var oracle: RefCounted = Sim.new()
	_check(oracle.reset_expedition(State.launch_spec(state)), "independent uninstrumented Sim launch")
	for tick: int in range(40):
		var controls: Dictionary = {"throttle": 0.7, "steer": 0.1, "power": 0}
		app.call("_advance_simulation", DT, controls)
		_check(oracle.step(DT, controls) == model.snapshot(), "legal model evolution before inspection")
	app.call("_publish", 0.0)
	app.call("_on_segment_action", "start")
	var snapshot: Dictionary = model.snapshot().duplicate(true)
	var state_bytes: PackedByteArray = var_to_bytes(state)
	var store_bytes: PackedByteArray = _store_bytes(app)
	var files: Dictionary = _files()
	var observers: PackedByteArray = _observers(app)
	app.call("_on_focus_exited")
	_check(app.get("screen") == "paused", "actual focus-loss pause")
	_closed(app, "new pause starts closed")
	var hud: Node = app.get("expedition_hud")
	for iteration: int in range(3):
		_press(app, "inspect_open")
		await _settle()
		_check(hud.get("_inspection_open"), "native open")
		var view: Dictionary = hud.get("_view")
		var bundle: Dictionary = view.navigation_inspection
		_check(bundle.time == snapshot.time and view.voyage == snapshot and bundle.navigation == Nav.project(snapshot, String(app.get("_nav_route")), int(app.get("_nav_index"))), "one paused snapshot for voyage, time and target")
		_check(bundle.approach == app.get("navigation_approach").view() and bundle.leg == app.get("_nav_leg_view"), "frozen observer views copied without sampling")
		var scroll: ScrollContainer = hud.get("_scroll")
		var bar: VScrollBar = scroll.get_v_scroll_bar()
		bar.value = bar.max_value # Native scrollbar interaction, not a private UI offset.
		await _settle()
		var offset: int = scroll.scroll_vertical
		app.call("_present_expedition")
		await _settle()
		_check(hud.get("_inspection_open") and hud.get("_scroll").scroll_vertical == offset, "ordinary presentation preserves open/scroll")
		_press(app, "mute")
		await _settle()
		_check(hud.get("_inspection_open") and hud.get("_scroll").scroll_vertical == offset, "mute preserves open/scroll")
		app.call("_advance_simulation", 2.0, {"throttle": 1.0})
		for key: Key in [KEY_N, KEY_B, KEY_C, KEY_J, KEY_K, KEY_L]:
			_edge(app, key)
		_check(model.snapshot() == snapshot and _observers(app) == observers, "inspection and paused inputs leave model/navigation/observers frozen")
		_check(var_to_bytes(app.get("expedition_state")) == state_bytes and _files() == files and _store_bytes(app) == store_bytes, "complete State/archive/backups/records/sidecars unchanged")
		_press(app, "inspect_close")
		_press(app, "inspect_open")
		await _settle()
		_check(hud.get("_scroll").scroll_vertical == 0, "close/reopen resets top")
		_press(app, "inspect_close")
	if damage:
		await _geometry(app)
		_check(model.snapshot() == snapshot and _observers(app) == observers and _files() == files, "synthetic layout presentation has no driving/model/disk effect")
	_press(app, "inspect_open")
	var held := InputEventKey.new()
	held.keycode = KEY_B
	held.pressed = true
	app.call("_input", held)
	var frozen_index: int = int(app.get("_nav_index"))
	_press(app, "resume")
	_closed(app, "native resume")
	app.call("_input", held)
	_check(app.get("_nav_index") == frozen_index, "held navigation cannot replay across pause/resume")
	held.pressed = false
	app.call("_input", held)
	for tick: int in range(12):
		var controls: Dictionary = {"throttle": 0.8, "steer": -0.2, "power": 1}
		app.call("_advance_simulation", DT, controls)
		_check(oracle.step(DT, controls) == model.snapshot(), "independent Sim identical after inspection")
	_edge(app, KEY_N)
	app.call("_on_pause_requested")
	_closed(app, "route change then new pause")
	_press(app, "inspect_open")
	_check(hud.get("_view").navigation_inspection.navigation.route_id == app.get("_nav_route"), "resumed route selection replaces old target")
	_edge(app, KEY_P)
	_closed(app, "P resume")
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	_edge(app, KEY_ESCAPE)
	_closed(app, "Escape resume")
	# Synthetic missing-publication fixture: never advanced through Sim.
	var original: Dictionary = model.contract
	model.contract = original.duplicate(true)
	model.contract.hazards = []
	app.set("_nav_route", "reef-0-1")
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	var unavailable: Dictionary = hud.get("_view").navigation_inspection
	_check(not unavailable.navigation.active and not unavailable.motion.available and not unavailable.clearance.available and not unavailable.leg.available and unavailable.approach.state == "unselected", "vanished selection explicitly replaces every old reading")
	model.contract = original
	# Guards and cleanup use real presentation; synthetic pending/conflict flags are restored.
	for guard: String in ["pending", "conflict"]:
		if guard == "pending":
			app.set("_pending", {"fixture": true})
		else:
			app.set("_expedition_conflict", true)
		app.call("_present_expedition")
		_closed(app, guard)
		_check(not hud.get("_buttons").has("inspect_open"), "guard wins over inspector")
		if guard == "pending":
			app.set("_pending", {})
		else:
			app.set("_expedition_conflict", false)
		app.call("_present_expedition")
	_press(app, "inspect_open")
	_press(app, "abandon")
	_closed(app, "abandon confirmation")
	_press(app, "cancel")
	_closed(app, "confirmation cancelled")
	_press(app, "inspect_open")
	_press(app, "resume")
	if damage:
		var ticks: int = 0
		while app.get("screen") == "running" and ticks < 10000:
			var controls: Dictionary = {"throttle": 1.0, "scan": true, "power": 2}
			app.call("_advance_simulation", DT, controls)
			_check(oracle.step(DT, controls) == model.snapshot(), "legal natural terminal matches independent Sim")
			ticks += 1
		_check(app.get("screen") == "debrief" and model.snapshot().phase == "failed", "real natural terminal settlement")
		_closed(app, "terminal")
		_press(app, "dock")
	else:
		app.call("_on_pause_requested")
		_press(app, "abandon")
		_press(app, "confirm")
	_closed(app, "dock")
	_press(app, "retreat")
	_press(app, "confirm")
	_press(app, "restart")
	_press(app, "confirm")
	_closed(app, "campaign replacement")
	app.call("_on_expedition_action", "reload", "")
	_closed(app, "reload")
	_press(app, "desk")
	_closed(app, "quickplay")
	for id: String in Sim.CONTRACTS:
		app.call("_on_contract_selected", id)
		app.call("_on_start_requested")
		app.call("_on_pause_requested")
		_closed(app, "quickplay pause " + id)
		app.call("_on_briefing_requested")
	viewport.queue_free()
	await _settle()


func _geometry(app: Node) -> void:
	print("APP stage74 synthetic presentation fixtures; native geometry only")
	var hud: Node = app.get("expedition_hud")
	_press(app, "inspect_open")
	var base: Dictionary = hud.get("_view").duplicate(true)
	for size: Vector2i in SIZES + [SIZES[0], SIZES[3], SIZES[0]]:
		app.get_viewport().size = size
		for name: String in ["無空白海界Ω".repeat(150), "短礁", "多行礁\n".repeat(320) + "[b]尾部[/b]"]:
			var public: Dictionary = {"time": 22.125, "position": Vector2.ZERO, "velocity": Vector2(1, -2), "heading": 0.0,
				"harbor": Vector2(0, -10), "beacon": Vector2(40, 0), "hazards": [{"kind": "reef", "name": name, "position": Vector2(4, -5), "radius": 1.0}]}
			var view: Dictionary = base.duplicate(true)
			view.navigation_inspection = Inspection.compose(public, Nav.project(public, "reef-0-1", 0), {}, {})
			hud.present(view)
			await _settle()
			var scroll: ScrollContainer = hud.get("_scroll")
			var body: VBoxContainer = hud.get("_inspection_body")
			var bounds := Rect2(Vector2.ZERO, Vector2(size)).grow(1.0)
			var buttons: Dictionary = hud.get("_buttons")
			_check(scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and scroll.clip_contents, "vertical clipped native inspector")
			_check(bounds.encloses(hud.get("_root").get_global_rect()) and bounds.encloses(scroll.get_global_rect()), "bounded viewport " + str(size))
			for id: String in ["inspect_close", "resume", "abandon", "mute", "quit"]:
				var button: Button = buttons[id]
				_check(bounds.encloses(button.get_global_rect()) and button.is_visible_in_tree(), "pause action contained " + id + str(size))
				_check(not button.get_global_rect().intersects(scroll.get_global_rect()), "pause action outside scroll " + id)
			var labels: Array[Node] = body.find_children("Inspection_*", "Label", true, false)
			_check(labels.size() == 5, "five grouped instrument sections")
			for label: Label in labels:
				_check(label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and label.size.y >= label.get_minimum_size().y, "plain wrapped full-height source")
				_check(label.get_global_rect().position.x >= scroll.get_global_rect().position.x and label.get_global_rect().end.x <= scroll.get_global_rect().end.x + 1.0, "text horizontal containment")
			var clearance: Label = body.find_child("Inspection_clearance", true, false)
			_check(clearance.text.contains(name), "multiline/Unicode source preserved, no truncation or markup parsing")
			var previous: Rect2 = Rect2()
			for child: Control in body.get_children():
				var rect: Rect2 = child.get_global_rect()
				_check(previous == Rect2() or previous.end.y <= rect.position.y + 1.0, "actual containers do not overlap after shrink/resize")
				previous = rect
			var bar: VScrollBar = scroll.get_v_scroll_bar()
			_check(scroll.scroll_vertical <= maxi(0, ceili(bar.max_value - bar.page)), "scroll clamped after replacement")
			bar.value = bar.max_value
			await _settle()
			var final_label: Label = body.find_child("InspectionBoundary", true, false)
			_check(scroll.get_global_rect().grow(1).encloses(final_label.get_global_rect()), "final section reachable with native scrollbar %s chars=%d scroll=%s body=%s end=%s bar=%.2f/%.2f/%.2f" % [size, name.length(), scroll.get_global_rect(), body.get_global_rect(), final_label.get_global_rect(), bar.value, bar.max_value, bar.page])
			bar.value = bar.min_value
			await _settle()
			_check(scroll.scroll_vertical == 0 and scroll.get_global_rect().grow(1).encloses(body.get_child(0).get_global_rect()), "native scrollbar returns to top")
			bar.value = bar.max_value # Leave the old tall view at the bottom before replacing content.
	# Resize an already open inspector without another presentation call.
	for size: Vector2i in [SIZES[1], SIZES[0], SIZES[3]]:
		app.get_viewport().size = size
		await _settle()
		var scroll: ScrollContainer = hud.get("_scroll")
		var bar: VScrollBar = scroll.get_v_scroll_bar()
		bar.value = bar.max_value
		await _settle()
		var final_label: Label = hud.get("_inspection_body").find_child("InspectionBoundary", true, false)
		_check(scroll.get_global_rect().grow(1).encloses(final_label.get_global_rect()), "resize-only final section reachable " + str(size))
	app.call("_present_expedition")
	await _settle()
	_press(app, "inspect_close")
