extends Control
## Native draw surface; only projects an owned frozen HUD source on resize.
signal projected(payload: Dictionary)
signal focus_changed(payload: Dictionary)
signal profile_changed(payload: Dictionary)
const Profile = preload("res://src/navigation_route_contact_profile.gd")
var _profile_cache: Dictionary = {}
const Focus = preload("res://src/navigation_route_contact_focus.gd")
var _focus: RefCounted = Focus.new()
var _focus_payload: Dictionary = {}
const Contacts = preload("res://src/navigation_route_chart_contacts.gd")
var _source: Dictionary = {}
var _contact_source: Dictionary = {}
var _contacts_payload: Dictionary = {}
var _route_id: String = ""
var _payload: Dictionary = {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_reproject)
	_reproject()


func configure(source: Dictionary, id: String, contacts: Dictionary = {}) -> void:
	_source = source.duplicate(true)
	_contact_source = contacts.duplicate(true)
	_route_id = id
	_focus.bind(_source, id, _contact_source)
	_reproject()


func clear() -> void:
	_source.clear()
	_contact_source.clear()
	_contacts_payload.clear()
	_route_id = ""
	_payload.clear()
	_focus.clear()
	_focus_payload.clear()
	_profile_cache.clear()
	profile_changed.emit({})
	focus_changed.emit({})
	queue_redraw()


func _exit_tree() -> void:
	clear()


func _reproject() -> void:
	if not is_inside_tree():
		return
	_focus.bind(_source, _route_id, _contact_source)
	var layers: Dictionary = Contacts.project_layers(_contact_source, _source, _route_id, size)
	_payload = layers.chart
	_contacts_payload = layers.contacts
	_profile_cache = Profile.unavailable(String(_contacts_payload.get("reason", "source")))
	# project_layers has checked EVERY candidate, not only this selected row.
	if bool(_contacts_payload.get("available", false)) and bool(_payload.get("available", false)):
		for i: int in range(_source.rows.size()):
			if _source.rows[i].route_id == _route_id:
				_profile_cache = Profile.build(_source.rows[i], _contact_source.rows[i], String(_contacts_payload.state))
				if bool(_profile_cache.get("available", false)):
					_profile_cache["binding"] = {"world": _source.duplicate(true), "source": _contact_source.duplicate(true), "route_id": _route_id}
	_refresh_focus()
	projected.emit(_payload.duplicate(true))
	queue_redraw()


func _draw() -> void:
	draw_style_box(_background(), Rect2(Vector2.ZERO, size))
	if not bool(_payload.get("available", false)):
		return
	var font: Font = ThemeDB.fallback_font
	var amber: Color = Color("ffc18a")
	var teal: Color = Color("8bebe0")
	for reef: Dictionary in _payload.reefs:
		if reef.point_symbol:
			draw_circle(reef.pixel, 2.0, amber)
		else:
			draw_arc(reef.pixel, reef.radius_px, 0.0, TAU, 96, amber, 1.5, true)
		draw_string(font, reef.pixel + Vector2(4, -6), "R%d" % reef.hazard_index, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, amber)
	for line: Dictionary in _payload.lines:
		draw_line(line.from, line.to, teal, 2.0, true)
	for marker: Dictionary in _payload.markers:
		draw_circle(marker.pixel, 4.0, teal)
		var numbers: PackedStringArray = []
		for number: int in marker.numbers:
			numbers.append(str(number))
		draw_string(font, marker.pixel + Vector2(6, 15), "/".join(numbers), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, teal)
	draw_circle(_payload.ship, 4.0, Color.WHITE)
	draw_string(font, _payload.ship + Vector2(-13, -7), "S", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color.WHITE)
	_draw_contact_focus()
	_draw_contacts()
	var north: Vector2 = Vector2(size.x - 24.0, 16.0)
	draw_line(north + Vector2(0, 20), north, Color.WHITE, 1.5)
	draw_line(north, north + Vector2(-4, 7), Color.WHITE, 1.5)
	draw_line(north, north + Vector2(4, 7), Color.WHITE, 1.5)
	draw_string(font, north + Vector2(-18, 9), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	var start: Vector2 = Vector2(32, size.y - 23)
	var end: Vector2 = start + Vector2(float(_payload.ruler_px), 0)
	draw_line(start, end, Color.WHITE, 1.5)
	for tip: Vector2 in [start, end]:
		draw_line(tip - Vector2(0, 3), tip + Vector2(0, 3), Color.WHITE)
	draw_string(font, start + Vector2(0, 17), "%s m" % str(_payload.ruler_m), HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)


func _draw_contacts() -> void:
	var ink: Color = Color("ff9277")
	for contact: Dictionary in _contacts_payload.get("contacts", []):
		var start: Vector2 = contact.from
		var end: Vector2 = contact.to
		if contact.relation == "tangent":
			draw_polyline(PackedVector2Array([start + Vector2(0, -5), start + Vector2(5, 0),
				start + Vector2(0, 5), start + Vector2(-5, 0), start + Vector2(0, -5)]), ink, 2.0, true)
		elif contact.point_symbol:
			draw_circle(start, 3.5, ink)
		else:
			draw_dashed_line(start, end, ink, 4.0, 5.0, true, true)
		for endpoint: Array in [[start, contact.start_clipped], [end, contact.end_clipped]]:
			if endpoint[1]:
				draw_rect(Rect2(endpoint[0] - Vector2(5, 5), Vector2(10, 10)), Color.WHITE, false, 1.5)


func _background() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.015, 0.035, 0.060)
	return box


func contact_focus_state() -> Dictionary:
	return _focus.state()


func restore_contact_focus(saved: Dictionary) -> void:
	_focus.restore(saved, _contacts_payload)
	_refresh_focus()


func move_contact_focus(direction: int) -> void:
	_focus.move(direction, _contacts_payload)
	_refresh_focus()


func clear_contact_focus() -> void:
	_focus.select({}, _contacts_payload)
	_refresh_focus()


func select_contact_focus(identity: Variant) -> bool:
	if not is_inside_tree() or not bool(_profile_cache.get("available", false)) \
		or not bool(_contacts_payload.get("available", false)) or not bool(_payload.get("available", false)):
		return false
	var accepted: bool = _focus.select(identity, _contacts_payload)
	_refresh_focus()
	return accepted


func _refresh_focus() -> void:
	_focus_payload = _focus.project(_contacts_payload, _payload)
	profile_changed.emit({"profile": _profile_cache.duplicate(true), "focus": _focus_payload.duplicate(true)})
	focus_changed.emit(_focus_payload.duplicate(true))
	queue_redraw()


func _draw_contact_focus() -> void:
	var marker: Dictionary = _focus_payload.get("marker", {})
	if marker.is_empty():
		return
	var ink: Color = Color.WHITE
	# Open corners stay outside all original diamond/dot/clipping-box centers.
	for endpoint: Vector2 in [marker.contact.from, marker.contact.to]:
		for axis: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var corner: Vector2 = endpoint + axis * 10.0
			draw_line(corner, corner - Vector2(axis.x * 4.0, 0), ink, 1.5, true)
			draw_line(corner, corner - Vector2(0, axis.y * 4.0), ink, 1.5, true)
	var reef: Dictionary = marker.reef
	for axis: Vector2 in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
		draw_line(reef.pixel + axis * (reef.radius_px + 6.0), reef.pixel + axis * (reef.radius_px + 12.0), ink, 2.0, true)
	draw_string(ThemeDB.fallback_font, reef.pixel + Vector2(6, 18), "定位 R%d" % reef.hazard_index, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, ink)
