extends SceneTree
## Real HUD, native picker and toggle; synthetic public snapshots in headless viewports.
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
		printerr("FAIL Stage95 app: " + note)

func _run() -> void:
	var viewport: SubViewport = SubViewport.new()
	viewport.disable_3d = true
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
	var box: VBoxContainer = label.get_parent()
	var card: Control = box.get_parent()
	radar.contact_changed.connect(func() -> void: signals.contact += 1)
	picker.item_selected.connect(func(_index: int) -> void: signals.pick += 1)
	var sim: RefCounted = Sim.new()
	# Three actual contracts x four resolutions x both original cockpit layouts.
	# Each cell checks 45 independent visual/state/layout preservation properties.
	for id: String in ["black-tide", "needle-bank", "cross-current"]:
		sim.reset(id)
		var model: PackedByteArray = var_to_bytes(sim.snapshot())
		for expedition: bool in [false, true]:
			for dimensions: Vector2i in [Vector2i(960, 600), Vector2i(1280, 720), Vector2i(1440, 900), Vector2i(1920, 1080)]:
				var tag: String = id + " " + str(dimensions) + " expedition=" + str(expedition)
				var campaign: Dictionary = State.new_campaign(dimensions.x >= 1440)
				var campaign_json: String = JSON.stringify(campaign)
				var view: Dictionary = sim.snapshot().duplicate(true)
				view.screen = "running"
				view.phase = "approach"
				view.time = 5.0
				view.scanned = false
				view.target_visible = true
				view.position = Vector2(10, 5)
				view.velocity = Vector2(-1, 0)
				view.hazards = [{"kind": "reef", "name": "北岸礁・Δ🧭", "position": Vector2.ZERO, "radius": 3.0}, {"kind": "current", "name": "东流", "position": Vector2(30, 0), "radius": 5.0}]
				view.expedition_ui = expedition
				if expedition:
					view.expedition = campaign.duplicate(true)
					view.expedition.name = "只读雷达整备"
					view.expedition.profile = {"thrust": 1.0, "rating": 1.0, "sensors": 1.0}
					view.expedition.loadout = []
				viewport.size = dimensions
				hud.present(view)
				clear.pressed.emit()
				for frame: int in range(4):
					await process_frame
				var empty_card: Rect2 = card.get_global_rect()
				var empty_height: float = radar.custom_minimum_size.y
				var old_line: Control = radar.get_node_or_null(NodePath(Preview.TREND_NODE))
				_check(not button.button_pressed and (old_line == null or not old_line.visible), "closed initially " + tag)
				picker.item_selected.emit(3)
				for frame: int in range(3):
					await process_frame
				_check(picker.selected == 3 and radar.contact_readout().id == "hazard:0", "real picker selects hazard " + tag)
				_check(label.text == radar.hazard_boundary_readout().text, "original default boundary " + tag)
				_check(not button.disabled and button.toggle_mode and button.text == "直航" and button.focus_mode == Control.FOCUS_NONE, "native toggle unchanged " + tag)
				_check(old_line == null or not old_line.visible, "selection alone has no trend " + tag)
				var boundary_card: Rect2 = card.get_global_rect()
				var radar_bounds: Rect2 = radar.get_global_rect()
				var picker_bounds: Rect2 = picker.get_global_rect()
				var projection: PackedByteArray = var_to_bytes(radar.projection())
				var selected: Dictionary = radar.contact_readout()
				var before_signals: Dictionary = signals.duplicate(true)
				var source: PackedByteArray = var_to_bytes(view)
				button.button_pressed = true
				for frame: int in range(3):
					await process_frame
				var line: Control = radar.get_node_or_null(NodePath(Preview.TREND_NODE))
				_check(is_instance_valid(line) and line.visible and bool(line.get("active")), "moving line active " + tag)
				if not is_instance_valid(line):
					viewport.free()
					quit(1)
					return
				_check(line.mouse_filter == Control.MOUSE_FILTER_IGNORE and line.owner == null, "no input or scene ownership " + tag)
				var data: Dictionary = radar.hazard_course_preview_readout()
				_check(data.status == "valid" and data.horizon_s == 60.0 and data.closest_time_s == 10.0 and data.minimum_signed_clearance_m == 2.0, "literal course result " + tag)
				_check(label.text == data.text and label.tooltip_text == data.tooltip, "same preview data in label " + tag)
				_check("60秒直航假设" in label.tooltip_text, "explicit assumption " + tag)
				_check("最小有符号圈距为最小圆心距减半径" in label.tooltip_text and "圈外为正、圈上为零、圈内为负" in label.tooltip_text, "signed semantics " + tag)
				_check(label.tooltip_text.begins_with("北岸礁・Δ🧭\n"), "Unicode tooltip preserved " + tag)
				_check(line.get("ship_x") == 10.0 and line.get("ship_y") == 5.0, "actual ship start " + tag)
				_check(line.get("closest_x") == 0.0 and line.get("closest_y") == 5.0, "closest course endpoint " + tag)
				var points: PackedVector2Array = line.call("projected_points")
				_check(points.size() == 2, "drawable trend " + tag)
				var chart: Dictionary = radar.projection().chart
				var expected_start: Vector2 = Vector2(chart.center) + (Vector2(10, 5) - Vector2(chart.origin)) * float(chart.scale)
				var expected_end: Vector2 = Vector2(chart.center) + (Vector2(0, 5) - Vector2(chart.origin)) * float(chart.scale)
				_check(points.size() == 2 and points[0].is_equal_approx(expected_start), "real chart start " + tag)
				_check(points.size() == 2 and points[1].is_equal_approx(expected_end), "real chart endpoint " + tag)
				_check(Preview.TREND_COLOR == Color(1.0, 0.8, 0.0, 0.7) and Preview.TREND_WIDTH == 2.0 and Preview.TREND_DASH_LENGTH == 6.0, "specified dashed style " + tag)
				_check(line.size == radar.size and line.anchor_right == 1.0 and line.anchor_bottom == 1.0 and line.clip_contents, "overlay follows radar bounds " + tag)
				_check(signals == before_signals and radar.contact_readout() == selected, "toggle leaves picker/identity/signals intact " + tag)
				_check(var_to_bytes(radar.projection()) == projection, "same original radar projection " + tag)
				_check(empty_height - radar.custom_minimum_size.y == 24.0 and label.size.y == 18.0 and label.size.y + box.get_theme_constant("separation") == 24.0, "same 24px budget " + tag)
				_check(card.get_global_rect() == empty_card and card.get_global_rect() == boundary_card, "same card extent " + tag)
				_check(radar.get_global_rect() == radar_bounds and picker.get_global_rect() == picker_bounds, "toggle leaves layout unchanged " + tag)
				_check(picker.size.x >= 120.0 and clear.size.x >= 58.0 and button.size.x >= 42.0 and card.get_global_rect().encloses(button.get_global_rect()), "picker and toggle usable " + tag)
				_check(not label.get_global_rect().intersects(radar.get_global_rect()) and not picker.get_global_rect().intersects(other.get_global_rect()) and not other.get_global_rect().intersects(button.get_global_rect()), "readout and controls do not overlap " + tag)
				var panels: Array[Control] = []
				var enclosed: bool = true
				var separate: bool = true
				for child: Node in hud.get("_live").get_children():
					if child is Control and child.visible:
						panels.append(child)
						enclosed = enclosed and Rect2(Vector2.ZERO, Vector2(dimensions)).encloses(child.get_global_rect())
				for a: int in range(panels.size()):
					for b: int in range(a + 1, panels.size()):
						separate = separate and not panels[a].get_global_rect().intersects(panels[b].get_global_rect())
				_check(enclosed, "all live panels inside viewport " + tag)
				_check(separate, "all live panels separate " + tag)
				var restored: Dictionary = JSON.parse_string(campaign_json)
				_check(var_to_bytes(view) == source and var_to_bytes(sim.snapshot()) == model and JSON.stringify(campaign) == campaign_json and State.validate(campaign) and State.validate(restored) and campaign.version == 1 and Sim.CONTRACTS.keys() == ["black-tide", "needle-bank", "cross-current"] and DisplayServer.get_name() == "headless", "snapshot/model/v1/quickplay preservation " + tag)
				view.screen = "paused"
				hud.present(view)
				_check(line.call("projected_points") == points and button.button_pressed, "pause preserves frozen course " + tag)
				await process_frame
				_check(line.call("projected_points") == points and radar.hazard_course_preview_readout() == data, "no elapsed-time drift " + tag)
				view.screen = "running"
				view.velocity = Vector2.ZERO
				hud.present(view)
				_check(not line.visible and line.call("projected_points").is_empty(), "stationary removes line " + tag)
				_check(button.button_pressed and radar.hazard_course_preview_readout().closest_time_s == 0.0 and "60秒直航假设" in label.tooltip_text, "stationary preview still valid " + tag)
				view.velocity = Vector2(-2, 0)
				hud.present(view)
				_check(line.visible and radar.get_node(NodePath(Preview.TREND_NODE)) == line and line.get("closest_x") == 0.0, "moving resumes same adapter " + tag)
				var faster: bool = radar.hazard_course_preview_readout().closest_time_s == 5.0
				view.hazards.reverse()
				hud.present(view)
				_check(faster and radar.hazard_course_preview_readout().id == "hazard:1" and line.visible and line.call("projected_points") == points, "velocity refresh and unique-identity reorder " + tag)
				view.hazards.reverse()
				hud.present(view)
				other.button_pressed = true
				_check(other.button_pressed and not button.button_pressed and not line.visible, "motion closes trend " + tag)
				_check(label.text == radar.hazard_motion_readout().text and label.tooltip_text == radar.hazard_motion_readout().tooltip, "original motion tooltip " + tag)
				button.button_pressed = true
				_check(not other.button_pressed and line.visible and radar.get_node(NodePath(Preview.TREND_NODE)) == line, "course reuses one child " + tag)
				button.button_pressed = false
				_check(not line.visible and line.call("projected_points").is_empty() and label.text == radar.hazard_boundary_readout().text, "off restores boundary and removes trend " + tag)
				button.button_pressed = true
				view.velocity = Vector2(NAN, 0)
				hud.present(view)
				_check(not line.visible and label.text == "直航圈距预览不可用" and label.tooltip_text == "", "bad speed removes stale line/tooltip " + tag)
				view.erase("velocity")
				hud.present(view)
				_check(not line.visible and button.button_pressed and label.tooltip_text == "", "missing speed clears line " + tag)
				view.velocity = Vector2(-1, 0)
				hud.present(view)
				_check(line.visible and line.call("projected_points") == points, "valid speed immediately restores " + tag)
				clear.pressed.emit()
				_check(not line.visible and not button.button_pressed and button.disabled and radar.custom_minimum_size.y == empty_height, "native clear resets trend and budget " + tag)
				picker.item_selected.emit(3)
				button.button_pressed = true
				view.phase = "success"
				hud.present(view)
				_check(not line.visible and not button.button_pressed and label.tooltip_text == "", "terminal clears trend " + tag)
				view.phase = "approach"
				hud.present(view)
				picker.item_selected.emit(3)
				button.button_pressed = true
				radar.reset_contact_context()
				_check(not line.visible and line.call("projected_points").is_empty() and button.disabled and not button.button_pressed and var_to_bytes(sim.snapshot()) == model and JSON.stringify(campaign) == campaign_json, "context reset clears without persistence " + tag)
	viewport.free()
	await process_frame
	print("PASS stage95_hazard_course_preview_app checks=%d failures=%d; real picker/toggles, four resolutions, three quickplay contracts; headless geometry only" % [checks, failures])
	quit(0 if failures == 0 else 1)
