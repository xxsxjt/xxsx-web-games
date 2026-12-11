extends SceneTree
## Standalone, deterministic checks for token-bound memory-only voyage reviews.
const Review = preload("res://src/voyage_review.gd")
var _checks: int = 0
var _failures: int = 0


func _init() -> void:
	_capture_and_recover()
	_terminal_isolation()
	_reentry_and_contract_reuse()
	_token_compatibility()
	print("Stormline Stage63 voyage review expedition isolation: %d checks, %d failures; standalone memory-only public API." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _snapshot(time: Variant = 0, token: Variant = "campaign:1") -> Dictionary:
	var sample: Dictionary = {"contract_id": "black-tide", "time": time, "event_id": 0,
		"event_kind": "", "event": "", "phase": "approach", "scanned": false,
		"tow_attached": false, "tension": 0.0, "overload": 0.0,
		"hull": 100.0, "cargo_integrity": 100.0, "peak_tension": 0.0,
		"expedition_token": token}
	return sample


func _capture_and_recover() -> void:
	var review: RefCounted = Review.new()
	var start: Dictionary = _snapshot()
	review.begin(start)
	_check(review.view().active and review.view().contract_id == "black-tide", "begin activates a valid token-bearing review")
	_check(review.get("_expedition_token") == "campaign:1",
		"begin captures the established expedition token")
	var first: Dictionary = _snapshot(1, "campaign:1")
	first.scanned = true
	first.event_id = 1
	review.observe(first)
	var accepted: Dictionary = review.view()
	_check(accepted.events.size() == 1 and accepted.events[0].kind == "scan_locked",
		"valid same-token observation is accepted")
	_check(accepted.replay.status == "verified" and accepted.replay == Review.replay(accepted.events),
		"accepted same-token event retains canonical replay output")
	var foreign_times: Array = [-1, 1, 2]
	for value: Variant in foreign_times:
		var foreign: Dictionary = _snapshot(value, "campaign:2")
		foreign.tow_attached = true
		foreign.scanned = false
		foreign.tension = 1.5
		foreign.event_id = 90
		foreign.event_kind = "collision"
		foreign.event = "船体碰撞：异次出航"
		_reject_unchanged(review, foreign, "foreign token rejected at timestamp " + str(value))
	var foreign_terminal: Dictionary = _snapshot(3, "campaign:2")
	foreign_terminal.phase = "failed"
	foreign_terminal.fail_reason = "异次出航失败"
	_reject_unchanged(review, foreign_terminal, "foreign failed terminal cannot finish active review")
	for repeat in range(3):
		_reject_unchanged(review, foreign_terminal, "repeated foreign terminal remains atomic " + str(repeat))
	var second: Dictionary = _snapshot(2, "campaign:1")
	second.tow_attached = true
	second.tension = 1.2
	second.peak_tension = 1.2
	review.observe(second)
	var after_recovery: Dictionary = review.view()
	_check(after_recovery.events.size() == 3 and after_recovery.events[1].kind == "tow_attached"
		and after_recovery.events[2].kind == "overload", "valid original-expedition observation recovers after foreign inputs")
	_check(after_recovery.replay.status == "verified" and after_recovery.replay.events == after_recovery.events,
		"replay contains only the valid original-expedition event order")
	var clean: RefCounted = Review.new()
	clean.begin(_snapshot())
	clean.observe(first)
	clean.observe(second)
	_check(review.view() == clean.view(), "interleaved rejected observations preserve the valid-only presentation and replay")
	var different_contract: Dictionary = _snapshot(3, "campaign:1")
	different_contract.contract_id = "needle-bank"
	_reject_unchanged(review, different_contract, "distinct contract remains rejected under a matching token")


func _terminal_isolation() -> void:
	var review: RefCounted = Review.new()
	review.begin(_snapshot())
	var foreign_success: Dictionary = _snapshot(1, "campaign:2")
	foreign_success.phase = "success"
	_reject_unchanged(review, foreign_success, "foreign success cannot finish original review")
	var valid_terminal: Dictionary = _snapshot(1, "campaign:1")
	valid_terminal.phase = "success"
	review.observe(valid_terminal)
	var terminal_view: Dictionary = review.view()
	_check(terminal_view.finished and terminal_view.events.size() == 1
		and terminal_view.events[0].kind == "docked", "same-token terminal retains existing terminal behavior")
	_check(terminal_view.replay.status == "verified" and Review.replay(terminal_view.replay.payload) == terminal_view.replay,
		"terminal replay payload remains canonical and round-trips")
	var after_terminal: Dictionary = _snapshot(2, "campaign:2")
	after_terminal.phase = "failed"
	_reject_unchanged(review, after_terminal, "foreign terminal after valid finish leaves the completed review unchanged")
	var repeated_same_terminal: Dictionary = _snapshot(2, "campaign:1")
	repeated_same_terminal.phase = "failed"
	_reject_unchanged(review, repeated_same_terminal, "same-token terminal precedence remains frozen after first terminal")


func _reentry_and_contract_reuse() -> void:
	var review: RefCounted = Review.new()
	review.begin(_snapshot())
	var valid: Dictionary = _snapshot(1, "campaign:1")
	valid.scanned = true
	review.observe(valid)
	var old_view: Dictionary = review.view()
	review.clear()
	_check(not review.view().active and not review.view().finished and review.view().events.is_empty()
		and review.view().counts.is_empty() and review.view().replay.status == "empty", "clear removes the previous token-bound voyage")
	var next_start: Dictionary = _snapshot(0, "campaign:2")
	review.begin(next_start)
	_check(review.view().active and review.view().contract_id == old_view.contract_id
		and review.get("_expedition_token") == "campaign:2", "same contract can begin a fresh expedition under a new token")
	var old_expedition: Dictionary = _snapshot(1, "campaign:1")
	old_expedition.scanned = true
	_reject_unchanged(review, old_expedition, "old expedition token cannot enter reused contract review")
	var new_expedition: Dictionary = _snapshot(1, "campaign:2")
	new_expedition.scanned = true
	review.observe(new_expedition)
	_check(review.view().events.size() == 1 and review.view().events[0].kind == "scan_locked",
		"new token observations are accepted after cleanup and re-entry")


func _token_compatibility() -> void:
	var review: RefCounted = Review.new()
	var malformed: Array = [null, false, 7, 0.5, "", "bad token", "x".repeat(41)]
	for value: Variant in malformed:
		var invalid_begin: Dictionary = _snapshot(0, value)
		review.begin(invalid_begin)
		_check(not review.view().active and review.view().events.is_empty(),
			"malformed begin token does not become a legacy review: " + str(value))
	var missing_begin: Dictionary = _snapshot()
	missing_begin.erase("expedition_token")
	review.begin(missing_begin)
	_check(review.view().active and review.get("_expedition_token") == null, "legacy begin without token remains supported")
	var missing_observation: Dictionary = _snapshot(1)
	missing_observation.erase("expedition_token")
	missing_observation.scanned = true
	review.observe(missing_observation)
	_check(review.view().events.size() == 1 and review.view().events[0].kind == "scan_locked",
		"legacy observation without token retains the established behavior")
	var token_switch: Dictionary = _snapshot(2, "campaign:1")
	_reject_unchanged(review, token_switch, "token-bearing observation cannot switch a legacy review identity")
	review.begin(_snapshot())
	for value: Variant in [null, false, 7, 0.5, "", "bad token", "x".repeat(41)]:
		var bad_observation: Dictionary = _snapshot(1, value)
		bad_observation.scanned = true
		_reject_unchanged(review, bad_observation, "malformed observation token is rejected: " + str(value))
	var absent: Dictionary = _snapshot(1)
	absent.erase("expedition_token")
	_reject_unchanged(review, absent, "missing token cannot enter a token-bound review")
	var equal_time: Dictionary = _snapshot(0, "campaign:1")
	_reject_unchanged(review, equal_time, "same-token equal timestamp remains subject to original chronology")
	var accepted: Dictionary = _snapshot(1, "campaign:1")
	accepted.scanned = true
	review.observe(accepted)
	_check(review.view().events.size() == 1 and review.view().elapsed == 1,
		"valid token-bound observation still advances the original chronology")


func _state(review: RefCounted) -> Dictionary:
	var state: Dictionary = {"view": review.view(), "_active": review.get("_active"),
		"_contract_id": review.get("_contract_id"), "_expedition_token": review.get("_expedition_token"),
		"_previous": review.get("_previous"),
		"_events": review.get("_events"), "_counts": review.get("_counts"), "_total": review.get("_total"),
		"_notification_gap": review.get("_notification_gap"), "_last_event_id": review.get("_last_event_id"),
		"_has_last_event_id": review.get("_has_last_event_id"), "_start_hull": review.get("_start_hull"),
		"_start_cargo": review.get("_start_cargo"), "_start_time": review.get("_start_time"),
		"_peak": review.get("_peak"), "_finished": review.get("_finished")}
	return state


func _reject_unchanged(review: RefCounted, sample: Dictionary, message: String) -> void:
	var before: Dictionary = _state(review)
	var bytes_before: PackedByteArray = var_to_bytes(before)
	review.observe(sample)
	var after: Dictionary = _state(review)
	_check(after == before and var_to_bytes(after) == bytes_before, message + ": complete state snapshot is unchanged")
	_check(after.view.events == before.view.events and after.view.counts == before.view.counts
		and after.view.total_events == before.view.total_events, message + ": events and counters are unchanged")
	_check(after.view.elapsed == before.view.elapsed and after._previous == before._previous
		and after._start_time == before._start_time, message + ": observation timestamps are unchanged")
	_check(after.view.finished == before.view.finished and after._finished == before._finished,
		message + ": terminal flags are unchanged")
	_check(after.view.replay.payload == before.view.replay.payload
		and after.view.replay.fingerprint == before.view.replay.fingerprint,
		message + ": replay payload and fingerprint are unchanged")
	_check(after.view.summary_text == before.view.summary_text and after.view.coverage_text == before.view.coverage_text
		and after.view.timeline_text == before.view.timeline_text and after.view.advice_text == before.view.advice_text,
		message + ": presentation output is unchanged")
	_check(after._last_event_id == before._last_event_id and after._has_last_event_id == before._has_last_event_id
		and after._notification_gap == before._notification_gap and after._peak == before._peak,
		message + ": notification and peak state is unchanged")


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + message)
