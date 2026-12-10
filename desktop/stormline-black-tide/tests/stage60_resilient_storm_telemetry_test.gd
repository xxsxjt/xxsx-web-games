extends "res://tests/presentation_lifecycle_test.gd"
## Component cases followed by the complete retained HUD/application lifecycle suite.
const TelemetryHUD = preload("res://src/storm_hud.gd")


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	await _telemetry_component()
	print("Stormline stage60 resilient telemetry unit: %d new checks, %d failures; complete retained presentation lifecycle follows." % [_checks, _failures])
	await super._run()


static func telemetry_fixture() -> Dictionary:
	var sim := Sim.new()
	var view: Dictionary = sim.snapshot()
	view.merge({"screen": "running", "time": 12.5, "wind": Vector2(3, 4), "storm": 0.65,
		"velocity": Vector2(0, 1), "notice": "Telemetry fixture", "throttle": 0.0,
		"expedition": {"name": "Telemetry fixture", "loadout": [],
			"profile": {"thrust": 1.0, "rating": 1.0, "sensors": 1.0}},
		"segments": {"active": {"elapsed_s": 12.5, "distance_m": 34.0}, "records": []},
		"storm_markers": {"text": "Observed fixture"}, "storm_marker_summary": "Observed storm fixture",
		"damage_control": {"propulsion_response": 0.93, "propulsion_energy_multiplier": 1.07,
			"water": 20.0, "inflow": 0.35, "pump_draw": 0.45, "breach": 1.5, "sealed": 1.0,
			"kits": 1, "patch_progress": 0.25, "pump_on": true, "pump_active": true, "patches_used": 1},
		"energy_budget": {"rate": {"idle": 0.13, "propulsion": 0.42, "flood": 0.25,
			"sonar": 0.0, "tow": 0.0, "pump": 0.45, "total": 1.25}, "spent": {}}}, true)
	return view


static func telemetry_projection(hud: Node, omit: Array = []) -> Dictionary:
	var projection: Dictionary = {"screen": hud.get("_screen"), "live": hud.get("_live").visible,
		"curtain": hud.get("_curtain").visible}
	for key: String in ["_mission", "_clock", "_phase", "_objective", "_notice", "_warning",
			"_damage_status", "_energy_status", "_wind", "_power", "_speed", "_rope", "_ranges", "_segment_status"]:
		if key in omit:
			continue
		var label: Label = hud.get(key)
		projection[key] = [label.text, label.visible, label.tooltip_text, label.get_theme_color("font_color")]
	return projection


static func malformed_telemetry() -> Array[Dictionary]:
	var cases: Array[Dictionary] = []
	var fixture: Dictionary = telemetry_fixture()
	var invalid: Array = [null, false, true, "0.5", &"0.5", [], {}, Vector2.ZERO, NAN, INF, -INF, -0.01]
	for block: String in ["damage_control", "energy_budget"]:
		cases.append({"block": block, "absent": true})
		for value: Variant in [null, false, true, 1, "bad", [], {}, {"unknown": 1}]:
			cases.append({"block": block, "value": value})
	for key: String in ["propulsion_response", "propulsion_energy_multiplier", "water", "inflow",
			"pump_draw", "breach", "sealed", "kits", "patch_progress", "pump_on", "pump_active"]:
		var missing: Dictionary = fixture.damage_control.duplicate(true)
		missing.erase(key)
		cases.append({"block": "damage_control", "value": missing})
		var values: Array = [null, 0, 1, "true", [], {}] if key in ["pump_on", "pump_active"] else invalid
		for value: Variant in values:
			var damage: Dictionary = fixture.damage_control.duplicate(true)
			damage[key] = value
			cases.append({"block": "damage_control", "value": damage})
	for value: Variant in invalid:
		var damage: Dictionary = fixture.damage_control.duplicate(true)
		damage.patches_used = value
		cases.append({"block": "damage_control", "value": damage})
	for value: Variant in [null, false, true, 0, -1, "bad", [], {}, {"total": 1.0}]:
		cases.append({"block": "energy_budget", "value": {"rate": value}})
	for key: String in ["total", "flood", "pump"]:
		var missing: Dictionary = fixture.energy_budget.rate.duplicate(true)
		missing.erase(key)
		cases.append({"block": "energy_budget", "value": {"rate": missing}})
		for value: Variant in invalid:
			var rate: Dictionary = fixture.energy_budget.rate.duplicate(true)
			rate[key] = value
			cases.append({"block": "energy_budget", "value": {"rate": rate}})
	return cases


func _telemetry_component() -> void:
	var hud := TelemetryHUD.new()
	var valid: Dictionary = telemetry_fixture()
	for input: Dictionary in [valid, {"screen": "running", "damage_control": null, "energy_budget": {}}]:
		hud.present(input)
		_check(not hud.is_node_ready() and hud.get("_screen") == "", "before ready, presentation remains a no-op")
	hud.configure(Sim.CONTRACTS, {})
	root.add_child(hud)
	_check(hud.get("_screen") == "briefing", "readiness retains the original briefing initialization")
	hud.present(valid)
	var complete: Dictionary = telemetry_projection(hud)
	_check(hud.get("_energy_status").text == "上步耗电 1.25/s\n含进水 +0.25 · 水泵 0.45", "valid energy text keeps its literal prior bytes")
	_check(hud.get("_damage_status").text == "动力响应 93.0% · 油门耗电 ×1.07\n进水 20.0% · 入流 0.35/s · G 泵运行 -0.45电/s\n破口 1.50 / 临封 1.00 · 包 1 · H 封堵 25%\n连续 5s：速度 <2.2、油门 ≤0.05、缆张 <68%\nH 条件满足：按住以继续封堵（25%）；已完成一包，松开 H 再按住开始下一包", "valid damage text and guidance keep their literal prior bytes")
	_check(hud.get("_wind").text == "风速 5.0 m/s   ·   风暴 65%" and hud.get("_segment_status").text.contains("Observed storm fixture"), "storm and voyage fields are visibly populated")
	for row: Dictionary in malformed_telemetry():
		var damaged: Dictionary = valid.duplicate(true)
		if bool(row.get("absent", false)):
			damaged.erase(row.block)
		else:
			damaged[row.block] = row.value
		damaged.time = 25.0
		damaged.wind = Vector2(0, 9)
		damaged.storm = 0.35
		damaged.notice = "Updated independently"
		damaged.segments.active.distance_m = 56.0
		var unaffected: Dictionary = damaged.duplicate(true)
		unaffected[row.block] = valid[row.block].duplicate(true)
		hud.present(unaffected)
		var optional_label: String = "_damage_status" if row.block == "damage_control" else "_energy_status"
		var expected: Dictionary = telemetry_projection(hud, [optional_label])
		var before: PackedByteArray = var_to_bytes(damaged)
		hud.present(damaged)
		_check(not hud.get(optional_label).visible, "malformed or absent optional telemetry hides only its existing row")
		_check(telemetry_projection(hud, [optional_label]) == expected, "malformed block cannot block unrelated changed telemetry")
		_check(var_to_bytes(damaged) == before, "presentation leaves caller-owned malformed dictionaries unchanged")
		var first: PackedByteArray = var_to_bytes(telemetry_projection(hud))
		hud.present(damaged.duplicate(true))
		_check(var_to_bytes(telemetry_projection(hud)) == first, "repeated copied malformed input has deterministic presentation")
		hud.present(valid.duplicate(true))
		_check(telemetry_projection(hud) == complete, "valid copied input fully recovers the existing readouts")
	for number: Variant in [0, 0.0, -0.0, 2, 0.125]:
		var zero: Dictionary = valid.duplicate(true)
		zero.energy_budget = {"rate": {"total": number, "flood": number, "pump": number}}
		hud.present(zero)
		_check(hud.get("_energy_status").visible and hud.get("_energy_status").text == "上步耗电 %.2f/s\n含进水 +%.2f · 水泵 %.2f" % [number, number, number], "finite nonnegative rates, including zero, remain valid without unused spent fields")
	var old: Dictionary = valid.duplicate(true)
	old.damage_control.erase("patches_used")
	hud.present(old)
	_check(hud.get("_damage_status").visible and not hud.get("_damage_status").text.contains("松开 H"), "missing optional patch count retains the original zero default")
	var copied: Dictionary = valid.duplicate(true)
	hud.present(copied)
	copied.damage_control.water = 99.0
	copied.energy_budget.rate.total = 88.0
	_check(telemetry_projection(hud) == complete and valid.damage_control.water == 20.0, "later nested copy mutations cannot change displayed or source evidence")
	for flags: Array in [[false, false, "G 泵关闭"], [true, false, "G 泵待机"], [true, true, "G 泵运行 -0.45电/s"]]:
		var pump: Dictionary = valid.duplicate(true)
		pump.damage_control.pump_on = flags[0]
		pump.damage_control.pump_active = flags[1]
		hud.present(pump)
		_check(hud.get("_damage_status").text.contains(flags[2]), "valid pump labels preserve all existing branches")
	for screen: String in ["paused", "unknown", "briefing", "debrief"]:
		var view: Dictionary = valid.duplicate(true)
		view.screen = screen
		view.damage_control = null
		view.energy_budget = {"rate": "invalid"}
		hud.present(view)
		_check(hud.get("_screen") == ("briefing" if screen == "unknown" else screen), "optional blocks preserve existing screen dispatch and unknown-screen fallback")
	var overlay: Dictionary = valid.duplicate(true)
	overlay.merge({"screen": "paused", "expedition_ui": true, "damage_control": null, "energy_budget": {}}, true)
	hud.present(overlay)
	_check(hud.get("_screen") == "expedition" and not hud.get("_curtain").visible, "expedition overlay keeps its existing early-return semantics")
	hud.queue_free()
	await process_frame
