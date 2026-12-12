extends RefCounted
## Only Stage 44 public records: sequence, voyage identity, time and position.
## No storm centers are implied: position is the recorded ship position.
const CAPACITY := 12
const STATIONARY_MPS := 0.05
const RADIAL_MPS := 0.05
var _previous: Dictionary = {}


func clear() -> void:
	_previous.clear()


func retained_count() -> int:
	return _previous.size()


## Input order is presentation order. Oversized input keeps its last 12 rows,
## matching the marker FIFO. Disappearance removes the baseline immediately.
## ordered_series consumes the existing ship-observation FIFO: voyage identity
## is its stable series key, sequence is strictly increasing order metadata.
## Legacy callers retain independently updated, sequence-identified markers.
## Replay retained FIFO rows so their measurements survive presentation refresh;
## its oldest row is neutral once its predecessor leaves the bounded window.
func observe(records: Variant, ordered_series: bool = false) -> Array[Dictionary]:
	if not records is Array:
		clear()
		return []
	var points: Array[Dictionary] = []
	var counts: Dictionary = {}
	for index in range(maxi(0, records.size() - CAPACITY), records.size()):
		var raw: Variant = records[index]
		var id: int = _id(raw)
		counts[id] = int(counts.get(id, 0)) + 1
		points.append(_normalize(raw))
	var next: Dictionary = {}
	var result: Array[Dictionary] = []
	var references: Array[Dictionary] = []
	var series_previous: Dictionary = {}
	if ordered_series and points.size() == 1 and not _previous.is_empty():
		# Freeze the accepted baseline before replaying or committing this refresh.
		series_previous = _previous.values().back().duplicate(true)
		if _previous.size() == 1 and not points[0].is_empty() and points[0] == series_previous:
			# A repeated singleton is neutral and does not replace owned history.
			return [_neutral(points[0].sequence, "duplicate")]
	var reference_previous: Dictionary = series_previous
	for point: Dictionary in points:
		if point.is_empty() or int(counts[point.sequence]) != 1:
			if ordered_series:
				reference_previous = {}
			continue
		var previous: Dictionary = reference_previous if ordered_series else _previous.get(point.sequence, {})
		var reason: String = _classify_transition(previous, point, ordered_series)
		if reason in ["time_regression", "conflicting_time", "invalid_sequence"]:
			if ordered_series:
				reference_previous = {}
			continue
		references.append(point)
		if ordered_series:
			reference_previous = point
	for index in points.size():
		var point: Dictionary = points[index]
		var id: int = _id(records[maxi(0, records.size() - CAPACITY) + index])
		var trend: Dictionary = _neutral(id, "invalid_sample")
		if int(counts[id]) > 1:
			trend.reason = "duplicate_id"
		elif not point.is_empty():
			var previous: Dictionary = series_previous if ordered_series else _previous.get(id, {})
			trend.reason = _classify_transition(previous, point, ordered_series)
			if trend.reason == "observed":
				# Compute BEFORE replacing the retained observation.
				trend = _compare(previous, point, references, counts)
			# Only commit a baseline after the transition has been resolved.
			# Regression restarts at the new time; conflicting/unsafe pairs drop it.
			if trend.reason not in ["conflicting_time", "unsafe_arithmetic", "invalid_interval", "invalid_sequence"]:
				next[id] = point
		if ordered_series:
			series_previous = next.get(id, {}) if int(counts[id]) == 1 else {}
			if series_previous.is_empty():
				next.clear()
		result.append(trend)
	_previous = next
	return result.duplicate(true)


## Classify normalized observations only. Each pass owns its advancement policy;
## reference eligibility deliberately does not depend on later arithmetic.
static func _classify_transition(previous: Dictionary, point: Dictionary, ordered_series: bool) -> String:
	if previous.is_empty() or previous.identity != point.identity:
		return "baseline"
	if point.time < previous.time:
		return "time_regression"
	if ordered_series and point.sequence < previous.sequence:
		return "invalid_sequence"
	if point.time == previous.time:
		return "duplicate" if point.position == previous.position else "conflicting_time"
	if ordered_series and point.sequence <= previous.sequence:
		return "invalid_sequence"
	return "observed"


static func _compare(previous: Dictionary, point: Dictionary, points: Array[Dictionary], counts: Dictionary) -> Dictionary:
	var result: Dictionary = _neutral(point.sequence, "unsafe_arithmetic")
	var elapsed: float = point.time - previous.time
	if not is_finite(elapsed) or elapsed <= 0.0:
		return _neutral(point.sequence, "invalid_interval")
	var displacement: Vector2 = point.position - previous.position
	var distance: float = displacement.length()
	var speed: float = distance / elapsed
	if not displacement.is_finite() or not is_finite(distance) or not is_finite(speed):
		return result
	var bearing: float = fposmod(rad_to_deg(atan2(displacement.x, -displacement.y)), 360.0) if distance > 0.0 else 0.0
	# Adding 360 to a tiny negative angle can round to the excluded endpoint.
	if bearing >= 360.0:
		bearing = 0.0
	result.merge({"valid": true, "reason": "observed", "elapsed_s": elapsed,
		"displacement": displacement, "distance_m": distance, "speed_mps": speed,
		"bearing_valid": distance > 0.0,
		"bearing_degrees": bearing,
		"state": "stationary" if speed <= STATIONARY_MPS else "drifting"}, true)
	# Use the newest OTHER public recorded point in the same voyage as a fixed
	# reference for both distances. Never use the world origin or a live ship.
	var reference: Dictionary = {}
	for candidate: Dictionary in points:
		if candidate.is_empty() or candidate.sequence == point.sequence or candidate.identity != point.identity or int(counts[candidate.sequence]) != 1:
			continue
		if reference.is_empty() or candidate.time > reference.time or (candidate.time == reference.time and candidate.sequence > reference.sequence):
			reference = candidate
	if not reference.is_empty():
		var radial: float = (point.position.distance_to(reference.position) - previous.position.distance_to(reference.position)) / elapsed
		if not is_finite(radial):
			return _neutral(point.sequence, "unsafe_arithmetic")
		result.reference_valid = true
		result.reference_sequence = reference.sequence
		result.radial_speed_mps = radial
		if speed > STATIONARY_MPS:
			result.state = "approaching" if radial < -RADIAL_MPS else ("receding" if radial > RADIAL_MPS else "drifting")
	return result


static func describe(value: Variant) -> String:
	if not value is Dictionary or not _displayable(value):
		return "趋势待观察"
	var trend: Dictionary = value
	var names := {"stationary": "静止", "approaching": "趋近", "receding": "远离", "drifting": "漂移"}
	var state: String = str(trend.get("state", "drifting"))
	var context: String = " #%d" % int(trend.reference_sequence) if state in ["approaching", "receding"] else ""
	# Fixed precision and capped display values keep numeric extremes bounded.
	return "%s%s · %.2fm/s · %s" % [names.get(state, "漂移"), context,
		minf(float(trend.speed_mps), 9999.99),
		"%03d°" % (roundi(float(trend.bearing_degrees)) % 360) if bool(trend.bearing_valid) else "无方位"]


## Check the existing result shape before formatting; never coerce arbitrary
## containers or nonfinite values into text, integers or boolean availability.
static func _displayable(trend: Dictionary) -> bool:
	if not trend.get("valid") is bool or not trend.valid or _id(trend) == 0:
		return false
	if trend.get("state") not in ["stationary", "approaching", "receding", "drifting"]:
		return false
	for field: String in ["elapsed_s", "distance_m", "speed_mps", "bearing_degrees", "radial_speed_mps"]:
		var number: Variant = trend.get(field)
		if not (number is int or number is float) or not is_finite(float(number)):
			return false
	if trend.elapsed_s <= 0.0 or trend.distance_m < 0.0 or trend.speed_mps < 0.0 or trend.bearing_degrees < 0.0 or trend.bearing_degrees >= 360.0:
		return false
	var displacement: Variant = trend.get("displacement")
	if not displacement is Vector2 or not displacement.is_finite():
		return false
	if not trend.get("bearing_valid") is bool or not trend.get("reference_valid") is bool:
		return false
	var reference: Variant = trend.get("reference_sequence")
	if not reference is int:
		return false
	if trend.reference_valid:
		if reference <= 0 or reference == trend.sequence:
			return false
	elif reference != 0 or trend.radial_speed_mps != 0.0 or trend.state in ["approaching", "receding"]:
		return false
	return true


static func _neutral(id: int, reason: String) -> Dictionary:
	return {"sequence": id, "valid": false, "reason": reason, "state": "neutral",
		"elapsed_s": 0.0, "displacement": Vector2.ZERO, "distance_m": 0.0,
		"bearing_valid": false, "bearing_degrees": 0.0, "speed_mps": 0.0,
		"reference_valid": false, "reference_sequence": 0, "radial_speed_mps": 0.0}


static func _id(raw: Variant) -> int:
	if raw is Dictionary and raw.get("sequence") is int and raw.sequence > 0:
		return int(raw.sequence)
	return 0


## Shared character/length policy only; callers own emptiness and edge rules.
## Inspect the original String without coercion, trimming or normalization.
static func accepts_text(value: Variant, limit: int) -> bool:
	if not value is String or value.length() > limit:
		return false
	for index in value.length():
		var code: int = value.unicode_at(index)
		if code < 32 or (code >= 127 and code <= 159) or code in [0x00ad, 0x061c, 0x180e, 0xfeff] or (code >= 0x200b and code <= 0x200f) or (code >= 0x2028 and code <= 0x202e) or (code >= 0x2060 and code <= 0x206f) or (code >= 0xfff9 and code <= 0xfffb):
			return false
	return true


static func _normalize(raw: Variant) -> Dictionary:
	if _id(raw) == 0:
		return {}
	var identity: Array[String] = []
	for field: String in ["expedition_token", "contract_id", "offer_id"]:
		var value: Variant = raw.get(field)
		if not accepts_text(value, 128) or value.is_empty() or value != value.strip_edges():
			return {}
		identity.append(value)
	var time: Variant = raw.get("time")
	var position: Variant = raw.get("position")
	if not (time is int or time is float) or not is_finite(float(time)) or time < 0.0 or time > 1.0e9:
		return {}
	if not position is Vector2 or not position.is_finite() or absf(position.x) > 1.0e7 or absf(position.y) > 1.0e7:
		return {}
	return {"sequence": int(raw.sequence), "identity": identity, "time": float(time), "position": Vector2(position)}
