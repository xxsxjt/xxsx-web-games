extends RefCounted
## Memory-only evidence ledger. No scene, input, disk, model mutation or wall clock.
const MAX_EVENTS := 16
const KEEP_FIRST := 4
const KINDS := ["scan_locked", "tow_attached", "tug_collision", "cargo_collision", "overload", "rated", "risk_clear", "docked", "failed"]
const REPLAY_FIELDS := ["kind", "time", "label", "evidence", "event_id"]
const REPLAY_EVIDENCE := ["scanned", "tow_attached", "event_id", "event_id", "tension", "tension", "overload", "phase", "phase"]
const MAX_REPLAY_INTEGER_TIME := 9007199254740991
const REPLAY_SCHEMA := "stormline-voyage-events/1"

var _active := false
var _contract_id := ""
var _expedition_token: Variant = null
var _previous: Dictionary = {}
var _events: Array[Dictionary] = []
var _counts: Dictionary = {}
var _total := 0
var _notification_gap := false
var _last_event_id: Variant = null
var _has_last_event_id := false
var _start_hull: Variant = null
var _start_cargo: Variant = null
var _start_time: Variant = null
var _peak: Variant = null
var _finished := false


func clear() -> void:
	_active = false
	_contract_id = ""
	_expedition_token = null
	_previous = {}
	_events.clear()
	_counts.clear()
	_total = 0
	_notification_gap = false
	_last_event_id = null
	_has_last_event_id = false
	_start_hull = null
	_start_cargo = null
	_start_time = null
	_peak = null
	_finished = false


func begin(snapshot: Dictionary) -> void:
	clear()
	if not snapshot.get("contract_id", null) is String or snapshot.contract_id.is_empty() \
			or not _time_number(snapshot, "time"):
		return
	if snapshot.has("expedition_token") and not _valid_expedition_token(snapshot.expedition_token):
		return
	_active = true
	_contract_id = String(snapshot.contract_id)
	if snapshot.has("expedition_token"):
		_expedition_token = snapshot.expedition_token
	_previous = _sample(snapshot)
	_start_time = snapshot.time
	_start_hull = snapshot.hull if _number(snapshot, "hull") else null
	_start_cargo = snapshot.cargo_integrity if _number(snapshot, "cargo_integrity") else null
	if _valid_event_id(snapshot.get("event_id", null)):
		_last_event_id = snapshot.event_id
		_has_last_event_id = true
	_update_peak(snapshot)
	# A frozen terminal baseline has no later sample; record only its endpoint,
	# never infer earlier state edges or replay the baseline notification.
	if snapshot.get("phase", null) is String and snapshot.phase in ["success", "failed"] \
			and _valid_notification(snapshot):
		_record_terminal(snapshot, snapshot.time, snapshot.event_id if _has_last_event_id else null)


func observe(snapshot: Dictionary) -> void:
	if not _active or _finished or not snapshot.get("contract_id", null) is String \
			or snapshot.contract_id != _contract_id or not _same_expedition(snapshot) \
			or not _time_number(snapshot, "time") \
			or snapshot.time <= _previous.time or not _valid_notification(snapshot):
		return
	var time: Variant = snapshot.time
	var has_event_id := _valid_event_id(snapshot.get("event_id", null))
	var event_id: Variant = snapshot.event_id if has_event_id else null
	var fresh_event := has_event_id and (not _has_last_event_id or _event_id_after(event_id, _last_event_id))
	if fresh_event:
		if _has_last_event_id and event_id is int and _last_event_id is int:
			_notification_gap = _notification_gap or event_id - _last_event_id > 1
		_last_event_id = event_id
		_has_last_event_id = true
	# Stable within-tick order is a presentation order, not sub-tick chronology.
	if _rising(snapshot, "scanned"):
		_add("scan_locked", time, "声纳锁定", "scanned", event_id)
	if _rising(snapshot, "tow_attached"):
		_add("tow_attached", time, "挂索成功", "tow_attached", event_id)
	var message: String = snapshot.get("event", "")
	if fresh_event and snapshot.get("event_kind", "") == "collision":
		if message.begins_with("船体碰撞："):
			_add("tug_collision", time, message, "event_id", event_id)
		elif message.begins_with("舱体擦碰："):
			_add("cargo_collision", time, message, "event_id", event_id)
	var towing: bool = snapshot.get("tow_attached", null) is bool and snapshot.tow_attached
	var prior_towing: bool = _previous.get("tow_attached", null) is bool and _previous.tow_attached
	if towing and _number(snapshot, "tension"):
		var high := float(snapshot.tension) >= 1.0
		var prior_known := _number(_previous, "tension") and _previous.has("tow_attached")
		var prior_high: bool = prior_towing and prior_known and float(_previous.tension) >= 1.0
		if high and prior_known and not prior_high:
			var label := "首次过载（张力 ≥100%）" if int(_counts.get("overload", 0)) == 0 else "再次过载（张力 ≥100%）"
			_add("overload", time, label, "tension", event_id)
		elif not high and prior_high:
			_add("rated", time, "张力回到额定内（累计风险另计）", "tension", event_id)
	if towing and prior_towing and _number(snapshot, "overload") and _number(_previous, "overload") \
			and float(_previous.overload) > 0.0 and float(snapshot.overload) == 0.0:
		_add("risk_clear", time, "累计断索风险已回落至零", "overload", event_id)
	_update_peak(snapshot)
	_record_terminal(snapshot, time, event_id)
	_previous = _sample(snapshot)


## Main's authoritative terminal boundary only. Ordinary observe() keeps its
## strict chronology; no second set of same-tick state edges is inferred here.
func _reconcile_terminal(snapshot: Dictionary) -> void:
	if not _active or _finished or snapshot.get("phase") not in ["success", "failed"] \
			or not snapshot.get("contract_id") is String or snapshot.contract_id != _contract_id \
			or not _same_expedition(snapshot) or not _time_number(snapshot, "time") \
			or snapshot.time != _previous.time or not _valid_notification(snapshot):
		return
	var has_event_id: bool = _valid_event_id(snapshot.get("event_id"))
	var event_id: Variant = snapshot.event_id if has_event_id else null
	if has_event_id and (not _has_last_event_id or _event_id_after(event_id, _last_event_id)):
		if _has_last_event_id and event_id is int and _last_event_id is int:
			_notification_gap = _notification_gap or event_id - _last_event_id > 1
		_last_event_id = event_id
		_has_last_event_id = true
	_update_peak(snapshot)
	_previous = _sample(snapshot)
	_record_terminal(snapshot, snapshot.time, event_id)


func _record_terminal(snapshot: Dictionary, time: Variant, event_id: Variant) -> void:
	var phase: String = snapshot.phase if snapshot.get("phase", null) is String else ""
	if phase in ["success", "failed"]:
		_finished = true
		if phase == "success":
			_add("docked", time, "船舱稳定靠港 · 回收完成", "phase", event_id)
		else:
			var reason: String = snapshot.fail_reason if snapshot.get("fail_reason", null) is String else ""
			_add("failed", time, "失败 · " + (reason if not reason.is_empty() else "原因未记录"), "phase", event_id)


func view() -> Dictionary:
	var elapsed: Variant = _previous.time - _start_time if _active else null
	var hull_loss: Variant = _loss(_start_hull, "hull")
	var cargo_loss: Variant = _loss(_start_cargo, "cargo_integrity")
	var lines := PackedStringArray()
	for index in range(_events.size()):
		if _total > MAX_EVENTS and index == KEEP_FIRST:
			lines.append("… 中间 %d 个节点已省略 …" % (_total - _events.size()))
		var item: Dictionary = _events[index]
		lines.append("%s  %s" % [_time(item.time), item.label])
	var summary := "用时 %s · 船损 %s · 舱损 %s · 峰张 %s" % [
		_time(elapsed) if elapsed != null else "未记录", _points(hull_loss), _points(cargo_loss), _load(_peak)]
	var coverage := "锁定 %s · 挂索 %s · 已收碰撞通知 船%d/舱%d · 过载%d次" % [
		"已记录" if _counts.has("scan_locked") else "未记录", "已记录" if _counts.has("tow_attached") else "未记录",
		int(_counts.get("tug_collision", 0)), int(_counts.get("cargo_collision", 0)), int(_counts.get("overload", 0))]
	coverage += "\n仅记录公开采样/通知，碰撞通知非全部接触；同刻不分先后。"
	if _notification_gap:
		coverage += "\n通知编号曾跳号：中间通知细节未记录。"
	var replay_view := replay(_events)
	return {"active": _active, "finished": _finished, "contract_id": _contract_id,
		"elapsed": elapsed, "hull_loss": hull_loss, "cargo_loss": cargo_loss, "peak_tension": _peak,
		"events": _events.duplicate(true), "counts": _counts.duplicate(), "total_events": _total,
		"omitted_events": _total - _events.size(), "notification_gap": _notification_gap,
		"summary_text": summary, "coverage_text": coverage,
		"timeline_text": "\n".join(lines) if not lines.is_empty() else "关键节点未记录。",
		"advice_text": _advice(), "replay": replay_view, "replay_text": replay_view.text}


## Pure retained-ledger/old-review projection. Replay metadata is never trusted.
## Verification covers representation, not voyage completeness or authenticity.
static func replay(data: Variant) -> Dictionary:
	var input: Variant = data
	if input is String:
		var json := JSON.new()
		if json.parse(input) != OK or not _strict_replay_json(input):
			return _replay_result("invalid", "json")
		input = json.data
		if not input is Dictionary or not input.has("schema"):
			return _replay_result("invalid", "schema")
	var versioned: bool = input is Dictionary and input.has("schema")
	if versioned:
		# Reject unsupported versions before even reading their event representation.
		if not input.schema is String or input.schema != REPLAY_SCHEMA:
			return _replay_result("invalid", "schema")
		if not input.has("events"):
			return _replay_result("invalid", "envelope")
	var ledger: Variant = input.get("events", []) if input is Dictionary else input
	if not ledger is Array:
		return _replay_result("invalid", "ledger_type")
	if ledger.size() > MAX_EVENTS:
		return _replay_result("invalid", "event_limit")
	var events: Array[Dictionary] = []
	var encoded := PackedStringArray()
	var previous_time: Variant = null
	var previous_kind := -1
	var previous_id: Variant = null
	for entry: Variant in ledger:
		if not entry is Dictionary:
			return _replay_result("invalid", "event_type")
		if entry.size() < 4 or entry.size() > REPLAY_FIELDS.size():
			return _replay_result("invalid", "fields")
		for key: Variant in entry:
			if not key is String or key not in REPLAY_FIELDS:
				return _replay_result("invalid", "fields")
		for key: String in REPLAY_FIELDS.slice(0, 4):
			if not entry.has(key):
				return _replay_result("invalid", "fields")
		if not entry.kind is String or not entry.label is String or not entry.evidence is String:
			return _replay_result("invalid", "scalar_type")
		var kind := KINDS.find(entry.kind)
		if kind < 0 or entry.evidence != REPLAY_EVIDENCE[kind]:
			return _replay_result("invalid", "kind_evidence")
		if entry.label.is_empty() or entry.label.length() > 120:
			return _replay_result("invalid", "label_limit")
		var time: Variant = entry.time
		if versioned:
			var decoded_time: Dictionary = _decode_replay_scalar(time)
			if not decoded_time.valid:
				return _replay_result("invalid", "scalar_tag")
			time = decoded_time.value
		if not _replay_time(time):
			return _replay_result("invalid", "time")
		# Integral timestamps normalize only where integer/float equality is exact.
		# IDs retain their type and fractional floats (Stage 40 identity semantics).
		if time is float and time <= MAX_REPLAY_INTEGER_TIME and time == floor(time):
			time = int(time)
		var event_id: Variant = entry.get("event_id", null)
		if versioned:
			var decoded_id: Dictionary = _decode_replay_scalar(event_id)
			if not decoded_id.valid:
				return _replay_result("invalid", "scalar_tag")
			event_id = decoded_id.value
		if event_id != null and not _replay_number(event_id):
			return _replay_result("invalid", "event_id")
		if entry.evidence == "event_id" and event_id == null:
			return _replay_result("invalid", "event_id")
		var order_reason: String = _replay_order_reason(time, kind, event_id, previous_time, previous_kind, previous_id)
		if not order_reason.is_empty():
			return _replay_result("invalid", order_reason)
		var event := {"kind": entry.kind, "time": time, "label": entry.label,
			"evidence": entry.evidence, "event_id": event_id}
		var fields := PackedStringArray()
		for key: String in REPLAY_FIELDS:
			fields.append(JSON.stringify(key) + ":" + _replay_scalar(event[key]))
		encoded.append("{" + ",".join(fields) + "}")
		events.append(event)
		previous_time = time
		previous_kind = kind
		previous_id = event_id
	var payload := "{\"schema\":" + JSON.stringify(REPLAY_SCHEMA) + ",\"events\":[" + ",".join(encoded) + "]}"
	var result := _replay_result("empty" if events.is_empty() else "verified", "")
	result.events = events
	result.payload = payload
	if not events.is_empty():
		result.fingerprint = payload.sha256_text()
		result.text = "公开事件校验通过 · SHA-256 %s（仅保留节点）" % result.fingerprint.left(12)
	return result


static func _replay_order_reason(time: Variant, kind: int, event_id: Variant,
		previous_time: Variant, previous_kind: int, previous_id: Variant) -> String:
	if previous_time == null:
		return ""
	var previous_name: String = KINDS[previous_kind]
	if time < previous_time or previous_name in ["docked", "failed"]:
		return "chronology"
	if time == previous_time:
		var kind_name: String = KINDS[kind]
		# A newer notification starts another observation group at the same clock
		# value. Keep insertion order; KINDS orders edges only within one identity.
		if _replay_scalar(event_id) != _replay_scalar(previous_id):
			return "" if _replay_number(event_id) and _replay_number(previous_id) \
				and event_id > previous_id else "same_tick"
		# KINDS defines presentation order; exclusions concern only this adjacent pair.
		if kind <= previous_kind \
				or (previous_name == "tug_collision" and kind_name == "cargo_collision") \
				or (previous_name == "overload" and kind_name == "rated"):
			return "same_tick"
	return ""


static func _strict_replay_json(text: String) -> bool:
	# Godot's parser deliberately permits trailing commas, raw string controls and
	# loose numbers. Check strict JSON tokens as well; JSON.parse checks grammar.
	var syntax := RegEx.create_from_string(r'"(?:[^"\\\x00-\x1f]|\\(?:["\\/bfnrt]|u[0-9a-fA-F]{4}))*"|true|false|null|-?(?:0|[1-9][0-9]*)(?:\.[0-9]+)?(?:[eE][+-]?[0-9]+)?|[{}\[\]:,]|[ \t\r\n]+')
	var offset: int = 0
	var depth: int = 0
	var previous: String = ""
	var previous_scalar: bool = false
	while offset < text.length():
		var token_match: RegExMatch = syntax.search(text, offset)
		if token_match == null or token_match.get_start() != offset:
			return false
		var token: String = token_match.get_string()
		offset = token_match.get_end()
		if token[0] in [" ", "\t", "\r", "\n"]:
			continue
		if depth == 0 and not previous.is_empty():
			return false
		var scalar: bool = token not in ["{", "}", "[", "]", ":", ","]
		if scalar and previous_scalar:
			return false
		if token in ["{", "["]:
			depth += 1
		elif token in ["}", "]"]:
			if previous == ",":
				return false
			depth -= 1
		previous = token
		previous_scalar = scalar
	return depth == 0 and not previous.is_empty()


static func _decode_replay_scalar(value: Variant) -> Dictionary:
	if value == null:
		return {"valid": true, "value": null}
	var invalid := {"valid": false}
	if not value is Array or value.size() != 2 or not value[0] is String or not value[1] is String:
		return invalid
	var text: String = value[1]
	match value[0]:
		"i64":
			var negative: bool = text.begins_with("-")
			var digits: String = text.substr(1) if negative else text
			if digits.is_empty() or digits.length() > 19 \
					or (digits.length() > 1 and digits.begins_with("0")) or (negative and digits == "0"):
				return invalid
			for index in range(digits.length()):
				var code: int = digits.unicode_at(index)
				if code < 48 or code > 57:
					return invalid
			var limit: String = "9223372036854775808" if negative else "9223372036854775807"
			if digits.length() == 19 and digits > limit:
				return invalid
			return {"valid": true, "value": text.to_int()}
		"f64le":
			if text.length() != 16:
				return invalid
			for index in range(text.length()):
				var code: int = text.unicode_at(index)
				if not ((code >= 48 and code <= 57) or (code >= 65 and code <= 70) or (code >= 97 and code <= 102)):
					return invalid
			return {"valid": true, "value": text.hex_decode().decode_double(0)}
	return invalid


static func _finite_number(value: Variant) -> bool:
	# Test the Variant type before conversion; signed measurements remain valid.
	return (value is int or value is float) and is_finite(float(value))


static func _replay_number(value: Variant) -> bool:
	return _finite_number(value) and value >= 0


static func _replay_time(value: Variant) -> bool:
	# The producer uses fractional simulation seconds; never round those samples.
	# Apply the exact-integer ceiling to both representations before normalization.
	return _replay_number(value) and value <= MAX_REPLAY_INTEGER_TIME


static func _valid_notification(snapshot: Dictionary) -> bool:
	# Validate before conversion AND before consuming IDs, edges or terminal state.
	for key: String in ["event", "event_kind"]:
		if snapshot.has(key) and not snapshot[key] is String:
			return false
	if snapshot.get("event_kind", "") == "collision":
		return snapshot.has("event") and _replay_number(snapshot.get("event_id", null))
	return true


static func _replay_scalar(value: Variant) -> String:
	if value is int:
		return "[\"i64\",\"%d\"]" % value
	if value is float:
		# encode_double uses little endian; retain every bit without decimal rounding.
		var bytes := PackedByteArray()
		bytes.resize(8)
		bytes.encode_double(0, value)
		return "[\"f64le\",\"%s\"]" % bytes.hex_encode()
	return JSON.stringify(value)


static func _replay_result(status: String, reason: String) -> Dictionary:
	return {"status": status, "reason": reason, "events": [], "payload": "", "fingerprint": "",
		"text": "公开事件无法校验；原复盘保留。" if status == "invalid" else "公开事件未记录 · 暂无回放校验"}


func _advice() -> String:
	if not _active:
		return "下次：记录不足，暂不提供针对性建议。"
	var actions := PackedStringArray()
	if _counts.has("tug_collision"):
		actions.append("船体曾有碰撞通知：接近礁圈前减速并留外侧余量")
	if _counts.has("cargo_collision"):
		actions.append("舱体曾有擦碰通知：转弯给尾舱更大外弯")
	if _counts.has("overload"):
		actions.append("曾达到过载门槛：提早松油门、减小转角，必要时 F 放缆 / 3 稳索")
	if actions.is_empty():
		return "下次：继续核对船舱速度与张力后靠港；本记录不能证明最短或最佳航路。"
	return "下次可试（非失败归因）：" + "；".join(actions) + "。"


func _add(kind: String, time: Variant, label: String, evidence: String, event_id: Variant) -> void:
	assert(kind in KINDS)
	_total += 1
	_counts[kind] = int(_counts.get(kind, 0)) + 1
	_events.append({"kind": kind, "time": time, "label": label.left(120), "evidence": evidence, "event_id": event_id})
	if _events.size() > MAX_EVENTS:
		_events.remove_at(KEEP_FIRST)


func _sample(snapshot: Dictionary) -> Dictionary:
	# Retain only fixed scalar fields, never growing notices, positions or reports.
	var result := {}
	if _time_number(snapshot, "time"):
		result["time"] = snapshot.time
	for key: String in ["scanned", "tow_attached"]:
		if snapshot.get(key, null) is bool:
			result[key] = snapshot[key]
	for key: String in ["tension", "overload", "hull", "cargo_integrity"]:
		if _number(snapshot, key):
			result[key] = snapshot[key]
	return result


func _same_expedition(snapshot: Dictionary) -> bool:
	if _expedition_token != null:
		return snapshot.has("expedition_token") and _valid_expedition_token(snapshot.expedition_token) \
			and snapshot.expedition_token == _expedition_token
	# Legacy quickplay snapshots have no deployment token. They remain compatible,
	# while a token-bearing snapshot cannot switch an unbound review's identity.
	return not snapshot.has("expedition_token")


func _valid_expedition_token(value: Variant) -> bool:
	# Match StormSim's existing correlation-token representation and bounds.
	if not value is String or value.is_empty() or value.length() > 40:
		return false
	for character: String in value:
		if not character in "0123456789ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz-_:":
			return false
	return true


func _rising(snapshot: Dictionary, key: String) -> bool:
	return _previous.get(key, null) is bool and snapshot.get(key, null) is bool \
		and not _previous[key] and snapshot[key]


func _update_peak(snapshot: Dictionary) -> void:
	if _number(snapshot, "peak_tension"):
		_peak = maxf(float(_peak) if _peak != null else 0.0, float(snapshot.peak_tension))


func _loss(start: Variant, key: String) -> Variant:
	if start == null or not _number(_previous, key):
		return null
	var loss := float(start) - float(_previous[key])
	return maxf(0.0, loss) if is_finite(loss) else null


func _number(snapshot: Dictionary, key: String) -> bool:
	return _finite_number(snapshot.get(key, null))


func _time_number(snapshot: Dictionary, key: String) -> bool:
	return _replay_time(snapshot.get(key, null))


func _valid_event_id(value: Variant) -> bool:
	return _replay_number(value)


func _event_id_after(value: Variant, previous: Variant) -> bool:
	if value is int and previous is int:
		return value > previous
	if value is float and previous is float:
		return value > previous
	# ID type is part of identity: numerically equal int/float IDs stay distinct.
	return value >= previous


func _points(value: Variant) -> String:
	return "未记录" if value == null else "%.1f 点" % float(value)


func _load(value: Variant) -> String:
	return "未记录" if value == null else ("≥150%" if float(value) >= 1.5 else "%.1f%%" % (float(value) * 100.0))


func _time(value: Variant) -> String:
	if not _replay_number(value):
		return "未记录"
	if float(value) >= 1000000000000.0:
		return String.num_scientific(float(value)) + " 秒"
	var tenths := roundi(float(value) * 10.0)
	return "%02d:%02d.%d" % [floori(float(tenths) / 600.0), floori(float(tenths % 600) / 10.0), tenths % 10]
