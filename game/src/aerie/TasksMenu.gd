extends Control

signal closed

const NAVY := Color("09121f")
const CARD := Color(0.045, 0.08, 0.13)
const CARD_HOVER := Color(0.07, 0.12, 0.19)
const RAISED := Color("16273c")
const BORDER := Color("293d53")
const INK := Color("edf3fa")
const MUTED := Color("a0b2c7")
const DIM := Color("5a6b80")
const CYAN := Color("68dce7")
const CYAN_SOFT := Color("9ff0f7")
const ORANGE := Color("ffab62")
const GREEN := Color("7fe0a0")
const ERROR := Color("ffb0a3")
const FONT_MEDIUM := "res://assets/ui/fonts/Rajdhani-Medium.ttf"
const FONT_SEMIBOLD := "res://assets/ui/fonts/Rajdhani-SemiBold.ttf"
const FONT_BOLD := "res://assets/ui/fonts/Rajdhani-Bold.ttf"

var _scope := "daily"
var _wallet: Label
var _reset_label: Label
var _content: VBoxContainer
var _scroll: ScrollContainer
var _status: Label
var _daily_tab: Button
var _weekly_tab: Button
var _font_medium: FontFile
var _font_semibold: FontFile
var _font_bold: FontFile
var _tick := 0.0

class KindGlyph extends Control:
	var kind := ""
	var tint := Color("68dce7")

	func _draw() -> void:
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.34
		var w := 2.0
		match kind:
			"login":
				var door := Rect2(c + Vector2(-r * 0.15, -r), Vector2(r * 1.05, r * 2.0))
				draw_polyline(PackedVector2Array([
					door.position + Vector2(door.size.x, 0), door.position,
					door.position + Vector2(0, door.size.y), door.position + door.size]), tint, w)
				draw_line(c + Vector2(-r * 1.1, 0), c + Vector2(r * 0.35, 0), tint, w)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.05, -r * 0.4), c + Vector2(r * 0.35, 0), c + Vector2(-r * 0.05, r * 0.4)]), tint, w)
			"match":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.6, -r * 0.85), c + Vector2(r * 0.85, 0), c + Vector2(-r * 0.6, r * 0.85)]), tint)
			"kill":
				draw_arc(c, r * 0.75, 0, TAU, 28, tint, w)
				for dir in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					draw_line(c + dir * r * 0.45, c + dir * r * 1.1, tint, w)
				draw_circle(c, 2.4, tint)
			"win":
				var cup := PackedVector2Array([
					c + Vector2(-r * 0.7, -r * 0.9), c + Vector2(r * 0.7, -r * 0.9),
					c + Vector2(r * 0.45, r * 0.1), c + Vector2(-r * 0.45, r * 0.1)])
				draw_colored_polygon(cup, tint)
				draw_line(c + Vector2(0, r * 0.1), c + Vector2(0, r * 0.6), tint, w)
				draw_line(c + Vector2(-r * 0.5, r * 0.85), c + Vector2(r * 0.5, r * 0.85), tint, w)
			"hold":
				var pts := PackedVector2Array()
				for i in 6:
					var a := TAU * float(i) / 6.0 - PI / 2.0
					pts.append(c + Vector2(cos(a), sin(a)) * r)
				draw_polyline(pts + PackedVector2Array([pts[0]]), tint, w)
				draw_circle(c, r * 0.3, tint)
			"capture":
				draw_line(c + Vector2(-r * 0.55, -r), c + Vector2(-r * 0.55, r), tint, w)
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(-r * 0.55, -r), c + Vector2(r * 0.85, -r * 0.55), c + Vector2(-r * 0.55, -r * 0.1)]), tint)
			"damage":
				draw_colored_polygon(PackedVector2Array([
					c + Vector2(r * 0.25, -r), c + Vector2(-r * 0.55, r * 0.15), c + Vector2(-r * 0.05, r * 0.15),
					c + Vector2(-r * 0.25, r), c + Vector2(r * 0.55, -r * 0.15), c + Vector2(r * 0.05, -r * 0.15)]), tint)
			"deploy":
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.85, r * 0.35), c + Vector2(-r * 0.85, r * 0.85),
					c + Vector2(r * 0.85, r * 0.85), c + Vector2(r * 0.85, r * 0.35)]), tint, w)
				draw_line(c + Vector2(0, r * 0.45), c + Vector2(0, -r * 0.85), tint, w)
				draw_polyline(PackedVector2Array([
					c + Vector2(-r * 0.45, -r * 0.4), c + Vector2(0, -r * 0.85), c + Vector2(r * 0.45, -r * 0.4)]), tint, w)
			_:
				draw_arc(c, r, 0, TAU, 28, tint, w)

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
	var center := MarginContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "right"]:
		center.add_theme_constant_override("margin_" + side, 200)
	center.add_theme_constant_override("margin_top", 30)
	center.add_theme_constant_override("margin_bottom", 20)
	add_child(center)
	var column := _vbox(26)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_child(column)

	var head := _hbox(12)
	column.add_child(head)
	var title := _label("TASKS", 30, INK, false, 2)
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	_wallet = _label("", 17, ORANGE, false, 1)
	_wallet.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_wallet)
	var close := _flat_button("CLOSE", "CloseButton", close)
	head.add_child(close)

	var rules := _hbox(22)
	column.add_child(rules)
	_daily_tab = _tab_button("DAILY", "DailyTab", "daily")
	_weekly_tab = _tab_button("WEEKLY", "WeeklyTab", "weekly")
	rules.add_child(_daily_tab)
	rules.add_child(_weekly_tab)
	var rule_spacer := Control.new()
	rule_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rules.add_child(rule_spacer)
	_reset_label = _label("", 14, MUTED, false, 1)
	_reset_label.name = "ResetLabel"
	_reset_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rules.add_child(_reset_label)
	var hair := ColorRect.new()
	hair.color = Color(BORDER, 0.5)
	hair.custom_minimum_size.y = 1
	hair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(hair)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	_scroll = scroll
	preload("res://src/core/ControlsPanel.gd").enable_drag_scroll(scroll)
	var content_margin := MarginContainer.new()
	content_margin.add_theme_constant_override("margin_right", 14)
	content_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(content_margin)
	_content = _vbox(14)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_margin.add_child(_content)

	_status = _label("", 15, CYAN, true)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.y = 22
	column.add_child(_status)
	GameState.tasks_changed.connect(_on_tasks_changed)
	hide()

func open() -> void:
	show()
	_scope = "daily"
	_set_status("")
	_refresh()

func close() -> void:
	hide()
	closed.emit()

func _on_tasks_changed() -> void:
	if visible:
		call_deferred("_refresh")

func _process(delta: float) -> void:
	if not visible:
		return
	_tick -= delta
	if _tick <= 0.0:
		_tick = 1.0
		_update_reset_label()

func _update_reset_label() -> void:
	var left := int(GameState.reset_in_seconds(_scope))
	if _scope == "daily":
		_reset_label.text = "RESETS IN %02d:%02d:%02d" % [left / 3600, (left / 60) % 60, left % 60]
	else:
		_reset_label.text = "RESETS IN %dD %02dH" % [left / 86400, (left / 3600) % 24]

func _refresh() -> void:
	_wallet.text = "%s COINS · %s GEMS" % [GameState.coins_text(), GameState.gems_text()]
	_update_tab_styles()
	_update_reset_label()
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	_build_bonus()
	for task in GameState.task_defs(_scope):
		_build_task(task)

func _build_bonus() -> void:
	var defs := GameState.task_defs(_scope)
	var done := 0
	for task in defs:
		if GameState.task_complete(_scope, String(task.id)):
			done += 1
	var all_done := done == defs.size()
	var claimed := GameState.bonus_claimed(_scope)
	var reward: Dictionary = GameState.DAILY_BONUS if _scope == "daily" else GameState.WEEKLY_BONUS
	var panel := PanelContainer.new()
	panel.name = "BonusCard"
	var style := _fill(Color(0.07, 0.11, 0.16), 14, 18)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.border_color = ORANGE if all_done and not claimed else Color(BORDER, 0.9)
	panel.add_theme_stylebox_override("panel", style)
	_hover_lift(panel, style, Color(0.085, 0.13, 0.19), ORANGE if all_done and not claimed else Color("3a5570"))
	_content.add_child(panel)
	var row := _hbox(16)
	panel.add_child(row)
	var icon := TextureRect.new()
	icon.texture = load(GameState.reward_icon_path(reward)) as Texture2D
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(icon)
	var info := _vbox(3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(info)
	info.add_child(_label("COMPLETE ALL %s TASKS" % _scope.to_upper(), 18, INK, false, 2))
	var caption := "BONUS · %s" % GameState.reward_caption(reward).trim_prefix("+")
	info.add_child(_label("%s  ·  %d/%d DONE" % [caption, done, defs.size()], 14, ORANGE if not claimed else DIM, false, 1))
	var button := _claim_button("BonusClaim", all_done and not claimed, claimed, _claim_bonus)
	row.add_child(button)

func _build_task(task: Dictionary) -> void:
	var id := String(task.id)
	var entry := GameState.task_entry(_scope, id)
	var progress: float = float(entry.p)
	var target: float = float(task.target)
	var complete := progress >= target
	var claimed := bool(entry.c)
	var panel := PanelContainer.new()
	panel.name = "Task_%s" % id
	var style := _fill(CARD, 12, 16)
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = CYAN if complete and not claimed else BORDER
	panel.add_theme_stylebox_override("panel", style)
	_hover_lift(panel, style, Color(0.055, 0.095, 0.15) if claimed else CARD_HOVER, CYAN_SOFT if complete and not claimed else (Color(BORDER, 0.9) if claimed else Color(CYAN, 0.55)))
	if String(task.reward.kind) == "card":
		panel.tooltip_text = GameState.reward_caption(task.reward)
	_content.add_child(panel)
	var row := _hbox(16)
	panel.add_child(row)
	var glyph := KindGlyph.new()
	glyph.kind = String(task.kind)
	glyph.tint = DIM if claimed else (GREEN if complete else CYAN)
	glyph.custom_minimum_size = Vector2(44, 44)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(glyph)
	var info := _vbox(7)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(info)
	info.add_child(_label(String(task.title), 17, DIM if claimed else INK, false, 1))
	var track := _hbox(12)
	info.add_child(track)
	var bar := ProgressBar.new()
	bar.name = "Progress"
	bar.min_value = 0.0
	bar.max_value = target
	bar.value = progress
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 7)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", _fill(RAISED, 4))
	var fill_style := _fill(DIM if claimed else (GREEN if complete else CYAN), 4)
	bar.add_theme_stylebox_override("fill", fill_style)
	track.add_child(bar)
	var count := _label("%s / %s%s" % [_amount_text(progress, String(task.kind)), _amount_text(target, String(task.kind)), " S" if String(task.kind) == "hold" else ""], 14, MUTED, false, 1)
	count.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	track.add_child(count)
	var reward: Dictionary = task.reward
	var chip := _hbox(6)
	chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(chip)
	var reward_icon := TextureRect.new()
	reward_icon.texture = load(GameState.reward_icon_path(reward)) as Texture2D
	reward_icon.custom_minimum_size = Vector2(30, 30) if String(reward.kind) == "card" else Vector2(24, 24)
	reward_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	reward_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	reward_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	reward_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if claimed:
		reward_icon.modulate = Color(1, 1, 1, 0.45)
	chip.add_child(reward_icon)
	var amount := _label("+%d" % int(reward.amount), 16, DIM if claimed else (CYAN if String(reward.kind) in ["gems", "card"] else ORANGE), false, 2)
	amount.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	chip.add_child(amount)
	var button := _claim_button("Claim_%s" % id, complete and not claimed, claimed, _claim_task.bind(id))
	row.add_child(button)

func _hover_lift(panel: PanelContainer, base: StyleBoxFlat, hover_bg: Color, hover_border: Color) -> void:
	var hover := base.duplicate() as StyleBoxFlat
	hover.bg_color = hover_bg
	hover.border_color = hover_border
	panel.mouse_filter = Control.MOUSE_FILTER_PASS
	panel.mouse_entered.connect(func(): panel.add_theme_stylebox_override("panel", hover))
	panel.mouse_exited.connect(func(): panel.add_theme_stylebox_override("panel", base))

func _amount_text(value: float, _kind: String) -> String:
	return str(int(value))

func _claim_button(node_name: String, claimable: bool, claimed: bool, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = "CLAIMED" if claimed else "CLAIM"
	button.custom_minimum_size = Vector2(104, 42)
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_theme_font_size_override("font_size", 15)
	button.add_theme_font_override("font", _font_bold)
	button.disabled = not claimable
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if claimable else Control.CURSOR_ARROW
	var inactive := _fill(Color(0.04, 0.07, 0.11), 10)
	inactive.set_border_width_all(1)
	inactive.border_color = Color(BORDER, 0.6)
	var normal: StyleBoxFlat = inactive.duplicate() as StyleBoxFlat
	var hover: StyleBoxFlat = inactive.duplicate() as StyleBoxFlat
	var pressed: StyleBoxFlat = inactive.duplicate() as StyleBoxFlat
	if claimable:
		normal.bg_color = ORANGE
		normal.border_color = ORANGE
		hover.bg_color = Color("ffbe86")
		hover.border_color = ORANGE
		pressed.bg_color = Color("ec9550")
		pressed.border_color = ORANGE
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", inactive)
	button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	button.add_theme_color_override("font_color", NAVY if claimable else DIM)
	button.add_theme_color_override("font_hover_color", NAVY)
	button.add_theme_color_override("font_pressed_color", NAVY)
	button.add_theme_color_override("font_focus_color", NAVY if claimable else DIM)
	button.add_theme_color_override("font_disabled_color", GREEN if claimed else DIM)
	if claimable:
		button.pressed.connect(action)
	return button

func _claim_task(id: String) -> void:
	var result := GameState.claim_task(_scope, id)
	if result != "":
		_set_status(result, true)
		return
	for task in GameState.task_defs(_scope):
		if String(task.id) == id:
			_set_status("%s · %s" % [String(task.title), GameState.reward_caption(task.reward)])
	_refresh()

func _claim_bonus() -> void:
	var result := GameState.claim_bonus(_scope)
	if result != "":
		_set_status(result, true)
		return
	var reward: Dictionary = GameState.DAILY_BONUS if _scope == "daily" else GameState.WEEKLY_BONUS
	_set_status("ALL %s TASKS COMPLETE · %s" % [_scope.to_upper(), GameState.reward_caption(reward)])
	_refresh()

func _set_status(message: String, is_error: bool = false) -> void:
	_status.text = message
	_status.add_theme_color_override("font_color", ERROR if is_error else CYAN)

func _select_tab(scope: String) -> void:
	if _scope != scope:
		_scope = scope
		_set_status("")
		_scroll.scroll_vertical = 0
		_refresh()

func _update_tab_styles() -> void:
	var mapping := {_daily_tab: "daily", _weekly_tab: "weekly"}
	for button in mapping:
		var active: bool = mapping[button] == _scope
		button.add_theme_color_override("font_color", INK if active else MUTED)
		button.add_theme_font_override("font", _font_bold if active else _font_medium)
		_mark_under(button, active)

func _mark_under(button: Button, active: bool) -> void:
	button.flat = false
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0, 0, 0, 0)
	style.border_color = CYAN if active else Color(0, 0, 0, 0)
	style.border_width_bottom = 2
	for state in ["normal", "hover", "pressed", "focus"]:
		button.add_theme_stylebox_override(state, style)

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		close()
		get_viewport().set_input_as_handled()

func _tab_button(text: String, node_name: String, scope: String) -> Button:
	var button := _flat_button(text, node_name, _select_tab.bind(scope))
	button.custom_minimum_size = Vector2(0, 40)
	return button

func _flat_button(text: String, node_name: String, action: Callable) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.flat = true
	button.custom_minimum_size = Vector2(0, 40)
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_font_override("font", _font_semibold)
	button.add_theme_color_override("font_color", INK)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.pressed.connect(action)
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

func _fill(fill: Color, radius: int, padding := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.content_margin_left = padding
	style.content_margin_right = padding
	style.content_margin_top = padding
	style.content_margin_bottom = padding
	return style