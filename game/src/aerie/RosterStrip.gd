extends Object
## Builds the hub roster strip: one panel per equipped drone, so the
## "one life per drone" rule is legible without opening a menu.

const PANEL_BG := Color(0.035, 0.05, 0.075, 0.82)

const STATE_TINT := {
	0: Color(0.94, 0.35, 0.28),
	1: Color(0.4, 0.86, 0.56),
	2: Color(0.55, 0.58, 0.66),
}

static func build(container: Container) -> void:
	for child in container.get_children():
		child.free()
	for entry in GameState.roster:
		container.add_child(_slot(entry))

static func _slot(entry: Dictionary) -> Control:
	var tint: Color = STATE_TINT.get(GameState.state_value(entry), Color(0.6, 0.65, 0.75))

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(164, 0)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _panel_style(tint))

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 1)
	panel.add_child(column)

	column.add_child(_label(String(entry.get("name", "?")), 25, Color(0.95, 0.97, 1, 1)))
	column.add_child(_label(String(entry.get("role", "?")), 16, Color(0.6, 0.7, 0.85, 1)))
	if entry.get("id", "") != "":
		column.add_child(_label("GEN %d · SYSTEM %d" % [GameState.generation_of(entry.id), entry.system], 14, Color(0.9, 0.74, 0.46)))
		column.add_child(_label("CHASSIS %d / %d" % [GameState.chassis_used(entry.id), GameState.chassis_limit(entry)], 14, Color(0.65, 0.75, 0.87)))
	column.add_child(_label(GameState.state_label(entry).to_upper(), 15, tint))
	var loadout := GameState.loadout_text(entry)
	if loadout != "":
		column.add_child(_label(loadout, 13, Color(0.52, 0.62, 0.76, 1)))
	return panel

static func _panel_style(tint: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = PANEL_BG
	style.border_color = tint
	style.border_width_left = 4
	style.corner_radius_top_left = 3
	style.corner_radius_top_right = 3
	style.corner_radius_bottom_left = 3
	style.corner_radius_bottom_right = 3
	style.content_margin_left = 13.0
	style.content_margin_right = 12.0
	style.content_margin_top = 11.0
	style.content_margin_bottom = 11.0
	return style

static func _label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	return label
