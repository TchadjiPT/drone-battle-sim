extends Node3D

const MATCH_SCENE := "res://src/match/Match.tscn"
const DroneHub := preload("res://src/aerie/DroneHub.gd")
const PadMenu := preload("res://src/aerie/PadMenu.gd")
const ProfileMenu := preload("res://src/aerie/ProfileMenu.gd")
const RewardMenu := preload("res://src/aerie/RewardMenu.gd")
const DeckBuilder := preload("res://src/aerie/DeckBuilder.gd")
const MatchSelect := preload("res://src/aerie/MatchSelect.gd")

const HOME_YAW := -0.42
const HOME_PITCH := -0.3
const ORBIT_SPEED := 0.055
const IDLE_ORBIT_DELAY := 2.4
const DRAG_YAW := 0.0045
const DRAG_PITCH := 0.0032
const PITCH_MIN := -0.62
const PITCH_MAX := 0.05
const CAMERA_LAG := 6.0
const DIST_HOME := 34.0
const DIST_MIN := 17.0
const DIST_MAX := 52.0
const WHEEL_STEP := 2.6

@onready var sun: DirectionalLight3D = $SunLight
@onready var rim: DirectionalLight3D = $RimLight
@onready var yaw_pivot: Node3D = $YawPivot
@onready var pitch_pivot: Node3D = $YawPivot/PitchPivot
@onready var camera: Camera3D = $YawPivot/PitchPivot/Camera3D
@onready var pilot_level_label: Label = $UI/PilotCard/PilotRow/LevelProgress/LevelLine/LevelLabel
@onready var pilot_progress_label: Label = $UI/PilotCard/PilotRow/LevelProgress/LevelLine/ProgressLabel
@onready var pilot_progress_bar: ProgressBar = $UI/PilotCard/PilotRow/LevelProgress/ProgressBar
@onready var pilot_next_reward: Label = $UI/PilotCard/PilotRow/LevelProgress/NextReward
@onready var pilot_progress: Control = $UI/PilotCard/PilotRow/LevelProgress
@onready var avatar_mark: Label = $UI/PilotCard/PilotRow/Avatar/AvatarMark
@onready var avatar_pic: TextureRect = $UI/PilotCard/PilotRow/Avatar/AvatarPic
@onready var pilot_card: Control = $UI/PilotCard
@onready var credits_label: Label = $UI/CreditsCard/CreditsRow/CreditsLabel
@onready var gems_label: Label = $UI/CreditsCard/CreditsRow/GemsLabel
@onready var hub_panel: DroneHub = $UI/HubPanel
@onready var pad_menu: Control = $UI/PadMenu
@onready var profile_menu: Control = $UI/ProfileMenu
@onready var progress_menu: Control = $UI/ProgressMenu
@onready var reward_menu: RewardMenu = $UI/RewardMenu
@onready var crate_menu: Control = $UI/CrateMenu
@onready var crate_button: Button = $UI/CrateButton
@onready var crate_count: Label = $UI/CrateButton/CrateCount
@onready var tasks_menu: Control = $UI/TasksMenu
@onready var tasks_button: Button = $UI/TasksButton
@onready var tasks_badge: Label = $UI/TasksButton/TasksBadge
@onready var hub_button: Button = $UI/HubButton
@onready var play_button: Button = $UI/PlayButton
@onready var match_select: Control = $UI/MatchSelect
@onready var hint: Label = $UI/Hint
@onready var fade: ColorRect = $UI/Fade

var _yaw := HOME_YAW
var _pitch := HOME_PITCH
var _yaw_goal := HOME_YAW
var _pitch_goal := HOME_PITCH
var _dist := DIST_HOME
var _dist_goal := DIST_HOME
var _touches := {}
var _pinch_span := 0.0
var _mouse_orbiting := false
var _press_drag := 0.0
var _idle := 0.0
var _leaving := false
var _deck_refresh_queued := false
var _crate_choice: Control
var _crate_choice_count: Label

func _ready() -> void:
	Input.set_use_accumulated_input(false)
	yaw_pivot.position.z = 8.0
	sun.rotation_degrees = Vector3(-7.0, 200.0, 0.0)
	sun.light_color = Color(1.0, 0.6, 0.32)
	sun.light_energy = 1.3
	rim.rotation_degrees = Vector3(-30.0, 30.0, 0.0)
	rim.light_color = Color(0.36, 0.48, 0.78)
	rim.light_energy = 0.5
	play_button.pressed.connect(_on_play_pressed)
	match_select.match_chosen.connect(_on_match_chosen)
	match_select.closed.connect(_on_select_closed)
	hub_button.pressed.connect(_on_hub_pressed)
	hub_panel.closed.connect(_on_hub_closed)
	profile_menu.closed.connect(_on_profile_closed)
	progress_menu.closed.connect(_on_progress_closed)
	reward_menu.closed.connect(_on_reward_closed)
	crate_menu.closed.connect(_on_crate_menu_closed)
	crate_button.pressed.connect(_on_crate_pressed)
	tasks_button.pressed.connect(_on_tasks_pressed)
	tasks_menu.closed.connect(_on_tasks_closed)
	GameState.tasks_changed.connect(_refresh_tasks_badge)
	_build_crate_choice()
	pilot_card.gui_input.connect(_on_pilot_card_input)
	pilot_progress.gui_input.connect(_on_progress_input)
	pilot_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	$Deck.pad_pressed.connect(_on_pad_pressed)
	GameState.inventory_changed.connect(_on_inventory_changed)
	GameState.hub_visits += 1
	_fill_pilot()
	hint.text = _opening_hint()
	create_tween().tween_property(fade, "modulate:a", 0.0, 0.55)
	if not GameState.pending_rewards.is_empty():
		var rewards: Array = []
		for entry in GameState.pending_rewards:
			rewards.append(entry.reward)
		GameState.pending_rewards.clear()
		reward_menu.show_rewards("LEVEL %d" % GameState.pilot_level, rewards, "PILOT LEVEL REWARDS")

func _fill_pilot() -> void:
	pilot_level_label.text = "LEVEL %d" % GameState.pilot_level
	pilot_progress_label.text = GameState.progress_caption()
	pilot_progress_bar.value = GameState.level_progress() * 100.0
	var next_reward := GameState.rewards_for_level(GameState.pilot_level + 1)
	pilot_next_reward.text = "NEXT · %s" % GameState.reward_caption(next_reward)
	avatar_mark.text = _initials(GameState.pilot_name)
	var avatar_path := GameState.avatar_path(GameState.pilot_avatar)
	if ResourceLoader.exists(avatar_path):
		avatar_pic.texture = load(avatar_path)
		avatar_pic.visible = true
		avatar_mark.visible = false
	else:
		avatar_pic.visible = false
		avatar_mark.visible = true
	credits_label.text = GameState.coins_text()
	gems_label.text = GameState.gems_text()
	crate_count.text = str(GameState.crates)
	_refresh_tasks_badge()
	var has_drone := GameState.fielded_count() > 0
	play_button.disabled = not has_drone
	play_button.tooltip_text = "" if has_drone else "Deploy a drone to a carrier pad before playing."

func _initials(full_name: String) -> String:
	var out := ""
	for word in full_name.split(" ", false):
		if word.length() > 0:
			out += word[0].to_upper()
	return out.left(2)

func _on_hub_pressed() -> void:
	if hub_panel.visible:
		_on_hub_closed()
	else:
		_open_hub()

func _open_hub() -> void:
	_clear_gestures()
	hub_panel.open_hub()

func _on_hub_closed() -> void:
	hub_panel.hide()
	_clear_gestures()
	hint.text = ""
	hub_button.grab_focus()

func _on_profile_closed() -> void:
	profile_menu.hide()
	_clear_gestures()
	hint.text = ""
	hub_button.grab_focus()

func _on_progress_closed() -> void:
	progress_menu.hide()
	_clear_gestures()
	hint.text = ""
	pilot_progress.grab_focus()

func _on_crate_pressed() -> void:
	if reward_menu.visible or crate_menu.visible or _crate_choice.visible:
		return
	_clear_gestures()
	if GameState.crates <= 0:
		crate_menu.open()
		return
	if GameState.crates > GameState.CRATE_CHOICE_THRESHOLD:
		_crate_choice_count.text = "%d CRATES READY" % GameState.crates
		_crate_choice.show()
		return
	_open_crates(1)

func _on_crate_menu_closed() -> void:
	_clear_gestures()
	hint.text = ""
	crate_button.grab_focus()

func _open_crates(count: int) -> void:
	_crate_choice.hide()
	var result: Dictionary = GameState.open_crates(count)
	if String(result.error) != "":
		hint.text = String(result.error).to_upper()
		return
	var title := "CRATE REWARD" if count == 1 else "CRATES ×%d" % count
	reward_menu.show_rewards(title, result.rewards, "OPENED FROM YOUR CACHE")

func _on_reward_closed() -> void:
	_clear_gestures()
	hint.text = ""
	crate_button.grab_focus()

func _build_crate_choice() -> void:
	_crate_choice = Control.new()
	_crate_choice.name = "CrateChoice"
	_crate_choice.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crate_choice.mouse_filter = Control.MOUSE_FILTER_STOP
	$UI.add_child(_crate_choice)
	$UI.move_child(_crate_choice, reward_menu.get_index())
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.07, 0.88)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_crate_choice.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crate_choice.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(420, 0)
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color("16273c")
	panel_style.set_corner_radius_all(14)
	for side in ["left", "right", "top", "bottom"]:
		panel_style.set("content_margin_" + side, 30)
	panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(panel)
	var lines := VBoxContainer.new()
	lines.add_theme_constant_override("separation", 16)
	panel.add_child(lines)
	var title := Label.new()
	title.text = "CRATE CACHE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 26)
	title.add_theme_color_override("font_color", Color("ffab62"))
	title.add_theme_font_override("font", load("res://assets/ui/fonts/Rajdhani-Bold.ttf"))
	lines.add_child(title)
	_crate_choice_count = Label.new()
	_crate_choice_count.name = "CrateChoiceCount"
	_crate_choice_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_crate_choice_count.add_theme_font_size_override("font_size", 16)
	_crate_choice_count.add_theme_color_override("font_color", Color("a0b2c7"))
	_crate_choice_count.add_theme_font_override("font", load("res://assets/ui/fonts/Rajdhani-SemiBold.ttf"))
	lines.add_child(_crate_choice_count)
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	lines.add_child(buttons)
	for spec in [["OPEN", "CrateOpenOne", 1], ["OPEN ×10", "CrateOpenTen", 10]]:
		var button := Button.new()
		button.name = spec[1]
		button.text = spec[0]
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		button.add_theme_font_size_override("font_size", 17)
		button.add_theme_font_override("font", load("res://assets/ui/fonts/Rajdhani-SemiBold.ttf"))
		button.add_theme_color_override("font_color", Color("09121f"))
		var style := StyleBoxFlat.new()
		style.bg_color = Color("68dce7")
		style.set_corner_radius_all(10)
		button.add_theme_stylebox_override("normal", style)
		button.add_theme_stylebox_override("hover", style)
		button.add_theme_stylebox_override("pressed", style)
		button.add_theme_stylebox_override("focus", style)
		button.pressed.connect(_open_crates.bind(spec[2]))
		buttons.add_child(button)
	var cancel := Button.new()
	cancel.name = "CrateChoiceCancel"
	cancel.text = "CANCEL"
	cancel.flat = true
	cancel.custom_minimum_size = Vector2(0, 40)
	cancel.add_theme_font_size_override("font_size", 15)
	cancel.add_theme_font_override("font", load("res://assets/ui/fonts/Rajdhani-SemiBold.ttf"))
	cancel.add_theme_color_override("font_color", Color("a0b2c7"))
	cancel.pressed.connect(func(): _crate_choice.hide())
	lines.add_child(cancel)
	_crate_choice.hide()

func _on_tasks_pressed() -> void:
	if tasks_menu.visible:
		return
	_clear_gestures()
	tasks_menu.open()

func _on_tasks_closed() -> void:
	tasks_menu.hide()
	_clear_gestures()
	hint.text = ""
	hub_button.grab_focus()

func _refresh_tasks_badge() -> void:
	var count := GameState.claimable_count()
	tasks_badge.text = str(count)
	tasks_badge.visible = count > 0

func _on_progress_input(event: InputEvent) -> void:
	if hub_panel.visible or pad_menu.visible or profile_menu.visible or progress_menu.visible or reward_menu.visible or _crate_choice.visible or match_select.visible or tasks_menu.visible:
		return
	var released := false
	if event is InputEventMouseButton:
		released = event.button_index == MOUSE_BUTTON_LEFT and event.pressed
	elif event is InputEventScreenTouch:
		released = event.pressed
	if released and _press_drag < 14.0:
		_clear_gestures()
		progress_menu.open()

func _on_pilot_card_input(event: InputEvent) -> void:
	if hub_panel.visible or pad_menu.visible or profile_menu.visible or progress_menu.visible or reward_menu.visible or _crate_choice.visible or match_select.visible or tasks_menu.visible:
		return
	var released := false
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		released = mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed
	elif event is InputEventScreenTouch:
		released = (event as InputEventScreenTouch).pressed
	if released and _press_drag < 14.0:
		_clear_gestures()
		profile_menu.open()

func _clear_gestures() -> void:
	_touches.clear()
	_pinch_span = 0.0
	_mouse_orbiting = false
	_idle = 0.0

func _on_inventory_changed() -> void:
	_fill_pilot()
	_deck_refresh_queued = true

func _over_ui(position: Vector2) -> bool:
	return hub_button.get_global_rect().has_point(position) \
		or play_button.get_global_rect().has_point(position) \
		or crate_button.get_global_rect().has_point(position) \
		or tasks_button.get_global_rect().has_point(position) \
		or pilot_card.get_global_rect().has_point(position)

func _input(event: InputEvent) -> void:
	if hub_panel.visible or pad_menu.visible or profile_menu.visible or progress_menu.visible or reward_menu.visible or _crate_choice.visible or match_select.visible or tasks_menu.visible:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
	if event is InputEventScreenTouch:
		if event.pressed:
			if _over_ui(event.position):
				return
			_touches[event.index] = event.position
			_press_drag = 0.0
		else:
			_touches.erase(event.index)
		if _touches.size() == 2:
			_pinch_span = _touch_span()
		_idle = 0.0
	elif event is InputEventScreenDrag:
		if not _touches.has(event.index):
			return
		_touches[event.index] = event.position
		_press_drag += absf(event.relative.x) + absf(event.relative.y)
		if _touches.size() >= 2:
			var span := _touch_span()
			if _pinch_span > 0.0 and span > 0.0:
				_dist_goal = clampf(_dist_goal * _pinch_span / span, DIST_MIN, DIST_MAX)
			_pinch_span = span
		else:
			_yaw_goal += event.relative.x * DRAG_YAW
			_pitch_goal = clampf(_pitch_goal - event.relative.y * DRAG_PITCH, PITCH_MIN, PITCH_MAX)
		_idle = 0.0
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_mouse_orbiting = event.pressed and not _over_ui(event.position)
			if event.pressed:
				_press_drag = 0.0
			_idle = 0.0
		elif event.pressed and not _over_ui(event.position):
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_dist_goal = clampf(_dist_goal - WHEEL_STEP, DIST_MIN, DIST_MAX)
				_idle = 0.0
			elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_dist_goal = clampf(_dist_goal + WHEEL_STEP, DIST_MIN, DIST_MAX)
				_idle = 0.0
	elif event is InputEventMouseMotion and _mouse_orbiting:
		# Mouse drag turns the camera; touch drag pans the scene, so horizontal axes are opposite.
		_press_drag += absf(event.relative.x) + absf(event.relative.y)
		_yaw_goal -= event.relative.x * DRAG_YAW
		_pitch_goal = clampf(_pitch_goal - event.relative.y * DRAG_PITCH, PITCH_MIN, PITCH_MAX)
		_idle = 0.0

func _on_pad_pressed(index: int, event: InputEvent) -> void:
	if hub_panel.visible or pad_menu.visible or profile_menu.visible or progress_menu.visible or reward_menu.visible or _crate_choice.visible or match_select.visible or tasks_menu.visible:
		return
	var released := false
	if event is InputEventMouseButton:
		var mouse := event as InputEventMouseButton
		released = mouse.button_index == MOUSE_BUTTON_LEFT and not mouse.pressed
	elif event is InputEventScreenTouch:
		released = not (event as InputEventScreenTouch).pressed
	if released and _press_drag < 14.0:
		pad_menu.open(index)

func _touch_span() -> float:
	var points: Array = _touches.values()
	if points.size() < 2:
		return 0.0
	return points[0].distance_to(points[1])

func _process(delta: float) -> void:
	if _deck_refresh_queued and $Deck._pending.is_empty():
		_rebuild_deck()
	if hub_panel.visible or pad_menu.visible or profile_menu.visible or progress_menu.visible or reward_menu.visible or _crate_choice.visible or match_select.visible or tasks_menu.visible:
		return
	_idle += delta
	if _idle > IDLE_ORBIT_DELAY:
		_yaw_goal += delta * ORBIT_SPEED
	var weight := 1.0 - exp(-CAMERA_LAG * delta)
	_yaw = lerp_angle(_yaw, _yaw_goal, weight)
	_pitch = lerp(_pitch, _pitch_goal, weight)
	_dist = lerp(_dist, _dist_goal, weight)
	yaw_pivot.rotation.y = _yaw
	pitch_pivot.rotation.x = _pitch
	camera.position.z = _dist

func _rebuild_deck() -> void:
	_deck_refresh_queued = false
	var old := get_node("Deck")
	var index := old.get_index()
	remove_child(old)
	old.queue_free()
	var deck := Node3D.new()
	deck.name = "Deck"
	deck.set_script(DeckBuilder)
	add_child(deck)
	move_child(deck, index)
	deck.pad_pressed.connect(_on_pad_pressed)

func _opening_hint() -> String:
	if GameState.fielded_count() == 0:
		if not GameState.hangar.is_empty():
			return "TAP A LANDING PAD TO DEPLOY YOUR DRONE"
		return "TAP DRONE HUB TO BUY YOUR FIRST DRONE"
	if GameState.hub_visits > 1 and GameState.last_match_result != "":
		return GameState.last_match_result
	return ""

func _on_play_pressed() -> void:
	if _leaving:
		return
	if GameState.fielded_count() == 0:
		_open_hub()
		return
	if not GameState.can_battle():
		hint.text = "EQUIP A WEAPON TO BATTLE"
		_open_hub()
		return
	_clear_gestures()
	match_select.open()

func _on_match_chosen(mode: String) -> void:
	if mode != "capture" or _leaving:
		return
	match_select.hide()
	_leaving = true
	var tween := create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, 0.4)
	tween.tween_callback(_enter_match)

func _on_select_closed() -> void:
	_clear_gestures()
	hint.text = ""
	play_button.grab_focus()

func _enter_match() -> void:
	get_tree().change_scene_to_file(MATCH_SCENE)
