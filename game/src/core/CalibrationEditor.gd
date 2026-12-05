extends CanvasLayer
## Mount calibration editor: a 3D stage that rigs the selected drone + weapon
## through the exact game code path, with sliders for every orientation and
## offset that feeds that path. Saving writes the override table to a JSON the
## developer can read back and bake into DroneCatalog.AIRFRAMES.

signal saved
signal closed

const DroneCatalog := preload("res://src/core/DroneCatalog.gd")

const INK := Color("edf3fa")
const MUTED := Color("a0b2c7")
const CYAN := Color("68dce7")
const ORANGE := Color("ffab62")
const PANEL := Color(0.055, 0.078, 0.11, 0.96)
const SAVE_PATH := "res://src/core/calibration_overrides.json"
const FONT_BOLD := "res://assets/ui/fonts/Rajdhani-Bold.ttf"
const FONT_SEMI := "res://assets/ui/fonts/Rajdhani-SemiBold.ttf"

const DRONES := ["sparrow", "hornet", "aegis"]
const WEAPONS := ["striker", "striker_knt6", "breaker", "breaker_volt6"]

# key -> [label, min, max, step]
const DRONE_SLIDERS := [
	["yaw", "HULL YAW", -180.0, 180.0, 1.0],
	["pitch", "HULL PITCH", -90.0, 90.0, 1.0],
	["roll", "HULL ROLL", -90.0, 90.0, 1.0],
	["weapon_yaw", "GUN YAW (DRONE)", -180.0, 180.0, 1.0],
	["weapon_pitch", "GUN PITCH (DRONE)", -90.0, 90.0, 1.0],
	["weapon_roll", "GUN ROLL (DRONE)", -90.0, 90.0, 1.0],
	["weapon_toe", "GUN TOE (SPREAD)", -45.0, 45.0, 0.5],
]
const MOUNT_SLIDERS := [
	["x", "MOUNT X", 0.0, 1.2, 0.005],
	["y", "MOUNT Y", -0.6, 0.8, 0.005],
	["z", "MOUNT Z", -0.8, 0.8, 0.005],
]
const WEAPON_SLIDERS := [
	["yaw", "GUN YAW (INSTRINSIC)", -180.0, 180.0, 1.0],
	["pitch", "GUN PITCH (INSTRINSIC)", -90.0, 90.0, 1.0],
	["roll", "GUN ROLL (INSTRINSIC)", -90.0, 90.0, 1.0],
	["mount_scale", "GUN SCALE", 0.2, 2.0, 0.01],
]
# Per-side independent positioning: turn (yaw) + x/y/z nudge.
const SIDE_SLIDERS := [
	["turn", "TURN", -180.0, 180.0, 1.0],
	["x", "LEFT / RIGHT", -0.8, 0.8, 0.005],
	["y", "UP / DOWN", -0.8, 0.8, 0.005],
	["z", "AHEAD / BACK", -0.8, 0.8, 0.005],
]

var _drone := "hornet"
var _weapon := "striker"
var _pivot: Node3D
var _frame: Node3D
var _status: Label
var _drone_rows := {}
var _mount_rows := {}
var _weapon_rows := {}
var _side_rows := {"left": {}, "right": {}}
var _drone_chips := {}
var _weapon_chips := {}
var _orbit := Vector2(25.0, -12.0)
var _dragging := false
var _stage: SubViewportContainer

func _ready() -> void:
	layer = 200
	_load_overrides()
	var root := Control.new()
	root.name = "CalibrationRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.01, 0.015, 0.025, 0.94)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 16)
	root.add_child(margin)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	margin.add_child(row)

	_stage = SubViewportContainer.new()
	_stage.name = "CalibrationStage"
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.stretch = true
	_stage.mouse_filter = Control.MOUSE_FILTER_STOP
	_stage.gui_input.connect(_on_stage_input)
	row.add_child(_stage)
	_build_viewport()

	row.add_child(_build_sidebar())
	_refresh_sliders()
	_rebuild()

func _build_viewport() -> void:
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.world_3d = World3D.new()
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_stage.add_child(viewport)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("0a1420")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("5a7290")
	environment.ambient_light_energy = 1.0
	env.environment = environment
	viewport.add_child(env)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.2, 5.2)
	camera.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	camera.fov = 38.0
	camera.current = true
	viewport.add_child(camera)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 28, 0)
	key.light_energy = 1.3
	viewport.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -140, 0)
	fill.light_color = Color(0.55, 0.72, 0.95)
	fill.light_energy = 0.6
	viewport.add_child(fill)
	_pivot = Node3D.new()
	_pivot.name = "CalibrationPivot"
	viewport.add_child(_pivot)
	_frame = Node3D.new()
	_pivot.add_child(_frame)

func _build_sidebar() -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(340, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(14)
	for side in ["left", "right", "top", "bottom"]:
		style.set("content_margin_" + side, 16)
	box.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	box.add_child(col)

	col.add_child(_label("MOUNT CALIBRATION", 22, INK, FONT_BOLD))
	col.add_child(_label("Turn the hull and guns until they sit right, then SAVE.", 12, MUTED))

	col.add_child(_label("DRONE", 12, ORANGE, FONT_SEMI))
	var drone_grid := GridContainer.new()
	drone_grid.columns = 3
	drone_grid.add_theme_constant_override("h_separation", 6)
	drone_grid.add_theme_constant_override("v_separation", 6)
	col.add_child(drone_grid)
	for id in DRONES:
		var chip := _chip(id.to_upper(), "DroneChip_" + id, func(): _pick_drone(id))
		drone_grid.add_child(chip)
		_drone_chips[id] = chip

	col.add_child(_label("WEAPON", 12, ORANGE, FONT_SEMI))
	var weapon_grid := GridContainer.new()
	weapon_grid.columns = 2
	weapon_grid.add_theme_constant_override("h_separation", 6)
	weapon_grid.add_theme_constant_override("v_separation", 6)
	col.add_child(weapon_grid)
	for id in WEAPONS:
		var chip := _chip(_weapon_name(id), "WeaponChip_" + id, func(): _pick_weapon(id))
		weapon_grid.add_child(chip)
		_weapon_chips[id] = chip

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	var sliders := VBoxContainer.new()
	sliders.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sliders.add_theme_constant_override("separation", 8)
	scroll.add_child(sliders)
	for spec in DRONE_SLIDERS:
		sliders.add_child(_slider_row(_drone_rows, spec[0], spec[1], spec[2], spec[3], spec[4], _on_drone_value))
	sliders.add_child(_label("MOUNT OFFSET", 12, ORANGE, FONT_SEMI))
	for spec in MOUNT_SLIDERS:
		sliders.add_child(_slider_row(_mount_rows, spec[0], spec[1], spec[2], spec[3], spec[4], _on_mount_value))
	sliders.add_child(_label("GUN (INSTRINSIC)", 12, ORANGE, FONT_SEMI))
	for spec in WEAPON_SLIDERS:
		sliders.add_child(_slider_row(_weapon_rows, spec[0], spec[1], spec[2], spec[3], spec[4], _on_weapon_value))
	for side in ["left", "right"]:
		sliders.add_child(_label("%s GUN · INDIVIDUAL" % side.to_upper(), 12, ORANGE, FONT_SEMI))
		for spec in SIDE_SLIDERS:
			sliders.add_child(_slider_row(_side_rows[side], spec[0], spec[1], spec[2], spec[3], spec[4], _side_handler(side)))

	_status = _label("", 12, CYAN, FONT_SEMI)
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(_status)
	col.add_child(_action_button("SAVE", "SaveButton", CYAN, _on_save))
	col.add_child(_action_button("RESET", "ResetButton", ORANGE, _on_reset))
	col.add_child(_action_button("CLOSE", "CloseButton", MUTED, _on_close))
	return box

func _pick_drone(id: String) -> void:
	_drone = id
	_refresh_sliders()
	_rebuild()

func _pick_weapon(id: String) -> void:
	_weapon = id
	_refresh_sliders()
	_rebuild()

func _rebuild() -> void:
	for child in _frame.get_children():
		_frame.remove_child(child)
		child.free()
	var drone_path := DroneCatalog.path_for(_drone, "player", DroneCatalog.TIER_MID)
	if drone_path == "" or not ResourceLoader.exists(drone_path):
		return
	var drone_packed := load(drone_path) as PackedScene
	if drone_packed == null:
		return
	var model := DroneCatalog.rig(drone_packed, _drone, 1.0, Vector3.ZERO, 0.0)
	var weapon_path := DroneCatalog.path_for(_weapon, "player", DroneCatalog.TIER_MID)
	if weapon_path != "" and ResourceLoader.exists(weapon_path):
		var weapon_packed := load(weapon_path) as PackedScene
		if weapon_packed != null:
			for side in [-1, 1]:
				var socket_name := "WeaponLeft" if side < 0 else "WeaponRight"
				var socket: Marker3D = model.get_node(socket_name)
				if socket == null:
					continue
				var gun := DroneCatalog.rig_weapon(weapon_packed, _weapon, side, absf(socket.position.x), _drone)
				socket.add_child(gun)
	_frame.add_child(model)
	var bounds := DroneCatalog.mesh_bounds(model)
	_frame.position = -bounds.get_center()
	_pivot.rotation_degrees = Vector3(_orbit.y, _orbit.x, 0.0)

func _refresh_sliders() -> void:
	for key in _drone_rows:
		var row: Dictionary = _drone_rows[key]
		var value := _drone_value(key)
		row.slider.set_value_no_signal(value)
		row.label.text = "%s · %s" % [row.caption, _fmt(value, row.step)]
	for axis in _mount_rows:
		var row: Dictionary = _mount_rows[axis]
		var value := _mount_value(axis)
		row.slider.set_value_no_signal(value)
		row.label.text = "%s · %s" % [row.caption, _fmt(value, row.step)]
	for key in _weapon_rows:
		var row: Dictionary = _weapon_rows[key]
		var value := _weapon_value(key)
		row.slider.set_value_no_signal(value)
		row.label.text = "%s · %s" % [row.caption, _fmt(value, row.step)]
	for side in ["left", "right"]:
		for key in _side_rows[side]:
			var row: Dictionary = _side_rows[side][key]
			var value := _side_value(side, key)
			row.slider.set_value_no_signal(value)
			row.label.text = "%s · %s" % [row.caption, _fmt(value, row.step)]
	for id in DRONES:
		_style_chip(_drone_chips[id], id == _drone)
	for id in WEAPONS:
		_style_chip(_weapon_chips[id], id == _weapon)

func _on_drone_value(key: String, value: float) -> void:
	_ov(_drone)[key] = value
	_drone_rows[key].label.text = "%s · %s" % [_drone_rows[key].caption, _fmt(value, _drone_rows[key].step)]
	_rebuild()

func _on_mount_value(axis: String, value: float) -> void:
	var mount := _mount_vec()
	match axis:
		"x": mount.x = value
		"y": mount.y = value
		"z": mount.z = value
	_ov(_drone)["weapon_mount"] = [mount.x, mount.y, mount.z]
	DroneCatalog.reset_anchor_cache()
	_mount_rows[axis].label.text = "%s · %s" % [_mount_rows[axis].caption, _fmt(value, _mount_rows[axis].step)]
	_rebuild()

func _on_weapon_value(key: String, value: float) -> void:
	_ov(_weapon)[key] = value
	_weapon_rows[key].label.text = "%s · %s" % [_weapon_rows[key].caption, _fmt(value, _weapon_rows[key].step)]
	_rebuild()

func _side_handler(side: String) -> Callable:
	return func(key: String, value: float): _on_side_value(side, key, value)

func _on_side_value(side: String, key: String, value: float) -> void:
	if key == "turn":
		_ov(_drone)["gun_yaw_" + side] = value
	else:
		var pos := _side_pos(side)
		match key:
			"x": pos[0] = value
			"y": pos[1] = value
			"z": pos[2] = value
		_ov(_drone)["gun_pos_" + side] = pos
	_side_rows[side][key].label.text = "%s · %s" % [_side_rows[side][key].caption, _fmt(value, _side_rows[side][key].step)]
	_rebuild()

func _side_value(side: String, key: String) -> float:
	if key == "turn":
		return _side_turn(side)
	var pos := _side_pos(side)
	match key:
		"x": return pos[0]
		"y": return pos[1]
	return pos[2]

func _side_turn(side: String) -> float:
	var ov: Dictionary = _ov_read(_drone)
	if ov.has("gun_yaw_" + side):
		return float(ov["gun_yaw_" + side])
	return float(DroneCatalog.AIRFRAMES.get(_drone, {}).get("gun_yaw_" + side, 0.0))

func _side_pos(side: String) -> Array:
	var ov: Dictionary = _ov_read(_drone)
	var value = ov.get("gun_pos_" + side)
	if value == null:
		value = DroneCatalog.AIRFRAMES.get(_drone, {}).get("gun_pos_" + side, [0.0, 0.0, 0.0])
	if value is Array:
		return [float(value[0]), float(value[1]), float(value[2])]
	if value is Vector3:
		return [value.x, value.y, value.z]
	return [0.0, 0.0, 0.0]

func _drone_value(key: String) -> float:
	var ov: Dictionary = _ov_read(_drone)
	if ov.has(key):
		return float(ov[key])
	return float(DroneCatalog.AIRFRAMES.get(_drone, {}).get(key, 0.0))

func _weapon_value(key: String) -> float:
	var ov: Dictionary = _ov_read(_weapon)
	if ov.has(key):
		return float(ov[key])
	return float(DroneCatalog.AIRFRAMES.get(_weapon, {}).get(key, 0.5 if key == "mount_scale" else 0.0))

func _mount_value(axis: String) -> float:
	var mount := _mount_vec()
	match axis:
		"x": return mount.x
		"y": return mount.y
	return mount.z

func _mount_vec() -> Vector3:
	var ov: Dictionary = _ov_read(_drone)
	if ov.has("weapon_mount"):
		var m = ov["weapon_mount"]
		if m is Array:
			return Vector3(float(m[0]), float(m[1]), float(m[2]))
		return m
	if DroneCatalog.AIRFRAMES.get(_drone, {}).has("weapon_mount"):
		return DroneCatalog.AIRFRAMES[_drone]["weapon_mount"]
	return DroneCatalog.mount_offset(_drone, 1)

func _ov(id: String) -> Dictionary:
	if not DroneCatalog.overrides.has(id):
		DroneCatalog.overrides[id] = {}
	return DroneCatalog.overrides[id]

func _ov_read(id: String) -> Dictionary:
	return DroneCatalog.overrides.get(id, {})

func _on_save() -> void:
	var data := JSON.stringify(DroneCatalog.overrides, "\t")
	var file := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		_status.text = "Save failed: %s" % error_string(FileAccess.get_open_error())
		return
	file.store_string(data)
	file.close()
	_status.text = "Saved to %s" % SAVE_PATH
	saved.emit()

func _on_reset() -> void:
	DroneCatalog.overrides.clear()
	DroneCatalog.reset_anchor_cache()
	_refresh_sliders()
	_rebuild()
	_status.text = "Reset to shipped defaults. Save to persist."

func _on_close() -> void:
	closed.emit()
	queue_free()

func _load_overrides() -> void:
	DroneCatalog.overrides = {}
	DroneCatalog.reset_anchor_cache()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if parsed is Dictionary:
		for id in parsed:
			var entry = parsed[id]
			if entry is Dictionary:
				DroneCatalog.overrides[id] = entry

func _on_stage_input(event: InputEvent) -> void:
	var pressed := false
	var rel := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		_dragging = event.pressed
	elif event is InputEventMouseMotion:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			return
		rel = event.relative
	elif event is InputEventScreenTouch:
		pressed = event.pressed
		_dragging = event.pressed
	elif event is InputEventScreenDrag:
		rel = event.relative
	else:
		return
	if rel != Vector2.ZERO and _dragging:
		_orbit.x = wrapf(_orbit.x + rel.x * 0.4, -180.0, 180.0)
		_orbit.y = clampf(_orbit.y - rel.y * 0.4, -80.0, 80.0)
		_pivot.rotation_degrees = Vector3(_orbit.y, _orbit.x, 0.0)

func _chip(text_value: String, node_name: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text_value
	button.custom_minimum_size = Vector2(0, 40)
	button.focus_mode = Control.FOCUS_NONE
	button.flat = true
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_font_override("font", load(FONT_SEMI))
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	return button

func _style_chip(button: Button, on: bool) -> void:
	if button == null:
		return
	button.add_theme_color_override("font_color", Color("04121a") if on else CYAN)
	var sb := StyleBoxFlat.new()
	sb.bg_color = CYAN if on else Color(0.1, 0.16, 0.22, 0.7)
	sb.set_corner_radius_all(9)
	sb.content_margin_left = 6
	sb.content_margin_right = 6
	button.add_theme_stylebox_override("normal", sb)
	button.add_theme_stylebox_override("hover", sb)
	button.add_theme_stylebox_override("pressed", sb)

func _slider_row(store: Dictionary, key: String, caption: String, lo: float, hi: float, step: float, handler: Callable) -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	var label := _label(caption, 13, INK, FONT_SEMI)
	box.add_child(label)
	var slider := HSlider.new()
	slider.name = "Slider_" + key
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.custom_minimum_size = Vector2(0, 30)
	slider.focus_mode = Control.FOCUS_NONE
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(slider)
	store[key] = {"slider": slider, "label": label, "caption": caption, "step": step}
	slider.value_changed.connect(func(value: float): handler.call(key, value))
	return box

func _label(text_value: String, size_px: int, color: Color, font_path := FONT_SEMI) -> Label:
	var lab := Label.new()
	lab.text = text_value
	lab.add_theme_font_size_override("font_size", size_px)
	lab.add_theme_color_override("font_color", color)
	lab.add_theme_font_override("font", load(font_path))
	return lab

func _action_button(text_value: String, node_name: String, color: Color, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text_value
	button.custom_minimum_size = Vector2(0, 46)
	button.focus_mode = Control.FOCUS_NONE
	button.flat = true
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_font_override("font", load(FONT_BOLD))
	button.add_theme_color_override("font_color", color)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	return button

func _weapon_name(id: String) -> String:
	match id:
		"striker": return "KNT-4"
		"striker_knt6": return "KNT-6"
		"breaker": return "VOLT-4"
		"breaker_volt6": return "VOLT-6"
	return id.to_upper()

func _fmt(value: float, step: float) -> String:
	if step >= 1.0:
		return "%d" % int(round(value))
	return "%.3f" % value
