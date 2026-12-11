extends "res://tests/stage57_terminal_voyage_capture_app_test.gd"
## Keep the complete retained terminal/reference app scenarios and assertions.
## Bootstrap from their real success/failure snapshots; never inject Sim state.
const BootstrapReview = preload("res://src/voyage_review.gd")
var _bootstrap_checks: int = 0


func _run() -> void:
	await super._run()
	print("Stormline Stage65 terminal bootstrap app additions: %d checks; retained terminal/reference app counts include these additions; no GUI play." % _bootstrap_checks)


func _drive(app: Node, navigate: bool, manual: bool) -> Dictionary:
	var measured: Dictionary = await super._drive(app, navigate, manual)
	var terminal: Dictionary = app.get("sim").snapshot()
	var input_bytes: PackedByteArray = var_to_bytes(terminal)
	var original: RefCounted = app.get("review")
	var original_bytes: PackedByteArray = var_to_bytes(original.view())
	var voyage_bytes: PackedByteArray = _protected_bytes(app)
	var disk: Dictionary = _bytes(String(app.get("expedition_file")))
	var bootstrap := BootstrapReview.new()
	bootstrap.begin(terminal)
	app.set("review", bootstrap)
	var result: Dictionary = bootstrap.view()
	_bootstrap_check(result.active and result.finished and terminal == measured.view, "real terminal snapshot bootstraps immediately")
	_bootstrap_check(result.contract_id == terminal.contract_id and result.elapsed == 0.0, "real expedition identity and terminal-only duration")
	_bootstrap_check(result.events.size() == 1 and result.total_events == 1, "real snapshot contributes exactly one endpoint")
	_bootstrap_check(result.events[0] == original.view().events.back(), "bootstrap endpoint exactly matches natural review terminal event")
	_bootstrap_check(result.replay.status == "verified" and BootstrapReview.replay(result.replay.payload) == result.replay, "real terminal payload roundtrips")
	var stable: PackedByteArray = var_to_bytes(result)
	bootstrap.observe(terminal)
	app.call("_present_expedition")
	app.call("_publish", 0.0)
	app.call("_advance_simulation", DT, {"throttle": 1.0})
	_bootstrap_check(var_to_bytes(app.get("review").view()) == stable, "real stopped application keeps completed bootstrap frozen")
	_bootstrap_check(var_to_bytes(app.get("sim").snapshot()) == input_bytes, "bootstrap and presentation preserve real terminal simulation")
	_bootstrap_check(_protected_bytes(app) == voyage_bytes and _bytes(String(app.get("expedition_file"))) == disk, "reference, pending settlement, state and disk stay unchanged")
	app.set("review", original)
	app.call("_present_expedition")
	app.call("_publish", 0.0)
	_bootstrap_check(var_to_bytes(original.view()) == original_bytes and _protected_bytes(app) == voyage_bytes, "retained harness resumes with its untouched original full review")
	return measured


func _protected_bytes(app: Node) -> PackedByteArray:
	return var_to_bytes([_state(app), _ref(app), _segments(app), app.get("_pending"),
		app.get("_terminal"), app.get("voyage_reference").get("_candidate")])


func _bootstrap_check(condition: bool, label: String) -> void:
	_bootstrap_checks += 1
	_check(condition, "Stage65 " + label)
