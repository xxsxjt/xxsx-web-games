extends SceneTree
## Real MainScene + native HUD + Store files; no driving or simulator mutations.
const MainScene = preload("res://scenes/main.tscn")
const Store = preload("res://src/expedition_store.gd")
const State = preload("res://src/expedition_state.gd")
const Records = preload("res://src/storm_records.gd")
const Sim = preload("res://src/storm_sim.gd")
const Catalog = preload("res://src/expedition_catalog.gd")
var _checks: int = 0
var _failures: int = 0
var _folder: String = ""
var _records: String = ""
var _scores: Dictionary = {}


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	_check(DisplayServer.get_name() == "headless", "application suite runs headless")
	_folder = OS.get_environment("TMP").path_join("stage70-app")
	DirAccess.make_dir_recursive_absolute(_folder)
	_records = _folder.path_join("best.json")
	var records: RefCounted = Records.new(_records)
	_check(Sim.CONTRACTS.size() == 3, "exactly three retained quickplay contracts")
	for id: String in Sim.CONTRACTS:
		for score: int in [9800, 10000]:
			_check(records.record(id, {"score": score, "time": 2.0, "grade": "S", "hull": 100.0, "peak_tension": 0.0}) == Records.NEW_BEST, "real isolated quickplay record")
	_scores = _record_bytes()
	_check(_scores.size() == 4, "primary backup and integrity sidecars captured")
	await _legacy_lifecycle()
	await _changed_source_and_active()
	await _blocked_recovery()
	_check(_record_bytes() == _scores, "all quickplay record and sidecar bytes remain identical")
	print("PASS stage70_backup_recovery_preview_app checks=%d failures=%d; native headless persistence only, no desktop play" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL stage70 app: " + note)


func _write(path: String, bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


func _record_bytes() -> Dictionary:
	var result: Dictionary = {}
	for name: String in DirAccess.get_files_at(_folder):
		if name.begins_with("best"):
			result[name] = _bytes(_folder.path_join(name))
	return result


func _inventory() -> Dictionary:
	var result: Dictionary = {}
	for name: String in DirAccess.get_files_at(_folder):
		result[name] = _bytes(_folder.path_join(name))
	return result


func _step(store: RefCounted, s: Dictionary, action: String, payload: Dictionary = {}) -> Dictionary:
	var next: Dictionary = State.act(s, action, payload)
	_check(next.ok, "ordinary State fixture action " + action)
	var saved: Dictionary = store.save_state(next.state, int(s.revision))
	_check(saved.ok and saved.state == next.state, "actual Store fixture save " + action)
	return saved.state


func _seed(path: String, damage: bool, active: bool) -> Dictionary:
	var store: RefCounted = Store.new(path)
	var s: Dictionary = State.new_campaign(damage)
	_check(store.save_state(s, -1).ok, "real initial fixture save")
	if damage:
		s = _step(store, s, "prepare_kit")
	if active:
		s = _step(store, s, "launch", {"offer_id": State.offers(s)[0].id})
	var candidate: Dictionary = s.duplicate(true)
	var candidate_bytes: PackedByteArray = _bytes(path)
	# Rotate using the actual Store, rather than fabricating a successful response.
	s = _step(store, s, "recover_interrupted" if active else "buy", {} if active else {"module_id": "sonar"})
	_check(_bytes(path + ".bak") == candidate_bytes, "real previous backup is the inspected candidate")
	_write(path, "bad A".to_utf8_buffer())
	return {"state": candidate, "bytes": candidate_bytes}


func _open(path: String) -> Node:
	var app: Node = MainScene.instantiate()
	app.set("expedition_file", path)
	app.set("records_file", _records)
	root.add_child(app)
	app.set_physics_process(false)
	app.call("_on_expedition_requested")
	_check(app.get("mode") == "expedition" and app.get("screen") == "archive", "normal expedition archive entry")
	return app


func _press(app: Node, action: String) -> void:
	var buttons: Dictionary = app.get("expedition_hud").get("_buttons")
	_check(buttons.has(action) and is_instance_valid(buttons.get(action)), "native action available: " + action)
	if buttons.has(action) and is_instance_valid(buttons[action]):
		_check(not buttons[action].disabled, "native action enabled: " + action)
		buttons[action].pressed.emit()
	await process_frame
	await process_frame


func _text(node: Node) -> String:
	var result: String = node.text + "\n" if node is Label else ""
	for child: Node in node.get_children():
		result += _text(child)
	return result


func _cleared(app: Node, note: String) -> void:
	_check(app.get("_restore_quote").is_empty() and app.get("_restore_preview_text").is_empty() and app.get("_confirmation") != "restore", note)
	_check(String(app.get("expedition_hud").get("_view").get("restore_preview", "")).is_empty(), "HUD also discards stale presentation")


func _visible(app: Node, s: Dictionary) -> void:
	var hud: Node = app.get("expedition_hud")
	var text: String = _text(hud)
	var facts: Array[String] = ["远征 %s…%s" % [String(s.campaign_id).substr(0, 8), String(s.campaign_id).right(6)],
		"档案修订 %d" % int(s.revision), "已交付 %d / 6" % s.path.size(), "海区 %d：%s" % [int(s.sector), Catalog.sector_name(int(s.sector))],
		"航段 %d / 2" % (int(s.leg) + 1), "资金 %d · 材料 %d" % [int(s.credits), int(s.parts)],
		"船体 %.1f%% · 电量 %.1f%%" % [float(s.hull), float(s.battery)], "上一份备份，可能较旧", "预览和取消不会保存"]
	for fact: String in facts:
		_check(text.contains(fact), "native visible backup fact: " + fact)
	_check(text.contains("保存破口") == s.has("damage_control"), "saved optional damage facts only when present")
	if s.has("damage_control"):
		_check(text.contains("保存破口 %.2f · 预装封堵包 %d" % [float(s.damage_control.breach), int(s.damage_control.kits)]), "actual saved breach and kits")
	_check(text.contains("含活动部署") == (s.status == "active"), "active saved deployment explicitly distinguished")
	_check(not hud.get("_view").has("quote") and not hud.get("_view").has("bytes") and hud.get("_view").restore_preview is String, "HUD receives detached presentation without comparison quote or file bytes")
	var buttons: Dictionary = hud.get("_buttons")
	_check(buttons.has("cancel") and buttons.has("confirm") and root.gui_get_focus_owner() == buttons.cancel, "explicit confirm cancel and cancel default focus")


func _legacy_lifecycle() -> void:
	var path: String = _folder.path_join("legacy.json")
	var fixture: Dictionary = _seed(path, false, false)
	DirAccess.remove_absolute(path)
	var app: Node = _open(path)
	var loaded: Dictionary = app.get("expedition_state").duplicate(true)
	var sim_bytes: PackedByteArray = var_to_bytes(app.get("sim").snapshot())
	var before: Dictionary = _inventory()
	app.call("_on_expedition_action", "confirm", "")
	_check(_inventory() == before and app.get("_expedition_error"), "confirm without a preview is rejected and writes nothing")
	await _press(app, "restore")
	_visible(app, fixture.state)
	_check(app.get("expedition_state") == loaded and _inventory() == before, "preview changes neither loaded state nor disk")
	var old_quote: Dictionary = app.get("_restore_quote").duplicate(true)
	await _press(app, "cancel")
	_cleared(app, "native Cancel clears private authorization")
	_check(_inventory() == before and app.get("expedition_state") == loaded, "cancel saves nothing")
	app.call("_on_expedition_action", "confirm", "")
	_check(_inventory() == before, "cancelled confirmation cannot be replayed")
	await _press(app, "restore")
	_check(app.get("_restore_quote") == old_quote, "unchanged sources produce stable fresh quote")
	var escape: InputEventKey = InputEventKey.new()
	escape.keycode = KEY_ESCAPE
	escape.pressed = true
	app.call("_unhandled_input", escape)
	await process_frame
	_cleared(app, "Escape follows native cancellation")
	_check(_inventory() == before, "Escape saves nothing")
	await _press(app, "restore")
	app.set("_restore_quote", {})
	await _press(app, "confirm")
	_cleared(app, "missing preview quote cannot fall back to unbound Store restore")
	_check(_inventory() == before and app.get("expedition_state") == loaded and app.get("_expedition_error"), "missing quote leaves loaded state and actual files unchanged")
	await _press(app, "restore")
	# Reload invalidates an open preview too, without adopting backup progress.
	app.call("_on_expedition_action", "reload", "")
	await process_frame
	_cleared(app, "explicit reload clears open preview")
	_check(_inventory() == before and app.get("expedition_state") == loaded, "reload does not restore backup implicitly")
	await _press(app, "restore")
	await _press(app, "confirm")
	_cleared(app, "successful confirmation consumes preview")
	_check(app.get("screen") == "archive" and app.get("expedition_state") == fixture.state and not app.get("expedition_state").has("damage_control"), "legacy restore installs only verified v1 state and remains archive")
	_check(_bytes(path) == fixture.bytes and _bytes(path + ".bak") == fixture.bytes, "legacy restore byte exact with unchanged revision")
	var restored: Dictionary = _inventory()
	app.call("_on_expedition_action", "confirm", "")
	app.call("_accept_confirmation")
	_check(_inventory() == restored and app.get("expedition_state") == fixture.state, "duplicate confirmation cannot write or reapply restoration")
	await _press(app, "continue")
	_check(app.get("screen") == "dock" and not app.get("expedition_state").has("damage_control"), "legacy Continue stays without optional extension")
	_check(var_to_bytes(app.get("sim").snapshot()) == sim_bytes and _record_bytes() == _scores, "preview recovery and Continue preserve quickplay simulation and all records")
	await _press(app, "desk")
	_cleared(app, "archive departure clears preview")
	app.queue_free()
	await process_frame


func _changed_source_and_active() -> void:
	var path: String = _folder.path_join("active.json")
	var fixture: Dictionary = _seed(path, true, true)
	var alternate_path: String = _folder.path_join("alternate.json")
	var alternate: Dictionary = _seed(alternate_path, true, true)
	var app: Node = _open(path)
	var loaded: Dictionary = app.get("expedition_state").duplicate(true)
	var sim_bytes: PackedByteArray = var_to_bytes(app.get("sim").snapshot())
	await _press(app, "restore")
	_visible(app, fixture.state)
	_check(_text(app.get("expedition_hud")).contains("另行确认中断返港") and _text(app.get("expedition_hud")).contains("预装封堵包全部损失"), "active preview explains original interrupted return requirements")
	_write(path + ".bak", alternate.bytes)
	var before: Dictionary = _inventory()
	await _press(app, "confirm")
	_cleared(app, "changed backup consumes and invalidates preview")
	_check(app.get("_expedition_conflict") and app.get("_expedition_error") and String(app.get("_expedition_notice")).contains("预览后主档或备份已变化"), "actual Store changed-source failure reaches native notice")
	_check(_inventory() == before and app.get("expedition_state") == loaded, "changed backup not adopted or restored automatically")
	_check(app.get("expedition_hud").get("_buttons").has("reload") and not app.get("expedition_hud").get("_buttons").has("restore"), "explicit reload required after source conflict")
	await _press(app, "reload")
	_check(not app.get("_expedition_conflict") and app.get("expedition_state") == loaded, "Reload acknowledges primary without adopting backup")
	await _press(app, "restore")
	_visible(app, alternate.state)
	await _press(app, "confirm")
	_check(app.get("expedition_state") == alternate.state and app.get("screen") == "archive" and _bytes(path) == alternate.bytes, "fresh review restores newly inspected active backup exactly")
	_check(var_to_bytes(app.get("sim").snapshot()) == sim_bytes, "restoration never launches or reconstructs driving")
	_check(_bytes(path + ".corrupt-" + Store._hash("bad A".to_utf8_buffer()).substr(0, 12)) == "bad A".to_utf8_buffer(), "real corrupt archive preserved")
	before = _inventory()
	await _press(app, "continue")
	_check(app.get("_confirmation") == "recover_interrupted" and _inventory() == before, "restored active backup follows original separate interrupted confirmation")
	await _press(app, "cancel")
	_check(app.get("expedition_state") == alternate.state and _inventory() == before, "interrupted-return cancel preserves restored active save")
	await _press(app, "continue")
	var expected: Dictionary = State.act(alternate.state, "recover_interrupted").state
	await _press(app, "confirm")
	_check(app.get("screen") == "dock" and app.get("expedition_state") == expected and Store.new(path).load_state().state == expected, "original interrupted return state penalties persisted once")
	_check(expected.hull == alternate.state.hull - 15.0 and expected.battery == alternate.state.battery - 20.0 and expected.pressure == alternate.state.pressure + 2 and expected.damage_control.kits == 0 and expected.damage_control.breach == alternate.state.damage_control.breach + 0.35, "original hull battery pressure breach kit penalties retained")
	_check(expected.credits == alternate.state.credits and expected.path == alternate.state.path and expected.revision == alternate.state.revision + 1, "no refund reward or delivery advancement")
	_check(_record_bytes() == _scores, "active recovery never changes quickplay records")
	app.queue_free()
	await process_frame


func _blocked_recovery() -> void:
	for kind: String in ["backup_missing", "future_primary", "archive_obstruction", "primary_replaced"]:
		var path: String = _folder.path_join(kind + ".json")
		var fixture: Dictionary = _seed(path, false, false)
		var app: Node = _open(path)
		var loaded: Dictionary = app.get("expedition_state").duplicate(true)
		if kind == "backup_missing":
			DirAccess.remove_absolute(path + ".bak")
		elif kind == "future_primary":
			_write(path, '{"format":"stormline-expedition","version":2,"state":{}}'.to_utf8_buffer())
			await _press(app, "reload")
		elif kind == "archive_obstruction":
			_write(path + ".corrupt-" + Store._hash("bad A".to_utf8_buffer()).substr(0, 12), "obstruction".to_utf8_buffer())
		await _press(app, "restore")
		if kind == "primary_replaced":
			_write(path, fixture.bytes)
		var before: Dictionary = _inventory()
		if kind in ["primary_replaced", "archive_obstruction"]:
			await _press(app, "confirm")
		_cleared(app, "unavailable/blocked/changed preview cleared: " + kind)
		_check(app.get("_expedition_error") and app.get("expedition_state") == loaded and _inventory() == before, "actual recovery failure preserves loaded state and winning source: " + kind)
		if kind == "archive_obstruction":
			_check(String(app.get("_expedition_notice")).contains("不能保留坏主档"), "actual archive failure reported outside success branch")
		elif kind == "future_primary":
			_check(String(app.get("_expedition_notice")).contains("较新的不受支持架构"), "future primary safety refusal visible")
		elif kind == "backup_missing":
			_check(String(app.get("_expedition_notice")).contains("没有可验证的远征备份"), "unavailable backup visible and no confirmation")
		else:
			_check(app.get("_expedition_conflict"), "changed valid primary yields conflict")
			await _press(app, "reload")
			_check(app.get("expedition_state") == fixture.state, "external valid progress adopted only by explicit reload")
			app.call("_on_expedition_action", "restore", "")
			_check(app.get("_expedition_error") and app.get("_confirmation") == "" and app.get("expedition_state") == fixture.state, "valid primary refuses preview and retains loaded state")
		app.queue_free()
		await process_frame
