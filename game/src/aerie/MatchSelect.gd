extends Control
## Match selection: Capture Hub is live, Ranked is a placeholder for later.

signal match_chosen(mode: String)
signal closed

var _box: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.07, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The backdrop is the click-outside target: tapping anywhere that is not a
	# card closes the menu, which is how mobile players dismiss it.
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.gui_input.connect(_on_backdrop_input)
	add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 18)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box = box
	center.add_child(box)
	box.add_child(_label("SELECT MATCH", 32, Color("edf3fa"), "Rajdhani-Bold.ttf"))
	box.add_child(_label("PICK A MODE TO LAUNCH FROM THE AERIE", 13, Color("a0b2c7")))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 26)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(row)
	var ranked := _art_card("RANKED", "RankedChoice", "COMING SOON", "res://assets/ui/match_ranked.png", false)
	ranked.disabled = true
	row.add_child(ranked)
	var capture := _art_card("CAPTURE HUB", "CaptureHubChoice", "3V3 · FIRST TO 100 POINTS", "res://assets/ui/match_capture_hub.png", true)
	capture.pressed.connect(func(): match_chosen.emit("capture"))
	row.add_child(capture)
	var cancel := Button.new()
	cancel.name = "MatchSelectCancel"
	cancel.text = "CANCEL"
	cancel.flat = true
	cancel.custom_minimum_size = Vector2(360, 60)
	cancel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	cancel.add_theme_font_size_override("font_size", 18)
	cancel.add_theme_font_override("font", _font("Rajdhani-SemiBold.ttf"))
	cancel.add_theme_color_override("font_color", Color("a0b2c7"))
	cancel.add_theme_color_override("font_hover_color", Color("edf3fa"))
	cancel.pressed.connect(_close)
	box.add_child(cancel)
	resized.connect(_fit)
	hide()

func _on_backdrop_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_close()
	elif event is InputEventScreenTouch and event.pressed:
		_close()

func open() -> void:
	show()
	call_deferred("_fit")

func _fit() -> void:
	if _box == null or not visible:
		return
	var needed := _box.get_combined_minimum_size()
	if needed.x <= 0.0 or needed.y <= 0.0:
		return
	var avail := get_viewport_rect().size * 0.94
	var scale := minf(minf(avail.x / needed.x, avail.y / needed.y), 1.0)
	_box.pivot_offset = needed / 2.0
	_box.scale = Vector2(scale, scale)

func _close() -> void:
	hide()
	closed.emit()

func _art_card(title: String, node_name: String, caption: String, path: String, live: bool) -> Button:
	var card := Button.new()
	card.name = node_name
	card.custom_minimum_size = Vector2(280, 384)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var base := StyleBoxFlat.new()
	base.bg_color = Color("0b1626")
	base.border_color = Color("68dce7") if live else Color("2a3646")
	base.set_border_width_all(2)
	base.set_corner_radius_all(18)
	card.add_theme_stylebox_override("normal", base)
	var hover := base.duplicate() as StyleBoxFlat
	hover.border_color = Color("9bf0f6")
	card.add_theme_stylebox_override("hover", hover)
	var pressed := base.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("12233a")
	card.add_theme_stylebox_override("pressed", pressed)
	card.add_theme_stylebox_override("focus", hover)
	var disabled := base.duplicate() as StyleBoxFlat
	disabled.border_color = Color("24303f")
	card.add_theme_stylebox_override("disabled", disabled)
	# Art fills the card, inset 8px so the rounded frame stays visible.
	var art := TextureRect.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.offset_left = 8.0
	art.offset_top = 8.0
	art.offset_right = -8.0
	art.offset_bottom = -8.0
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	art.clip_contents = true
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(path, "Texture2D"):
		art.texture = load(path) as Texture2D
	if not live:
		art.modulate = Color(0.5, 0.56, 0.66, 1.0)
	card.add_child(art)
	var scrim := ColorRect.new()
	scrim.color = Color(0.02, 0.05, 0.09, 0.82)
	scrim.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	scrim.offset_left = 8.0
	scrim.offset_right = -8.0
	scrim.offset_top = -74.0
	scrim.offset_bottom = -8.0
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(scrim)
	var title_label := _label(title, 22, Color("edf3fa") if live else Color("8a99ac"), "Rajdhani-Bold.ttf")
	title_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	title_label.offset_top = -64.0
	title_label.offset_bottom = -36.0
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(title_label)
	var cap := _label(caption, 12, Color("a0b2c7"))
	cap.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	cap.offset_top = -36.0
	cap.offset_bottom = -14.0
	cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(cap)
	return card

func _label(text: String, size: int, color: Color, font := "Rajdhani-SemiBold.ttf") -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_override("font", _font(font))
	return label

func _font(file: String) -> Font:
	return load("res://assets/ui/fonts/%s" % file)