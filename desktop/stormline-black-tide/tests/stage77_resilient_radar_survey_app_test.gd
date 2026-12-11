extends "res://tests/tide_survey_app_test.gd"
## Original tide/State/Store scenarios plus partial public snapshots through Main.
const SurveyCases77 = preload("res://tests/stage77_resilient_radar_survey_test.gd")
const Radar77 = preload("res://src/radar.gd")
var additions77: int = 0


class PartialSurvey77:
	extends "res://src/storm_sim.gd"
	var inject77: bool = false
	var override77: Dictionary = {}

	func snapshot() -> Dictionary:
		var result: Dictionary = super.snapshot()
		if inject77:
			result.erase("tide_survey")
			result.merge(override77.duplicate(true), true)
		return result


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	_folder = OS.get_environment("TMP").path_join("stage77-tide-app")
	if DirAccess.make_dir_recursive_absolute(_folder) != OK:
		quit(1)
		return
	_records = _folder.path_join("best.json")
	var records := Records.new(_records)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST,
				"seed isolated best/backup for " + id)
	_original_records = _record_bytes()
	await _lifecycle77(_folder.path_join("stage77.json"))
	await _chart_campaign(_folder.path_join("drive.json"), ["drive", "sonar"], true)
	await _chart_campaign(_folder.path_join("tow.json"), ["tow", "sonar"], false)
	_check(_delivered == 12 and _station_samples == 12, "two builds each complete all six deployments and all six A/B station samples")
	await _sampled_abandon(_folder.path_join("abandon.json"))
	await _sampled_interrupt(_folder.path_join("interrupt.json"))
	await _sampled_failure(_folder.path_join("failure.json"))
	await _chart_conflict(_folder.path_join("conflict.json"))
	_check(_delivered == 12 and _station_samples == 14, "recovery voyage adds two freshly acquired samples without recounting campaign deliveries")
	_check(_original_records == _record_bytes() and Keys.all_released(), "chart voyages never alter quickplay scores/sidecars or leak held keys")
	_check(Sim.CONTRACTS.keys() == ["black-tide", "needle-bank", "cross-current"], "Stage77 exact original contracts")
	print("Stage77 application additions: %d checks; included once in aggregate below." % additions77)
	_clean_fixtures()
	print("Stormline tide app: %d checks, %d failures, %d durable deliveries, %d samples; headless input/scene checks, not human play." % [
		_checks, _failures, _delivered, _station_samples])
	quit(0 if _failures == 0 else 1)


func _lifecycle77(path: String) -> void:
	var app: Node = _new_chart(path)
	var sim: RefCounted = PartialSurvey77.new()
	_check77(sim.reset_expedition(State.launch_spec(_state(app))), "real saved launch envelope for snapshot fault fixture")
	app.set("sim", sim)
	app.call("_publish", 0.0)
	# Let the native containers settle before freezing pixel chart dimensions.
	await process_frame
	var original: Dictionary = sim.snapshot()
	var saved: Dictionary = _saved(path)
	var radar: Control = app.get("hud").get("_radar")
	var chart: Dictionary = radar.projection().chart
	_check77(radar.projection().survey.status == "valid", "real running survey available")
	var markers: Array = app.get("world").get("_station_markers")
	_check77(markers.size() == 2 and markers[0].visible and not markers[1].visible, "real world active A ordering")
	for snapshot: Dictionary in [{}] + SurveyCases77.invalid77():
		sim.inject77 = true
		sim.override77 = snapshot
		app.call("_publish", 0.0)
		await process_frame
		var expected: String = "incomplete" if snapshot.has("tide_survey") else "absent"
		_check77(radar.projection().survey.status == expected and radar.projection().survey.survey.is_empty(), "Main partial snapshot clears all previous radar survey fields")
		_check77(not markers[0].visible and not markers[1].visible, "Main partial snapshot hides both world stations")
		_check77(not String(app.get("hud").get("_ranges").text).contains("测站"), "no stale HUD station range")
		app.call("_on_pause_requested")
		var frozen: PackedByteArray = var_to_bytes(sim.snapshot())
		app.call("_publish", 0.0)
		_check77(app.get("screen") == "paused" and radar.projection().survey.status == expected, "paused overlay refreshes current unavailable snapshot")
		_check77(var_to_bytes(sim.snapshot()) == frozen and _saved(path) == saved, "presentation and pause cannot advance model or save")
		app.call("_on_pause_requested")
		sim.inject77 = false
		app.call("_publish", 0.0)
		_check77(radar.projection().survey.status == "valid" and radar.projection().chart == chart and markers[0].visible, "valid current snapshot fully replaces unavailable state")
	_check77(sim.snapshot() == original and _saved(path) == saved, "all fault fixtures leave real model and v1 archive unchanged")
	app.call("_on_pause_requested")
	var valid_pause: Dictionary = radar.projection()
	for repeat: int in range(3):
		app.call("_publish", 0.0)
		_check77(radar.projection() == valid_pause, "valid paused projection stays frozen")
	app.call("_on_pause_requested")
	# Active-run loss is confined to an application-state copy, then restored.
	var active: Dictionary = _state(app).duplicate(true)
	app.set("expedition_state", {})
	app.call("_publish", 0.0)
	_check77(radar.projection().survey.status == "absent" and not markers[0].visible, "loss of active run clears overlay/world")
	app.set("expedition_state", active)
	app.call("_publish", 0.0)
	app.call("_on_pause_requested")
	_press(app, "abandon")
	_press(app, "confirm")
	_check77(app.get("screen") == "dock" and radar.projection().survey.status == "absent", "actual abandon return to dock clears hidden radar")
	# Healthy dock has no reload button; exercise its supported controller action.
	app.call("_on_expedition_action", "reload", "")
	_check77(app.get("screen") == "archive" and bool(app.get("_archive").ok), "controller reload reads the real archive")
	_check77(app.get("screen") == "archive" and radar.projection().survey.status == "absent", "real reload clears survey")
	_press(app, "continue")
	_check77(_launch(app, path, "black-tide-chart-safe"), "replacement paid expedition")
	_check77(radar.projection().survey.status == "valid" and radar.projection().survey.survey.completed == 0, "replacement expedition uses fresh progress")
	app.call("_on_pause_requested")
	_press(app, "abandon")
	_press(app, "confirm")
	_press(app, "desk")
	for id: String in Sim.CONTRACTS:
		app.call("_on_contract_selected", id)
		_check77(radar.projection().survey.status == "absent", "quickplay selection clears survey: " + id)
		app.call("_on_start_requested")
		_check77(radar.projection().survey.status == "absent" and not radar.get("_snapshot").has("tide_survey"), "quickplay running has no survey: " + id)
		_check77(radar.projection().chart == Radar77.chart_geometry(app.get("sim").snapshot(), radar.size), "quickplay original geometry: " + id)
		app.call("_on_restart_requested")
		_check77(radar.projection().survey.status == "absent", "quickplay restart clears survey: " + id)
		app.call("_on_pause_requested")
		app.call("_on_briefing_requested")
	await _close(app)


func _delivery(app: Node, metrics: Dictionary, id: String) -> bool:
	var accepted: bool = super._delivery(app, metrics, id)
	var radar: Control = app.get("hud").get("_radar")
	_check77(radar.projection().survey.status == "absent" and radar.projection().survey.survey.is_empty(), "real terminal clears survey: " + String(metrics.view.phase))
	for marker: Node3D in app.get("world").get("_station_markers"):
		_check77(not marker.visible, "terminal world station hidden")
	return accepted


func _check77(ok: bool, note: String) -> void:
	additions77 += 1
	_check(ok, "Stage77 app: " + note)
