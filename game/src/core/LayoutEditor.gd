extends CanvasLayer
## Dedicated touch-layout editor: a phone-shaped stage where each control can be
## dragged, resized and faded. Saving writes back to GameState.touch_layout.

signal saved
signal closed

const INK := Color("edf3fa")
const MUTED := Color("a0b2c7")
const CYAN := Color("68dce7")
const PANEL := Color(0.055, 0.078, 0.11, 0.96)
const STAGE_BG := Color(0.03, 0.045, 0.07, 1.0)

const TEXTURES := {
	"fire": "res://assets/ui/fire_btn.png",
	"ability": "res://assets/ui/ability.png",
	"reload": "res://assets/ui/reload.png",
	"fire_l": "res://assets/ui/fire_btn_left.png",
	"fire_r": "res://assets/ui/fire_btn_right.png",
}
const LABELS := {
	"fire": "FIRE", "ability": "ABILITY", "reload": "RELOAD",
	"fire_l": "WEAPON L", "fire_r": "WEAPON R", "stick": "JOYSTICK",
}

var _layout: Dictionary = {}
var _selected := "fire"
var _stage: Control
var _previews := {}
var _chip_cache := {}
var _dragging := false
var _size_slider: HSlider
var _alpha_slider: HSlider
var _size_title: Label
var _alpha_title: Label
var _sel_title: Label
var _status: Label

var _root: Control

func _ready() -> void:
	layer = 200
	_root = Control.new()
	_root.name = "Root"
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var backdrop := ColorRect.new()
	backdrop.color = Color(0.01, 0.015, 0.025, 0.92)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(backdrop)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["margin_left", "margin_top", "margin_right", "margin_bottom"]:
		margin.add_theme_constant_override(side, 16)
	_root.add_child(margin)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	margin.add_child(row)

	_stage = Control.new()
	_stage.name = "Stage"
	_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage.clip_contents = true
	_stage.draw.connect(_draw_stage)
	_stage.gui_input.connect(_on_stage_input)
	row.add_child(_stage)

	row.add_child(_build_sidebar())

	_load_working()
	_build_previews()
	_stage.resized.connect(_refresh)
	_refresh()

func _build_sidebar() -> Control:
	var box := PanelContainer.new()
	box.custom_minimum_size = Vector2(280, 0)
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL
	style.set_corner_radius_all(14)
	style.content_margin_left = 18
	style.content_margin_right = 18
	style.content_margin_top = 16
	style.content_margin_bottom = 16
	box.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	box.add_child(col)

	var title := _label("CUSTOMIZE LAYOUT", 22, INK, "res://assets/ui/fonts/Rajdhani-Bold.ttf")
	col.add_child(title)
	var hint := _label("Drag a control on the phone. Pick one to resize or fade it.", 13, MUTED)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.custom_minimum_size = Vector2(244, 0)
	col.add_child(hint)

	var chips := GridContainer.new()
	chips.columns = 2
	chips.add_theme_constant_override("h_separation", 8)
	chips.add_theme_constant_override("v_separation", 8)
	col.add_child(chips)
	for id in GameState.TOUCH_IDS:
		var chip := Button.new()
		chip.name = "Chip_" + id
		chip.text = LABELS[id]
		chip.custom_minimum_size = Vector2(120, 38)
		chip.focus_mode = Control.FOCUS_NONE
		chip.flat = true
		chip.add_theme_font_size_override("font_size", 14)
		chip.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		chip.pressed.connect(_select.bind(id))
		chips.add_child(chip)
		_chip_cache[id] = chip

	col.add_child(_label("SELECTED", 12, MUTED))
	_sel_title = _label("", 18, CYAN, "res://assets/ui/fonts/Rajdhani-Bold.ttf")
	col.add_child(_sel_title)

	_size_title = _label("SIZE", 13, INK)
	col.add_child(_size_title)
	_size_slider = _slider("SizeSlider", 0.5, 2.0, 0.05)
	_size_slider.value_changed.connect(_on_size)
	col.add_child(_size_slider)

	_alpha_title = _label("OPACITY", 13, INK)
	col.add_child(_alpha_title)
	_alpha_slider = _slider("AlphaSlider", 0.25, 1.0, 0.05)
	_alpha_slider.value_changed.connect(_on_alpha)
	col.add_child(_alpha_slider)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(spacer)

	_status = _label("", 12, MUTED)
	col.add_child(_status)

	var save := _action_button("SAVE", "SaveButton", CYAN)
	save.pressed.connect(_on_save)
	col.add_child(save)
	var reset := _action_button("RESET", "ResetButton", Color("ffb454"))
	reset.pressed.connect(_on_reset)
	col.add_child(reset)
	var close := _action_button("CLOSE", "CloseButton", MUTED)
	close.pressed.connect(_on_close)
	col.add_child(close)
	return box

func _label(text_value: String, size_px: int, color: Color, font_path := "res://assets/ui/fonts/Rajdhani-SemiBold.ttf") -> Label:
	var lab := Label.new()
	lab.text = text_value
	lab.add_theme_font_size_override("font_size", size_px)
	lab.add_theme_color_override("font_color", color)
	lab.add_theme_font_override("font", load(font_path))
	return lab

func _action_button(text_value: String, node_name: String, color: Color) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text_value
	button.custom_minimum_size = Vector2(0, 44)
	button.focus_mode = Control.FOCUS_NONE
	button.flat = true
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_font_override("font", load("res://assets/ui/fonts/Rajdhani-Bold.ttf"))
	button.add_theme_color_override("font_color", color)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return button

func _slider(node_name: String, lo: float, hi: float, step: float) -> HSlider:
	var slider := HSlider.new()
	slider.name = node_name
	slider.min_value = lo
	slider.max_value = hi
	slider.step = step
	slider.custom_minimum_size = Vector2(0, 28)
	slider.focus_mode = Control.FOCUS_NONE
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return slider

func _load_working() -> void:
	_layout = GameState.default_touch_layout()
	var src: Dictionary = GameState.touch_layout
	for id in GameState.TOUCH_IDS:
		if src.has(id) and src[id] is Dictionary:
			var merged: Dictionary = _layout[id]
			merged.assign(src[id])

func _build_previews() -> void:
	for id in GameState.TOUCH_IDS:
		var node: Control
		if id == "stick":
			node = Control.new()
			node.draw.connect(_draw_stick_preview.bind(id))
		else:
			node = TextureRect.new()
			node.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			node.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			if ResourceLoader.exists(TEXTURES[id]):
				node.texture = load(TEXTURES[id])
		node.name = "Preview_" + id
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_stage.add_child(node)
		_previews[id] = node

func _refresh() -> void:
	var stage := _stage.size
	if stage.x <= 0.0 or stage.y <= 0.0:
		return
	for id in GameState.TOUCH_IDS:
		var cfg: Dictionary = _layout[id]
		var node: Control = _previews[id]
		var d := float(cfg.ds) * stage.x * float(cfg.s)
		var cx := float(cfg.x) * stage.x
		var cy := float(cfg.y) * stage.y
		node.position = Vector2(cx - d * 0.5, cy - d * 0.5)
		node.size = Vector2(d, d)
		node.modulate = Color(1, 1, 1, float(cfg.a))
	_refresh_panel()
	_stage.queue_redraw()

func _refresh_panel() -> void:
	var cfg: Dictionary = _layout[_selected]
	_sel_title.text = LABELS[_selected]
	_size_title.text = "SIZE · %d%%" % int(round(float(cfg.s) * 100.0))
	_alpha_title.text = "OPACITY · %d%%" % int(round(float(cfg.a) * 100.0))
	_size_slider.set_value_no_signal(float(cfg.s))
	_alpha_slider.set_value_no_signal(float(cfg.a))
	for id in GameState.TOUCH_IDS:
		var chip := _find_chip(id)
		var on: bool = (id == _selected)
		chip.add_theme_color_override("font_color", Color("04121a") if on else CYAN)
		var sb := StyleBoxFlat.new()
		sb.bg_color = CYAN if on else Color(0.1, 0.16, 0.22, 0.7)
		sb.set_corner_radius_all(9)
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		chip.add_theme_stylebox_override("normal", sb)
		chip.add_theme_stylebox_override("hover", sb)
		chip.add_theme_stylebox_override("pressed", sb)

func _find_chip(id: String) -> Button:
	return _chip_cache[id]

func _select(id: String) -> void:
	_selected = id
	_status.text = ""
	_refresh_panel()
	_stage.queue_redraw()

func _on_size(value: float) -> void:
	_layout[_selected]["s"] = value
	_status.text = ""
	_refresh()

func _on_alpha(value: float) -> void:
	_layout[_selected]["a"] = value
	_status.text = ""
	_refresh()

func _on_stage_input(event: InputEvent) -> void:
	var pos: Vector2
	var pressing := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		pressing = event.pressed
	elif event is InputEventMouseMotion:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			return
		pos = event.position
		pressing = _dragging
	elif event is InputEventScreenTouch:
		pos = event.position
		pressing = event.pressed
	elif event is InputEventScreenDrag:
		pos = event.position
		pressing = _dragging
	else:
		return
	var stage := _stage.size
	if pressing and not _dragging:
		var hit := _hit(pos)
		if hit == "":
			return
		_select(hit)
		_dragging = true
	elif not pressing:
		_dragging = false
		return
	if not _dragging:
		return
	_layout[_selected]["x"] = clampf(pos.x / stage.x, 0.02, 0.98)
	_layout[_selected]["y"] = clampf(pos.y / stage.y, 0.02, 0.98)
	_status.text = ""
	_refresh()

func _hit(pos: Vector2) -> String:
	# Topmost first: iterate in reverse so recently added previews win.
	var ids: Array = GameState.TOUCH_IDS.duplicate()
	ids.reverse()
	for id in ids:
		var node: Control = _previews[id]
		if node.get_rect().has_point(pos):
			return id
	return ""

func _draw_stage() -> void:
	var stage := _stage.size
	var frame := StyleBoxFlat.new()
	frame.bg_color = STAGE_BG
	frame.border_color = Color(0.22, 0.3, 0.4, 0.9)
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(26)
	frame.draw(_stage.get_canvas_item(), Rect2(Vector2.ZERO, stage))
	var node: Control = _previews[_selected]
	if node != null:
		var r := node.get_global_rect()
		var center := r.get_center() - _stage.get_global_position()
		var radius := r.size.x * 0.5 + 8.0
		_stage.draw_arc(center, radius, 0.0, TAU, 40, CYAN, 2.0)

func _draw_stick_preview(id: String) -> void:
	var node: Control = _previews[id]
	var center := node.size * 0.5
	var outer := node.size.x * 0.5 - 4.0
	node.draw_circle(center, outer, Color(0.05, 0.08, 0.12, 0.55))
	node.draw_arc(center, outer, 0.0, TAU, 48, Color(0.42, 0.5, 0.62, 0.7), 1.5)
	node.draw_circle(center, outer * 0.42, Color(0.41, 0.86, 0.91, 0.75))

func _on_save() -> void:
	GameState.touch_layout = _layout.duplicate(true)
	GameState._ensure_touch_layout()
	var error: String = GameState.save_touch_layout()
	if error != "":
		_status.text = error
		return
	_status.text = "Saved."
	saved.emit()

func _on_reset() -> void:
	_layout = GameState.default_touch_layout()
	_refresh()
	_status.text = "Defaults restored. Save to apply."

func _on_close() -> void:
	closed.emit()
	queue_free()
