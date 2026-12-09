extends RefCounted
## Recent PUBLIC observations only. No simulation, scene, clock or disk access.
## Endpoint storm slope classifies the interval; wind change is separate context.
const CAPACITY := 9
const SAMPLE_SECONDS := 1.0
const MIN_SAMPLES := 3
const MIN_SPAN := 2.0
const MAX_GAP := 3.0
const MAX_TIME := 1.0e9
const MAX_WIND := 100.0
const STEADY_RATE := 0.005 # Storm fraction/second; equality is steady.
const EPSILON := 0.000001

var _samples: Array[Dictionary] = []
var _identity: Array = []
var _last_time := -1.0


func clear() -> void:
	_samples.clear()
	_identity.clear()
	_last_time = -1.0


func observe(snapshot: Dictionary) -> bool:
	var identity: Array = [snapshot.get("contract_id"), "", ""]
	if snapshot.has("expedition") or snapshot.has("expedition_token") or snapshot.has("offer_id"):
		identity[1] = snapshot.get("expedition_token")
		identity[2] = snapshot.get("offer_id")
		if not _identifier(identity[1]) or not _identifier(identity[2]):
			clear()
			return false
	var time: Variant = snapshot.get("time")
	var storm: Variant = snapshot.get("storm")
	var wind: Variant = snapshot.get("wind")
	if not _identifier(identity[0]) or not _number(time) or not _number(storm) or not wind is Vector2:
		clear()
		return false
	if time < 0.0 or time > MAX_TIME or not is_finite(wind.x) or not is_finite(wind.y):
		clear()
		return false
	# A new identity, rewind or observation gap starts a new interval.
	if identity != _identity or time < _last_time or (not _samples.is_empty() and time - _samples.back().time > MAX_GAP + EPSILON):
		clear()
		_identity = identity
	if time == _last_time:
		return false
	_last_time = float(time)
	if not _samples.is_empty() and time - _samples.back().time + EPSILON < SAMPLE_SECONDS:
		return false
	var bounded_wind := Vector2(clampf(wind.x, -MAX_WIND, MAX_WIND), clampf(wind.y, -MAX_WIND, MAX_WIND))
	_samples.append({"time": float(time), "storm": clampf(float(storm), 0.0, 1.0),
		"wind_speed": clampf(bounded_wind.length(), 0.0, MAX_WIND)})
	if _samples.size() > CAPACITY:
		_samples.pop_front()
	return true


func view() -> Dictionary:
	# Fresh scalar-only projections and a fresh interval: callers cannot edit history.
	var result := {"state": "insufficient", "count": _samples.size(),
		"interval": {"from": 0.0, "to": 0.0}, "span_s": 0.0,
		"storm_change_pp": 0.0, "wind_change_ms": 0.0, "rate_pp_s": 0.0}
	if _samples.is_empty():
		return result
	var first: Dictionary = _samples.front()
	var last: Dictionary = _samples.back()
	var span := clampf(last.time - first.time, 0.0, (CAPACITY - 1) * (MAX_GAP + EPSILON))
	result.interval = {"from": first.time, "to": last.time}
	result.span_s = span
	if _samples.size() < MIN_SAMPLES or span + EPSILON < MIN_SPAN:
		return result
	var change := clampf(last.storm - first.storm, -1.0, 1.0)
	var rate := clampf(change / span, -1.0, 1.0)
	result.state = "worsening" if rate > STEADY_RATE else ("easing" if rate < -STEADY_RATE else "steady")
	result.storm_change_pp = change * 100.0
	result.wind_change_ms = clampf(last.wind_speed - first.wind_speed, -MAX_WIND, MAX_WIND)
	result.rate_pp_s = rate * 100.0
	return result


static func _number(value: Variant) -> bool:
	return (value is float or value is int) and is_finite(float(value))


static func _identifier(value: Variant) -> bool:
	return value is String and not value.is_empty() and value.length() <= 128
