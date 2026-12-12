extends SceneTree
## Stage99: real HUD/Radar/native selection paths in a headless SubViewport; no main scene.
const HUD = preload("res://src/storm_hud.gd")
const Sim = preload("res://src/storm_sim.gd")
const State = preload("res://src/expedition_state.gd")
const Markers = preload("res://src/radar_hazard_course_window_markers.gd")
const Preview = preload("res://src/radar_hazard_course_preview.gd")
const NAME: String = "北岸礁・Δ🧭"
const SPAN: String = "60秒圈内时窗 · [7.0, 13.0]秒（含边界）· 持续 6.0秒"
var checks: int = 0
var failures: int = 0
var signals: Dictionary = {"pick": 0, "contact": 0}

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage99 app: " + note)

func _settle() -> void:
	for frame: int in range(4):
		await process_frame

static func _tooltip(text: String, limits: String = "") -> String:
	return NAME + "\n" + text + limits + "\n60秒直航假设：冻结当前地速，船位点沿直线运动，公开圆心和半径静止；闭区间[0,60]秒，圈内包含边界。\n区间端点仅属此假设，不代表实际到达／离开预测、碰撞判定、船体净距或安全路线。"

static func _fixture(base: Dictionary) -> Dictionary:
	var view: Dictionary = base.duplicate(true)
	view.screen = "running"
	view.phase = "approach"
	view.time = 5.0
	view.scanned = false
	view.target_visible = true
	view.position = Vector2(10, 0)
	view.velocity = Vector2(-1, 0)
	view.harbor = Vector2.ZERO
	view.harbor_radius = 0.0
	view.beacon = Vector2.ZERO
	view.hazards = [{"kind": "reef", "name": NAME, "position": Vector2.ZERO, "radius": 3.0}, {"kind": "current", "name": "东流", "position": Vector2(30, 0), "radius": 2.0}]
	return view

func _markers(hud: CanvasLayer) -> Dictionary:
	var child: Node = hud.get("_radar").get_node_or_null(NodePath(Markers.MARKERS_NODE))
	return child.call("projected_markers") if is_instance_valid(child) else {}

func _empty(hud: CanvasLayer, note: String) -> void:
	var button: Button = hud.get("_hazard_course_preview")
	_check(_markers(hud).is_empty(), note + " synchronously clears markers")
	_check(button.tooltip_text == "" and not button.button_pressed and button.disabled, note + " clears button and timing")
	_check(hud.get("_radar").hazard_course_window_readout() == {"status": "unavailable", "text": "60秒圈内时窗不可用"}, note + " exact closed readout")

func _run() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.disable_3d = true
	viewport.size = Vector2i(960, 600)
	root.add_child(viewport)
	var hud: CanvasLayer = HUD.new()
	viewport.add_child(hud)
	hud.configure(Sim.CONTRACTS, {})
	var radar: Control = hud.get("_radar")
	var picker: OptionButton = hud.get("_contact_pick")
	var button: Button = hud.get("_hazard_course_preview")
	var other: Button = hud.get("_hazard_motion")
	var clear: Button = hud.get("_contact_clear")
	var label: Label = hud.get("_hazard_boundary")
	picker.item_selected.connect(func(_index: int) -> void: signals.pick += 1)
	radar.contact_changed.connect(func() -> void: signals.contact += 1)
	var sim: RefCounted = Sim.new()
	sim.reset("black-tide")
	var view: Dictionary = _fixture(sim.snapshot())
	hud.present(view)
	await _settle()
	var height: float = radar.custom_minimum_size.y
	var card_size: Vector2 = radar.get_parent().get_parent().size
	_check(_markers(hud).is_empty() and radar.get_node_or_null(NodePath(Markers.MARKERS_NODE)) == null, "default off creates no marker child")
	_check(button.tooltip_text == "" and not button.button_pressed, "default off has no timing")
	picker.item_selected.emit(3)
	var boundary_text: String = label.text
	var boundary_tooltip: String = label.tooltip_text
	_check(boundary_text == "圈外 7.0 m · 公开圈边界 · 最近点北基准270°", "unchanged literal boundary caption")
	button.button_pressed = true
	await _settle()
	_check(button.tooltip_text == _tooltip(SPAN), "native toggle exact literal span tooltip")
	_check(label.text == "60秒直航 · 10.0秒距圆心最近 · 圈内 3.0 m", "old preview text retained")
	_check(radar.get_parent().get_parent().size == card_size, "selected markers preserve original enclosing card dimensions")
	var glyphs: Dictionary = _markers(hud)
	_check(glyphs.get("window_kind") == "span" and glyphs.get("markers", []).size() == 2, "native toggle creates span markers")
	if glyphs.get("markers", []).size() == 2:
		_check(glyphs.markers[0].world_x == 3.0 and glyphs.markers[1].world_x == -3.0 and glyphs.markers[0].glyph == "circle" and glyphs.markers[1].glyph == "square", "literal world endpoints and glyphs")
	var marker_child: Control = radar.get_node(NodePath(Markers.MARKERS_NODE))
	_check(marker_child.mouse_filter == Control.MOUSE_FILTER_IGNORE and marker_child.owner == null and marker_child.custom_minimum_size == Vector2.ZERO, "overlay adds no input or layout")
	var preview_tooltip: String = label.tooltip_text
	_check("最小有符号圈距" in preview_tooltip and "圈内时窗" not in preview_tooltip, "boundary Label keeps its original tooltip")
	_check(signals == {"pick": 1, "contact": 3}, "no new contact signals")
	var line: Control = radar.get_node_or_null(NodePath(Preview.TREND_NODE))
	_check(is_instance_valid(line) and line.visible and line.mouse_filter == Control.MOUSE_FILTER_IGNORE, "existing dashed preview child")
	_check(Preview.TREND_WIDTH == 2.0 and Preview.TREND_DASH_LENGTH == 6.0 and line.call("projected_points").size() == 2 and not marker_child.is_processing() and not marker_child.is_physics_processing(), "old dashed line budget; markers have no autonomous clock")
	button.button_pressed = false
	_check(_markers(hud).is_empty(), "closing toggle synchronously clears")
	_check(button.tooltip_text == "" and label.text == boundary_text and label.tooltip_text == boundary_tooltip, "off restores boundary and clears window")
	button.button_pressed = true
	other.button_pressed = true
	_check(_markers(hud).is_empty(), "motion mode synchronously clears markers")
	_check(not button.button_pressed and button.tooltip_text == "" and not line.visible, "motion excludes straight mode")
	button.button_pressed = true
	_check(not other.button_pressed and button.tooltip_text == _tooltip(SPAN) and label.tooltip_text == preview_tooltip, "straight excludes motion and preserves original tooltip")
	for row: Array in [
		[Vector2(10, 4), "60秒圈内时窗 · 窗内无交集", ""],
		[Vector2(10, 3), "60秒圈内时窗 · 仅边界单一时刻 10.0秒 · 持续 0.0秒", ""],
		[Vector2(3, 0), "60秒圈内时窗 · [0.0, 6.0]秒（含边界）· 持续 6.0秒", "\n从当前时刻起算。"],
		[Vector2(62, 0), "60秒圈内时窗 · [59.0, 60.0]秒（含边界）· 持续 1.0秒", "\n显示范围限于60秒视窗；不延伸判断窗外区间。"]]:
		view.position = row[0]
		hud.present(view)
		var description: Dictionary = _markers(hud)
		_check(description.get("window_kind") == ("none" if row[0].y == 4 else ("instant" if row[0].y == 3 else "span")), "current result marker classification")
		if row[0].y == 4:
			_check(description.markers.is_empty() and line.visible and line.call("projected_points").size() == 2, "none clears only new markers, dashed preview retained")
		elif row[0].y == 3:
			_check(description.markers.size() == 1 and description.markers[0].glyph == "diamond" and description.markers[0].world_x == 0.0 and description.markers[0].world_y == 3.0, "literal tangent marker")
		_check(button.tooltip_text == _tooltip(row[1], row[2]), "literal tooltip fixture " + str(row[0]))
	view.position = Vector2(10, 0)
	view.screen = "paused"
	hud.present(view)
	var frozen: Dictionary = radar.hazard_course_window_readout()
	var frozen_tooltip: String = button.tooltip_text
	var frozen_markers: Dictionary = _markers(hud)
	var points: PackedVector2Array = line.call("projected_points")
	await _settle()
	_check(button.tooltip_text == frozen_tooltip and radar.hazard_course_window_readout() == frozen and line.call("projected_points") == points, "pause has no wall-clock advance")
	_check(_markers(hud) == frozen_markers, "pause marker times and geometry frozen without wall clock")
	var owned: Dictionary = view.duplicate(true)
	view.hazards[0].name = "caller edit"
	view.velocity = Vector2(99, 0)
	_check(radar.hazard_course_window_readout() == frozen and button.tooltip_text == frozen_tooltip, "Radar deep snapshot is authoritative")
	_check(_markers(hud) == frozen_markers, "Radar owns marker source snapshot deeply")
	view = owned
	for bad: Variant in [null, 1, false, "-1,0", Vector3(-1, 0, 0), Vector2(NAN, 0), Vector2(0, INF)]:
		var fault: Dictionary = view.duplicate(true)
		fault.velocity = bad
		hud.present(fault)
		_check(_markers(hud).is_empty(), "bad velocity clears marker geometry but preserves toggle")
		_check(button.button_pressed and not button.disabled and button.tooltip_text == "60秒圈内时窗不可用", "bad actual velocity retains mode, exact unavailable")
		_check(label.text == "直航圈距预览不可用" and label.tooltip_text == "" and not line.visible, "old unavailable caption and line preserved")
	var missing: Dictionary = view.duplicate(true)
	missing.erase("velocity")
	hud.present(missing)
	_check(_markers(hud).is_empty(), "missing velocity clears markers")
	_check(not radar.get("_snapshot").has("velocity") and button.tooltip_text == "60秒圈内时窗不可用" and button.button_pressed, "missing actual velocity never substituted")
	view.velocity = Vector2(-2, 0)
	hud.present(view)
	_check(button.tooltip_text == _tooltip("60秒圈内时窗 · [3.5, 6.5]秒（含边界）· 持续 3.0秒"), "recovery reads new velocity, not stale timing")
	_check(_markers(hud).get("markers", []).size() == 2 and _markers(hud).window_start_s == 3.5, "new valid velocity restores current markers immediately")
	view.velocity = Vector2(-1, 0)
	hud.present(view)
	var callback: Callable = hud.get("_contact_picker_callback")
	view.hazards.reverse()
	hud.present(view)
	_check(picker.selected == 4 and radar.contact_readout().id == "hazard:1" and button.tooltip_text == _tooltip(SPAN), "unique selected hazard follows reorder")
	callback.call(3)
	_check(_markers(hud).window_start_s == 7.0 and _markers(hud).markers.size() == 2, "reorder and old callback retain selected identity marker")
	_check(radar.contact_readout().name == NAME and button.tooltip_text == _tooltip(SPAN), "old row callback resolves identity rather than array slot")
	clear.pressed.emit()
	_empty(hud, "native clear")
	_check(not line.visible and radar.custom_minimum_size.y == height, "clear releases only original row budget")
	picker.item_selected.emit(1)
	_empty(hud, "non-hazard harbor")
	view = _fixture(sim.snapshot())
	hud.present(view)
	picker.item_selected.emit(3)
	button.button_pressed = true
	var stale: Callable = hud.get("_contact_picker_callback")
	view.expedition_token = "changed-context"
	hud.present(view)
	_empty(hud, "context transition")
	picker.item_selected.emit(4)
	button.button_pressed = true
	var current: Dictionary = radar.hazard_course_window_readout()
	var current_tooltip: String = button.tooltip_text
	var current_markers: Dictionary = _markers(hud)
	stale.call(3)
	_check(_markers(hud) == current_markers, "stale context callback leaves current markers unchanged")
	_check(radar.hazard_course_window_readout() == current and button.tooltip_text == current_tooltip, "stale context callback cannot replace newer selection")
	for phase: String in ["success", "failed"]:
		view.phase = phase
		hud.present(view)
		_empty(hud, "terminal " + phase)
		view.phase = "approach"
		hud.present(view)
		picker.item_selected.emit(3)
		button.button_pressed = true
	view.time = 0.0
	hud.present(view)
	_empty(hud, "restart time rollback")
	view.time = 5.0
	hud.present(view)
	picker.item_selected.emit(3)
	button.button_pressed = true
	view.hazards[0].radius = -1.0
	hud.present(view)
	_empty(hud, "invalid selected circle")
	for id: String in ["black-tide", "breakwater", "cross-current"]:
		sim.reset(id)
		var actual_snapshot: Dictionary = sim.snapshot()
		var model: PackedByteArray = var_to_bytes(actual_snapshot)
		var actual_source: PackedByteArray = var_to_bytes(actual_snapshot)
		var actual_view: Dictionary = actual_snapshot.duplicate(true)
		actual_view.screen = "running" # App screen belongs to main, not the model.
		var actual_view_source: PackedByteArray = var_to_bytes(actual_view)
		hud.present(actual_view)
		picker.item_selected.emit(3)
		button.button_pressed = true
		_check(not button.disabled and not _markers(hud).is_empty(), id + " actual quickplay snapshot supports current window description")
		_check(var_to_bytes(actual_view) == actual_view_source, id + " presentation wrapper immutable")
		_check(var_to_bytes(actual_snapshot) == actual_source and var_to_bytes(sim.snapshot()) == model, id + " actual source and model unchanged before geometry fixture")
		view = _fixture(sim.snapshot())
		hud.present(view)
		clear.pressed.emit()
		picker.item_selected.emit(3)
		button.button_pressed = true
		var source: PackedByteArray = var_to_bytes(view)
		for dimensions: Vector2i in [Vector2i(960, 600), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
			viewport.size = dimensions
			await _settle()
			var description: Dictionary = _markers(hud)
			_check(description.get("markers", []).size() == 2 and radar.get_node(NodePath(Markers.MARKERS_NODE)) == marker_child, id + str(dimensions) + " one reusable child after resize")
			var chart: Dictionary = radar.projection().chart
			for marker: Dictionary in description.get("markers", []):
				var expected_x: float = float(chart.center.x) + ((3.0 if marker.glyph == "circle" else -3.0) - float(chart.origin.x)) * float(chart.scale)
				var expected_y: float = float(chart.center.y) - float(chart.origin.y) * float(chart.scale)
				_check(marker.position == Vector2(expected_x, expected_y) and marker.position.distance_to(chart.center) + 8.0 < float(chart.radius), "independent projection at actual chart position, complete glyph in disk")
			_check(marker_child.size == radar.size and marker_child.position == Vector2.ZERO and marker_child.mouse_filter == Control.MOUSE_FILTER_IGNORE, "overlay tracks radar bounds without layout space")
			_check(button.tooltip_text == _tooltip(SPAN) and label.text == "60秒直航 · 10.0秒距圆心最近 · 圈内 3.0 m", id + str(dimensions) + " same literal text")
			_check(float(hud.get("_radar_chart_height")) - radar.custom_minimum_size.y == 24.0 and label.size.y == 18.0 and label.size.y + label.get_parent().get_theme_constant("separation") == 24.0, id + str(dimensions) + " unchanged single row")
			_check(not picker.disabled and picker.size.x >= 48.0 and clear.size.x >= 42.0 and button.size.x >= 42.0 and other.size.x >= 42.0, id + str(dimensions) + " usable picker controls")
			var row: Rect2 = picker.get_parent().get_global_rect()
			_check(row.has_point(picker.get_global_rect().get_center()) and row.has_point(button.get_global_rect().get_center()) and picker.get_global_rect().end.x <= clear.get_global_rect().position.x + 0.01, id + str(dimensions) + " native row does not overlap")
			_check(line.visible and line.call("projected_points").size() == 2 and label.tooltip_text == preview_tooltip, id + str(dimensions) + " original preview line and Label tooltip")
		_check(var_to_bytes(view) == source and var_to_bytes(sim.snapshot()) == model, id + " presentation leaves actual model and source snapshot unchanged")
	for enabled: bool in [false, true]:
		var state: Dictionary = State.new_campaign(enabled)
		var before: PackedByteArray = var_to_bytes(state)
		var encoded: String = JSON.stringify(state)
		var restored: Dictionary = JSON.parse_string(encoded)
		_check(State.validate(state) and State.validate(restored) and state.version == 1 and state.has("damage_control") == enabled, "legacy/explicit damage-enabled v1 valid")
		view = _fixture(sim.snapshot())
		view.expedition_ui = true
		view.expedition = state.duplicate(true)
		view.expedition.profile = {"thrust": 1.0, "rating": 1.0, "sensors": 1.0}
		view.expedition.name = "远征只读夹具"
		view.expedition.loadout = []
		var source: PackedByteArray = var_to_bytes(view)
		hud.present(view)
		picker.item_selected.emit(3)
		button.button_pressed = true
		await _settle()
		_check(_markers(hud).get("markers", []).size() == 2, "legacy/explicit damage v1 shows current span")
		_check(button.tooltip_text == _tooltip(SPAN) and float(hud.get("_radar_chart_height")) - radar.custom_minimum_size.y == 24.0, "expedition literal tooltip and unchanged chart budget")
		_check(var_to_bytes(view) == source and var_to_bytes(state) == before and JSON.stringify(state) == encoded and JSON.stringify(restored) == encoded, "v1 projection, economy, history and snapshots unchanged")
	radar.reset_contact_context()
	_empty(hud, "direct Radar reset")
	_check(not line.visible, "direct reset hides existing preview")
	viewport.free()
	await process_frame
	print("PASS stage99_hazard_course_window_markers_app checks=%d failures=%d; real HUD/Radar native signals, four headless sizes, no desktop rendering claim" % [checks, failures])
	quit(0 if failures == 0 else 1)
