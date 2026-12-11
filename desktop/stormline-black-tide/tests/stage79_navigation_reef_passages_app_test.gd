extends SceneTree
## Independent Stage79 application entry. Shared harness pattern, new contact oracles.
## Synthetic public/guard/layout fixtures are explicitly labeled; no inherited suites.
const MainScene = preload("res://scenes/main.tscn")
const State = preload("res://src/expedition_state.gd")
const Store = preload("res://src/expedition_store.gd")
const Sim = preload("res://src/storm_sim.gd")
const Records = preload("res://src/storm_records.gd")
const Nav = preload("res://src/public_navigation.gd")
const Preview = preload("res://src/navigation_route_preview.gd")
const Passages = preload("res://src/navigation_reef_passages.gd")
const Inspection = preload("res://src/navigation_inspection.gd")
const DT: float = 1.0 / 30.0
const SIZES: Array[Vector2i] = [Vector2i(960, 600), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]
var checks: int = 0
var failures: int = 0
var folder: String
var records_path: String


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL stage79 app: " + note)


func _files() -> Dictionary:
	var result: Dictionary = {}
	for file: String in DirAccess.get_files_at(folder):
		result[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return result


func _script_memory(object: Object) -> Dictionary:
	var result: Dictionary = {}
	for property: Dictionary in object.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and property.name != "script":
			result[property.name] = object.get(property.name)
	return result.duplicate(true)


func _observers(app: Node) -> PackedByteArray:
	var result: Array = []
	for field: String in ["review", "segments", "voyage_reference", "navigation_approach", "storm_markers"]:
		result.append(_script_memory(app.get(field)))
	for field: String in ["_nav_route", "_nav_index", "_nav_leg", "_nav_leg_view", "_archive", "_pending", "_work_order", "_terminal"]:
		result.append(app.get(field))
	return var_to_bytes(result)


func _baseline(app: Node) -> Array:
	return [app.get("sim").snapshot().duplicate(true), var_to_bytes(app.get("expedition_state")),
		var_to_bytes(_script_memory(app.get("_expedition_store"))), _observers(app), _files()]


func _unchanged(app: Node, before: Array, note: String) -> void:
	var after: Array = _baseline(app)
	for i: int in range(before.size()):
		_check(after[i] == before[i], note + " model/State/Store/observers/files %d" % i)


func _settle() -> void:
	for frame: int in range(8):
		await process_frame


func _press(app: Node, id: String) -> void:
	var buttons: Dictionary = app.get("expedition_hud").get("_buttons")
	_check(buttons.has(id), "native control " + id)
	if buttons.has(id):
		var button: Button = buttons[id]
		_check(button.is_visible_in_tree() and not button.disabled, "accessible control " + id)
		button.pressed.emit()


func _key(app: Node, key: Key, release: bool = true) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	app.call("_input", event)
	app.call("_unhandled_input", event)
	if release:
		event.pressed = false
		app.call("_input", event)


func _hidden(app: Node, note: String) -> void:
	var hud: Node = app.get("expedition_hud")
	_check(not hud.get("_inspection_open") and hud.get("_inspection_body") == null, "no inspector references " + note)
	var view: Dictionary = hud.get("_view")
	_check(view.get("navigation_reef_passages", {}).is_empty(), "no stale passages " + note)
	for field: String in ["navigation_inspection", "navigation_route_preview"]:
		_check(view.get(field, {}).is_empty(), "stage80 no stale " + field + " " + note)
	_check(not hud.get("_buttons").has("inspect_close"), "no stale open control " + note)
	if not hud.visible:
		_check(view.is_empty() and hud.get("_buttons").is_empty(), "hidden presentation detached " + note)


func _preview(app: Node) -> Dictionary:
	return app.get("expedition_hud").get("_view").get("navigation_reef_passages", {})


func _verify_actual_route(app: Node) -> void:
	var snapshot: Dictionary = app.get("sim").snapshot()
	var navigation: Dictionary = Nav.project(snapshot, String(app.get("_nav_route")), int(app.get("_nav_index")))
	var report: Dictionary = _preview(app)
	var hud: Node = app.get("expedition_hud")
	var distance: Dictionary = hud.get("_view").navigation_route_preview
	_check(report.available and report.time == snapshot.time and report.route_id == navigation.route_id and report.index == navigation.index, "frozen public identity/time")
	_check(report.count == navigation.count and report.steps.size() == navigation.count - navigation.index, "complete remaining manual steps")
	var origin: Vector2 = snapshot.position
	var offset: float = 0.0
	var expected_count: int = 0
	for i: int in range(distance.steps.size()):
		var source: Dictionary = distance.steps[i]
		var step: Dictionary = report.steps[i]
		var target: Vector2 = source.target
		var dx: float = float(target.x) - float(origin.x)
		var dy: float = float(target.y) - float(origin.y)
		var squared: float = dx * dx + dy * dy
		var length_m: float = sqrt(squared)
		_check(step.origin == origin and step.target == target and step.number == navigation.index + i + 1, "actual step chain and original numbering")
		_check(absf(step.reference_start_m - offset) < 1e-6 and absf(step.reference_end_m - offset - length_m) < 1e-6, "independently measured cumulative reference")
		var expected: Array = []
		if squared > 0.0:
			for h: int in range(snapshot.hazards.size()):
				var reef: Dictionary = snapshot.hazards[h]
				if reef.get("kind", "reef") != "reef":
					continue
				# Independent ordinary quadratic oracle; real-world magnitudes only.
				var ox: float = float(reef.position.x) - float(origin.x)
				var oy: float = float(reef.position.y) - float(origin.y)
				var radius: float = float(reef.get("radius", 0.0))
				var dot: float = ox * dx + oy * dy
				var t: float = clampf(dot / squared, 0.0, 1.0)
				var clearance: float = sqrt(pow(ox - t * dx, 2) + pow(oy - t * dy, 2)) - radius
				if clearance > 0.0:
					continue
				var discriminant: float = dot * dot - squared * (ox * ox + oy * oy - radius * radius)
				var root_m: float = sqrt(maxf(0.0, discriminant))
				expected.append({"index": h, "start": clampf((dot - root_m) / length_m, 0.0, length_m),
					"end": clampf((dot + root_m) / length_m, 0.0, length_m), "clearance": clearance,
					"start_clipped": ox * ox + oy * oy < radius * radius,
					"end_clipped": pow(float(reef.position.x) - float(target.x), 2) + pow(float(reef.position.y) - float(target.y), 2) < radius * radius})
		_check(step.contacts.size() == expected.size(), "all actual public circle contacts, no hidden targets")
		expected_count += expected.size()
		for item: Dictionary in expected:
			var found: Dictionary = {}
			for contact: Dictionary in step.contacts:
				if contact.hazard_index == item.index:
					found = contact
			_check(not found.is_empty(), "original actual hazard index")
			if found.is_empty():
				continue
			_check(absf(found.start_m - item.start) < 1e-5 and absf(found.end_m - item.end) < 1e-5, "independent quadratic interval")
			_check(absf(found.clearance_m - item.clearance) < 1e-5 and found.start_clipped == item.start_clipped and found.end_clipped == item.end_clipped, "actual clearance and clipped boundaries")
			_check(absf(found.reference_start_m - offset - item.start) < 1e-5 and absf(found.reference_end_m - offset - item.end) < 1e-5, "actual cumulative contact offsets")
		var last: float = -1.0
		var last_index: int = -1
		for contact: Dictionary in step.contacts:
			_check(contact.start_m > last or (contact.start_m == last and contact.hazard_index > last_index), "actual deterministic within-leg order")
			last = contact.start_m
			last_index = contact.hazard_index
		offset += length_m
		origin = target
	_check(report.contacts.size() == expected_count and absf(report.reference_total_m - offset) < 1e-6, "whole report cardinality/reference without summing overlap")
	var label: Label = hud.get("_inspection_body").find_child("ReefPassagesText", true, false)
	_check(label != null and label.text == report.text, "native ordinary Label consumes separate report")
	_check(hud.get("_view").navigation_inspection == Inspection.compose(snapshot, navigation, app.get("_nav_leg_view"), app.get("navigation_approach").view()), "old five instruments/schema independent")
	_check(distance == Preview.project(snapshot, navigation), "Stage78 independent preview preserved")


func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless native geometry only")
	folder = OS.get_environment("TMP").path_join("stage79-fixtures")
	_check(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolated fixtures")
	records_path = folder.path_join("scores.json")
	var records: RefCounted = Records.new(records_path)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "seed real scores and sidecars")
	var scores: Dictionary = _files()
	await _campaign(false)
	await _campaign(true)
	var after: Dictionary = _files()
	for name: String in scores:
		_check(after[name] == scores[name], "score/backup/sidecar bytes preserved " + name)
	print("PASS stage79_navigation_reef_passages_app checks=%d failures=%d; headless application/layout only" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _campaign(damage: bool) -> void:
	var path: String = folder.path_join("enabled.json" if damage else "legacy.json")
	if not damage:
		_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "legacy save without extension")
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
	_hidden(app, "archive")
	_press(app, "new" if damage else "continue")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-survey-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_reef-0-1")
	_press(app, "launch")
	_hidden(app, "launch confirmation")
	_press(app, "confirm")
	var model: RefCounted = app.get("sim")
	var state: Dictionary = app.get("expedition_state")
	_check(state.status == "active" and state.revision == 1 and app.get("screen") == "running", "saved paid departure")
	_check(Store.new(path).load_state().state == state and FileAccess.file_exists(path + ".bak"), "paid departure verified on disk with backup")
	_check(state.has("damage_control") == damage and model.snapshot().has("damage_control") == damage, "legacy/enabled compatibility")
	_hidden(app, "running")
	var oracle: RefCounted = Sim.new()
	_check(oracle.reset_expedition(State.launch_spec(state)), "independent equivalent Sim")
	for tick: int in range(24):
		var controls: Dictionary = {"throttle": 0.65, "steer": 0.12, "power": 0}
		app.call("_advance_simulation", DT, controls)
		_check(oracle.step(DT, controls) == model.snapshot(), "legal step before preview")
	app.call("_on_segment_action", "start")
	app.call("_publish", 0.0)
	var before: Array = _baseline(app)
	app.call("_on_focus_exited")
	_check(app.get("screen") == "paused", "real focus loss freezes expedition")
	_check(_preview(app).available, "eligible pause captures route preview")
	for repeat: int in range(2):
		_press(app, "inspect_open")
		await _settle()
		_verify_actual_route(app)
		var hud: Node = app.get("expedition_hud")
		var scroll: ScrollContainer = hud.get("_scroll")
		scroll.get_v_scroll_bar().value = scroll.get_v_scroll_bar().max_value
		await _settle()
		var offset: int = scroll.scroll_vertical
		var frozen: PackedByteArray = var_to_bytes(_preview(app))
		app.call("_present_expedition")
		await _settle()
		_check(hud.get("_scroll").scroll_vertical == offset and var_to_bytes(_preview(app)) == frozen, "repeat presentation preserves scroll and frozen route")
		_press(app, "mute")
		await _settle()
		_check(hud.get("_scroll").scroll_vertical == offset and var_to_bytes(_preview(app)) == frozen, "mute preserves native scroll/content")
		for key: Key in [KEY_N, KEY_B, KEY_C, KEY_J, KEY_K, KEY_L, KEY_PAGEDOWN, KEY_PAGEUP, KEY_END, KEY_HOME]:
			_key(app, key)
		app.call("_advance_simulation", 2.0, {"throttle": 1.0})
		_unchanged(app, before, "paused render, keys, mute")
		_press(app, "inspect_close")
		_press(app, "inspect_open")
		await _settle()
		_check(hud.get("_scroll").scroll_vertical == 0, "native reopen resets scroll")
		_press(app, "inspect_close")
	if damage:
		await _layout(app)
		await _stage80_pause_stability(app)
		_unchanged(app, before, "synthetic layout isolated")
	_press(app, "inspect_open")
	_key(app, KEY_B, false)
	var index: int = int(app.get("_nav_index"))
	_press(app, "resume")
	_hidden(app, "resume")
	var held := InputEventKey.new()
	held.keycode = KEY_B
	held.pressed = true
	app.call("_input", held)
	_check(app.get("_nav_index") == index, "held B cannot replay after resume")
	held.pressed = false
	app.call("_input", held)
	for tick: int in range(12):
		var controls: Dictionary = {"throttle": 0.8, "steer": -0.15, "power": 1}
		app.call("_advance_simulation", DT, controls)
		_check(oracle.step(DT, controls) == model.snapshot(), "legal step after preview equals independent Sim")
	# Real selection actions; no automatic advance at presentation or proximity.
	for route_index: int in range(4):
		app.call("_on_pause_requested")
		_press(app, "inspect_open")
		if route_index < 3:
			_verify_actual_route(app)
		else:
			_check(_preview(app).state == "finished" and not _preview(app).has("reference_total_m"), "actual manual completion")
		_press(app, "resume")
		if route_index < 3:
			_key(app, KEY_B)
	_key(app, KEY_C)
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	_check(_preview(app).state == "unselected", "clear replaces finished content")
	_press(app, "resume")
	_key(app, KEY_N)
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	_verify_actual_route(app)
	# Synthetic replaced public selection; no simulated gameplay claims.
	var original: Dictionary = model.contract
	model.contract = original.duplicate(true)
	model.contract.hazards = []
	app.set("_nav_route", "reef-0-1")
	app.set("_nav_index", 0)
	app.call("_present_expedition")
	_check(_preview(app).state == "unavailable" and not _preview(app).has("reference_total_m"), "valid-to-unavailable replaces old route")
	var replaced_label: Label = app.get("expedition_hud").get("_inspection_body").find_child("ReefPassagesText", true, false)
	_check(replaced_label.text.contains("不可用") and not replaced_label.text.contains("总距"), "stale total removed from native Label")
	model.contract = original
	app.call("_present_expedition")
	_verify_actual_route(app)
	var synthetic_public: Dictionary = model.snapshot().duplicate(true)
	synthetic_public.hazards.append({"position": Vector2.ZERO, "radius": -1.0})
	var synthetic_view: Dictionary = app.get("expedition_hud").get("_view").duplicate(true)
	synthetic_view.navigation_route_preview = Preview.project(synthetic_public, Nav.project(model.snapshot(), String(app.get("_nav_route")), int(app.get("_nav_index"))))
	synthetic_view.navigation_reef_passages = Passages.project(synthetic_public, synthetic_view.navigation_route_preview)
	app.get("expedition_hud").present(synthetic_view)
	_check(synthetic_view.navigation_route_preview.available and not _preview(app).available and _preview(app).contacts.is_empty(), "synthetic bad hazards remove whole report while valid Stage78 distance remains")
	app.call("_present_expedition")
	_verify_actual_route(app)
	# Synthetic guard flags; the actual pause eligibility code handles cleanup.
	for guard: String in ["pending", "conflict", "inactive", "terminal"]:
		var saved_state: Dictionary = app.get("expedition_state").duplicate(true)
		var phase: String = model.phase
		match guard:
			"pending": app.set("_pending", {"synthetic": true})
			"conflict": app.set("_expedition_conflict", true)
			"inactive": app.get("expedition_state").status = "dock"
			"terminal": model.phase = "success"
		app.call("_present_expedition")
		_hidden(app, "synthetic " + guard)
		app.set("_pending", {})
		app.set("_expedition_conflict", false)
		app.set("expedition_state", saved_state)
		model.phase = phase
		app.call("_present_expedition")
		_press(app, "inspect_open")
	_press(app, "abandon")
	_hidden(app, "confirmation")
	_press(app, "cancel")
	_press(app, "inspect_open")
	_key(app, KEY_P)
	_hidden(app, "P resume")
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	_key(app, KEY_ESCAPE)
	_hidden(app, "Escape resume")
	if damage:
		var ticks: int = 0
		while app.get("screen") == "running" and ticks < 10000:
			var controls: Dictionary = {"throttle": 1.0, "scan": true, "power": 2}
			app.call("_advance_simulation", DT, controls)
			_check(oracle.step(DT, controls) == model.snapshot(), "natural terminal legal Sim equivalence")
			ticks += 1
		_check(app.get("screen") == "debrief" and model.snapshot().phase == "failed", "real terminal settlement")
		_hidden(app, "terminal debrief")
		_press(app, "dock")
	else:
		app.call("_on_pause_requested")
		_press(app, "abandon")
		_press(app, "confirm")
	_hidden(app, "return dock")
	app.call("_on_expedition_action", "reload", "")
	_hidden(app, "actual reload")
	_press(app, "continue")
	_press(app, "retreat")
	_press(app, "confirm")
	_press(app, "restart")
	_press(app, "confirm")
	_hidden(app, "replacement expedition")
	_press(app, "desk")
	_hidden(app, "quickplay")
	for id: String in Sim.CONTRACTS:
		app.call("_on_contract_selected", id)
		app.call("_on_start_requested")
		app.call("_on_pause_requested")
		_hidden(app, "quickplay pause " + id)
		app.call("_on_briefing_requested")
	viewport.queue_free()
	await _settle()


func _layout(app: Node) -> void:
	print("APP stage79 synthetic layout fixtures; native headless geometry only")
	var hud: Node = app.get("expedition_hud")
	_press(app, "inspect_open")
	var base: Dictionary = hud.get("_view").duplicate(true)
	for size: Vector2i in SIZES + [SIZES[0], SIZES[3], SIZES[0]]:
		app.get_viewport().size = size
		for name: String in ["長航点Ω[b]原文[/b]".repeat(100), "短", "多行航点\n".repeat(140) + "[b]尾部[/b]", "短"]:
			var public: Dictionary = {"time": 42.125, "position": Vector2.ZERO, "harbor": Vector2(40, 0), "beacon": Vector2(40, -30),
				"hazards": [{"kind": "reef", "name": name, "position": Vector2(4, -15), "radius": 200.0}]}
			var navigation: Dictionary = Nav.project(public, "reef-0-1", 0)
			var view: Dictionary = base.duplicate(true)
			view.navigation_inspection = Inspection.compose(public, navigation, {}, {})
			view.navigation_route_preview = Preview.project(public, navigation)
			view.navigation_reef_passages = Passages.project(public, view.navigation_route_preview)
			var expected: String = view.navigation_reef_passages.text
			hud.present(view)
			view.navigation_reef_passages.text = "mutated caller"
			view.navigation_reef_passages.steps[0].contacts.clear()
			view.navigation_reef_passages.contacts.clear()
			await _settle()
			var scroll: ScrollContainer = hud.get("_scroll")
			var body: VBoxContainer = hud.get("_inspection_body")
			var bounds := Rect2(Vector2.ZERO, Vector2(size)).grow(1.0)
			_check(scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and scroll.clip_contents, "single clipped vertical scroll")
			_check(bounds.encloses(scroll.get_global_rect()) and bounds.encloses(hud.get("_root").get_global_rect()), "layout fits " + str(size))
			for id: String in ["inspect_close", "resume", "abandon", "mute", "quit"]:
				var button: Button = hud.get("_buttons")[id]
				_check(bounds.encloses(button.get_global_rect()) and button.is_visible_in_tree(), "actions remain accessible " + id)
				_check(not button.get_global_rect().intersects(scroll.get_global_rect()), "actions outside scroll " + id)
			_check(body.find_children("Inspection_*", "Label", true, false).size() == 5, "all original instrument sections retained")
			var label: Label = body.find_child("ReefPassagesText", true, false)
			_check(label.text == expected and label.text.contains(name), "new Label exact Unicode/markup/newlines, deeply isolated")
			_check(label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and label.size.y >= label.get_minimum_size().y, "wrapping full-height ordinary Label")
			_check(label.get_global_rect().position.x >= scroll.get_global_rect().position.x and label.get_global_rect().end.x <= scroll.get_global_rect().end.x + 1.0, "preview horizontal containment")
			var end: float = 0.0
			for child: Control in body.get_children():
				_check(child.position.y >= end - 1.0, "native section rectangles do not overlap")
				end = child.position.y + child.size.y
			_check(absf(body.size.y - end) <= 1.0 and absf(body.custom_minimum_size.y - end) <= 1.0, "no stale minimum-height blank space after shrink")
			var bar: VScrollBar = scroll.get_v_scroll_bar()
			_check(scroll.scroll_vertical <= maxi(0, ceili(bar.max_value - bar.page)), "deferred native scroll clamp")
			bar.value = bar.max_value
			await _settle()
			var final: Label = body.find_child("InspectionBoundary", true, false)
			_check(scroll.get_global_rect().grow(1).encloses(final.get_global_rect()), "final row reachable " + str(size))
			bar.value = bar.min_value
			await _settle()
			_check(scroll.scroll_vertical == 0 and scroll.get_global_rect().grow(1).encloses(body.get_child(0).get_global_rect()), "native top reachable")
			bar.value = bar.max_value
	for size: Vector2i in [SIZES[1], SIZES[0], SIZES[3]]:
		app.get_viewport().size = size
		await _settle()
		var scroll: ScrollContainer = hud.get("_scroll")
		scroll.get_v_scroll_bar().value = scroll.get_v_scroll_bar().max_value
		await _settle()
		_check(scroll.get_global_rect().grow(1).encloses(hud.get("_inspection_body").find_child("InspectionBoundary", true, false).get_global_rect()), "resize-only final row reachable")
	app.call("_present_expedition")
	await _settle()
	_press(app, "inspect_close")


## Stage80 additions reuse the real paid campaign, never an extra contract/suite.
func _stage80_pause_stability(app: Node) -> void:
	var start_checks: int = checks
	var before: Array = _baseline(app)
	var hud: Node = app.get("expedition_hud")
	var base: Dictionary = hud.get("_view").duplicate(true)
	_press(app, "inspect_open")
	for value: Variant in [null, [], true, 7, "markup Ω[b]text[/b]"]:
		var malformed: Dictionary = base.duplicate(true)
		for field: String in ["navigation_inspection", "navigation_route_preview", "navigation_reef_passages"]:
			malformed[field] = value
		hud.present(malformed)
		for field: String in ["navigation_inspection", "navigation_route_preview", "navigation_reef_passages"]:
			_check(hud.get("_view")[field].is_empty(), "stage80 malformed optional reading replaced atomically " + field)
		_check(hud.get("_inspection_body").find_children("Inspection_*", "Label", true, false).size() == 5, "stage80 malformed readings retain five original sections")
	for guard: String in ["inspection_available", "pending", "conflict", "confirmation"]:
		var guarded: Dictionary = base.duplicate(true)
		guarded[guard] = "abandon" if guard == "confirmation" else guard != "inspection_available"
		hud.present(guarded)
		_hidden(app, "stage80 synthetic " + guard)
		for field: String in ["navigation_inspection", "navigation_route_preview", "navigation_reef_passages"]:
			_check(hud.get("_view")[field].is_empty(), "stage80 all inspection payloads clear at guard " + field)
	# Do not await between replacements: old deferred callbacks must be invalidated.
	for repeat: int in range(5):
		hud.present(base)
		_press(app, "inspect_open")
		hud.present(base)
		hud.close()
	await _settle()
	_hidden(app, "stage80 deferred close/reopen race")
	app.call("_present_expedition")
	_press(app, "inspect_open")
	for size: Vector2i in [Vector2i(960, 360), Vector2i(1280, 360), Vector2i(960, 480), SIZES[0]]:
		app.get_viewport().size = size
		for text: String in ["短窗口Ω[b]原文[/b]\n".repeat(80), "短"]:
			var view: Dictionary = base.duplicate(true)
			view.navigation_reef_passages.text = text
			hud.present(view)
			await _settle()
			var scroll: ScrollContainer = hud.get("_scroll")
			var body: VBoxContainer = hud.get("_inspection_body")
			var bounds: Rect2 = Rect2(Vector2.ZERO, Vector2(size)).grow(1.0)
			_check(hud.get("_root").find_children("*", "ScrollContainer", true, false).size() == 1, "stage80 exactly one native scroll after rapid redraw")
			_check(bounds.encloses(scroll.get_global_rect()) and scroll.size.y > 0.0, "stage80 short-window scroll has reachable area " + str(size))
			for id: String in ["inspect_close", "resume", "abandon", "mute", "quit"]:
				var button: Button = hud.get("_buttons")[id]
				_check(bounds.encloses(button.get_global_rect()) and button.is_visible_in_tree(), "stage80 short-window native action reachable " + id)
			_check(body.find_child("ReefPassagesText", true, false).text == text, "stage80 long Unicode/markup-like/multiline exact plain text")
			var bar: VScrollBar = scroll.get_v_scroll_bar()
			_check(scroll.scroll_vertical <= maxi(0, ceili(bar.max_value - bar.page)), "stage80 replacement clamps saved scroll")
			bar.value = bar.max_value
			await _settle()
			var boundary: Label = body.find_child("InspectionBoundary", true, false)
			_check(absf(boundary.get_global_rect().end.y - scroll.get_global_rect().end.y) <= 1.0, "stage80 final line reachable even below a full-label viewport")
	app.get_viewport().size = SIZES[2]
	app.call("_present_expedition")
	await _settle()
	_press(app, "inspect_close")
	_unchanged(app, before, "stage80 malformed/race/short-layout only")
	print("APP stage80 pause added checks=%d failures=%d" % [checks - start_checks, failures])
