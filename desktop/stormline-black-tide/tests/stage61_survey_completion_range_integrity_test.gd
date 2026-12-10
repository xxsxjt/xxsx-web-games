extends SceneTree
## Geometry/progress fixtures exercise the production step, not natural voyages.
const Sim = preload("res://src/storm_sim.gd")
const Catalog = preload("res://src/expedition_catalog.gd")
const DT := 1.0 / 30.0
const CHART := "black-tide-chart-safe"
var checks := 0
var failures := 0


# Only ambient forces are removed for exact floating-point boundary fixtures.
# Integration, radius checks, sample progression and events remain production code.
class StillWaterSim:
	extends "res://src/storm_sim.gd"

	func _update_weather() -> void:
		wind = Vector2.ZERO


	func _flow(_at: Vector2) -> Vector2:
		return Vector2.ZERO


func _init() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	for completed: int in [0, 1]:
		_outward_and_recovery(completed)
		_valid_completions(completed)
		_partial_progress(completed)
		_outside_and_scan_release(completed)
	_event_order()
	_direct_helper_compatibility()
	_check(Sim.CONTRACTS.size() == 3, "quickplay retains exactly three contracts")
	print("PASS Stage 61 survey completion range integrity: %d checks, %d failures; production-step fixtures, no rendered play." % [checks, failures])
	quit(0 if failures == 0 else 1)


func _sim(completed: int, still_water: bool = false) -> Sim:
	var sim: Sim = StillWaterSim.new() if still_water else Sim.new()
	var spec: Dictionary = {"token": "stage61-fixture:1", "offer_id": CHART,
		"contract": Catalog.build_contract(CHART, 0, []), "loadout": [],
		"pressure": 0, "path": [], "hull": 100.0, "battery": 100.0}
	_check(sim.reset_expedition(spec), "authored chart envelope accepted")
	sim.set_power_profile(1)
	sim._tide_completed = completed
	sim._tide_hold = 0.999
	return sim


func _outward_and_recovery(completed: int) -> void:
	var sim: Sim = _sim(completed)
	var station: Vector2 = sim._tide_stations[completed]
	sim.position = station + Vector2(12.99, 0.0)
	sim.velocity = Vector2(3.0, 0.0)
	_check(absf(sim.position.distance_to(station) - 12.99) < 0.00001 and sim._tide_hold == 0.999,
		"reported near-completion start is inside radius")
	var view: Dictionary = sim.step(DT, {"scan": true})
	_check(Vector2(view.position).distance_to(station) > Catalog.TIDE_RADIUS, "production movement crosses outside")
	_check(Vector2(view.velocity).length() < Catalog.TIDE_SPEED, "rejection is range-driven, below speed limit")
	_check(view.tide_survey.completed == completed, "outward step does not credit A or B")
	_check(view.tide_survey.progress == 0.0, "invalid completion resets unfinished sample")
	_check(view.event_id == 0 and view.event_kind == "", "outward step emits no sample event")
	_check(not view.scanned and view.scan == 0.0 and not view.tow_attached, "outward step grants no capsule lock or tow")
	_check(view.phase == "approach" and view.expedition.path.is_empty(), "outward step grants no delivery or chart path")
	view = sim.step(DT, {"scan": true})
	_check(view.tide_survey.completed == completed and view.tide_survey.progress == 0.0 and view.event_id == 0,
		"continued outside scanning cannot finish or emit completion")
	# Return geometry is an explicit fixture; all recovery work uses real steps.
	sim.position = station
	sim.velocity = Vector2.ZERO
	view = sim.step(DT, {"scan": true})
	_check(view.tide_survey.completed == completed and view.tide_survey.progress > 0.0 and view.tide_survey.progress < 1.0,
		"returning inside restarts ordinary sampling, without stale completion")
	_check(view.event_id == 0, "first recovery tick is not a completed sample")
	var ticks: int = 1
	while int(view.tide_survey.completed) == completed and ticks < 100:
		view = sim.step(DT, {"scan": true})
		ticks += 1
	_check(ticks == 75 and view.tide_survey.completed == completed + 1, "full Search hold completes the same station after recovery")
	_check(view.tide_survey.progress == 0.0, "successful sample resets hold for the next identity")
	_check(view.event_kind == "tide_sample" and view.event_id == 1, "recovery emits exactly one sample notification")
	_check(not view.scanned and not view.tow_attached and view.expedition.path.is_empty(), "sample alone grants no delivered-chart reward")
	view = sim.step(DT, {})
	_check(view.tide_survey.completed == completed + 1 and view.event_id == 1, "release preserves accepted sample without duplicate event")
	_check(view.tide_survey.stations == sim._tide_stations, "survey station identities remain authored")


func _valid_completions(completed: int) -> void:
	for fixture: Dictionary in [
		{"label": "in-range control", "offset": 0.0, "velocity": Vector2.ZERO, "still": false},
		{"label": "inward from exact radius", "offset": Catalog.TIDE_RADIUS, "velocity": Vector2(-3.0, 0.0), "still": false},
		{"label": "stationary exact radius", "offset": Catalog.TIDE_RADIUS, "velocity": Vector2.ZERO, "still": true},
	]:
		var sim: Sim = _sim(completed, bool(fixture.still))
		var station: Vector2 = sim._tide_stations[completed]
		sim.position = station + Vector2(float(fixture.offset), 0.0)
		sim.velocity = fixture.velocity
		var view: Dictionary = sim.step(DT, {"scan": true})
		_check(Vector2(view.position).distance_to(station) <= Catalog.TIDE_RADIUS, "valid final range: " + String(fixture.label))
		if bool(fixture.still):
			_check(Vector2(view.position).distance_to(station) == Catalog.TIDE_RADIUS and view.velocity == Vector2.ZERO,
				"exact radius equality with zero actual movement")
		_check(view.tide_survey.completed == completed + 1 and view.tide_survey.progress == 0.0, "valid completion: " + String(fixture.label))
		_check(view.event_kind == "tide_sample" and view.event_id == 1, "one completion event: " + String(fixture.label))
		_check(not view.scanned and not view.tow_attached, "sample retains separate capsule/tow step: " + String(fixture.label))


func _partial_progress(completed: int) -> void:
	var sim: Sim = _sim(completed)
	var station: Vector2 = sim._tide_stations[completed]
	sim.position = station + Vector2(12.99, 0.0)
	sim.velocity = Vector2(3.0, 0.0)
	sim._tide_hold = 0.25
	var view: Dictionary = sim.step(DT, {"scan": true})
	_check(Vector2(view.position).distance_to(station) > Catalog.TIDE_RADIUS, "partial fixture crosses outside")
	_check(view.tide_survey.progress > 0.25 and view.tide_survey.progress < 1.0, "ordinary partial progress still uses pre-movement eligibility")
	_check(view.tide_survey.completed == completed and view.event_id == 0, "partial progress has no completion effect")
	view = sim.step(DT, {"scan": true})
	_check(view.tide_survey.progress == 0.0 and view.tide_survey.completed == completed, "next outside-start step follows original reset rule")


func _outside_and_scan_release(completed: int) -> void:
	var sim: Sim = _sim(completed, true)
	var station: Vector2 = sim._tide_stations[completed]
	sim.position = station + Vector2(Catalog.TIDE_RADIUS + 0.001, 0.0)
	var view: Dictionary = sim.step(DT, {"scan": true})
	_check(view.tide_survey.completed == completed and view.tide_survey.progress == 0.0 and view.event_id == 0,
		"strictly outside remains invalid, boundary is inclusive only at equality")
	sim.position = station
	sim._tide_hold = 0.999
	view = sim.step(DT, {"scan": false})
	_check(view.tide_survey.completed == completed and view.tide_survey.progress == 0.0 and view.event_id == 0,
		"scan release still resets rather than completing")


func _event_order() -> void:
	for outward: bool in [false, true]:
		var sim: Sim = _sim(1)
		var station: Vector2 = sim._tide_stations[1]
		sim.position = station + Vector2(12.99 if outward else 0.0, 0.0)
		sim.velocity = Vector2(3.0 if outward else 0.0, 0.0)
		var view: Dictionary = sim.step(DT, {"scan": true, "tow_pressed": true})
		_check(view.tide_survey.completed == (1 if outward else 2), "simultaneous tow cannot bypass range check")
		_check(view.event_kind == "denied" and view.event_id == (1 if outward else 2), "sample event retains its ordering before tow denial")
		_check(not view.scanned and not view.tow_attached, "neither tow request bypasses capsule lock")


func _direct_helper_compatibility() -> void:
	var sim: Sim = _sim(0)
	sim.position = sim._tide_stations[0]
	# Retain the original four-argument seam used by observation_integrity.
	sim._update_tide_sample(true, 0.0, 1.0, DT)
	var view: Dictionary = sim.snapshot()
	_check(view.tide_survey.completed == 1 and view.tide_survey.progress == 0.0, "direct helper without displacement retains original position semantics")
	_check(view.event_kind == "tide_sample" and view.event_id == 1, "direct helper retains original completion event")


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
