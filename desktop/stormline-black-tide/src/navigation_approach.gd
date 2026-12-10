extends RefCounted
## O(1), public endpoint range observation. No scene, clock, input or disk access.
const INTERVAL_SECONDS: float = 1.0
var _identity: Dictionary = {}
var _previous: Dictionary = {}
var _baseline: Dictionary = {}
var _interval: Dictionary = {}
var _minimum: float = 0.0
var _reason: String = "unselected"


func clear() -> void:
	_identity = {}
	_reset_samples("unselected")


## Only an accepted selection may establish (or re-establish) identity.
func begin(route: Variant, index: Variant, target: Variant, ship: Variant, stamp: Variant) -> void:
	clear()
	if not _valid_identity(route, index, target):
		_invalidate_target()
		return
	_identity = {"route_id": String(route), "index": int(index), "target": Vector2(target)}
	observe(route, index, target, ship, stamp)


func observe(route: Variant, index: Variant, target: Variant, ship: Variant, stamp: Variant) -> void:
	if _identity.is_empty():
		return
	if not _matches_identity(route, index, target):
		_invalidate_target()
		return
	if not _point(ship) or not (stamp is int or stamp is float) or not is_finite(float(stamp)):
		_reset_samples("sample")
		return
	var time: float = float(stamp)
	var offset: Vector2 = Vector2(target) - Vector2(ship)
	var distance: float = offset.length()
	if not offset.is_finite() or not is_finite(distance):
		_reset_samples("arithmetic")
		return
	if not _previous.is_empty():
		if time == _previous.time and ship == _previous.position:
			return
		var step: float = time - float(_previous.time)
		if not is_finite(step) or step <= 0.0:
			_reset_samples("clock")
			return
	var sample: Dictionary = {"time": time, "range_m": distance}
	if _baseline.is_empty():
		_baseline = sample.duplicate()
		_minimum = distance
	else:
		var elapsed: float = time - float(_baseline.time)
		var age: float = 0.0 if _interval.is_empty() else time - float(_interval.end_time)
		if not is_finite(elapsed) or elapsed <= 0.0 or not is_finite(age) or age < 0.0:
			_reset_samples("arithmetic")
			return
		if elapsed >= INTERVAL_SECONDS:
			var change: float = float(_baseline.range_m) - distance
			var closing: float = change / elapsed
			if not is_finite(change) or not is_finite(closing):
				_reset_samples("arithmetic")
				return
			_interval = {"closing_mps": closing, "duration_s": elapsed, "end_time": time}
			_baseline = sample.duplicate()
		_minimum = minf(_minimum, distance)
	_previous = {"position": ship, "time": time, "range_m": distance}
	_reason = ""


## Read only: age advances exclusively with accepted simulation observations.
func view() -> Dictionary:
	if _previous.is_empty():
		return {"state": "unselected" if _reason == "unselected" else "unavailable", "reason": _reason,
			"text": "距变未建立 · 请选点" if _reason == "unselected" else (
				"距变不可用 · 请重新选点" if _reason == "target" else "距变不可用 · 等待有效船位／模拟时刻")}
	var result: Dictionary = _identity.duplicate(true)
	result.merge({"state": "collecting", "minimum_m": _minimum,
		"text": "距变采集中（需≥1秒） · 最小船距 %sm" % _number(_minimum, 1)})
	if not _interval.is_empty():
		var rate: float = float(_interval.closing_mps)
		var age: float = float(_previous.time) - float(_interval.end_time)
		result.merge({"state": "measured", "closing_mps": rate, "duration_s": _interval.duration_s, "age_s": age,
			"text": "上次距变 %s%sm/s · %ss区间／%ss前\n最小船距 %sm · 实测距离变化，仍须手动 B" % [
				"接近 +" if rate > 0.0 else ("远离 −" if rate < 0.0 else "持平 "),
				_number(absf(rate), 2), _number(float(_interval.duration_s), 2), _number(age, 2), _number(_minimum, 1)]}, true)
	return result


func _reset_samples(reason: String) -> void:
	_previous = {}
	_baseline = {}
	_interval = {}
	_minimum = 0.0
	_reason = reason


func _invalidate_target() -> void:
	_identity = {}
	_reset_samples("target")


static func _valid_identity(route: Variant, index: Variant, target: Variant) -> bool:
	if not route is String or not index is int:
		return false
	return not String(route).is_empty() and int(index) >= 0 and int(index) < 3 and _point(target)


func _matches_identity(route: Variant, index: Variant, target: Variant) -> bool:
	return _valid_identity(route, index, target) and route == _identity.route_id \
		and index == _identity.index and target == _identity.target


static func _point(value: Variant) -> bool:
	return value is Vector2 and Vector2(value).is_finite()


static func _number(value: float, decimals: int) -> String:
	if value > 0.0 and value < pow(10.0, -decimals):
		return "<" + ("0.1" if decimals == 1 else "0.01")
	return ("%.1f" if decimals == 1 else "%.2f") % value
