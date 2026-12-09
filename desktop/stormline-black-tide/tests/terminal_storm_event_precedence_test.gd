extends SceneTree
## Synthetic simultaneous-condition fixtures; no rendered or human play.
const Sim = preload("res://src/storm_sim.gd")
const Review = preload("res://src/voyage_review.gd")
const Harbor = preload("res://tests/terminal_priority_fixture.gd")
const MainScene = preload("res://scenes/main.tscn")
const DT := 1.0 / 60.0
const CAUSES := ["snap", "hull", "cargo", "power_lost", "timeout", "flooded"]
const KINDS := ["snap", "collision", "collision", "power_lost", "timeout", "flooded"]
const REASONS := ["拖缆持续过载后断裂。", "船体耐久归零，拖船失去动力。", "回收舱破损，任务终止。",
	"电量耗尽，任务终止。", "风暴窗口关闭，拖船必须撤离。", "舱底进水达到 100%，拖船失去浮力。"]
var _checks := 0
var _failures := 0
var _orders := 0
var _canonical: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		printerr("FAIL: terminal storm precedence requires --headless")
		quit(1)
		return
	_orders_of([], CAUSES)
	_check(_orders == 1956 and _canonical.size() == 63, "all nonempty subsets and request orders are exercised")
	_resolution_boundaries()
	_step_boundaries()
	_locked_entry_points()
	_physical_steps()
	_reset_and_success()
	await _presentation()
	print("Stormline terminal storm event precedence: %d checks, %d failures; %d request permutations, physical snap/reef fixtures, deterministic replay and native HUD; no human play." % [_checks, _failures, _orders])
	quit(0 if _failures == 0 else 1)


func _orders_of(prefix: Array, remaining: Array) -> void:
	if not prefix.is_empty():
		_order_case(prefix)
	for cause: String in remaining:
		var rest := remaining.duplicate()
		rest.erase(cause)
		_orders_of(prefix + [cause], rest)


func _order_case(order: Array) -> void:
	_orders += 1
	var sim := Sim.new()
	var review := Review.new()
	review.begin(sim.snapshot())
	sim.mission_time = DT
	var winner := CAUSES.size()
	var mask := 0
	for cause: String in order:
		winner = mini(winner, CAUSES.find(cause))
		mask |= 1 << CAUSES.find(cause)
		sim._request_failure(cause)
		sim._request_failure(cause)
	_check(sim.phase == "approach" and sim.fail_reason.is_empty() and sim.event_id == 0,
		"requests do not publish a provisional terminal")
	_check(sim._pending_failures.size() == order.size(), "duplicate requests retain distinct conditions once")
	var candidates: Dictionary = sim._pending_failures.duplicate()
	sim._emit("patched", "选择前的信息通知")
	sim._resolve_failures()
	_check(sim._terminal_event_locked and sim._pending_failures == candidates,
		"resolution locks the terminal without discarding or rewriting the requested diagnostics")
	var terminal := sim.snapshot().duplicate(true)
	_check(terminal.phase == "failed" and terminal.event_kind == KINDS[winner]
		and terminal.fail_reason == REASONS[winner] and terminal.report.is_empty(), "explicit precedence selects the expected failure")
	_check(terminal.event_id == 2 and terminal.event == REASONS[winner]
		and terminal.notice == terminal.fail_reason and terminal.objective == terminal.fail_reason,
		"notification fields and objective identify the selected terminal")
	review.observe(terminal)
	var ledger := review.view()
	_check(ledger.events.size() == 1 and ledger.events[0].kind == "failed"
		and ledger.events[0].label == "失败 · " + REASONS[winner] and ledger.events[0].event_id == terminal.event_id,
		"review retains authoritative wording and notification identity")
	_check(ledger.replay.status == "verified" and Review.replay(ledger.events) == ledger.replay,
		"terminal event reconstructs the same verified replay")
	if not _canonical.has(mask):
		_canonical[mask] = {"snapshot": terminal, "replay": ledger.replay}
	_check(terminal == _canonical[mask].snapshot, "reversed requests produce identical complete snapshots")
	_check(ledger.replay == _canonical[mask].replay, "reversed requests produce identical replay bytes and fingerprints")
	var diagnostics: Dictionary = sim._pending_failures.duplicate()
	var expiry: float = sim._notice_until
	for cause: String in CAUSES:
		sim._request_failure(cause)
		sim._fail("后续失败不得替换", "collision")
		sim._emit("collision", "后续接触不得替换")
		sim._emit("patched", "后续信息不得替换")
		sim._resolve_failures()
	sim._update_docking(DT)
	_check(sim.snapshot() == terminal and sim._notice_until == expiry and sim._pending_failures == diagnostics,
		"repeated terminal, informational and docking attempts preserve selected fields and diagnostics")
	_check(sim.step(1.0, {"throttle": 1.0, "tow_pressed": true}) == terminal,
		"subsequent steps preserve all impact, resource and event fields")
	# The terminal lock remains authoritative even if a late caller changes phase.
	sim.phase = "approach"
	var locked_terminal := sim.snapshot().duplicate(true)
	sim._fail("迟到失败不得改写终局", "late_failure")
	_check(sim.snapshot() == locked_terminal and sim._notice_until == expiry,
		"terminal lock preserves the full snapshot and notice expiry independently of phase")


func _resolution_boundaries() -> void:
	for initial_phase: String in ["approach", "return", "success", "failed"]:
		var sim := Sim.new()
		sim.phase = initial_phase
		var before := sim.snapshot().duplicate(true)
		for _attempt in range(3):
			sim._resolve_failures()
		_check(sim.snapshot() == before and sim._pending_failures.is_empty() and not sim._terminal_event_locked,
			"empty resolution preserves live and already-terminal states")
		for unknown: String in ["", "unknown", "HULL", " snap", "snap "]:
			sim._request_failure(unknown)
		sim._resolve_failures()
		_check(sim.snapshot() == before and sim._pending_failures.is_empty(),
			"unknown and empty causes cannot publish an event or enter diagnostics")
		if initial_phase in ["success", "failed"]:
			sim._request_failure("hull")
			sim._resolve_failures()
			sim._update_docking(DT)
			_check(sim.step(DT, {"throttle": 1.0}) == before and sim._pending_failures == {"hull": true},
				"terminal phase alone still rejects failure, docking and physics without clearing diagnostics")
	var direct := Sim.new()
	direct._emit("", "")
	var notice := direct.snapshot().duplicate(true)
	direct._resolve_failures()
	_check(direct.snapshot() == notice and direct.event_id == 1 and not direct._terminal_event_locked,
		"an empty informational notification is accepted without selecting a terminal")
	direct._fail("", "")
	var terminal := direct.snapshot().duplicate(true)
	direct._fail("later", "unknown")
	direct._emit("patched", "later")
	_check(direct.phase == "failed" and direct.event_id == 2 and direct.fail_reason.is_empty()
		and direct.event_kind.is_empty() and direct.snapshot() == terminal and direct._terminal_event_locked,
		"direct failure keeps accepted empty wording and kind and still locks exactly once")


func _step_boundaries() -> void:
	for delta: float in [0.0, -DT, -1.0, INF, -INF, NAN]:
		var sim := Sim.new()
		for cause: String in CAUSES:
			sim._request_failure(cause)
		var before := sim.snapshot().duplicate(true)
		var candidates: Dictionary = sim._pending_failures.duplicate()
		_check(sim.step(delta, {"throttle": "full", "steer": null, "reel": Vector2.ONE, "power": "tow"}) == before
			and sim._pending_failures == candidates and sim._notice_until == 0.0 and not sim._terminal_event_locked,
			"rejected time cannot partially advance physics, clear candidates or publish a terminal")
		sim._resolve_failures()
		_check(sim.phase == "failed" and sim.fail_reason == REASONS[0] and sim.event_id == 1,
			"explicit resolution after rejected time retains the original precedence")
	var fields := ["hull", "cargo_integrity", "battery", "deadline"]
	for index in range(fields.size()):
		var field: String = fields[index]
		for boundary: float in [0.0, -DT]:
			var sim := Sim.new()
			var neutral := Sim.new()
			for fixture: Sim in [sim, neutral]:
				if field == "deadline":
					fixture.contract = fixture.contract.duplicate(true)
					fixture.contract.deadline = boundary
				else:
					fixture.set(field, boundary)
			var terminal := sim.step(DT, {"throttle": "full", "steer": null, "reel": Vector2.ONE, "power": "tow", "unknown": true})
			_check(terminal.phase == "failed" and terminal.event_kind == KINDS[index + 1]
				and terminal.fail_reason == REASONS[index + 1] and terminal.event_id == 1,
				"zero and negative resource or deadline values retain the existing failure condition")
			_check(terminal == neutral.step(DT),
				"accepted malformed controls and unknown keys match neutral input at the terminal boundary")


func _locked_entry_points() -> void:
	for ending: String in ["failed", "success"]:
		for late_phase: String in ["approach", "return"]:
			var sim := Sim.new()
			Harbor.prepare(sim, "black-tide")
			if ending == "failed":
				sim._request_failure("hull")
				sim._resolve_failures()
			else:
				for _tick in range(60):
					sim.step(DT, Harbor.CONTROLS)
			_check(sim.phase == ending and sim._terminal_event_locked, "fixture reaches an authoritative terminal")
			sim.phase = late_phase
			var before := sim.snapshot().duplicate(true)
			var candidates: Dictionary = sim._pending_failures.duplicate()
			var expiry: float = sim._notice_until
			_check(sim.step(DT, {"throttle": 1.0, "scan": true, "tow_pressed": true}) == before
				and sim._pending_failures == candidates and sim._notice_until == expiry,
				"terminal lock freezes physics and diagnostics even after a late phase mutation")
			sim._update_docking(DT)
			sim._resolve_failures()
			_check(sim.snapshot() == before and sim._pending_failures == candidates and sim._notice_until == expiry,
				"terminal lock freezes docking, report and resolver independently of phase")


func _fixture(id: String, remaining_hull: float, remaining_battery: float) -> RefCounted:
	var sim := Sim.new()
	sim.reset(id)
	sim.contract = sim.contract.duplicate(true)
	# Deliberately synthetic geometry, not a natural route or production map.
	sim.contract.hazards = [{"position": Vector2(1.0, 0.0), "radius": 0.5, "name": "终局测试礁", "kind": "reef"}]
	sim.contract.deadline = DT * 0.5
	sim.position = Vector2.ZERO
	sim.velocity = Vector2(5.0, 0.0)
	sim.cargo_position = Vector2(-60.0, 0.0)
	sim.cargo_velocity = Vector2.ZERO
	sim.scanned = true
	sim.tow_attached = true
	sim.phase = "return"
	sim.rope_length = Sim.ROPE_MIN
	sim.overload = 0.999
	sim.hull = remaining_hull
	sim.cargo_integrity = 0.05
	sim.battery = remaining_battery
	return sim


func _physical_steps() -> void:
	for id: String in Sim.CONTRACTS:
		for remaining_hull: float in [100.0, 0.05]:
			for remaining_battery: float in [100.0, 0.001]:
				var baseline: Dictionary = {}
				var baseline_replay: Dictionary = {}
				for iteration in range(3):
					var sim: Variant = _fixture(id, remaining_hull, remaining_battery)
					var before: Dictionary = sim.snapshot().duplicate(true)
					var review := Review.new()
					review.begin(before)
					var terminal: Dictionary = sim.step(DT, {"throttle": 0.8})
					review.observe(terminal)
					var ledger := review.view()
					_check(terminal.phase == "failed" and terminal.event_kind == "snap" and terminal.fail_reason == REASONS[0],
						"real overload and reef share a tick but snap remains authoritative")
					_check(terminal.overload == 1.0 and not terminal.tow_attached and terminal.tension == 1.5
						and terminal.cargo_integrity == 0.0, "overload retains cable detach, tension and cargo damage")
					_check(terminal.hull < before.hull and sim._tug_impact_at == terminal.time
						and sim._collision_notice_at == terminal.time and terminal.position.distance_to(Vector2(1.0, 0.0)) >= 2.049,
						"post-snap reef impact retains damage, push-out and impact cooldowns")
					_check(terminal.battery == maxf(0.0, remaining_battery - (0.13 + 0.8 * 0.40) * DT),
						"final-step draw preserves detached-cable resource arithmetic")
					_check(sim._pending_failures.has_all(["snap", "cargo", "timeout"])
						and sim._pending_failures.has("hull") == (terminal.hull == 0.0)
						and sim._pending_failures.has("power_lost") == (terminal.battery == 0.0),
						"real secondary terminal conditions remain bounded diagnostics")
					_check(terminal.event_id == 3 and terminal.event == REASONS[0] and terminal.notice == REASONS[0],
						"overload, reef and final notice produce a coherent terminal notification")
					_check(ledger.counts.get("failed", 0) == 1 and ledger.counts.get("tug_collision", 0) == 0
						and ledger.events.back().label == "失败 · " + REASONS[0] and ledger.replay.status == "verified",
						"review and replay identify snap rather than a spurious public collision")
					if iteration == 0:
						baseline = terminal.duplicate(true)
						baseline_replay = ledger.replay.duplicate(true)
					_check(terminal == baseline and ledger.replay == baseline_replay,
						"identical state and inputs reproduce snapshot, replay bytes and fingerprint")
					var prior := ledger.duplicate(true)
					review.observe(sim.step(DT, {"scan": true}))
					_check(review.view() == prior, "terminal review cannot duplicate the retained ending")


func _reset_and_success() -> void:
	_check(Sim.CONTRACTS.size() == 3, "quickplay remains exactly three contracts")
	for id: String in Sim.CONTRACTS:
		var sim: Variant = _fixture(id, 0.05, 0.001)
		sim.step(DT)
		sim.reset(id)
		_check(sim._pending_failures.is_empty() and not sim._terminal_event_locked and sim.event_id == 0
			and sim.event_kind.is_empty() and sim.fail_reason.is_empty(), "new voyage clears candidates, terminal lock and failure fields")
		sim._emit("scan_locked", "新航次通知")
		_check(sim.event_id == 1 and sim.event_message == "新航次通知", "reset re-enables ordinary notifications")
		Harbor.prepare(sim, id)
		for tick in range(60):
			sim.step(DT, Harbor.CONTROLS)
		var success: Dictionary = sim.snapshot().duplicate(true)
		_check(success.phase == "success" and success.event_kind == "docked" and success.fail_reason.is_empty()
			and not success.report.is_empty() and sim._pending_failures.is_empty(), "legacy successful docking is preserved")
		var expiry: float = sim._notice_until
		sim._emit("collision", "不得替换成功")
		sim._fail(REASONS[0], "snap")
		sim._request_failure("snap")
		sim._resolve_failures()
		sim._update_docking(DT)
		_check(sim.snapshot() == success, "successful event, report and impact fields are immutable")
		sim.phase = "return"
		var locked_terminal: Dictionary = sim.snapshot().duplicate(true)
		sim._fail("迟到失败不得改写成功", "late_failure")
		_check(sim.snapshot() == locked_terminal and sim._notice_until == expiry,
			"successful terminal lock preserves the full snapshot, report and notice expiry independently of phase")
		var review := Review.new()
		sim.reset(id)
		review.begin(sim.snapshot())
		var fresh: Dictionary = sim.step(DT)
		review.observe(fresh)
		_check(fresh.phase == "approach" and fresh.event_id == 0 and sim._pending_failures.is_empty()
			and review.view().events.is_empty(), "new idle voyage and review contain no stale terminal")


func _presentation() -> void:
	var app := MainScene.instantiate()
	app.set("records_file", "user://stage-42-isolated-best.json")
	root.add_child(app)
	await process_frame
	app.set_process(false)
	app.set_physics_process(false)
	app.call("_on_start_requested")
	var sim: Variant = _fixture("black-tide", 0.05, 0.001)
	app.set("sim", sim)
	app.get("review").begin(sim.snapshot())
	app.call("_advance_simulation", DT, {"throttle": 0.8})
	var hud: Variant = app.get("hud")
	var reviewed: Dictionary = app.get("review").view()
	_check(app.get("screen") == "debrief" and hud.get("_result_title").text == "任务失败",
		"production main enters failure debrief on the actual multi-failure step")
	_check(hud.get("_result_message").text == REASONS[0] and hud.get("_review_timeline").text == reviewed.timeline_text
		and reviewed.timeline_text.contains(REASONS[0]), "native debrief and review show authoritative snap wording")
	_check(hud.get("_review_coverage").text.contains(reviewed.replay_text) and reviewed.replay.status == "verified",
		"native HUD displays the authoritative replay verification")
	var terminal: Dictionary = sim.snapshot().duplicate(true)
	terminal.screen = "running"
	hud.present(terminal)
	_check(hud.get("_notice").text == REASONS[0], "storm cockpit uses the same authoritative event")
	_check(not FileAccess.file_exists("user://stage-42-isolated-best.json"), "failure does not write a quickplay record")
	app.queue_free()
	await process_frame


func _check(ok: bool, message: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + message)
