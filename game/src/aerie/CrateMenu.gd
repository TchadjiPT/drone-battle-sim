extends Control
## Crate odds menu. Shown when the crate button is tapped with an empty cache:
## the crate icon on the left, the category drop table on the right.

signal closed

const NAVY := Color("09121f")
const RAISED := Color("16273c")
const BORDER := Color("293d53")
const INK := Color("edf3fa")
const MUTED := Color("a0b2c7")
const CYAN := Color("68dce7")
const ORANGE := Color("ffab62")
const FONT_MEDIUM := "res://assets/ui/fonts/Rajdhani-Medium.ttf"
const FONT_SEMIBOLD := "res://assets/ui/fonts/Rajdhani-SemiBold.ttf"
const FONT_BOLD := "res://assets/ui/fonts/Rajdhani-Bold.ttf"

var _font_medium: FontFile
var _font_semibold: FontFile
var _font_bold: FontFile
var _rows: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font_medium = load(FONT_MEDIUM) as FontFile
	_font_semibold = load(FONT_SEMIBOLD) as FontFile
	_font_bold = load(FONT_BOLD) as FontFile
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.07, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var panel := PanelContainer.new()
	panel.name = "CratePanel"
	panel.custom_minimum_size = Vector2(560, 320)
	panel.add_theme_stylebox_override("panel", _fill(RAISED, 16, 30))
	center.add_child(panel)
	var column := _vbox(20)
	panel.add_child(column)

	var title := _label("CRATE", 30, ORANGE, 2)
	title.name = "CrateMenuTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)

	var body := _hbox(28)
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(body)

	body.add_child(_crate_art())

	var odds := _vbox(12)
	odds.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(odds)
	var odds_caption := _label("WHAT'S INSIDE", 15, CYAN, 1)
	odds.add_child(odds_caption)
	_rows = _vbox(10)
	_rows.name = "CrateOddsRows"
	odds.add_child(_rows)
	var note := _label("Odds are per crate and stay the same every open.", 13, MUTED, 0)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.size_flags_vertical = Control.SIZE_EXPAND_FILL
	note.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	odds.add_child(note)

	column.add_child(_button("CLOSE", "CloseButton", close))
	hide()

func open() -> void:
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for entry in GameState.crate_odds():
		_rows.add_child(_odds_row(entry))
	show()

func close() -> void:
	hide()
	closed.emit()

func _crate_art() -> Control:
	var box := _vbox(10)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var icon := TextureRect.new()
	icon.name = "CrateIcon"
	icon.texture = load("res://assets/icons/crate.png") as Texture2D
	icon.custom_minimum_size = Vector2(150, 150)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(icon)
	var sub := _label("Earned every few pilot levels.", 13, MUTED, 0)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sub.custom_minimum_size = Vector2(170, 0)
	box.add_child(sub)
	return box

func _odds_row(entry: Dictionary) -> Control:
	var row := _hbox(12)
	var icon := TextureRect.new()
	icon.texture = load(String(entry.icon)) as Texture2D
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := _label(String(entry.label), 18, INK, 1)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	var pct := _label("%d%%" % int(entry.percent), 20, ORANGE, 2)
	pct.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(pct)
	return row

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		close()
		get_viewport().set_input_as_handled()

func _button(text: String, node_name: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(0, 46)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_override("font", _font_semibold)
	button.add_theme_font_size_override("font_size", 17)
	button.add_theme_color_override("font_color", NAVY)
	var style := _fill(CYAN, 10, 0)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", _fill(Color("8ce6ef"), 10, 0))
	button.add_theme_stylebox_override("pressed", _fill(Color("4fc9d6"), 10, 0))
	button.add_theme_stylebox_override("focus", style)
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
