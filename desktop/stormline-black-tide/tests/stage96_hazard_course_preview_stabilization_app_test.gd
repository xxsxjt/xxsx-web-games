extends SceneTree
## One real HUD/Radar selection survives viewport resizing; no main scene or Store.
const HUD = preload("res://src/storm_hud.gd")
const Sim = preload("res://src/storm_sim.gd")
const State = preload("res://src/expedition_state.gd")
const Preview = preload("res://src/radar_hazard_course_preview.gd")
var checks: int = 0
var failures: int = 0
var signals: Dictionary = {"contact": 0, "pick": 0}

func _init() -> void:
	call_deferred("_run")

func _check(ok: bool, note: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL Stage96 app: " + note)

func _settle() -> void:
	for frame: int in range(4):
		await process_frame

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
	radar.contact_changed.connect(func() -> void: signals.contact += 1)
	picker.item_selected.connect(func(_index: int) -> void: signals.pick += 1)
	var sim: RefCounted = Sim.new()
	sim.reset("black-tide")
	var model: PackedByteArray = var_to_bytes(sim.snapshot())
	var campaign: Dictionary = State.new_campaign(true)
	var campaign_json: String = JSON.stringify(campaign)
	var view: Dictionary = sim.snapshot().duplicate(true)
	view.screen = "running"
	view.phase = "approach"
	view.time = 5.0
	view.scanned = false
	view.target_visible = true
	view.position = Vector2(10, 5)
	view.velocity = Vector2(-1, 0)
	# A small public chart with a literal 125m extent, independent of adapter output.
	view.harbor = Vector2.ZERO
	view.harbor_radius = 0.0
	view.beacon = Vector2.ZERO
	view.hazards = [{"kind": "reef", "name": "制图礁・Δ", "position": Vector2.ZERO, "radius": 3.0}]
	hud.present(view)
	await _settle()
	var empty_height: float = radar.custom_minimum_size.y
	_check(not button.button_pressed and radar.get_node_or_null(NodePath(Preview.TREND_NODE)) == null, "default off creates no overlay")
	picker.item_selected.emit(3)
	button.button_pressed = true
	await _settle()
	var line: Control = radar.get_node_or_null(NodePath(Preview.TREND_NODE))
	_check(is_instance_valid(line), "native picker/toggle create adapter")
	if not is_instance_valid(line):
		viewport.free()
		quit(1)
		return
	var original_children: int = radar.get_child_count()
	var original_selection: Dictionary = radar.contact_readout()
	var data: Dictionary = radar.hazard_course_preview_readout()
	var expected: PackedVector2Array = PackedVector2Array([Vector2(140.96, 111.32), Vector2(134.32, 111.32)])
	_check(data.status == "valid" and data.closest_time_s == 10.0 and data.minimum_signed_clearance_m == 2.0, "independent literal 10s closest-center result")
	_check(signals == {"contact": 3, "pick": 1}, "initial context reset, snapshot and native selection produce only original signals")
	var before_signals: Dictionary = signals.duplicate(true)
	# Resize an already enabled selection. These are transitions, not a layout matrix.
	for dimensions: Vector2i in [Vector2i(960, 600), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
		viewport.size = dimensions
		await _settle()
		var tag: String = str(dimensions)
		var points: PackedVector2Array = line.call("projected_points")
		_check(points.size() == 2 and points[0].is_equal_approx(expected[0]) and points[1].is_equal_approx(expected[1]), "literal resized pixel endpoints " + tag)
		var finite_bounded: bool = true
		for point: Vector2 in points:
			finite_bounded = finite_bounded and point.is_finite() and point.x >= 0.0 and point.x <= radar.size.x and point.y >= 0.0 and point.y <= radar.size.y
		_check(finite_bounded, "resized endpoints remain finite/bounded " + tag)
		_check(radar.size == Vector2(292, 214) and line.size == radar.size and line.anchor_right == 1.0 and line.anchor_bottom == 1.0 and line.clip_contents, "fixed native radar card and full overlay bounds " + tag)
		_check(radar.get_node(NodePath(Preview.TREND_NODE)) == line and radar.get_child_count() == original_children and line.visible and bool(line.get("active")), "one reused moving overlay " + tag)
		_check(button.button_pressed and not button.disabled and not other.button_pressed and picker.selected == 3 and radar.contact_readout() == original_selection, "resize preserves toggle/selection " + tag)
		_check(signals == before_signals, "resize emits no extra selection signals " + tag)
		_check(empty_height - radar.custom_minimum_size.y == 24.0 and label.size.y == 18.0 and label.size.y + label.get_parent().get_theme_constant("separation") == 24.0, "single unchanged 24px budget " + tag)
		_check(line.mouse_filter == Control.MOUSE_FILTER_IGNORE and line.owner == null and label.text == data.text and label.tooltip_text == data.tooltip, "transparent overlay and unchanged readout " + tag)
		view.screen = "paused"
		var source: PackedByteArray = var_to_bytes(view)
		hud.present(view)
		before_signals.contact += 1 # Existing set_snapshot notification, not a new selection.
		await _settle()
		_check(line.call("projected_points") == points and radar.hazard_course_preview_readout() == data and button.button_pressed, "paused presentation keeps same course " + tag)
		_check(signals == before_signals and picker.selected == 3, "pause only emits existing snapshot notification " + tag)
		_check(var_to_bytes(view) == source and var_to_bytes(sim.snapshot()) == model and JSON.stringify(campaign) == campaign_json, "presentation leaves snapshot/model/v1 bytes unchanged " + tag)
	# Resize again while paused and enabled, then invalidate only velocity.
	viewport.size = Vector2i(960, 600)
	await _settle()
	_check(line.call("projected_points").size() == 2 and signals == before_signals and button.button_pressed, "paused viewport resize keeps selection without signals")
	view.velocity = Vector2(NAN, 0)
	var invalid_source: PackedByteArray = var_to_bytes(view)
	hud.present(view)
	before_signals.contact += 1
	_check(not line.visible and not bool(line.get("active")) and line.call("projected_points").is_empty(), "resized invalid velocity synchronously removes all drawable points")
	_check(button.button_pressed and picker.selected == 3 and radar.contact_readout() == original_selection and label.text == "直航圈距预览不可用" and label.tooltip_text == "", "invalid velocity keeps native selection/toggle but clears tooltip")
	_check(var_to_bytes(view) == invalid_source and signals == before_signals, "invalid source untouched with only original snapshot signal")
	viewport.size = Vector2i(1920, 1080)
	await _settle()
	_check(not line.visible and line.call("projected_points").is_empty() and signals == before_signals, "resizing rejected input cannot revive stale drawing")
	view.velocity = Vector2(-2, 0)
	hud.present(view)
	before_signals.contact += 1
	await _settle()
	var recovered: PackedVector2Array = line.call("projected_points")
	_check(radar.hazard_course_preview_readout().closest_time_s == 5.0 and recovered.size() == 2 and recovered[0].is_equal_approx(expected[0]) and recovered[1].is_equal_approx(expected[1]), "valid velocity recovers independent endpoint on resized paused chart")
	_check(line.visible and bool(line.get("active")) and radar.get_node(NodePath(Preview.TREND_NODE)) == line and radar.get_child_count() == original_children and button.button_pressed and signals == before_signals, "recovery reuses child without selection effects")
	clear.pressed.emit()
	before_signals.contact += 1
	_check(not line.visible and not bool(line.get("active")) and line.call("projected_points").is_empty() and not button.button_pressed and button.disabled and picker.selected == 0 and radar.custom_minimum_size.y == empty_height and label.tooltip_text == "", "native clear cleans overlay/readout/budget")
	_check(signals == before_signals, "clear has only original contact notification")
	picker.item_selected.emit(3)
	button.button_pressed = true
	_check(line.visible and radar.get_node(NodePath(Preview.TREND_NODE)) == line, "native reselection reuses compatible child")
	var reset_signals: Dictionary = signals.duplicate(true)
	radar.reset_contact_context()
	reset_signals.contact += 1
	_check(not line.visible and not bool(line.get("active")) and line.call("projected_points").is_empty() and not button.button_pressed and button.disabled and picker.selected == 0 and label.tooltip_text == "", "existing context reset synchronously cleans preview")
	_check(signals == reset_signals and radar.get_child_count() == original_children, "context reset adds no children or selection notifications")
	var restored: Dictionary = JSON.parse_string(campaign_json)
	_check(var_to_bytes(sim.snapshot()) == model and JSON.stringify(campaign) == campaign_json and State.validate(campaign) and State.validate(restored) and campaign.version == 1, "original model and optional-damage v1 remain unchanged and valid")
	_check(Sim.CONTRACTS.keys() == ["black-tide", "needle-bank", "cross-current"] and DisplayServer.get_name() == "headless" and line.owner == null, "original contracts, isolated headless presentation and no scene owner")
	viewport.free()
	await process_frame
	print("PASS stage96_hazard_course_preview_stabilization_app checks=%d failures=%d; selected/enabled resize transitions, pause, invalid recovery and native cleanup" % [checks, failures])
	quit(0 if failures == 0 else 1)
