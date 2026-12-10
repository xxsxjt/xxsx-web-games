extends "res://tests/navigation_leg_reference_app_test.gd"
const Approach = preload("res://src/navigation_approach.gd")


func _run() -> void:
	_folder = OS.get_environment("TMP").path_join("navigation-approach-%d" % OS.get_process_id())
	_check(DisplayServer.get_name() == "headless" and DirAccess.make_dir_recursive_absolute(_folder) == OK, "isolated headless approach journey")
	_records = _folder.path_join("best.json")
	var records := Records.new(_records)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "isolated superior score fixture")
	_original_records = _record_bytes()
	await _observed_journey(_folder.path_join("approach.json"))
	_check(_record_bytes() == _original_records and Keys.all_released(), "new journey preserves score/sidecar bytes and input release")
	_clean_fixtures()
	# Original rule/app suites execute once each through the two focused entries.
	await super._run()
	print("Stormline navigation approach app: %d checks, %d failures; %d genuine added (retained leg/public app checks are not added coverage)." % [_checks, _failures, _checks - 1504])
	quit(0 if _failures == 0 else 1)


func _observed_journey(path: String) -> void:
	_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "seed unextended genuine legacy v1")
	var app: Node = _open(path)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "continue")
	_press(app, "tab_chart")
	_press(app, "offer_black-tide-chart-safe")
	_press(app, "tab_navigation")
	_press(app, "nav_select_reef-0-1")
	_check(_approach(app).state == "unselected", "dock preselection has no ship sample")
	var saved: PackedByteArray = FileAccess.get_file_as_bytes(path)
	_press(app, "launch")
	_press(app, "cancel")
	_check(_approach(app).state == "unselected" and FileAccess.get_file_as_bytes(path) == saved, "cancel cannot seed observation")
	_block_backup(path)
	_press(app, "launch")
	_press(app, "confirm")
	_check(app.get("screen") == "dock" and _approach(app).state == "unselected" and FileAccess.get_file_as_bytes(path) == saved, "failed paid save cannot seed observation")
	_unblock_backup(path)
	_press(app, "launch")
	_press(app, "confirm")
	var sim = app.get("sim")
	var public: Dictionary = sim.snapshot()
	_check(app.get("screen") == "running" and _state(app).revision == 1 and not _state(app).has("damage_control") and _approach(app).state == "collecting", "only saved initialized legacy paid launch seeds observation")
	var target: Vector2 = Nav.project(public, "reef-0-1", 0).point
	var baseline_range: float = _scalar_range(public.position, target)
	var baseline_time: float = float(public.time)
	var minimum: float = baseline_range
	var interval_rate: float = 0.0
	var interval_duration: float = 0.0
	var end_time: float = baseline_time
	var oracle := Sim.new()
	_check(oracle.reset_expedition(State.launch_spec(_state(app))) and oracle.snapshot() == public, "independent same-spec simulator at actual paid departure")
	saved = FileAccess.get_file_as_bytes(path)
	var reached: bool = false
	var observed_steps: int = 0
	for tick: int in range(4500):
		var controls: Dictionary = Pilot._pilot(public, target, 5.0, 1)
		app.call("_advance_simulation", DT, controls)
		public = sim.snapshot()
		observed_steps += 1
		_check(oracle.step(DT, controls) == public and not public.has("navigation_approach"), "genuine control journey: every snapshot equals observation-free oracle")
		var distance: float = _scalar_range(public.position, target)
		minimum = minf(minimum, distance)
		var elapsed: float = float(public.time) - baseline_time
		if elapsed >= 1.0:
			interval_rate = (baseline_range - distance) / elapsed
			interval_duration = elapsed
			end_time = float(public.time)
			baseline_time = end_time
			baseline_range = distance
		var got: Dictionary = _approach(app)
		_check(absf(float(got.minimum_m) - minimum) < 0.0001, "genuine control journey: every sample minimum equals independent scalar calculation")
		if interval_duration > 0.0:
			_check(got.state == "measured" and absf(float(got.closing_mps) - interval_rate) < 0.0002 and absf(float(got.duration_s) - interval_duration) < 0.0000001 and absf(float(got.age_s) - (float(public.time) - end_time)) < 0.0000001, "genuine control journey: rate/duration/age match independent interval arithmetic at every step")
		else:
			_check(got.state == "collecting" and not got.has("closing_mps"), "genuine control journey: no early invented rate")
		if tick % 90 == 0:
			app.call("_publish", 0.5)
			app.call("_publish", 30.0)
			_check(_approach(app) == got and FileAccess.get_file_as_bytes(path) == saved, "render publication never samples, ages, changes minima, or saves")
		if distance <= Nav.NEAR_METERS:
			reached = true
			break
		if app.get("screen") != "running":
			break
	_check(reached and not public.scanned and public.tide_survey.completed == 0 and app.get("_nav_index") == 0 and _state(app).status == "active" and FileAccess.get_file_as_bytes(path) == saved, "observed near arrival never scans/samples/advances/delivers/settles or writes")
	print("APP OBSERVED APPROACH genuine legacy paid journey: %d control steps, simulated %.3fs, range %.3fm, minimum %.3fm; oracle and save bytes unchanged." % [observed_steps, public.time, _scalar_range(public.position, target), minimum])
	_native_select(app, "reef-0-1")
	_check(_approach(app).state == "collecting" and absf(float(_approach(app).minimum_m) - _scalar_range(public.position, target)) < 0.0001, "actual same-point reselection discards old result and minimum")
	_native_command(app, 1)
	_check(_approach(app).index == 1 and _approach(app).state == "collecting", "native early B starts independent next-point observation")
	_native_command(app, 1)
	_native_command(app, 1)
	_check(_approach(app).state == "unselected" and sim.snapshot() == public, "last B clears observation without completing model objective")
	_native_command(app, 2)
	Keys.edge(app.get_viewport(), KEY_N)
	_check(_approach(app).route_id == "harbor", "actual keyboard N starts observation")
	for tick: int in range(75):
		app.call("_advance_simulation", DT, {})
	public = sim.snapshot()
	var frozen: Dictionary = _approach(app)
	_check(frozen.state == "measured" and float(frozen.age_s) > 0.0, "freeze fixture has a completed interval and nonzero simulated age")
	for action: String in ["unknown", "select"]:
		app.call("_on_navigation_action", action, "not-public")
	_check(_approach(app) == frozen, "rejected actions cannot refresh observation")
	var held := InputEventKey.new()
	held.keycode = KEY_B
	held.pressed = true
	app.call("_on_focus_exited")
	app.call("_input", held)
	for tick: int in range(4):
		app.call("_advance_simulation", 2.0, {"throttle": 1.0})
		app.call("_publish", 20.0)
		_check(_approach(app) == frozen and sim.snapshot() == public and app.get("hud").get("_navigation_approach").text == frozen.text, "focus pause freezes simulation, measurement, age and native projection")
	app.call("_on_pause_requested")
	app.call("_input", held)
	_check(_approach(app) == frozen, "paused held B cannot replay on resume")
	held.pressed = false
	app.call("_input", held)
	_native_select(app, "reef-0-1")
	held.pressed = true
	held.echo = true
	app.call("_input", held)
	_check(_approach(app).index == 0, "echo suppressed before latch")
	held.echo = false
	app.call("_input", held)
	app.call("_input", held)
	_check(_approach(app).index == 1, "released B advances once; repeated held B is suppressed")
	held.pressed = false
	app.call("_input", held)
	Keys.edge(app.get_viewport(), KEY_C)
	_check(_approach(app).state == "unselected", "actual keyboard C clears all observations")
	_synthetic_public_edges(app)
	_stabilized_public_edges(app)
	await _approach_layout(app)
	app.call("_on_pause_requested")
	_press(app, "abandon")
	_press(app, "confirm")
	_check(_approach(app).state == "unselected" and app.get("screen") == "dock", "actual abandonment/dock return clears observation")
	_press(app, "retreat")
	_press(app, "confirm")
	_press(app, "restart")
	_press(app, "confirm")
	_check(_approach(app).state == "unselected" and _state(app).revision > 1, "actual campaign restart clears observation")
	app.call("_on_expedition_action", "reload", "")
	_check(_approach(app).state == "unselected", "actual reload clears observation")
	_press(app, "desk")
	app.call("_on_start_requested")
	Keys.edge(app.get_viewport(), KEY_N)
	_check(_approach(app).state == "unselected" and not app.get("hud").get("_navigation_approach").visible and app.get("hud").get("_navigation_approach").text == "", "quickplay has exactly old instrument set")
	app.call("_on_restart_requested")
	_check(_approach(app).state == "unselected" and Sim.CONTRACTS.size() == 3, "quick restart keeps three contracts and clears memory")
	await _close(app)


func _synthetic_public_edges(app: Node) -> void:
	# Synthetic PUBLIC edge fixtures, separate from the genuine journey above.
	var public: Dictionary = app.get("sim").snapshot()
	for field: String in ["position", "time"]:
		_native_select(app, "harbor")
		var broken: Dictionary = public.duplicate(true)
		broken.erase(field)
		app.call("_observe_navigation_approach", broken)
		_check(_approach(app).state == "unavailable" and not _approach(app).has("minimum_m"), "synthetic missing sample clears minimum and rate")
		app.call("_observe_navigation_approach", public)
		_check(_approach(app).state == "collecting", "synthetic sample recovers without bridging")
	for coordinate_change: bool in [false, true]:
		_native_select(app, "harbor")
		var broken: Dictionary = public.duplicate(true)
		if coordinate_change:
			broken.harbor += Vector2.ONE
		else:
			broken.erase("harbor")
		app.call("_observe_navigation_approach", broken)
		app.call("_observe_navigation_approach", public)
		_check(_approach(app).state == "unavailable", "synthetic unavailable/changed target remains invalid after restoration")
	_native_select(app, "harbor")
	var saved: Dictionary = _approach(app)
	var unrelated: Dictionary = public.duplicate(true)
	unrelated["cargo_position"] = Vector2(999, 999)
	unrelated["environment_flow"] = Vector2(INF, NAN)
	unrelated["target"] = null
	app.call("_observe_navigation_approach", unrelated)
	_check(_approach(app) == saved, "unrelated public fields have no effect")
	# A valid public coincident selection cannot construct a Stage52 leg.
	var fixture: Dictionary = public.duplicate(true)
	fixture.position = fixture.harbor
	app.call("_establish_navigation_leg", fixture)
	_check(_anchor(app).is_empty() and _approach(app).state == "collecting" and _approach(app).minimum_m == 0.0, "coincident selection observes zero independently of geometric leg")
	_native_select(app, "harbor")


func _approach_layout(app: Node) -> void:
	# Separate damage/energy/concurrent feedback presentation fixture.
	var change: Dictionary = State.act(State.new_campaign(true), "launch", {"offer_id": "black-tide-survey-safe"})
	var fixture_sim := Sim.new()
	_check(change.ok and fixture_sim.reset_expedition(State.launch_spec(change.state)), "synthetic damage/energy layout fixture")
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
	var observer := Approach.new()
	observer.begin("harbor", 0, view.harbor, view.harbor + Vector2(10, 0), 0.0)
	observer.observe("harbor", 0, view.harbor, view.harbor + Vector2(11, 0), 1.01)
	observer.observe("harbor", 0, view.harbor, view.harbor, 1.5)
	view["navigation_approach"] = observer.view()
	app.get("hud").get("_segment_buttons").start.pressed.emit()
	view["segments"] = app.get("segments").view()
	Keys.edge(app.get_viewport(), KEY_O)
	view["storm_markers"] = app.get("storm_markers").view()
	view["storm_marker_summary"] = "船位风暴标记 1/12 · 仅公开观测"
	app.get("hud").present(view)
	_check(app.get("hud").get("_damage_status").visible and app.get("hud").get("_dock").visible and app.get("hud").get("_segment_panel").visible and view.has("energy_budget"), "actual approach layout coexists with damage, energy, active segments, storm markers and docking feedback")
	await _geometry(app, "approach/long label/leg/damage/energy/segment/storm/dock")
	var label: Label = app.get("hud").get("_navigation_approach")
	_check(label.visible and label.text == observer.view().text and label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and label.get_line_count() >= 2, "actual native approach Label wraps measured signed rate, interval/age and minimum")
	for size: Vector2i in VIEWPORTS:
		app.get_viewport().size = size
		await process_frame
		await process_frame
		var nav: Control = app.get("hud").get("_navigation_panel")
		var segments_panel: Control = app.get("hud").get("_segment_panel")
		_check(label.get_global_rect().end.y <= nav.get_global_rect().end.y + 1.0 and segments_panel.get_global_rect().position.y >= nav.get_global_rect().end.y, "actual approach fits navigation and clears segment card at " + str(size))
	# A selected native option must not force the fixed desktop card wider.
	# This presentation-only string also exercises fallback font/shrink friction.
	var pick: OptionButton = app.get("hud").get("_navigation_pick")
	var selected: int = pick.selected
	var original: String = pick.get_item_text(selected)
	var long_option: String = "公开礁圈东侧参考→搜索区中心→港心 · 长路线标签".repeat(5)
	pick.set_item_text(selected, long_option)
	for size: Vector2i in VIEWPORTS:
		app.get_viewport().size = size
		for frame: int in range(4):
			await process_frame
		var nav: Control = app.get("hud").get("_navigation_panel")
		var bounds: Rect2 = nav.get_global_rect().grow(1.0)
		_check(nav.size.x <= 401.0 and Rect2(Vector2.ZERO, Vector2(size)).grow(1.0).encloses(nav.get_global_rect()), "long selected route keeps the navigation card within its original width and viewport at " + str(size))
		_check(pick.get_item_text(selected) == long_option and bounds.encloses(pick.get_global_rect()) and pick.get_combined_minimum_size().x <= pick.size.x, "native long option retains its full text without expanding or overflowing the card at " + str(size))
		for field: String in ["_navigation_summary", "_navigation_detail", "_navigation_leg", "_navigation_approach", "_navigation_note"]:
			var child: Label = app.get("hud").get(field)
			_check(bounds.encloses(child.get_global_rect()) and child.size.y >= child.get_minimum_size().y, "navigation label fits horizontally and vertically at " + str(size) + ": " + field)
		var commands: Control = pick.get_parent().get_child(pick.get_index() + 1)
		for button: Button in commands.get_children():
			_check(bounds.encloses(button.get_global_rect()) and button.focus_mode == Control.FOCUS_NONE, "existing N/B/C command stays in bounds without capturing driving focus at " + str(size))
		var segments_panel: Control = app.get("hud").get("_segment_panel")
		_check(segments_panel.get_global_rect().position.y >= nav.get_global_rect().end.y, "long native option preserves navigation/segment separation at " + str(size))
	pick.set_item_text(selected, original)
	app.call("_publish", 0.0)


func _stabilized_public_edges(app: Node) -> void:
	var public: Dictionary = app.get("sim").snapshot()
	for field: String in ["position", "time"]:
		var invalids: Array = [Vector2(0, NAN), Vector2(INF, 0), Vector2i.ZERO, "0,0", null] if field == "position" else [NAN, INF, true, "1", null]
		for invalid: Variant in invalids:
			_native_select(app, "harbor")
			var broken: Dictionary = public.duplicate(true)
			broken[field] = invalid
			app.call("_observe_navigation_approach", broken)
			_neutral_app(app, "malformed public " + field)
			_check(_approach(app).reason == "sample", "adapter preserves malformed sample reason")
			app.call("_observe_navigation_approach", public)
			_check(_approach(app).state == "collecting" and not _approach(app).has("closing_mps"), "adapter recovery starts a fresh interval without bridging")
	for invalid: Variant in [null, Vector2i.ZERO, Vector2(0, NAN), Vector2.ONE + public.harbor]:
		_native_select(app, "harbor")
		var broken: Dictionary = public.duplicate(true)
		broken.harbor = invalid
		app.call("_observe_navigation_approach", broken)
		app.call("_observe_navigation_approach", public)
		_neutral_app(app, "invalid public target cannot revive after restoration")
		_check(_approach(app).reason == "target", "target invalidation still requires an accepted selection")
	_native_select(app, "harbor")
	var before: Dictionary = _approach(app)
	app.call("_observe_navigation_approach", public)
	_check(_approach(app) == before, "adapter identical same-time sample preserves its full view")
	var conflict: Dictionary = public.duplicate(true)
	conflict.position += Vector2.ONE
	app.call("_observe_navigation_approach", conflict)
	_neutral_app(app, "adapter conflicting same-time ship")
	_check(_approach(app).reason == "clock", "adapter preserves conflicting sample clock reason")
	app.call("_observe_navigation_approach", public)
	_check(_approach(app).state == "collecting", "adapter accepts a fresh baseline after conflict")
	for repeat: int in range(3):
		app.call("_clear_navigation")
		app.call("_publish", 10.0)
		_check(_approach(app) == {"state": "unselected", "reason": "unselected", "text": "距变未建立 · 请选点"}, "repeated main cleanup keeps the exact neutral view")
		_check(app.get("hud").get("_navigation_approach").text == "距变未建立 · 请选点", "rendering repeated cleanup cannot expose stale measurement text")
	_native_select(app, "harbor")


func _neutral_app(app: Node, label: String) -> void:
	var view: Dictionary = _approach(app)
	_check(view.state == "unavailable" and not String(view.text).is_empty(), label + " explicit unavailable state")
	for key: String in ["minimum_m", "closing_mps", "duration_s", "age_s"]:
		_check(not view.has(key), label + " hides stale " + key)


func _check_cycle_cleanup(app: Node, label: String) -> void:
	super._check_cycle_cleanup(app, label)
	_check(_approach(app).state == "unselected" and not _approach(app).has("minimum_m"), "approach lifecycle cleared after " + label)


func _press(app: Node, id: String) -> bool:
	var result: bool = super._press(app, id)
	if id in ["launch", "cancel", "confirm", "retry_save", "new", "dock", "desk"] and app.get("screen") in ["dock", "archive", "briefing"]:
		_check(_approach(app).state == "unselected", "native lifecycle/failed/conflicted/paid initialization gate: " + id)
	return result


func _approach(app: Node) -> Dictionary:
	return app.get("navigation_approach").view()


func _scalar_range(ship: Vector2, target: Vector2) -> float:
	var dx: float = float(ship.x) - float(target.x)
	var dy: float = float(ship.y) - float(target.y)
	return sqrt(dx * dx + dy * dy)
