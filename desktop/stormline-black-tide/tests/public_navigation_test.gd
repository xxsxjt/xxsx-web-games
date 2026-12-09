extends SceneTree
const Nav = preload("res://src/public_navigation.gd")
const Sim = preload("res://src/storm_sim.gd")
const Catalog = preload("res://src/expedition_catalog.gd")
const Radar = preload("res://src/radar.gd")
var checks := 0
var failures := 0

func _init() -> void:
	for id: String in Sim.CONTRACTS:
		var sim := Sim.new()
		sim.reset(id)
		var view := sim.snapshot().duplicate(true)
		var before := view.duplicate(true)
		var options := Nav.routes(view)
		_check(options.size() <= Nav.LIMIT and options.size() >= 4, "bounded public choices " + id)
		for option: Dictionary in options:
			_check(option.points.size() <= 3 and not option.points.is_empty(), "bounded route")
			var projected := Nav.project(view, option.id, 0)
			_check(projected.active and projected.distance_m == view.position.distance_to(projected.point), "ship-based range")
		view.cargo_position = Vector2(99999, -99999)
		view["target"] = Vector2(-12345, 98765)
		view.scanned = true
		_check(Nav.routes(view) == options, "hidden or locked cargo never selects navigation")
		view = before.duplicate(true)
		Nav.project(view, "search", 0)
		_check(view == before, "projection preserves input")
	var fixture := {"harbor": Vector2(-20, -40), "beacon": Vector2(-20, -50), "position": Vector2(-20, -40)}
	_check(Nav.project(fixture, "search", 0).bearing_degrees == 0.0, "north zero")
	fixture.beacon = Vector2(-10, -40)
	_check(Nav.project(fixture, "search", 0).bearing_degrees == 90.0, "east ninety")
	fixture.beacon = Vector2(-20, -30)
	_check(Nav.project(fixture, "search", 0).bearing_degrees == 180.0, "south 180")
	fixture.beacon = Vector2(-30, -40)
	_check(Nav.project(fixture, "search", 0).bearing_degrees == 270.0, "west 270")
	fixture.beacon = fixture.position
	_check(Nav.project(fixture, "search", 0).detail.contains("无方位"), "coincident no invented bearing")
	fixture.beacon += Vector2(0.001, 0)
	_check(Nav.project(fixture, "search", 0).detail.contains("<0.1"), "positive sub-decimeter never zero")
	fixture.beacon = Vector2(-20.0001, -100)
	_check(Nav.project(fixture, "search", 0).detail.contains("000°"), "bearing wraps rounded 360")
	_check(not Nav.project(fixture, "search", 1).active and not Nav.project(fixture, "missing", 0).active, "manual end and unavailable route")
	var chart_before := Radar.chart_geometry(fixture, Vector2(290, 238))
	fixture["navigation"] = {"active": true, "point": Vector2(9000, -9000)}
	var chart := Radar.project_snapshot(fixture, Vector2(290, 238))
	_check(chart.chart == chart_before and chart.navigation.clipped and chart.cargo.is_empty(), "navigation cannot zoom chart or disclose unknown pod")
	_check(Vector2(chart.navigation.plotted).distance_to(chart.chart.center) <= chart.chart.radius, "marker clipped in chart bounds")
	_check(chart.navigation.range_m == fixture.position.distance_to(fixture.navigation.point), "clipped range still world distance")
	var path: Array = []
	for step in range(6):
		var offers := Catalog.offers((step >> 1) + 1, step % 2, path, 0)
		for offer: Dictionary in offers:
			var public: Dictionary = Sim.CONTRACTS[offer.base_contract].duplicate(true)
			var original := public.duplicate(true)
			_check(not Nav.project(public, "tide-0", 0).active, "non-chart public geometry has no tide destination")
			if offer.has("tide_stations"):
				public["tide_survey"] = {"stations": offer.tide_stations, "completed": 0}
				var first := Nav.project(public, "tide-0", 0)
				_check(first.active and first.point == offer.tide_stations[0], "available A public " + offer.id)
				public.tide_survey.completed = 1
				_check(not Nav.project(public, "tide-0", 0).active and Nav.project(public, "tide-1", 0).active, "no stale current station")
				public.tide_survey.completed = 2
				_check(not Nav.project(public, "tide-1", 0).active, "completed sample navigation removed")
			_check(Nav.routes(public).size() <= Nav.LIMIT, "every offer bounded " + offer.id)
			public["cargo_position"] = Vector2(50000, -60000)
			public["target_visible"] = true
			public["scanned"] = true
			var known := Nav.routes(public)
			public.cargo_position = Vector2(-70000, 80000)
			public.target = Vector2(12345, -67890)
			_check(Nav.routes(public) == known and Sim.CONTRACTS[offer.base_contract] == original, "all branch locked disclosure/purity " + offer.id)
		path.append(offers[0].id)
	var retained_checks := checks
	_stability_boundaries()
	print("Stage 39 public route stability: %d retained checks, %d added checks." % [retained_checks, checks - retained_checks])
	print("Stormline public navigation rules: %d checks, %d failures; synthetic public fixtures." % [checks, failures])
	quit(0 if failures == 0 else 1)


func _stability_boundaries() -> void:
	_check(Sim.CONTRACTS.size() == 3, "all three quickplay contracts retained")
	var empty := Nav.project({}, "", 0)
	_check(Nav.routes({}).is_empty() and not empty.active and empty.routes.is_empty(), "empty public snapshot has no route")
	_check(not empty.has("point") and not empty.has("distance_m"), "inactive projection has no invented geometry")
	_check(not Nav.project({}, "unknown", 9223372036854775807).active, "unknown route and maximum index are safe")
	for invalid: Variant in [null, true, 0, 1.5, "origin", [], {}, Vector3.ZERO, Vector2(INF, 0), Vector2(0, NAN)]:
		var public := {"harbor": invalid, "beacon": invalid, "hazards": invalid, "tide_survey": invalid,
			"cargo_position": Vector2.ZERO, "target": Vector2.ZERO, "scanned": true}
		_check(Nav.routes(public).is_empty(), "malformed public containers cannot fall back to hidden targets")
		_check(not Nav.project(public, "harbor", 0).active, "invalid harbor never projects")
	var unknown_hazards := [null, "reef", [], {}, {"position": Vector2.ZERO},
		{"kind": "cargo", "position": Vector2.ZERO},
		{"kind": "reef", "position": Vector2(INF, 0)},
		{"kind": "reef", "position": Vector2.ZERO, "name": 2},
		{"kind": "reef", "position": Vector2.ZERO, "radius": "18"}]
	for hazard in unknown_hazards:
		_check(Nav.routes({"hazards": [hazard]}).is_empty(), "unknown or malformed hazard is ignored")
	for radius: float in [INF, -INF, NAN]:
		_check(Nav.routes({"hazards": [{"kind": "reef", "position": Vector2.ZERO, "radius": radius}]}).is_empty(), "non-finite reef radius is ignored")
	for radius: float in [0.0, -10.0]:
		var options := Nav.routes({"hazards": [{"kind": "reef", "position": Vector2.ZERO, "radius": radius}]})
		_check(options.size() == 2 and options[0].points[0].position == Vector2(-18, 0) and options[1].points[0].position == Vector2(18, 0), "zero and negative radii retain eighteen-meter reference offset")
	var defaults := Nav.routes({"hazards": [{"kind": "reef", "position": Vector2.ZERO}]})
	_check(defaults.size() == 2 and defaults[0].points[0].position == Vector2(-18, 0), "missing optional reef values retain defaults")
	var indexed := Nav.routes({"hazards": [null, {"kind": "reef", "position": Vector2.ZERO}]})
	_check(indexed.size() == 2 and indexed[0].id == "reef-1--1", "ignoring a malformed hazard preserves original route IDs")
	_route_bounds_and_isolation()
	_survey_isolation()
	_finite_projection()


func _route_bounds_and_isolation() -> void:
	var hazards: Array = []
	for index in range(10):
		hazards.append({"kind": "reef", "position": Vector2(index, -index), "name": "礁%d" % index})
	var public := {"harbor": Vector2.ZERO, "beacon": Vector2.ZERO, "hazards": hazards,
		"tide_survey": {"stations": [Vector2.ZERO], "completed": 0}}
	var options := Nav.routes(public)
	_check(options.size() == Nav.LIMIT and options[-1].id == "reef-4--1", "route cap preserves deterministic ordering even mid-reef")
	_check(options == Nav.routes(public), "repeated route construction is deterministic")
	_check(Nav.routes({"hazards": hazards}).size() == Nav.LIMIT, "reef-only route cap")
	_check(Nav.routes({"hazards": [null, null, null, null, null, null, null, null, hazards[8]]}).is_empty(), "hazards beyond original eight slots remain excluded")
	for route: Dictionary in options:
		_check(route.points.size() >= 1 and route.points.size() <= 3, "every capped route retains one to three points")
	public = {"harbor": Vector2.ZERO, "beacon": Vector2.ZERO, "position": Vector2.ZERO,
		"hazards": [{"kind": "reef", "position": Vector2(-18, 0)}]}
	var duplicates := Nav.project(public, "reef-0-1", 0)
	_check(duplicates.count == 3 and duplicates.index == 0 and duplicates.coincident, "coincident waypoints remain distinct manual steps")
	_check(Nav.project(public, "reef-0-1", 2).active and not Nav.project(public, "reef-0-1", 3).active, "only manual index determines route completion")
	_check(not Nav.project(public, "reef-0-1", -1).active, "negative route index never selects from end")
	var input_points := [{"label": "公开点", "position": Vector2.ZERO, "private": {"cargo": Vector2.ONE}},
		{"position": Vector2.ONE}, {"label": "第三点", "position": Vector2(-2, -3)},
		{"label": "第四点", "position": Vector2(4, 5)}]
	var bounded := Nav._route("test", "边界", input_points)
	_check(bounded.points.size() == 2 and bounded.points[1].position == Vector2(-2, -3), "first-three truncation never backfills from a fourth point")
	_check(bounded.points[0].size() == 2 and not bounded.points[0].has("private"), "route point projection strips unknown fields")
	bounded.points[0].label = "changed"
	_check(input_points[0].label == "公开点", "route output cannot mutate source point dictionaries")
	input_points[2].position = Vector2(99, 99)
	_check(bounded.points[1].position == Vector2(-2, -3), "source point edits cannot mutate projected route")
	options = Nav.routes(public)
	options[0].points[0].label = "changed"
	_check(options[2].points[2].label == "港心（非交付判定）", "shared return destinations cannot alias another route")
	_check(Nav.project(public, "harbor", 0).label == "港心（非交付判定）", "editing one result cannot contaminate future projections")


func _survey_isolation() -> void:
	var source := {"stations": [{"position": Vector2(99, 99), "hidden": true}, Vector2(-4, -5)],
		"completed": 1, "radius": INF, "progress": "1", "speed_limit": null, "private": {"target": Vector2.ONE}}
	var normalized := Nav.survey_data(source)
	_check(normalized.stations == [null, Vector2(-4, -5)] and normalized.completed == 1, "station normalization preserves indices without carrying malformed records")
	_check(normalized.size() == 5 and not normalized.has("private"), "survey projection retains only public whitelist")
	_check(normalized.radius == 0.0 and normalized.progress == 0.0 and normalized.speed_limit == 0.0, "invalid optional survey values normalize to finite defaults")
	_check(not Nav.can_sample(normalized), "missing sampling limits cannot imply sampling availability")
	_check(Nav.project({"tide_survey": source}, "tide-1", 0).point == Vector2(-4, -5), "invalid earlier station never retargets current B")
	normalized.stations[1] = Vector2.ZERO
	_check(source.stations[1] == Vector2(-4, -5), "normalized station writes cannot mutate public input")
	source.stations[0] = Vector2.ONE
	_check(normalized.stations[0] == null, "later input edits cannot mutate normalized stations")
	for completed: Variant in [null, 0.0, -1, 3, true, "0"]:
		_check(Nav.survey_data({"stations": [Vector2.ZERO, Vector2.ONE], "completed": completed}).is_empty(), "invalid station completion index is rejected")
	var invalid_current := {"stations": [Vector2(NAN, 0), Vector2.ONE], "completed": 0}
	_check(Nav.survey_data(invalid_current).stations[0] == null and Nav.routes({"tide_survey": invalid_current}).is_empty(), "non-finite current station is unavailable without advancing to B")
	_check(Nav.routes({"tide_survey": {"stations": [Vector2.ZERO], "completed": 1}}).is_empty(), "completed survey has no remaining route")
	_check(Nav.routes({"tide_survey": {}}).is_empty(), "empty survey safely has no station")
	var sample := Nav.survey_data({"stations": [Vector2.ZERO], "radius": 4, "speed_limit": 2})
	_check(Nav.can_sample(sample), "finite optional limits preserve existing sample guard")


func _finite_projection() -> void:
	for value: Variant in [true, null, "1", Vector2.ZERO, INF, -INF, NAN]:
		_check(not Nav.is_number(value), "only finite scalar numbers are accepted")
	_check(Nav.is_number(0) and Nav.is_number(-2.5), "zero and negative finite numbers remain valid")
	for position: Vector2 in [Vector2.ZERO, Vector2(-0.0, -0.0), Vector2(-12, -34)]:
		var coincident := Nav.project({"harbor": position, "position": position}, "harbor", 0)
		_check(coincident.active and coincident.coincident and coincident.near and coincident.distance_m == 0.0 and coincident.bearing_degrees == 0.0 and coincident.detail.contains("同点／无方位"), "coincident points have canonical bearing and no invented direction")
	for invalid: Variant in [null, "ship", Vector2(INF, 0), Vector2(0, NAN)]:
		var unavailable := Nav.project({"harbor": Vector2.ZERO, "position": invalid}, "harbor", 0)
		_check(unavailable.active and not unavailable.has("distance_m") and not unavailable.has("bearing_degrees"), "valid route survives missing or invalid ship position without invented measurements")
	var overflow := Nav.project({"harbor": Vector2(3.0e38, 0), "position": Vector2(-3.0e38, 0)}, "harbor", 0)
	_check(overflow.active and not overflow.has("distance_m") and not overflow.has("bearing_degrees"), "finite endpoints with overflowing offset cannot publish non-finite measurements")
	var length_overflow := Nav.project({"harbor": Vector2(1.0e20, 0), "position": Vector2.ZERO}, "harbor", 0)
	_check(length_overflow.active and not length_overflow.has("distance_m"), "overflowing vector length is safely unavailable")
	var diagonals := [Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1)]
	for index in range(diagonals.size()):
		var public := {"position": Vector2.ZERO, "beacon": diagonals[index]}
		var projected := Nav.project(public, "search", 0)
		_check(is_equal_approx(projected.bearing_degrees, 45.0 + index * 90.0) and projected == Nav.project(public, "search", 0), "diagonal bearings and repeated projections are deterministic")
	for x: float in [-0.0001, 0.0001]:
		var wrapped := Nav.project({"position": Vector2.ZERO, "beacon": Vector2(x, -100)}, "search", 0)
		_check(wrapped.bearing_degrees >= 0.0 and wrapped.bearing_degrees < 360.0 and wrapped.detail.contains("000°"), "north wraparound formats canonically on either side")
	var exact := Nav.project({"position": Vector2.ZERO, "beacon": Vector2(3, 4)}, "search", 0)
	_check(exact.distance_m == 5.0 and exact.detail.contains("5.0m") and exact.detail.contains("143°"), "distance and bearing formatting use stable precision")
	for distance: float in [0.001, 0.099, 0.1, 8.0, 8.001]:
		var projected := Nav.project({"position": Vector2.ZERO, "beacon": Vector2(distance, 0)}, "search", 0)
		_check(projected.near == (distance <= Nav.NEAR_METERS) and projected.detail.contains("<0.1") == (distance < 0.1), "sub-decimeter formatting and near-point boundary remain explicit")

func _check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
