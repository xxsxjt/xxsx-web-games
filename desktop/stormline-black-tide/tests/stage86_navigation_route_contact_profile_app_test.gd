extends SceneTree
## Real Main/State/Store paid legacy/enabled launch paths; explicitly synthetic HUD
## anomalies and geometry/layout fixtures supplement contacts without changing voyages.
const MainScene = preload("res://scenes/main.tscn")
const State = preload("res://src/expedition_state.gd")
const Store = preload("res://src/expedition_store.gd")
const Sim = preload("res://src/storm_sim.gd")
const Records = preload("res://src/storm_records.gd")
const Comparison = preload("res://src/navigation_route_comparison.gd")
const Contacts = preload("res://src/navigation_route_chart_contacts.gd")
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
		print("FAIL stage86 app: " + note)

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

func _baseline(app: Node) -> PackedByteArray:
	var observed: Array = []
	for field: String in ["review", "segments", "voyage_reference", "navigation_approach", "storm_markers"]:
		observed.append(_memory(app.get(field)))
	for field: String in ["_nav_route", "_nav_index", "_nav_leg", "_nav_leg_view", "_pending", "_work_order", "_archive", "_terminal"]:
		observed.append(app.get(field))
	return var_to_bytes([_memory(app.get("sim")), app.get("expedition_state"), _memory(app.get("_expedition_store")), observed, _files()])

func _settle() -> void:
	for frame: int in range(8):
		await process_frame

func _press(app: Node, id: String) -> void:
	var buttons: Dictionary = app.get("expedition_hud").get("_buttons")
	_check(buttons.has(id), "native button exists " + id)
	if not buttons.has(id):
		return
	var button: Button = buttons[id]
	_check(not button.disabled and button.is_visible_in_tree(), "native enabled button " + id)
	if not button.disabled:
		button.pressed.emit()

func _select(hud: Node, index: int) -> void:
	var picker: OptionButton = hud.get("_chart_selector")
	picker.select(index)
	picker.item_selected.emit(index)
	await _settle()

func _identity(number: int, hazard: int, route: String) -> Dictionary:
	return {"route_id": route, "number": number, "hazard_index": hazard}

func _focus(hud: Node) -> Dictionary:
	return hud.get("_chart_view").get("_focus_payload")

func _profile_matches(hud: Node, note: String) -> void:
	var profile: Control = hud.get("_chart_profile_view")
	var surface: Control = hud.get("_chart_view")
	var rows: Array = profile.get("_rows")
	var contacts: Array = surface.get("_contacts_payload").get("contacts", [])
	_check(rows.size() == contacts.size(), "profile preserves every original contact " + note)
	for i: int in range(rows.size()):
		var located: bool = rows[i].identity == _focus(hud).identity
		_check(rows[i].identity == _identity(contacts[i].number, contacts[i].hazard_index, contacts[i].route_id), "original row order/identity " + note)
		_check(rows[i].strip.located == located and rows[i].label.text.ends_with("已定位") == located, "sole focus synchronizes contour and text " + note)
		_check(rows[i].label.text.contains(contacts[i].name) and rows[i].label.text.contains("原 span_m %s m" % str(contacts[i].span_m)), "ordinary complete original record " + note)
		_check(rows[i].strip.size.x == profile.size.x and rows[i].button.focus_mode == Control.FOCUS_ALL, "shared effective width and native keyboard focus " + note)

func _empty(hud: Node, note: String) -> void:
	_profile_matches(hud, note)
	_check(_focus(hud).identity.is_empty() and _focus(hud).marker.is_empty(), "unfocused identity/overlay " + note)
	_check(_focus(hud).text.contains("未定位") or not _focus(hud).next_enabled, "unfocused text or disabled " + note)

func _closed(app: Node, old: Control, note: String) -> void:
	var hud: Node = app.get("expedition_hud")
	_check(hud.get("_chart_view") == null and hud.get("_chart_focus_text") == null and hud.get("_chart_focus_state").is_empty(), "HUD controls/transfer state cleared " + note)
	_check(hud.get("_chart_profile_view") == null, "profile controls cleared " + note)
	if is_instance_valid(old):
		_check(old.get("_profile_cache").is_empty(), "old profile cache cleared " + note)
		_check(old.get("_focus_payload").is_empty() and old.contact_focus_state() == {"binding": {}, "identity": {}}, "old drawing/identity/binding synchronously clear " + note)

func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless only")
	folder = OS.get_environment("TMP").path_join("stage86-fixtures")
	_check(DirAccess.make_dir_recursive_absolute(folder) == OK, "isolated fixtures")
	records_path = folder.path_join("scores.json")
	var records: RefCounted = Records.new(records_path)
	for id: String in Sim.CONTRACTS:
		for score: int in [9000, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "real score and sidecar seed")
	var scores: Dictionary = _files()
	await _campaign(false)
	await _campaign(true)
	for file: String in scores:
		_check(_files()[file] == scores[file], "score/sidecar final byte fingerprint " + file)
	print("PASS stage86_navigation_route_contact_profile_app checks=%d failures=%d; synthetic headless layout, no desktop rendering acceptance" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _campaign(damage: bool) -> void:
	var path: String = folder.path_join("damage.json" if damage else "legacy.json")
	if not damage:
		_check(Store.new(path).save_state(State.new_campaign(), -1).ok, "actual legacy v1 without damage")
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
	_press(app, "confirm")
	var state: Dictionary = app.get("expedition_state")
	_check(state.status == "active" and state.revision == 1 and state.has("damage_control") == damage, "real paid launch independent legacy/enabled")
	_check(Store.new(path).load_state().state == state and FileAccess.file_exists(path + ".bak"), "actual master/backup baseline")
	var oracle: RefCounted = Sim.new()
	_check(oracle.reset_expedition(State.launch_spec(state)), "independent real Sim")
	for tick: int in range(6):
		var input: Dictionary = {"throttle": 0.65, "steer": 0.12, "power": 0}
		app.call("_advance_simulation", DT, input)
		oracle.step(DT, input)
	_check(oracle.snapshot() == app.get("sim").snapshot(), "legal steps match independent Sim")
	app.call("_on_segment_action", "start")
	app.call("_publish", 0.0)
	app.call("_on_focus_exited")
	var hud: Node = app.get("expedition_hud")
	var before: PackedByteArray = _baseline(app)
	_press(app, "inspect_open")
	await _settle()
	var source: Dictionary = hud.get("_view").navigation_route_chart_contacts
	var actual_contacts: int = 0
	for i: int in range(source.rows.size()):
		await _select(hud, i)
		await _settle()
		_empty(hud, "candidate switched")
		var surface: Control = hud.get("_chart_view")
		var payload: Dictionary = surface.get("_contacts_payload")
		_check(hud.get("_chart_contacts_text").text == payload.text, "original full contacts payload.text retained")
		var total: int = payload.contacts.size()
		_profile_matches(hud, "actual paid candidate")
		if total == 0:
			var empty_profile: Control = hud.get("_chart_profile_view")
			var empty_cache: Dictionary = surface.get("_profile_cache")
			_check(empty_profile.get("_rows").is_empty() and empty_cache.text.contains("无公开礁圈" if payload.state == "no_reefs" else "无接触"), "actual no-contact profile has precise state and no row buttons")
			_check(hud.get("_buttons").route_contact_previous.disabled and hud.get("_buttons").route_contact_next.disabled and hud.get("_buttons").route_contact_clear.disabled, "actual zero-contact candidate disables native buttons")
		else:
			actual_contacts += total
			var row_button: Button = hud.get("_chart_profile_view").get("_rows")[0].button
			_check(not row_button.disabled, "real profile row enabled")
			var projections: Array = []
			surface.projected.connect(func(value: Dictionary) -> void: projections.append(value))
			row_button.pressed.emit()
			_check(projections.is_empty(), "real pressed row uses cache without map projection")
			_profile_matches(hud, "real row selects map")
			var first: Dictionary = payload.contacts[0]
			_check(_focus(hud).identity == _identity(first.number, first.hazard_index, payload.route_id), "real contact selected through pressed")
			_check(_focus(hud).marker.contact == first, "real validated complete record highlighted")
			_check(hud.get("_buttons").route_contact_previous.disabled, "real first boundary disabled")
			_press(app, "route_contact_clear")
			_press(app, "route_contact_previous")
			var last: Dictionary = payload.contacts[total - 1]
			_check(_focus(hud).identity == _identity(last.number, last.hazard_index, payload.route_id), "real previous selects last")
			_check(hud.get("_buttons").route_contact_next.disabled, "real last boundary disabled")
			_profile_matches(hud, "original previous selects profile")
			_press(app, "route_contact_clear")
			_profile_matches(hud, "original clear clears profile")
		_check(before == _baseline(app), "full Sim/State/Store/nav/observer/master/backup/score bytes unchanged by actual focus")
	print("APP stage86 real paid damage=%s candidates=%d contacts=%d" % [str(damage), source.rows.size(), actual_contacts])
	if damage:
		await _synthetic(app)
		_check(before == _baseline(app), "synthetic frozen HUD does not mutate actual voyage")
	var old: Control = hud.get("_chart_view")
	_press(app, "resume")
	_closed(app, old, "resume")
	for tick: int in range(6):
		var input: Dictionary = {"throttle": 0.8, "steer": -0.15, "power": 1}
		app.call("_advance_simulation", DT, input)
		oracle.step(DT, input)
	_check(oracle.snapshot() == app.get("sim").snapshot(), "small resumed legal steps independently identical")
	# Return/reload/restart use actual application State/Store actions, no long journey.
	app.call("_on_pause_requested")
	_press(app, "inspect_open")
	await _settle()
	old = hud.get("_chart_view")
	_press(app, "abandon")
	_closed(app, old, "abandon confirmation")
	_press(app, "confirm")
	_closed(app, null, "return to dock")
	app.call("_on_expedition_action", "reload", "")
	_closed(app, null, "reload")
	_press(app, "continue")
	_press(app, "retreat")
	_press(app, "confirm")
	_press(app, "restart")
	_press(app, "confirm")
	_closed(app, null, "successful restart")
	_press(app, "desk")
	for id: String in Sim.CONTRACTS:
		app.call("_on_contract_selected", id)
		app.call("_on_start_requested")
		app.call("_on_pause_requested")
		_closed(app, null, "quickplay " + id)
		app.call("_on_briefing_requested")
	viewport.queue_free()
	await _settle()

func _fixture(base: Dictionary, name: String, hazards: Array = []) -> Dictionary:
	var public: Dictionary = {"position": Vector2.ZERO, "time": 12.0, "hazards": hazards}
	if hazards.is_empty():
		public.hazards = [{"kind": "current"}, {"name": name, "position": Vector2(5, 0), "radius": 2.0}, {"kind": "other"}, {"name": name, "position": Vector2(5, 0), "radius": 2.0}, {"name": name, "position": Vector2(5, 2), "radius": 2.0}]
	var routes: Array = []
	for id: String in ["synthetic0", "synthetic1"]:
		routes.append({"id": id, "label": name, "points": [{"label": name, "position": Vector2.ZERO}, {"label": name, "position": Vector2(10, 0)}, {"label": name, "position": Vector2.ZERO}]})
	var comparison: Dictionary = Comparison.project(public, {"route_id": "synthetic0", "routes": routes})
	var source: Dictionary = Contacts.compose(public, comparison)
	var fixture: Dictionary = base.duplicate(true)
	fixture.navigation_route_comparison = comparison
	fixture.navigation_route_chart = source.world.duplicate(true)
	fixture.navigation_route_chart_contacts = source
	return fixture

func _layout(hud: Node) -> void:
	var scroll: ScrollContainer = hud.get("_scroll")
	var body: VBoxContainer = hud.get("_inspection_body")
	_check(hud.get("_root").find_children("*", "ScrollContainer", true, false).size() == 1 and hud.get("_root").find_children("*", "OptionButton", true, false).size() == 1, "unique page ScrollContainer and unique candidate OptionButton")
	for name: String in ["RouteChartView", "RouteChartContactsText", "RouteChartContactFocusText"]:
		var control: Control = body.find_child(name, true, false)
		_check(control.get_global_rect().position.x >= scroll.get_global_rect().position.x - 1.0 and control.get_global_rect().end.x <= scroll.get_global_rect().end.x + 1.0, "chart/detail width containment " + name)
	var profile: Control = hud.get("_chart_profile_view")
	for row: Dictionary in profile.get("_rows"):
		var label_rect: Rect2 = row.label.get_global_rect()
		_check(label_rect.position.x >= scroll.get_global_rect().position.x - 1.0 and label_rect.end.x <= scroll.get_global_rect().end.x + 1.0 and row.label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and row.label.size.y >= row.label.get_minimum_size().y, "full wrapping row within card")
		_check(row.strip.get_global_rect().position.x == profile.get_global_rect().position.x and row.strip.size.x == profile.size.x and row.button.size.x <= profile.size.x, "all strips share exact left and width independent of names")
	var label: Label = hud.get("_chart_focus_text")
	_check(label.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART and label.size.y >= label.get_minimum_size().y, "ordinary wrapping detail label, full Unicode/markup-like names")
	for id: String in ["route_contact_previous", "route_contact_next", "route_contact_clear"]:
		var button: Button = hud.get("_buttons")[id]
		_check(button.get_global_rect().position.x >= scroll.get_global_rect().position.x - 1.0 and button.get_global_rect().end.x <= scroll.get_global_rect().end.x + 1.0 and button.focus_mode == Control.FOCUS_ALL, "focus button within card " + id)
	var end: float = 0.0
	for child: Control in body.get_children():
		_check(child.position.y >= end - 1.0, "no inspection card overlaps")
		end = child.position.y + child.size.y
	_check(absf(body.size.y - end) <= 1.0, "shrunk long text leaves no stale whitespace")
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	_check(scroll.scroll_vertical <= maxi(0, ceili(bar.max_value - bar.page)), "existing scroll clamp")
	bar.value = bar.max_value
	await _settle()
	_check(absf(body.find_child("InspectionBoundary", true, false).get_global_rect().end.y - scroll.get_global_rect().end.y) <= 1.0, "focus details and bottom boundary reachable")

func _synthetic(app: Node) -> void:
	print("APP stage86 synthetic frozen multi/overlap/tangent Unicode multiline markup fixtures; headless layout only")
	var hud: Node = app.get("expedition_hud")
	var base: Dictionary = hud.get("_view").duplicate(true)
	for size: Vector2i in [Vector2i(960, 360), Vector2i(1280, 360), Vector2i(960, 480), Vector2i(1440, 900)]:
		app.get_viewport().size = size
		for name: String in ["长潮礁 Ω [b]普通文字[/b]\n".repeat(8), "短礁 Ω", "短礁\n[b]非富文本[/b]"]:
			var fixture: Dictionary = _fixture(base, name)
			hud.present(fixture)
			await _select(hud, 0)
			await _settle()
			_empty(hud, "synthetic new frozen source")
			_press(app, "route_contact_next")
			_check(_focus(hud).identity == _identity(2, 1, "synthetic0") and _focus(hud).total == 6, "original order skips zero step and keeps overlaps")
			_check(hud.get("_chart_focus_text").text.contains(name), "full name is plain Label text")
			_check(hud.get("_chart_contacts_text").text == hud.get("_chart_view").get("_contacts_payload").text, "locating does not replace all-contact detail")
			var original: PackedByteArray = var_to_bytes([fixture, hud.get("_view")])
			var surface: Control = hud.get("_chart_view")
			var emissions: Array = []
			surface.projected.connect(func(payload: Dictionary) -> void: emissions.append(payload))
			_press(app, "route_contact_next")
			_check(_focus(hud).identity == _identity(2, 3, "synthetic0") and _focus(hud).marker.reef.hazard_index == 3, "same-name overlapping original reef index independent")
			_press(app, "route_contact_next")
			_check(_focus(hud).identity == _identity(2, 4, "synthetic0") and _focus(hud).marker.contact.relation == "tangent", "tangent original record survives focus")
			var profile: Control = hud.get("_chart_profile_view")
			profile.get("_rows")[1].button.pressed.emit()
			_profile_matches(hud, "synthetic row to map and controls")
			_check(_focus(hud).identity == _identity(2, 3, "synthetic0"), "row directly selects independent overlapping record")
			profile.size.x -= 3
			profile.call("_project")
			_check(emissions.is_empty(), "profile-only resize emits no map projection")
			_check(emissions.is_empty() and original == var_to_bytes([fixture, hud.get("_view")]), "native focus consumes validated layers only and owns sources")
			var identity: Dictionary = _focus(hud).identity.duplicate(true)
			profile.get("_rows")[1].button.grab_focus()
			hud.present(fixture.duplicate(true))
			await _settle()
			_check(_focus(hud).identity == identity, "same frozen content present/rebuild preserves identity")
			_check(app.get_viewport().gui_get_focus_owner() == hud.get("_chart_profile_view").get("_rows")[1].button, "new native button uses existing focus restoration")
			for change: Vector2i in [size + Vector2i(10, 2), size]:
				app.get_viewport().size = change
				await _settle()
				_check(_focus(hud).identity == identity, "continuous resize preserves original identity")
				var expected: Dictionary = hud.get("_chart_view").get("_contacts_payload").contacts[1]
				_check(_focus(hud).marker.contact.from == expected.from and _focus(hud).marker.contact.to == expected.to, "resize overlay restored from current verified endpoints")
			_profile_matches(hud, "resized synthetic")
			await _layout(hud)
			_press(app, "route_contact_clear")
			_empty(hud, "native clear")
			_press(app, "route_contact_previous")
			_check(_focus(hud).identity == _identity(3, 4, "synthetic0") and hud.get("_buttons").route_contact_next.disabled, "last boundary, no wrap")
			await _select(hud, 1)
			_empty(hud, "candidate switch")
			await _select(hud, 0)
			_empty(hud, "switch back does not restore")
	var fixture: Dictionary = _fixture(base, "绑定 Ω")
	hud.present(fixture)
	await _settle()
	await _select(hud, 0)
	_press(app, "route_contact_next")
	var changed: Dictionary = _fixture(base, "同时间同船位不同名称")
	hud.present(changed)
	await _settle()
	_empty(hud, "same-time same-position renamed source")
	_press(app, "route_contact_next")
	changed.navigation_route_chart_contacts["extra_binding_field"] = {"v": [1]}
	hud.present(changed)
	await _settle()
	_empty(hud, "other raw source binding field")
	for corrupt: String in ["last", "nan", "type"]:
		hud.present(fixture)
		await _settle()
		await _select(hud, 0)
		_press(app, "route_contact_next")
		var broken: Dictionary = fixture.duplicate(true)
		match corrupt:
			"last": broken.navigation_route_chart_contacts.rows[1].steps[2].distance_m = 9.0
			"nan": broken.navigation_route_chart_contacts.rows[1].contacts[0].span_m = NAN
			"type": broken.navigation_route_chart_contacts = []
		hud.present(broken)
		await _settle()
		var surface: Control = hud.get("_chart_view")
		_check(surface.get("_payload").available and not surface.get("_contacts_payload").available, "bad raw source independently preserves legal base " + corrupt)
		_check(_focus(hud).identity.is_empty() and _focus(hud).marker.is_empty() and surface.contact_focus_state().binding.is_empty(), "invalid source clears identity binding overlay " + corrupt)
		_check(hud.get("_buttons").route_contact_next.disabled and hud.get("_buttons").route_contact_previous.disabled and hud.get("_buttons").route_contact_clear.disabled, "invalid source disables all focus controls")
		_check(hud.get("_chart_contacts_text").text == surface.get("_contacts_payload").text, "original unavailable explanation retained")
	# Explicitly synthetic obsolete native callback after a new binding.
	hud.present(fixture)
	await _settle()
	await _select(hud, 0)
	var obsolete: Button = hud.get("_chart_profile_view").get("_rows")[0].button
	var callback: Callable = obsolete.pressed.get_connections()[0].callable
	var previous: Control = hud.get("_chart_profile_view")
	hud.present(changed)
	callback.call()
	previous.call("_request", _identity(2, 1, "synthetic0"), previous.get("_generation"))
	await _settle()
	_empty(hud, "old callback cannot select new binding")
	# Synchronous closure and deferred stale layout, plus re-open without revival.
	hud.present(fixture)
	await _settle()
	await _select(hud, 0)
	_press(app, "route_contact_next")
	var old: Control = hud.get("_chart_view")
	hud.call("_inspection_resized")
	old = hud.get("_chart_view")
	_press(app, "inspect_close")
	_closed(app, old, "inspection close")
	await _settle()
	_closed(app, null, "old deferred callbacks")
	_press(app, "inspect_open")
	await _settle()
	_empty(hud, "inspection reopened")
	_press(app, "route_contact_next")
	old = hud.get("_chart_view")
	hud.close()
	_closed(app, old, "HUD close")
	await _settle()
	app.call("_present_expedition")
	_press(app, "inspect_open")
	await _settle()
	hud.present(fixture)
	await _settle()
	await _select(hud, 0)
	_press(app, "route_contact_next")
	var removed: Control = hud.get("_chart_view")
	removed.get_parent().remove_child(removed)
	_check(removed.get("_focus_payload").is_empty() and removed.contact_focus_state() == {"binding": {}, "identity": {}}, "removed surface clears all focus memory")
	_check(hud.get("_chart_focus_text").text.is_empty(), "removed surface clears HUD detail synchronously")
	hud.present(fixture)
	removed.free()
	_empty(hud, "rebuild after removal cannot revive focus")
	await _guards(app, fixture)
	app.call("_present_expedition")
	await _settle()

func _guards(app: Node, fixture: Dictionary) -> void:
	print("APP stage86 synthetic terminal/eligibility/pending/conflict/confirmation/deployment guards")
	var hud: Node = app.get("expedition_hud")
	var model: RefCounted = app.get("sim")
	for guard: String in ["pending", "conflict", "confirmation", "inactive", "success", "failed", "deployment"]:
		app.call("_present_expedition")
		if not hud.get("_inspection_open"):
			_press(app, "inspect_open")
		hud.present(fixture)
		await _settle()
		await _select(hud, 0)
		_press(app, "route_contact_next")
		var old: Control = hud.get("_chart_view")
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
		_closed(app, old, guard)
		app.set("_pending", {})
		app.set("_expedition_conflict", false)
		app.set("_confirmation", "")
		app.set("expedition_state", saved)
		model.phase = phase
		app.call("_present_expedition")
		_press(app, "inspect_open")
		await _settle()
		_empty(hud, "guard restores unfocused real source")
