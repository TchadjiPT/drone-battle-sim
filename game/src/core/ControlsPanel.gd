extends VBoxContainer
## Shared settings pane: Aerie SETTINGS tab and the match pause menu.

signal changed

const INK := Color("edf3fa")
const MUTED := Color("a0b2c7")
const DIM := Color("5a6b80")
const CYAN := Color("68dce7")
const CYAN_SOFT := Color("9ff0f7")
const ORANGE := Color("ffab62")
const ERROR := Color("ffb0a3")
const SURFACE := Color(0.055, 0.10, 0.16, 0.92)
const CARD := Color(0.045, 0.08, 0.13)
const CARD_HOVER := Color(0.07, 0.12, 0.19)
const CARD_ON := Color(0.06, 0.13, 0.19)
const BORDER := Color("293d53")
const FONT_SEMIBOLD := "res://assets/ui/fonts/Rajdhani-SemiBold.ttf"
const FONT_BOLD := "res://assets/ui/fonts/Rajdhani-Bold.ttf"

var _music_slider: HSlider
var _sound_slider: HSlider
var _music_value: Label
var _sound_value: Label
var _size_slider: HSlider
var _stick_slider: HSlider
var _size_value: Label
var _stick_value: Label
var _swap_button: Button
var _platform_button: Button
var _aim_cards: Dictionary = {}
var _aim_labels: Dictionary = {}
var _aim_previews: Dictionary = {}
var _aim_states: Dictionary = {}
var _tier_buttons: Array[Button] = []
var _status: Label

func _ready() -> void:
	add_theme_constant_override("separation", 14)
	custom_minimum_size.x = 560

	var audio := _category("AUDIO", CYAN)
	_music_slider = _slider("MusicSlider", 0.0, 1.0, 0.05, GameState.music_volume)
	_music_slider.value_changed.connect(_on_music)
	_music_value = _value_label()
	audio.add_child(_slider_row("MUSIC", _music_slider, _music_value))
	_sound_slider = _slider("SoundSlider", 0.0, 1.0, 0.05, GameState.sound_volume)
	_sound_slider.value_changed.connect(_on_sound)
	_sound_value = _value_label()
	audio.add_child(_slider_row("SOUND", _sound_slider, _sound_value))

	var aim := _category("AIM POINTER", CYAN)
	var aim_row := HBoxContainer.new()
	aim_row.add_theme_constant_override("separation", 12)
	aim.add_child(aim_row)
	for style in ["dot", "ring", "cross"]:
		aim_row.add_child(_aim_card(style))

	var graphics := _category("GRAPHICS", CYAN)
	var tier_row := HBoxContainer.new()
	tier_row.add_theme_constant_override("separation", 10)
	graphics.add_child(tier_row)
	for tier in 3:
		var button := Button.new()
		button.name = "Tier%d" % tier
		button.text = ["LOW", "MEDIUM", "HIGH"][tier]
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(0, 46)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size", 15)
		button.add_theme_font_override("font", load(FONT_BOLD))
		_apply_button_styles(button, 10)
		button.pressed.connect(_on_tier.bind(tier))
		tier_row.add_child(button)
		_tier_buttons.append(button)
	graphics.add_child(_caption("Lower quality uses lighter model detail for older hardware."))

	var touch := _category("TOUCH LAYOUT", CYAN)
	_size_slider = _slider("ButtonSizeSlider", 0.7, 1.5, 0.05, GameState.control_scale)
	_size_slider.value_changed.connect(_on_size)
	_size_value = _value_label()
	touch.add_child(_slider_row("BUTTON SIZE", _size_slider, _size_value))
	_stick_slider = _slider("StickSizeSlider", 0.7, 1.5, 0.05, GameState.stick_scale)
	_stick_slider.value_changed.connect(_on_stick)
	_stick_value = _value_label()
	touch.add_child(_slider_row("STICK SIZE", _stick_slider, _stick_value))
	var swap_row := HBoxContainer.new()
	swap_row.add_theme_constant_override("separation", 12)
	touch.add_child(swap_row)
	swap_row.add_child(_row_title("SWAP SIDES"))
	var swap_spacer := Control.new()
	swap_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	swap_row.add_child(swap_spacer)
	_swap_button = _pill("SwapSidesToggle", Vector2(86, 38))
	_swap_button.pressed.connect(_on_swap)
	swap_row.add_child(_swap_button)
	var layout_row := HBoxContainer.new()
	layout_row.add_theme_constant_override("separation", 12)
	touch.add_child(layout_row)
	var layout_text := VBoxContainer.new()
	layout_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout_text.add_theme_constant_override("separation", 2)
	layout_row.add_child(layout_text)
	layout_text.add_child(_row_title("CUSTOMIZE LAYOUT"))
	layout_text.add_child(_caption("Drag the touch controls, set their size and opacity."))
	var layout_button := _outline_button("CustomizeLayoutButton", "EDIT", Vector2(96, 38))
	layout_button.pressed.connect(_on_customize)
	layout_row.add_child(layout_button)

	var dev := _category("DEVELOPER", ORANGE)
	var platform_row := HBoxContainer.new()
	platform_row.add_theme_constant_override("separation", 12)
	dev.add_child(platform_row)
	var platform_text := VBoxContainer.new()
	platform_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	platform_text.add_theme_constant_override("separation", 2)
	platform_row.add_child(platform_text)
	platform_text.add_child(_row_title("PLATFORM"))
	platform_text.add_child(_caption("Force the touch or PC control set for testing."))
	_platform_button = _pill("PlatformToggle", Vector2(96, 38))
	_platform_button.pressed.connect(_on_platform)
	platform_row.add_child(_platform_button)
	var calib_row := HBoxContainer.new()
	calib_row.add_theme_constant_override("separation", 12)
	dev.add_child(calib_row)
	var calib_text := VBoxContainer.new()
	calib_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	calib_text.add_theme_constant_override("separation", 2)
	calib_row.add_child(calib_text)
	calib_text.add_child(_row_title("CALIBRATE MOUNTS"))
	calib_text.add_child(_caption("Tune drone and gun rig angles, then save overrides."))
	var calib_button := _outline_button("CalibrateButton", "EDIT", Vector2(96, 38))
	calib_button.pressed.connect(_on_calibrate)
	calib_row.add_child(calib_button)

	add_child(_caption("PC: mouse steers, click fires, Q/E reload, F ability, Space climbs, Esc pauses. Touch: joystick moves, drag steers."))
	_status = Label.new()
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", CYAN)
	_status.add_theme_font_override("font", load(FONT_SEMIBOLD))
	add_child(_status)
	# Drag-to-scroll even when a touch starts on a button: past a tap threshold the
	# list pans and that button's tap is suppressed; a clean tap still activates it.
	for node in find_children("*", "Button", true, false):
		var btn := node as Button
		if btn != null:
			var pan_state := {"down": false, "pan": false, "acc": Vector2.ZERO, "rem": 0.0}
			btn.gui_input.connect(_control_pan_input.bind(btn, pan_state))
	refresh()

func refresh() -> void:
	_music_slider.set_value_no_signal(GameState.music_volume)
	_sound_slider.set_value_no_signal(GameState.sound_volume)
	_size_slider.set_value_no_signal(GameState.control_scale)
	_stick_slider.set_value_no_signal(GameState.stick_scale)
	_music_value.text = "%d%%" % int(round(GameState.music_volume * 100.0))
	_sound_value.text = "%d%%" % int(round(GameState.sound_volume * 100.0))
	_size_value.text = "%d%%" % int(round(GameState.control_scale * 100.0))
	_stick_value.text = "%d%%" % int(round(GameState.stick_scale * 100.0))
	_swap_button.text = "ON" if GameState.controls_swapped else "OFF"
	_swap_button.add_theme_color_override("font_color", CYAN if GameState.controls_swapped else DIM)
	var ft := GameState.force_touch
	_platform_button.text = "AUTO" if ft == -1 else ("TOUCH" if ft == 1 else "PC")
	_platform_button.add_theme_color_override("font_color", CYAN if ft != -1 else DIM)
	for style in _aim_cards:
		var card: PanelContainer = _aim_cards[style]
		var selected: bool = GameState.aim_style == style
		card.set_meta("selected", selected)
		_face_card(card, style)
		_aim_labels[style].add_theme_color_override("font_color", INK if selected else MUTED)
		_aim_previews[style].queue_redraw()
	for tier in _tier_buttons.size():
		var active: bool = tier == GameState.graphics_tier
		_tier_buttons[tier].set_pressed_no_signal(active)
		_tier_buttons[tier].add_theme_color_override("font_color", INK if active else MUTED)
		_tier_buttons[tier].add_theme_color_override("font_hover_color", INK if active else CYAN_SOFT)

func _apply(key: String, value: Variant) -> void:
	var error := GameState.set_control(key, value)
	_status.text = error
	_status.add_theme_color_override("font_color", ERROR if error != "" else CYAN)
	refresh()
	if error == "":
		changed.emit()

func _on_music(value: float) -> void:
	_apply("music_volume", value)

func _on_sound(value: float) -> void:
	_apply("sound_volume", value)

func _on_size(value: float) -> void:
	_apply("control_scale", value)

func _on_stick(value: float) -> void:
	_apply("stick_scale", value)

func _on_swap() -> void:
	_apply("controls_swapped", not GameState.controls_swapped)

func _on_tier(tier: int) -> void:
	var error := GameState.set_graphics_tier(tier)
	_status.text = error
	_status.add_theme_color_override("font_color", ERROR if error != "" else CYAN)
	refresh()
	if error == "":
		changed.emit()

func _on_platform() -> void:
	var next := GameState.force_touch + 1
	if next > 1:
		next = -1
	_status.text = GameState.set_force_touch(next)
	_status.add_theme_color_override("font_color", ERROR if _status.text != "" else CYAN)
	refresh()
	if _status.text == "":
		changed.emit()

func _on_customize() -> void:
	var editor := preload("res://src/core/LayoutEditor.gd").new()
	editor.name = "LayoutEditor"
	editor.saved.connect(_on_layout_saved)
	get_tree().root.add_child(editor)

func _on_calibrate() -> void:
	var editor := preload("res://src/core/CalibrationEditor.gd").new()
	editor.name = "CalibrationEditor"
	get_tree().root.add_child(editor)

func _on_layout_saved() -> void:
	_status.text = "Layout saved."
	_status.add_theme_color_override("font_color", CYAN)
	changed.emit()

func _category(title: String, accent: Color) -> VBoxContainer:
	var panel := PanelContainer.new()
	var surface := StyleBoxFlat.new()
	surface.bg_color = SURFACE
	surface.border_color = BORDER
	surface.set_border_width_all(1)
	surface.set_corner_radius_all(14)
	surface.content_margin_left = 16
	surface.content_margin_right = 16
	surface.content_margin_top = 14
	surface.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", surface)
	# The panel fills most of each box and stops input, so forward a plain drag on
	# its surface to the scroll list; buttons/sliders on top still claim their own.
	var pan_state := {"down": false, "rem": 0.0}
	panel.gui_input.connect(_bg_pan_input.bind(panel, pan_state))
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	var tick := ColorRect.new()
	tick.color = accent
	tick.custom_minimum_size = Vector2(3, 14)
	tick.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(tick)
	var label := Label.new()
	label.text = title
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", MUTED)
	label.add_theme_font_override("font", load(FONT_BOLD))
	head.add_child(label)
	return box

func _caption(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 12)
	label.add_theme_color_override("font_color", DIM)
	label.add_theme_font_override("font", load(FONT_SEMIBOLD))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _row_title(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", INK)
	label.add_theme_font_override("font", load(FONT_SEMIBOLD))
	label.custom_minimum_size.x = 110
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _value_label() -> Label:
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", MUTED)
	label.add_theme_font_override("font", load(FONT_SEMIBOLD))
	label.custom_minimum_size.x = 44
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func _slider_row(title: String, slider: HSlider, value: Label) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.add_child(_row_title(title))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(slider)
	row.add_child(value)
	return row

func _aim_card(style: String) -> PanelContainer:
	var card := PanelContainer.new()
	card.name = "AimCard_%s" % style
	card.custom_minimum_size = Vector2(0, 132)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.set_meta("drag_card", true)
	card.set_meta("selected", false)
	var state := {"down": false, "pan": false, "acc": Vector2.ZERO, "rem": 0.0, "hover": false}
	_aim_states[style] = state
	card.add_theme_stylebox_override("panel", _card_face(false, false))
	card.gui_input.connect(_card_input.bind(card, style, state))
	card.mouse_entered.connect(func() -> void:
		state.hover = true
		_face_card(card, style))
	card.mouse_exited.connect(func() -> void:
		state.hover = false
		_face_card(card, style))
	var inset := MarginContainer.new()
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		inset.add_theme_constant_override(side, 10)
	card.add_child(inset)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inset.add_child(box)
	var preview := Control.new()
	preview.custom_minimum_size.y = 62
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview.draw.connect(_draw_preview.bind(preview, style))
	box.add_child(preview)
	var label := Label.new()
	label.text = style.to_upper()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_color_override("font_color", MUTED)
	label.add_theme_font_override("font", load(FONT_BOLD))
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(label)
	_aim_cards[style] = card
	_aim_labels[style] = label
	_aim_previews[style] = preview
	return card

func _face_card(card: PanelContainer, style: String) -> void:
	var state: Dictionary = _aim_states[style]
	card.add_theme_stylebox_override("panel", _card_face(bool(card.get_meta("selected", false)), bool(state.hover)))

func _card_face(selected: bool, hover: bool) -> StyleBoxFlat:
	var face := StyleBoxFlat.new()
	face.set_corner_radius_all(12)
	if selected:
		face.bg_color = CARD_ON
		face.border_color = CYAN
		face.set_border_width_all(2)
	elif hover:
		face.bg_color = CARD_HOVER
		face.border_color = Color(CYAN, 0.55)
		face.set_border_width_all(1)
	else:
		face.bg_color = CARD
		face.border_color = BORDER
		face.set_border_width_all(1)
	return face

func _card_input(event: InputEvent, card: PanelContainer, style: String, state: Dictionary) -> void:
	var delta := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			state.down = true
			state.pan = false
			state.acc = Vector2.ZERO
		else:
			if state.down and not state.pan:
				_apply("aim_style", style)
			state.down = false
			state.pan = false
		card.accept_event()
	elif event is InputEventScreenTouch:
		if event.pressed:
			state.down = true
			state.pan = false
			state.acc = Vector2.ZERO
		else:
			if state.down and not state.pan:
				_apply("aim_style", style)
			state.down = false
			state.pan = false
		card.accept_event()
	elif event is InputEventMouseMotion and state.down and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		delta = event.relative
		card.accept_event()
	elif event is InputEventScreenDrag and state.down:
		delta = event.relative
		card.accept_event()
	else:
		return
	if delta == Vector2.ZERO:
		return
	state.acc = Vector2(state.acc) + delta
	if not state.pan and Vector2(state.acc).length() > 8.0:
		state.pan = true
	if state.pan:
		_pan(scroll_ancestor(card), delta.y, state)

static func scroll_ancestor(node: Node) -> ScrollContainer:
	var p := node.get_parent()
	while p != null:
		if p is ScrollContainer:
			return p
		p = p.get_parent()
	return null

static func _pan(scroll: ScrollContainer, dy: float, state: Dictionary) -> void:
	if scroll == null:
		return
	state.rem = float(state.get("rem", 0.0)) + dy
	var step := int(state.rem)
	if step != 0:
		scroll.scroll_vertical -= step
		state.rem = float(state.rem) - float(step)

static func enable_drag_scroll(scroll: ScrollContainer) -> void:
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.mouse_filter = Control.MOUSE_FILTER_STOP
	var state := {"down": false, "rem": 0.0}
	scroll.gui_input.connect(_scroll_input.bind(scroll, state))

static func _scroll_input(event: InputEvent, scroll: ScrollContainer, state: Dictionary) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		state.down = event.pressed
		state.rem = 0.0
		scroll.accept_event()
	elif event is InputEventScreenTouch:
		state.down = event.pressed
		state.rem = 0.0
		scroll.accept_event()
	elif event is InputEventMouseMotion and state.down and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_pan(scroll, event.relative.y, state)
		scroll.accept_event()
	elif event is InputEventScreenDrag and state.down:
		_pan(scroll, event.relative.y, state)
		scroll.accept_event()

# Drag-to-scroll for a panel surface that stops input (a category box). A plain
# drag pans the ancestor list; interactive children still receive their own events.
static func _bg_pan_input(event: InputEvent, host: Control, state: Dictionary) -> void:
	var delta := Vector2.ZERO
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		state.down = event.pressed
		state.rem = 0.0
	elif event is InputEventScreenTouch:
		state.down = event.pressed
		state.rem = 0.0
	elif event is InputEventMouseMotion and state.down and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		delta = event.relative
	elif event is InputEventScreenDrag and state.down:
		delta = event.relative
	else:
		return
	if delta == Vector2.ZERO:
		return
	_pan(scroll_ancestor(host), delta.y, state)
	host.accept_event()

# Drag-to-scroll that starts on a button: once the pointer travels past a tap
# threshold we mark the drag and disable the button so its release won't fire,
# then pan the ancestor list. A clean tap never disables it, so it still works.
# Drag-to-scroll that starts on a button. A clean tap must reach the button, so
# we never consume the press/release of a tap; only once the pointer travels past
# a tap threshold do we mark the drag, disable the button (so its release won't
# fire) and start panning the ancestor list. Re-enabling happens on release.
static func _control_pan_input(event: InputEvent, host: Button, state: Dictionary) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			state.down = true
			state.pan = false
			state.acc = Vector2.ZERO
			return
		var panning := bool(state.pan)
		if panning and host.disabled:
			host.disabled = false
		state.down = false
		state.pan = false
		if panning:
			host.accept_event()
		return
	elif event is InputEventScreenTouch:
		if event.pressed:
			state.down = true
			state.pan = false
			state.acc = Vector2.ZERO
			return
		var panning := bool(state.pan)
		if panning and host.disabled:
			host.disabled = false
		state.down = false
		state.pan = false
		if panning:
			host.accept_event()
		return
	var delta := Vector2.ZERO
	if event is InputEventMouseMotion and state.down and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
		delta = event.relative
	elif event is InputEventScreenDrag and state.down:
		delta = event.relative
	else:
		return
	if delta == Vector2.ZERO:
		return
	state.acc = Vector2(state.acc) + delta
	if not bool(state.pan) and Vector2(state.acc).length() > 8.0:
		state.pan = true
	if bool(state.pan):
		host.disabled = true
		host.accept_event()
		_pan(scroll_ancestor(host), delta.y, state)

func _draw_preview(preview: Control, style: String) -> void:
	var at := preview.size * 0.5
	var selected: bool = GameState.aim_style == style
	var ink := CYAN if selected else Color(0.63, 0.70, 0.78, 0.75)
	var shadow := Color(0.02, 0.05, 0.08, 0.8)
	match style:
		"dot":
			preview.draw_circle(at, 6.0, shadow)
			preview.draw_circle(at, 3.6, ink)
		"ring":
			preview.draw_arc(at, 14.0, 0.0, TAU, 48, shadow, 5.0, true)
			preview.draw_arc(at, 14.0, 0.0, TAU, 48, ink, 2.4, true)
			preview.draw_circle(at, 2.2, ink)
		_:
			for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				preview.draw_line(at + direction * 8.0, at + direction * 19.0, shadow, 5.0, true)
				preview.draw_line(at + direction * 8.0, at + direction * 19.0, ink, 2.4, true)
			preview.draw_circle(at, 2.2, ink)

func _apply_button_styles(button: Button, radius: int) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = CARD
	normal.border_color = BORDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(radius)
	var hover := StyleBoxFlat.new()
	hover.bg_color = CARD_HOVER
	hover.border_color = Color(CYAN, 0.55)
	hover.set_border_width_all(1)
	hover.set_corner_radius_all(radius)
	var pressed := StyleBoxFlat.new()
	pressed.bg_color = CARD_ON
	pressed.border_color = CYAN
	pressed.set_border_width_all(2)
	pressed.set_corner_radius_all(radius)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color(0, 0, 0, 0)
	focus.border_color = Color(CYAN, 0.35)
	focus.set_border_width_all(1)
	focus.set_corner_radius_all(radius)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("focus", focus)
	button.add_theme_color_override("font_color", MUTED)
	button.add_theme_color_override("font_hover_color", CYAN_SOFT)
	button.add_theme_color_override("font_pressed_color", INK)

func _pill(node_name: String, size: Vector2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.custom_minimum_size = size
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_font_override("font", load(FONT_BOLD))
	var normal := StyleBoxFlat.new()
	normal.bg_color = CARD
	normal.border_color = BORDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(int(size.y * 0.5))
	var hover := StyleBoxFlat.new()
	hover.bg_color = CARD_HOVER
	hover.border_color = Color(CYAN, 0.55)
	hover.set_border_width_all(1)
	hover.set_corner_radius_all(int(size.y * 0.5))
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", normal)
	button.add_theme_color_override("font_color", DIM)
	button.add_theme_color_override("font_hover_color", INK)
	return button

func _outline_button(node_name: String, text: String, size: Vector2) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = size
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_font_override("font", load(FONT_BOLD))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(CYAN, 0.06)
	normal.border_color = Color(CYAN, 0.5)
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(10)
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color(CYAN, 0.16)
	hover.border_color = CYAN
	hover.set_border_width_all(1)
	hover.set_corner_radius_all(10)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", hover)
	button.add_theme_stylebox_override("focus", normal)
	button.add_theme_color_override("font_color", CYAN)
	button.add_theme_color_override("font_hover_color", INK)
	return button

func _slider(node_name: String, min_value: float, max_value: float, step: float, value: float) -> HSlider:
	var slider := HSlider.new()
	slider.name = node_name
	slider.min_value = min_value
	slider.max_value = max_value
	slider.step = step
	slider.value = value
	slider.custom_minimum_size = Vector2(160, 28)
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.10, 0.16, 0.24)
	track.set_corner_radius_all(4)
	track.content_margin_top = 3
	track.content_margin_bottom = 3
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(CYAN, 0.45)
	fill.set_corner_radius_all(4)
	fill.content_margin_top = 3
	fill.content_margin_bottom = 3
	var fill_hot := StyleBoxFlat.new()
	fill_hot.bg_color = Color(CYAN, 0.65)
	fill_hot.set_corner_radius_all(4)
	fill_hot.content_margin_top = 3
	fill_hot.content_margin_bottom = 3
	var grabber := StyleBoxFlat.new()
	grabber.bg_color = CYAN
	grabber.border_color = Color(0.05, 0.09, 0.15)
	grabber.set_border_width_all(2)
	grabber.set_corner_radius_all(10)
	grabber.content_margin_left = 8
	grabber.content_margin_right = 8
	grabber.content_margin_top = 8
	grabber.content_margin_bottom = 8
	var grabber_hot := StyleBoxFlat.new()
	grabber_hot.bg_color = CYAN_SOFT
	grabber_hot.border_color = Color(0.05, 0.09, 0.15)
	grabber_hot.set_border_width_all(2)
	grabber_hot.set_corner_radius_all(11)
	grabber_hot.content_margin_left = 9
	grabber_hot.content_margin_right = 9
	grabber_hot.content_margin_top = 9
	grabber_hot.content_margin_bottom = 9
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hot)
	slider.add_theme_stylebox_override("grabber", grabber)
	slider.add_theme_stylebox_override("grabber_highlight", grabber_hot)
	return slider
