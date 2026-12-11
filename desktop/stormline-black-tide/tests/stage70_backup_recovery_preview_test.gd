extends SceneTree
## Deterministic persistence checks; every generated artifact is in isolated /tmp.
const Store = preload("res://src/expedition_store.gd")
const State = preload("res://src/expedition_state.gd")
const HUD = preload("res://src/expedition_hud.gd")
const Catalog = preload("res://src/expedition_catalog.gd")
var _checks: int = 0
var _failures: int = 0
var _folder: String = ""
var _serial: int = 0


class StagingWriter:
	extends "res://src/expedition_store.gd"
	var mutation: String = ""
	var winner: PackedByteArray = PackedByteArray()
	var target: String = ""
	var replacement: String = ""
	var fired: bool = false

	func _write_checked(path: String, bytes: PackedByteArray) -> String:
		var error: String = super._write_checked(path, bytes)
		if error.is_empty() and path.begins_with(_path + ".tmp-") and not fired:
			fired = true
			replacement = path
			if mutation == "write_failure":
				return "deterministic replacement write failure"
			if mutation == "delete":
				DirAccess.remove_absolute(target)
			else:
				var file: FileAccess = FileAccess.open(target, FileAccess.WRITE)
				file.store_buffer(winner)
				file.close()
		return error


func _init() -> void:
	_folder = OS.get_environment("TMP").path_join("stage70-store")
	DirAccess.make_dir_recursive_absolute(_folder)
	_preview_states()
	_baseline()
	_refusals()
	_quote_rejections()
	_source_changes()
	_staging_changes()
	print("PASS stage70_backup_recovery_preview checks=%d failures=%d; persistence only" % [_checks, _failures])
	quit(0 if _failures == 0 else 1)


func _check(ok: bool, note: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		print("FAIL stage70 store: " + note)


func _path() -> String:
	_serial += 1
	return _folder.path_join("case-%d.json" % _serial)


func _write(path: String, bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _bytes(path: String) -> PackedByteArray:
	return FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else PackedByteArray()


func _inventory() -> Dictionary:
	var result: Dictionary = {}
	for name: String in DirAccess.get_files_at(_folder):
		result[name] = _bytes(_folder.path_join(name))
	for name: String in DirAccess.get_directories_at(_folder):
		result[name + "/"] = true
	return result


func _step(store: RefCounted, state: Dictionary, action: String, payload: Dictionary = {}) -> Dictionary:
	var change: Dictionary = State.act(state, action, payload)
	_check(change.ok, "legal fixture action " + action)
	var saved: Dictionary = store.save_state(change.state, int(state.revision))
	_check(saved.ok and saved.state == change.state, "real Store-produced fixture " + action)
	return saved.state


func _fixture(path: String, damage: bool = false, kind: String = "dock", missing: bool = false) -> Dictionary:
	var writer: RefCounted = Store.new(path)
	var state: Dictionary = State.new_campaign(damage)
	_check(writer.save_state(state, -1).ok, "fixture initial real save")
	if damage:
		state = _step(writer, state, "prepare_kit")
	if kind == "active":
		state = _step(writer, state, "launch", {"offer_id": State.offers(state)[0].id})
	elif kind == "retreated":
		state = _step(writer, state, "retreat")
	var bytes: PackedByteArray = _bytes(path)
	_write(path + ".bak", bytes)
	if missing:
		DirAccess.remove_absolute(path)
	else:
		_write(path, "bad A".to_utf8_buffer())
	return {"state": state.duplicate(true), "bytes": bytes}


func _expected_text(s: Dictionary) -> String:
	var names: Dictionary = {"dock": "船坞", "active": "航行中（已保存出航）", "retreated": "已撤退终局"}
	var text: String = "远征 %s…%s\n档案修订 %d · 已交付 %d / 6\n海区 %d：%s · 航段 %d / 2\n状态：%s\n资金 %d · 材料 %d\n船体 %.1f%% · 电量 %.1f%%" % [
		String(s.campaign_id).substr(0, 8), String(s.campaign_id).right(6), int(s.revision), s.path.size(), int(s.sector), Catalog.sector_name(int(s.sector)), int(s.leg) + 1, names[s.status], int(s.credits), int(s.parts), float(s.hull), float(s.battery)]
	if s.has("damage_control"):
		text += "\n保存破口 %.2f · 预装封堵包 %d" % [float(s.damage_control.breach), int(s.damage_control.kits)]
	if s.status == "active":
		text += "\n含活动部署：恢复后须选择继续并另行确认中断返港；船体 -15、电量 -20、压力 +2，不退航费、不发奖，不恢复驾驶帧。"
		if s.has("damage_control"):
			text += " 中断救援破口另 +0.35，预装封堵包全部损失。"
	return text + "\n\n这是上一份备份，可能较旧；此处仅显示该备份实际保存的进度。预览和取消不会保存。确认前将重新核对来源；若有变化，请重读后重新查看。"


func _preview_states() -> void:
	for damage: bool in [false, true]:
		for kind: String in ["dock", "active", "retreated"]:
			for missing: bool in [false, true]:
				var path: String = _path()
				var fixture: Dictionary = _fixture(path, damage, kind, missing)
				var store: RefCounted = Store.new(path)
				var before: Dictionary = _inventory()
				var preview: Dictionary = store.preview_backup_restore()
				_check(preview.ok and preview.ready and preview.state == fixture.state, "validated detached state for missing/corrupt and each status/extension")
				var expected: Dictionary = {"primary_exists": not missing, "primary_size": -1 if missing else 5,
					"primary_digest": "" if missing else Store._hash("bad A".to_utf8_buffer()),
					"backup_size": fixture.bytes.size(), "backup_digest": Store._hash(fixture.bytes)}
				_check(preview.quote == expected and not preview.has("bytes"), "quote covers exact existence size SHA256 without raw bytes")
				_check(HUD.backup_restore_text(preview.state) == _expected_text(fixture.state), "exact readable backup facts and truthful previous-backup notice")
				_check(HUD.backup_restore_text(preview.state).contains("保存破口") == damage, "extension displayed only if actually saved")
				for repeat in range(3):
					var again: Dictionary = store.preview_backup_restore()
					_check(again == preview and _inventory() == before, "repeated preview has stable state quote bytes and inventory")
				_check(not store.get("_observed"), "preview never creates an observation baseline")
				preview.state.history.append({"detached": true})
				preview.state.owned.append("detached")
				if damage:
					preview.state.damage_control.kits = 99
				preview.quote.backup_digest = "mutated"
				_check(store.preview_backup_restore().state == fixture.state and store.preview_backup_restore().quote == expected, "all nested returned data and quotes are independent")
				var restored: Dictionary = store.restore_backup(expected)
				_check(restored.ok and restored.state == fixture.state and restored.state.revision == fixture.state.revision, "quoted restore installs exact state without revision increment")
				_check(_bytes(path) == fixture.bytes and _bytes(path + ".bak") == fixture.bytes, "byte-exact replacement and unchanged backup")
				if not missing:
					_check(_bytes(path + ".corrupt-" + String(expected.primary_digest).substr(0, 12)) == "bad A".to_utf8_buffer(), "corrupt primary archived verbatim")
				var stable: Dictionary = _inventory()
				_check(not store.restore_backup(expected).ok and _inventory() == stable, "duplicate quoted confirmation cannot write again")
				_check(not store.restore_backup().ok and _inventory() == stable, "legacy no-argument API still refuses valid primary")
	# Preserve the no-argument successful API too.
	var path: String = _path()
	var fixture: Dictionary = _fixture(path)
	_check(Store.new(path).restore_backup().ok and _bytes(path) == fixture.bytes, "legacy no-argument restore still succeeds")


func _baseline() -> void:
	var path: String = _path()
	_fixture(path)
	var store: RefCounted = Store.new(path)
	store.load_state()
	var digest: String = store.get("_digest")
	_check(store.preview_backup_restore().ok and store.get("_digest") == digest, "ready preview preserves pre-existing corrupt-primary observation")
	_write(path, "bad B".to_utf8_buffer())
	var before: Dictionary = _inventory()
	for repeat in range(3):
		var result: Dictionary = store.preview_backup_restore()
		_check(not result.ok and result.conflict and not result.has("quote") and not result.ready, "observed same-length primary conflict is honored")
		_check(store.get("_digest") == digest and _inventory() == before, "failed preview cannot acknowledge conflicting primary or write")
	_check(store.restore_backup().conflict, "legacy recovery also retains original observation")


func _refusals() -> void:
	for kind: String in ["missing_backup", "bad_backup", "future_backup", "invalid_state", "valid_primary", "primary_directory", "over_capacity", "future", "large_future"]:
		var path: String = _path()
		var fixture: Dictionary = _fixture(path)
		match kind:
			"missing_backup": DirAccess.remove_absolute(path + ".bak")
			"bad_backup": _write(path + ".bak", PackedByteArray([0xff, 0xfe]))
			"future_backup": _write(path + ".bak", '{"format":"stormline-expedition","version":2,"state":{}}'.to_utf8_buffer())
			"invalid_state": _write(path + ".bak", '{"format":"stormline-expedition","version":1,"state":{}}'.to_utf8_buffer())
			"valid_primary": _write(path, fixture.bytes)
			"primary_directory":
				DirAccess.remove_absolute(path)
				DirAccess.make_dir_absolute(path)
			"over_capacity": _write(path, "x".repeat(Store.RECOVERY_MAX_BYTES + 1).to_utf8_buffer())
			"future", "large_future":
				_write(path, ('{"format":"stormline-expedition","version":2,"state":{"future":true},"extra":true}' + (" ".repeat(Store.MAX_BYTES) if kind == "large_future" else "")).to_utf8_buffer())
		var before: Dictionary = _inventory()
		var store: RefCounted = Store.new(path)
		var result: Dictionary = store.preview_backup_restore()
		_check(not result.ok and not result.ready and result.state.is_empty() and not result.has("quote") and not String(result.message).is_empty(), "clear fail-closed preview: " + kind)
		_check(not store.get("_observed") and _inventory() == before, "blocked preview has no baseline or artifacts: " + kind)
		if kind in ["future", "large_future"]:
			_check(result.reason == "primary_newer_schema" and store.restore_backup().reason == "primary_newer_schema", "Stage56 newer envelope guard including above v1 size cap")
		_check(not store.restore_backup().ok and _inventory() == before, "existing recovery refusal preserved: " + kind)
	var path: String = _path()
	var fixture: Dictionary = _fixture(path)
	var large: PackedByteArray = "x".repeat(Store.MAX_BYTES + 1).to_utf8_buffer()
	_write(path, large)
	var store: RefCounted = Store.new(path)
	var before: Dictionary = _inventory()
	var preview: Dictionary = store.preview_backup_restore()
	_check(preview.ok and preview.quote.primary_size == large.size() and _inventory() == before, "bounded oversized corrupt primary may be previewed read-only")
	_check(store.restore_backup(preview.quote).ok and _bytes(path) == fixture.bytes, "bounded oversized quoted recovery succeeds")
	_check(_bytes(path + ".corrupt-" + Store._hash(large).substr(0, 12)) == large, "bounded oversized archive is byte-exact")
	path = _path()
	_fixture(path)
	store = Store.new(path)
	preview = store.preview_backup_restore()
	var archive: String = path + ".corrupt-" + String(preview.quote.primary_digest).substr(0, 12)
	_write(archive, "other archive winner".to_utf8_buffer())
	before = _inventory()
	var failed: Dictionary = store.restore_backup(preview.quote)
	_check(not failed.ok and String(failed.message).contains("不能保留坏主档") and _inventory() == before, "quoted recovery preserves archive obstruction and all sources")


func _quote_rejections() -> void:
	var path: String = _path()
	_fixture(path)
	var store: RefCounted = Store.new(path)
	var quote: Dictionary = store.preview_backup_restore().quote
	var malformed: Array = [{}, null, [], ["legacy_restore"], true, "quote", {"primary_exists": true}]
	for key: String in quote:
		var removed: Dictionary = quote.duplicate(true)
		removed.erase(key)
		malformed.append(removed)
		var wrong: Dictionary = quote.duplicate(true)
		wrong[key] = "wrong" if not quote[key] is String else 12
		malformed.append(wrong)
	for delta: Dictionary in [{"extra": true}, {"primary_size": 5.0}, {"backup_size": 0}, {"backup_digest": "g".repeat(64)}, {"primary_exists": false}, {"primary_digest": ""}, {"primary_size": Store.RECOVERY_MAX_BYTES + 1}]:
		var value: Dictionary = quote.duplicate(true)
		value.merge(delta, true)
		malformed.append(value)
	var before: Dictionary = _inventory()
	for value: Variant in malformed:
		var result: Dictionary = store.restore_backup(value)
		_check(not result.ok and result.state.is_empty() and String(result.message).length() > 0, "explicit malformed/empty/mismatching quote cannot select legacy path")
		_check(_inventory() == before, "bad quote cannot create recovery artifacts")
	_check(not store.get("_observed"), "malformed quote refused before observation")


func _source_changes() -> void:
	var producer: String = _path()
	var produced: Dictionary = _fixture(producer)
	for kind: String in ["primary_replace", "primary_same_length", "primary_delete", "primary_create", "backup_replace", "backup_same_length", "backup_delete", "backup_corrupt"]:
		var path: String = _path()
		var fixture: Dictionary = _fixture(path, false, "dock", kind == "primary_create")
		var store: RefCounted = Store.new(path)
		store.load_state()
		var preview: Dictionary = store.preview_backup_restore()
		match kind:
			"primary_replace", "primary_create": _write(path, produced.bytes)
			"primary_same_length": _write(path, "bad B".to_utf8_buffer())
			"primary_delete": DirAccess.remove_absolute(path)
			"backup_replace": _write(path + ".bak", produced.bytes)
			"backup_same_length":
				var changed: String = fixture.bytes.get_string_from_utf8().replace(String(fixture.state.campaign_id), "0".repeat(24) if fixture.state.campaign_id != "0".repeat(24) else "1".repeat(24))
				_check(changed.to_utf8_buffer().size() == fixture.bytes.size(), "same-length backup replacement fixture")
				_write(path + ".bak", changed.to_utf8_buffer())
			"backup_delete": DirAccess.remove_absolute(path + ".bak")
			"backup_corrupt": _write(path + ".bak", "x".repeat(fixture.bytes.size()).to_utf8_buffer())
		var before: Dictionary = _inventory()
		var result: Dictionary = store.restore_backup(preview.quote)
		_check(not result.ok and result.conflict and result.state.is_empty(), "preview-to-confirm change is a conflict: " + kind)
		_check(_inventory() == before, "quote checked before archive/staging writes preserves winner: " + kind)


func _staging_changes() -> void:
	var producer: String = _path()
	var produced: Dictionary = _fixture(producer)
	for source: String in ["primary", "backup", "archive"]:
		for mutation: String in ["replace", "delete"]:
			var path: String = _path()
			_fixture(path)
			var store: RefCounted = StagingWriter.new(path)
			var preview: Dictionary = store.preview_backup_restore()
			var archive: String = path + ".corrupt-" + String(preview.quote.primary_digest).substr(0, 12)
			var target: String = path if source == "primary" else (path + ".bak" if source == "backup" else archive)
			store.set("mutation", mutation)
			store.set("winner", produced.bytes)
			store.set("target", target)
			var other: String = path + ".tmp-other-attempt"
			_write(other, "other attempt".to_utf8_buffer())
			var result: Dictionary = store.restore_backup(preview.quote)
			_check(store.get("fired") and not result.ok and result.conflict, "final source/archive recheck catches deterministic staging change: " + source + mutation)
			_check(not FileAccess.file_exists(String(store.get("replacement"))) and _bytes(other) == "other attempt".to_utf8_buffer(), "only this attempt's replacement is removed")
			_check(_bytes(target) == produced.bytes if mutation == "replace" else not FileAccess.file_exists(target), "winning source bytes/deletion preserved")
			if source != "primary":
				_check(_bytes(path) == "bad A".to_utf8_buffer(), "failed final recheck never replaces primary")
			if source != "backup":
				_check(_bytes(path + ".bak") != PackedByteArray() and Store.new(path + ".bak").load_state().ok, "unmodified backup preserved valid")
			if source != "archive":
				_check(_bytes(archive) == "bad A".to_utf8_buffer(), "verified archive can remain after conflict; no rollback claim")
	var path: String = _path()
	_fixture(path, false, "dock", true)
	var store: RefCounted = StagingWriter.new(path)
	var quote: Dictionary = store.preview_backup_restore().quote
	store.set("target", path)
	store.set("winner", produced.bytes)
	_check(store.restore_backup(quote).conflict and _bytes(path) == produced.bytes, "missing-primary race preserves newly created valid winner")
	path = _path()
	_fixture(path)
	store = StagingWriter.new(path)
	quote = store.preview_backup_restore().quote
	store.set("mutation", "write_failure")
	var failed: Dictionary = store.restore_backup(quote)
	_check(not failed.ok and String(failed.message).contains("deterministic replacement write failure") and not FileAccess.file_exists(String(store.get("replacement"))), "staging failure reports actual I/O cause and cleans replacement")
