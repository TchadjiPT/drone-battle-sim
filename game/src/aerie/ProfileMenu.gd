extends Control

signal closed

const NAVY := Color("09121f")
const RAISED := Color("16273c")
const BORDER := Color("293d53")
const INK := Color("edf3fa")
const MUTED := Color("a0b2c7")
const CYAN := Color("68dce7")
const ORANGE := Color("ffab62")
const ERROR := Color("ffb0a3")
const FONT_MEDIUM := "res://assets/ui/fonts/Rajdhani-Medium.ttf"
const FONT_SEMIBOLD := "res://assets/ui/fonts/Rajdhani-SemiBold.ttf"
const FONT_BOLD := "res://assets/ui/fonts/Rajdhani-Bold.ttf"

var _tab := "profile"
var _title: Label
var _wallet: Label
var _content: VBoxContainer
var _scroll: ScrollContainer
var _status: Label
var _profile_tab: Button
var _settings_tab: Button
var _avatar_preview: TextureRect
var _callsign: LineEdit
var _rename_row: HBoxContainer
var _rename_cost: Label
var _avatar_picker: Control
var _pending_avatar := 0
var _avatar_buttons: Array[Button] = []
var _avatar_frames: Array[Panel] = []
var _font_medium: FontFile
var _font_semibold: FontFile
var _font_bold: FontFile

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
	_title = _label("PILOT PROFILE", 30, INK, false, 2)
	_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(_title)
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
	_profile_tab = _tab_button("PROFILE", "ProfileTab", "profile")
	_settings_tab = _tab_button("SETTINGS", "SettingsTab", "settings")
	rules.add_child(_profile_tab)
	rules.add_child(_settings_tab)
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
	_content = _vbox(24)
	_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_theme_constant_override("separation", 26)
	content_margin.add_child(_content)

	_status = _label("", 15, CYAN, true)
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status.custom_minimum_size.y = 22
	column.add_child(_status)
	_build_avatar_picker()
	hide()

func open() -> void:
	show()
	_tab = "profile"
	_set_status("")
	_avatar_picker.hide()
	_refresh()

func close() -> void:
	hide()
	closed.emit()

func _refresh() -> void:
	_wallet.text = "%s COINS · %s GEMS" % [GameState.coins_text(), GameState.gems_text()]
	_update_tab_styles()
	for child in _content.get_children():
		_content.remove_child(child)
		child.queue_free()
	match _tab:
		"settings":
			_build_settings()
		_:
			_build_profile()

func _select_tab(tab: String) -> void:
	if _tab != tab:
		_tab = tab
		_set_status("")
		_refresh()

func _update_tab_styles() -> void:
	var mapping := {_profile_tab: "profile", _settings_tab: "settings"}
	for button in mapping:
		var active: bool = mapping[button] == _tab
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

func _build_profile() -> void:
	var hero := _hbox(48)
	hero.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(hero)

	var identity := _vbox(14)
	identity.custom_minimum_size = Vector2(260, 0)
	hero.add_child(identity)
	var avatar_button := Button.new()
	avatar_button.name = "AvatarButton"
	avatar_button.custom_minimum_size = Vector2(240, 240)
	avatar_button.flat = true
	avatar_button.tooltip_text = "Change avatar"
	avatar_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	avatar_button.add_theme_stylebox_override("normal", _fill(RAISED, 16))
	avatar_button.add_theme_stylebox_override("hover", _fill(Color("1d3350"), 16))
	avatar_button.add_theme_stylebox_override("pressed", _fill(RAISED, 16))
	avatar_button.add_theme_stylebox_override("focus", _fill(RAISED, 16))
	avatar_button.pressed.connect(_open_avatar_picker)
	identity.add_child(avatar_button)
	_avatar_preview = TextureRect.new()
	_avatar_preview.name = "AvatarPreview"
	_avatar_preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar_preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_avatar_preview.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_avatar_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	avatar_button.add_child(_avatar_preview)
	var avatar_hint := _label("TAP TO CHANGE AVATAR", 12, MUTED, false, 1)
	avatar_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	identity.add_child(avatar_hint)
	var name_line := _label(GameState.pilot_name, 24, INK, false, 2)
	name_line.name = "ProfileName"
	identity.add_child(name_line)
	var rank := _label(GameState.pilot_rank(), 15, MUTED, false, 1)
	rank.name = "ProfileRank"
	identity.add_child(rank)

	var name_row := _hbox(10)
	identity.add_child(name_row)
	name_row.add_child(_flat_button("EDIT NAME", "EditNameButton", _open_rename))
	_rename_cost = _label("", 13, ORANGE, false, 1)
	_rename_cost.name = "RenameCost"
	_rename_cost.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	name_row.add_child(_rename_cost)
	_rename_row = _hbox(10)
	_rename_row.name = "RenameRow"
	identity.add_child(_rename_row)
	_callsign = LineEdit.new()
	_callsign.name = "CallsignEdit"
	_callsign.text = GameState.pilot_name
	_callsign.max_length = 20
	_callsign.placeholder_text = "CALLSIGN"
	_callsign.custom_minimum_size = Vector2(0, 44)
	_callsign.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_callsign.add_theme_font_override("font", _font_semibold)
	_callsign.add_theme_font_size_override("font_size", 17)
	_callsign.add_theme_stylebox_override("normal", _fill(Color(BORDER, 0.28), 10, 14))
	_callsign.add_theme_stylebox_override("focus", _fill(Color(BORDER, 0.55), 10, 14))
	_callsign.add_theme_color_override("font_color", INK)
	_rename_row.add_child(_callsign)
	_rename_row.add_child(_flat_button("SAVE", "SaveCallsign", _save_callsign))
	_rename_row.hide()
	_update_rename_cost()

	var record := _vbox(14)
	record.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hero.add_child(record)
	_build_pilot_record(record)
	_avatar_preview.texture = load(GameState.avatar_path(GameState.pilot_avatar)) as Texture2D
	_build_level_rewards()
	_build_supplies()

func _build_pilot_record(parent: Control) -> void:
	parent.add_child(_label("PILOT RECORD", 20, INK, false, 2))
	var best := GameState.best_drone_id()
	var best_row := _hbox(12)
	best_row.name = "BestDroneRow"
	parent.add_child(best_row)
	if best != "":
		var icon := TextureRect.new()
		icon.texture = load("res://assets/icons/%s.png" % best) as Texture2D
		icon.custom_minimum_size = Vector2(58, 58)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		best_row.add_child(icon)
		var best_lines := _vbox(2)
		best_lines.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		best_row.add_child(best_lines)
		var best_name := _label(String(GameState.item_info(best).name), 20, INK, false, 2)
		best_name.name = "BestDrone"
		best_lines.add_child(best_name)
		best_lines.add_child(_label("BEST DRONE · MOST FLOWN", 12, CYAN, false, 1))
	else:
		var none := _label("NO MATCHES FLOWN YET", 16, MUTED, false, 1)
		none.name = "BestDrone"
		best_row.add_child(none)
	var stat_row := _hbox(12)
	stat_row.name = "PilotStats"
	parent.add_child(stat_row)
	for spec in [["KILLS", "kills", "StatKills"], ["DEATHS", "deaths", "StatDeaths"], ["MATCHES WON", "wins", "StatWins"], ["MATCHES PLAYED", "played", "StatPlayed"]]:
		var chip := PanelContainer.new()
		chip.custom_minimum_size = Vector2(120, 74)
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		chip.add_theme_stylebox_override("panel", _fill(Color(RAISED, 0.58), 10, 12))
		stat_row.add_child(chip)
		var lines := _vbox(2)
		chip.add_child(lines)
		lines.add_child(_label(spec[0], 12, MUTED, false, 1))
		var value := _label(str(int(GameState.stats.get(spec[1], 0))), 24, INK, false, 2)
		value.name = spec[2]
		lines.add_child(value)
	parent.add_child(_label("Offline record · shared with other pilots when online services arrive.", 13, MUTED, true))

func _open_rename() -> void:
	_callsign.text = GameState.pilot_name
	_update_rename_cost()
	_rename_row.show()
	_callsign.grab_focus()

func _update_rename_cost() -> void:
	if _rename_cost == null:
		return
	_rename_cost.text = "FIRST RENAME FREE" if GameState.rename_cost() == 0 else "RENAME · %d COINS" % GameState.rename_cost()

func _build_avatar_picker() -> void:
	_avatar_picker = Control.new()
	_avatar_picker.name = "AvatarPicker"
	_avatar_picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_avatar_picker.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_avatar_picker)
	var shade := ColorRect.new()
	shade.color = Color(NAVY, 0.96)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_avatar_picker.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_avatar_picker.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	panel.add_theme_stylebox_override("panel", _fill(RAISED, 14, 28))
	center.add_child(panel)
	var lines := _vbox(18)
	panel.add_child(lines)
	var title := _label("CHOOSE AVATAR", 24, INK, false, 2)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lines.add_child(title)
	lines.add_child(_label("Changing your avatar is always free.", 14, MUTED, true))
	var grid := GridContainer.new()
	grid.name = "AvatarGrid"
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 14)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lines.add_child(grid)
	_avatar_buttons.clear()
	_avatar_frames.clear()
	for i in GameState.AVATARS.size():
		var cell := Button.new()
		cell.name = "Avatar_%d" % i
		cell.custom_minimum_size = Vector2(118, 118)
		cell.tooltip_text = String(GameState.AVATARS[i].label)
		cell.flat = true
		cell.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		cell.pressed.connect(_pick_avatar.bind(i))
		var picture := TextureRect.new()
		picture.texture = load(GameState.avatar_path(i)) as Texture2D
		picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		picture.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		picture.resized.connect(func(): picture.set_deferred("size", cell.size))
		cell.add_child(picture)
		var ring := Panel.new()
		ring.name = "AvatarFrame_%d" % i
		ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ring_style := StyleBoxFlat.new()
		ring_style.draw_center = false
		ring_style.set_corner_radius_all(12)
		ring_style.border_color = CYAN
		ring_style.set_border_width_all(3)
		ring.add_theme_stylebox_override("panel", ring_style)
		ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		ring.resized.connect(func(): ring.set_deferred("size", cell.size))
		cell.add_child(ring)
		grid.add_child(cell)
		_avatar_buttons.append(cell)
		_avatar_frames.append(ring)
	var buttons := _hbox(12)
	lines.add_child(buttons)
	var cancel := _flat_button("CANCEL", "CancelAvatar", func(): _avatar_picker.hide())
	cancel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buttons.add_child(cancel)
	var select := _flat_button("SELECT", "SelectAvatar", _confirm_avatar)
	select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	select.add_theme_color_override("font_color", CYAN)
	buttons.add_child(select)
	_avatar_picker.hide()

func _open_avatar_picker() -> void:
	_pending_avatar = GameState.pilot_avatar
	_style_avatar_buttons()
	_avatar_picker.show()

func _pick_avatar(index: int) -> void:
	_pending_avatar = index
	_style_avatar_buttons()

func _confirm_avatar() -> void:
	var result := GameState.set_pilot_avatar(_pending_avatar)
	_avatar_picker.hide()
	_set_status(result if result != "" else "%s selected." % String(GameState.AVATARS[_pending_avatar].label), result != "")
	if _avatar_preview != null:
		_avatar_preview.texture = load(GameState.avatar_path(GameState.pilot_avatar)) as Texture2D

func _build_level_rewards() -> void:
	var section := _vbox(14)
	_content.add_child(section)
	var heading := _hbox(12)
	section.add_child(heading)
	heading.add_child(_label("LEVEL REWARDS", 20, INK, false, 2))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(spacer)
	var progress := _label(GameState.progress_caption(), 16, CYAN, false, 1)
	progress.name = "ProfileProgress"
	progress.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(progress)
	var bar := ProgressBar.new()
	bar.name = "ProfileProgressBar"
	bar.custom_minimum_size.y = 12
	bar.show_percentage = false
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.value = GameState.level_progress() * 100.0
	bar.add_theme_stylebox_override("background", _fill(RAISED, 5))
	bar.add_theme_stylebox_override("fill", _fill(CYAN, 5))
	section.add_child(bar)
	var track := HBoxContainer.new()
	track.name = "RewardTrack"
	track.add_theme_constant_override("separation", 12)
	track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	section.add_child(track)
	for level in range(GameState.pilot_level + 1, GameState.pilot_level + 6):
		track.add_child(_reward_card(level))

func _reward_card(level: int) -> Control:
	var reward := GameState.rewards_for_level(level)
	var card := PanelContainer.new()
	card.name = "LevelReward_%d" % level
	card.custom_minimum_size = Vector2(150, 110)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_theme_stylebox_override("panel", _fill(Color(RAISED, 0.58), 10, 12))
	var lines := _vbox(7)
	card.add_child(lines)
	lines.add_child(_label("LEVEL %d" % level, 16, ORANGE, false, 2))
	lines.add_child(_reward_line(GameState.reward_icon_path(reward), GameState.reward_caption(reward)))
	return card

func _reward_line(icon_path: String, text: String) -> Control:
	var row := _hbox(8)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = load(icon_path) as Texture2D
	icon.custom_minimum_size = Vector2(25, 25)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	var label := _label(text, 14, INK, true, 1)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(label)
	return row

func _build_supplies() -> void:
	var section := _vbox(12)
	_content.add_child(section)
	var heading := _hbox(12)
	section.add_child(heading)
	heading.add_child(_label("SUPPLIES", 20, INK, false, 2))
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(spacer)
	var crate_icon := TextureRect.new()
	crate_icon.texture = load("res://assets/icons/crate.png") as Texture2D
	crate_icon.custom_minimum_size = Vector2(30, 30)
	crate_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crate_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	crate_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crate_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(crate_icon)
	var crate_label := _label("%d CRATE%s" % [GameState.crates, "" if GameState.crates == 1 else "S"], 16, ORANGE, false, 2)
	crate_label.name = "CrateBalance"
	crate_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	heading.add_child(crate_label)
	section.add_child(_label("Open crates from the crate icon on the carrier deck. Cards are used in the Drone Hub Inventory.", 13, MUTED, true))

func _style_avatar_buttons() -> void:
	for i in _avatar_buttons.size():
		var selected: bool = i == _pending_avatar
		_avatar_frames[i].visible = selected
		_avatar_buttons[i].self_modulate = INK if selected else Color(0.62, 0.68, 0.76, 1)

func _build_settings() -> void:
	var panel := preload("res://src/core/ControlsPanel.gd").new()
	panel.name = "SettingsPanel"
	_content.add_child(panel)

func _save_callsign() -> void:
	var result := GameState.set_pilot_name(_callsign.text)
	_set_status(result if result != "" else "Callsign saved.", result != "")
	if result == "":
		_rename_row.hide()
		_wallet.text = "%s COINS · %s GEMS" % [GameState.coins_text(), GameState.gems_text()]
		_update_rename_cost()
		var name_line := find_child("ProfileName", true, false) as Label
		if name_line != null:
			name_line.text = GameState.pilot_name

func _set_status(message: String, is_error: bool = false) -> void:
	_status.text = message
	_status.add_theme_color_override("font_color", ERROR if is_error else CYAN)

func _unhandled_key_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel") and not event.is_echo():
		if _avatar_picker.visible:
			_avatar_picker.hide()
		elif _rename_row != null and _rename_row.visible:
			_rename_row.hide()
		else:
			close()
		get_viewport().set_input_as_handled()

func _tab_button(text: String, node_name: String, tab: String) -> Button:
	var button := _flat_button(text, node_name, _select_tab.bind(tab))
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

