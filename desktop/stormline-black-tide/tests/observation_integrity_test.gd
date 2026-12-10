extends SceneTree
## Arithmetic/environment assignments are boundary fixtures, not natural driving.
const Sim = preload("res://src/storm_sim.gd")
const State = preload("res://src/expedition_state.gd")
const Catalog = preload("res://src/expedition_catalog.gd")
const Segments = preload("res://src/voyage_segments.gd")
const Trends = preload("res://src/storm_marker_trends.gd")
const Markers = preload("res://src/observed_storm_markers.gd")
const Reference = preload("res://src/voyage_reference.gd")
const App = preload("res://src/main.gd")
const DT := 1.0 / 60.0
const CHART := "black-tide-chart-safe"
var checks := 0
var failures := 0


class BalancedSim extends "res://src/storm_sim.gd":
	# Explicit zero-acceleration fixture makes the exact post-tick speed testable.
	func _update_weather() -> void:
		wind = Vector2.ZERO
		storm_intensity = 0.25

	func _flow(_at: Vector2) -> Vector2:
		return velocity


func _init() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	_distances()
	_bearings()
	_survey_boundaries()
	_lifecycle()
	print("PASS observation integrity: %d checks, %d failures; arithmetic fixtures, real State/Sim and pause gate; no rendered play." % [checks, failures])
	quit(0 if failures == 0 else 1)


func _sample(time: float, at: Vector2) -> Dictionary:
	return {"expedition_token": "integrity:1", "contract_id": "black-tide", "offer_id": CHART,
		"phase": "approach", "time": time, "position": at, "wind": Vector2(-1, 2),
		"hull": 100.0, "battery": 100.0, "storm": 0.5, "event": ""}


func _distances() -> void:
	for endpoints: Array in [[Vector2.ZERO, Vector2(1.0e20, 0)],
			[Vector2(-3.0e38, 0), Vector2(3.0e38, 0)],
			[Vector2.ZERO, Vector2(1.0e20, -1.0e20)]]:
		_check(Vector2(endpoints[0]).is_finite() and Vector2(endpoints[1]).is_finite(), "overflow endpoints themselves remain finite")
		for ending: String in ["observe", "manual", "terminal"]:
			var observer := Segments.new()
			_check(observer.start(_sample(0, Vector2.ZERO)) and observer.finish(_sample(1, Vector2(3, 4))), "retain an ordinary neighbor first")
			var retained: Array = observer.view().records
			var first: Dictionary = _sample(2, endpoints[0])
			var last: Dictionary = _sample(3, endpoints[1])
			_check(observer.start(first), "finite large starting coordinates accepted")
			if ending == "manual":
				_check(not observer.finish(last), "manual unsafe finish accurately reports rejection")
			else:
				if ending == "terminal":
					last.phase = "failed"
				observer.observe(last)
			_check(observer.view().active.is_empty(), "unsafe active distance cannot escape: " + ending)
			_check(observer.view().records == retained, "unsafe segment preserves retained neighbors and numbering")
			_check(_finite(observer.view()), "all public segment numbers remain finite")
			observer.observe(_sample(4, Vector2.ZERO))
			_check(observer.view().records == retained and observer.view().active.is_empty(), "missing unsafe travel is never bridged")
			_check(observer.start(_sample(4, Vector2(-3, -4))) and observer.finish(_sample(5, Vector2.ZERO)), "explicit restart recovers independently")
			_check(observer.view().records.back().number == 2 and observer.view().records.back().distance_m == 5.0, "rejected segment consumes no retained serial")
			_check(not Segments.describe(observer.view().records.back()).is_empty(), "valid neighboring output remains describable")
	for end: Vector2 in [Vector2.ZERO, Vector2(-3, -4), Vector2(1.0e10, -1.0e10), Vector2(-1.0e18, 1.0e18)]:
		var observer := Segments.new()
		_check(observer.start(_sample(0, Vector2.ZERO)) and observer.finish(_sample(1, end)), "zero, negative and long representable travel accepted")
		var record: Dictionary = observer.view().records[0]
		_check(is_finite(record.distance_m) and record.distance_m == end.length(), "ordinary native distance preserved exactly")
		_check(record.distance_m >= 0.0 and _finite(record), "valid retained distance is finite and nonnegative")
	for field: String in ["position", "time", "wind"]:
		var observer := Segments.new()
		observer.start(_sample(0, Vector2.ZERO))
		var missing: Dictionary = _sample(1, Vector2.ONE)
		missing.erase(field)
		observer.observe(missing)
		_check(observer.view().active.is_empty(), "missing observation invalidates active measurement: " + field)
		_check(observer.start(_sample(2, Vector2.ONE)) and observer.finish(_sample(3, Vector2.ONE)), "missing observation allows honest zero-distance restart")
	var observer := Segments.new()
	for index in 8:
		_check(observer.start(_sample(index, Vector2(-1, -1))) and observer.finish(_sample(index, Vector2(-1, -1))), "zero-time segment still accepted")
	_check(observer.view().records.size() == 6 and observer.view().records.front().number == 3, "six-record FIFO and serial ordering unchanged")
	observer.start(_sample(9, Vector2.ZERO))
	observer.observe(_sample(8, Vector2.ONE))
	_check(observer.view().records.is_empty() and observer.view().active.is_empty(), "time reversal retains existing full reset behavior")
	for field: String in ["expedition_token", "contract_id", "offer_id"]:
		observer.start(_sample(0, Vector2.ZERO))
		var foreign: Dictionary = _sample(1, Vector2.ONE)
		foreign[field] = "different"
		observer.observe(foreign)
		_check(observer.view().active.is_empty() and observer.view().records.is_empty(), "identity cannot bridge measurements: " + field)
	var reference := Reference.new()
	_check(reference.begin(_sample(0, Vector2.ZERO), "integrity"), "whole-voyage reference starts normally")
	var unsafe: Dictionary = _sample(1, Vector2(1.0e20, 0))
	unsafe.phase = "success"
	reference.observe(unsafe)
	_check(not reference.capture(unsafe, [], 0), "unmeasurable voyage cannot become a saved-reference candidate")


func _point(time: float, at: Vector2, sequence: int = 1) -> Dictionary:
	var result: Dictionary = _sample(time, at)
	result.sequence = sequence
	return result


func _bearings() -> void:
	var tiny_west := Vector2(-1.0e-20, -1)
	_check(fposmod(rad_to_deg(atan2(tiny_west.x, -tiny_west.y)), 360.0) == 360.0, "fixture reproduces excluded-endpoint rounding in Godot 4.3")
	for origin: Vector2 in [Vector2.ZERO, Vector2(0, -10)]:
		for direction: Vector2 in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT,
				tiny_west, Vector2(1.0e-20, -1), Vector2(-0.0001, -1), Vector2(-3, -4), Vector2.ZERO]:
			var observer := Trends.new()
			_check(observer.observe([_point(0, origin)])[0].reason == "baseline", "fresh bearing starts with baseline")
			var endpoint: Vector2 = origin + direction
			var trend: Dictionary = observer.observe([_point(1, endpoint)])[0]
			_check(trend.valid and _finite(trend), "finite compass observations remain valid")
			_check(trend.bearing_degrees >= 0.0 and trend.bearing_degrees < 360.0, "canonical half-open bearing range")
			_check(trend.bearing_valid == (direction != Vector2.ZERO), "zero movement has no invented bearing")
			_check(Trends.describe(trend) != "趋势待观察", "valid bearing stays describable")
			if direction in [Vector2.UP, tiny_west]:
				_check(trend.bearing_degrees == 0.0 and Trends.describe(trend).contains("000°"), "north and rounded near-north both report zero")
			elif direction == Vector2.RIGHT:
				_check(trend.bearing_degrees == 90.0, "east remains 90 degrees")
			elif direction == Vector2.DOWN:
				_check(trend.bearing_degrees == 180.0, "south remains 180 degrees")
			elif direction == Vector2.LEFT:
				_check(trend.bearing_degrees == 270.0, "west remains 270 degrees")
			elif direction == Vector2(-0.0001, -1):
				_check(trend.bearing_degrees > 359.0, "representable west-of-north angle is not snapped to zero")
			trend.bearing_degrees = INF
			_check(Trends.describe(trend) == "趋势待观察", "formatter still rejects injected nonfinite bearing")
			var next: Dictionary = observer.observe([_point(2, endpoint + Vector2.RIGHT)])[0]
			_check(next.valid and next.bearing_degrees == 90.0, "output mutation cannot corrupt retained baseline")
	for bad: Vector2 in [Vector2(NAN, 0), Vector2(INF, 0), Vector2(0, -INF), Vector2(1.0e8, 0)]:
		var observer := Trends.new()
		observer.observe([_point(0, Vector2.ZERO), _point(0, Vector2.ZERO, 2)])
		var result: Array[Dictionary] = observer.observe([_point(1, bad), _point(1, Vector2.RIGHT, 2)])
		_check(not result[0].valid and _finite(result[0]) and result[0].bearing_degrees == 0.0, "invalid input stays finite and neutral")
		_check(result[1].valid and result[1].bearing_degrees == 90.0, "invalid marker cannot corrupt neighbor")
		_check(observer.observe([_point(2, Vector2.UP)])[0].reason == "baseline", "invalid pair discards affected baseline")
	for field: String in ["expedition_token", "contract_id", "offer_id"]:
		var observer := Trends.new()
		observer.observe([_point(0, Vector2.ZERO)])
		var foreign: Dictionary = _point(1, tiny_west)
		foreign[field] = "foreign"
		_check(observer.observe([foreign])[0].reason == "baseline", "bearing does not cross identity: " + field)
	var observer := Trends.new()
	observer.observe([_point(1, Vector2.ZERO)])
	_check(observer.observe([_point(1, Vector2.ZERO)])[0].reason == "duplicate", "duplicate timestamp remains neutral")
	_check(observer.observe([_point(1, Vector2.UP)])[0].reason == "conflicting_time" and observer.retained_count() == 0, "conflicting timestamp still drops baseline")
	observer.observe([_point(2, Vector2.ZERO)])
	_check(observer.observe([_point(1, tiny_west)])[0].reason == "time_regression", "time reversal cannot expose a bearing")
	_check(observer.observe([_point(2, tiny_west)])[0].state == "stationary", "rewound baseline does not retain older displacement")
	var duplicate: Array[Dictionary] = observer.observe([_point(3, Vector2.UP), _point(3, Vector2.UP)])
	_check(duplicate[0].reason == "duplicate_id" and duplicate[1].reason == "duplicate_id", "sequence aliases still invalidate both rows")
	observer.observe([])
	_check(observer.retained_count() == 0, "disappearance clears trend baselines")
	for case: Array in [[Vector2(9, 0), "approaching"], [Vector2(11, 0), "receding"], [Vector2(0, 10), "drifting"], [Vector2(10, 0), "stationary"]]:
		observer.clear()
		observer.observe([_point(0, Vector2.ZERO), _point(0, Vector2(10, 0), 2)])
		var trend: Dictionary = observer.observe([_point(0, Vector2.ZERO), _point(2, case[0], 2)])[1]
		_check(trend.valid and trend.state == case[1] and trend.reference_sequence == 1, "all public trend classifications remain stable")
		_check(_finite(trend) and Trends.describe(trend) != "趋势待观察", "classified output remains finite and readable")
	var markers := Markers.new()
	var sample: Dictionary = Markers.sample(_sample(0, Vector2.ZERO))
	_check(markers.begin(sample) and markers.record(sample, sample, "expedition", "running") == "recorded", "real public marker adapter accepts initial finite observation")
	_check(_finite(markers.view()), "public marker projection stays finite")


func _launch(probe: RefCounted) -> Dictionary:
	var launched: Dictionary = State.act(State.new_campaign(), "launch", {"offer_id": CHART})
	_check(launched.ok and probe.reset_expedition(State.launch_spec(launched.state)), "real paid State envelope initializes survey")
	return launched.state


func _survey_boundaries() -> void:
	for power: int in [0, 1, 2]:
		for initial: float in [Catalog.TIDE_SPEED - 0.25, Catalog.TIDE_SPEED - 0.001, Catalog.TIDE_SPEED]:
			for throttle: float in [0.0, 1.0]:
				var sim := Sim.new()
				var campaign: Dictionary = _launch(sim)
				var unchanged: Dictionary = campaign.duplicate(true)
				var control := Sim.new()
				_check(control.reset_expedition(State.launch_spec(campaign)), "matched control has identical deployment")
				var station: Vector2 = sim.snapshot().tide_survey.stations[0]
				for probe: RefCounted in [sim, control]:
					probe.position = station
					probe.velocity = Vector2(0, -initial)
					probe._tide_hold = 1.0 - DT * 0.1 / Catalog.TIDE_WORK
				var pre_speed: float = sim.velocity.length()
				var start: Vector2 = sim.position
				var battery: float = sim.battery
				var view: Dictionary = sim.step(DT, {"scan": true, "power": power, "throttle": throttle})
				var quiet: Dictionary = control.step(DT, {"scan": false, "power": power, "throttle": throttle})
				var post_speed: float = view.velocity.length()
				var eligible: bool = pre_speed < Catalog.TIDE_SPEED and post_speed < Catalog.TIDE_SPEED
				_check(view.tide_survey.completed == (1 if eligible else 0), "completion agrees with both actual endpoint speeds")
				_check(view.tide_survey.progress == 0.0, "completed or rejected final work resets hold")
				_check(view.velocity == quiet.velocity and view.position == quiet.position, "survey decision changes no physical integration")
				_check(view.position == start + view.velocity * DT, "movement commits exactly one candidate tick")
				_check(view.time == DT and view.wind == quiet.wind and view.storm == quiet.storm, "weather and simulation time unchanged")
				_check(not view.scanned and not view.tow_attached, "survey input does not scan or attach capsule")
				var sensors: float = sim._profiles[power].sensors
				var expected: float = (0.13 + throttle * (0.40 if power == 0 else 0.30) + 0.20 + sensors * 0.22) * DT
				_check(is_equal_approx(battery - view.battery, expected), "accepted and rejected sampling retain original sonar/throttle draw")
				_check(campaign == unchanged and not campaign.has("damage_control"), "observation never mutates campaign or enables an extension")
				_check(_finite(view), "survey public snapshot remains finite")
				_check((view.event_kind == "tide_sample") == eligible, "sample event emitted only for eligible completion")
				if initial == Catalog.TIDE_SPEED - 0.001 and throttle == 1.0:
					_check(pre_speed < Catalog.TIDE_SPEED and post_speed > Catalog.TIDE_SPEED and not eligible, "real acceleration reproduces and rejects completion crossing")
				if initial == Catalog.TIDE_SPEED - 0.25 and throttle == 1.0:
					_check(eligible, "valid final sample remains below continuous speed limit")
	for speed: float in [Catalog.TIDE_SPEED - 0.001, Catalog.TIDE_SPEED, Catalog.TIDE_SPEED + 0.001]:
		var sim := BalancedSim.new()
		_launch(sim)
		sim._profiles = sim._profiles.duplicate(true)
		sim._profiles[1].thrust = 0.0
		sim.position = sim.snapshot().tide_survey.stations[0]
		sim.velocity = Vector2(0, -speed)
		sim._tide_hold = 0.999
		var before: Vector2 = sim.velocity
		var view: Dictionary = sim.step(DT, {"scan": true, "power": 1, "throttle": 1.0})
		_check(view.velocity == before, "balanced fixture commits the exact intended candidate")
		_check(view.tide_survey.completed == (1 if speed < Catalog.TIDE_SPEED else 0), "exact post-integration limit is strictly excluded")
		if speed == Catalog.TIDE_SPEED:
			_check(view.velocity.length() == Catalog.TIDE_SPEED, "exact-limit fixture is representable without tolerance")
	var sim := Sim.new()
	_launch(sim)
	sim.position = sim.snapshot().tide_survey.stations[0]
	for bad: float in [NAN, INF, -INF, -1.0, Catalog.TIDE_SPEED]:
		sim._tide_hold = 0.999
		sim._update_tide_sample(true, bad, 1.0, DT)
		_check(sim.snapshot().tide_survey.completed == 0 and sim.snapshot().tide_survey.progress == 0.0, "unsafe or exact-limit speed never records work")


func _lifecycle() -> void:
	var sim := Sim.new()
	_launch(sim)
	sim.position = sim.snapshot().tide_survey.stations[0]
	var view: Dictionary = sim.step(DT, {"scan": true, "power": 1})
	_check(view.tide_survey.progress > 0.0, "real finite stationary tick begins partial survey")
	var frozen: Dictionary = view.duplicate(true)
	for delta: float in [0.0, -DT, NAN, INF]:
		_check(sim.step(delta, {"scan": true}) == frozen, "non-advancing tick cannot complete or reset survey")
	var app := App.new()
	app.sim = sim
	app.mode = "expedition"
	app.screen = "paused"
	for tick in 4:
		app._advance_simulation(DT, {"scan": true, "throttle": 1.0})
		_check(sim.snapshot() == frozen, "real main pause gate freezes survey and physical state")
	app.free()
	view = sim.step(DT, {"scan": false, "power": 1})
	_check(view.tide_survey.progress == 0.0 and view.tide_survey.completed == 0, "release cancels partial continuous work")
	sim._tide_hold = 0.999
	view = sim.step(DT, {"scan": true, "power": 1})
	_check(view.tide_survey.completed == 1 and view.event_kind == "tide_sample", "eligible restart completes station A exactly once")
	var event: int = view.event_id
	for tick in 4:
		view = sim.step(DT, {"scan": true, "power": 1})
		_check(view.tide_survey.completed == 1 and view.event_id == event, "held scan cannot duplicate station A completion")
	view.tide_survey.stations[0] = Vector2(INF, 0)
	_check(sim.snapshot().tide_survey.stations[0].is_finite(), "survey public geometry is deep-copy protected")
	for terminal: String in ["failed", "success"]:
		sim.phase = terminal
		frozen = sim.snapshot()
		for tick in 3:
			_check(sim.step(DT, {"scan": true, "throttle": 1.0}) == frozen, "terminal survey never advances: " + terminal)
	_launch(sim)
	_check(sim.snapshot().tide_survey.completed == 0 and sim.snapshot().tide_survey.progress == 0.0, "new real deployment resets station lifecycle")
	sim.position = sim.snapshot().tide_survey.stations[0]
	sim.velocity = Vector2(0, -(Catalog.TIDE_SPEED - 0.001))
	sim._tide_hold = 0.999
	sim.mission_time = float(sim.contract.deadline) - DT * 0.5
	view = sim.step(DT, {"scan": true, "throttle": 1.0, "power": 1})
	_check(view.phase == "failed" and view.event_kind == "timeout" and view.tide_survey.completed == 0, "deadline event wins and crossing cannot leave a sample")
	_check(sim.step(DT, {"scan": true}) == view, "actual terminal event and corrected observation freeze together")
	sim.reset()
	_check(not sim.snapshot().has("tide_survey") and Sim.CONTRACTS.size() == 3, "quickplay reset keeps exactly three contracts and no survey extension")


func _finite(value: Variant) -> bool:
	if value is float:
		return is_finite(value)
	if value is Vector2:
		return value.is_finite()
	if value is Dictionary or value is Array:
		for element: Variant in (value.values() if value is Dictionary else value):
			if not _finite(element):
				return false
	return true


func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + note)
