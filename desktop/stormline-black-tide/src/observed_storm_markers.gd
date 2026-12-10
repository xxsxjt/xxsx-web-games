extends RefCounted
## Explicit public samples only; no nodes, simulation, input, disk or clock.
const CAPACITY := 12
const Trends = preload("res://src/storm_marker_trends.gd")
const FIELDS := ["expedition_token", "contract_id", "offer_id", "phase", "time", "position", "storm", "wind", "event"]
const POLICY := "仅本航内存 · 最多12点，第13点淘汰最旧点；同一模拟时刻只记一次。"
var _identity: Array = []
var _records: Array[Dictionary] = []
var _sequence := 0
var _last_time := -1.0
var _trends = Trends.new()
var _trend_records: Array[Dictionary] = []


func clear() -> void:
	_identity.clear()
	_records.clear()
	_sequence = 0
	_last_time = -1.0
	_trends.clear()
	_trend_records.clear()


## The sole full-snapshot boundary. Never copies unknown/hidden fields.
static func sample(public: Variant) -> Dictionary:
	var result: Dictionary = {}
	if not public is Dictionary:
		return result
	for key: String in FIELDS:
		if public.has(key):
			result[key] = public[key]
	return result


static func normalize(value: Variant) -> Dictionary:
	if not value is Dictionary or value.size() != FIELDS.size():
		return {}
	for key: String in FIELDS:
		if not value.has(key):
			return {}
	for key: String in ["expedition_token", "contract_id", "offer_id"]:
		if not _text(value[key], 128) or value[key].is_empty() or value[key] != value[key].strip_edges():
			return {}
	if value.phase not in ["approach", "return"] or not _number(value.time) or value.time < 0.0 or value.time > 1.0e9:
		return {}
	if not _number(value.storm) or value.storm < 0.0 or value.storm > 1.0:
		return {}
	for key: String in ["position", "wind"]:
		if not value[key] is Vector2 or not value[key].is_finite():
			return {}
	var position: Vector2 = value.position
	var wind: Vector2 = value.wind
	if absf(position.x) > 1.0e7 or absf(position.y) > 1.0e7 or absf(wind.x) > 100.0 or absf(wind.y) > 100.0:
		return {}
	if not _text(value.event, 120):
		return {}
	return {"expedition_token": value.expedition_token, "contract_id": value.contract_id, "offer_id": value.offer_id,
		"phase": value.phase, "time": float(value.time) + 0.0, "position": position + Vector2.ZERO,
		"storm": float(value.storm) + 0.0, "wind": wind + Vector2.ZERO, "event": value.event.strip_edges()}


func begin(value: Variant) -> bool:
	var point := normalize(value)
	if point.is_empty():
		return false
	clear()
	_identity = _voyage(point)
	_last_time = point.time
	return true


## Both arguments are narrow samples. The caller supplies its CURRENT public
## snapshot, so a stale queued observation cannot acquire a current position.
## Rejection/duplicates leave every owned field unchanged, including sequence.
func record(value: Variant, current: Variant, mode := "expedition", screen := "running", focused := true) -> String:
	if mode != "expedition" or screen != "running" or not focused or _identity.is_empty():
		return "rejected"
	var point := normalize(value)
	var now := normalize(current)
	if point.is_empty() or now.is_empty() or point != now or _voyage(point) != _identity or point.time < _last_time:
		return "rejected"
	if not _records.is_empty() and point.time == _last_time:
		return "duplicate" if _same_sample(point, _records.back()) else "rejected"
	_sequence += 1
	_last_time = point.time
	point.erase("phase")
	point["sequence"] = _sequence
	_records.append(point)
	var evicted: bool = _records.size() > CAPACITY
	if evicted:
		_records.pop_front()
	_trend_records = _trends.observe(_records, true)
	return "evicted" if evicted else "recorded"


func view() -> Dictionary:
	var records := _records.duplicate(true)
	records.sort_custom(precedes)
	var lines := PackedStringArray()
	for index in records.size():
		var point: Dictionary = records[index]
		lines.append("#%d · %.2fs · 船位(东,南) %.2f, %.2fm\n风暴 %.1f%% · 风(东,南) %.2f, %.2fm/s · %s\n%s" % [
			point.sequence, point.time, point.position.x, point.position.y, point.storm * 100.0,
			point.wind.x, point.wind.y, point.event if not point.event.is_empty() else "无公开事件通知",
			Trends.describe(_trend_records[index])])
	var text := "观测风暴标记 / %d/12 · 已淘汰%d\n%s\n%s" % [records.size(), maxi(0, _sequence - CAPACITY), POLICY,
		"\n".join(lines) if not lines.is_empty() else "暂无标记；驾驶中按 O 或原生按钮记录当前船位。"]
	return {"records": records, "count": records.size(), "evicted": maxi(0, _sequence - CAPACITY), "text": text,
		"trends": _trend_records.duplicate(true)}


static func precedes(a: Dictionary, b: Dictionary) -> bool:
	# Sequence breaks equal-time ties; coordinates and dictionary order do not.
	return a.time < b.time or (a.time == b.time and a.sequence < b.sequence)


static func _same_sample(point: Dictionary, previous: Dictionary) -> bool:
	var comparable := point.duplicate()
	comparable.erase("phase")
	var retained := previous.duplicate()
	retained.erase("sequence")
	return comparable == retained


static func _voyage(point: Dictionary) -> Array:
	return [point.expedition_token, point.contract_id, point.offer_id]


static func _number(value: Variant) -> bool:
	return (value is int or value is float) and is_finite(float(value))


static func _text(value: Variant, limit: int) -> bool:
	if not value is String or value.length() > limit:
		return false
	for index in value.length():
		var code: int = value.unicode_at(index)
		if code < 32 or (code >= 127 and code <= 159) or code in [0x00ad, 0x061c, 0x180e, 0xfeff] or (code >= 0x200b and code <= 0x200f) or (code >= 0x2028 and code <= 0x202e) or (code >= 0x2060 and code <= 0x206f) or (code >= 0xfff9 and code <= 0xfffb):
			return false
	return true
