extends SceneTree
## Independent Stage81 Main/State/Store/native HUD journey. Layout and guard
## anomalies below are synthetic, not human rendering or gameplay acceptance.
const MainScene = preload("res://scenes/main.tscn")
const State = preload("res://src/expedition_state.gd")
const Store = preload("res://src/expedition_store.gd")
const Sim = preload("res://src/storm_sim.gd")
const Records = preload("res://src/storm_records.gd")
const Nav = preload("res://src/public_navigation.gd")
const Preview = preload("res://src/navigation_route_preview.gd")
const Comparison = preload("res://src/navigation_route_comparison.gd")
const DT: float = 1.0 / 30.0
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
		print("FAIL stage81 app: " + note)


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


func _report(app: Node) -> Dictionary:
	return app.get("expedition_hud").get("_view").get("navigation_route_comparison", {})


func _hidden(app: Node, note: String) -> void:
	var hud: Node = app.get("expedition_hud")
	_check(not hud.get("_inspection_open") and hud.get("_inspection_body") == null, "closed inspector " + note)
	for field: String in ["navigation_inspection", "navigation_route_preview", "navigation_reef_passages", "navigation_route_comparison"]:
		_check(hud.get("_view").get(field, {}).is_empty(), "cleared " + field + " " + note)
	_check(not hud.get("_buttons").has("inspect_close"), "no stale inspector action " + note)


func _verify(app: Node) -> void:
	var public: Dictionary = app.get("sim").snapshot()
	var nav: Dictionary = Nav.project(public, String(app.get("_nav_route")), int(app.get("_nav_index")))
	var report: Dictionary = _report(app)
	_check(report.available and report.time == public.time and report.rows.size() == nav.routes.size(), "same frozen public time and complete real candidate list")
	_check(report == Comparison.project(public, nav), "Main passes the actual frozen public and Navigation projection")
	for i: int in range(nav.routes.size()):
		var route: Dictionary = nav.routes[i]
		var row: Dictionary = report.rows[i]
		_check(row.route_id == route.id and row.route_label == route.label and row.points == route.points, "original actual candidate order and full public points")
		_check(row.current == (route.id == nav.route_id), "actual current marker by ID")
		# Independent scalar, nearest-point circle oracle at ordinary game magnitudes.
		var origin: Vector2 = public.position
		var total: float = 0.0
		var penetrating: int = 0
		var tangent: int = 0
		var reefs: Dictionary = {}
		for point: Dictionary in route.points:
			var dx: float = float(point.position.x) - float(origin.x)
			var dy: float = float(point.position.y) - float(origin.y)
			var squared: float = dx * dx + dy * dy
			total += sqrt(squared)
			if squared > 0.0:
				for h: int in range(public.hazards.size()):
					var reef: Dictionary = public.hazards[h]
					if reef.get("kind", "reef") != "reef":
						continue
					var x: float = float(reef.position.x) - float(origin.x)
					var y: float = float(reef.position.y) - float(origin.y)
					var t: float = clampf((x * dx + y * dy) / squared, 0.0, 1.0)
					var gap: float = pow(x - t * dx, 2) + pow(y - t * dy, 2) - pow(float(reef.radius), 2)
					if gap <= 0.0:
						reefs[h] = true
						if gap < 0.0:
							penetrating += 1
						else:
							tangent += 1
			origin = point.position
		_check(row.distance_available and absf(row.distance_m - total) < 1e-6, "independent complete actual polyline distance")
		_check(row.contacts_available and row.penetrating_count == penetrating and row.tangent_count == tangent and row.reef_count == reefs.size(), "independent all-contact and distinct-index counts")
		if row.current and nav.active and nav.index > 0:
			var remaining: float = 0.0
			var start: Vector2 = public.position
			for point_index: int in range(nav.index, route.points.size()):
				var target: Vector2 = route.points[point_index].position
				remaining += sqrt(pow(float(target.x) - float(start.x), 2) + pow(float(target.y) - float(start.y), 2))
				start = target
			_check(absf(Preview.project(public, nav).total_m - remaining) < 1e-6 and absf(row.distance_m - total) < 1e-6, "independent manual remaining and full-candidate conventions, without an assumed minimum difference")
	var hud: Node = app.get("expedition_hud")
	var label: Label = hud.get("_inspection_body").find_child("RouteComparisonText", true, false)
	_check(label != null and label.text == report.text, "native ordinary Label consumes separate comparison field")
	_check(hud.get("_view").navigation_route_preview == Preview.project(public, nav), "old remaining preview preserved")


func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless/Dummy only")
	folder = OS.get_environment("TMP").path_join("stage81-fixtures")
	_check(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolated explicit Store fixtures")
	records_path = folder.path_join("scores.json")
	var records: RefCounted = Records.new(records_path)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "seed scores and sidecars")
	var scores: Dictionary = _files()
	await _campaign(false)
	await _campaign(true)
	var after: Dictionary = _files()
	for name: String in scores:
		_check(after[name] == scores[name], "quickplay score/backup/sidecar bytes preserved " + name)
	print("PASS stage81_navigation_route_comparison_app checks=%d failures=%d; headless only, synthetic layout fixtures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _campaign(damage: bool) -> void:
	var path: String = folder.path_join("enabled.json" if damage else "legacy.json")
	if not damage:
		_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "seed original v1 without enabling damage")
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
	_check(state.status == "active" and state.revision == 1 and app.get("screen") == "running", "actual saved paid departure")
	_check(Store.new(path).load_state().state == state and FileAccess.file_exists(path + ".bak"), "actual State/Store save and backup")
	_check(state.has("damage_control") == damage and model.snapshot().has("damage_control") == damage, "legacy and damage expedition compatibility")
	_hidden(app, "driving")
	var oracle: RefCounted = Sim.new()
	_check(oracle.reset_expedition(State.launch_spec(state)), "equivalent independent Sim")
	for tick: int in range(24):
		var controls: Dictionary = {"throttle": 0.65, "steer": 0.12, "power": 0}
		app.call("_advance_simulation", DT, controls)
		_check(oracle.step(DT, controls) == model.snapshot(), "legal pre-pause Sim equivalence")
	_key(app, KEY_B)
	_check(app.get("_nav_index") == 1, "real manual advance before comparison")
	app.call("_on_segment_action", "start")
	app.call("_publish", 0.0)
	var before: Array = _baseline(app)
	app.call("_on_focus_exited")
	_check(app.get("screen") == "paused", "real focus loss pauses")
	var hud: Node = app.get("expedition_hud")
	for repeat: int in range(2):
		_press(app, "inspect_open")
		await _settle()
		_verify(app)
		var frozen: PackedByteArray = var_to_bytes(_report(app))
		var scroll: ScrollContainer = hud.get("_scroll")
		scroll.get_v_scroll_bar().value = scroll.get_v_scroll_bar().max_value
		await _settle()
		var offset: int = scroll.scroll_vertical
		app.call("_present_expedition")
		await _settle()
		_check(var_to_bytes(_report(app)) == frozen and hud.get("_scroll").scroll_vertical == offset, "repeat redraw frozen and scroll stable")
		_press(app, "mute")
		await _settle()
		_check(var_to_bytes(_report(app)) == frozen, "original mute action retains frozen comparison")
		for key: Key in [KEY_N, KEY_B, KEY_C, KEY_J, KEY_K, KEY_L, KEY_PAGEDOWN, KEY_PAGEUP, KEY_END, KEY_HOME]:
			_key(app, key)
		app.call("_advance_simulation", 2.0, {"throttle": 1.0})
		_unchanged(app, before, "open/redraw/keys/scroll/mute")
		_press(app, "inspect_close")
		_press(app, "inspect_open")
		await _settle()
		_check(hud.get("_scroll").scroll_vertical == 0, "close/reopen resets scroll")
		_press(app, "inspect_close")
	if damage:
		await _layout(app)
		_unchanged(app, before, "synthetic layout/invalid payloads only")
	_press(app, "inspect_open")
	_key(app, KEY_B, false)
	_press(app, "resume")
	_hidden(app, "resume")
	_key(app, KEY_B)
	_check(app.get("_nav_index") == 1, "held B at resume cannot replay navigation")
	for tick: int in range(12):
		var controls: Dictionary = {"throttle": 0.8, "steer": -0.15, "power": 1}
		app.call("_advance_simulation", DT, controls)
		_check(oracle.step(DT, controls) == model.snapshot(), "post-inspection equivalent Sim proves no hidden progression")
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	_verify(app)
	_guards(app)
	_press(app, "resume")
	_key(app, KEY_B)
	_key(app, KEY_B)
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	_verify(app)
	_check(hud.get("_view").navigation_route_preview.state == "finished" and _report(app).rows.filter(func(row: Dictionary) -> bool: return row.current).size() == 1, "manually finished selection still has complete current candidate")
	_press(app, "resume")
	_key(app, KEY_C)
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	_verify(app)
	_check(hud.get("_view").navigation_route_preview.state == "unselected" and _report(app).rows.filter(func(row: Dictionary) -> bool: return row.current).is_empty(), "manual clear retains all public candidates without current marker")
	_press(app, "resume")
	_key(app, KEY_N)
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	_verify(app)
	_press(app, "abandon")
	_hidden(app, "actual confirmation")
	_press(app, "cancel")
	_press(app, "inspect_open")
	_key(app, KEY_P)
	_hidden(app, "P resume")
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	_key(app, KEY_ESCAPE)
	_hidden(app, "Escape resume")
	if damage:
		# Natural failure under legal controls; no injected terminal snapshot.
		var ticks: int = 0
		while app.get("screen") == "running" and ticks < 10000:
			var controls: Dictionary = {"throttle": 1.0, "scan": true, "power": 2}
			app.call("_advance_simulation", DT, controls)
			_check(oracle.step(DT, controls) == model.snapshot(), "natural terminal Sim equivalence")
			ticks += 1
		_check(app.get("screen") == "debrief" and model.snapshot().phase == "failed", "real saved terminal settlement")
		_hidden(app, "terminal")
		_press(app, "dock")
	else:
		app.call("_on_pause_requested")
		_press(app, "abandon")
		_press(app, "confirm")
	_hidden(app, "return dock")
	app.call("_on_expedition_action", "reload", "")
	_hidden(app, "reload")
	_press(app, "continue")
	_press(app, "retreat")
	_press(app, "confirm")
	_press(app, "restart")
	_press(app, "confirm")
	_hidden(app, "replacement expedition")
	_press(app, "desk")
	_hidden(app, "quickplay switch")
	for id: String in Sim.CONTRACTS:
		app.call("_on_contract_selected", id)
		app.call("_on_start_requested")
		app.call("_on_pause_requested")
		_hidden(app, "quickplay pause " + id)
		app.call("_on_briefing_requested")
	viewport.queue_free()
	await _settle()


func _guards(app: Node) -> void:
	print("APP stage81 synthetic eligibility guards")
	var model: RefCounted = app.get("sim")
	for guard: String in ["pending", "conflict", "confirmation", "inactive", "terminal_success", "terminal_failed", "deployment"]:
		var saved: Dictionary = app.get("expedition_state").duplicate(true)
		var phase: String = model.phase
		match guard:
			"pending": app.set("_pending", {"synthetic": true})
			"conflict": app.set("_expedition_conflict", true)
			"confirmation": app.set("_confirmation", "abandon")
			"inactive": app.get("expedition_state").status = "dock"
			"terminal_success": model.phase = "success"
			"terminal_failed": model.phase = "failed"
			"deployment": app.get("expedition_state").active.token = "synthetic mismatch"
		app.call("_present_expedition")
		_hidden(app, guard)
		app.set("_pending", {})
		app.set("_expedition_conflict", false)
		app.set("_confirmation", "")
		app.set("expedition_state", saved)
		model.phase = phase
		app.call("_present_expedition")
		_press(app, "inspect_open")
		_check(_report(app).available, "fresh eligible payload restored " + guard)


func _layout(app: Node) -> void:
	print("APP stage81 synthetic Unicode/multiline/markup/short-window layout; no visual acceptance")
	var hud: Node = app.get("expedition_hud")
	_press(app, "inspect_open")
	var base: Dictionary = hud.get("_view").duplicate(true)
	for invalid: Variant in [null, [], "invalid", 8]:
		var broken: Dictionary = base.duplicate(true)
		broken.navigation_route_comparison = invalid
		hud.present(broken)
		_check(_report(app).is_empty() and hud.get("_inspection_body").find_child("RouteComparisonText", true, false).text.contains("不可用"), "HUD Dictionary guard replaces stale comparison")
	for size: Vector2i in [Vector2i(960, 360), Vector2i(1280, 360), Vector2i(960, 480), Vector2i(1440, 900)]:
		app.get_viewport().size = size
		for name: String in ["长候选潮Ω[b]原文[/b]\n第二行<&>".repeat(12), "短"]:
			var public: Dictionary = {"time": 7.0, "position": Vector2.ZERO, "harbor": Vector2(0, 20), "beacon": Vector2(10, 10), "hazards": []}
			for i: int in range(5):
				public.hazards.append({"kind": "reef", "name": name + str(i), "position": Vector2(4 + i * 8, -15), "radius": 2.0})
			var navigation: Dictionary = Nav.project(public, "reef-0-1", 1)
			var view: Dictionary = base.duplicate(true)
			view.navigation_route_comparison = Comparison.project(public, navigation)
			var expected: String = view.navigation_route_comparison.text
			hud.present(view)
			view.navigation_route_comparison.rows[0].points[0].label = "caller mutation"
			view.navigation_route_comparison.rows.clear()
			view.navigation_route_comparison.text = "caller mutation"
			await _settle()
			var scroll: ScrollContainer = hud.get("_scroll")
			var body: VBoxContainer = hud.get("_inspection_body")
			var label: Label = body.find_child("RouteComparisonText", true, false)
			var bounds: Rect2 = Rect2(Vector2.ZERO, Vector2(size)).grow(1.0)
			_check(_report(app).rows.size() == 12 and label.text == expected and label.text.contains(name), "all twelve long/short candidates and owned literal Unicode text")
			_check(label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and label.size.y >= label.get_minimum_size().y, "ordinary wrapping Label fully laid out")
			_check(label.get_global_rect().position.x >= scroll.get_global_rect().position.x and label.get_global_rect().end.x <= scroll.get_global_rect().end.x + 1.0, "comparison horizontally contained")
			_check(hud.get("_root").find_children("*", "ScrollContainer", true, false).size() == 1 and scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and scroll.clip_contents, "exactly one original clipped vertical scroll")
			_check(bounds.encloses(scroll.get_global_rect()) and scroll.size.y > 0.0, "short window scroll reachable")
			_check(body.find_children("Inspection_*", "Label", true, false).size() == 5 and body.find_child("ReefPassagesText", true, false) != null and body.find_child("RoutePreviewText", true, false) != null, "original five instruments/remaining preview/passages retained")
			_check(not hud.get("_buttons").has("nav_next") and not hud.get("_buttons").has("nav_clear"), "comparison adds no selection actions")
			for id: String in ["inspect_close", "resume", "abandon", "mute", "quit"]:
				var button: Button = hud.get("_buttons")[id]
				_check(bounds.encloses(button.get_global_rect()) and button.is_visible_in_tree() and not button.get_global_rect().intersects(scroll.get_global_rect()), "original pause action accessible " + id)
			var end: float = 0.0
			for child: Control in body.get_children():
				_check(child.position.y >= end - 1.0, "no overlapping sections")
				end = child.position.y + child.size.y
			_check(absf(body.size.y - end) <= 1.0 and absf(body.custom_minimum_size.y - end) <= 1.0, "replacement recomputes extent without stale whitespace")
			var bar: VScrollBar = scroll.get_v_scroll_bar()
			_check(scroll.scroll_vertical <= maxi(0, ceili(bar.max_value - bar.page)), "long/short replacement clamps scroll")
			bar.value = bar.max_value
			await _settle()
			var boundary: Label = body.find_child("InspectionBoundary", true, false)
			_check(absf(boundary.get_global_rect().end.y - scroll.get_global_rect().end.y) <= 1.0, "final line reachable even in short window")
	# Resize without presenting, then invalidate queued work with rapid close/reopen.
	app.get_viewport().size = Vector2i(960, 360)
	await _settle()
	var scroll: ScrollContainer = hud.get("_scroll")
	scroll.get_v_scroll_bar().value = scroll.get_v_scroll_bar().max_value
	await _settle()
	_check(absf(hud.get("_inspection_body").find_child("InspectionBoundary", true, false).get_global_rect().end.y - scroll.get_global_rect().end.y) <= 1.0, "resize-only last line reachable")
	hud.close()
	hud.present(base)
	_press(app, "inspect_open")
	hud.close()
	await _settle()
	_hidden(app, "deferred draw invalidated by close")
	app.get_viewport().size = Vector2i(1440, 900)
	app.call("_present_expedition")
	_press(app, "inspect_open")
	await _settle()
	_check(hud.get("_scroll").scroll_vertical == 0, "fresh inspector after resize and close")
	_press(app, "inspect_close")


