extends "res://tests/stage65_voyage_review_terminal_bootstrap_app_test.gd"
## Fault injection at observer boundaries only. Sim and saved outcomes stay real.
var _stage69_app_checks: int = 0


class TerminalObserver69:
	extends "res://src/voyage_segments.gd"

	func observe(public: Dictionary) -> void:
		if public.get("phase") in ["success", "failed"] and not _active.is_empty():
			var provisional: Dictionary = public.duplicate(true)
			provisional.merge({"phase": "return", "hull": 50.0, "battery": 100.0,
				"wind": Vector2.ZERO, "storm": 0.0}, true)
			super.observe(provisional)
		super.observe(public)


class TerminalReview69:
	extends "res://src/voyage_review.gd"
	var tested_equal: bool = false

	func observe(snapshot: Dictionary) -> void:
		if snapshot.get("phase") in ["success", "failed"] and not _finished:
			var provisional: Dictionary = snapshot.duplicate(true)
			provisional.merge({"phase": "return", "hull": 50.0, "cargo_integrity": 50.0,
				"event_kind": "", "event": ""}, true)
			super.observe(provisional)
			tested_equal = _previous.time == snapshot.time
		super.observe(snapshot)


func _drive(app: Node, navigate: bool, manual: bool) -> Dictionary:
	var start: Dictionary = app.get("sim").snapshot()
	var ref: RefCounted = app.get("voyage_reference")
	var observer := TerminalObserver69.new()
	var original: RefCounted = ref.get("_whole")
	for key: String in ["_active", "_records", "_serial", "_identity", "_time"]:
		var value: Variant = original.get(key)
		observer.set(key, value.duplicate(true) if value is Dictionary or value is Array else value)
	ref.set("_whole", observer)
	var review := TerminalReview69.new()
	review.begin(start)
	app.set("review", review)
	var measured: Dictionary = await super._drive(app, navigate, manual)
	var terminal: Dictionary = measured.view
	var result: Dictionary = app.get("review").view()
	_assert_app69(review.tested_equal and result.finished, "formal main reconciles review after an equal-time nonterminal")
	_assert_app69(result.elapsed == terminal.time - start.time and result.hull_loss == maxf(0.0, float(start.hull) - float(terminal.hull)) and result.cargo_loss == maxf(0.0, float(start.cargo_integrity) - float(terminal.cargo_integrity)), "review measurements use real terminal hull and cargo")
	_assert_app69(result.events.back().kind == ("docked" if terminal.phase == "success" else "failed") and result.events.back().time == terminal.time, "real terminal endpoint retained once")
	_assert_app69(result.replay.status == "verified" and TerminalReview.replay(result.replay.payload) == result.replay, "natural event payload remains canonical")
	_assert_app69(app.get("sim").snapshot() == terminal and _record_bytes() == _original_records, "boundary fixtures leave real simulation and scores untouched")
	var candidate: Dictionary = ref.get("_candidate")
	var reference: Dictionary = ref.view().reference if candidate.is_empty() else candidate.reference
	# Stage57 deliberately rejects the first capture; its inherited native retry
	# and measurement assertions verify this same observer after _drive returns.
	if not reference.is_empty() and reference.token == terminal.expedition_token:
		_assert_app69(reference.whole.end.hull == terminal.hull and reference.whole.end.battery == terminal.battery and reference.whole.end.wind == terminal.wind and reference.whole.end.storm == terminal.storm, "reference terminal supersedes provisional same-time endpoint")
	print("APP STAGE69 phase=%s equal_terminal=%s checks=%d" % [terminal.phase, review.tested_equal, _stage69_app_checks])
	return measured


func _assert_app69(ok: bool, note: String) -> void:
	_stage69_app_checks += 1
	_check(ok, "Stage69 app: " + note)
