extends SceneTree
## Independent real Main/paid State/Store journey. Guard anomalies, successful
## terminal and long-name geometry below are explicitly synthetic fixtures.
const MainScene = preload("res://scenes/main.tscn")
const State = preload("res://src/expedition_state.gd")
const Store = preload("res://src/expedition_store.gd")
const Sim = preload("res://src/storm_sim.gd")
const Records = preload("res://src/storm_records.gd")
const Chart = preload("res://src/navigation_route_chart.gd")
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
		print("FAIL stage82 app: " + note)


func _memory(object: Object) -> Dictionary:
	var data: Dictionary = {}
	for property: Dictionary in object.get_property_list():
		if int(property.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE and property.name != "script":
			data[property.name] = object.get(property.name)
	return data.duplicate(true)


func _files() -> Dictionary:
	var data: Dictionary = {}
	for file: String in DirAccess.get_files_at(folder):
		data[file] = FileAccess.get_file_as_bytes(folder.path_join(file))
	return data


func _fingerprint(app: Node) -> Array:
	var observers: Array = []
	for field: String in ["review", "segments", "voyage_reference", "navigation_approach", "storm_markers"]:
		observers.append(_memory(app.get(field)))
	for field: String in ["_nav_route", "_nav_index", "_nav_leg", "_nav_leg_view", "_pending", "_work_order", "_archive", "_terminal"]:
		observers.append(app.get(field))
	return [app.get("sim").snapshot().duplicate(true), var_to_bytes(app.get("expedition_state")),
		var_to_bytes(_memory(app.get("_expedition_store"))), var_to_bytes(observers), _files()]


func _unchanged(app: Node, baseline: Array) -> void:
	var after: Array = _fingerprint(app)
	for i: int in range(after.size()):
		_check(after[i] == baseline[i], "chart controls/redraw/resize preserve full model/State/Store/observers/files %d" % i)


func _settle() -> void:
	for frame: int in range(10):
		await process_frame


func _press(app: Node, id: String) -> void:
	var buttons: Dictionary = app.get("expedition_hud").get("_buttons")
	_check(buttons.has(id), "native action " + id)
	if buttons.has(id):
		var button: Button = buttons[id]
		_check(button.is_visible_in_tree() and not button.disabled, "native action accessible " + id)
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
	_check(hud.get("_chart_id") == "" and not hud.get("_chart_initialized"), "chart selection cleared " + note)
	_check(hud.get("_chart_view") == null and hud.get("_chart_selector") == null, "chart controls removed " + note)
	_check(hud.get("_view").get("navigation_route_chart", {}).is_empty(), "cached world cleared " + note)


func _select(hud: Node, index: int) -> void:
	var picker: OptionButton = hud.get("_chart_selector")
	_check(picker != null and not picker.disabled, "native viewing OptionButton")
	picker.select(index)
	picker.item_selected.emit(index)


func _verify(app: Node) -> void:
	var hud: Node = app.get("expedition_hud")
	var view: Dictionary = hud.get("_view")
	var world: Dictionary = view.navigation_route_chart
	_check(world == Chart.compose(app.get("sim").snapshot(), view.navigation_route_comparison), "one public snapshot and existing Stage81 complete rows")
	var picker: OptionButton = hud.get("_chart_selector")
	_check(picker.item_count == world.rows.size(), "original full candidates not remaining itinerary")
	for i: int in range(world.rows.size()):
		_check(picker.get_item_metadata(i) == world.rows[i].route_id, "native item identity never name lookup")
	var surface: Control = hud.get("_chart_view")
	var payload: Dictionary = surface.get("_payload")
	_check(payload.available and payload.route_id == hud.get("_chart_id"), "native surface draws selected full candidate")
	_check(surface.get("_source") == world and surface.get("_source").time == app.get("sim").snapshot().time, "owned frozen public source")
	var legend: Label = hud.get("_chart_legend")
	_check(legend.text.contains("图示候选") and legend.text.contains("当前导航") and legend.text.contains("剩余预览"), "ordinary legend separates viewing from actual navigation and remaining preview")


func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless only")
	folder = OS.get_environment("TMP").path_join("stage82-fixtures")
	_check(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolated fixtures")
	records_path = folder.path_join("scores.json")
	var records: RefCounted = Records.new(records_path)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "genuine sidecars seeded")
	var scores: Dictionary = _files()
	await _campaign(false)
	await _campaign(true)
	var after: Dictionary = _files()
	for file: String in scores:
		_check(after[file] == scores[file], "scores and sidecar bytes " + file)
	print("PASS stage82_navigation_route_chart_app checks=%d failures=%d; headless geometry, no human rendering acceptance" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _campaign(damage: bool) -> void:
	var path: String = folder.path_join("enabled.json" if damage else "legacy.json")
	if not damage:
		_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "real legacy v1 seed")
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
	_hidden(app, "confirmation")
	_press(app, "confirm")
	var model: RefCounted = app.get("sim")
	var state: Dictionary = app.get("expedition_state")
	_check(state.status == "active" and state.revision == 1 and state.has("damage_control") == damage, "actual paid departure preserves explicit damage compatibility")
	_check(Store.new(path).load_state().state == state and FileAccess.file_exists(path + ".bak"), "real saved departure and backup")
	var oracle: RefCounted = Sim.new()
	_check(oracle.reset_expedition(State.launch_spec(state)), "equivalent independent Sim")
	for tick: int in range(12):
		var input: Dictionary = {"throttle": 0.65, "steer": 0.12, "power": 0}
		app.call("_advance_simulation", DT, input)
		_check(oracle.step(DT, input) == model.snapshot(), "pre-chart legal Sim equivalence")
	_key(app, KEY_B)
	app.call("_on_segment_action", "start")
	app.call("_publish", 0.0)
	app.call("_on_focus_exited")
	_check(app.get("screen") == "paused", "focus loss uses real pause")
	var hud: Node = app.get("expedition_hud")
	var baseline: Array = _fingerprint(app)
	_press(app, "inspect_open")
	await _settle()
	_check(hud.get("_chart_id") == app.get("_nav_route"), "first eligible pause defaults actual current ID")
	_verify(app)
	var world: Dictionary = hud.get("_view").navigation_route_chart
	for i: int in range(world.rows.size()):
		_select(hud, i)
		await _settle()
		_check(hud.get("_chart_id") == world.rows[i].route_id, "view every native original-order candidate")
		_verify(app)
		_unchanged(app, baseline)
	var selected: String = hud.get("_chart_id")
	var frozen: PackedByteArray = var_to_bytes(world)
	hud.get("_chart_selector").grab_focus()
	app.call("_present_expedition")
	await _settle()
	_check(hud.get("_chart_id") == selected and var_to_bytes(hud.get("_view").navigation_route_chart) == frozen, "same pause redraw keeps ID and frozen source")
	_check(viewport.gui_get_focus_owner() == hud.get("_chart_selector"), "native picker focus survives redraw")
	for size: Vector2i in [Vector2i(960, 360), Vector2i(1280, 360), Vector2i(960, 480), Vector2i(1440, 900)]:
		viewport.size = size
		await _settle()
		_check(hud.get("_chart_id") == selected and var_to_bytes(hud.get("_view").navigation_route_chart) == frozen, "resize-only retains cached source and ID")
		await _layout(hud, size)
		_unchanged(app, baseline)
	for key: Key in [KEY_N, KEY_B, KEY_C, KEY_J, KEY_K, KEY_L, KEY_END, KEY_HOME]:
		_key(app, key)
	app.call("_advance_simulation", 2.0, {"throttle": 1.0})
	_unchanged(app, baseline)
	if damage:
		await _synthetic_layout(app)
		_unchanged(app, baseline)
		_guards(app)
	_press(app, "inspect_close")
	_press(app, "inspect_open")
	_key(app, KEY_B, false)
	_press(app, "resume")
	_hidden(app, "native resume")
	var index: int = app.get("_nav_index")
	_key(app, KEY_B, false)
	_key(app, KEY_B, false)
	_check(app.get("_nav_index") == index, "held navigation key at resume cannot replay, actual=%d expected=%d" % [int(app.get("_nav_index")), index])
	var released := InputEventKey.new()
	released.keycode = KEY_B
	released.pressed = false
	app.call("_input", released)
	for tick: int in range(12):
		var input: Dictionary = {"throttle": 0.8, "steer": -0.15, "power": 1}
		app.call("_advance_simulation", DT, input)
		_check(oracle.step(DT, input) == model.snapshot(), "post-chart identical legal Sim output")
	for key: Key in [KEY_P, KEY_ESCAPE]:
		app.call("_on_pause_requested")
		_press(app, "inspect_open")
		_key(app, key)
		_hidden(app, "P/Escape")
	_key(app, KEY_C)
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	_check(hud.get("_chart_id") == hud.get("_view").navigation_route_chart.rows[0].route_id, "actual navigation clear leaves candidates and defaults first")
	_press(app, "resume")
	if damage:
		var ticks: int = 0
		while app.get("screen") == "running" and ticks < 10000:
			var input: Dictionary = {"throttle": 1.0, "scan": true, "power": 2}
			app.call("_advance_simulation", DT, input)
			_check(oracle.step(DT, input) == model.snapshot(), "natural failure Sim equivalence after chart")
			ticks += 1
		_check(app.get("screen") == "debrief" and model.snapshot().phase == "failed", "natural saved failure settlement")
		_hidden(app, "natural terminal")
		_press(app, "dock")
	else:
		app.call("_on_pause_requested")
		_press(app, "abandon")
		_press(app, "confirm")
	_hidden(app, "dock")
	app.call("_on_expedition_action", "reload", "")
	_hidden(app, "reload")
	_press(app, "continue")
	_press(app, "retreat")
	_press(app, "confirm")
	_press(app, "restart")
	_press(app, "confirm")
	_hidden(app, "successful new replacement")
	_press(app, "desk")
	for id: String in Sim.CONTRACTS:
		app.call("_on_contract_selected", id)
		app.call("_on_start_requested")
		app.call("_on_pause_requested")
		_hidden(app, "quickplay " + id)
		app.call("_on_briefing_requested")
	viewport.queue_free()
	await _settle()


func _layout(hud: Node, size: Vector2i) -> void:
	var bounds: Rect2 = Rect2(Vector2.ZERO, Vector2(size))
	var scroll: ScrollContainer = hud.get("_scroll")
	var body: VBoxContainer = hud.get("_inspection_body")
	_check(hud.get("_root").find_children("*", "ScrollContainer", true, false).size() == 1 \
		and scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "one original vertical scroll")
	_check(bounds.encloses(scroll.get_global_rect()) and scroll.size.y > 0.0, "short window scroll visible")
	for name: String in ["RouteChartSelector", "RouteChartLegend", "RouteChartView"]:
		var control: Control = body.find_child(name, true, false)
		_check(control.get_global_rect().position.x >= scroll.get_global_rect().position.x - 1.0 \
			and control.get_global_rect().end.x <= scroll.get_global_rect().end.x + 1.0, "no horizontal overflow " + name)
	var legend: Label = body.find_child("RouteChartLegend", true, false)
	_check(legend.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and legend.size.y >= legend.get_minimum_size().y, "full ordinary wrapping legend")
	_check(body.find_children("Inspection_*", "Label", true, false).size() == 5 and body.find_child("RoutePreviewText", true, false) != null \
		and body.find_child("ReefPassagesText", true, false) != null and body.find_child("RouteComparisonText", true, false) != null, "all original instruments retained")
	for id: String in ["inspect_close", "resume", "abandon", "mute", "quit"]:
		var button: Button = hud.get("_buttons")[id]
		_check(bounds.encloses(button.get_global_rect()) and not button.get_global_rect().intersects(scroll.get_global_rect()), "pause action reachable " + id)
	var end: float = 0.0
	for child: Control in body.get_children():
		_check(child.position.y >= end - 1.0, "no section overlap")
		end = child.position.y + child.size.y
	_check(absf(body.size.y - end) <= 1.0 and absf(body.custom_minimum_size.y - end) <= 1.0, "no stale tall body whitespace")
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	_check(scroll.scroll_vertical <= maxi(0, ceili(bar.max_value - bar.page)), "scroll clamped")
	bar.value = bar.max_value
	await _settle()
	_check(absf(body.find_child("InspectionBoundary", true, false).get_global_rect().end.y - scroll.get_global_rect().end.y) <= 1.0, "last line reachable")


func _synthetic_layout(app: Node) -> void:
	print("APP stage82 synthetic long Unicode/multiline/markup, bad data, empty/stale and queued-close fixtures")
	var hud: Node = app.get("expedition_hud")
	var base: Dictionary = hud.get("_view").duplicate(true)
	var stale_id: String = hud.get("_chart_id")
	var missing: Dictionary = base.duplicate(true)
	missing.navigation_route_chart.rows = missing.navigation_route_chart.rows.filter(func(row: Dictionary) -> bool: return row.route_id != stale_id)
	hud.present(missing)
	await _settle()
	_check(hud.get("_chart_id") == stale_id and not hud.get("_chart_view").get("_payload").available, "vanished viewing ID clears payload, no silent fallback")
	hud.present(base)
	await _settle()
	_check(hud.get("_chart_view").get("_payload").available, "same viewing ID restores when valid")
	for size: Vector2i in [Vector2i(960, 360), Vector2i(1280, 360), Vector2i(960, 480), Vector2i(1440, 900)]:
		app.get_viewport().size = size
		for count: int in [12, 1, 0, 3]:
			var fixture: Dictionary = base.duplicate(true)
			var rows: Array = []
			for i: int in range(count):
				var row: Dictionary = base.navigation_route_chart.rows[0].duplicate(true)
				row.route_id = "synthetic%d" % i
				row.current = i == 0
				row.route_label = "潮海航线 Ω [b]不是指令[/b]\n".repeat(7 if count == 12 else 1)
				for point: Dictionary in row.points:
					point.label = row.route_label
				rows.append(row)
			fixture.navigation_route_chart.rows = rows
			for reef: Dictionary in fixture.navigation_route_chart.reefs:
				reef.name = "[draw]多行礁 Ω\n".repeat(6 if count == 12 else 1)
			hud.present(fixture)
			if count > 0:
				_select(hud, count - 1)
			await _settle()
			await _layout(hud, size)
			if count == 0:
				_check(hud.get("_chart_selector").disabled and hud.get("_chart_legend").text.contains("无公开候选") \
					and not hud.get("_chart_view").get("_payload").available, "empty publication clears old draw and disables picker")
			else:
				_check(hud.get("_chart_legend").text.contains("[b]不是指令[/b]") and hud.get("_chart_view").get("_payload").available, "long full plain names and recovery")
	for invalid: Variant in [null, [], "bad", {"available": false}]:
		var fixture: Dictionary = base.duplicate(true)
		fixture.navigation_route_chart = invalid
		hud.present(fixture)
		await _settle()
		_check(not hud.get("_chart_view").get("_payload").available and hud.get("_chart_selector").disabled, "invalid source clears previous chart")
	hud.present(base)
	_select(hud, 0)
	await _settle()
	var incoming: Dictionary = base.duplicate(true)
	hud.present(incoming)
	incoming.navigation_route_chart.rows[0].points.clear()
	_check(not hud.get("_view").navigation_route_chart.rows[0].points.is_empty(), "HUD deep owns incoming world")
	app.get_viewport().size = Vector2i(960, 360)
	hud.present(base)
	var old_surface: Control = hud.get("_chart_view")
	hud.close()
	_check(old_surface.get("_payload").is_empty() and old_surface.get("_source").is_empty(), "old drawing invalidated synchronously before queued free")
	await _settle()
	_hidden(app, "queued redraw close")
	app.call("_present_expedition")
	_press(app, "inspect_open")
	await _settle()
	_check(hud.get("_chart_view").get("_payload").available, "fresh chart after close and resize")
	var removed: Node = hud.get("_chart_view")
	removed.get_parent().remove_child(removed)
	_check(removed.get("_source").is_empty() and removed.get("_payload").is_empty(), "removed draw surface clears all payload and callbacks")
	removed.free()
	hud.close()
	app.call("_present_expedition")
	_press(app, "inspect_open")
	await _settle()


func _guards(app: Node) -> void:
	print("APP stage82 synthetic original eligibility guards and success terminal")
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
