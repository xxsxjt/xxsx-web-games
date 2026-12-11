extends SceneTree
## Independent real paid Main/State/Store journeys. Layout/guard anomalies are synthetic.
const MainScene = preload("res://scenes/main.tscn")
const State = preload("res://src/expedition_state.gd")
const Store = preload("res://src/expedition_store.gd")
const Sim = preload("res://src/storm_sim.gd")
const Records = preload("res://src/storm_records.gd")
const Contacts = preload("res://src/navigation_route_chart_contacts.gd")
const Chart = preload("res://src/navigation_route_chart.gd")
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
		print("FAIL stage83 app: " + note)

func _memory(object: Object) -> Dictionary:
	var data: Dictionary = {}
	for property: Dictionary in object.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and property.name != "script":
			data[property.name] = object.get(property.name)
	return data.duplicate(true)

func _files() -> Dictionary:
	var result: Dictionary = {}
	for file: String in DirAccess.get_files_at(folder):
		result[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return result

func _baseline(app: Node) -> PackedByteArray:
	var observed: Array = []
	for field: String in ["review", "segments", "voyage_reference", "navigation_approach", "storm_markers"]:
		observed.append(_memory(app.get(field)))
	for field: String in ["_nav_route", "_nav_index", "_nav_leg", "_nav_leg_view", "_pending", "_work_order", "_archive", "_terminal"]:
		observed.append(app.get(field))
	return var_to_bytes([app.get("sim").snapshot(), app.get("expedition_state"), _memory(app.get("_expedition_store")), observed, _files()])

func _settle() -> void:
	for frame: int in range(10):
		await process_frame

func _press(app: Node, id: String) -> void:
	var buttons: Dictionary = app.get("expedition_hud").get("_buttons")
	_check(buttons.has(id), "native pause/desk action " + id)
	if buttons.has(id):
		var button: Button = buttons[id]
		_check(not button.disabled and button.is_visible_in_tree(), "native action accessible " + id)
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

func _closed(app: Node, note: String) -> void:
	var hud: Node = app.get("expedition_hud")
	_check(hud.get("_view").get("navigation_route_chart_contacts", {}).is_empty(), "contact cache cleared " + note)
	_check(hud.get("_chart_contacts_text") == null and hud.get("_chart_view") == null, "contact controls detached " + note)

func _select(hud: Node, index: int) -> void:
	var picker: OptionButton = hud.get("_chart_selector")
	_check(not picker.disabled, "existing unique candidate selector")
	picker.select(index)
	picker.item_selected.emit(index)

func _verify(app: Node) -> void:
	var hud: Node = app.get("expedition_hud")
	var view: Dictionary = hud.get("_view")
	var source: Dictionary = view.navigation_route_chart_contacts
	var public: Dictionary = app.get("sim").snapshot()
	_check(source == Contacts.compose(public, view.navigation_route_comparison), "same actual public snapshot and Stage81 comparison")
	_check(source.world == view.navigation_route_chart and source.world.time == public.time and source.world.position == public.position, "exact frozen chart geometry binding")
	var surface: Control = hud.get("_chart_view")
	var payload: Dictionary = surface.get("_contacts_payload")
	_check(surface.get("_contact_source") == source and payload.available and payload.route_id == hud.get("_chart_id"), "owned selected contacts on same native Control")
	_check(surface.get("_payload") == Chart.project(source.world, hud.get("_chart_id"), surface.size), "base chart contract unchanged")
	_check(hud.get("_chart_contacts_text").text == payload.text, "same card exact contact details")
	var row: Dictionary = {}
	for candidate: Dictionary in source.rows:
		if candidate.route_id == hud.get("_chart_id"):
			row = candidate
	_check(payload.contacts.size() == row.contacts.size(), "all selected contacts shown independently")
	for i: int in range(payload.contacts.size()):
		var drawn: Dictionary = payload.contacts[i]
		var record: Dictionary = row.contacts[i]
		for field: String in Contacts.FIELDS:
			_check(drawn[field] == record[field], "drawing preserves original interval " + field)
		_check(drawn.route_id == row.route_id and drawn.number >= 1, "complete original step identity")
		_check(payload.text.contains(record.name) and payload.text.contains("礁 R%d" % record.hazard_index), "full ordinary name and original reef index")

func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "official runner headless only")
	folder = OS.get_environment("TMP").path_join("stage83-fixtures")
	_check(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolated fixture directory")
	records_path = folder.path_join("scores.json")
	var records: RefCounted = Records.new(records_path)
	for id: String in Sim.CONTRACTS:
		for score: int in [9000, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "real scores/sidecars")
	var scores: Dictionary = _files()
	await _campaign(false)
	await _campaign(true)
	var after: Dictionary = _files()
	for file: String in scores:
		_check(after[file] == scores[file], "scores and sidecars byte preserved " + file)
	print("PASS stage83_navigation_route_chart_contacts_app checks=%d failures=%d; headless geometry only" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _campaign(damage: bool) -> void:
	var path: String = folder.path_join("damage.json" if damage else "legacy.json")
	if not damage:
		_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "old v1 saved without auto enabling damage")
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
	_press(app, "new" if damage else "continue")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-survey-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_reef-0-1")
	_press(app, "launch")
	_closed(app, "launch confirmation")
	_press(app, "confirm")
	var state: Dictionary = app.get("expedition_state")
	_check(state.status == "active" and state.revision == 1 and state.has("damage_control") == damage, "real paid legacy/enabled departure")
	_check(Store.new(path).load_state().state == state and FileAccess.file_exists(path + ".bak"), "real master and backup saved")
	var oracle: RefCounted = Sim.new()
	_check(oracle.reset_expedition(State.launch_spec(state)), "independent equivalent Sim")
	for tick: int in range(12):
		var input: Dictionary = {"throttle": 0.65, "steer": 0.12, "power": 0}
		app.call("_advance_simulation", DT, input)
		oracle.step(DT, input)
	_check(oracle.snapshot() == app.get("sim").snapshot(), "legal input baseline Sim equivalence")
	_key(app, KEY_B)
	app.call("_on_segment_action", "start")
	app.call("_publish", 0.0)
	app.call("_on_focus_exited")
	var hud: Node = app.get("expedition_hud")
	var before: PackedByteArray = _baseline(app)
	_press(app, "inspect_open")
	await _settle()
	var source: Dictionary = hud.get("_view").navigation_route_chart_contacts
	var count: int = source.rows.size()
	_check(count > 1 and app.get("_nav_index") == 1, "actual manual advancement before complete-candidate view")
	for i: int in range(count):
		_select(hud, i)
		await _settle()
		_verify(app)
		_check(_baseline(app) == before, "native contact selection preserves full Sim/State/Store/nav/observers/files")
	var identity: String = hud.get("_chart_id")
	var cache: PackedByteArray = var_to_bytes(source)
	hud.get("_chart_selector").grab_focus()
	app.call("_present_expedition")
	await _settle()
	_check(viewport.gui_get_focus_owner() == hud.get("_chart_selector"), "existing focus restoration")
	for size: Vector2i in [Vector2i(960, 360), Vector2i(1280, 360), Vector2i(960, 480), Vector2i(1440, 900)]:
		viewport.size = size
		await _settle()
		_verify(app)
		_check(var_to_bytes(hud.get("_view").navigation_route_chart_contacts) == cache and hud.get("_chart_id") == identity, "redraw/resize same cache and identity")
		await _layout(hud, size)
		_check(_baseline(app) == before, "resize read-only across full files and observers")
	for key: Key in [KEY_N, KEY_B, KEY_C, KEY_J, KEY_K, KEY_L]:
		_key(app, key)
	app.call("_advance_simulation", 2.0, {"throttle": 1.0})
	_check(_baseline(app) == before, "pause freezes all simulation and observer actions")
	await _stabilization(app)
	if damage:
		await _synthetic(app)
		_check(_baseline(app) == before, "synthetic layouts do not change actual campaign")
		_guards(app)
	_key(app, KEY_B, false)
	_press(app, "resume")
	_closed(app, "resume")
	var old_index: int = app.get("_nav_index")
	_key(app, KEY_B, false)
	_check(app.get("_nav_index") == old_index, "held key cannot replay from inspector")
	var release := InputEventKey.new()
	release.keycode = KEY_B
	release.pressed = false
	app.call("_input", release)
	for tick: int in range(12):
		var input: Dictionary = {"throttle": 0.8, "steer": -0.15, "power": 1}
		app.call("_advance_simulation", DT, input)
		oracle.step(DT, input)
	_check(oracle.snapshot() == app.get("sim").snapshot(), "viewing contacts leaves resumed legal Sim identical")
	for advance: int in range(3):
		_key(app, KEY_B)
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	await _settle()
	_check(hud.get("_view").navigation_route_preview.state == "finished", "actual manual route completed")
	_verify(app)
	_press(app, "resume")
	_key(app, KEY_C)
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	await _settle()
	_check(hud.get("_view").navigation_route_preview.state == "unselected", "actual route cleared")
	_verify(app)
	for key: Key in [KEY_P, KEY_ESCAPE]:
		_key(app, key)
		_closed(app, "P/Esc")
		app.call("_on_pause_requested")
		_press(app, "inspect_open")
	_press(app, "resume")
	if damage:
		var ticks: int = 0
		var equal: bool = true
		while app.get("screen") == "running" and ticks < 10000:
			var input: Dictionary = {"throttle": 1.0, "scan": true, "power": 2}
			app.call("_advance_simulation", DT, input)
			equal = (oracle.step(DT, input) == app.get("sim").snapshot()) and equal
			ticks += 1
		_check(equal and app.get("screen") == "debrief", "natural terminal and every legal Sim step unchanged")
		_closed(app, "natural terminal")
		_press(app, "dock")
	else:
		app.call("_on_pause_requested")
		_press(app, "abandon")
		_press(app, "confirm")
	_closed(app, "return to dock")
	app.call("_on_expedition_action", "reload", "")
	_closed(app, "reload")
	_press(app, "continue")
	_press(app, "retreat")
	_press(app, "confirm")
	_press(app, "restart")
	_press(app, "confirm")
	_closed(app, "successful new campaign")
	_press(app, "desk")
	for id: String in Sim.CONTRACTS:
		app.call("_on_contract_selected", id)
		app.call("_on_start_requested")
		app.call("_on_pause_requested")
		_closed(app, "quickplay " + id)
		app.call("_on_briefing_requested")
	viewport.queue_free()
	await _settle()

func _layout(hud: Node, size: Vector2i) -> void:
	var scroll: ScrollContainer = hud.get("_scroll")
	var body: VBoxContainer = hud.get("_inspection_body")
	_check(hud.get("_root").find_children("*", "ScrollContainer", true, false).size() == 1, "one page scroll, no nested contacts scroll")
	_check(scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED and scroll.size.y > 0.0, "same horizontal containment")
	for name: String in ["RouteChartView", "RouteChartSelector", "RouteChartContactsText"]:
		var control: Control = body.find_child(name, true, false)
		_check(control.get_global_rect().position.x >= scroll.get_global_rect().position.x - 1.0 and control.get_global_rect().end.x <= scroll.get_global_rect().end.x + 1.0, "contact card width " + name)
	var label: Label = hud.get("_chart_contacts_text")
	_check(label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and label.size.y >= label.get_minimum_size().y, "ordinary wrapping contact names")
	var end: float = 0.0
	for child: Control in body.get_children():
		_check(child.position.y >= end - 1.0, "no card overlap with long/short contacts")
		end = child.position.y + child.size.y
	_check(absf(body.size.y - end) <= 1.0, "no stale long contact whitespace")
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	_check(scroll.scroll_vertical <= maxi(0, ceili(bar.max_value - bar.page)), "existing scroll clamp")
	bar.value = bar.max_value
	await _settle()
	_check(absf(body.find_child("InspectionBoundary", true, false).get_global_rect().end.y - scroll.get_global_rect().end.y) <= 1.0, "contact details and last row reachable")
	_check(hud.get("_root").find_children("*", "OptionButton", true, false).size() == 1, "Stage82 only candidate selector")
	var bounds: Rect2 = Rect2(Vector2.ZERO, Vector2(size))
	for id: String in ["resume", "inspect_close", "abandon", "mute", "quit"]:
		_check(bounds.encloses(hud.get("_buttons")[id].get_global_rect()), "original pause button visible " + id)

func _synthetic(app: Node) -> void:
	print("APP stage83 synthetic Unicode/multiline/markup, overlapping contacts and abnormal sources/layout")
	var hud: Node = app.get("expedition_hud")
	var base: Dictionary = hud.get("_view").duplicate(true)
	for size: Vector2i in [Vector2i(960, 360), Vector2i(1280, 360), Vector2i(960, 480), Vector2i(1440, 900)]:
		app.get_viewport().size = size
		for count: int in [12, 1, 0, 3]:
			var fixture: Dictionary = base.duplicate(true)
			var name: String = "潮礁 Ω [b]不是指令[/b]\n".repeat(8 if count == 12 else 1)
			var public: Dictionary = {"position": Vector2.ZERO, "time": base.voyage.time, "hazards": [{"kind": "other"}, {"name": name, "position": Vector2(5, 0), "radius": 2.0}, {"name": name, "position": Vector2(5, 2), "radius": 2.0}]}
			var routes: Array = []
			for i: int in range(count):
				routes.append({"id": "synthetic%d" % i, "label": name, "points": [{"label": name, "position": Vector2(10, 0)}, {"label": name, "position": Vector2(10, 0)}, {"label": name, "position": Vector2.ZERO}]})
			var comparison: Dictionary = Comparison.project(public, {"route_id": "synthetic0", "routes": routes})
			fixture.navigation_route_comparison = comparison
			fixture.navigation_route_chart = Chart.compose(public, comparison)
			fixture.navigation_route_chart_contacts = Contacts.compose(public, comparison)
			hud.present(fixture)
			if count > 0:
				_select(hud, count - 1)
			await _settle()
			await _layout(hud, size)
			var surface: Control = hud.get("_chart_view")
			if count > 0:
				_check(surface.get("_contacts_payload").contacts.size() == 4 and hud.get("_chart_contacts_text").text.contains(name), "full independent overlapping contact names retained")
			else:
				_check(surface.get("_contacts_payload").contacts.is_empty() and hud.get("_chart_contacts_text").text.contains("无公开候选"), "empty publication clears all contacts")
	for bad: Variant in [null, [], "bad", {"available": false}]:
		var fixture: Dictionary = base.duplicate(true)
		fixture.navigation_route_chart_contacts = bad
		hud.present(fixture)
		_select(hud, 0)
		await _settle()
		_check(hud.get("_chart_view").get("_payload").available and not hud.get("_chart_view").get("_contacts_payload").available, "contacts fail independently of valid base chart")
		_check(hud.get("_view").navigation_route_comparison == base.navigation_route_comparison and hud.get("_view").navigation_route_preview == base.navigation_route_preview, "old readings independent")
	var stale: Dictionary = base.duplicate(true)
	stale.navigation_route_chart_contacts.world.time += 1.0
	hud.present(stale)
	_select(hud, 0)
	_check(not hud.get("_chart_view").get("_contacts_payload").available, "previous frozen source cannot draw on new chart")
	hud.present(base)
	_select(hud, 0)
	var incoming: Dictionary = base.duplicate(true)
	hud.present(incoming)
	incoming.navigation_route_chart_contacts.rows.clear()
	_check(not hud.get("_view").navigation_route_chart_contacts.rows.is_empty(), "HUD deep cache ownership")
	var old: Control = hud.get("_chart_view")
	hud.call("_inspection_resized")
	hud.close()
	_check(old.get("_contact_source").is_empty() and old.get("_contacts_payload").is_empty(), "close synchronously invalidates old contacts")
	await _settle()
	_closed(app, "queued layout after close")
	app.call("_present_expedition")
	_press(app, "inspect_open")
	await _settle()
	var removed: Control = hud.get("_chart_view")
	removed.get_parent().remove_child(removed)
	_check(removed.get("_contact_source").is_empty() and removed.get("_contacts_payload").is_empty(), "node removal contact source/pixels cleared")
	removed.free()
	hud.close()
	app.call("_present_expedition")
	_press(app, "inspect_open")
	await _settle()

func _guards(app: Node) -> void:
	print("APP stage83 synthetic pending/conflict/confirmation/terminal/deployment guards")
	var model: RefCounted = app.get("sim")
	for guard: String in ["pending", "conflict", "confirmation", "inactive", "success", "failed", "deployment"]:
		var saved: Dictionary = app.get("expedition_state").duplicate(true)
		var phase: String = model.phase
		match guard:
			"pending": app.set("_pending", {"synthetic": true})
			"conflict": app.set("_expedition_conflict", true)
			"confirmation": app.set("_confirmation", "abandon")
			"inactive": app.get("expedition_state").status = "dock"
			"success", "failed": model.phase = guard
			"deployment": app.get("expedition_state").active.token = "synthetic replacement"
		app.call("_present_expedition")
		_closed(app, guard)
		app.set("_pending", {})
		app.set("_expedition_conflict", false)
		app.set("_confirmation", "")
		app.set("expedition_state", saved)
		model.phase = phase
		app.call("_present_expedition")
		_press(app, "inspect_open")


func _stabilization(app: Node) -> void:
	var hud: Node = app.get("expedition_hud")
	var before: PackedByteArray = _baseline(app)
	var surface: Control = hud.get("_chart_view")
	var world: Dictionary = surface.get("_source").duplicate(true)
	var source: Dictionary = surface.get("_contact_source").duplicate(true)
	var world_bytes: PackedByteArray = var_to_bytes(world)
	var source_bytes: PackedByteArray = var_to_bytes(source)
	var id: String = hud.get("_chart_id")
	surface.configure(world, id, source)
	world.rows[0].points[0].label = "incoming mutation"
	source.rows.clear()
	_check(var_to_bytes(surface.get("_source")) == world_bytes and var_to_bytes(surface.get("_contact_source")) == source_bytes, "stage84 native configure deeply owns both inputs")
	var emitted: Array = []
	var capture: Callable = func(payload: Dictionary) -> void: emitted.append(payload)
	surface.projected.connect(capture)
	surface.call("_reproject")
	_check(emitted.size() == 1 and emitted[0] == surface.get("_payload"), "stage84 one original projected signal per reprojection")
	var chart_bytes: PackedByteArray = var_to_bytes(surface.get("_payload"))
	emitted[0].markers[0].numbers.append(99)
	emitted[0].points.clear()
	_check(var_to_bytes(surface.get("_payload")) == chart_bytes and var_to_bytes(surface.get("_contact_source")) == source_bytes, "stage84 projected signal deeply owns nested chart output")
	surface.projected.disconnect(capture)
	var public: Dictionary = {"position": Vector2.ZERO, "time": 12.0, "hazards": [{"name": "stage84 analytic", "position": Vector2(0, -5), "radius": 2.0}, {"name": "stage84 analytic", "position": Vector2(0, -15), "radius": 2.0}]}
	var points: Array = [{"label": "ten", "position": Vector2(0, -10)}, {"label": "twenty", "position": Vector2(0, -20)}]
	var comparison: Dictionary = Comparison.project(public, {"route_id": "r", "routes": [{"id": "r", "label": "r", "points": points}, {"id": "last", "label": "last", "points": points}]})
	var good: Dictionary = Contacts.compose(public, comparison)
	var broken: Dictionary = good.duplicate(true)
	var row: Dictionary = broken.rows[1]
	row.steps[0].distance_m = 9.0
	row.steps[0].reference_end_m = 9.0
	row.steps[1].distance_m = 11.0
	row.steps[1].reference_start_m = 9.0
	row.contacts = []
	for step: Dictionary in row.steps:
		for contact: Dictionary in step.contacts:
			contact.reference_start_m = step.reference_start_m + contact.start_m
			contact.reference_end_m = step.reference_start_m + contact.end_m
			row.contacts.append(contact.duplicate(true))
	surface.configure(good.world, "r", broken)
	_check(surface.get("_payload").available and surface.get("_payload").points.size() == 2, "stage84 valid base survives forged unselected final candidate")
	_check(not surface.get("_contacts_payload").available and surface.get("_contacts_payload").reason == "source" and surface.get("_contacts_payload").contacts.is_empty(), "stage84 native damaged contacts clear atomically")
	_check(hud.get("_chart_contacts_text").text == surface.get("_contacts_payload").text, "stage84 unavailable details synchronized via original signal")
	surface.configure(good.world, "r", good)
	var scale: float = minf((surface.size.x - 64.0) / 40.0, (surface.size.y - 84.0) / 40.0)
	var contact: Dictionary = surface.get("_contacts_payload").contacts[0]
	_check(absf(contact.from.y - (surface.size.y * 0.5 + 7.0 * scale)) < 0.00002 and absf(contact.to.y - (surface.size.y * 0.5 + 3.0 * scale)) < 0.00002, "stage84 native independent scalar north endpoints")
	contact.name = "output mutation"
	_check(good.rows[0].contacts[0].name == "stage84 analytic", "stage84 native output deeply owns contact input")
	surface.call("_reproject")
	_check(surface.get("_contacts_payload").contacts[0].name == "stage84 analytic", "stage84 reprojection rebuilds output without cached mutation")
	var last: int = hud.get("_chart_selector").item_count - 1
	var sizes: Array[Vector2] = [Vector2(464, 284), Vector2(960, 360), Vector2(960, 480)]
	for i: int in range(3):
		_select(hud, last if i % 2 == 0 else 0)
		surface.size = sizes[i]
		surface.call("_reproject")
		var layers: Dictionary = Contacts.project_layers(surface.get("_contact_source"), surface.get("_source"), hud.get("_chart_id"), surface.size)
		_check(surface.get("_payload") == layers.chart and surface.get("_contacts_payload") == layers.contacts and layers.contacts.route_id == hud.get("_chart_id"), "stage84 consecutive resize and candidate switch use current frozen source")
		_check(var_to_bytes(surface.get("_contact_source")) == source_bytes, "stage84 resize never changes owned full-candidate cache")
	_check(_baseline(app) == before, "stage84 combined projections preserve full paid journey fingerprint")
	hud.call("_inspection_resized")
	hud.close()
	_check(surface.get("_source").is_empty() and surface.get("_contact_source").is_empty() and surface.get("_payload").is_empty() and surface.get("_contacts_payload").is_empty() and surface.get("_route_id").is_empty(), "stage84 close synchronously clears both sources, identity and layers")
	_closed(app, "stage84 before old deferred layout")
	await _settle()
	_closed(app, "stage84 after old deferred layout")
	_check(hud.get("_chart_id").is_empty() and hud.get("_view").get("navigation_route_chart", {}).is_empty(), "stage84 stale layout cannot restore closed base or identity")
	app.call("_present_expedition")
	_press(app, "inspect_open")
	await _settle()
	_verify(app)
	_check(_baseline(app) == before, "stage84 reopen after stale callback preserves full legacy/damage journey")
