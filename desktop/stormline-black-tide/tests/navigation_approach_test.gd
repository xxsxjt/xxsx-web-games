extends "res://tests/navigation_leg_reference_test.gd"
const Approach = preload("res://src/navigation_approach.gd")


func _init() -> void:
	super._init()
	var retained: int = checks
	_analytic_intervals()
	_boundaries_and_types()
	_identity_and_retention()
	_stabilized_sample_recovery()
	_stabilized_identity_and_views()
	print("Stormline navigation approach: %d checks, %d failures; %d genuine added, %d retained navigation/leg checks." % [checks, failures, checks - retained, retained])
	quit(0 if failures == 0 else 1)


func _analytic_intervals() -> void:
	# Independent analytic endpoint distances, not vessel-speed expectations.
	for row: Array in [
		[Vector2(10, 0), Vector2(10, 0), 0.0, 10.0],
		[Vector2(10, 0), Vector2(6, 0), 2.0, 6.0],
		[Vector2(6, 0), Vector2(10, 0), -2.0, 6.0],
		[Vector2(3, 4), Vector2(-4, 3), 0.0, 5.0],
		[Vector2(10, 0), Vector2(-6, 0), 2.0, 6.0],
		[Vector2.ZERO, Vector2.ZERO, 0.0, 0.0]]:
		for transform: int in range(3):
			var target: Vector2 = Vector2(20, -30) if transform == 1 else Vector2.ZERO
			var start: Vector2 = row[0]
			var end: Vector2 = row[1]
			if transform == 2:
				start = Vector2(-start.y, start.x)
				end = Vector2(-end.y, end.x)
			var observer := Approach.new()
			observer.begin("harbor", 0, target, target + start, 10.0)
			_check(observer.view().state == "collecting" and not observer.view().has("closing_mps"), "start is explicitly collecting, including exact coincidence")
			observer.observe("harbor", 0, target, target + end, 12.0)
			_measured(observer, row[2], 2.0, 0.0, row[3], "analytic/translation/rotation")
	var a := Approach.new()
	a.begin("search", 0, Vector2.ZERO, Vector2(10, 0), 0.0)
	a.observe("search", 0, Vector2.ZERO, Vector2(8, 0), 0.25)
	_check(a.view().state == "collecting" and a.view().minimum_m == 8.0, "subwindow minimum changes without inventing rate")
	a.observe("search", 0, Vector2.ZERO, Vector2(9, 0), 0.999)
	_check(a.view().state == "collecting" and a.view().minimum_m == 8.0, "strictly below one second")
	a.observe("search", 0, Vector2.ZERO, Vector2(9, 0), 1.0)
	_measured(a, 1.0, 1.0, 0.0, 8.0, "exact threshold")
	a.observe("search", 0, Vector2.ZERO, Vector2(2, 0), 1.4)
	_measured(a, 1.0, 1.0, 0.4, 2.0, "minimum between intervals and retained result age")
	a.observe("search", 0, Vector2.ZERO, Vector2(12, 0), 2.5)
	_measured(a, -2.0, 1.5, 0.0, 2.0, "irregular actual elapsed, no bucket rounding")
	var held: Dictionary = a.view()
	a.observe("search", 0, Vector2.ZERO, Vector2(12, 0), 2.5)
	_check(a.view() == held, "identical accepted sample is idempotent")
	for direction: float in [-1.0, 1.0]:
		a.begin("harbor", 0, Vector2.ZERO, Vector2(1, 0), 0)
		a.observe("harbor", 0, Vector2.ZERO, Vector2(1 - direction * 0.0001, 0), 1.01)
		var view: Dictionary = a.view()
		_check(float(view.closing_mps) * direction > 0 and view.text.contains("<0.01m/s") and view.text.contains("接近 +" if direction > 0 else "远离 −"), "subprecision nonzero sign is explicit")


func _boundaries_and_types() -> void:
	var bad_points: Array = [null, true, 0, 1.5, "0,0", [], {}, Vector2i.ZERO, Vector3.ZERO, Vector2(INF, 0), Vector2(0, -INF), Vector2(NAN, 0)]
	var bad_times: Array = [null, true, "1", [], {}, Vector2.ZERO, Vector2i.ZERO, Vector3.ZERO, NAN, INF, -INF]
	for slot: int in range(5):
		var invalids: Array = bad_points if slot in [2, 3] else (bad_times if slot == 4 else [null, true, 1.5, [], {}, Vector2.ZERO])
		if slot == 0:
			invalids = invalids + [0, ""]
		if slot == 1:
			invalids = invalids + ["0", -1, 3]
		for invalid: Variant in invalids:
			var args: Array = ["harbor", 0, Vector2.ZERO, Vector2(10, 0), 0.0]
			args[slot] = invalid
			var a := Approach.new()
			a.callv("begin", args)
			_neutral(a.view(), "malformed begin slot %d" % slot)
			a.begin("harbor", 0, Vector2.ZERO, Vector2(10, 0), 0.0)
			a.observe("harbor", 0, Vector2.ZERO, Vector2(8, 0), 1.0)
			a.callv("observe", args)
			_neutral(a.view(), "malformed observe slot %d" % slot)
			a.observe("harbor", 0, Vector2.ZERO, Vector2(7, 0), 2.0)
			if slot in [3, 4]:
				_check(a.view().state == "collecting" and a.view().minimum_m == 7.0, "sample recovery starts new baseline without bridging")
			else:
				_neutral(a.view(), "identity never silently recovers")
	for clock: float in [0.0, -1.0]:
		var a := Approach.new()
		a.begin("harbor", 0, Vector2.ZERO, Vector2(10, 0), 0.0)
		a.observe("harbor", 0, Vector2.ZERO, Vector2(9, 0), clock)
		_neutral(a.view(), "same-time conflict or backwards clock")
		a.observe("harbor", 0, Vector2.ZERO, Vector2(8, 0), 20.0)
		_check(a.view().state == "collecting" and a.view().minimum_m == 8.0, "clock reset cannot bridge gap")
		a.observe("harbor", 0, Vector2.ZERO, Vector2(7, 0), 21.0)
		_measured(a, 1.0, 1.0, 0.0, 7.0, "clock recovery")
	for pair: Array in [[Vector2(-3e38, 0), Vector2(3e38, 0)], [Vector2.ZERO, Vector2(1e20, 1e20)]]:
		_check(pair[0].is_finite() and pair[1].is_finite(), "overflow inputs individually finite")
		var a := Approach.new()
		a.begin("harbor", 0, pair[0], pair[1], 0.0)
		_neutral(a.view(), "subtraction/length overflow on begin")
		a.begin("harbor", 0, pair[0], pair[0], 0.0)
		a.observe("harbor", 0, pair[0], pair[1], 1.0)
		_neutral(a.view(), "subtraction/length overflow after baseline")
	var a := Approach.new()
	a.begin("harbor", 0, Vector2.ZERO, Vector2(10, 0), -1e308)
	a.observe("harbor", 0, Vector2.ZERO, Vector2(9, 0), 1e308)
	_neutral(a.view(), "finite timestamps overflow subtraction")
	a.observe("harbor", 0, Vector2.ZERO, Vector2(8, 0), 0.0)
	_check(a.view().state == "collecting", "arithmetic gap recovers without old time/minimum")
	# Each adjacent elapsed is finite; the uncompleted window's elapsed overflows.
	a.begin("harbor", 0, Vector2.ZERO, Vector2.ONE, -1e308)
	a.set("_baseline", {"time": -1e308, "range_m": 1.0})
	a.set("_previous", {"time": 0.0, "position": Vector2.ONE, "range_m": 1.0})
	a.observe("harbor", 0, Vector2.ZERO, Vector2.ONE, 1e308)
	_neutral(a.view(), "synthetic internal arithmetic fault: window overflow")
	# Directly fault bounded scalars to exercise otherwise unreachable double overflow guards.
	a.begin("harbor", 0, Vector2.ZERO, Vector2.ONE, 0.0)
	a.set("_baseline", {"time": 0.0, "range_m": INF})
	a.observe("harbor", 0, Vector2.ZERO, Vector2.ONE, 1.0)
	_neutral(a.view(), "synthetic internal arithmetic fault: nonfinite rate")


func _identity_and_retention() -> void:
	for change: Array in [["search", 0, Vector2.ZERO], ["harbor", 1, Vector2.ZERO], ["harbor", 0, Vector2.ONE], ["harbor", 0, null]]:
		var a := Approach.new()
		a.begin("harbor", 0, Vector2.ZERO, Vector2(10, 0), 0.0)
		a.observe(change[0], change[1], change[2], Vector2(9, 0), 1.0)
		_neutral(a.view(), "identity/coordinate/disappearance invalidates")
		a.observe("harbor", 0, Vector2.ZERO, Vector2(8, 0), 2.0)
		_neutral(a.view(), "restoration cannot revive old measurement")
		a.begin("harbor", 0, Vector2.ZERO, Vector2.ZERO, 2.0)
		_check(a.view().state == "collecting" and a.view().minimum_m == 0.0, "fresh accepted coincidence resets identity independently of leg")
	var a := Approach.new()
	a.begin("reef-0-1", 1, Vector2.ZERO, Vector2(10, 0), 0.0)
	a.observe("reef-0-1", 1, Vector2.ZERO, Vector2(9, 0), 1.0)
	var before: Dictionary = a.view()
	var external: Dictionary = a.view()
	external.target = Vector2(999, 999)
	external.minimum_m = -999
	external["nested"] = [{"position": Vector2.INF}]
	_check(a.view() == before, "defensive return isolates identity, scalars and caller-owned nested data")
	for tick: int in range(10000):
		a.observe("reef-0-1", 1, Vector2.ZERO, Vector2(9, 0), 2.0 + tick * 0.1)
	for property: Dictionary in a.get_script().get_script_property_list():
		var name: String = String(property.name)
		if name.begins_with("_"):
			var value: Variant = a.get(name)
			_check(not value is Array, "bounded observer holds no history array: " + name)
			if value is Dictionary:
				_check(value.size() <= 3, "each retained dictionary has at most three scalar/value fields: " + name)
	_check(a.view().minimum_m == 9.0, "long stream retains exact minimum and bounded latest interval")
	a.begin("reef-0-1", 1, Vector2.ZERO, Vector2(20, 0), 2000.0)
	_check(a.view().state == "collecting" and a.view().minimum_m == 20.0, "same-point explicit reselection starts fresh run")
	a.clear()
	_check(a.view().state == "unselected", "explicit clear")
	_neutral(a.view(), "clear hides all numeric results")


func _measured(a: RefCounted, rate: float, duration: float, age: float, minimum: float, label: String) -> void:
	var got: Dictionary = a.view()
	_check(got.state == "measured", label + " measured state")
	_check(absf(float(got.get("closing_mps", INF)) - rate) < 0.00001, label + " independent signed endpoint rate")
	_check(absf(float(got.get("duration_s", INF)) - duration) < 0.00001, label + " actual duration")
	_check(absf(float(got.get("age_s", INF)) - age) < 0.00001, label + " simulated age")
	_check(absf(float(got.get("minimum_m", INF)) - minimum) < 0.00001, label + " minimum observed distance")


func _neutral(got: Dictionary, label: String) -> void:
	_check(got.state in ["unavailable", "unselected"] and not String(got.text).is_empty(), label + " explicit neutral text")
	for key: String in ["closing_mps", "duration_s", "age_s", "minimum_m"]:
		_check(not got.has(key), label + " clears " + key)


func _stabilized_sample_recovery() -> void:
	# Only public observations: a bad sample must discard the completed result,
	# minimum and unfinished interval, while retaining the selected identity.
	for slot: int in [3, 4]:
		var invalids: Array = [Vector2(0, NAN), Vector2(-INF, NAN), StringName("0,0"), PackedFloat32Array([0, 0])] if slot == 3 else [StringName("1"), PackedFloat64Array([1]), Vector3i.ONE]
		for invalid: Variant in invalids:
			var a := Approach.new()
			a.begin("harbor", 0, Vector2.ZERO, Vector2(10, 0), 0.0)
			a.observe("harbor", 0, Vector2.ZERO, Vector2(8, 0), 1.0)
			a.observe("harbor", 0, Vector2.ZERO, Vector2(7, 0), 1.5)
			var args: Array = ["harbor", 0, Vector2.ZERO, Vector2(6, 0), 2.0]
			args[slot] = invalid
			a.callv("observe", args)
			_neutral(a.view(), "extended malformed sample")
			_check(a.view().reason == "sample" and a.view().text == "距变不可用 · 等待有效船位／模拟时刻", "malformed sample preserves exact neutral reason and wording")
			a.observe("harbor", 0, Vector2.ZERO, Vector2(20, 0), 100.0)
			_check(a.view().state == "collecting" and a.view().minimum_m == 20.0 and not a.view().has("closing_mps"), "recovery discards the prior lower minimum and cannot bridge invalid data")
			a.observe("harbor", 0, Vector2.ZERO, Vector2(19, 0), 101.0)
			_measured(a, 1.0, 1.0, 0.0, 19.0, "fresh interval after malformed data")
	for stamp: float in [1.0, 0.0, -1.0]:
		var a := Approach.new()
		a.begin("harbor", 0, Vector2.ZERO, Vector2(10, 0), 0.0)
		a.observe("harbor", 0, Vector2.ZERO, Vector2(8, 0), 1.0)
		var measured: Dictionary = a.view()
		a.observe("harbor", 0, Vector2.ZERO, Vector2(8, 0), 1.0)
		_check(a.view() == measured, "same-time identical completed sample preserves the entire public view")
		a.observe("harbor", 0, Vector2.ZERO, Vector2(-8, 0), stamp)
		_neutral(a.view(), "equal-range conflicting position or backward time")
		_check(a.view().reason == "clock", "equal range does not hide a same-time position conflict")
		a.observe("harbor", 0, Vector2.ZERO, Vector2(8, 0), 1.0)
		_check(a.view().state == "collecting" and a.view().minimum_m == 8.0, "former identical endpoint becomes a fresh baseline after conflict")
		a.observe("harbor", 0, Vector2.ZERO, Vector2(7, 0), 2.0)
		_measured(a, 1.0, 1.0, 0.0, 7.0, "conflict recovery")
	var a := Approach.new()
	a.begin("harbor", 0, Vector2.ZERO, Vector2.ZERO, -2.0)
	a.observe("harbor", 0, Vector2.ZERO, Vector2(1, 0), -1.0)
	_measured(a, -1.0, 1.0, 0.0, 0.0, "leave exact coincidence with valid negative simulation time")
	a.observe("harbor", 0, Vector2.ZERO, Vector2(0.5, 0), 0.0)
	_measured(a, 0.5, 1.0, 0.0, 0.0, "return toward coincidence retains exact zero minimum")
	for direction: float in [-1.0, 1.0]:
		a.begin("harbor", 0, Vector2.ZERO, Vector2(1, 0), 10.0)
		a.observe("harbor", 0, Vector2.ZERO, Vector2(1 - direction * 0.0001, 0), 11.25)
		var measured: Dictionary = a.view()
		a.observe("harbor", 0, Vector2.ZERO, Vector2.ZERO, 11.75)
		_check(a.view().text.begins_with("上次距变 " + ("接近 +" if direction > 0.0 else "远离 −") + "<0.01m/s · 1.25s区间／0.50s前\n"), "subprecision direction, original precision and line structure survive interval aging")
		_check(a.view().closing_mps == measured.closing_mps and a.view().minimum_m == 0.0 and a.view().age_s == 0.5, "minimum updates independently of retained subprecision rate")


func _stabilized_identity_and_views() -> void:
	for identity: Array in [[StringName("harbor"), 0, Vector2.ZERO], ["harbor", 0.0, Vector2.ZERO], ["harbor", 0, Vector2i.ZERO], ["harbor", 0, Vector2(0, NAN)], ["harbor", 2, Vector2.ZERO]]:
		var a := Approach.new()
		a.begin("harbor", 0, Vector2.ZERO, Vector2.ONE, 0.0)
		a.observe(identity[0], identity[1], identity[2], Vector2.ONE, 1.0)
		_neutral(a.view(), "strict identity invalidation")
		_check(a.view().reason == "target" and a.view().text == "距变不可用 · 请重新选点", "identity failure takes the existing reselection path")
		for stamp: float in [2.0, 3.0]:
			a.observe("harbor", 0, Vector2.ZERO, Vector2.ZERO, stamp)
			_neutral(a.view(), "restored identity cannot select itself")
		a.begin("harbor", 0, Vector2.ZERO, Vector2(0.0001, 0), 4.0)
		_check(a.view().state == "collecting" and a.view().text == "距变采集中（需≥1秒） · 最小船距 <0.1m", "explicit reselection restores collection and positive subprecision minimum wording")
		for stamp: float in [4.0, 5.0]:
			a.observe("harbor", 0, Vector2.ZERO, Vector2(0.0001, 0), stamp)
			var before: Dictionary = a.view()
			var external: Dictionary = a.view()
			external.clear()
			external.merge({"target": Vector2.INF, "index": -1, "minimum_m": -1.0, "text": "caller"})
			_check(a.view() == before, "clearing and replacing a collecting/measured view cannot change observer identity or values")
		for repeat: int in range(3):
			a.clear()
			a.observe("harbor", 0, Vector2.ZERO, Vector2.ZERO, 6.0 + repeat)
			_check(a.view() == {"state": "unselected", "reason": "unselected", "text": "距变未建立 · 请选点"}, "repeated cleanup stays exactly neutral and subsequent observations cannot revive it")
