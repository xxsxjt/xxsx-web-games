extends "res://tests/public_navigation_app_test.gd"
## Also execute the complete retained navigation app suite through its original entry.

# Synthetic public availability only; the real main scene owns every action,
# key latch and anchor. Presentation is detached while fields are unavailable.
class CyclingSnapshot extends RefCounted:
	var public: Dictionary = {}

	func snapshot() -> Dictionary:
		return public.duplicate(true)

func _run() -> void:
	_folder = OS.get_environment("TMP").path_join("navigation-leg-%d" % OS.get_process_id())
	_check(DisplayServer.get_name() == "headless" and DirAccess.make_dir_recursive_absolute(_folder) == OK, "headless isolated leg fixtures")
	_records = _folder.path_join("best.json")
	var records := Records.new(_records)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "seed isolated superior records")
	_original_records = _record_bytes()
	await _paid_legacy_journey(_folder.path_join("legacy-leg.json"))
	await _conflicting_departure(_folder.path_join("conflict-leg.json"))
	_check(_record_bytes() == _original_records and Keys.all_released(), "leg journeys preserve scores and release keys")
	_clean_fixtures()
	var added: int = _checks
	await super._run()
	print("Stormline navigation leg reference app: %d checks, %d failures; %d new checks plus complete retained public navigation app suite; headless, NOT human play." % [_checks, _failures, added])
	quit(0 if _failures == 0 else 1)


func _paid_legacy_journey(path: String) -> void:
	_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "seed genuine v1 without damage extension")
	var app: Node = _open(path)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "continue")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-chart-safe")
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	_press(app, "tab_work_order")
	_press(app, "queue_buy_sonar")
	var draft: Array = app.get("_work_order").duplicate(true)
	_press(app, "tab_navigation")
	_press(app, "nav_select_reef-0-1")
	_check(_anchor(app).is_empty() and app.get("_work_order") == draft and FileAccess.get_file_as_bytes(path) == bytes and not _state(app).has("damage_control"), "dock preselection never uses stale quick sim or writes/enables v1 extension or changes work order")
	_press(app, "tab_work_order")
	_press(app, "clear_work_order")
	_press(app, "launch")
	app.call("_on_navigation_action", "select", "harbor")
	_press(app, "cancel")
	_check(_anchor(app).is_empty() and app.get("_nav_route") == "reef-0-1" and FileAccess.get_file_as_bytes(path) == bytes, "cancel/rejected action does not establish or charge")
	var old_sim: Dictionary = app.get("sim").snapshot()
	_block_backup(path)
	_press(app, "launch")
	_press(app, "confirm")
	_check(app.get("screen") == "dock" and _anchor(app).is_empty() and app.get("sim").snapshot() == old_sim and FileAccess.get_file_as_bytes(path) == bytes, "failed save cannot initialize sim or leg")
	_unblock_backup(path)
	_press(app, "launch")
	_press(app, "confirm")
	var sim = app.get("sim")
	var public: Dictionary = sim.snapshot()
	_check(app.get("screen") == "running" and _anchor(app).origin == public.position and _anchor(app).target == Nav.project(public, "reef-0-1", 0).point and _state(app).revision == 1, "successful paid retry establishes once from actual initialized ship after persistence")
	_check(not public.has("damage_control") and not _state(app).has("damage_control") and not public.has("navigation_leg"), "legacy expedition needs no extension and model snapshot gains no field")
	bytes = FileAccess.get_file_as_bytes(path)
	var oracle := Sim.new()
	_check(oracle.reset_expedition(State.launch_spec(_state(app))) and oracle.snapshot() == public, "independent same-spec oracle begins at genuine paid departure")
	var initial: Dictionary = _anchor(app).duplicate(true)
	for tick in range(60):
		var controls: Dictionary = Pilot._pilot(sim.snapshot(), initial.target, 5.0, 1)
		app.call("_advance_simulation", DT, controls)
		_check(oracle.step(DT, controls) == sim.snapshot(), "navigation-free oracle agrees during initial departure")
	app.call("_publish", 0.0)
	_check(_anchor(app) == initial and sim.snapshot().position != initial.origin, "physical motion and publish retain fixed origin")
	_deterministic_cycles(app)
	_native_select(app, "reef-0-1")
	_check(_anchor(app).origin == sim.snapshot().position and _anchor(app).origin != initial.origin, "explicit native reselection resets to actual current ship")
	var native_origin: Vector2 = sim.snapshot().position
	_native_command(app, 1)
	_check(app.get("_nav_index") == 1 and _anchor(app).origin == native_origin and _anchor(app).target == sim.snapshot().beacon, "native early B uses actual position, never prior target")
	_native_command(app, 1)
	_native_command(app, 1)
	_check(_anchor(app).is_empty() and not _leg(app).available and app.get("_nav_index") == 3, "last manual point clears reference without completing anything")
	_native_command(app, 2)
	_check(_anchor(app).is_empty() and app.get("_nav_route") == "", "native C clears anchor")
	Keys.edge(app.get_viewport(), KEY_N)
	_check(app.get("_nav_route") == "harbor" and _anchor(app).origin == sim.snapshot().position, "digital N creates actual-ship reference")
	var reject: Dictionary = _anchor(app).duplicate(true)
	for action: String in ["unknown", "select"]:
		app.call("_on_navigation_action", action, "not-public")
	_check(_anchor(app) == reject, "rejected actions never recreate reference")
	Keys.edge(app.get_viewport(), KEY_C)
	_check(_anchor(app).is_empty(), "digital C clears")
	_native_select(app, "reef-0-1")
	Keys.edge(app.get_viewport(), KEY_B)
	_check(app.get("_nav_index") == 1 and _anchor(app).origin == sim.snapshot().position, "digital early B establishes next public point from ship")
	_native_select(app, "reef-0-1")
	var fixed: Dictionary = _anchor(app).duplicate(true)
	var goal: Vector2 = fixed.target
	var reached := false
	var samples := 0
	for tick in range(4500):
		var controls: Dictionary = Pilot._pilot(sim.snapshot(), goal, 5.0, 1)
		app.call("_advance_simulation", DT, controls)
		public = sim.snapshot()
		_check(oracle.step(DT, controls) == public, "real control journey matches independent simulation at each step")
		if tick % 30 == 0:
			app.call("_publish", 0.0)
			_check_readout(app, public, fixed)
			_check(FileAccess.get_file_as_bytes(path) == bytes and _anchor(app) == fixed, "journey/readout/publish do not save or move origin")
			samples += 1
		if public.position.distance_to(goal) <= Nav.NEAR_METERS:
			reached = true
			break
		if app.get("screen") != "running":
			break
	_check(reached and samples > 10 and app.get("_nav_index") == 0 and not public.scanned and public.tide_survey.completed == 0 and _state(app).status == "active", "natural near arrival never switches points, scans, samples, delivers or settles")
	_check(FileAccess.get_file_as_bytes(path) == bytes, "whole actual control journey leaves paid-save bytes unchanged")
	app.call("_publish", 0.0)
	_pause_and_public_edges(app)
	await _layout_fixture(app)
	# End a real deployment through native abandonment, then exercise a natural success.
	app.call("_on_pause_requested")
	_press(app, "abandon")
	_press(app, "confirm")
	_check(app.get("screen") == "dock" and _anchor(app).is_empty(), "actual return dock clears leg")
	_check_cycle_cleanup(app, "real dock return")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-survey-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_harbor")
	_press(app, "launch")
	_press(app, "confirm")
	_check(not _anchor(app).is_empty(), "subsequent paid deployment creates new reference")
	var metrics: Dictionary = await _sail(app)
	_check(metrics.view.phase == "success" and _anchor(app).is_empty() and app.get("_nav_route") == "", "real expedition success clears anchor at terminal")
	_check_cycle_cleanup(app, "real success")
	_press(app, "dock")
	_press(app, "tab_chart")
	var offers: Array = State.offers(_state(app))
	if not offers.is_empty():
		_press(app, "offer_" + String(offers[0].id))
		_press(app, "tab_navigation")
		_press(app, "nav_select_harbor")
		_press(app, "launch")
		_press(app, "confirm")
		_check(not _anchor(app).is_empty(), "failure-path deployment has real reference")
		for tick in range(18000):
			app.call("_advance_simulation", DT, {})
			if app.get("screen") == "debrief":
				break
		_check(sim.snapshot().phase == "failed" and _anchor(app).is_empty(), "real expedition idle failure clears reference")
		_check_cycle_cleanup(app, "real failure")
		_press(app, "dock")
	_press(app, "tab_chart")
	offers = State.offers(_state(app))
	if not offers.is_empty():
		_press(app, "offer_" + String(offers[0].id))
		_press(app, "tab_navigation")
		_press(app, "nav_select_harbor")
	app.call("_on_expedition_action", "reload", "")
	_check(_anchor(app).is_empty() and app.get("_nav_route") == "", "actual archive reload clears navigation state")
	_check_cycle_cleanup(app, "real reload")
	_press(app, "desk")
	app.call("_on_start_requested")
	Keys.edge(app.get_viewport(), KEY_N)
	_check(Sim.CONTRACTS.size() == 3 and not _anchor(app).size() and not app.get("hud").get("_navigation_leg").visible and not app.get("hud").get("_navigation_leg").text.length(), "exact three quickplay contracts retain navigation without new reference text")
	app.call("_on_restart_requested")
	_check(_anchor(app).is_empty(), "quick restart clears reference")
	_check_cycle_cleanup(app, "real quickplay restart/reset")
	await _close(app)


func _check_readout(app: Node, public: Dictionary, fixed: Dictionary) -> void:
	# Independent scalar arithmetic, not the production geometry or projection.
	var dx: float = fixed.target.x - fixed.origin.x
	var dy: float = fixed.target.y - fixed.origin.y
	var length_m: float = sqrt(dx * dx + dy * dy)
	var px: float = public.position.x - fixed.origin.x
	var py: float = public.position.y - fixed.origin.y
	var along: float = (px * dx + py * dy) / length_m
	var cross: float = (-px * dy + py * dx) / length_m
	var bearing: float = fposmod(rad_to_deg(atan2(dx, -dy)), 360.0)
	var leg: Dictionary = _leg(app)
	_check(leg.available and leg.position == public.position and leg.origin == fixed.origin and leg.target == fixed.target, "HUD leg uses current public snapshot and unchanged selected endpoints")
	_check(absf(leg.along_m - along) < 0.0002 and absf(leg.cross_m - cross) < 0.0002 and absf(leg.length_m - length_m) < 0.0002 and absf(leg.bearing_degrees - bearing) < 0.0001, "HUD geometry agrees with independent analytic scalar reference")
	var nav: Dictionary = app.get("hud").get("_radar").get("_snapshot").navigation
	_check(nav.point == fixed.target and absf(nav.distance_m - public.position.distance_to(fixed.target)) < 0.0001, "original range and new readout consume same snapshot")
	var text: String = app.get("hud").get("_navigation_leg").text
	_check(text == leg.text and text.contains("基准 %03d°" % (roundi(bearing) % 360)) and text.contains("沿线") and text.contains("偏" if cross != 0 else "在线"), "actual native Label shows heading, along distance and signed side")


func _pause_and_public_edges(app: Node) -> void:
	var sim = app.get("sim")
	var before: Dictionary = _anchor(app).duplicate(true)
	var frozen: Dictionary = _leg(app).duplicate(true)
	var event := InputEventKey.new()
	event.keycode = KEY_N
	event.pressed = true
	app.call("_on_focus_exited")
	for action: String in ["select", "advance", "cycle", "clear"]:
		app.call("_on_navigation_action", action, "harbor")
	for key: Key in [KEY_B, KEY_C]:
		Keys.edge(app.get_viewport(), key)
	app.call("_input", event)
	for index in range(5):
		app.call("_publish", 0.0)
	_check(_anchor(app) == before and _leg(app) == frozen, "focus pause freezes origin and readout; keyboard/native actions inert")
	app.call("_on_pause_requested")
	app.call("_input", event)
	_check(_anchor(app) == before, "held paused N does not replay after resume")
	event.pressed = false
	app.call("_input", event)
	Keys.edge(app.get_viewport(), KEY_N)
	_check(_anchor(app).route_id != before.route_id, "released N rearms a legal cycle")
	_native_select(app, "harbor")
	before = _anchor(app).duplicate(true)
	# Explicit synthetic PUBLIC projection fixtures; never inject any simulator state.
	var fixture: Dictionary = sim.snapshot().duplicate(true)
	fixture.position = null
	app.call("_update_navigation_leg", fixture)
	_check(_anchor(app) == before and not _leg(app).available and not _leg(app).has("along_m"), "temporary unavailable ship hides all previous numbers and preserves anchor")
	app.call("_publish", 0.0)
	_check(_anchor(app) == before and _leg(app).available, "valid position recovers readout from original origin")
	fixture = sim.snapshot().duplicate(true)
	fixture.harbor += Vector2.ONE
	app.call("_update_navigation_leg", fixture)
	_check(_anchor(app).is_empty() and not _leg(app).available, "changed target permanently invalidates anchor")
	app.call("_publish", 0.0)
	_check(_anchor(app).is_empty() and not _leg(app).available, "target returning does not silently rebuild")
	_native_select(app, "harbor")
	before = _anchor(app).duplicate(true)
	fixture = sim.snapshot().duplicate(true)
	fixture.erase("harbor")
	app.call("_update_navigation_leg", fixture)
	app.call("_publish", 0.0)
	_check(_anchor(app).is_empty() and not _leg(app).available, "disappeared target also needs fresh action")
	_native_select(app, "tide-0")
	fixture = sim.snapshot().duplicate(true)
	fixture.tide_survey.completed = 1
	app.call("_update_navigation_leg", fixture)
	app.call("_publish", 0.0)
	_check(_anchor(app).is_empty() and not _leg(app).available and app.get("_nav_route") == "tide-0", "unavailable tide A cannot become new station B")
	_native_select(app, "reef-0-1")
	before = _anchor(app).duplicate(true)
	for index in range(5):
		app.call("_publish", 0.0)
	_check(_anchor(app) == before, "repeated render publications never reset reference")


func _layout_fixture(app: Node) -> void:
	app.get("hud").get("_segment_buttons").start.pressed.emit()
	Keys.edge(app.get_viewport(), KEY_O)
	# Presentation fixture combines a separate damage-enabled sim snapshot with
	# the actual memory observers. This is a layout check, not a sailing journey.
	var change: Dictionary = State.act(State.new_campaign(true), "launch", {"offer_id": "black-tide-survey-safe"})
	var fixture_sim := Sim.new()
	_check(change.ok and fixture_sim.reset_expedition(State.launch_spec(change.state)), "independent damage presentation fixture")
	var view: Dictionary = fixture_sim.snapshot()
	view.screen = "running"
	view.expedition_ui = true
	view.position = view.harbor
	view.cargo_position = view.harbor
	view.scanned = true
	view.tow_attached = true
	view["navigation"] = Nav.project(view, "harbor", 0)
	view.navigation.summary = "公开礁圈东侧参考→搜索区中心→港心 · 长路线标签换行检查"
	view["navigation_leg"] = Nav.leg_geometry(view.harbor + Vector2(100, 0), view.harbor, view.position)
	view["segments"] = app.get("segments").view()
	view["storm_markers"] = app.get("storm_markers").view()
	view["storm_marker_summary"] = "船位风暴标记 1/12 · 仅公开观测"
	var hud: CanvasLayer = app.get("hud")
	hud.present(view)
	_check(hud.get("_navigation_leg").visible and hud.get("_damage_status").visible and hud.get("_segment_panel").visible and hud.get("_dock").visible, "long navigation reference, damage, segment, storm marker and dock coexist in actual controls")
	await _geometry(app, "leg/long-label/damage/segment/storm/dock synthetic presentation")
	for field: String in ["_navigation_leg", "_navigation_note", "_navigation_summary", "_navigation_detail"]:
		var label: Label = hud.get(field)
		_check(label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and label.size.x > 0 and label.get_line_count() >= 1, "actual navigation Label wraps with nonempty layout: " + field)
	app.call("_publish", 0.0)


func _conflicting_departure(path: String) -> void:
	_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "seed isolated conflict legacy v1")
	var app: Node = _open(path)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "continue")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-survey-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_harbor")
	var competing: Dictionary = State.act(_state(app), "buy", {"module_id": "sonar"})
	_check(competing.ok and Store.new(path).save_state(competing.state, int(_state(app).revision)).ok, "real competing Store revision")
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(path)
	_press(app, "launch")
	_press(app, "confirm")
	app.call("_on_navigation_action", "select", "search")
	_check(app.get("screen") == "dock" and app.get("_expedition_conflict") and _anchor(app).is_empty() and app.get("_nav_route") == "harbor" and FileAccess.get_file_as_bytes(path) == bytes, "CAS conflict and rejected action establish no origin or extra save")
	app.call("_on_expedition_action", "reload", "")
	_check(_anchor(app).is_empty() and app.get("_nav_route") == "", "conflict reload clears selection")
	_press(app, "continue")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-survey-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_harbor")
	_press(app, "launch")
	_press(app, "confirm")
	_check(app.get("screen") == "running" and _anchor(app).origin == app.get("sim").snapshot().position, "retry after explicit reload creates origin only on successful departure")
	app.call("_on_pause_requested")
	_block_backup(path)
	_press(app, "abandon")
	_press(app, "confirm")
	var held: Dictionary = _anchor(app).duplicate(true)
	app.call("_on_navigation_action", "select", "search")
	_check(not app.get("_pending").is_empty() and _anchor(app) == held, "pending write cannot rebuild paused reference")
	_unblock_backup(path)
	_press(app, "retry_save")
	_check(app.get("screen") == "dock" and _anchor(app).is_empty(), "successful exact pending retry returns dock and clears reference")
	await _close(app)


func _anchor(app: Node) -> Dictionary:
	return app.get("_nav_leg")


func _leg(app: Node) -> Dictionary:
	return app.get("_nav_leg_view")


func _native_select(app: Node, id: String) -> void:
	var hud: CanvasLayer = app.get("hud")
	var ids: Array = hud.get("_navigation_ids")
	_check(ids.has(id), "native route exists: " + id)
	if ids.has(id):
		hud.get("_navigation_pick").item_selected.emit(ids.find(id))


func _native_command(app: Node, index: int) -> void:
	var pick: OptionButton = app.get("hud").get("_navigation_pick")
	pick.get_parent().get_child(pick.get_index() + 1).get_child(index).pressed.emit()


func _deterministic_cycles(app: Node) -> void:
	var real_sim = app.get("sim")
	var real_view: Dictionary = real_sim.snapshot()
	var saved: Dictionary = {}
	for field: String in ["world", "hud", "sound", "_nav_route", "_nav_index", "_nav_leg", "_nav_leg_view"]:
		saved[field] = app.get(field)
	for field: String in ["world", "hud", "sound"]:
		app.set(field, null)
	var fixture := CyclingSnapshot.new()
	fixture.public = real_view.duplicate(true)
	fixture.public.hazards = []
	fixture.public.erase("tide_survey")
	app.set("sim", fixture)
	var stations: Array = [real_view.beacon + Vector2(20, 30), real_view.beacon + Vector2(-20, 30)]
	for ids: Array in [["harbor", "search"], ["harbor", "search", "tide-0"]]:
		if ids.size() == 3:
			fixture.public["tide_survey"] = {"stations": stations, "completed": 0}
		var actual: Array = []
		for option: Dictionary in Nav.routes(fixture.public):
			actual.append(option.id)
		_check(actual == ids, "cycling fixture retains established public catalog order")
		for start in range(ids.size()):
			app.call("_on_navigation_action", "select", ids[start])
			_check_cycle_selection(app, fixture.public, ids[start])
			for step in range(1, ids.size() * 2 + 1):
				Keys.edge(app.get_viewport(), KEY_N)
				_check_cycle_selection(app, fixture.public, ids[(start + step) % ids.size()])
	# A fresh explicit reselection refreshes its anchor, then N uses that route.
	app.call("_on_navigation_action", "select", "search")
	fixture.public.position += Vector2(1, 1)
	app.call("_on_navigation_action", "select", "search")
	_check_cycle_selection(app, fixture.public, "search")
	Keys.edge(app.get_viewport(), KEY_N)
	_check_cycle_selection(app, fixture.public, "tide-0")
	# Disappearing current station falls back to the first currently available ID.
	fixture.public.tide_survey.completed = 1
	Keys.edge(app.get_viewport(), KEY_N)
	_check_cycle_selection(app, fixture.public, "harbor")
	Keys.edge(app.get_viewport(), KEY_N)
	_check_cycle_selection(app, fixture.public, "search")
	Keys.edge(app.get_viewport(), KEY_N)
	_check_cycle_selection(app, fixture.public, "tide-1")
	fixture.public.tide_survey.completed = 2
	Keys.edge(app.get_viewport(), KEY_N)
	_check_cycle_selection(app, fixture.public, "harbor")
	for repetition in range(2):
		fixture.public.erase("beacon")
		Keys.edge(app.get_viewport(), KEY_N)
		_check_cycle_selection(app, fixture.public, "harbor")
		fixture.public["beacon"] = real_view.beacon
		Keys.edge(app.get_viewport(), KEY_N)
		_check_cycle_selection(app, fixture.public, "search")
		fixture.public.erase("beacon")
		Keys.edge(app.get_viewport(), KEY_N)
		_check_cycle_selection(app, fixture.public, "harbor")
	fixture.public.erase("harbor")
	app.call("_update_navigation_leg", fixture.public)
	var unavailable: Dictionary = _anchor(app).duplicate(true)
	Keys.edge(app.get_viewport(), KEY_N)
	_check(app.get("_nav_route") == "harbor" and app.get("_nav_index") == 0 and unavailable.is_empty() and _anchor(app) == unavailable, "no available route retains selection without recreating invalid anchor")
	app.call("_on_navigation_action", "clear", "")
	Keys.edge(app.get_viewport(), KEY_N)
	_check(app.get("_nav_route") == "" and _anchor(app).is_empty(), "empty catalog and absent selection stay empty")
	fixture.public["harbor"] = real_view.harbor
	Keys.edge(app.get_viewport(), KEY_N)
	_check_cycle_selection(app, fixture.public, "harbor")
	fixture.public.position += Vector2(1, 1)
	Keys.edge(app.get_viewport(), KEY_N)
	_check_cycle_selection(app, fixture.public, "harbor")
	fixture.public["beacon"] = real_view.beacon
	fixture.public.tide_survey.completed = 0
	var held: Dictionary = _anchor(app).duplicate(true)
	app.call("_on_pause_requested")
	Keys.edge(app.get_viewport(), KEY_N)
	app.call("_on_navigation_action", "cycle", "")
	_check(app.get("screen") == "paused" and app.get("_nav_route") == "harbor" and _anchor(app) == held, "paused N and native cycle reject without changing route or anchor")
	app.call("_on_pause_requested")
	var event := InputEventKey.new()
	event.keycode = KEY_N
	event.pressed = true
	app.get_viewport().push_input(event)
	_check_cycle_selection(app, fixture.public, "search")
	held = _anchor(app).duplicate(true)
	app.get_viewport().push_input(event)
	event.echo = true
	app.get_viewport().push_input(event)
	_check(app.get("_nav_route") == "search" and _anchor(app) == held, "held press and key echo cannot cycle twice or refresh anchor")
	event.echo = false
	app.call("_on_focus_exited")
	app.get_viewport().push_input(event)
	app.call("_on_navigation_action", "cycle", "")
	_check(app.get("screen") == "paused" and app.get("_nav_route") == "search" and _anchor(app) == held, "unfocused N and native cycle leave route and anchor frozen")
	app.call("_on_pause_requested")
	app.get_viewport().push_input(event)
	_check(app.get("_nav_route") == "search" and _anchor(app) == held, "held N after focus resume does not replay")
	event.pressed = false
	app.get_viewport().push_input(event)
	Keys.edge(app.get_viewport(), KEY_N)
	_check_cycle_selection(app, fixture.public, "tide-0")
	held = _anchor(app).duplicate(true)
	app.set("screen", "debrief")
	Keys.edge(app.get_viewport(), KEY_N)
	app.call("_on_navigation_action", "cycle", "")
	_check(app.get("_nav_route") == "tide-0" and _anchor(app) == held, "terminal N and native cycle reject without altering reference")
	app.set("screen", "running")
	app.set("sim", real_sim)
	for field: String in saved:
		app.set(field, saved[field])
	app.call("_publish", 0.0)
	_check(real_sim.snapshot() == real_view, "synthetic availability actions never step or alter actual simulator")


func _check_cycle_selection(app: Node, public: Dictionary, expected: String) -> void:
	var targets: Dictionary = {"harbor": public.get("harbor"), "search": public.get("beacon")}
	var survey: Dictionary = public.get("tide_survey", {})
	var stations: Array = survey.get("stations", [])
	for index in range(stations.size()):
		targets["tide-%d" % index] = stations[index]
	_check(app.get("_nav_route") == expected and app.get("_nav_index") == 0, "real N/selection picks exactly the expected route and first point: " + expected)
	_check(_anchor(app) == {"origin": public.position, "target": targets[expected], "route_id": expected, "index": 0} and bool(_leg(app).get("available", false)), "accepted action establishes matching reference from current public ship: " + expected)


func _check_cycle_cleanup(app: Node, label: String) -> void:
	_check(app.get("_nav_route") == "" and app.get("_nav_index") == 0 and _anchor(app).is_empty() and _leg(app).is_empty(), "cycling selection and both reference caches clear after " + label)
