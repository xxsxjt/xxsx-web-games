extends SceneTree
## Independent metre-field expectations; production geometry is never an oracle.
const Profile = preload("res://src/navigation_route_contact_profile.gd")
const Surface = preload("res://src/navigation_route_chart_view.gd")
const ProfileView = preload("res://src/navigation_route_contact_profile_view.gd")
const Contacts = preload("res://src/navigation_route_chart_contacts.gd")
const Comparison = preload("res://src/navigation_route_comparison.gd")
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL stage86 rules: " + note)

func _record(number: int, hazard: int, a: float, b: float, span: float, relation: String = "penetrating") -> Dictionary:
	return {"route_id": "r", "number": number, "hazard_index": hazard, "name": "重名 Ω\n[b]原名[/b]", "reference_start_m": a, "reference_end_m": b, "span_m": span, "relation": relation, "start_clipped": false, "end_clipped": false}

func _fixture() -> Dictionary:
	# Explicit 10 + 0 + 20 m: never derive expected positions from Profile.project.
	var steps: Array = [
		{"number": 1, "label": "一", "distance_m": 10.0, "reference_start_m": 0.0, "reference_end_m": 10.0, "contacts": [_record(1, 1, 2, 4, 2), _record(1, 3, 2, 4, 2), _record(1, 5, 8, 8, 0, "tangent")]},
		{"number": 2, "label": "零长 Ω\n[b]原文[/b]", "distance_m": 0.0, "reference_start_m": 10.0, "reference_end_m": 10.0, "contacts": []},
		{"number": 3, "label": "三", "distance_m": 20.0, "reference_start_m": 10.0, "reference_end_m": 30.0, "contacts": [_record(3, 1, 15, 20, 5), _record(3, 9, 25, 25, 1.0e-20)]}]
	steps[2].contacts[0].start_clipped = true
	steps[2].contacts[0].end_clipped = true
	return {"route": {"route_id": "r", "distance_available": true, "distance_m": 30.0}, "row": {"route_id": "r", "available": true, "steps": steps, "contacts": [steps[0].contacts[0].duplicate(true), steps[0].contacts[1].duplicate(true), steps[0].contacts[2].duplicate(true), steps[2].contacts[0].duplicate(true), steps[2].contacts[1].duplicate(true)]}}

func _rules() -> void:
	var fixture: Dictionary = _fixture()
	var original: PackedByteArray = var_to_bytes(fixture)
	var profile: Dictionary = Profile.build(fixture.route, fixture.row)
	_check(profile.available and profile.contacts.size() == 5 and profile.steps.size() == 3, "all overlapping and cross-step records retained")
	_check(profile.steps[0].fraction == 10.0 / 30.0 and profile.steps[1].fraction == 10.0 / 30.0 and profile.steps[2].fraction == 1.0, "independent duplicated step boundaries 10/30, 10/30, 1")
	_check(profile.contacts[0].start_fraction == 2.0 / 30.0 and profile.contacts[0].end_fraction == 4.0 / 30.0, "hand-calculated cumulative [2,4]")
	_check(profile.contacts[3].start_fraction == 0.5 and profile.contacts[3].end_fraction == 20.0 / 30.0, "hand-calculated cumulative [15,20]")
	_check(profile.contacts[0].hazard_index == 1 and profile.contacts[1].hazard_index == 3 and profile.contacts[3].hazard_index == 1 and profile.contacts[3].number == 3, "same names, index gaps, overlaps and same reef across steps independent")
	_check(profile.text.contains("步骤 2") and profile.text.contains("零长 Ω\n[b]原文[/b]") and profile.text.contains("完整候选") and profile.text.contains("实际剩余导航"), "zero step and full plain text with distance context")
	var projected: Dictionary = Profile.project(profile, 300.0)
	_check(projected.steps[0].x == 100.0 and projected.steps[1].x == 100.0 and projected.steps[2].x == 300.0, "step positions on identical width")
	_check(projected.contacts[0].from_x == 20.0 and projected.contacts[0].to_x == 40.0 and projected.contacts[3].from_x == 150.0 and projected.contacts[3].to_x == 200.0, "independent common-axis pixels")
	_check(projected.contacts[2].relation == "tangent" and not projected.contacts[2].point_symbol, "tangent remains its own diamond semantic")
	_check(projected.contacts[4].from_x == projected.contacts[4].to_x and projected.contacts[4].point_symbol and projected.contacts[4].relation == "penetrating" and projected.contacts[4].span_m > 0.0, "positive original span with coincident endpoints is penetrating dot")
	_check(projected.contacts[3].start_clipped and projected.contacts[3].end_clipped, "original clipping flags")
	_check(var_to_bytes(fixture) == original, "helper leaves complete input bytes untouched")
	fixture.row.steps[0].contacts[0].name = "input mutation"
	_check(profile.contacts[0].name == "重名 Ω\n[b]原名[/b]", "build deeply owns nested input")
	projected.steps.clear()
	projected.contacts[0].name = "output mutation"
	_check(profile.steps.size() == 3 and profile.contacts[0].name == "重名 Ω\n[b]原名[/b]", "project deeply owns output")
	for width: Variant in [0.0, -1.0, NAN, INF, "300", true, Vector2.ONE]:
		_check(not Profile.project(profile, width).available, "invalid projection width rejected " + str(width))
	for field: String in ["total", "start", "end", "span", "step", "number", "hazard", "name", "route"]:
		for value: Variant in [NAN, INF, true, "bad", -1.0]:
			var bad: Dictionary = _fixture()
			match field:
				"total": bad.route.distance_m = value
				"start": bad.row.steps[2].contacts[0].reference_start_m = value
				"end": bad.row.steps[2].contacts[0].reference_end_m = value
				"span": bad.row.steps[2].contacts[0].span_m = value
				"step": bad.row.steps[1].reference_end_m = value
				"number": bad.row.steps[0].number = value
				"hazard": bad.row.steps[0].contacts[0].hazard_index = value
				"name": bad.row.steps[0].contacts[0].name = value
				"route": bad.route.route_id = value
			_check(not Profile.build(bad.route, bad.row).available, "strict type/finite/range " + field + ":" + str(value))
	for error: String in ["range", "order", "copy", "id", "duplicate", "fraction"]:
		var bad: Dictionary = _fixture()
		match error:
			"range": bad.row.steps[2].reference_end_m = 31.0
			"order": bad.row.steps.reverse()
			"copy": bad.row.contacts.pop_back()
			"id": bad.row.route_id = "wrong"
			"duplicate": bad.row.steps[0].contacts[1].hazard_index = 1
			"fraction":
				var invalid: Dictionary = profile.duplicate(true)
				invalid.contacts[0].start_fraction = 2.0
				_check(not Profile.project(invalid, 300).available, "never clamp bad normalized data")
				continue
		_check(not Profile.build(bad.route, bad.row).available, "inconsistent fields refused " + error)
	var zero: Dictionary = {"route_id": "z", "available": true, "contacts": [], "steps": [{"number": 1, "label": "零", "distance_m": 0.0, "reference_start_m": 0.0, "reference_end_m": 0.0, "contacts": []}]}
	var zero_route: Dictionary = {"route_id": "z", "distance_available": true, "distance_m": 0.0}
	var output: Dictionary = Profile.project(Profile.build(zero_route, zero, "no_reefs"), 300)
	_check(output.available and output.steps[0].x == 0.0 and output.text.contains("合法零总长") and output.text.contains("无公开礁圈"), "legal zero total never divides")
	zero_route.distance_available = false
	_check(Profile.build(zero_route, zero).reason == "distance", "distance unavailable accurately explained")
	for reason: String in ["source", "identity", "distance", "projection", "empty"]:
		_check(Profile.unavailable(reason).reason == reason and not Profile.unavailable(reason).available and not Profile.unavailable(reason).text.is_empty(), "distinct unavailable reason " + reason)
	var huge: Dictionary = {"route_id": "h", "available": true, "contacts": [], "steps": [{"number": 1, "label": "huge", "distance_m": 1.0e308, "reference_start_m": 0.0, "reference_end_m": 1.0e308, "contacts": []}]}
	output = Profile.project(Profile.build({"route_id": "h", "distance_available": true, "distance_m": 1.0e308}, huge), 1.0e308)
	_check(output.available and output.steps[0].x == 1.0e308 and output.text.contains("无接触"), "normalization before multiplication prevents overflow")

func _source() -> Dictionary:
	var public: Dictionary = {"position": Vector2.ZERO, "time": 1.0, "hazards": [{"kind": "current"}, {"name": "礁", "position": Vector2(3, 0), "radius": 1.0}]}
	var routes: Array = []
	for id: String in ["r", "last"]:
		routes.append({"id": id, "label": id, "points": [{"position": Vector2(10, 0), "label": "10"}, {"position": Vector2(10, 0), "label": "0"}, {"position": Vector2(30, 0), "label": "20"}]})
	return Contacts.compose(public, Comparison.project(public, {"route_id": "r", "routes": routes}))

func _native() -> void:
	var source: Dictionary = _source()
	var chart: Control = Surface.new()
	chart.size = Vector2(464, 284)
	root.add_child(chart)
	chart.configure(source.world, "r", source)
	var events: Array = []
	var profiles: Array = []
	chart.projected.connect(func(payload: Dictionary) -> void: events.append(payload))
	chart.profile_changed.connect(func(payload: Dictionary) -> void: profiles.append(payload))
	var original: PackedByteArray = var_to_bytes([source, chart.get("_payload"), chart.get("_contacts_payload")])
	var identity: Dictionary = {"route_id": "r", "number": 1, "hazard_index": 1}
	_check(chart.select_contact_focus(identity) and chart.get("_focus_payload").identity == identity, "guarded direct select uses Focus")
	_check(events.is_empty() and profiles.size() == 1 and original == var_to_bytes([source, chart.get("_payload"), chart.get("_contacts_payload")]), "direct select does not reproject or mutate map/source")
	profiles[0].profile.contacts[0].name = "signal mutation"
	profiles[0].profile.binding.world.rows.clear()
	profiles[0].focus.identity.clear()
	_check(chart.get("_profile_cache").contacts[0].name == "礁" and chart.get("_profile_cache").binding.world.rows.size() == 2 and chart.get("_focus_payload").identity == identity, "new signal deep ownership including binding")
	for wrong: Variant in [{"route_id": "wrong", "number": 1, "hazard_index": 1}, {"route_id": "r", "number": 2, "hazard_index": 1}, {"route_id": "r", "number": 1, "hazard_index": 3}, {"route_id": "r", "number": 1.0, "hazard_index": 1}, true]:
		_check(not chart.select_contact_focus(wrong) and chart.contact_focus_state().identity.is_empty(), "bad original identity does not select replacement")
	chart.select_contact_focus(identity)
	chart.configure(source.world.duplicate(true), "r", source.duplicate(true))
	_check(chart.get("_focus_payload").identity == identity and events.size() == 1, "same binding one map projection and identity retained")
	var view: Control = ProfileView.new()
	view.size = Vector2(332, 600)
	root.add_child(view)
	view.update_profile(chart.get("_profile_cache"), chart.get("_focus_payload"))
	await process_frame
	await process_frame
	var rows: Array = view.get("_rows")
	_check(rows.size() == 1 and rows[0].label.text.contains("已定位") and rows[0].strip.located, "view derives text and contour from sole Focus")
	var signals: Array = []
	view.selected.connect(func(value: Dictionary) -> void: signals.append(value))
	rows[0].button.pressed.emit()
	_check(signals.size() == 1 and signals[0] == identity, "native row emits exactly three identity fields")
	signals[0].number = 99
	_check(view.get("_rows")[0].identity == identity, "row signal is detached")
	var count: int = events.size()
	view.size.x = 632
	await process_frame
	_check(events.size() == count and view.get("_projection").width == 600.0, "profile resize uses its owned fields without map project")
	# Native container minimum width prevents assigning 20px once buttons exist.
	# Use the real ChartView zero-size projection path to invalidate the rows.
	var callback: Callable = rows[0].button.pressed.get_connections()[0].callable
	var old_row: Dictionary = rows[0]
	view.update_profile(Profile.unavailable("projection"), {})
	_check(not view.get("_projection").available and old_row.button.disabled and old_row.strip.record.is_empty(), "unavailable width clears drawing disables rows")
	view.clear()
	callback.call()
	_check(signals.size() == 1 and view.get("_rows").is_empty(), "old callback cannot act after clear")
	var saved: Dictionary = chart.contact_focus_state()
	var restore: Control = Surface.new()
	root.add_child(restore)
	restore.configure(source.world, "r", source)
	restore.restore_contact_focus(saved)
	_check(restore.contact_focus_state().identity == identity and not restore.get("_profile_cache").available, "zero-size transfer retains only Stage85 verified identity")
	restore.size = Vector2(464, 284)
	await process_frame
	_check(restore.get("_profile_cache").available and restore.get("_focus_payload").identity == identity, "valid size restores from complete verified source")
	for corrupt: String in ["last", "nan", "inf", "type"]:
		var broken: Dictionary = source.duplicate(true)
		match corrupt:
			"last": broken.rows[1].steps[2].distance_m = 19.0
			"nan": broken.rows[1].steps[0].reference_end_m = NAN
			"inf": broken.rows[1].contacts[0].span_m = INF
			"type": broken.rows[1].steps = true
		restore.configure(source.world, "r", broken)
		restore.restore_contact_focus(saved)
		_check(restore.get("_payload").available and restore.get("_profile_cache").reason == "source" and restore.get("_profile_cache").contacts.is_empty(), "whole-source rejection before profile including unselected last: " + corrupt)
		_check(not restore.select_contact_focus(identity) and restore.contact_focus_state().binding.is_empty(), "restore/direct select cannot bypass full rejection")
	for field: String in ["world", "source", "route"]:
		chart.configure(source.world, "r", source)
		chart.select_contact_focus(identity)
		var world: Dictionary = source.world.duplicate(true)
		var changed: Dictionary = source.duplicate(true)
		var id: String = "r"
		if field == "world":
			world["binding_extra"] = [42]
			changed.world = world.duplicate(true)
		elif field == "source":
			changed["binding_extra"] = [43]
		else:
			id = "last"
		chart.configure(world, id, changed)
		_check(chart.contact_focus_state().identity.is_empty(), "full frozen binding change clears profile selection " + field)
	# Synthetic empty/zero/no-reef fixtures still enter through complete Contacts validation.
	for fixture: Array in [[[], [Vector2(10, 0)], ["r"], "无公开礁圈"], [[{"name": "远礁", "position": Vector2(0, 10), "radius": 1.0}], [Vector2(10, 0)], ["r"], "无接触"], [[], [Vector2.ZERO], ["r"], "合法零总长"], [[], [Vector2(10, 0)], [], "无公开候选"]]:
		var public: Dictionary = {"position": Vector2.ZERO, "time": 1.0, "hazards": fixture[0]}
		var routes: Array = []
		for id: String in fixture[2]:
			var points: Array = []
			for point: Vector2 in fixture[1]:
				points.append({"position": point, "label": "点"})
			routes.append({"id": id, "label": "候选", "points": points})
		var empty_source: Dictionary = Contacts.compose(public, Comparison.project(public, {"route_id": "r", "routes": routes}))
		chart.configure(empty_source.world, "r", empty_source)
		var empty_profile: Dictionary = chart.get("_profile_cache")
		_check(empty_profile.contacts.is_empty() and empty_profile.text.contains(fixture[3]), "native accurately describes " + fixture[3])
		_check(chart.get("_focus_payload").identity.is_empty() and not chart.select_contact_focus(identity), "empty state does not select substitute " + fixture[3])
	root.remove_child(chart)
	_check(chart.get("_profile_cache").is_empty(), "node removal clears profile cache synchronously")
	chart.free()
	restore.free()
	view.free()

func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless only")
	_rules()
	await _native()
	print("PASS stage86_navigation_route_contact_profile checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
