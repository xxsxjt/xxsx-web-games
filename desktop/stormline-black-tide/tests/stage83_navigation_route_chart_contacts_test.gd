extends SceneTree
## Independent analytic interval and pixel expectations; no old suite execution.
const Contacts = preload("res://src/navigation_route_chart_contacts.gd")
const Chart = preload("res://src/navigation_route_chart.gd")
const Comparison = preload("res://src/navigation_route_comparison.gd")
const Preview = preload("res://src/navigation_route_preview.gd")
var checks: int = 0
var failures: int = 0

func _init() -> void:
	_analytic()
	_pixels()
	_invalid()
	_ownership()
	_stabilization()
	print("PASS stage83_navigation_route_chart_contacts checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL stage83 rules: " + note)

func _near(value: float, expected: float, note: String) -> void:
	_check(absf(value - expected) < 0.00002, note)

func _reef(at: Vector2, radius: float) -> Dictionary:
	return {"kind": "reef", "name": "重名 Ω\n[b]礁[/b]", "position": at, "radius": radius, "secret": [1]}

func _public(hazards: Variant = []) -> Dictionary:
	return {"position": Vector2.ZERO, "time": 12.0, "hazards": hazards, "secret": [2]}

func _route(id: String, points: Array) -> Dictionary:
	var result: Array = []
	for point: Variant in points:
		result.append({"label": "同名点 Ω\n[b]海[/b]", "position": point, "secret": [3]})
	return {"id": id, "label": "同名航线", "points": result}

func _comparison(public: Dictionary, routes: Array) -> Dictionary:
	return Comparison.project(public, {"route_id": "r", "routes": routes})

func _source(public: Dictionary, points: Array = [Vector2(10, 0)]) -> Dictionary:
	return Contacts.compose(public, _comparison(public, [_route("r", points)]))

func _frame(source: Dictionary, size: Vector2 = Vector2(464, 284), id: String = "r") -> Dictionary:
	return Contacts.project(source, source.get("world", {}), id, size)

func _rejected(value: Dictionary, note: String) -> void:
	_check(not value.available and value.get("contacts", []).is_empty() and value.get("rows", []).is_empty(), "atomic rejection " + note)

func _analytic() -> void:
	var source: Dictionary = _source(_public([_reef(Vector2(5, 0), 2.0), _reef(Vector2(5, 2), 2.0)]))
	var records: Array = source.rows[0].contacts
	_check(records.size() == 2, "analytic crossing and tangent retained")
	var crossing: Dictionary = records[0]
	_check(crossing.route_id == "r" and crossing.number == 1 and crossing.hazard_index == 0 and crossing.relation == "penetrating", "identity and relation")
	for pair: Array in [[crossing.start_m, 3.0], [crossing.end_m, 7.0], [crossing.span_m, 4.0], [crossing.clearance_m, -2.0], [crossing.reference_start_m, 3.0], [crossing.reference_end_m, 7.0]]:
		_near(pair[0], pair[1], "independent [3,7] length4 clearance-2")
	_check(not crossing.start_clipped and not crossing.end_clipped, "ordinary boundary crossings")
	_check(records[1].relation == "tangent" and records[1].start_m == 5.0 and records[1].end_m == 5.0 and records[1].span_m == 0.0, "analytic tangent at5")
	for fixture: Array in [[Vector2.ZERO, 2.0, 0.0, 2.0, true, false], [Vector2(10, 0), 2.0, 8.0, 10.0, false, true], [Vector2(5, 0), 20.0, 0.0, 10.0, true, true]]:
		source = _source(_public([_reef(fixture[0], fixture[1])]))
		var c: Dictionary = source.rows[0].contacts[0]
		_near(c.start_m, fixture[2], "clipped analytic start")
		_near(c.end_m, fixture[3], "clipped analytic end")
		_check(c.start_clipped == fixture[4] and c.end_clipped == fixture[5], "strict interior clipping flags")
		_check(_frame(source).text.contains("非实际穿越边界"), "clipping text is not a boundary crossing")
	source = _source(_public([{"kind": "current"}, _reef(Vector2(5, 0), 2.0), {"kind": "other"}, _reef(Vector2(5, 0), 2.0)]), [Vector2.ZERO, Vector2(5, 0), Vector2(10, 0)])
	_check(source.rows[0].steps.size() == 3 and source.rows[0].steps[0].contacts.is_empty(), "zero step retains ordinal")
	records = source.rows[0].contacts
	_check(records.size() == 4, "same reef across two segments, overlapping same-name circles independent")
	for i: int in range(4):
		_check(records[i].number == 2 + i / 2 and records[i].hazard_index == (1 if i % 2 == 0 else 3), "step/start/original-index ordering with gaps")
		_check(records[i].reference_start_m == (3.0 if i < 2 else 5.0) and records[i].reference_end_m == (5.0 if i < 2 else 7.0), "full cumulative origin across zero step")
	_check(records[0].end_clipped and records[2].start_clipped, "shared joint records kept separately")
	for radius: float in [0.0, 1.0e-20]:
		source = _source(_public([_reef(Vector2(5, 0), radius)]))
		var c: Dictionary = source.rows[0].contacts[0]
		_check(c.relation == ("tangent" if radius == 0.0 else "penetrating"), "positive tiny span never reclassified by rounded endpoints")
		_check(c.span_m == radius * 2.0 and c.start_m == c.end_m, "original positive span survives endpoint coincidence")
		_check(_frame(source).contacts[0].point_symbol, "tiny interval explicitly drawn as point")
	var public: Dictionary = _public([_reef(Vector2(5, 0), 2.0)])
	var route: Dictionary = _route("r", [Vector2(10, 0), Vector2(10, 10)])
	var comparison: Dictionary = _comparison(public, [route])
	source = Contacts.compose(public, comparison)
	var remaining: Dictionary = Preview.project(public, {"routes": [route], "route_id": "r", "index": 1, "active": true, "point": Vector2(10, 10)})
	_check(source.rows[0].contacts.size() == 1 and source.world.rows[0].distance_m == 20.0 and remaining.total_m != 20.0, "complete candidate differs from manual remaining itinerary")
	for id: String in ["", "r"]:
		comparison = Comparison.project(public, {"route_id": id, "routes": [route]})
		_check(Contacts.compose(public, comparison).rows[0].contacts.size() == 1, "completed/cleared navigation does not remove complete candidate")
	for hazards: Array in [[], [_reef(Vector2(5, 10), 1.0)]]:
		source = _source(_public(hazards))
		_check(_frame(source).state == ("no_reefs" if hazards.is_empty() else "no_contact"), "legal no-reefs and no-contact differ")
		_check(not _frame(source).text.contains("保证安全"), "no safety guarantee")
	source = _source(_public(), [Vector2.ZERO])
	_check(_frame(source).text.contains("零长步骤"), "zero length has distinct detail")
	var routes: Array = []
	for i: int in range(12):
		var points: Array = []
		for j: int in range(1 + i % 3):
			points.append(Vector2(10 + j, 0))
		routes.append(_route("r%d" % i, points))
	source = Contacts.compose(public, _comparison(public, routes))
	_check(source.available and source.rows.size() == 12, "twelve candidates complete list")
	for i: int in range(12):
		_check(_frame(source, Vector2(464, 284), "r%d" % i).available and source.rows[i].steps.size() == 1 + i % 3, "all original one-to-three steps")
	var empty: Dictionary = Contacts.compose(public, _comparison(public, []))
	_check(empty.available and empty.state == "empty" and _frame(empty).reason == "empty", "legal empty differs from unavailable")

func _pixels() -> void:
	var source: Dictionary = _source(_public([_reef(Vector2(5, 0), 2.0), _reef(Vector2(5, 2), 2.0)]))
	for size: Vector2 in [Vector2(464, 284), Vector2(960, 360), Vector2(1280, 360), Vector2(960, 480), Vector2(1440, 900)]:
		var frame: Dictionary = _frame(source, size)
		_check(frame.available and frame.contacts.size() == 2, "contact resize available")
		# Independent bounds center (5,1), minimum40 both axes and margins64/84.
		var scale: float = minf((size.x - 64.0) / 40.0, (size.y - 84.0) / 40.0)
		_near(frame.contacts[0].from.x, size.x * 0.5 - 2.0 * scale, "actual crossing start same base scale")
		_near(frame.contacts[0].to.x, size.x * 0.5 + 2.0 * scale, "actual crossing end same base scale")
		_near(frame.contacts[0].from.y, size.y * 0.5 - scale, "actual reference segment Y")
		_near(frame.contacts[1].from.x, size.x * 0.5, "tangent actual X")
		_check(frame.contacts[1].from == frame.contacts[1].to and frame.contacts[1].point_symbol, "tangent point symbol")
		_check(not frame.contacts[0].point_symbol, "ordinary positive interval line")
	source = _source(_public([_reef(Vector2(0, -5), 2.0)]), [Vector2(0, -10)])
	var north: Dictionary = _frame(source)
	_near(north.contacts[0].from.y, 152.0, "north interval start analytic Y")
	_near(north.contacts[0].to.y, 132.0, "north is negative pixel Y")
	_near(north.contacts[0].from.x, 232.0, "north no east displacement")
	for size: Vector2 in [Vector2.ZERO, Vector2(95, 300), Vector2(400, 115), Vector2(INF, 300)]:
		_rejected(_frame(source, size), "invalid layout clears entire layer")

func _invalid() -> void:
	var public: Dictionary = _public([_reef(Vector2(5, 0), 2.0)])
	var good: Dictionary = _comparison(public, [_route("r", [Vector2(10, 0)]), _route("last", [Vector2.ONE])])
	for field: String in ["route_id", "route_label", "current", "distance_available", "points"]:
		for bad: Variant in [null, 1, ""]:
			var comparison: Dictionary = good.duplicate(true)
			comparison.rows[1][field] = bad
			_rejected(Contacts.compose(public, comparison), "bad final row " + field)
	for value: Variant in [null, Vector2(NAN, 0), Vector2(INF, 0), [0, 0], true]:
		var comparison: Dictionary = good.duplicate(true)
		comparison.rows[1].points[0].position = value
		_rejected(Contacts.compose(public, comparison), "bad final point")
	for value: Variant in [null, NAN, INF, true, "12", 13.0]:
		var comparison: Dictionary = good.duplicate(true)
		comparison.time = value
		_rejected(Contacts.compose(public, comparison), "comparison time mismatch")
	var duplicate: Dictionary = good.duplicate(true)
	duplicate.rows[1].route_id = "r"
	_rejected(Contacts.compose(public, duplicate), "duplicate IDs")
	for count: int in [0, 4]:
		var comparison: Dictionary = good.duplicate(true)
		comparison.rows[1].points = []
		for i: int in range(count):
			comparison.rows[1].points.append({"label": "p", "position": Vector2.ONE})
		_rejected(Contacts.compose(public, comparison), "final point count")
	for bad: Variant in [null, [null], [{"kind": 2}], [_reef(Vector2(NAN, 0), 1.0)], [_reef(Vector2.ZERO, INF)], [_reef(Vector2.ZERO, -1.0)]]:
		var broken: Dictionary = public.duplicate(true)
		broken.hazards = bad
		_rejected(Contacts.compose(broken, good), "bad hazards no partial contact plot")
	for field: String in ["position", "time"]:
		var broken: Dictionary = public.duplicate(true)
		broken[field] = true
		_rejected(Contacts.compose(broken, good), "strict snapshot " + field)
	var unavailable: Dictionary = good.duplicate(true)
	unavailable.rows[1].distance_available = false
	unavailable.rows[1].distance_m = null
	var source: Dictionary = Contacts.compose(public, unavailable)
	_check(_frame(source).available and not _frame(source, Vector2(464, 284), "last").available, "distance-unavailable row stays unavailable without erasing good row")
	_check(source.world.rows[1].distance_m == null, "no invented zero distance")
	source = Contacts.compose(public, good)
	_rejected(_frame(source, Vector2(464, 284), "gone"), "identity no fallback")
	for field: String in ["time", "position", "rows"]:
		var world: Dictionary = source.world.duplicate(true)
		match field:
			"time": world.time += 1.0
			"position": world.position += Vector2.ONE
			"rows": world.rows[0].points[0].position += Vector2.ONE
		_check(Chart.project(world, "r", Vector2(464, 284)).available, "base chart independent on contact mismatch")
		_rejected(Contacts.project(source, world, "r", Vector2(464, 284)), "source binding " + field)
	for field: String in Contacts.FIELDS:
		var broken: Dictionary = source.duplicate(true)
		broken.rows[0].steps[0].contacts[0][field] = null
		_rejected(_frame(broken), "cache strict contact field " + field)
	var overflow: Dictionary = _source(_public([_reef(Vector2(5, 0), 1.0e308)]))
	_rejected(_frame(overflow), "interval arithmetic overflow")
	overflow = _source(_public(), [Vector2(3.0e38, 0), Vector2(-3.0e38, 0)])
	_rejected(_frame(overflow), "finite-coordinate segment overflow")

func _ownership() -> void:
	var public: Dictionary = _public([_reef(Vector2(5, 0), 2.0)])
	var comparison: Dictionary = _comparison(public, [_route("r", [Vector2(10, 0)])])
	var before: PackedByteArray = var_to_bytes([public, comparison])
	var source: Dictionary = Contacts.compose(public, comparison)
	var frozen: PackedByteArray = var_to_bytes(source)
	var frame: Dictionary = _frame(source)
	_check(source == Contacts.compose(public, comparison) and frame == _frame(source), "deterministic full source and pixels")
	_check(var_to_bytes([public, comparison]) == before and var_to_bytes(source) == frozen, "pure inputs not mutated")
	_check(not str(source).contains("secret") and source.rows[0].contacts[0].keys().size() == 13, "explicit contact/public whitelist")
	frame.contacts[0].name = "changed"
	_check(var_to_bytes(source) == frozen, "projected contact deep owns nested record")
	source.rows[0].steps[0].contacts[0].name = "changed"
	_check(source.rows[0].contacts[0].name != "changed", "flat and per-step records independently owned")
	source.world.rows[0].points[0].label = "changed"
	_check(var_to_bytes([public, comparison]) == before, "all nested source outputs own inputs")
	source = Contacts.compose(public, comparison)
	public.hazards[0].name = "changed"
	comparison.rows[0].points[0].position = Vector2.ZERO
	_check(var_to_bytes(source) == frozen, "later input mutations cannot change cache")


func _stage84_sync_contacts(row: Dictionary) -> void:
	row.contacts = []
	for step: Dictionary in row.steps:
		for contact: Dictionary in step.contacts:
			contact.reference_start_m = step.reference_start_m + contact.start_m
			contact.reference_end_m = step.reference_start_m + contact.end_m
			row.contacts.append(contact.duplicate(true))


func _stabilization() -> void:
	var public: Dictionary = _public([_reef(Vector2(0, -5), 2.0), _reef(Vector2(0, -15), 2.0)])
	var routes: Array = [_route("r", [Vector2(0, -10), Vector2(0, -20)]), _route("last", [Vector2(0, -10), Vector2(0, -20)])]
	var source: Dictionary = Contacts.compose(public, _comparison(public, routes))
	var frozen: PackedByteArray = var_to_bytes(source)
	for id: String in ["r", "last"]:
		var frame: Dictionary = Contacts.project_layers(source, source.world, id, Vector2(464, 284))
		_check(frame.chart.available and frame.contacts.available and frame.contacts.contacts.size() == 2, "stage84 legal same-shape distinct candidates")
		for step: Dictionary in source.rows[0].steps:
			_near(step.distance_m, 10.0, "stage84 independent two ten-meter steps")
		for size: Vector2 in [Vector2(464, 284), Vector2(960, 360), Vector2(960, 480)]:
			frame = Contacts.project_layers(source, source.world, id, size)
			var scale: float = minf((size.x - 64.0) / 40.0, (size.y - 84.0) / 40.0)
			_near(frame.chart.scale_px_per_m, scale, "stage84 independent shared north scale")
			_near(frame.chart.ship.y, size.y * 0.5 + 10.0 * scale, "stage84 ship south of center")
			_near(frame.chart.points[1].y, size.y * 0.5 - 10.0 * scale, "stage84 twenty meters north")
			_near(frame.chart.reefs[0].radius_px, 2.0 * scale, "stage84 reef uses same meter scale")
			for i: int in range(2):
				var contact: Dictionary = frame.contacts.contacts[i]
				_near(contact.from.x, size.x * 0.5, "stage84 north has no east displacement")
				_near(contact.from.y, size.y * 0.5 + (7.0 - 10.0 * i) * scale, "stage84 independent north entry")
				_near(contact.to.y, size.y * 0.5 + (3.0 - 10.0 * i) * scale, "stage84 independent north exit")
				_near(contact.reference_start_m, 3.0 + 10.0 * i, "stage84 independent cumulative entry")
				_check(contact.number == i + 1 and contact.hazard_index == i and contact.relation == "penetrating", "stage84 original identity and order")
	for index: int in [0, 1]:
		var broken: Dictionary = source.duplicate(true)
		var row: Dictionary = broken.rows[index]
		row.steps[0].distance_m = 9.0
		row.steps[0].reference_end_m = 9.0
		row.steps[1].distance_m = 11.0
		row.steps[1].reference_start_m = 9.0
		_stage84_sync_contacts(row)
		_check(row.steps[1].reference_end_m == 20.0 and broken.world.rows[index].distance_m == 20.0 and row.contacts[1] == row.steps[1].contacts[0], "stage84 forged 9+11 preserves total20 and synchronized copies")
		var frame: Dictionary = Contacts.project_layers(broken, source.world, "r", Vector2(464, 284))
		_check(frame.chart.available and not frame.contacts.available and frame.contacts.reason == "source" and frame.contacts.contacts.is_empty(), "stage84 reject compensated lengths even in unselected last candidate")
		_rejected(_frame(broken), "stage84 standalone also rejects compensated lengths")
	for field: String in ["distance_m", "reference_start_m", "reference_end_m"]:
		for value: Variant in [true, "10", null, NAN, INF, -1.0]:
			var broken: Dictionary = source.duplicate(true)
			broken.rows[1].steps[1][field] = value
			var frame: Dictionary = Contacts.project_layers(broken, source.world, "r", Vector2(464, 284))
			_check(frame.chart.available and frame.contacts.reason == "source" and frame.contacts.contacts.is_empty(), "stage84 strict final step numeric " + field)
	for field: String in ["start_m", "end_m", "span_m", "reference_start_m", "reference_end_m", "clearance_m", "number", "hazard_index"]:
		for value: Variant in [true, "1", NAN, INF]:
			var broken: Dictionary = source.duplicate(true)
			broken.rows[1].steps[1].contacts[0][field] = value
			broken.rows[1].contacts[1][field] = value
			_rejected(_frame(broken), "stage84 strict synchronized final contact " + field)
	var mismatch: Dictionary = source.duplicate(true)
	mismatch.rows[1].contacts[1].span_m = 3.0
	_rejected(_frame(mismatch), "stage84 final flat copy mismatch")
	mismatch = source.duplicate(true)
	mismatch.rows[1].steps[1].number = 2.0
	_rejected(_frame(mismatch), "stage84 ordinal remains strict int")
	mismatch = source.duplicate(true)
	mismatch.rows[0].steps[0].contacts.append(mismatch.rows[0].steps[0].contacts[0].duplicate(true))
	_stage84_sync_contacts(mismatch.rows[0])
	_rejected(_frame(mismatch), "stage84 duplicate hazard sorting rejected with matching flat list")
	for field: String in ["time", "position", "rows", "reefs"]:
		var world: Dictionary = source.world.duplicate(true)
		match field:
			"time": world.time += 1.0
			"position": world.position = Vector2(1, 0)
			"rows": world.rows[1].route_id = "different"
			"reefs": world.reefs[1].radius = 3.0
		var frame: Dictionary = Contacts.project_layers(source, world, "r", Vector2(464, 284))
		_check(frame.chart.available and frame.contacts.reason == "source", "stage84 combined rejects cross-source " + field)
	var zero: Dictionary = _source(public, [Vector2.ZERO, Vector2(0, -10), Vector2(0, -20)])
	var zero_frame: Dictionary = Contacts.project_layers(zero, zero.world, "r", Vector2(464, 284))
	_check(zero_frame.contacts.available and zero_frame.contacts.contacts[0].number == 2 and zero.rows[0].steps[0].distance_m == 0.0, "stage84 zero step keeps original ordinals")
	var tiny: Dictionary = _source(_public([_reef(Vector2(0, -5), 1.0e-20)]), [Vector2(0, -10)])
	var tiny_frame: Dictionary = Contacts.project_layers(tiny, tiny.world, "r", Vector2(464, 284))
	var tiny_contact: Dictionary = tiny_frame.contacts.contacts[0]
	_check(tiny_frame.contacts.available and tiny_contact.span_m == 2.0e-20 and tiny_contact.start_m == tiny_contact.end_m and tiny_contact.relation == "penetrating" and tiny_contact.point_symbol, "stage84 rounded coincident endpoints preserve positive original span")
	_check(Contacts.project_layers({}, source.world, "gone", Vector2.ZERO).contacts.reason == "source", "stage84 source reason precedes identity and layout")
	_check(Contacts.project_layers(source, source.world, "gone", Vector2.ZERO).contacts.reason == "identity", "stage84 identity reason precedes layout")
	_check(Contacts.project_layers(source, source.world, "r", Vector2.ZERO).contacts.reason == "projection", "stage84 original contact projection reason")
	var empty: Dictionary = Contacts.compose(public, _comparison(public, []))
	_check(Contacts.project_layers(empty, empty.world, "gone", Vector2.ZERO).contacts.reason == "empty", "stage84 empty reason precedes identity")
	var comparison: Dictionary = _comparison(public, routes)
	comparison.rows[1].distance_available = false
	comparison.rows[1].distance_m = null
	var unavailable: Dictionary = Contacts.compose(public, comparison)
	_check(Contacts.project_layers(unavailable, unavailable.world, "last", Vector2.ZERO).contacts.reason == "distance", "stage84 unavailable distance precedes layout")
	var owned: Dictionary = Contacts.project_layers(source, source.world, "r", Vector2(464, 284))
	_check(var_to_bytes(source) == frozen, "stage84 combined projection does not mutate sources")
	owned.chart.markers[0].numbers.append(99)
	owned.chart.lines[0].from = Vector2.ZERO
	owned.contacts.contacts[0].name = "mutated"
	_check(var_to_bytes(source) == frozen, "stage84 both output layers deeply own inputs")
	var fresh: Dictionary = Contacts.project_layers(source, source.world, "r", Vector2(464, 284))
	_check(fresh.chart.markers[0].numbers == [1] and fresh.contacts.contacts[0].name != "mutated", "stage84 no projection cache across calls")
