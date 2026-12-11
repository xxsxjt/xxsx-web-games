extends SceneTree
## Independent analytic fixtures, no inherited suite or geometry-derived oracle.
const Passages = preload("res://src/navigation_reef_passages.gd")
const Preview = preload("res://src/navigation_route_preview.gd")
const Clearance = preload("res://src/navigation_clearance.gd")
var checks: int = 0
var failures: int = 0


func _init() -> void:
	call_deferred("_run")


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL stage79 rules: " + note)


func _near(a: float, b: float) -> bool:
	return absf(a - b) <= 1e-9 * maxf(1.0, absf(b))


func _public(reefs: Variant = [], origin: Vector2 = Vector2.ZERO) -> Dictionary:
	return {"position": origin, "time": 12.375, "hazards": reefs}


func _preview(public: Dictionary, points: Array = [Vector2(10, 0)], index: int = 0) -> Dictionary:
	var labeled: Array = []
	for i: int in range(points.size()):
		labeled.append({"label": "点%d" % (i + 1), "position": points[i]})
	return Preview.project(public, {"routes": [{"id": "route", "label": "航线Ω[b]原文[/b]\n次行", "points": labeled}],
		"route_id": "route", "index": index, "active": index < points.size(), "point": points[index] if index < points.size() else null})


func _reef(center: Vector2, radius: float) -> Dictionary:
	return {"name": "同名Ω[b]原文[/b]", "position": center, "radius": radius}


func _transform(point: Vector2, turns: int, shift: Vector2) -> Vector2:
	var rotated: Vector2 = point
	for i: int in range(turns):
		rotated = Vector2(-rotated.y, rotated.x)
	return rotated + shift


func _bad(public: Variant, preview: Variant, note: String) -> void:
	var result: Dictionary = Passages.project(public, preview)
	_check(result.state == "unavailable" and not result.available, note + " rejected")
	_check(result.steps.is_empty() and result.contacts.is_empty() and not result.has("reference_total_m"), note + " no partial intervals/total")
	_check(result.text.contains("不可用"), note + " explicit unavailable")


func _run() -> void:
	_analytic()
	_routes()
	_precision()
	_rejection()
	_ownership()
	_stage80_stability()
	print("PASS stage79_navigation_reef_passages checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _analytic() -> void:
	# center, radius, interval, signed clearance, relation, clipping at ship/target.
	var cases: Array = [
		[Vector2(5, 0), 2.0, 3.0, 7.0, -2.0, "penetrating", false, false],
		[Vector2(5, 2), 2.0, 5.0, 5.0, 0.0, "tangent", false, false],
		[Vector2(0, 0), 2.0, 0.0, 2.0, -2.0, "penetrating", true, false],
		[Vector2(10, 0), 2.0, 8.0, 10.0, -2.0, "penetrating", false, true],
		[Vector2(5, 0), 8.0, 0.0, 10.0, -8.0, "penetrating", true, true],
		[Vector2(-2, 0), 2.0, 0.0, 0.0, 0.0, "tangent", false, false],
		[Vector2(12, 0), 2.0, 10.0, 10.0, 0.0, "tangent", false, false],
		[Vector2(5, 0), 0.0, 5.0, 5.0, 0.0, "tangent", false, false],
		[Vector2(-1, 0), 2.0, 0.0, 1.0, -1.0, "penetrating", true, false],
		[Vector2(11, 0), 2.0, 9.0, 10.0, -1.0, "penetrating", false, true],
		[Vector2(2, 0), 2.0, 0.0, 4.0, -2.0, "penetrating", false, false],
		[Vector2(8, 0), 2.0, 6.0, 10.0, -2.0, "penetrating", false, false]]
	for fixture: Array in cases:
		for reverse: bool in [false, true]:
			for turns: int in range(4):
				for shift: Vector2 in [Vector2.ZERO, Vector2(100, -240)]:
					var start: Vector2 = _transform(Vector2(10, 0) if reverse else Vector2.ZERO, turns, shift)
					var target: Vector2 = _transform(Vector2.ZERO if reverse else Vector2(10, 0), turns, shift)
					var public: Dictionary = _public([_reef(_transform(fixture[0], turns, shift), fixture[1])], start)
					var report: Dictionary = Passages.project(public, _preview(public, [target]))
					_check(report.available and report.contacts.size() == 1, "analytic contact, reverse/translation/orthogonal rotation")
					if not report.available or report.contacts.size() != 1:
						continue
					var contact: Dictionary = report.contacts[0]
					var expected_start: float = 10.0 - float(fixture[3]) if reverse else float(fixture[2])
					var expected_end: float = 10.0 - float(fixture[2]) if reverse else float(fixture[3])
					_check(_near(contact.start_m, expected_start) and _near(contact.end_m, expected_end), "independently solved clipped interval")
					_check(_near(contact.reference_start_m, expected_start) and _near(contact.reference_end_m, expected_end), "ship-relative cumulative origin")
					_check(_near(contact.clearance_m, fixture[4]) and contact.relation == fixture[5], "unrounded geometric classification")
					_check(contact.start_clipped == fixture[7 if reverse else 6] and contact.end_clipped == fixture[6 if reverse else 7], "inside endpoints explicitly clipped")
					_check(_near(contact.span_m, expected_end - expected_start) and contact.hazard_index == 0 and contact.number == 1, "individual span and original identifiers")
					_check(report.text.contains("非真实穿越边界") == (bool(fixture[6]) or bool(fixture[7])), "clipped wording never claims crossing boundary")
	# 6/8/10 diagonal, midpoint 3/4/5, radius 2 gives [3,7].
	var diagonal: Dictionary = _public([_reef(Vector2(3, 4), 2.0)])
	var report: Dictionary = Passages.project(diagonal, _preview(diagonal, [Vector2(6, 8)]))
	_check(report.available and _near(report.contacts[0].start_m, 3.0) and _near(report.contacts[0].end_m, 7.0), "independent 3/4/5 diagonal chord")
	for center: Vector2 in [Vector2(15, 0), Vector2(-5, 0), Vector2(5, 3)]:
		var public: Dictionary = _public([_reef(center, 2.0)])
		var separated: Dictionary = Passages.project(public, _preview(public))
		_check(separated.available and separated.contacts.is_empty() and separated.steps[0].state == "no_contact", "finite segment rejects outside-line intersections and separated circle")
		_check(separated.text.contains("无接触") and not separated.text.contains("安全结论"), "no contact is an observation")


func _routes() -> void:
	var public: Dictionary = _public([{"kind": "storm"}, _reef(Vector2(8, 0), 1.0), _reef(Vector2(5, 0), 2.0),
		_reef(Vector2(5, 0), 2.0), {"position": Vector2(2, 0)}, _reef(Vector2(6, 0), 3.0)])
	var report: Dictionary = Passages.project(public, _preview(public, [Vector2(10, 0), Vector2.ZERO, Vector2(10, 0)]))
	_check(report.available and report.steps.size() == 3 and report.contacts.size() == 15, "same reefs repeated per step, overlap and names not merged")
	var indices: Array = [[4, 2, 3, 5, 1], [1, 5, 2, 3, 4], [4, 2, 3, 5, 1]]
	var starts: Array = [[2.0, 3.0, 3.0, 3.0, 7.0], [1.0, 1.0, 3.0, 3.0, 8.0], [2.0, 3.0, 3.0, 3.0, 7.0]]
	for i: int in range(3):
		_check(report.steps[i].number == i + 1 and report.steps[i].contacts.size() == 5, "manual step grouping")
		for j: int in range(5):
			var contact: Dictionary = report.steps[i].contacts[j]
			_check(contact.hazard_index == indices[i][j] and contact.start_m == starts[i][j], "entry distance then original mixed-hazard tie index")
			_check(contact.reference_start_m == 10.0 * i + float(starts[i][j]) and contact.number == i + 1, "cumulative preceding legs, original step numbers")
	_check(report.steps[0].contacts[0].name == "公开礁" and report.steps[0].contacts[0].relation == "tangent", "default kind/name/radius retained")
	for count: int in range(1, 4):
		var points: Array = [Vector2(10, 0), Vector2.ZERO, Vector2(10, 0)].slice(0, count)
		for index: int in range(count + 1):
			var preview: Dictionary = _preview(public, points, index)
			var result: Dictionary = Passages.project(public, preview)
			_check(result.route_id == "route" and result.count == count and result.index == index, "all legal indices preserve identity including finished merge fix")
			if index == count:
				_check(result.state == "finished" and result.contacts.is_empty() and result.steps.is_empty() and not preview.has("total_m"), "finished no invented remaining steps or total")
				_check(preview.route_label == "航线Ω[b]原文[/b]\n次行" and preview.index == count and preview.count == count, "Stage78 finished metadata overwrite")
			else:
				_check(result.available and result.steps.size() == count - index, "all 1-3 point remaining counts")
	var duplicates: Dictionary = Passages.project(public, _preview(public, [Vector2.ZERO, Vector2.ZERO, Vector2(10, 0)]))
	_check(duplicates.steps.size() == 3 and duplicates.steps[0].state == "coincident" and duplicates.steps[1].state == "coincident", "repeated zero-length manual steps retained")
	_check(duplicates.steps[0].contacts.is_empty() and duplicates.steps[1].contacts.is_empty() and duplicates.contacts.size() == 5, "no zero-segment crossings")
	for hazards: Array in [[], [{"kind": "storm", "position": "ignored", "radius": -1}]]:
		var empty: Dictionary = _public(hazards)
		var result: Dictionary = Passages.project(empty, _preview(empty))
		_check(result.available and result.steps[0].state == "no_reefs" and result.text.contains("无公开礁圈"), "complete publication without reef distinct")
	var unselected: Dictionary = Preview.project(public, {"route_id": "", "active": false, "index": 0})
	_check(Passages.project(public, unselected).state == "unselected", "unselected remains distinct")
	var unavailable: Dictionary = Preview.project(public, {})
	_check(Passages.project(public, unavailable).state == "unavailable", "unavailable remains distinct")


func _precision() -> void:
	for radius: float in [0.0, 1e-17]:
		var public: Dictionary = _public([_reef(Vector2(1, 0), radius)])
		var report: Dictionary = Passages.project(public, _preview(public, [Vector2(49, 0)]))
		var clearance: Dictionary = Clearance.project(public, {"active": true, "point": Vector2(49, 0)})
		_check(clearance.available and clearance.clearance_m == -radius and clearance.relation == ("tangent" if radius == 0.0 else "penetrating"), "49m collinear cancellation fixed without epsilon")
		_check(report.available and report.contacts.size() == 1 and report.contacts[0].relation == clearance.relation, "shared geometry classification")
		if radius > 0.0:
			_check(report.contacts[0].span_m > 0.0 and report.contacts[0].span_m < 0.1 and report.text.contains("<0.1"), "tiny positive chord retained when endpoints round together")
	for offset: float in [1e-17, -1e-17]:
		var center: Vector2 = Vector2(5, offset)
		var actual: float = absf(float(center.y))
		for radius: float in [0.0, actual, 2.0 * actual]:
			var public: Dictionary = _public([_reef(center, radius)])
			var report: Dictionary = Passages.project(public, _preview(public))
			var clearance: Dictionary = Clearance.project(public, {"active": true, "point": Vector2(10, 0)})
			_check(clearance.clearance_m == actual - radius, "binary32 tiny signed clearance exact; no wide tolerance")
			_check(report.available and report.contacts.size() == (0 if radius < actual else 1), "tiny positive separation never collapsed to tangent")
			if radius >= actual:
				_check(report.contacts[0].relation == ("tangent" if radius == actual else "penetrating"), "tiny negative separation remains penetrating")
	var tie: Dictionary = _public([_reef(Vector2(1, 0), 0.0), _reef(Vector2(2, 0), 0.0)])
	_check(Clearance.project(tie, {"active": true, "point": Vector2(49, 0)}).limiting_index == 0, "clearance strict minimum retains original first index")
	_check(Clearance.project(_public([null]), {"active": true, "point": Vector2.ZERO}).reason == "hazard", "legacy hazard validation before coincidence")
	_check(Clearance.project(_public(), {"active": true, "point": Vector2.ZERO}).state == "coincident", "legacy coincidence before no reefs")


func _rejection() -> void:
	var public: Dictionary = _public([_reef(Vector2(5, 0), 2.0)])
	var preview: Dictionary = _preview(public, [Vector2(10, 0), Vector2(10, 10), Vector2.ZERO])
	for value: Variant in [null, [], true, "bad", 1]:
		_bad(public, value, "preview container")
		_bad(value, preview, "public container")
	var invalid: Dictionary = {
		"state": [null, true, 0, "bogus"], "available": [null, 1, "true", false],
		"route_id": [null, true, 0, ""], "route_label": [null, true, 0, ""],
		"index": [null, true, 0.0, -1, 3, 4], "count": [null, true, 3.0, 0, 4],
		"time": [null, true, "12.375", NAN, INF, -INF, 12.376],
		"total_m": [null, true, "40", NAN, INF, -1.0, 1.0], "steps": [null, {}, [], preview.steps.slice(0, 2)]}
	for field: String in invalid:
		var missing: Dictionary = preview.duplicate(true)
		missing.erase(field)
		_bad(public, missing, "missing " + field)
		for value: Variant in invalid[field]:
			var bad: Dictionary = preview.duplicate(true)
			bad[field] = value
			_bad(public, bad, "invalid " + field)
	for field: String in ["time", "position"]:
		for value: Variant in [null, [], true, "0", NAN, INF, Vector2(NAN, 0), Vector2(0, INF)]:
			var bad: Dictionary = public.duplicate(true)
			bad[field] = value
			_bad(bad, preview, "public " + field)
	var fields: Dictionary = {"number": [1.0, true, -1, 9], "label": ["", null, true],
		"origin": [null, Vector2.ONE, Vector2(NAN, 0)], "target": [null, Vector2(INF, 0)],
		"coincident": [null, 0, true], "geometric_reference": [null, 0],
		"distance_m": [null, true, -1.0, NAN, INF, 1.0], "bearing_degrees": [null, true, NAN, INF, -1.0, 360.0]}
	for i: int in range(3):
		for field: String in fields:
			var missing: Dictionary = preview.duplicate(true)
			missing.steps[i].erase(field)
			_bad(public, missing, "missing step " + field)
			for value: Variant in fields[field]:
				var bad: Dictionary = preview.duplicate(true)
				bad.steps[i][field] = value
				_bad(public, bad, "invalid/discontinuous step " + field)
	for hazards: Variant in [null, {}, "bad", [null], [{"kind": false}], [{"name": false, "position": Vector2.ZERO}],
		[{"position": Vector2(NAN, 0)}], [{"position": Vector2.ZERO, "radius": true}],
		[{"position": Vector2.ZERO, "radius": -1.0}], [{"position": Vector2.ZERO, "radius": INF}]]:
		var bad: Dictionary = public.duplicate(true)
		bad.hazards = hazards
		var distance: Dictionary = _preview(bad)
		_check(distance.available and distance.total_m == 10.0, "independent Stage78 distance survives invalid hazards")
		_bad(bad, distance, "hazards complete rejection")
	var later: Dictionary = public.duplicate(true)
	later.hazards.append({"position": Vector2.ZERO, "radius": -1.0})
	_bad(later, preview, "bad reef after valid contact invalidates entire report")
	var overflow: Dictionary = _public([_reef(Vector2(-3e38, 0), 1.0)], Vector2(3e38, 0))
	var distance: Dictionary = _preview(overflow, [Vector2(3e38, 10)])
	_check(distance.available, "independent distance survives reef offset overflow")
	_bad(overflow, distance, "native reef offset overflow")
	var huge: Dictionary = preview.duplicate(true)
	huge.steps[2].target = Vector2(1e30, 0)
	_bad(public, huge, "native segment length overflow never partial")


func _ownership() -> void:
	var public: Dictionary = _public([_reef(Vector2(5, 0), 2.0)])
	var preview: Dictionary = _preview(public, [Vector2(10, 0), Vector2.ZERO])
	var before: PackedByteArray = var_to_bytes([public, preview])
	var result: Dictionary = Passages.project(public, preview)
	_check(var_to_bytes(Passages.project(public, preview)) == var_to_bytes(result), "deterministic repeated projection")
	_check(var_to_bytes([public, preview]) == before, "entire inputs byte immutable")
	for key: String in ["cargo", "targets", "private_contacts", "flow", "wall_clock", "viewport", "model"]:
		var altered: Dictionary = public.duplicate(true)
		altered[key] = {"secret": [Vector2(999, -999)]}
		_check(Passages.project(altered, preview) == result, "ignores nonpublic dependency " + key)
	result.contacts[0].name = "changed"
	_check(result.steps[0].contacts[0].name == "同名Ω[b]原文[/b]", "flat/grouped nested dictionaries independently owned")
	result.steps[0].contacts[0].start_m = 99.0
	result.steps.append({"mutated": []})
	_check(var_to_bytes([public, preview]) == before, "output mutation cannot reach either input")
	var fresh: Dictionary = Passages.project(public, preview)
	_check(fresh.contacts[0].start_m == 3.0 and fresh.steps.size() == 2, "results independently owned")
	public.hazards[0].name = "input changed"
	preview.steps[0].label = "input changed"
	_check(fresh.contacts[0].name == "同名Ω[b]原文[/b]" and fresh.steps[0].label == "点1", "later source edits cannot reach result")
	var empty: Dictionary = Passages.project(null, null)
	empty.steps.append("changed")
	empty.contacts.append("changed")
	_check(Passages.project(null, null).steps.is_empty() and Passages.project(null, null).contacts.is_empty(), "unavailable arrays owned")


## Stage80 additions run once in this existing registered entry (no duplicate suite).
func _stage80_stability() -> void:
	var start_checks: int = checks
	for value: Variant in [null, true, false, "1", [], {}, Vector2.ZERO, Vector2(NAN, 0), Vector2(0, INF), 0, 1, -1, 0.0, -0.0, 1e-300, NAN, INF, -INF, "", "礁Ω\n[b]原文[/b]"]:
		_check(Clearance.is_point(value) == (value is Vector2 and value.is_finite()), "stage80 strict finite Vector2")
		_check(Clearance.is_number(value) == ((value is int or value is float) and is_finite(float(value))), "stage80 strict finite numeric, never bool/string")
		_check(Clearance.is_label(value) == (value is String and not value.is_empty()), "stage80 exact label validation")
	var tiny: Vector2 = Vector2(1e-40, 0)
	var lengths: Array = [
		[Vector2.ZERO, Vector2.ZERO, 0.0], [Vector2.ZERO, Vector2(3, 4), 5.0],
		[Vector2(7, -2), Vector2(10, 2), 5.0], [Vector2.ZERO, tiny, float(tiny.x)],
		[Vector2.ZERO, Vector2(1e30, 0), null], [Vector2(-3e38, 0), Vector2(3e38, 0), null],
		[Vector2(NAN, 0), Vector2.ZERO, null], [Vector2.ZERO, Vector2(0, INF), null]]
	for fixture: Array in lengths:
		for reverse: bool in [false, true]:
			var length_m: float = Clearance.route_length(fixture[1] if reverse else fixture[0], fixture[0] if reverse else fixture[1])
			_check(is_nan(length_m) if fixture[2] == null else length_m == fixture[2], "stage80 shared route length exact axial/3-4-5/zero/tiny/native overflow policy")
	# Full scalar clearance intentionally remains available above native length range.
	_check(Clearance.reef_geometry(Vector2.ZERO, Vector2(1e30, 0), _reef(Vector2(5e29, 3), 2)).clearance_m == 1.0, "stage80 clearance retains distinct legacy native-length boundary")
	var cases: Array = [
		[Vector2(-1, 0), 1.0, 0.0, 0.0, 0.0, "tangent"],
		[Vector2(-1, 0), 2.0, 0.0, 1.0, -1.0, "penetrating"],
		[Vector2(11, 0), 2.0, 9.0, 10.0, -1.0, "penetrating"],
		[Vector2(10, 0), 0.0, 10.0, 10.0, 0.0, "tangent"],
		[Vector2(0, 0), 0.0, 0.0, 0.0, 0.0, "tangent"],
		[Vector2(5, 0), 1e200, 0.0, 10.0, -1e200, "penetrating"]]
	for turns: int in range(4):
		for shift: Vector2 in [Vector2.ZERO, Vector2(32, -64)]:
			for reverse: bool in [false, true]:
				for fixture: Array in cases:
					var origin: Vector2 = _transform(Vector2(10, 0) if reverse else Vector2.ZERO, turns, shift)
					var target: Vector2 = _transform(Vector2.ZERO if reverse else Vector2(10, 0), turns, shift)
					var public: Dictionary = _public([_reef(_transform(fixture[0], turns, shift), fixture[1])], origin)
					var preview: Dictionary = _preview(public, [target])
					var before: PackedByteArray = var_to_bytes([public, preview])
					var geometry: Dictionary = Clearance.reef_geometry(origin, target, public.hazards[0])
					var clearance: Dictionary = Clearance.project(public, {"active": true, "point": target})
					var report: Dictionary = Passages.project(public, preview)
					_check(geometry.keys() == ["available", "length_m", "along_m", "perpendicular_m", "start_distance_m", "end_distance_m", "distance_m", "clearance_m", "relation"], "stage80 geometry field order unchanged")
					_check(report.available and report.contacts.size() == 1, "stage80 endpoint and overflowing-chord fallback available")
					if not report.available or report.contacts.size() != 1:
						continue
					var contact: Dictionary = report.contacts[0]
					_check(contact.start_m == (10.0 - float(fixture[3]) if reverse else fixture[2]) and contact.end_m == (10.0 - float(fixture[2]) if reverse else fixture[3]), "stage80 analytic finite endpoint interval under reversal/rotation/translation")
					_check(contact.span_m == float(fixture[3]) - float(fixture[2]), "stage80 exact clipped span")
					_check(contact.clearance_m == fixture[4] and clearance.clearance_m == fixture[4] and geometry.clearance_m == fixture[4], "stage80 three projections share exact signed clearance")
					_check(contact.relation == fixture[5] and clearance.relation == fixture[5], "stage80 tangent/penetration classification, no epsilon")
					_check(var_to_bytes([public, preview]) == before, "stage80 all nested inputs byte immutable")
					_check(var_to_bytes(Passages.project(public, preview)) == var_to_bytes(report), "stage80 repeated full schema/text/ordering byte identical")
	for radius: float in [1e-200, 1e-160, 1e-100, 1e100, 1e200, 1e308]:
		var public: Dictionary = _public([_reef(Vector2(5, 0), radius)])
		var preview: Dictionary = _preview(public)
		var report: Dictionary = Passages.project(public, preview)
		_check(report.available and report.contacts.size() == 1, "stage80 product underflow/overflow fallback radius=%s result=%s" % [radius, report])
		if report.available and report.contacts.size() == 1:
			_check(report.contacts[0].span_m == minf(10.0, 2.0 * radius), "stage80 tiny positive chord retained and huge chord clamped IEEE64=" + var_to_bytes([radius, report.contacts[0].span_m, minf(10.0, 2.0 * radius)]).hex_encode())
			_check(report.contacts[0].clearance_m == -radius and report.contacts[0].relation == "penetrating", "stage80 sub-display negative values never become tangent")
	# Mixed simultaneous failures retain validation priority, and an earlier valid
	# contact cannot leak through a corrupt final step or final hazard.
	var public: Dictionary = _public([_reef(Vector2(5, 0), 2.0), {"kind": "other", "position": null, "radius": INF}, _reef(Vector2(5, 0), 2.0)])
	var preview: Dictionary = _preview(public, [Vector2(10, 0), Vector2.ZERO, Vector2(10, 0)])
	var report: Dictionary = Passages.project(public, preview)
	_check(report.contacts.size() == 6 and report.checked_reefs == 2, "stage80 mixed hazards, repeated same-name reef per leg retained")
	for i: int in range(3):
		_check(report.steps[i].contacts[0].hazard_index == 0 and report.steps[i].contacts[1].hazard_index == 2, "stage80 exact start-distance ties retain original indices")
	var before: PackedByteArray = var_to_bytes([public, preview])
	report.contacts[0]["name"] = "caller mutation"
	report.steps[2].contacts.clear()
	_check(var_to_bytes([public, preview]) == before and Passages.project(public, preview).steps[2].contacts.size() == 2, "stage80 flat/grouped/input/repeated-output deep ownership")
	var broken: Dictionary = preview.duplicate(true)
	broken.steps[2].origin = Vector2.ONE
	public.hazards.append({"radius": true})
	var rejected: Dictionary = Passages.project(public, broken)
	_check(rejected.reason == "steps" and rejected.contacts.is_empty() and rejected.steps.is_empty(), "stage80 discontinuous late step precedes late hazard rejection atomically")
	_check(Passages.project(public, preview).reason == "hazard" and preview.available and preview.total_m == 30.0, "stage80 whole hazard rejection preserves independent Stage78 preview")
	_check(Clearance.project(public, {"active": true, "point": public.position}).reason == "hazard", "stage80 hazard schema still precedes coincidence")
	print("APP stage80 geometry added checks=%d failures=%d" % [checks - start_checks, failures])
