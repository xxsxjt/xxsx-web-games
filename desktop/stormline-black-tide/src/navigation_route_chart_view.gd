extends Control
## Native draw surface; only projects an owned frozen HUD source on resize.
signal projected(payload: Dictionary)
const Chart = preload("res://src/navigation_route_chart.gd")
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
	_reproject()


func clear() -> void:
	_source.clear()
	_contact_source.clear()
	_contacts_payload.clear()
	_route_id = ""
	_payload.clear()
	queue_redraw()


func _exit_tree() -> void:
	clear()


func _reproject() -> void:
	if not is_inside_tree():
		return
	_payload = Chart.project(_source, _route_id, size)
	_contacts_payload = Contacts.project(_contact_source, _source, _route_id, size)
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
