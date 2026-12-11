extends SceneTree
## Independent hand-calculated selection/text/pixel fixtures; no old suite execution.
const Focus = preload("res://src/navigation_route_contact_focus.gd")
const Contacts = preload("res://src/navigation_route_chart_contacts.gd")
const Comparison = preload("res://src/navigation_route_comparison.gd")
const View = preload("res://src/navigation_route_chart_view.gd")
var checks: int = 0
var failures: int = 0

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL stage85 rules: " + note)

func _source(hazards: Array, points: Array = [Vector2(10, 0)], ids: Array = ["r"]) -> Dictionary:
	var public: Dictionary = {"position": Vector2.ZERO, "time": 12.0, "hazards": hazards}
	var routes: Array = []
	for id: String in ids:
		var entries: Array = []
		for point: Vector2 in points:
			entries.append({"label": "点 Ω\n[b]海[/b]", "position": point})
		routes.append({"id": id, "label": "路线", "points": entries})
	return Contacts.compose(public, Comparison.project(public, {"route_id": "r", "routes": routes}))

func _reef(at: Vector2, radius: float) -> Dictionary:
	return {"name": "重名 Ω\n[b]礁[/b]", "position": at, "radius": radius}

func _identity(number: int, hazard: int, id: String = "r") -> Dictionary:
	return {"route_id": id, "number": number, "hazard_index": hazard}

func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "headless only")
	_rules()
	_edge_records()
	await _native()
	print("PASS stage85_navigation_route_contact_focus checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _rules() -> void:
	# Zero first step, two identical overlapping reefs with original index gaps,
	# each independently contacted on both later steps. Expected order is explicit.
	var source: Dictionary = _source([{"kind": "current"}, _reef(Vector2(5, 0), 2.0), {"kind": "other"}, _reef(Vector2(5, 0), 2.0)], [Vector2.ZERO, Vector2(5, 0), Vector2(10, 0)], ["r", "last"])
	var layers: Dictionary = Contacts.project_layers(source, source.world, "r", Vector2(464, 284))
	var focus: RefCounted = Focus.new()
	focus.bind(source.world, "r", source)
	var output: Dictionary = focus.project(layers.contacts, layers.chart)
	_check(output.identity.is_empty() and output.index == -1 and output.total == 4, "initially unfocused; zero step does not renumber")
	_check(output.previous_enabled and output.next_enabled and not output.clear_enabled and output.text.contains("未定位"), "unfocused both directions available")
	focus.move(-1, layers.contacts)
	output = focus.project(layers.contacts, layers.chart)
	_check(output.identity == _identity(3, 3) and output.index == 3, "unfocused previous selects last original record")
	_check(not output.next_enabled and output.previous_enabled, "last boundary disables next")
	focus.move(1, layers.contacts)
	_check(focus.project(layers.contacts, layers.chart).identity == _identity(3, 3), "last does not wrap")
	var expected: Array = [_identity(3, 1), _identity(2, 3), _identity(2, 1)]
	for identity: Dictionary in expected:
		focus.move(-1, layers.contacts)
		_check(focus.project(layers.contacts, layers.chart).identity == identity, "reverse original contact order")
	output = focus.project(layers.contacts, layers.chart)
	_check(not output.previous_enabled and output.next_enabled, "first boundary disables previous")
	focus.move(-1, layers.contacts)
	_check(focus.project(layers.contacts, layers.chart).identity == _identity(2, 1), "first does not wrap")
	_check(output.text.contains("1 / 4") and output.text.contains("步骤 2 / 礁 R1") and output.text.contains("重名 Ω\n[b]礁[/b]"), "ordinal and full plain name")
	_check(output.text.contains("段内 [3, 5] m") and output.text.contains("完整候选累计 [3, 5] m"), "hand-calculated segment/cumulative ranges")
	_check(output.text.contains("原 span_m 2 m") and output.text.contains("净距 -2 m"), "original span and signed clearance")
	_check(output.text.contains("起端圈内截取：否") and output.text.contains("终端圈内截取：是"), "joint endpoint clipping explicitly distinguished")
	# Bounds x=[0,10], minimum40, scale5, center(5,0), centered viewport.
	_check(output.marker.contact.from == Vector2(222, 142) and output.marker.contact.to == Vector2(232, 142), "independent contact pixels")
	_check(output.marker.reef.pixel == Vector2(232, 142) and output.marker.reef.radius_px == 10.0 and output.marker.reef.hazard_index == 1, "independent reef pixels/index")
	var saved: Dictionary = focus.state()
	focus.bind(source.world.duplicate(true), "r", source.duplicate(true))
	_check(focus.project(layers.contacts, layers.chart).identity == _identity(2, 1), "same content rebuild preserves identity")
	for size: Vector2 in [Vector2(960, 360), Vector2(1280, 360), Vector2(960, 480), Vector2(1440, 900)]:
		var resized: Dictionary = Contacts.project_layers(source, source.world, "r", size)
		output = focus.project(resized.contacts, resized.chart)
		var scale: float = minf((size.x - 64.0) / 40.0, (size.y - 84.0) / 40.0)
		var center: Vector2 = size * 0.5
		_check(output.identity == _identity(2, 1), "resize retains original identity")
		_check(output.marker.contact.from == center + Vector2(-2.0 * scale, 0) and output.marker.contact.to == center, "resize uses current verified endpoints")
		_check(output.marker.reef.pixel == center and output.marker.reef.radius_px == 2.0 * scale, "resize uses current base reef")
	for bad: Variant in [null, [], "r", {"route_id": "r", "number": 2.0, "hazard_index": 1}, _identity(2, 1, "unknown"), _identity(1, 1), _identity(2, 2), {"route_id": "r", "number": 2, "hazard_index": "1"}]:
		_check(not focus.select(bad, layers.contacts), "unknown/wrong-type identity rejected")
		_check(focus.project(layers.contacts, layers.chart).identity.is_empty(), "rejection never auto-selects replacement")
	_check(focus.restore(saved, layers.contacts), "restore owned exact binding")
	focus.select({}, layers.contacts)
	_check(focus.project(layers.contacts, layers.chart).identity.is_empty(), "clear to unfocused")
	focus.move(1, layers.contacts)
	_check(focus.project(layers.contacts, layers.chart).identity == _identity(2, 1), "unfocused next selects first")
	focus.bind(source.world, "last", source)
	var other: Dictionary = Contacts.project_layers(source, source.world, "last", Vector2(464, 284))
	_check(focus.project(other.contacts, other.chart).identity.is_empty(), "candidate change clears")
	focus.bind(source.world, "r", source)
	_check(focus.project(layers.contacts, layers.chart).identity.is_empty(), "switching back does not restore per-route state")
	for field: String in ["candidate", "name", "reef", "extra", "source"]:
		focus.bind(source.world, "r", source)
		focus.move(1, layers.contacts)
		var world: Dictionary = source.world.duplicate(true)
		var changed: Dictionary = source.duplicate(true)
		match field:
			"candidate": world.rows[1].points[0].position = Vector2(1, 1)
			"name": world.rows[1].route_label = "same time/position new name"
			"reef": world.reefs[0].radius = 3.0
			"extra": world["other_binding_field"] = [42]
			"source": changed["other_binding_field"] = [43]
		focus.bind(world, "r", changed)
		_check(focus.state().identity.is_empty(), "full world/source binding change clears " + field)
		_check(not focus.restore(saved, layers.contacts), "old binding refused " + field)
	focus.clear()
	_check(focus.state() == {"binding": {}, "identity": {}}, "full lifecycle clears binding and identity")
	# Ownership on inputs, saved state, formatted outputs and nested markers.
	var world: Dictionary = source.world.duplicate(true)
	var incoming: Dictionary = source.duplicate(true)
	focus.bind(world, "r", incoming)
	world.rows.clear()
	incoming.rows.clear()
	_check(focus.state().binding.world.rows.size() == 2 and focus.state().binding.source.rows.size() == 2, "binding owns all nested inputs")
	var identity: Dictionary = _identity(2, 1)
	_check(focus.select(identity, layers.contacts), "explicit valid identity")
	identity.number = 3
	output = focus.project(layers.contacts, layers.chart)
	output.identity.number = 99
	output.marker.contact.name = "mutated"
	output.marker.reef.hazard_index = 99
	var exported: Dictionary = focus.state()
	exported.binding.world.rows.clear()
	exported.identity.number = 99
	_check(focus.project(layers.contacts, layers.chart).identity == _identity(2, 1), "identity/output deep ownership")
	_check(focus.state().binding.world.rows.size() == 2 and layers.contacts.contacts[0].name == "重名 Ω\n[b]礁[/b]" and layers.chart.reefs[0].hazard_index == 1, "nested output cannot mutate source/layers")

func _edge_records() -> void:
	for fixture: Array in [[Vector2(5, 2), 2.0, "相切", 0.0, false, false], [Vector2(5, 0), 20.0, "穿入", 10.0, true, true], [Vector2(5, 0), 1.0e-20, "穿入", 2.0e-20, false, false]]:
		var source: Dictionary = _source([_reef(fixture[0], fixture[1])])
		var layers: Dictionary = Contacts.project_layers(source, source.world, "r", Vector2(464, 284))
		var focus: RefCounted = Focus.new()
		focus.bind(source.world, "r", source)
		focus.move(1, layers.contacts)
		var output: Dictionary = focus.project(layers.contacts, layers.chart)
		_check(output.index == 0 and output.total == 1 and not output.previous_enabled and not output.next_enabled, "single record both boundaries")
		_check(output.text.contains(fixture[2]) and output.marker.contact.span_m == fixture[3], "original tangent/tiny positive span preserved")
		_check(output.marker.contact.start_clipped == fixture[4] and output.marker.contact.end_clipped == fixture[5], "both clipping flags preserved")
		if fixture[1] < 1.0:
			_check(output.marker.contact.from == output.marker.contact.to and output.marker.contact.point_symbol and output.marker.contact.span_m > 0.0, "positive span with coincident pixel endpoints remains penetrating point")
		focus.move(-1, layers.contacts)
		_check(focus.project(layers.contacts, layers.chart).identity == _identity(1, 0), "single record does not wrap")
	for fixture: Array in [[[], [Vector2(10, 0)], ["r"], "无公开礁圈"], [[_reef(Vector2(0, 10), 1.0)], [Vector2(10, 0)], ["r"], "无接触"], [[_reef(Vector2.ZERO, 2.0)], [Vector2.ZERO], ["r"], "无接触"], [[], [Vector2(10, 0)], [], "无公开候选"]]:
		var source: Dictionary = _source(fixture[0], fixture[1], fixture[2])
		var layers: Dictionary = Contacts.project_layers(source, source.world, "r", Vector2(464, 284))
		var focus: RefCounted = Focus.new()
		focus.bind(source.world, "r", source)
		focus.move(-1, layers.contacts)
		focus.move(1, layers.contacts)
		var output: Dictionary = focus.project(layers.contacts, layers.chart)
		_check(output.identity.is_empty() and output.marker.is_empty() and output.total == 0, "empty selection has no fabricated identity")
		_check(not output.previous_enabled and not output.next_enabled and not output.clear_enabled and output.text.contains(fixture[3]), "distinct empty state buttons/text")
	var source: Dictionary = _source([_reef(Vector2(5, 0), 2.0)], [Vector2(10, 0), Vector2(20, 0)], ["r", "last"])
	for corruption: String in ["last_step", "nan", "inf", "source_type"]:
		var broken: Dictionary = source.duplicate(true)
		match corruption:
			"last_step":
				broken.rows[1].steps[1].distance_m = 9.0
			"nan": broken.rows[1].steps[0].reference_start_m = NAN
			"inf": broken.rows[1].contacts[0].span_m = INF
			"source_type": broken.rows = "bad"
		var layers: Dictionary = Contacts.project_layers(broken, source.world, "r", Vector2(464, 284))
		var focus: RefCounted = Focus.new()
		focus.bind(source.world, "r", broken)
		focus.move(1, layers.contacts)
		var output: Dictionary = focus.project(layers.contacts, layers.chart)
		_check(layers.chart.available and not layers.contacts.available and layers.contacts.reason == "source", "Stage84 rejection precedence and independent base " + corruption)
		_check(not output.available and output.marker.is_empty() and output.identity.is_empty() and focus.state().binding.is_empty(), "invalid full source clears focus " + corruption)

func _native() -> void:
	var source: Dictionary = _source([_reef(Vector2(5, 0), 2.0), _reef(Vector2(5, 2), 2.0)])
	var surface: Control = View.new()
	surface.size = Vector2(464, 284)
	root.add_child(surface)
	surface.configure(source.world, "r", source)
	var projected: Array = []
	var focused: Array = []
	surface.projected.connect(func(payload: Dictionary) -> void: projected.append(payload))
	surface.focus_changed.connect(func(payload: Dictionary) -> void: focused.append(payload))
	var inputs: PackedByteArray = var_to_bytes([source, surface.get("_source"), surface.get("_contact_source"), surface.get("_payload"), surface.get("_contacts_payload")])
	surface.move_contact_focus(1)
	_check(projected.is_empty() and focused.size() == 1, "focus action emits no original projection signal")
	_check(focused[0].identity == _identity(1, 0), "native selected actual first contact")
	focused[0].marker.contact.name = "signal mutation"
	focused[0].marker.reef.hazard_index = 99
	focused[0].identity.number = 99
	_check(surface.get("_focus_payload").identity == _identity(1, 0) and surface.get("_focus_payload").marker.contact.name == "重名 Ω\n[b]礁[/b]", "new signal deeply owns marker/identity")
	_check(inputs == var_to_bytes([source, surface.get("_source"), surface.get("_contact_source"), surface.get("_payload"), surface.get("_contacts_payload")]), "button changes no input or prior payload bytes")
	surface.call("_reproject")
	_check(projected.size() == 1 and surface.get("_focus_payload").identity == _identity(1, 0), "one original signal per reprojection retains identity")
	projected[0].reefs.clear()
	_check(surface.get("_payload").reefs.size() == 2, "original projected deep ownership retained")
	var resized_count: int = projected.size()
	surface.size = Vector2(960, 480)
	await process_frame
	_check(projected.size() == resized_count + 1, "one base projection signal on resize")
	_check(surface.get("_focus_payload").marker.contact.from == Vector2(460.2, 230.1), "hand-calculated resized contact start including off-axis reef bounds")
	var saved: Dictionary = surface.contact_focus_state()
	var rebuilding: Control = View.new()
	root.add_child(rebuilding)
	rebuilding.configure(source.world, "r", source)
	rebuilding.restore_contact_focus(saved)
	_check(rebuilding.contact_focus_state().identity == _identity(1, 0) and rebuilding.get("_focus_payload").marker.is_empty(), "zero-size rebuild retains identity without stale pixels")
	rebuilding.size = Vector2(464, 284)
	await process_frame
	_check(rebuilding.get("_focus_payload").identity == _identity(1, 0) and rebuilding.get("_focus_payload").marker.contact.from == Vector2(222, 137), "layout restores marker only from new verified projection")
	var broken: Dictionary = source.duplicate(true)
	broken.rows[0].steps[0].contacts[0].span_m = INF
	rebuilding.configure(source.world, "r", broken)
	rebuilding.restore_contact_focus(saved)
	_check(rebuilding.get("_payload").available and not rebuilding.get("_contacts_payload").available, "restoring cannot bypass Stage84 raw validation")
	_check(rebuilding.contact_focus_state().binding.is_empty() and rebuilding.get("_focus_payload").marker.is_empty(), "bad source clears saved binding/identity during transfer")
	rebuilding.free()
	surface.clear_contact_focus()
	_check(surface.get("_focus_payload").marker.is_empty() and surface.contact_focus_state().identity.is_empty(), "native clear removes overlay and identity")
	_check(projected.size() == resized_count + 1, "native clear does not emit projection")
	surface.move_contact_focus(-1)
	_check(surface.get("_focus_payload").identity == _identity(1, 1) and surface.get("_focus_payload").marker.contact.relation == "tangent", "tangent remains native diamond record")
	surface.clear()
	_check(surface.get("_focus_payload").is_empty() and surface.contact_focus_state().binding.is_empty(), "surface clear fully empties private focus")
	surface.configure(source.world, "r", source)
	surface.move_contact_focus(1)
	root.remove_child(surface)
	_check(surface.get("_focus_payload").is_empty() and surface.contact_focus_state().binding.is_empty(), "node exit synchronously clears all focus")
	surface.free()
