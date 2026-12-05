extends Control
## Loading screen owned by the intro clip. The clip's baked-in bar is driven by
## real load progress: playback speed follows the threaded load of the Aerie and
## every fielded drone/weapon, so the bar never finishes before the game is
## actually ready, and the clip's end-card transition lands on the handoff.

const HUB_SCENE := "res://src/aerie/Aerie.tscn"
const OPEN_FADE := 0.5
const CLOSE_FADE := 0.4
const HOLD_SECONDS := 0.25
# Keep the baked-in bar a hair behind real progress so it can never read "done" early.
const BAR_HEADROOM := 0.94
const SPEED_MIN := 0.35
const SPEED_MAX := 3.0

const DroneCatalog := preload("res://src/core/DroneCatalog.gd")
const AerieAssets := preload("res://src/aerie/AerieAssets.gd")

@onready var clip: VideoStreamPlayer = $Clip
@onready var fade: ColorRect = $Fade
@onready var prompt: Label = $OpenPrompt
@onready var icon: TextureRect = $GameIcon

# The loading clip's baked star badge sits at this fraction of the frame; the
# icon overlay tracks it so it reads as the crate's emblem on every screen size.
const ICON_ANCHOR := Vector2(0.884, 0.794)
const ICON_SIZE_FRAC := 0.24225
# Nudge the emblem overlay off the tracked badge: 10% of its own size right and down.
const ICON_SHIFT := Vector2(0.10, 0.10)

var _asset_paths: Array[String] = []
var _load_done := false
var _finishing := false
var _awaiting_input := false
var _hold := HOLD_SECONDS
var _clip_length := 6.0

func _ready() -> void:
	ResourceLoader.load_threaded_request(HUB_SCENE)
	_request_assets()
	get_viewport().size_changed.connect(_layout_icon)
	_layout_icon()
	if clip.stream == null:
		_clip_length = 0.0
	else:
		_clip_length = maxf(clip.get_stream_length(), 1.0)
		clip.finished.connect(_on_clip_finished)
		clip.play()
	create_tween().tween_property(fade, "modulate:a", 0.0, OPEN_FADE)

func _request_assets() -> void:
	for path in AerieAssets.startup_paths(GameState.graphics_tier):
		if ResourceLoader.load_threaded_request(path) == OK:
			_asset_paths.append(path)
	for entry in GameState.roster:
		if not GameState.is_ready(entry):
			continue
		var drone_id := String(entry.get("id", ""))
		var drone_path := DroneCatalog.request(drone_id, "player", GameState.graphics_tier)
		if drone_path != "":
			_asset_paths.append(drone_path)
		for side in [GameState.SIDE_LEFT, GameState.SIDE_RIGHT]:
			var weapon_id := GameState.weapon_at(drone_id, side)
			if weapon_id == "":
				continue
			var weapon_path := DroneCatalog.request(weapon_id, "player", GameState.graphics_tier)
			if weapon_path != "":
				_asset_paths.append(weapon_path)

func _layout_icon() -> void:
	var vp := get_viewport_rect().size
	var s := vp.y * ICON_SIZE_FRAC
	icon.position = vp * ICON_ANCHOR - Vector2(s, s) * 0.5 + Vector2(s, s) * ICON_SHIFT
	icon.size = Vector2(s, s)

func _process(delta: float) -> void:
	if _finishing or _awaiting_input:
		return
	_sync_clip(_real_progress())
	if clip.stream == null and _load_done:
		_hold -= delta
		if _hold <= 0.0:
			_show_ready()

func _real_progress() -> float:
	var hub_prog: Array = []
	var hub_status := ResourceLoader.load_threaded_get_status(HUB_SCENE, hub_prog)
	var hub_p := 1.0
	if hub_status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		hub_p = float(hub_prog[0]) if hub_prog.size() > 0 else 0.0

	var asset_sum := 0.0
	var assets_done := true
	for path in _asset_paths:
		var asset_prog: Array = []
		var status := ResourceLoader.load_threaded_get_status(path, asset_prog)
		match status:
			ResourceLoader.THREAD_LOAD_LOADED, ResourceLoader.THREAD_LOAD_FAILED:
				asset_sum += 1.0
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				assets_done = false
				asset_sum += float(asset_prog[0]) if asset_prog.size() > 0 else 0.35
	var asset_p := asset_sum / float(_asset_paths.size()) if _asset_paths.size() > 0 else 1.0

	_load_done = hub_status != ResourceLoader.THREAD_LOAD_IN_PROGRESS and assets_done
	return hub_p * 0.5 + asset_p * 0.5

func _sync_clip(p: float) -> void:
	if clip.stream == null:
		return
	var desired := _clip_length if _load_done else p * _clip_length * BAR_HEADROOM
	var err := desired - clip.stream_position
	clip.speed_scale = clampf(1.0 + err * 1.5, SPEED_MIN, SPEED_MAX)

func _on_clip_finished() -> void:
	if _load_done:
		_show_ready()
	else:
		clip.play()

func _show_ready() -> void:
	_awaiting_input = true
	prompt.show()

func _input(event: InputEvent) -> void:
	if not _awaiting_input or _finishing:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_finish()
	elif event is InputEventScreenTouch and event.pressed:
		_finish()

func _finish() -> void:
	if _finishing:
		return
	_finishing = true
	var tween := create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, CLOSE_FADE)
	tween.tween_callback(_enter)

func _enter() -> void:
	get_tree().change_scene_to_packed(load(HUB_SCENE) as PackedScene)
