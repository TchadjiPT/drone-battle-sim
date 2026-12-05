extends Control

signal closed

const DroneCatalog := preload("res://src/core/DroneCatalog.gd")
const ToonStyle := preload("res://src/core/ToonStyle.gd")

const NAVY := Color("09121f")
const RAISED := Color("16273c")
const BORDER := Color("293d53")
const INK := Color("edf3fa")
const MUTED := Color("a0b2c7")
const CYAN := Color("68dce7")
const ORANGE := Color("ffab62")
const LEVEL_WIDTH := 190
const FONT_MEDIUM := "res://assets/ui/fonts/Rajdhani-Medium.ttf"
const FONT_SEMIBOLD := "res://assets/ui/fonts/Rajdhani-SemiBold.ttf"
const FONT_BOLD := "res://assets/ui/fonts/Rajdhani-Bold.ttf"

var _font_medium: FontFile
var _font_semibold: FontFile
var _font_bold: FontFile
var _summary: Label
var _scroll: ScrollContainer
var _track: HBoxContainer
var _popup: Control
var _popup_title: Label
var _popup_amount: Label
var _popup_desc: Label
var _popup_note: Label
var _popup_icon: TextureRect
var _viewer_container: SubViewportContainer
var _viewer_viewport: SubViewport
var _viewer_active := false
var _viewer_pivot: Node3D
var _viewer_has_model := false
var _dragging := false
var _dragged := false
var _last_x := 0.0
var _drag_distance := 0.0

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_font_medium = load(FONT_MEDIUM) as FontFile
	_font_semibold = load(FONT_SEMIBOLD) as FontFile
	_font_bold = load(FONT_BOLD) as FontFile
	var backdrop := ColorRect.new()
	backdrop.color = NAVY
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 42)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var column := _vbox(22)
	margin.add_child(column)
	var header := _hbox(16)
	column.add_child(header)
	var title := _label("PILOT PROGRESS", 30, INK, 2)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var total := _label("", 18, ORANGE, 2)
	total.name = "TotalProgress"
	total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(total)
	header.add_child(_button("CLOSE", "CloseButton", close))
	_summary = _label("", 20, CYAN, 1)
	_summary.name = "ProgressSummary"
	column.add_child(_summary)
	column.add_child(_label("DRAG TO EXPLORE · TAP A REWARD FOR DETAILS", 14, MUTED, 1))
	var points := _label("", 15, CYAN, 1)
	points.name = "PointsSummary"
	column.add_child(points)
	_scroll = ScrollContainer.new()
	_scroll.name = "ProgressScroll"
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	column.add_child(_scroll)
	_track = _hbox(0)
	_track.name = "ProgressTrack"
	_track.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_scroll.add_child(_track)
	_build_popup()
	hide()

func open() -> void:
	_summary.text = "LEVEL %d · %s TO LEVEL %d" % [GameState.pilot_level, GameState.progress_caption(), GameState.pilot_level + 1]
	var total := find_child("TotalProgress", true, false) as Label
	total.text = "%s TOTAL PP" % GameState._grouped(GameState.progress_points)
	var points := find_child("PointsSummary", true, false) as Label
	points.text = "CRATE POINTS  %d / %d" % [GameState.crate_points, GameState.CRATE_POINT_COST]
	for child in _track.get_children():
		_track.remove_child(child)
		child.queue_free()
	var final_level := maxi(20, GameState.pilot_level + 10)
	for level in range(1, final_level + 1):
		_track.add_child(_level_marker(level))
	_popup.hide()
	show()
	call_deferred("_center_current")

func close() -> void:
	_dragging = false
	_popup.hide()
	hide()
	closed.emit()

func _center_current() -> void:
	_scroll.scroll_horizontal = maxi(0, (GameState.pilot_level - 2) * LEVEL_WIDTH)

func _level_marker(level: int) -> Control:
	var reward := GameState.rewards_for_level(level)
	var received := GameState.progress_points >= GameState.level_threshold(level)
	var current := level == GameState.pilot_level + 1
	var column := _vbox(10)
	column.custom_minimum_size = Vector2(LEVEL_WIDTH, 300)
	column.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var state := _label("RECEIVED" if received else ("NEXT REWARD" if current else "UPCOMING"), 12, CYAN if received else MUTED, 1)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(state)
	var reward_button := _button("", "RewardLevel_%d" % level, _show_reward.bind(level))
	reward_button.custom_minimum_size = Vector2(76, 76)
	reward_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	reward_button.tooltip_text = "Level %d rewards" % level
	reward_button.modulate = Color.WHITE if received else Color(0.72, 0.78, 0.86, 1)
	reward_button.icon = _reward_texture(reward)
	reward_button.expand_icon = true
	var icon_holder := Control.new()
	icon_holder.name = "RewardIcon_%d" % level
	icon_holder.custom_minimum_size = Vector2(76, 76)
	icon_holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_holder.add_child(reward_button)
	column.add_child(icon_holder)
	var amount := int(reward.get("amount", 1))
	if amount > 1:
		var badge := _label("x%s" % GameState._grouped(amount), 15, ORANGE, 2)
		badge.name = "RewardAmount_%d" % level
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		badge.add_theme_color_override("font_outline_color", NAVY)
		badge.add_theme_constant_override("outline_size", 4)
		icon_holder.add_child(badge)
		badge.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
		badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
		badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
		badge.offset_left = -4
		badge.offset_right = 2
		badge.offset_top = -6
		badge.offset_bottom = 4
	var level_label := _label("LEVEL %d" % level, 22, ORANGE if current else INK, 2)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(level_label)
	var pointer := _label("%s PP" % GameState._grouped(GameState.level_threshold(level)), 16, CYAN if received else MUTED, 1)
	pointer.name = "Pointer_%d" % level
	pointer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(pointer)
	var fill := ProgressBar.new()
	fill.name = "LevelFill_%d" % level
	fill.custom_minimum_size = Vector2(LEVEL_WIDTH, 12)
	fill.show_percentage = false
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fill.add_theme_stylebox_override("background", _fill(RAISED, 4))
	fill.add_theme_stylebox_override("fill", _fill(CYAN if received else Color("31536b"), 4))
	var previous := GameState.level_threshold(level - 1)
	var span := GameState.level_threshold(level) - previous
	fill.value = clampf(float(GameState.progress_points - previous) / float(span) * 100.0, 0.0, 100.0)
	column.add_child(fill)
	return column

func _reward_texture(reward: Dictionary) -> Texture2D:
	return load(GameState.reward_icon_path(reward)) as Texture2D

func _show_reward(level: int) -> void:
	if _dragged:
		return
	var reward := GameState.rewards_for_level(level)
	var received := GameState.progress_points >= GameState.level_threshold(level)
	var detail: Dictionary = GameState.reward_detail(reward)
	_popup_title.text = "%s · LEVEL %d" % [String(detail.get("title", "REWARD")), level]
	var amount := int(detail.get("amount", 1))
	_popup_amount.text = "x%s" % GameState._grouped(amount) if amount > 1 else ""
	_popup_desc.text = String(detail.get("description", ""))
	_popup_note.text = "Added to your inventory." if received else "%s PP MORE TO UNLOCK" % GameState._grouped(GameState.level_threshold(level) - GameState.progress_points)
	var model := String(detail.get("model", ""))
	if model != "":
		_load_detail_model(model)
		_viewer_container.visible = true
		_popup_icon.visible = false
	else:
		_clear_detail_model()
		_viewer_container.visible = false
		_popup_icon.visible = true
		_popup_icon.texture = load(String(detail.get("icon", ""))) as Texture2D
	_popup.show()

func _process(delta: float) -> void:
	var active: bool = _viewer_has_model and _popup.visible
	if _viewer_viewport != null and _viewer_active != active:
		_viewer_active = active
		_viewer_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	if active:
		_viewer_pivot.rotation_degrees.y += delta * 22.0

func _clear_detail_model() -> void:
	_viewer_has_model = false
	if _viewer_pivot == null:
		return
	for child in _viewer_pivot.get_children():
		_viewer_pivot.remove_child(child)
		child.queue_free()

func _load_detail_model(path: String) -> void:
	_clear_detail_model()
	if path == "" or not ResourceLoader.exists(path):
		return
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return
	for child in inst.get_children():
		if child is Camera3D or child is Light3D:
			child.queue_free()
	ToonStyle.apply(inst)
	var bounds := DroneCatalog.mesh_bounds(inst)
	var longest := maxf(maxf(bounds.size.x, bounds.size.y), bounds.size.z)
	var scale := 2.0 / maxf(longest, 0.001)
	inst.scale = Vector3.ONE * scale
	inst.position = -bounds.get_center() * scale
	_viewer_pivot.add_child(inst)
	_viewer_pivot.rotation_degrees.y = 25.0
	_viewer_has_model = true

func _build_popup() -> void:
	_popup = Control.new()
	_popup.name = "RewardPopup"
	_popup.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_popup)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.07, 0.9)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup.add_child(center)
	var panel := PanelContainer.new()
	panel.name = "RewardDetailPanel"
	panel.custom_minimum_size = Vector2(640, 360)
	panel.add_theme_stylebox_override("panel", _fill(RAISED, 14, 26))
	center.add_child(panel)
	var lines := _vbox(18)
	panel.add_child(lines)

	var title_row := _hbox(14)
	_popup_title = _label("", 26, ORANGE, 2)
	_popup_title.name = "RewardPopupTitle"
	_popup_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_popup_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title_row.add_child(_popup_title)
	_popup_amount = _label("", 22, CYAN, 2)
	_popup_amount.name = "RewardAmount"
	_popup_amount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title_row.add_child(_popup_amount)
	lines.add_child(title_row)

	var body := _hbox(22)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lines.add_child(body)

	var info := _vbox(14)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(info)
	_popup_desc = _label("", 17, INK, 0)
	_popup_desc.name = "RewardDesc"
	_popup_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_popup_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	info.add_child(_popup_desc)
	_popup_note = _label("", 15, CYAN, 1)
	_popup_note.name = "RewardNote"
	_popup_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(_popup_note)

	var viewer := Control.new()
	viewer.name = "RewardViewerCard"
	viewer.custom_minimum_size = Vector2(300, 280)
	viewer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	viewer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(viewer)
	var gradient := TextureRect.new()
	gradient.name = "RewardViewerGradient"
	gradient.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gradient.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	gradient.stretch_mode = TextureRect.STRETCH_SCALE
	gradient.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gradient.texture = _viewer_gradient()
	viewer.add_child(gradient)
	_viewer_container = SubViewportContainer.new()
	_viewer_container.name = "RewardViewer3D"
	_viewer_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_viewer_container.stretch = true
	_viewer_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	viewer.add_child(_viewer_container)
	_popup_icon = TextureRect.new()
	_popup_icon.name = "RewardViewerIcon"
	_popup_icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_popup_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_popup_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_popup_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_popup_icon.set_meta("inset", 36)
	_popup_icon.offset_left = 36
	_popup_icon.offset_right = -36
	_popup_icon.offset_top = 30
	_popup_icon.offset_bottom = -30
	viewer.add_child(_popup_icon)
	_build_viewer_viewport()

	lines.add_child(_button("CLOSE", "CloseRewardPopup", func(): _popup.hide()))
	_popup.hide()

func _viewer_gradient() -> GradientTexture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color("1d3149"))
	grad.set_color(1, Color("33597a"))
	var tex := GradientTexture2D.new()
	tex.gradient = grad
	tex.fill_from = Vector2(0, 0)
	tex.fill_to = Vector2(1, 1)
	tex.width = 256
	tex.height = 256
	return tex

func _build_viewer_viewport() -> void:
	var viewport := SubViewport.new()
	viewport.name = "RewardViewerViewport"
	viewport.own_world_3d = true
	viewport.world_3d = World3D.new()
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_viewer_viewport = viewport
	_viewer_active = false
	_viewer_container.add_child(viewport)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0, 0, 0, 0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("5a7290")
	environment.ambient_light_energy = 1.0
	env.environment = environment
	viewport.add_child(env)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 1.1, 4.6)
	camera.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
	camera.fov = 38.0
	camera.current = true
	viewport.add_child(camera)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-42, 28, 0)
	key.light_energy = 1.25
	viewport.add_child(key)
	var fill_light := DirectionalLight3D.new()
	fill_light.rotation_degrees = Vector3(-20, -140, 0)
	fill_light.light_color = Color(0.55, 0.72, 0.95)
	fill_light.light_energy = 0.55
	viewport.add_child(fill_light)
	_viewer_pivot = Node3D.new()
	_viewer_pivot.name = "RewardViewerPivot"
	viewport.add_child(_viewer_pivot)

func _input(event: InputEvent) -> void:
	if not visible or _popup.visible:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed and _scroll.get_global_rect().has_point(event.position):
			_dragging = true
			_dragged = false
			_drag_distance = 0.0
			_last_x = event.position.x
		elif not event.pressed:
			_dragging = false
	elif event is InputEventMouseMotion and _dragging:
		_scroll.scroll_horizontal -= int(event.relative.x)
		_drag_distance += absf(event.relative.x)
		_dragged = _drag_distance > 5.0
	elif event is InputEventScreenTouch:
		if event.pressed and _scroll.get_global_rect().has_point(event.position):
			_dragging = true
			_dragged = false
			_drag_distance = 0.0
			_last_x = event.position.x
		elif not event.pressed:
			_dragging = false
	elif event is InputEventScreenDrag and _dragging:
		_scroll.scroll_horizontal -= int(event.relative.x)
		_drag_distance += absf(event.relative.x)
		_dragged = _drag_distance > 5.0

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _popup.visible:
			_popup.hide()
		else:
			close()
		get_viewport().set_input_as_handled()

func _button(text: String, node_name: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.flat = true
	button.custom_minimum_size = Vector2(0, 40)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _font_semibold)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", INK)
	button.pressed.connect(action)
	return button

func _label(text: String, font_size: int, color: Color, weight: int = 0) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	if weight == 2:
		label.add_theme_font_override("font", _font_bold)
	elif weight == 1:
		label.add_theme_font_override("font", _font_semibold)
	else:
		label.add_theme_font_override("font", _font_medium)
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

func _fill(fill: Color, radius: int, padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style
