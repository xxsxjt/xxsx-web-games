extends "res://tests/expedition_app_test.gd"
## Deterministic cue routing plus real main/Sim/Store debrief integration.
## Damaged archives and simultaneous-condition fixtures are explicitly synthetic.
const Audio = preload("res://src/storm_audio.gd")
const TERMINALS := ["docked", "snap", "timeout", "hull_lost", "cargo_lost", "power_lost", "collision", "flooded"]
const CAUSES := ["snap", "hull", "cargo", "power_lost", "timeout", "flooded"]
const KINDS := ["snap", "collision", "collision", "power_lost", "timeout", "flooded"]


func _run() -> void:
	if DisplayServer.get_name() != "headless":
		quit(1)
		return
	_folder = OS.get_environment("TEMP").path_join("stormline-flooding-audio-fixtures")
	if not _check(_folder.is_absolute_path() and DirAccess.make_dir_recursive_absolute(_folder) == OK, "isolated absolute temporary fixtures"):
		quit(1)
		return
	_records = _folder.path_join("best.json")
	var records := Records.new(_records)
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "seed isolated quickplay score")
	_original_records = _record_bytes()
	_test_routes()
	_test_precedence()
	await _test_clips()
	await _flooding_app(_folder.path_join("first.json"))
	await _flooding_app(_folder.path_join("second.json"))
	await _legacy_app(_folder.path_join("legacy.json"))
	_check(_record_bytes() == _original_records and Keys.all_released(), "all three quickplay scores/sidecars and input state preserved")
	_clean_fixtures()
	print("Stormline flooding terminal audio: %d checks, %d failures; real flooded debrief/Store and Dummy playback; no listening or GUI test." % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _event(kind: String = "flooded", id: int = 3, screen_name: String = "debrief", phase: String = "failed") -> Dictionary:
	return {"event_id": id, "event_kind": kind, "screen": screen_name, "phase": phase}


func _test_routes() -> void:
	var audio := Audio.new()
	audio.present({}, DT)
	audio._play_cue("flooded", true)
	audio._play_cue("unknown", true)
	audio._silence()
	_check(audio.get_child_count() == 0 and audio._cue == null, "empty/null headless presentation and playback are safe")
	for kind: String in TERMINALS:
		audio._take_cue(_event("", 0, "running", "approach"))
		_check(audio._is_terminal(kind, "failed"), "existing terminal classification plus flooding: " + kind)
		var source := _event(kind)
		var before := source.duplicate(true)
		_check(audio._take_cue(source) == kind and audio._terminal_seen, "first terminal routes once: " + kind)
		for screen_name: String in ["running", "debrief", "paused", "debrief"]:
			_check(audio._take_cue(_event(kind, 3, screen_name)) == "", "same terminal snapshot cannot replay: " + kind + "/" + screen_name)
		audio._silence()
		_check(audio._take_cue(_event(kind, 4)) == "", "silence and a fresh notification ID cannot replay terminal: " + kind)
		_check(audio._take_cue(_event(kind, 2)) == "" and audio._take_cue(_event(kind, 5)) == "", "stale terminal ID cannot re-arm terminal: " + kind)
		_check(source == before, "cue selection does not mutate snapshot: " + kind)
	_check(not audio._is_terminal("collision", "return") and not audio._is_terminal("denied", "failed") and not audio._is_terminal("", "failed"), "minor and missing notifications remain nonterminal")
	for boundary: String in ["briefing", "dock", "archive", "running", "paused"]:
		audio._take_cue(_event("", 0, boundary, "approach"))
		_check(not audio._terminal_seen, "fresh/nonterminal lifecycle resets latch: " + boundary)
		_check(audio._take_cue(_event()) == "flooded", "later independent flooding re-arms: " + boundary)
	for muted_value: bool in [true, false]:
		audio.present(_event("", 0, "running", "approach"), DT)
		var muted_event := _event()
		muted_event["muted"] = muted_value
		audio.present(muted_event, DT)
		_check(audio._terminal_seen and audio._seen_event == 3 and audio.get_child_count() == 0, "headless/mute consumes terminal without allocating players")
		audio._notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
		_check(audio._take_cue(_event("flooded", 4)) == "", "focus loss cannot re-arm consumed flooding")
	audio._take_cue(_event("", 0, "running", "approach"))
	_check(audio._take_cue(_event("scan_locked", 1, "running", "approach")) == "scan_locked"
		and audio._take_cue(_event("tow_attached", 2, "running", "return")) == "tow_attached", "ordinary event edges keep routing")
	_check(audio._take_cue(_event("flooded", 3, "running")) == "flooded"
		and audio._take_cue(_event("flooded", 3)) == "", "running-to-debrief is a single terminal transition")
	audio.free()


func _test_precedence() -> void:
	var audio := Audio.new()
	for index in CAUSES.size():
		for reverse: bool in [false, true]:
			var sim := Sim.new()
			var order: Array = [CAUSES[index], "flooded"] if reverse else ["flooded", CAUSES[index]]
			for cause: String in order:
				sim._request_failure(cause)
			sim._resolve_failures()
			var view: Dictionary = sim.snapshot()
			view["screen"] = "debrief"
			audio._take_cue(_event("", 0, "running", "approach"))
			_check(view.phase == "failed" and view.event_kind == KINDS[index], "simulator owns flooding precedence in both request orders")
			_check(audio._take_cue(view) == KINDS[index], "audio routes the selected simulator kind without recalculating failures")
			var frozen := sim.snapshot()
			audio.present(view, DT)
			_check(sim.step(DT, {"throttle": 1.0}) == frozen, "audio and later physics cannot replace locked terminal")
	var seed := State.new_campaign(true)
	seed.damage_control.breach = 2.5
	var launched: Dictionary = State.act(seed, "launch", {"offer_id": "black-tide-survey-safe"})
	_check(launched.ok, "explicit damaged model fixture launches through existing State")
	for cause: String in ["hull", "cargo", "power_lost", "timeout", "flooded"]:
		var sim := Sim.new()
		_check(sim.reset_expedition(State.launch_spec(launched.state)), "physical concurrent-condition fixture accepts unchanged v1 spec")
		sim._damage.water = 100.0
		match cause:
			"hull": sim.hull = 0.0
			"cargo": sim.cargo_integrity = 0.0
			"power_lost": sim.battery = 0.001
			"timeout": sim.mission_time = float(sim.contract.deadline) - DT * 0.5
		var view: Dictionary = sim.step(DT, {"power": 1})
		var expected: String = "collision" if cause in ["hull", "cargo"] else cause
		_check(view.phase == "failed" and view.event_kind == expected and view.damage_control.water == 100.0, "physical flooding coexists with original higher-priority failure: " + cause)
		view["screen"] = "debrief"
		audio._take_cue(_event("", 0, "running", "approach"))
		_check(audio._take_cue(view) == expected, "physical winner reaches terminal cue selection: " + cause)
	audio.free()


func _test_clips() -> void:
	var audio := Audio.new()
	var other := Audio.new()
	root.add_child(audio)
	audio._ensure_audio()
	other._ensure_audio()
	var clips: Dictionary = audio._cues
	for kind: String in TERMINALS:
		_check(clips.get(kind) is AudioStreamWAV, "registered cue lookup: " + kind)
	var clip: AudioStreamWAV = clips.get("flooded") as AudioStreamWAV
	if _check(clip != null, "dedicated flooding PCM exists"):
		_check(clip.data == other._cues.flooded.data, "registered flooding synthesis is reproducible")
		_check(clip.format == AudioStreamWAV.FORMAT_16_BITS and clip.mix_rate == Audio.MIX_RATE and not clip.stereo, "flooding uses established mono PCM representation")
		_check(clip.loop_mode == AudioStreamWAV.LOOP_DISABLED and clip.data.size() > 0 and clip.data.size() < 2 * Audio.MIX_RATE, "flooding cue is finite, subsecond and nonlooping")
		var peak := 0
		for offset in range(0, clip.data.size(), 2):
			peak = maxi(peak, absi(clip.data.decode_s16(offset)))
		_check(peak > 100 and peak < 32767, "flooding PCM is audible data without hard clipping")
		for kind: String in TERMINALS:
			if kind != "flooded":
				_check(clip.data != clips[kind].data, "flooding cue is distinct from " + kind)
		audio._play_cue("flooded", true)
		_check(audio._cue.playing and audio._cue.stream == clip and audio._terminal_cue, "existing playback abstraction accepts flooding with Dummy driver")
		var gain: float = audio._cue.volume_db
		audio._play_cue("denied", false)
		_check(audio._cue.stream == clip and audio._cue.volume_db == gain, "minor cue cannot interrupt critical flooding cue or change gain")
		audio._silence()
		_check(not audio._cue.playing and not audio._terminal_cue, "existing silence stops flooding playback")
	_check(audio.get_child_count() == 4 and other.get_child_count() == 4, "cue registration adds no parallel players")
	other.free()
	audio.queue_free()
	await process_frame


func _flooding_app(path: String) -> void:
	# A valid damaged v1 archive fixture; the voyage starts dry and fills naturally.
	var seed := State.new_campaign(true)
	var store := Store.new(path)
	store.load_state()
	_check(store.save_state(seed, -1).ok, "seed canonical fresh archive using real Store")
	# Store deliberately accepts only canonical revision zero on first creation.
	# This later revision is a synthetic previously damaged dock fixture.
	seed.revision = 1
	seed.damage_control.breach = 2.5
	_check(store.save_state(seed, 0).ok, "seed valid damaged revision through real Store CAS")
	var app := _open(path)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "continue")
	if not _launch(app, path, "black-tide-survey-safe"):
		await _close(app)
		return
	var active: Dictionary = _state(app).duplicate(true)
	var sound: Node = app.get("sound")
	_check(not sound.get("_terminal_seen"), "paid fresh expedition has no consumed terminal")
	var reference := Sim.new()
	_check(reference.reset_expedition(State.launch_spec(active)), "reference reconstructs the exact saved departure")
	var mismatch := 0
	var controls := {"power": 1}
	for tick in ceili(float(reference.contract.deadline) / DT) + 1:
		var expected: Dictionary = reference.step(DT, controls)
		app.call("_advance_simulation", DT, controls)
		if app.get("sim").snapshot() != expected:
			mismatch += 1
		if app.get("screen") != "running":
			break
	var terminal: Dictionary = app.get("sim").snapshot()
	_check(mismatch == 0 and terminal == reference.snapshot(), "every real application tick and terminal exactly matches unchanged simulator")
	_check(terminal.phase == "failed" and terminal.event_kind == "flooded" and terminal.damage_control.water == 100.0
		and terminal.hull > 0.0 and terminal.battery > 0.0 and terminal.time < terminal.deadline, "natural water threshold resolves flooding before other losses")
	_check(app.get("screen") == "debrief" and app.get("_terminal") == terminal
		and _texts(_desk(app)).contains(String(terminal.fail_reason)), "real terminal snapshot reaches existing debrief and original flooding text")
	_check(sound.get("_terminal_seen") and sound.get("_seen_event") == terminal.event_id and sound.get("_cue") == null, "real publish consumes flooded terminal through headless audio path without a player")
	var expected_settlement: Dictionary = State.act(active, "settle", {"token": terminal.expedition_token, "snapshot": terminal})
	_check(expected_settlement.ok and _same_resources(_state(app), expected_settlement.state)
		and _same_resources(_saved(path), expected_settlement.state), "audio preserves original settlement projection and stored v1 resources within existing JSON roundtrip tolerance")
	_check(_state(app) == _saved(path) and FileAccess.get_file_as_bytes(path) == store._encode(expected_settlement.state),
		"settlement has exactly the original rule projection's encoded bytes and canonical readback")
	var saved := FileAccess.get_file_as_bytes(path)
	var backup := FileAccess.get_file_as_bytes(path + ".bak")
	for refresh in 12:
		app.call("_present_expedition")
		app.call("_publish", DT)
		app.call("_advance_simulation", DT, {"pump_pressed": true})
		_check(sound.get("_terminal_seen") and app.get("sim").snapshot() == terminal and app.get("_terminal") == terminal, "duplicate presentation and terminal ticks preserve one consumed outcome")
	_redraw(app)
	_check(FileAccess.get_file_as_bytes(path) == saved and FileAccess.get_file_as_bytes(path + ".bak") == backup
		and _record_bytes() == _original_records, "repeated debrief/audio presentation leaves main, backup, records and sidecars byte-identical")
	_press(app, "dock")
	_check(not sound.get("_terminal_seen") and app.get("_terminal").is_empty(), "real return-to-dock clear lifecycle re-arms terminal guard")
	await _close(app)


func _legacy_app(path: String) -> void:
	var store := Store.new(path)
	store.load_state()
	_check(store.save_state(State.new_campaign(), -1).ok, "seed original v1 without damage-control extension")
	var bytes := FileAccess.get_file_as_bytes(path)
	var app := _open(path)
	Keys.edge(app.get_viewport(), KEY_X)
	_press(app, "continue")
	_check(FileAccess.get_file_as_bytes(path) == bytes and not _state(app).has("damage_control"), "legacy continue remains byte-preserving without implicit extension")
	if _launch(app, path, "black-tide-survey-safe"):
		var before := FileAccess.get_file_as_bytes(path)
		var sim = app.get("sim")
		for tick in 60:
			app.call("_advance_simulation", DT, {"power": 1})
		_check(not sim.snapshot().has("damage_control") and not sim.snapshot().has("energy_budget")
			and FileAccess.get_file_as_bytes(path) == before, "legacy driving/audio keeps original no-extension/save behavior")
	await _close(app)
	for id: String in Sim.CONTRACTS:
		var sim := Sim.new()
		sim.reset(id)
		var audio := Audio.new()
		var before := sim.snapshot()
		audio.present(before, DT)
		_check(sim.snapshot() == before and not before.has("damage_control") and audio.get_child_count() == 0, "quickplay snapshot stays read-only and extension-free: " + id)
		audio.free()
