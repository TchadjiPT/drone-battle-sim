extends Control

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
var _panel: PanelContainer
var _title: Label
var _subtitle: Label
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
	_panel = PanelContainer.new()
	_panel.custom_minimum_size = Vector2(480, 0)
	_panel.add_theme_stylebox_override("panel", _fill(RAISED, 14, 30))
	center.add_child(_panel)
	var lines := _vbox(18)
	_panel.add_child(lines)
	_title = _label("", 28, ORANGE, 2)
	_title.name = "RewardTitle"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(_title)
	_subtitle = _label("", 15, MUTED, 1)
	_subtitle.name = "RewardSubtitle"
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(_subtitle)
	var rule := ColorRect.new()
	rule.color = Color(BORDER, 0.6)
	rule.custom_minimum_size.y = 1
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lines.add_child(rule)
	_rows = _vbox(12)
	_rows.name = "RewardRows"
	lines.add_child(_rows)
	var collect := _button("COLLECT", "CollectButton", close)
	collect.custom_minimum_size = Vector2(0, 48)
	lines.add_child(collect)
	hide()

func show_rewards(title: String, rewards: Array, subtitle: String = "") -> void:
	_title.text = title
	_subtitle.text = subtitle
	_subtitle.visible = subtitle != ""
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	var merged := _merge_rewards(rewards)
	for i in merged.size():
		_rows.add_child(_reward_row(merged[i], i))
	show()
	call_deferred("_animate")

func _merge_rewards(rewards: Array) -> Array[Dictionary]:
	var merged: Array[Dictionary] = []
	var index := {}
	for reward in rewards:
		var kind := String(reward.get("kind", ""))
		var key := kind if kind != "card" else "card:%s" % String(reward.get("card_id", ""))
		if index.has(key):
			var existing: Dictionary = merged[int(index[key])]
			existing.amount = int(existing.get("amount", 1)) + int(reward.get("amount", 1))
		else:
			index[key] = merged.size()
			merged.append(reward.duplicate(true))
	return merged

func _reward_row(reward: Dictionary, index: int) -> Control:
	var row := _hbox(14)
	row.name = "RewardRow_%d" % index
	row.add_child(_icon_for(reward))
	var caption := GameState.reward_caption(reward)
	var amount := int(reward.get("amount", 1))
	if amount > 1 and String(reward.get("kind", "")) == "card":
		caption += " ×%d" % amount
	var label := _label(caption, 20, INK, 1)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	return row

func _icon_for(reward: Dictionary) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(46, 46)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var base := TextureRect.new()
	base.texture = load(GameState.reward_icon_path(reward)) as Texture2D
	base.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	base.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	base.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	holder.add_child(base)
	var card_id := String(reward.get("card_id", ""))
	if String(reward.get("kind", "")) == "card" and card_id not in GameState.GENERAL_CARDS:
		var overlay := TextureRect.new()
		overlay.texture = load("res://assets/icons/overlay_%s.png" % card_id) as Texture2D
		overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		overlay.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		overlay.offset_left = -10
		overlay.offset_right = 10
		overlay.offset_top = -14
		overlay.offset_bottom = 6
		holder.add_child(overlay)
	return holder

func _animate() -> void:
	_panel.pivot_offset = _panel.size / 2.0
	_panel.scale = Vector2(0.86, 0.86)
	_panel.modulate.a = 0.0
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(_panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_panel, "modulate:a", 1.0, 0.2)
	for i in _rows.get_child_count():
		var row: Control = _rows.get_child(i)
		row.pivot_offset = row.size / 2.0
		row.scale = Vector2(0.7, 0.7)
		row.modulate.a = 0.0
		var row_tween := create_tween()
		row_tween.set_parallel(true)
		row_tween.tween_property(row, "scale", Vector2.ONE, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1 + 0.07 * i)
		row_tween.tween_property(row, "modulate:a", 1.0, 0.18).set_delay(0.1 + 0.07 * i)

func close() -> void:
	hide()
	closed.emit()

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		close()
		get_viewport().set_input_as_handled()

func _button(text: String, node_name: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(0, 40)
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