extends "res://tests/energy_feedback_app_test.gd"
## Paid launch and real HUD entry point; malformed copies never enter model/Store.
## Finish with the complete retained energy-feedback application suite unchanged.
const TelemetryCases = preload("res://tests/stage60_resilient_storm_telemetry_test.gd")


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	await _telemetry_app()
	print("Stormline stage60 resilient telemetry app: %d new checks, %d failures; complete retained energy feedback app follows." % [_checks, _failures])
	await super._run()


func _telemetry_app() -> void:
	_folder = OS.get_user_data_dir().path_join("stage60-telemetry-%d" % OS.get_process_id())
	_check(DirAccess.make_dir_recursive_absolute(_folder) == OK, "isolated real-app fixture directory")
	_records = _folder.path_join("scores.json")
	var path: String = _folder.path_join("campaign.json")
	var app: Node = _new_damage(path)
	if not _launch(app, path, "black-tide-survey-safe"):
		await _close(app)
		_clean_fixtures()
		return
	app.get("hud").emit_signal("segment_requested", "start")
	for tick: int in range(4):
		app.call("_advance_simulation", DT, {"throttle": 0.5, "power": 0})
	app.call("_publish", 0.0)
	var hud: Node = app.get("hud")
	var golden: Dictionary = TelemetryCases.telemetry_projection(hud)
	var model: PackedByteArray = var_to_bytes(app.get("sim").snapshot())
	var state: PackedByteArray = var_to_bytes(_state(app))
	var archive: PackedByteArray = FileAccess.get_file_as_bytes(path)
	var backup: PackedByteArray = FileAccess.get_file_as_bytes(path + ".bak")
	var segments: PackedByteArray = var_to_bytes(app.get("segments").view())
	var review: PackedByteArray = var_to_bytes(app.get("review").view())
	_check(hud.get("_damage_status").visible and hud.get("_energy_status").visible and hud.get("_segment_panel").visible, "actual paid launch publishes damage, energy and active voyage evidence")
	for row: Dictionary in TelemetryCases.malformed_telemetry():
		var view: Dictionary = app.get("sim").snapshot().duplicate(true)
		view.merge({"screen": "running", "expedition_ui": true,
			"segments": app.get("segments").view(), "storm_markers": app.get("storm_markers").view(),
			"navigation_leg": app.get("_nav_leg_view").duplicate(true),
			"navigation_approach": app.get("navigation_approach").view()}, true)
		# Compare the same complete app snapshot through the real presentation entry.
		hud.call("present", view)
		var optional_label: String = "_damage_status" if row.block == "damage_control" else "_energy_status"
		var unaffected: Dictionary = TelemetryCases.telemetry_projection(hud, [optional_label])
		if bool(row.get("absent", false)):
			view.erase(row.block)
		else:
			view[row.block] = row.value
		hud.call("present", view.duplicate(true))
		_check(not hud.get(optional_label).visible and TelemetryCases.telemetry_projection(hud, [optional_label]) == unaffected, "real main HUD consumes malformed optional copies independently")
		var rejected: PackedByteArray = var_to_bytes(TelemetryCases.telemetry_projection(hud))
		hud.call("present", view)
		_check(var_to_bytes(TelemetryCases.telemetry_projection(hud)) == rejected, "real-app repeated malformed presentation is deterministic")
		app.call("_publish", 0.0)
		_check(TelemetryCases.telemetry_projection(hud) == golden, "normal main publish restores complete valid production presentation")
	_check(var_to_bytes(app.get("sim").snapshot()) == model and var_to_bytes(_state(app)) == state,
		"optional presentation never changes real simulation, battery, damage, economy or revision")
	_check(FileAccess.get_file_as_bytes(path) == archive and FileAccess.get_file_as_bytes(path + ".bak") == backup
		and _record_bytes().is_empty(), "presentation preserves archive, backup and absent quickplay records/sidecars")
	_check(var_to_bytes(app.get("segments").view()) == segments and var_to_bytes(app.get("review").view()) == review,
		"presentation preserves independent voyage and review observers")
	app.call("_on_focus_exited")
	for tick: int in range(3):
		app.call("_advance_simulation", DT, {"throttle": 1.0})
		app.call("_publish", 0.0)
	_check(app.get("screen") == "paused" and var_to_bytes(app.get("sim").snapshot()) == model, "actual focus-loss pause still freezes the model")
	var paused: Dictionary = app.get("sim").snapshot().duplicate(true)
	paused.merge({"screen": "paused", "expedition_ui": true, "damage_control": null, "energy_budget": {}}, true)
	hud.call("present", paused)
	_check(hud.get("_screen") == "expedition", "malformed optional blocks preserve real expedition pause overlay dispatch")
	app.call("_on_pause_requested")
	app.call("_publish", 0.0)
	_check(TelemetryCases.telemetry_projection(hud) == golden and var_to_bytes(app.get("sim").snapshot()) == model,
		"actual resume recovers the exact valid HUD without advancing time")
	await _close(app)
	_clean_fixtures()
