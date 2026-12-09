extends SceneTree
## Synthetic analytic fixtures. These do not claim app-path or human evidence.
const Outlook = preload("res://src/storm_outlook.gd")
var checks := 0
var failures := 0


func _init() -> void:
	var observer := Outlook.new()
	_check(observer.view().state == "insufficient" and observer.view().count == 0, "empty is unavailable, not steady")
	for case: Array in [[0.2, 0.4, "worsening"], [0.6, 0.4, "easing"], [0.5, 0.5, "steady"], [0.0, 0.01, "steady"], [0.01, 0.0, "steady"]]:
		observer.clear()
		_check(observer.observe(_point(0.0, case[0], Vector2(3, 4))), "first real reading accepted")
		_check(observer.view().state == "insufficient", "one sample insufficient")
		observer.observe(_point(1.0, (case[0] + case[1]) * 0.5))
		_check(observer.view().state == "insufficient", "two samples insufficient")
		observer.observe(_point(2.0, case[1], Vector2(0, 7)))
		var result := observer.view()
		_check(result.state == case[2], "analytic classification including exact threshold: " + case[2])
		_check(result.interval == {"from": 0.0, "to": 2.0} and result.span_s == 2.0, "actual observed interval")
		_check(is_equal_approx(result.storm_change_pp, (case[1] - case[0]) * 100.0) and result.wind_change_ms == 2.0, "storm pp separate from wind m/s; 3-4-5 oracle")
		_check(is_equal_approx(result.rate_pp_s, (case[1] - case[0]) * 50.0), "signed interval slope, no future horizon")
	var replay := Outlook.new()
	observer.clear()
	for index in 1200:
		var point := _point(index / 60.0, 0.5 + sin(index * 0.01) * 0.2)
		var before := point.duplicate(true)
		var accepted := observer.observe(point)
		var again := replay.observe(point)
		if index % 60 == 0:
			_check(accepted and again and observer.view() == replay.view(), "deterministic one-second cadence at 60 Hz")
			_check(observer.view().count == mini(index / 60 + 1, Outlook.CAPACITY), "fixed-capacity FIFO at each accepted reading")
		_check(point == before, "input dictionary never mutated")
	_check(observer.view().interval.from == 11.0 and observer.view().interval.to == 19.0, "old samples actually evicted, recent eight seconds retained")
	var saved := observer.view()
	_check(not observer.observe(_point(1199.0 / 60.0, 0.99)) and observer.view() == saved, "equal latest unsampled timestamp does not overwrite or accumulate")
	var borrowed := observer.view()
	borrowed.interval.from = 999.0
	borrowed.state = "unsafe"
	_check(observer.view() == saved, "returned nested interval and state isolated")
	_check(observer.observe(_point(5.0)) and observer.view().count == 1 and observer.view().state == "insufficient", "regression resets and starts a fresh interval")
	observer.observe(_point(5.5))
	observer.observe(_point(5.25))
	_check(observer.view().count == 1 and observer.view().interval.from == 5.25, "rewind compared to last seen, including unsampled time")
	observer.observe(_point(20.0))
	_check(observer.view().count == 1 and observer.view().interval.from == 20.0, "long gap discards stale trend, no interpolated readings")
	for field: String in ["contract_id", "expedition_token", "offer_id"]:
		observer.clear()
		for time in 3:
			observer.observe(_expedition(time))
		var changed := _expedition(3.0)
		changed[field] = "changed"
		observer.observe(changed)
		_check(observer.view().count == 1 and observer.view().state == "insufficient", "identity isolation: " + field)
	observer.observe(_point(4.0))
	_check(observer.view().count == 1, "quickplay and expedition cannot share window")
	for field: String in ["contract_id", "time", "storm", "wind", "expedition_token", "offer_id"]:
		var missing := _expedition(1.0)
		missing.erase(field)
		observer.observe(_expedition(0.0))
		_check(not observer.observe(missing) and observer.view().count == 0, "missing required public reading clears: " + field)
	for bad: Variant in [NAN, INF, -INF, "1", true, null, [], {}]:
		for field: String in ["time", "storm", "wind"]:
			var point := _point(0.0)
			point[field] = bad
			observer.observe(_point(0.0))
			_check(not observer.observe(point) and observer.view().count == 0, "non-numeric/non-finite reading safely clears: " + field)
	for bad_wind: Vector2 in [Vector2(NAN, 1), Vector2(1, INF), Vector2(-INF, 0)]:
		_check(not observer.observe(_point(0.0, 0.5, bad_wind)) and observer.view().count == 0, "non-finite vector component rejected")
	for bad_time: float in [-1.0, Outlook.MAX_TIME + 1.0]:
		_check(not observer.observe(_point(bad_time)) and observer.view().count == 0, "bounded simulation clock rejects out-of-range time")
	for id: Variant in [null, 42, "", "x".repeat(129)]:
		var invalid := _point(0.0)
		invalid.contract_id = id
		_check(not observer.observe(invalid) and observer.view().count == 0, "invalid or unbounded identity rejected")
	observer.observe(_point(0.0, -1.0e300, Vector2.ZERO))
	observer.observe(_point(1.0, 0.5))
	observer.observe(_point(2.0, 1.0e300, Vector2(1.0e30, -1.0e30)))
	_check(observer.view().storm_change_pp == 100.0 and observer.view().wind_change_ms == 100.0 and observer.view().rate_pp_s == 50.0, "finite extremes clamp before magnitude arithmetic")
	for index in 30:
		observer.observe(_point(3.0 * index, 0.5))
	_check(observer.view().count == 9 and observer.view().span_s <= 24.0, "maximum sparse observation span bounded")
	observer.clear()
	_check(observer.view().count == 0 and observer.view().interval == {"from": 0.0, "to": 0.0}, "clear removes identity and interval")
	print("Stormline storm outlook: %d checks, %d failures; synthetic pure-helper fixtures only." % [checks, failures])
	quit(0 if failures == 0 else 1)


func _point(time: float, storm := 0.5, wind := Vector2(0, 6)) -> Dictionary:
	return {"contract_id": "black-tide", "time": time, "storm": storm, "wind": wind,
		"cargo_position": Vector2(999, 999), "private_noise": [1, 2, 3]}


func _expedition(time: float) -> Dictionary:
	var point := _point(time)
	point.expedition_token = "deployment-a"
	point.offer_id = "black-tide-survey-safe"
	return point


func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + message)
