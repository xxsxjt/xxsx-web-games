extends SceneTree
const Markers = preload("res://src/observed_storm_markers.gd")
const Trends = preload("res://src/storm_marker_trends.gd")
const Sim = preload("res://src/storm_sim.gd")
const State = preload("res://src/expedition_state.gd")
var checks := 0
var failures := 0


func _init() -> void:
	var markers := Markers.new()
	var sim := Sim.new()
	var state: Dictionary = State.new_campaign(true)
	var launched: Dictionary = State.act(state, "launch", {"offer_id": "black-tide-chart-safe"})
	_check(launched.ok and sim.reset_expedition(State.launch_spec(launched.state)), "real expedition snapshot projection")
	var first: Dictionary = Markers.sample(sim.snapshot())
	_check(markers.begin(first) and markers.record(first, first) == "recorded", "public first observation accepted")
	var shown: Dictionary = markers.view()
	_check(shown.count == 1 and shown.trends.size() == 1 and not shown.trends[0].valid and shown.text.contains("趋势待观察"), "real marker presentation shows neutral baseline")
	_check(not shown.records[0].has("phase") and not shown.records[0].has("cargo_position"), "only original public projection fields exposed")
	var before: Dictionary = sim.snapshot().duplicate(true)
	_check(markers.view() == shown and sim.snapshot() == before, "presentation refresh is pure and cannot advance snapshots")
	for tick in range(1, 16):
		sim.step(1.0 / 60.0, {"throttle": 0.25})
		var sample: Dictionary = Markers.sample(sim.snapshot())
		_check(markers.record(sample, sample) == ("evicted" if tick >= 12 else "recorded"), "real public sampling preserves FIFO behavior")
		shown = markers.view()
		_check(shown.count == mini(tick + 1, 12) and shown.records.size() == shown.trends.size(), "bounded trend/projection row alignment")
		for index in shown.records.size():
			_check(shown.records[index].sequence == shown.trends[index].sequence and shown.trends[index].valid == (index > 0), "ordered public ship observations advance only after a retained baseline")
			if index > 0:
				_check(shown.trends[index].elapsed_s == shown.records[index].time - shown.records[index - 1].time and shown.trends[index].displacement == shown.records[index].position - shown.records[index - 1].position, "trend measures adjacent public ship positions without inventing storm centers")
	_check(shown.records[0].sequence == 5 and shown.records[11].sequence == 16 and shown.evicted == 4, "existing chronological marker ordering and eviction unchanged")
	shown.records[0].position = Vector2(999, 999)
	shown.trends[0].valid = true
	shown.trends.clear()
	_check(not markers.view().trends[0].valid and markers.view().records[0].position != Vector2(999, 999), "nested presentation arrays and records are deep copied")
	var frozen: Dictionary = markers.view()
	var point: Dictionary = Markers.sample(sim.snapshot())
	_check(markers.record(point, point) == "duplicate" and markers.view() == frozen, "duplicate action preserves existing markers and neutral presentation")
	for mode: String in ["quick", "quickplay"]:
		_check(markers.record(point, point, mode) == "rejected" and markers.view() == frozen, "quickplay cannot acquire expedition marker/trend")
	for screen: String in ["paused", "dock", "debrief", "archive"]:
		_check(markers.record(point, point, "expedition", screen) == "rejected" and markers.view() == frozen, "existing screen gate unchanged: " + screen)
	_check(markers.record(point, point, "expedition", "running", false) == "rejected" and markers.view() == frozen, "focus loss freezes public collection")
	# The Stage 44 helper has explicit clear/begin lifetime; it is not mounted
	# in main.gd. These are lifecycle adapter fixtures, not actual UI transitions.
	for transition: String in ["new voyage", "return dock", "mode switch", "reload", "terminal"]:
		markers.clear()
		_check(markers.view().count == 0 and markers.view().trends.is_empty(), transition + " explicit clear removes baseline and text rows")
		_check(markers.begin(point) and markers.record(point, point) == "recorded" and markers.view().trends[0].reason == "baseline", transition + " restarts without prior trend")
	var next: Dictionary = point.duplicate(true)
	next.expedition_token = "different-voyage"
	_check(markers.record(next, next) == "rejected", "changed voyage cannot leak into existing public collection")
	_check(markers.begin(next) and markers.record(next, next) == "recorded" and markers.view().records[0].sequence == 1, "new voyage begin resets marker/trend identity and sequence")
	# Synthetic updates test the SAME formatter consumed by the public view.
	var trend := Trends.new()
	var anchor: Dictionary = markers.view().records[0]
	anchor.sequence = 2
	anchor.position = Vector2.ZERO
	var moving: Dictionary = anchor.duplicate(true)
	moving.sequence = 1
	moving.position = Vector2(10, 0)
	trend.observe([anchor, moving])
	moving.time += 2.0
	moving.position = Vector2(8, 0)
	var valid: Dictionary = trend.observe([anchor, moving])[1]
	_check(Trends.describe(valid).contains("趋近 #2") and Trends.describe(valid).contains("1.00m/s") and not Trends.describe(valid).contains("待观察"), "valid presentation includes public reference, speed and bearing")
	_check(Trends.describe(trend.observe([anchor, moving])[1]) == "趋势待观察", "duplicate update replaces valid text with explicit neutral")
	_check(Sim.CONTRACTS.size() == 3 and not sim.snapshot().has("storm_marker_trends") and not launched.state.has("storm_marker_trends"), "quickplay definitions and v1/model stay outside feature")
	print("Stormline storm marker projection: %d checks, %d failures; real Sim public projection, synthetic update/lifecycle adapters; no HUD mounting or human play." % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
