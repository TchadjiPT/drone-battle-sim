extends Control

const NAVY := Color("09121f")
const RAISED := Color("16273c")
const BORDER := Color("293d53")
const INK := Color("edf3fa")
const MUTED := Color("a0b2c7")
const CYAN := Color("68dce7")
const ORANGE := Color("ffab62")
const ERROR := Color("ffb0a3")
const CASE := Color("101c2c")
const CARD_BG := Color("153143")
const CAR_HEIGHT := 214.0
const ITEM_SIZE := Vector2(158, 178)
const ITEM_SPACING := 176.0
const CENTER_SCALE := 1.26
const SCALE_DECAY := 0.68
const ARROW_SIZE := Vector2(46, 132)
const FONT_MEDIUM := "res://assets/ui/fonts/Rajdhani-Medium.ttf"
const FONT_SEMIBOLD := "res://assets/ui/fonts/Rajdhani-SemiBold.ttf"
const FONT_BOLD := "res://assets/ui/fonts/Rajdhani-Bold.ttf"
const SNAP_STREAM := preload("res://assets/sfx/ab_snap.wav")
const DroneCatalog := preload("res://src/core/DroneCatalog.gd")
const ToonStyle := preload("res://src/core/ToonStyle.gd")

var _pad_index := -1
var _focus := "drone"
var _candidates: Array = []
var _selected := 0
var _car_held := false
var _drag_active := false

var _title: Label
var _note: Label
var _drone_btn: Button
var _left_btn: Button
var _right_btn: Button
var _chassis_label: Label
var _carousel_caption: Label
var _carousel: Control
var _items: Array = []
var _arrow_left: Button
var _arrow_right: Button
var _action_btn: Button
var _snap: AudioStreamPlayer
var _car_moved := 0.0
var _car_tween: Tween
var _car_vel := 0.0
var _car_last_time := 0.0
var _glowed := -1
var _offset := 0.0
var _drone_filter := "ALL"
var _filter_bar: Control
var _filter_btns: Array = []
var _font_medium: FontFile
var _font_semibold: FontFile
var _font_bold: FontFile

var _viewer_container: SubViewportContainer
var _viewer_viewport: SubViewport
var _viewer_pivot: Node3D
var _camera: Camera3D
var _viewer_dragging := false
var _cam_target := Vector3.ZERO
var _cam_offset := Vector3(0, 1.0, 5.0)
var _sockets := {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font_medium = load(FONT_MEDIUM) as FontFile
	_font_semibold = load(FONT_SEMIBOLD) as FontFile
	_font_bold = load(FONT_BOLD) as FontFile
	_snap = AudioStreamPlayer.new()
	_snap.stream = SNAP_STREAM
	_snap.bus = "SFX"
	_snap.volume_db = -12.0
	add_child(_snap)
	var backdrop := ColorRect.new()
	backdrop.color = NAVY
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	set_process(false)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 30)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 22)
	add_child(margin)
	var lines := _vbox(18)
	margin.add_child(lines)

	var head := _hbox(12)
	lines.add_child(head)
	_title = _label("PAD", 26, INK, false, 2)
	_title.name = "PadMenuTitle"
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_title)
	head.add_child(_flat_button("CLOSE", "PadClose", close))

	var body := _hbox(34)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.add_child(body)

	var left := Control.new()
	left.name = "PadStage"
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.7
	left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(left)
	left.add_child(_build_viewer())
	_carousel = Control.new()
	_carousel.name = "PadCarousel"
	_carousel.clip_contents = true
	_carousel.mouse_filter = Control.MOUSE_FILTER_STOP
	_carousel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_carousel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_carousel.offset_left = 6
	_carousel.offset_right = -6
	_carousel.offset_bottom = -6
	_carousel.offset_top = -CAR_HEIGHT
	_carousel.gui_input.connect(_carousel_input)
	_carousel.resized.connect(_layout)
	left.add_child(_carousel)
	_carousel_caption = _label("", 12, MUTED, false, 1)
	_carousel_caption.position = Vector2(60, 8)
	_carousel_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carousel.add_child(_carousel_caption)
	_arrow_left = _arrow("PadArrowLeft", -1)
	_arrow_right = _arrow("PadArrowRight", 1)
	_carousel.add_child(_arrow_left)
	_carousel.add_child(_arrow_right)
	_filter_bar = _build_filter_bar()
	left.add_child(_filter_bar)

	var right := _vbox(20)
	right.custom_minimum_size = Vector2(320, 0)
	right.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(right)
	right.add_child(_selector("DRONE", "PadDrone", _set_focus.bind("drone")))
	right.add_child(_selector("LEFT MOUNT", "PadLeft", _set_focus.bind("left")))
	right.add_child(_selector("RIGHT MOUNT", "PadRight", _set_focus.bind("right")))
	var chassis := _vbox(3)
	right.add_child(chassis)
	chassis.add_child(_label("CHASSIS", 13, MUTED, false, 1))
	_chassis_label = _label("- / -", 22, ORANGE, false, 2)
	_chassis_label.name = "PadChassis"
	chassis.add_child(_chassis_label)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(spacer)
	_action_btn = _filled_button("EQUIP", "PadAction", CYAN, _apply_action)
	_action_btn.add_theme_font_override("font", _font_bold)
	right.add_child(_action_btn)
	_note = _label("", 14, MUTED, true)
	_note.name = "PadNote"
	_note.custom_minimum_size.y = 20
	right.add_child(_note)
	hide()

func _selector(caption: String, node_name: String, action: Callable) -> Control:
	var block := _vbox(4)
	block.add_child(_label(caption, 12, MUTED, false, 1))
	var button := Button.new()
	button.name = node_name
	button.text = ""
	button.flat = false
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 50)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _font_bold)
	button.add_theme_font_size_override("font_size", 18)
	button.pressed.connect(action)
	match node_name:
		"PadDrone":
			_drone_btn = button
		"PadLeft":
			_left_btn = button
		"PadRight":
			_right_btn = button
	block.add_child(button)
	return block

# A bordered, hoverable panel for the DRONE / LEFT MOUNT / RIGHT MOUNT focus
# selectors. The active one (the carousel it currently drives) gets a cyan edge.
func _style_card(button: Button, active: bool) -> void:
	var base := StyleBoxFlat.new()
	base.bg_color = CARD_BG if active else RAISED
	base.border_color = CYAN if active else BORDER
	base.set_border_width_all(2 if active else 1)
	base.set_corner_radius_all(12)
	base.content_margin_left = 14
	base.content_margin_right = 12
	base.content_margin_top = 8
	base.content_margin_bottom = 8
	base.shadow_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.22) if active else Color(0, 0, 0, 0)
	base.shadow_size = 10 if active else 0
	var hover := base.duplicate() as StyleBoxFlat
	hover.border_color = CYAN
	var pressed := base.duplicate() as StyleBoxFlat
	pressed.bg_color = base.bg_color.darkened(0.22)
	button.add_theme_stylebox_override("normal", base)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", base)
	button.add_theme_color_override("font_color", INK if active else MUTED)

const DRONE_CATEGORIES := ["ALL", "Attacker", "Defender", "Support", "Scout"]

func _build_filter_bar() -> Control:
	var bar := HBoxContainer.new()
	bar.name = "PadDroneFilter"
	bar.add_theme_constant_override("separation", 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	bar.offset_left = 8
	bar.offset_right = -8
	bar.offset_top = 6
	bar.offset_bottom = 42
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	for cat in DRONE_CATEGORIES:
		var chip := Button.new()
		chip.name = "PadFilter_%s" % cat.to_upper()
		chip.text = cat.to_upper()
		chip.flat = false
		chip.custom_minimum_size = Vector2(0, 34)
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.add_theme_font_override("font", _font_semibold)
		chip.add_theme_font_size_override("font_size", 13)
		chip.pressed.connect(_set_filter.bind(cat))
		_style_chip(chip, cat == _drone_filter)
		bar.add_child(chip)
		_filter_btns.append(chip)
	return bar

func _style_chip(chip: Button, active: bool) -> void:
	var base := StyleBoxFlat.new()
	base.bg_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.16) if active else Color(0, 0, 0, 0)
	base.border_color = CYAN if active else BORDER
	base.set_border_width_all(1)
	base.set_corner_radius_all(16)
	base.content_margin_left = 14
	base.content_margin_right = 14
	var hover := base.duplicate() as StyleBoxFlat
	hover.border_color = CYAN
	chip.add_theme_stylebox_override("normal", base)
	chip.add_theme_stylebox_override("hover", hover)
	chip.add_theme_stylebox_override("pressed", base)
	chip.add_theme_stylebox_override("focus", base)
	chip.add_theme_color_override("font_color", INK if active else MUTED)

func _set_filter(cat: String) -> void:
	if _drone_filter == cat:
		return
	_drone_filter = cat
	_offset = -1.0
	_selected = 0
	_rebuild()

func _category_color(role: String) -> Color:
	match role:
		"Attacker":
			return Color("ff7a5c")
		"Defender":
			return Color("68dce7")
		"Support":
			return Color("7ee08a")
		"Scout":
			return Color("b48cff")
		_:
			return MUTED

func _build_viewer() -> Control:
	_viewer_container = SubViewportContainer.new()
	_viewer_container.name = "PadViewerSurface"
	_viewer_container.stretch = true
	_viewer_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewer_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_viewer_container.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_viewer_container.gui_input.connect(_viewer_input)
	_viewer_viewport = SubViewport.new()
	_viewer_viewport.name = "PadViewerViewport"
	_viewer_viewport.size = Vector2i(760, 460)
	_viewer_viewport.world_3d = World3D.new()
	_viewer_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewer_viewport.msaa_3d = SubViewport.MSAA_2X
	_viewer_container.add_child(_viewer_viewport)
	var world := Node3D.new()
	_viewer_viewport.add_child(world)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = CASE
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("5a7290")
	environment.ambient_light_energy = 0.75
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.environment = environment
	world.add_child(env)
	_camera = Camera3D.new()
	_camera.position = Vector3(0, 1.0, 5.0)
	_camera.fov = 40.0
	world.add_child(_camera)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 28, 0)
	key.light_energy = 1.5
	world.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-20, -140, 0)
	fill.light_energy = 0.55
	fill.light_color = Color("9fc6e8")
	world.add_child(fill)
	_viewer_pivot = Node3D.new()
	world.add_child(_viewer_pivot)
	return _viewer_container

func _process(delta: float) -> void:
	if visible and not _viewer_dragging and _focus == "drone":
		_viewer_pivot.rotation_degrees.y += 12.0 * delta

func open(pad_index: int) -> void:
	if pad_index < 0 or pad_index >= GameState.roster.size():
		return
	_pad_index = pad_index
	_focus = "drone"
	_offset = -1.0
	show()
	set_process(true)
	_viewer_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_set_note("")
	_rebuild()

func close() -> void:
	set_process(false)
	_viewer_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	hide()

# ----- state helpers -----------------------------------------------------

func _deployed_id() -> String:
	if _pad_index < 0 or _pad_index >= GameState.roster.size():
		return ""
	return String(GameState.roster[_pad_index].get("id", ""))

func _deployed_entry() -> Dictionary:
	if _pad_index < 0 or _pad_index >= GameState.roster.size():
		return {}
	return GameState.roster[_pad_index]

func _mounted_index(drone_id: String, side: int) -> int:
	if drone_id == "":
		return -1
	var tag := "%s:%s" % [drone_id, GameState.side_tag(side)]
	for i in GameState.weapons.size():
		if String(GameState.weapons[i].get("mount", "")) == tag:
			return i
	return -1

func _focused_side() -> int:
	return GameState.SIDE_LEFT if _focus == "left" else GameState.SIDE_RIGHT

func _rebuild() -> void:
	_title.text = "PAD %02d · DEPLOYMENT" % (_pad_index + 1)
	_drone_btn.text = _deployed_drone_name()
	_left_btn.text = _weapon_name(_mounted_index(_deployed_id(), GameState.SIDE_LEFT))
	_right_btn.text = _weapon_name(_mounted_index(_deployed_id(), GameState.SIDE_RIGHT))
	_style_card(_drone_btn, _focus == "drone")
	_style_card(_left_btn, _focus == "left")
	_style_card(_right_btn, _focus == "right")
	if _filter_bar != null:
		_filter_bar.visible = _focus == "drone"
		for chip in _filter_btns:
			_style_chip(chip, String(chip.text).to_lower() == _drone_filter.to_lower())
	_update_chassis()
	_build_carousel()
	_refresh_viewer()
	_update_action()

func _deployed_drone_name() -> String:
	var id := _deployed_id()
	if id == "":
		return "EMPTY"
	return _drone_display_name(id)

func _drone_display_name(id: String) -> String:
	for entry in GameState.roster:
		if String(entry.get("id", "")) == id:
			return String(entry.get("name", id.to_upper()))
	for entry in GameState.hangar:
		if String(entry.get("id", "")) == id:
			return String(entry.get("name", id.to_upper()))
	return id.to_upper()

func _weapon_name(index: int) -> String:
	if index < 0 or index >= GameState.weapons.size():
		return "EMPTY"
	return String(GameState.weapons[index].get("name", "EMPTY"))

func _update_chassis() -> void:
	var id := _deployed_id()
	if id == "":
		_chassis_label.text = "- / -"
		return
	var used := GameState.chassis_used(id)
	var limit := int(GameState.chassis_limit(_deployed_entry()))
	_chassis_label.text = "%d / %d" % [used, limit]
	_chassis_label.add_theme_color_override("font_color", ORANGE)

# ----- carousel ----------------------------------------------------------

func _drone_candidates() -> Array:
	var result: Array = []
	var current: Dictionary = GameState.roster[_pad_index]
	if String(current.get("id", "")) != "":
		result.append({"kind": "drone", "id": String(current.id), "name": String(current.get("name", "")), "hangar": -1, "system": int(current.system), "role": String(current.get("role", ""))})
	for i in GameState.hangar.size():
		var entry: Dictionary = GameState.hangar[i]
		if String(entry.get("id", "")) == "":
			continue
		var role := String(entry.get("role", ""))
		if _drone_filter != "ALL" and role != _drone_filter:
			continue
		result.append({"kind": "drone", "id": String(entry.get("id", "")), "name": String(entry.get("name", "")), "hangar": i, "system": int(entry.system), "role": role})
	return result

func _weapon_candidates(side: int) -> Array:
	var result: Array = []
	var drone_id := _deployed_id()
	var mounted := _mounted_index(drone_id, side)
	if mounted >= 0:
		var weapon: Dictionary = GameState.weapons[mounted]
		result.append({"kind": "mounted", "index": mounted, "name": String(weapon.get("name", "")), "system": int(weapon.system), "id": String(weapon.id)})
	for i in GameState.weapons.size():
		var weapon: Dictionary = GameState.weapons[i]
		if String(weapon.get("id", "")) == "" or not GameState.is_ready(weapon):
			continue
		if String(weapon.get("mount", "")) != "":
			continue
		result.append({"kind": "avail", "index": i, "name": String(weapon.get("name", "")), "system": int(weapon.system), "id": String(weapon.id)})
	return result

func _default_selection() -> int:
	if _focus == "drone":
		for i in _candidates.size():
			if int(_candidates[i].hangar) == -1:
				return i
		return 0
	var want := _mounted_index(_deployed_id(), _focused_side())
	for i in _candidates.size():
		if int(_candidates[i].index) == want:
			return i
	return 0

func _build_carousel() -> void:
	_candidates = _drone_candidates() if _focus == "drone" else _weapon_candidates(_focused_side())
	_carousel_caption.text = ""
	if _car_tween != null:
		_car_tween.kill()
		_car_tween = null
	for item in _items:
		_carousel.remove_child(item)
		item.queue_free()
	_items = []
	_glowed = -1
	if _candidates.is_empty():
		_selected = 0
		_offset = 0.0
		return
	_selected = clampi(_selected, 0, _candidates.size() - 1)
	for i in _candidates.size():
		var candidate: Dictionary = _candidates[i]
		var cell := Button.new()
		cell.name = "PadItem_%d" % i
		cell.flat = false
		cell.size = ITEM_SIZE
		cell.pivot_offset = ITEM_SIZE * 0.5
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cell.pressed.connect(_item_pressed.bind(i))
		var block := _vbox(4)
		block.mouse_filter = Control.MOUSE_FILTER_IGNORE
		block.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		block.offset_left = 9
		block.offset_right = -9
		block.offset_top = 8
		block.offset_bottom = -8
		cell.add_child(block)
		if _focus == "drone":
			var role := String(candidate.get("role", ""))
			if role != "":
				var tag := _label(role.to_upper(), 10, _category_color(role), false, 2)
				tag.position = Vector2(12, 7)
				tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
				tag.z_index = 5
				cell.add_child(tag)
		var picture := TextureRect.new()
		picture.custom_minimum_size = Vector2(0, 92)
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		picture.texture = _item_icon(String(candidate.get("id", "")))
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		block.add_child(picture)
		var name_label := _label(String(candidate.get("name", "")), 15, INK, false, 2)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.clip_contents = true
		block.add_child(name_label)
		var sub := _label(_candidate_sub(candidate), 11, MUTED, false, 1)
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.clip_contents = true
		block.add_child(sub)
		_carousel.add_child(cell)
		_items.append(cell)
	if _offset < 0.0:
		_offset = float(_default_selection())
		_selected = int(roundf(_offset))
	_layout()

func _item_icon(id: String) -> Texture2D:
	if id == "":
		return null
	var path := "res://assets/icons/%s.png" % id
	if not ResourceLoader.exists(path, "Texture2D"):
		return null
	return ResourceLoader.load(path, "Texture2D") as Texture2D

func _layout() -> void:
	if _items.is_empty():
		_layout_arrows()
		return
	var center_y := (_carousel.size.y) * 0.5
	var nearest := clampi(_selected, 0, _items.size() - 1)
	for i in _items.size():
		var cell: Button = _items[i]
		var d := float(i) - _offset
		var ad := absf(d)
		var visual := minf(ad, 4.0)
		var s := CENTER_SCALE * pow(SCALE_DECAY, visual)
		cell.scale = Vector2.ONE * s
		cell.position = Vector2(_carousel.size.x * 0.5 + d * ITEM_SPACING - ITEM_SIZE.x * 0.5, center_y - ITEM_SIZE.y * 0.5)
		cell.modulate.a = clampf(1.0 - visual * 0.24, 0.34, 1.0)
		cell.z_index = 100 - int(visual * 10.0)
	if nearest != _glowed:
		_glowed = nearest
		for i in _items.size():
			_style_item(_items[i], i == nearest)
	_layout_arrows()

func _layout_arrows() -> void:
	if _carousel == null:
		return
	var ay := (_carousel.size.y - ARROW_SIZE.y) * 0.5
	_arrow_left.position = Vector2(8, ay)
	_arrow_right.position = Vector2(maxf(_carousel.size.x - ARROW_SIZE.x - 8.0, 0.0), ay)
	_arrow_left.z_index = 200
	_arrow_right.z_index = 200

func _style_item(cell: Button, selected: bool) -> void:
	var style := StyleBoxFlat.new()
	if selected:
		style.bg_color = CARD_BG
		style.border_color = CYAN
		style.set_border_width_all(2)
		style.shadow_color = Color(CYAN.r, CYAN.g, CYAN.b, 0.5)
		style.shadow_size = 16
	else:
		style.bg_color = CASE
		style.border_color = BORDER
		style.set_border_width_all(1)
	style.set_corner_radius_all(14)
	for state in ["normal", "hover", "pressed", "focus"]:
		cell.add_theme_stylebox_override(state, style)

func _set_offset(value: float) -> void:
	_offset = clampf(value, 0.0, maxf(float(_items.size() - 1), 0.0))
	_layout()

func _item_pressed(index: int) -> void:
	if _drag_active or _car_moved > 8.0:
		return
	_select(index)

func _carousel_step(direction: int) -> void:
	_select(clampi(_selected + direction, 0, _candidates.size() - 1))

func _carousel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			if mouse.pressed:
				_begin_drag()
			else:
				_end_drag()
		elif mouse.button_index == MOUSE_BUTTON_WHEEL_UP:
			_carousel_step(-1)
		elif mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_carousel_step(1)
	elif event is InputEventMouseMotion and _car_held:
		_drag_by((event as InputEventMouseMotion).relative.x)
	elif event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_begin_drag()
		else:
			_end_drag()
	elif event is InputEventScreenDrag and _car_held:
		_drag_by((event as InputEventScreenDrag).relative.x)

func _begin_drag() -> void:
	_car_held = true
	_car_moved = 0.0
	_drag_active = false
	_car_vel = 0.0
	_car_last_time = Time.get_ticks_msec() / 1000.0
	if _car_tween != null:
		_car_tween.kill()
		_car_tween = null

func _drag_by(relative_x: float) -> void:
	_car_moved += absf(relative_x)
	if _car_moved > 10.0:
		_drag_active = true
	var before := _offset
	_set_offset(_offset - relative_x / ITEM_SPACING)
	var now := Time.get_ticks_msec() / 1000.0
	var dt := now - _car_last_time
	if dt > 0.0001:
		_car_vel = (_offset - before) / dt
		_car_last_time = now

func _end_drag() -> void:
	_car_held = false
	if _drag_active:
		# Project the flick velocity forward before snapping, so a fast swipe glides
		# past one or two cards instead of stopping dead on the nearest one.
		var projected := _offset + _car_vel * 0.16
		_select(clampi(roundi(projected), 0, _candidates.size() - 1))
	_car_moved = 0.0
	_drag_active = false
	_car_vel = 0.0

func _candidate_sub(candidate: Dictionary) -> String:
	if _focus == "drone":
		var id := String(candidate.get("id", ""))
		var deployed := int(candidate.get("hangar", -1)) == -1
		var tag := "DEPLOYED" if deployed else "GEN %d · S%d · CHASSIS %d" % [int(GameState.item_info(id).generation), int(candidate.get("system", 3)), int(GameState.chassis_limit({"id": id, "system": int(candidate.get("system", 3))}))]
		return tag
	var index := int(candidate.get("index", -1))
	if index < 0:
		return "CLEAR THIS MOUNT"
	var id := String(candidate.get("id", ""))
	if String(candidate.get("kind", "")) == "mounted":
		return "MOUNTED · %d CHASSIS" % GameState.weapon_capacity(id)
	var ordinal := 0
	for i in mini(index + 1, GameState.weapons.size()):
		if String(GameState.weapons[i].get("id", "")) == id:
			ordinal += 1
	return "S%d · COPY %02d · %d CHASSIS" % [int(candidate.get("system", 3)), maxi(ordinal, 1), GameState.weapon_capacity(id)]

# ----- selection ---------------------------------------------------------

func _select(index: int) -> void:
	if index < 0 or index >= _candidates.size():
		return
	_selected = index
	_glowed = -1
	_layout()
	_tween_to(index)
	_refresh_viewer()
	_update_action()
	_play_snap()

func _tween_to(index: int) -> void:
	if _car_tween != null:
		_car_tween.kill()
	var dist := absf(float(index) - _offset)
	var dur := clampf(0.24 + dist * 0.05, 0.26, 0.5)
	_car_tween = create_tween()
	_car_tween.tween_method(_set_offset, _offset, float(index), dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)

func _play_snap() -> void:
	if _snap != null:
		_snap.play()

func _arrow(node_name: String, direction: int) -> Button:
	var button := Button.new()
	button.name = node_name
	button.flat = true
	button.size = ARROW_SIZE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(_carousel_step.bind(direction))
	button.draw.connect(_draw_chevron.bind(button, direction))
	return button

func _draw_chevron(button: Button, direction: int) -> void:
	var color := CYAN if button.get_global_rect().has_point(button.get_global_mouse_position()) else MUTED
	var mid := button.size * 0.5
	var tip := Vector2(mid.x + float(direction) * 11.0, mid.y)
	var top := Vector2(mid.x - float(direction) * 9.0, mid.y - 20.0)
	var bottom := Vector2(mid.x - float(direction) * 9.0, mid.y + 20.0)
	button.draw_polyline(PackedVector2Array([top, tip, bottom]), color, 4.0, true)

# ----- action button -----------------------------------------------------

func _action_state() -> Dictionary:
	if _candidates.is_empty():
		return {"enabled": false, "label": "NOTHING", "mode": "none", "accent": MUTED}
	var candidate: Dictionary = _candidates[_selected]
	if _focus == "drone":
		if int(candidate.get("hangar", -1)) == -1:
			return {"enabled": true, "label": "UNEQUIP", "mode": "undeploy", "accent": ORANGE}
		return {"enabled": true, "label": "EQUIP", "mode": "deploy", "accent": CYAN}
	var drone_id := _deployed_id()
	if drone_id == "":
		return {"enabled": false, "label": "DEPLOY A DRONE", "mode": "none", "accent": MUTED}
	var kind := String(candidate.get("kind", ""))
	if kind == "mounted":
		return {"enabled": true, "label": "UNEQUIP", "mode": "unequip", "accent": ORANGE}
	return {"enabled": true, "label": "EQUIP", "mode": "equip", "accent": CYAN}

func _update_action() -> void:
	var st := _action_state()
	_action_btn.text = String(st.label)
	_action_btn.disabled = not bool(st.enabled)
	_style_action(_action_btn, st.accent if bool(st.enabled) else Color("33465c"))

func _style_action(button: Button, accent: Color) -> void:
	var normal := _filled_style(accent, 0.85)
	var hover := _filled_style(accent, 1.0)
	var pressed := _filled_style(accent.darkened(0.22), 1.0)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", normal)
	var font := Color(0.03, 0.08, 0.13) if accent != Color("33465c") else MUTED
	button.add_theme_color_override("font_color", font)
	button.add_theme_color_override("font_disabled_color", Color(0.6, 0.66, 0.72))

func _filled_style(color: Color, alpha: float) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(color.r, color.g, color.b, alpha)
	box.set_corner_radius_all(12)
	box.set_border_width_all(0)
	return box

func _apply_action() -> void:
	if _candidates.is_empty():
		return
	var st := _action_state()
	var mode := String(st.mode)
	if mode == "none":
		return
	var candidate: Dictionary = _candidates[_selected]
	var stay_index := -1
	match mode:
		"deploy":
			var err := GameState.deploy_drone(int(candidate.hangar), _pad_index)
			if err != "":
				_set_note(err, true)
				return
			_set_note("Drone deployed.")
		"undeploy":
			var err := GameState.undeploy_drone(_pad_index)
			if err != "":
				_set_note(err, true)
				return
			_set_note("Pad cleared.")
		"equip":
			if not GameState.equip_weapon(int(candidate.index), _deployed_id(), _focused_side()):
				_set_note("That loadout exceeds the chassis limit, or could not be saved.", true)
				return
			_set_note("Weapon equipped.")
			stay_index = int(candidate.index)
		"unequip":
			var index := int(candidate.index)
			if index < 0:
				index = _mounted_index(_deployed_id(), _focused_side())
			if index >= 0 and not GameState.unequip_weapon(index):
				_set_note("Could not remove that weapon.", true)
				return
			_set_note("Weapon removed.")
			stay_index = index
	_offset = -1.0
	_selected = -1
	_rebuild()
	if stay_index >= 0:
		# Keep the carousel parked on the same weapon card after equipping or
		# unequipping, so a follow-up tap can't drift onto a neighbour by mistake.
		for i in _candidates.size():
			if int(_candidates[i].get("index", -1)) == stay_index:
				_select(i)
				break
	else:
		_play_snap()

# ----- viewer ------------------------------------------------------------

func _viewer_config() -> Dictionary:
	if _candidates.is_empty():
		return {"drone": _deployed_id(), "left": -1, "right": -1}
	var candidate: Dictionary = _candidates[clampi(_selected, 0, _candidates.size() - 1)]
	if _focus == "drone":
		if int(candidate.get("hangar", -1)) == -1:
			var id := _deployed_id()
			return {"drone": id, "left": _mounted_index(id, GameState.SIDE_LEFT), "right": _mounted_index(id, GameState.SIDE_RIGHT)}
		return {"drone": String(candidate.get("id", "")), "left": -1, "right": -1}
	var drone_id := _deployed_id()
	var li := _mounted_index(drone_id, GameState.SIDE_LEFT)
	var ri := _mounted_index(drone_id, GameState.SIDE_RIGHT)
	var index := int(candidate.get("index", -1))
	if _focus == "left":
		li = index
	else:
		ri = index
	return {"drone": drone_id, "left": li, "right": ri}

func _refresh_viewer() -> void:
	for child in _viewer_pivot.get_children():
		_viewer_pivot.remove_child(child)
		child.queue_free()
	_viewer_pivot.rotation_degrees.y = 25.0
	_sockets = {}
	var config := _viewer_config()
	var drone_id := String(config.drone)
	if drone_id == "":
		var solo := int(config.left if _focus == "left" else config.right)
		if _focus != "drone" and solo >= 0:
			var weapon := _instantiate(String(GameState.weapons[solo].id))
			if weapon != null:
				_viewer_pivot.add_child(weapon)
				_fit(weapon, 2.0)
		_cam_target = Vector3(0, -0.4, 0)
		_cam_offset = Vector3(0, 1.4, 5.0)
		_apply_camera()
		return
	var drone_path := DroneCatalog.path_for(drone_id, "player", GameState.graphics_tier)
	if drone_path == "" or not ResourceLoader.exists(drone_path):
		return
	var drone_packed := ResourceLoader.load(drone_path) as PackedScene
	if drone_packed == null:
		return
	# Build through the shared rig so the deployment viewer uses the same aligned socket
	# frame (forward-axis correction + centered mesh) as the battle scene, so what you
	# configure here matches what you fly.
	var model := DroneCatalog.rig(drone_packed, drone_id, 0.8, Vector3.ZERO, 0.0)
	_viewer_pivot.add_child(model)
	for side in [GameState.SIDE_LEFT, GameState.SIDE_RIGHT]:
		var index := int(config.left if side == GameState.SIDE_LEFT else config.right)
		if index < 0 or index >= GameState.weapons.size():
			continue
		var weapon_id := String(GameState.weapons[index].id)
		var path := DroneCatalog.path_for(weapon_id, "player", GameState.graphics_tier)
		if path == "" or not ResourceLoader.exists(path):
			continue
		var packed := ResourceLoader.load(path) as PackedScene
		if packed == null:
			continue
		var socket_name := "WeaponLeft" if side == GameState.SIDE_LEFT else "WeaponRight"
		var socket: Marker3D = model.get_node(socket_name)
		socket.add_child(DroneCatalog.rig_weapon(packed, weapon_id, side, absf(socket.position.x), drone_id))
		_sockets[side] = socket
	var bounds := DroneCatalog.mesh_bounds(model)
	model.position -= bounds.get_center()
	if _focus == "drone" or not _sockets.has(_focused_side()):
		_cam_target = Vector3(0, -0.7, 0)
		_cam_offset = Vector3(0, 1.6, 5.2)
	else:
		_cam_target = (_sockets[_focused_side()] as Marker3D).global_position + Vector3(0, -0.45, 0)
		_cam_offset = Vector3(2.9 * _focused_side(), 0.9, 3.7)
	_apply_camera()

func _apply_camera() -> void:
	_camera.position = _cam_target + _cam_offset
	_camera.look_at(_cam_target, Vector3.UP)

func _instantiate(id: String) -> Node3D:
	var path := DroneCatalog.path_for(id, "player", GameState.graphics_tier)
	if path == "" or not ResourceLoader.exists(path):
		return null
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return null
	var model := packed.instantiate() as Node3D
	if model == null:
		return null
	for child in model.get_children():
		if child is Camera3D or child is Light3D:
			child.queue_free()
	ToonStyle.apply(model)
	return model

func _fit(node: Node3D, target: float) -> void:
	var bounds := DroneCatalog.mesh_bounds(node)
	var longest := maxf(maxf(bounds.size.x, bounds.size.y), bounds.size.z)
	var scale := target / maxf(longest, 0.001)
	node.scale = Vector3.ONE * scale
	node.position = -bounds.get_center() * scale

func _viewer_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		if mouse.button_index == MOUSE_BUTTON_LEFT:
			_viewer_dragging = mouse.pressed
		elif mouse.button_index == MOUSE_BUTTON_WHEEL_UP:
			_spin_viewer(14.0)
		elif mouse.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_spin_viewer(-14.0)
	elif event is InputEventMouseMotion and _viewer_dragging:
		_spin_viewer((event as InputEventMouseMotion).relative.x * 0.5)
	elif event is InputEventScreenTouch:
		_viewer_dragging = (event as InputEventScreenTouch).pressed
	elif event is InputEventScreenDrag:
		_spin_viewer((event as InputEventScreenDrag).relative.x * 0.5)

func _spin_viewer(degrees: float) -> void:
	if _focus == "drone":
		_viewer_pivot.rotation_degrees.y += degrees
	else:
		_cam_offset = _cam_offset.rotated(Vector3.UP, deg_to_rad(degrees))
		_apply_camera()

# ----- actions -----------------------------------------------------------

func _set_focus(focus: String) -> void:
	_focus = focus
	_offset = -1.0
	_selected = 0
	_set_note("")
	_rebuild()

func _set_note(message: String, is_error: bool = false) -> void:
	_note.text = message
	_note.add_theme_color_override("font_color", ERROR if is_error else MUTED)

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		close()
		get_viewport().set_input_as_handled()

# ----- widgets -----------------------------------------------------------

func _flat_button(text: String, node_name: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.flat = true
	button.custom_minimum_size = Vector2(0, 42)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_font_override("font", _font_semibold)
	button.add_theme_color_override("font_color", INK)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	return button

func _filled_button(text: String, node_name: String, accent: Color, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.flat = false
	button.custom_minimum_size = Vector2(0, 52)
	button.add_theme_font_size_override("font_size", 18)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
	_style_action(button, accent)
	return button

func _label(text: String, font_size: int, color: Color, wrap: bool = false, weight: int = 0) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if weight == 2:
		label.add_theme_font_override("font", _font_bold)
	elif weight == 1:
		label.add_theme_font_override("font", _font_semibold)
	if wrap:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _hbox(spacing: int) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", spacing)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box

func _vbox(spacing: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", spacing)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return box
