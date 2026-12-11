extends VBoxContainer
## Native rows share one distance axis and the existing page scroll. No selection state.
signal selected(identity: Dictionary)
const Profile = preload("res://src/navigation_route_contact_profile.gd")
const PAD: float = 16.0
var _cache: Dictionary = {}
var _projection: Dictionary = {}
var _rows: Array = []
var _axis: Control
var _generation: int = 0

class Strip extends Control:
	var axis: Dictionary = {}
	var record: Dictionary = {}
	var located: bool = false
	var boundaries: bool = false

	func _draw() -> void:
		if not bool(axis.get("available", false)):
			return
		var width: float = float(axis.width)
		var start: Vector2 = Vector2(16, 16)
		var ink: Color = Color("ffc18a")
		draw_line(start, start + Vector2(width, 0), Color("a9c4d3"), 1.0)
		if boundaries:
			var groups: Dictionary = {}
			for step: Dictionary in axis.steps:
				var x: float = float(step.x)
				var number: String = str(step.number)
				groups[x] = String(groups.get(x, "")) + ("/" if groups.has(x) else "") + number
			for x: float in groups:
				draw_line(start + Vector2(x, -5), start + Vector2(x, 5), Color.WHITE)
				draw_string(ThemeDB.fallback_font, Vector2(clampf(16 + x - 8, 0, size.x - 50), 38), groups[x], HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
			return
		if record.is_empty():
			return
		var a: Vector2 = start + Vector2(float(record.from_x), 0)
		var b: Vector2 = start + Vector2(float(record.to_x), 0)
		if located:
			draw_rect(Rect2(a - Vector2(9, 10), Vector2(b.x - a.x + 18, 20)), Color.WHITE, false, 2.0)
		if record.relation == "tangent":
			draw_polyline(PackedVector2Array([a + Vector2(0, -6), a + Vector2(6, 0), a + Vector2(0, 6), a + Vector2(-6, 0), a + Vector2(0, -6)]), ink, 2.0, true)
		elif record.point_symbol:
			draw_circle(a, 4.0, ink)
		else:
			draw_rect(Rect2(a - Vector2(0, 4), Vector2(b.x - a.x, 8)), ink)
		for endpoint: Array in [[a, record.start_clipped], [b, record.end_clipped]]:
			if endpoint[1]:
				draw_rect(Rect2(endpoint[0] - Vector2(6, 6), Vector2(12, 12)), Color.WHITE, false, 1.5)

func _ready() -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resized.connect(_project)

func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 17)
	add_child(label)
	return label

func clear() -> void:
	_generation += 1
	_cache.clear()
	_projection.clear()
	_rows.clear()
	_axis = null
	for child: Node in get_children():
		if child is Button:
			child.disabled = true
		if child is Strip:
			child.axis.clear()
			child.record.clear()
			child.located = false
		remove_child(child)
		child.queue_free()

func _exit_tree() -> void:
	clear()

func update_profile(profile: Dictionary, focus: Dictionary) -> void:
	if profile != _cache:
		clear()
		_cache = profile.duplicate(true)
		_label(String(profile.get("text", "累计里程接触剖面 · 不可用")))
		if bool(profile.get("available", false)):
			_axis = Strip.new()
			_axis.boundaries = true
			_axis.name = "ProfileStepBoundaries"
			_axis.custom_minimum_size.y = 44
			add_child(_axis)
			for contact: Dictionary in profile.contacts:
				var identity: Dictionary = Profile.identity_of(contact)
				var text: String = "%s\n步骤 %d / hazard_index %d · %s\n原累计 [%s, %s] m；原 span_m %s m\n起端圈内截取：%s；终端圈内截取：%s" % [contact.name, contact.number, contact.hazard_index, "穿入" if contact.relation == "penetrating" else "相切", str(contact.reference_start_m), str(contact.reference_end_m), str(contact.span_m), "是" if contact.start_clipped else "否", "是" if contact.end_clipped else "否"]
				var label: Label = _label(text)
				var strip := Strip.new()
				strip.custom_minimum_size.y = 32
				strip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				add_child(strip)
				var button := Button.new()
				button.text = "定位此接触"
				button.disabled = true
				button.focus_mode = Control.FOCUS_ALL
				button.set_meta("expedition_button", "route_profile_%s_%d_%d" % [identity.route_id, identity.number, identity.hazard_index])
				button.pressed.connect(_request.bind(identity.duplicate(true), _generation))
				add_child(button)
				_rows.append({"identity": identity, "label": label, "text": text, "strip": strip, "button": button})
		_project()
	# Focus is always supplied by ChartView; rows never choose or restore an identity.
	for row: Dictionary in _rows:
		var located: bool = row.identity == focus.get("identity", {}) and bool(focus.get("available", false))
		row.strip.located = located
		row.strip.queue_redraw()
		row.label.text = row.text + ("\n已定位" if located else "")

func _project() -> void:
	_projection = Profile.project(_cache, size.x - PAD * 2.0) if size.y > 0.0 else Profile.unavailable("projection")
	var available: bool = bool(_projection.get("available", false)) and is_inside_tree()
	if is_instance_valid(_axis):
		_axis.axis = {"available": true, "width": _projection.width, "steps": _projection.steps.duplicate(true)} if available else {}
		_axis.queue_redraw()
	for i: int in range(_rows.size()):
		var row: Dictionary = _rows[i]
		row.button.disabled = not available
		row.strip.axis = {"available": true, "width": _projection.width} if available else {}
		row.strip.record = _projection.contacts[i].duplicate(true) if available else {}
		row.strip.queue_redraw()

func _request(identity: Dictionary, generation: int) -> void:
	if generation != _generation or not is_inside_tree() or not bool(_projection.get("available", false)):
		return
	selected.emit(identity.duplicate(true))
