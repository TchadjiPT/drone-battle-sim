extends Node3D
## Capture Hub match: renders the deterministic MatchSim with a placeholder
## arena, TPP drag-steer flight, capture HUD, minimap and deploy/spectate flow.

const MatchSim := preload("res://src/match/MatchSim.gd")
const DroneCatalog := preload("res://src/core/DroneCatalog.gd")
const ToonStyle := preload("res://src/core/ToonStyle.gd")
const AERIE_SCENE := "res://src/aerie/Aerie.tscn"

const NAVY := Color("09121f")
const INK := Color("edf3fa")
const MUTED := Color("a0b2c7")
const CYAN := Color("68dce7")
const CYAN_SOFT := Color("9ff0f7")
const ORANGE := Color("ffab62")
const RED := Color(0.95, 0.34, 0.28)
const GREEN := Color(0.45, 0.9, 0.55)
const VIOLET := Color(0.66, 0.4, 0.98)
const TEAM_COLOR := [Color(0.24, 0.7, 0.95), Color(0.95, 0.34, 0.28)]
const ROLE_SCALE := {"sparrow": 0.8, "hornet": 1.2, "aegis": 1.0, "vesper": 0.9, "falcon": 1.1, "phantom": 1.0}
## Arenas are picked at random per match; each needs a baked *_collision.json
## (see tools/bake_map_collision.gd). Only the chosen glb is loaded to save VRAM.
const ARENAS := [
	{"glb": "res://assets/match/map-1.glb", "json": "res://assets/match/map-1_collision.json"},
	{"glb": "res://assets/match/dockyard.glb", "json": "res://assets/match/dockyard_collision.json"},
	{"glb": "res://assets/match/emberforge.glb", "json": "res://assets/match/emberforge_collision.json"},
	{"glb": "res://assets/match/frostpeak.glb", "json": "res://assets/match/frostpeak_collision.json"},
	{"glb": "res://assets/match/skyport.glb", "json": "res://assets/match/skyport_collision.json"},
]
const BOT_NAMES := ["ECHO", "SIERRA", "ROMEO", "TANGO", "VICTOR", "ZULU", "DELTA", "KILO", "OSCAR", "JULIET", "QUEBEC", "XRAY", "YANKEE", "BRAVO", "CHARLIE", "FOXTROT"]
# Seconds a bot waits before redeploying its next fleet drone after a loss.
const BOT_RESPAWN := 4.0
# Each bot is an operator that fields 1-4 drones and fights with one archetype.
const BOT_PLAYSTYLES := ["rusher", "sniper", "capturer", "skirmisher"]
# Drone/weapon pairs bots can draw from; both sides pull from the same pool.
const BOT_LOADOUTS := [
	{"drone_id": "sparrow", "weapon_id": "striker"},
	{"drone_id": "hornet", "weapon_id": "striker_knt6"},
	{"drone_id": "aegis", "weapon_id": "breaker"},
	{"drone_id": "aegis", "weapon_id": "breaker_volt6"},
	{"drone_id": "falcon", "weapon_id": "striker"},
	{"drone_id": "vesper", "weapon_id": "striker"},
	{"drone_id": "phantom", "weapon_id": "striker"},
]
const OUTLINE_SHADER := """
shader_type spatial;
render_mode cull_front, unshaded, shadows_disabled;
uniform vec4 line_color : source_color = vec4(0.62, 0.12, 0.13, 1.0);
uniform float line_width = 0.018;
void vertex() {
	VERTEX += NORMAL * line_width;
}
void fragment() {
	ALBEDO = line_color.rgb;
}
"""
const DRAG_YAW := 0.0045
const DRAG_PITCH := 0.0032
const TURN_RATE := 1.7
const CAM_DIST := 5.0
const CAM_LAG := 22.0
const AIM_LAG := 32.0
const HUB_SCENE := preload("res://assets/match/Hub.glb")
const SKULL_TEX := preload("res://assets/match/MarkDown.png")
const FLY_STREAM := preload("res://assets/sfx/fly_loop.wav")
const COUNT_STREAM := preload("res://assets/sfx/countdown.wav")
const MUSIC_STREAM := preload("res://assets/music/tactical_recon.ogg")
# Onsets of the dropped "Tu..Tu..Tu..Tudu" cue; the badge pops on each.
const COUNT_ONSETS := [1.23, 2.31, 3.44, 4.56]
const COUNT_TAIL := 0.7
const RESPAWN_LOCK := 3.0
const ENEMY_CALLSIGNS := ["VEX", "WRAITH", "HAVOC", "TALON", "MIRAGE", "SPECTRE", "RAZOR", "GHOST", "VIPER", "ONYX", "JACKAL", "CINDER"]
const SHOT_STREAMS := {
	"striker": preload("res://assets/sfx/shot_striker.wav"),
	"striker_knt6": preload("res://assets/sfx/shot_striker_knt6.wav"),
	"breaker": preload("res://assets/sfx/shot_breaker.wav"),
	"breaker_volt6": preload("res://assets/sfx/shot_breaker_volt6.wav"),
	# Apex (snipers) and Lynx (SMGs) each get one family-voiced stream across gens.
	"apex_apx6": preload("res://assets/sfx/shot_apex.wav"),
	"apex_apx8": preload("res://assets/sfx/shot_apex.wav"),
	"apex_apx12": preload("res://assets/sfx/shot_apex.wav"),
	"lynx_lnx8": preload("res://assets/sfx/shot_lynx.wav"),
	"lynx_lnx12": preload("res://assets/sfx/shot_lynx.wav"),
	"lynx_lnx16": preload("res://assets/sfx/shot_lynx.wav"),
}
# Ability layers, kept under the weapon mix so nothing outshouts a shot.
const ABILITY_SOUNDS := {
	"vesper": preload("res://assets/sfx/ab_repair.wav"),
	"falcon": preload("res://assets/sfx/ab_deadeye.wav"),
	"phantom": preload("res://assets/sfx/ab_ghost.wav"),
	"sparrow": preload("res://assets/sfx/ab_boost.wav"),
	"hornet": preload("res://assets/sfx/ab_boost.wav"),
	"aegis": preload("res://assets/sfx/ab_shield.wav"),
}
const EMP_STREAM := preload("res://assets/sfx/emp_shot.wav")
const FLANK_STREAM := preload("res://assets/sfx/flank.wav")
const SNAPPED_STREAM := preload("res://assets/sfx/ab_snap.wav")
const FIRE_TEX := "res://assets/ui/fire_btn.png"
const FIRE_L_TEX := "res://assets/ui/fire_btn_left.png"
const FIRE_R_TEX := "res://assets/ui/fire_btn_right.png"
const ABILITY_TEX := "res://assets/ui/ability.png"
const RELOAD_TEX := "res://assets/ui/reload.png"
const RELOAD_TILT := 0.6

var _sim: RefCounted
var _touch_override := -1
var _phase := "deploy"
var _reserves: Array[Dictionary] = []
var _active_uid := -1
var _spectate_uid := -1
var _player_kills := 0
var _hold_acc := 0.0
var _player_deaths := 0
var _deploy_count := 0
var _views := {}
var _pending: Array[Dictionary] = []
var _cam_yaw := 0.0
var _cam_pitch := -0.12
var _aim_yaw := 0.0
var _aim_pitch := -0.12
var _cam_pos := Vector3(0, 30, 55)
var _paused := false
var _cursor_captured := false
var _ability_requested := false
var _fire_held := false
var _stick_vec := Vector2.ZERO
var _stick_touch := -1
var _banner_left := 0.0
var _over_delay := 0.0
var _finished := false
var _leaving := false
var _elapsed := 0.0
var _count_t := 0.0
var _count_stage := 0
var _count_text := ""
var _count_pop := 1.0
var _match_started := false
var _count_player: AudioStreamPlayer
var _count_badge: Control
var _ui_layer: CanvasLayer
var _music: AudioStreamPlayer
var _killer_uid := -1
var _death_t := 0.0
var _death_wrap: Control
var _kill_name: Label
var _kill_kills: Label
var _kill_hp: Label
var _kill_hp_fill: StyleBoxFlat
var _kill_hp_bar: ProgressBar
var _respawn_button: Button
var _enemy_names := {}
var _chain := 0
var _chain_left := 0.0
var _sfx_pool: Array[AudioStreamPlayer3D] = []
var _sfx_next := 0
var _voice: AudioStreamPlayer
var _solids: Array = []
var _spawn_points: Array = []
var _pad_points: Array = []
var _arena_glb: String = ""
var _fx_busy := 0
var _flare_tex: Texture2D = null
var _damage_numbers_busy := 0
var _minimap_next := 0.0
var _hud_next := 0.0
var _voice_cache := {}
var _outline_material: ShaderMaterial = null

var _camera: Camera3D
var _hub_device: Node3D
var _carrier_mark: Sprite3D
var _timer_label: Label
var _you_score_label: Label
var _enemy_score_label: Label
var _you_icons: HBoxContainer
var _enemy_icons: HBoxContainer
var _you_icons_box: Control
var _enemy_icons_box: Control
var _icon_sig := ""
var _capture_wrap: VBoxContainer
var _capture_label: Label
var _capture_bar: ProgressBar
var _capture_fill: StyleBoxFlat
var _banner: Label
var _minimap: Control
var _aim_pointer: Control
var _target_reticle: Control
var _reticle_rect := Rect2()
var _reticle_uid := -1
var _too_far_uid := -1
var _too_far_until := 0.0
var _too_far_face: StyleBoxFlat
var _enemy_bars: Control
var _enemy_bar_data: Array = []
var _hp_cluster: Control
var _status_name: Label
var _hp_bar: Control
var _hp_count: Label
var _hp_count_wrap: PanelContainer
var _ammo_left: Control
var _ammo_right: Control
var _ammo_left_label: Label
var _ammo_right_label: Label
var _ammo_left_total: Label
var _ammo_right_total: Label
var _reload_left_icon: TextureButton
var _reload_right_icon: TextureButton
var _hp_prev := 1.0
var _hp_flash := 0.0
var _hp_shield := 0.0
var _hp_value := 0
var _hp_max_value := 0
var _hp_segs := 6
var _seg_pop: Array[float] = []
var _seg_fill_prev: Array[float] = []
var _ability_button: TextureButton
var _ability_ring: Control
var _fire_button: TextureButton
var _fire_left_button: TextureButton
var _fire_right_button: TextureButton
var _fire_timer_main: Label
var _fire_timer_left: Label
var _fire_timer_right: Label
var _reload_button: TextureButton
var _reload_requested := false
var _reload_left_requested := false
var _reload_right_requested := false
var _fire_held_left := false
var _fire_held_right := false
var _ability_frac := 0.0
var _ability_timer_label: Label
var _ability_ready := true
var _reload_frac := 0.0
var _joystick: Control
var _stick_knob := Vector2.ZERO
var _spectate_wrap: HBoxContainer
var _spectate_label: Label
var _deploy_overlay: Control
var _deploy_box: VBoxContainer
var _deploy_subtitle: Label
var _end_overlay: Control
var _end_box: VBoxContainer
var _pause_overlay: Control
var _pause_scroll: ScrollContainer
var _controls_panel: VBoxContainer
var _hud: CanvasLayer
var _scoreboard_overlay: Control
var _scoreboard_box: HBoxContainer
var _scoreboard_open := false
var _sb_next := 0.0
var _score_band: Control
var _timer_box: Control
var _bot_names := {}
var _operators: Array[Dictionary] = []

func _ready() -> void:
	Input.set_use_accumulated_input(false)
	_build_audio()
	_build_world()
	_build_sim()
	_sim.obstacles.append_array(_solids)
	_sim.rebuild_obstacle_grid()
	_build_hud()
	_open_deploy("CHOOSE YOUR FIRST DRONE")

func _build_audio() -> void:
	var fly_stream: AudioStreamWAV = FLY_STREAM
	fly_stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	for i in 16:
		var player := AudioStreamPlayer3D.new()
		player.max_distance = 120.0
		player.unit_size = 6.0
		player.bus = "SFX"
		add_child(player)
		_sfx_pool.append(player)
	_voice = AudioStreamPlayer.new()
	_voice.bus = "SFX"
	add_child(_voice)

func _say(line: String) -> void:
	var path := "res://assets/voices/%s.wav" % line
	if not ResourceLoader.exists(path):
		return
	if not _voice_cache.has(path):
		_voice_cache[path] = load(path)
	_voice.stream = _voice_cache[path]
	_voice.play()

func _fx_gate(at: Vector3, is_player: bool) -> bool:
	if is_player:
		return true
	var tier := clampi(GameState.graphics_tier, 0, 2)
	if tier == 0:
		return false
	var max_dist := 70.0 if tier == 1 else 110.0
	if _camera.global_position.distance_squared_to(at) > max_dist * max_dist:
		return false
	var local := _camera.global_transform.affine_inverse() * at
	if local.z >= 0.0:
		return false
	var viewport_size: Vector2 = _camera.get_viewport().size
	var half_height: float = tan(deg_to_rad(_camera.fov) * 0.5) * -local.z
	var half_width: float = half_height * (viewport_size.x / maxf(viewport_size.y, 1.0))
	return absf(local.x) <= half_width and absf(local.y) <= half_height

func _take_fx_slot() -> bool:
	var cap: int = [10, 24, 40][clampi(GameState.graphics_tier, 0, 2)]
	if _fx_busy >= cap:
		return false
	_fx_busy += 1
	return true

func _release_fx() -> void:
	_fx_busy = maxi(0, _fx_busy - 1)

func _release_damage_number() -> void:
	_damage_numbers_busy = maxi(0, _damage_numbers_busy - 1)

func _finish_fx(node: Node) -> void:
	node.queue_free()
	_release_fx()

func _audio_gate(at: Vector3, is_player: bool) -> bool:
	if is_player:
		return true
	var tier := clampi(GameState.graphics_tier, 0, 2)
	if tier == 0:
		return false
	var max_dist := 60.0 if tier == 1 else 90.0
	return _camera.global_position.distance_squared_to(at) <= max_dist * max_dist

func _pool_player() -> AudioStreamPlayer3D:
	var player: AudioStreamPlayer3D = _sfx_pool[_sfx_next]
	_sfx_next = (_sfx_next + 1) % _sfx_pool.size()
	return player

func _play_at(stream: AudioStream, at: Vector3, vol_db: float, pitch: float) -> void:
	var player := _pool_player()
	player.stream = stream
	player.position = at
	player.volume_db = vol_db
	player.pitch_scale = pitch
	player.play()

func _shot_sound(event: Dictionary) -> void:
	var weapon := String(event.get("weapon", ""))
	if not SHOT_STREAMS.has(weapon):
		return
	var from: Dictionary = _sim.unit(int(event.from))
	if from.is_empty():
		return
	var muzzle := _muzzle_world(int(event.from), int(event.get("side", 0)), from)
	var player := _pool_player()
	player.stream = SHOT_STREAMS[weapon]
	player.position = muzzle
	if weapon.begins_with("breaker"):
		player.volume_db = 5.0
		player.pitch_scale = randf_range(0.82, 0.92)
	elif weapon.begins_with("apex"):
		# Sniper: heavier and pitched down so it reads as a big-bore crack.
		player.volume_db = 2.0
		player.pitch_scale = randf_range(0.86, 0.94)
	elif weapon.begins_with("lynx"):
		# SMG: light, quick, pitched up for a tight chatter.
		player.volume_db = -1.0
		player.pitch_scale = randf_range(1.04, 1.14)
	else:
		player.volume_db = 0.0
		player.pitch_scale = randf_range(0.95, 1.05)
	player.play()
	if bool(event.get("empowered", false)):
		_play_at(EMP_STREAM, muzzle, -2.0, randf_range(0.94, 1.04))
	if bool(event.get("flanked", false)):
		_play_at(FLANK_STREAM, muzzle, -4.0, randf_range(0.96, 1.06))

func _ability_color(id: String) -> Color:
	match id:
		"vesper":
			return GREEN
		"falcon":
			return ORANGE
		"phantom":
			return VIOLET
		"sparrow":
			return CYAN
		"hornet":
			return ORANGE
		"aegis":
			return Color(0.55, 0.62, 1.0)
	return INK

func _ability_sound(id: String, at: Vector3) -> void:
	if not ABILITY_SOUNDS.has(id):
		return
	_play_at(ABILITY_SOUNDS[id], at, -3.0, randf_range(0.95, 1.05))

func _ability_burst(u: Dictionary, id: String, at: Vector3) -> void:
	var col := _ability_color(id)
	var top: float = float(_views[int(u.uid)].get("top", 1.4)) if _views.has(int(u.uid)) else 1.4
	var center := at + Vector3(0, top * 0.35, 0)
	if id == "phantom":
		_cloak_fx(center, col, 0.6)
		return
	_color_burst(center, col, 16, 4.5)

# A brief cluster of light motes that bloom out and drift up as the cloak engages
# or lapses: reads like a refraction shimmer, not a flat ring or expanding bubble.
func _cloak_fx(at: Vector3, col: Color, vel: float) -> void:
	if not _take_fx_slot():
		return
	var p := CPUParticles3D.new()
	p.amount = 26
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 0.7
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE_SURFACE
	p.emission_sphere_radius = 0.7
	p.direction = Vector3.ZERO
	p.spread = 180.0
	p.initial_velocity_min = vel * 0.3
	p.initial_velocity_max = vel
	p.gravity = Vector3(0, -1.2, 0)
	p.damping_min = 1.2
	p.damping_max = 2.4
	p.scale_amount_min = 0.04
	p.scale_amount_max = 0.13
	var grad := Gradient.new()
	grad.set_color(0, Color(col.r, col.g, col.b, 0.9))
	grad.set_color(1, Color(col.r, col.g, col.b, 0.0))
	p.color_ramp = grad
	var mesh := SphereMesh.new()
	mesh.radius = 0.04
	mesh.height = 0.08
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.mesh = mesh
	p.material_override = mat
	p.position = at
	add_child(p)
	p.restart()
	p.finished.connect(_finish_fx.bind(p))

# Pale, translucent hull = "invisible" cue. Only hull meshes are touched (child
# overrides like the red outline are left alone) and only the ones we override are
# cleared on uncloak, so the model snaps back to its authored material exactly.
func _set_cloak(uid: int, on: bool) -> void:
	if not _views.has(uid):
		return
	var view: Dictionary = _views[uid]
	var model: Node3D = view.get("model")
	if model == null:
		return
	if on:
		var nodes: Array = []
		for node in model.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			if mi == null or mi.material_override != null:
				continue
			var m: StandardMaterial3D
			var base: Material = mi.get_active_material(0)
			if base is StandardMaterial3D:
				m = (base as StandardMaterial3D).duplicate() as StandardMaterial3D
			if m == null:
				m = StandardMaterial3D.new()
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.82, 0.88, 1.0, 0.26)
			m.emission_enabled = true
			m.emission = Color(0.6, 0.72, 1.0)
			m.emission_energy_multiplier = 0.45
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			mi.material_override = m
			nodes.append(mi)
		view["cloak_nodes"] = nodes
	else:
		for mi in view.get("cloak_nodes", []):
			if is_instance_valid(mi):
				(mi as MeshInstance3D).material_override = null
		view["cloak_nodes"] = []

func _color_burst(at: Vector3, col: Color, amount: int, vel: float) -> void:
	if not _take_fx_slot():
		return
	var density := 0.5 if GameState.graphics_tier == 0 else (0.75 if GameState.graphics_tier == 1 else 1.0)
	var p := CPUParticles3D.new()
	p.amount = maxi(6, int(amount * density))
	p.lifetime = 0.6
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = Vector3.UP
	p.spread = 180.0
	p.initial_velocity_min = vel * 0.4
	p.initial_velocity_max = vel
	p.gravity = Vector3(0, -2, 0)
	p.damping_min = 3.0
	p.damping_max = 5.0
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.2
	var grad := Gradient.new()
	grad.set_color(0, Color(col.r, col.g, col.b, 1))
	grad.set_color(1, Color(col.r, col.g, col.b, 0))
	p.color_ramp = grad
	var mesh := SphereMesh.new()
	mesh.radius = 0.05
	mesh.height = 0.1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.mesh = mesh
	p.material_override = mat
	p.position = at
	add_child(p)
	p.restart()
	p.finished.connect(_finish_fx.bind(p))

func _build_sim() -> void:
	_sim = MatchSim.new(randi())
	_sim.SPAWNS = _spawn_points.duplicate()
	_sim.HUB_PADS = _pad_points.duplicate()
	for entry in GameState.roster:
		if GameState.is_ready(entry) and String(entry.get("id", "")) != "" and _entry_armed(entry):
			_reserves.append(entry)
	_build_operators()
	_sync_reserves()

# A drone only counts as battle-ready if at least one weapon is mounted on it.
func _entry_armed(entry: Dictionary) -> bool:
	var id := String(entry.get("id", ""))
	return GameState.weapon_at(id, GameState.SIDE_LEFT) != "" \
			or GameState.weapon_at(id, GameState.SIDE_RIGHT) != ""

func _build_operators() -> void:
	_operators.clear()
	# 2 allies on the player team, 3 enemies. Each draws a 1-4 drone fleet and a
	# distinct archetype, so a match has a mix of rushers, snipers and capturers.
	var plan := [[0, 2], [1, 3]]
	var style_i := 0
	for row in plan:
		var team: int = int(row[0])
		var count: int = int(row[1])
		var home: Vector3 = _spawn_points[team]
		for k in count:
			var fleet: Array = []
			for d in randi_range(1, 4):
				fleet.append(BOT_LOADOUTS[randi_range(0, BOT_LOADOUTS.size() - 1)])
			var op := {
				"team": team,
				"name": BOT_NAMES[_bot_names.size() % BOT_NAMES.size()],
				"playstyle": BOT_PLAYSTYLES[style_i % BOT_PLAYSTYLES.size()],
				"fleet": fleet,
				"active_uid": -1,
				"respawn_left": 0.0,
				"home": home,
			}
			style_i += 1
			_operators.append(op)
			_deploy_bot(op)

func _deploy_bot(op: Dictionary) -> void:
	if op.fleet.is_empty():
		return
	var loadout: Dictionary = op.fleet.pop_front()
	var drone_id := String(loadout.drone_id)
	var weapon_id := String(loadout.weapon_id)
	var team := int(op.team)
	var yaw := 0.0 if team == 0 else PI
	var at: Vector3 = op.home + Vector3(randf_range(-10.0, 10.0), 6.0, randf_range(-6.0, 6.0))
	var stats: Dictionary = GameState.DRONE_STATS[drone_id]
	var ability: Dictionary = GameState.ability_of(drone_id)
	var weapons: Array = []
	for i in 2:
		weapons.append(_weapon_template(weapon_id))
	var uid: int = _sim.add_unit(team, drone_id, {
		"hp": stats.hp, "speed": stats.speed, "weapons": weapons,
		"x": at.x, "y": at.y, "z": at.z, "yaw": yaw,
		"radius": _unit_radius(drone_id, weapons),
		"ability_id": drone_id,
		"ability_duration": ability.get("duration", 0),
		"ability_cooldown": ability.get("cooldown", 0),
		"playstyle": String(op.playstyle),
	})
	op.active_uid = uid
	_bot_names[uid] = String(op.name)
	_make_view(uid, drone_id, team, weapons, false)
	_sync_reserves()

# Bots redeploy like the player: when an operator's drone dies it queues its next
# fleet drone after a short respawn, and is only eliminated once the fleet is gone.
func _update_operators(delta: float) -> void:
	for op in _operators:
		var uid := int(op.active_uid)
		if uid != -1:
			var u: Dictionary = _sim.unit(uid)
			if not u.is_empty() and bool(u.alive):
				continue
			op.active_uid = -1
			op.respawn_left = BOT_RESPAWN
		if int(op.fleet.size()) > 0:
			op.respawn_left -= delta
			if op.respawn_left <= 0.0:
				_deploy_bot(op)

func _sync_reserves() -> void:
	var fleet := [0, 0]
	for op in _operators:
		fleet[int(op.team)] += int(op.fleet.size())
	_sim.reserves[0] = _reserves.size() + fleet[0]
	_sim.reserves[1] = fleet[1]

func _weapon_template(weapon_id: String) -> Dictionary:
	var stats: Dictionary = GameState.WEAPON_STATS[weapon_id]
	return {
		"id": weapon_id, "damage": stats.damage, "fire_rate": stats.fire_rate,
		"mag": stats.mag, "reload": stats.reload, "range_m": stats.range_m,
		"falloff": stats.falloff,
	}

func _player_template(entry: Dictionary) -> Dictionary:
	var drone_id := String(entry.id)
	var weapons: Array = []
	for side in [GameState.SIDE_LEFT, GameState.SIDE_RIGHT]:
		var weapon_id := GameState.weapon_at(drone_id, side)
		if weapon_id != "":
			weapons.append(_weapon_template(weapon_id))
	var ability: Dictionary = GameState.ability_of(drone_id)
	return {
		"hp": GameState.drone_stat(drone_id, "hp", entry),
		"speed": GameState.drone_stat(drone_id, "speed", entry),
		"weapons": weapons,
		"radius": _unit_radius(drone_id, weapons),
		"ability_id": drone_id,
		"ability_duration": ability.get("duration", 0),
		"ability_cooldown": ability.get("cooldown", 0),
	}

func _unit_radius(drone_id: String, weapons: Array) -> float:
	var spec: Dictionary = DroneCatalog.AIRFRAMES[drone_id]
	var s := DroneCatalog.scale_for(drone_id, float(ROLE_SCALE.get(drone_id, 1.0)))
	var r: float = maxf(spec.size.x, spec.size.z) * s * 0.5
	for w in weapons:
		var ws: Dictionary = DroneCatalog.AIRFRAMES[String(w.id)]
		var wsize: Vector3 = ws.get("size", Vector3(1.6, 0.5, 0.5))
		var reach: float = spec.size.z * s * 0.5 + wsize.x * float(ws.get("mount_scale", 1.0)) * 0.5
		r = maxf(r, reach)
	return r + 0.15

func _active_unit_is_sniper() -> bool:
	if _active_uid == -1:
		return false
	for w in _sim.unit(_active_uid).get("weapons", []):
		var id := String(w.get("id", ""))
		if id.begins_with("apex") or id.begins_with("lynx"):
			return true
	return false

func _deploy(entry: Dictionary) -> void:
	_reserves.erase(entry)
	_sim.reserves[0] = _reserves.size()
	var at: Vector3 = _spawn_points[0] + Vector3(-8.0 + float(_deploy_count) * 6.0, 6.0, -2.0)
	_deploy_count += 1
	GameState.add_task_progress("deploy", 1.0)
	var template := _player_template(entry)
	template["x"] = at.x
	template["y"] = at.y
	template["z"] = at.z
	template["yaw"] = 0.0
	_active_uid = _sim.add_unit(0, String(entry.id), template, true)
	_make_view(_active_uid, String(entry.id), 0, template.weapons, true)
	_cam_yaw = 0.0
	_cam_pitch = -0.12
	_aim_yaw = 0.0
	_aim_pitch = -0.12
	_cam_pos = at + Vector3(0, 1.6, CAM_DIST)
	_deploy_overlay.hide()
	_death_wrap.visible = false
	if not _match_started:
		_match_started = true
		_phase = "countdown"
		_count_t = 0.0
		_count_stage = 0
		_count_text = ""
		_count_pop = 1.0
		_count_badge.visible = true
		_set_hud_visible(false)
		_count_player.play()
		_music.play()
	else:
		_phase = "live"
		_set_hud_visible(true)
	_hp_prev = 1.0
	_hp_flash = 0.0
	_hp_shield = 0.0
	_hp_value = 0
	_hp_max_value = 0
	_seg_pop = []
	_seg_pop.resize(12)
	_seg_fill_prev = []
	_seg_fill_prev.resize(12)
	_layout_controls()
	_set_controls_visible(_phase == "live")
	_spectate_wrap.visible = false

func _make_view(uid: int, drone_id: String, team: int, weapons: Array, is_player: bool = false) -> void:
	var root := Node3D.new()
	root.name = "Unit%d" % uid
	add_child(root)
	var spec: Dictionary = DroneCatalog.AIRFRAMES[drone_id]
	var role_scale := float(ROLE_SCALE.get(drone_id, 1.0))
	var s := DroneCatalog.scale_for(drone_id, role_scale)
	var top: float = spec.size.y * s * 0.5 + 0.9
	# Chase distance scales with the displayed hull so big drones (Aegis) don't
	# fill the screen while slim ones (Hornet) stay close.
	var longest: float = maxf(maxf(spec.size.x, spec.size.y), spec.size.z)
	var cam_dist: float = clampf(longest * s * 2.3 * float(spec.get("cam_dist_mul", 1.0)), 4.0, 12.0)
	var hp_root: Node3D = null
	var hp_bar: Node3D = null
	var hp_fill: MeshInstance3D = null
	var dist_label: Label3D = null
	var name_label: Label3D = null
	if team == 1:
		hp_root = Node3D.new()
		add_child(hp_root)
		# HP bar only surfaces when the player shoots the drone or holds it in the
		# crosshair; the distance tag above the hull stays visible at all times.
		hp_bar = Node3D.new()
		hp_bar.visible = false
		hp_root.add_child(hp_bar)
		# The HP bar itself is drawn as a flat 2D overlay (see _draw_enemy_bars) so
		# it depletes right-to-left identically on every GPU; hp_bar stays as the
		# visibility gate node.
		dist_label = Label3D.new()
		dist_label.font_size = 30
		dist_label.pixel_size = 0.004
		dist_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		dist_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		dist_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		dist_label.modulate = Color(1, 1, 1, 1)
		dist_label.outline_modulate = Color(0, 0, 0, 0.85)
		dist_label.outline_size = 8
		dist_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		dist_label.position = Vector3(0, 0.18, 0)
		dist_label.scale = Vector3.ONE * 0.5
		hp_root.add_child(dist_label)
	# Every drone the player does not pilot carries a callsign that surfaces when
	# it is targeted: blue for allies, red for enemies. Hidden until _update_views
	# decides it is in the crosshair (or, for enemies, recently shot).
	if not is_player:
		name_label = Label3D.new()
		name_label.font_size = 34
		name_label.pixel_size = 0.0035
		name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		name_label.outline_modulate = Color(0, 0, 0, 0.9)
		name_label.outline_size = 10
		name_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		name_label.position = Vector3(0, top + 0.95, 0)
		name_label.modulate = TEAM_COLOR[team]
		name_label.visible = false
		root.add_child(name_label)
	var fly := AudioStreamPlayer3D.new()
	fly.stream = FLY_STREAM
	fly.autoplay = true
	fly.max_distance = 60.0
	fly.unit_size = 8.0
	fly.volume_db = -10.0
	fly.bus = "SFX"
	root.add_child(fly)
	# Ability aura (child of the hull root) + Vesper link beam (world node) start
	# hidden and are driven per-frame from sim state so they cost nothing when idle.
	var aura := MeshInstance3D.new()
	var aura_mesh := SphereMesh.new()
	aura_mesh.radius = 1.0
	aura_mesh.height = 2.0
	var aura_mat := StandardMaterial3D.new()
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.albedo_color = Color(1, 1, 1, 0.0)
	aura_mat.emission_enabled = true
	aura_mat.emission = Color(1, 1, 1)
	aura_mat.emission_energy_multiplier = 1.4
	aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	aura.mesh = aura_mesh
	aura.material_override = aura_mat
	aura.visible = false
	aura.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(aura)
	var beam := MeshInstance3D.new()
	var beam_mesh := CylinderMesh.new()
	beam_mesh.top_radius = 0.13
	beam_mesh.bottom_radius = 0.13
	beam_mesh.height = 1.0
	var beam_mat := StandardMaterial3D.new()
	beam_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beam_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	beam_mat.albedo_color = Color(0.45, 1.0, 0.6, 0.45)
	beam_mat.emission_enabled = true
	beam_mat.emission = Color(0.45, 1.0, 0.6)
	beam.mesh = beam_mesh
	beam.material_override = beam_mat
	beam.visible = false
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(beam)
	_views[uid] = {"root": root, "top": top, "hp_root": hp_root, "hp_bar": hp_bar, "hp_fill": hp_fill, "dist_label": dist_label, "name_label": name_label, "team": team, "model": null, "fly": fly, "cam_dist": cam_dist, "aura": aura, "aura_mat": aura_mat, "beam": beam, "beam_mat": beam_mat}
	var path := DroneCatalog.request(drone_id, "enemy" if team == 1 else "player", GameState.graphics_tier)
	if path != "":
		_pending.append({"path": path, "uid": uid, "drone_id": drone_id, "role_scale": role_scale})
	for i in weapons.size():
		var weapon_id := String(weapons[i].id)
		var wpath := DroneCatalog.request(weapon_id, "player", GameState.graphics_tier)
		if wpath != "":
			_pending.append({"path": wpath, "uid": uid, "weapon_id": weapon_id, "drone_id": drone_id, "side": -1 if i == 0 else 1})

func _get_outline_material() -> ShaderMaterial:
	if _outline_material == null:
		var sh := Shader.new()
		sh.code = OUTLINE_SHADER
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = sh
	return _outline_material

func _add_outlines(model: Node3D) -> void:
	var mat := _get_outline_material()
	for node in model.find_children("*", "MeshInstance3D", true, false):
		var src := node as MeshInstance3D
		if src.mesh == null:
			continue
		var outline := MeshInstance3D.new()
		outline.mesh = src.mesh
		outline.material_override = mat
		outline.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		src.add_child(outline)

func _in_crosshair(world_pos: Vector3) -> bool:
	if not _camera.is_position_in_frustum(world_pos):
		return false
	var vp: Vector2 = _camera.get_viewport().size
	var screen := _camera.unproject_position(world_pos)
	return screen.distance_to(vp * 0.5) < vp.y * 0.07

func _process(delta: float) -> void:
	if _paused:
		return
	_elapsed += delta
	if _scoreboard_open and _elapsed >= _sb_next:
		_sb_next = _elapsed + 0.25
		_refresh_scoreboard()
	_load_pending()
	if _chain_left > 0.0:
		_chain_left -= delta
		if _chain_left <= 0.0:
			_chain = 0
	if _phase == "countdown":
		_count_t += delta
		var stage := 0
		for i in COUNT_ONSETS.size():
			if _count_t >= COUNT_ONSETS[i]:
				stage = i + 1
		if stage != _count_stage:
			_count_stage = stage
			_count_text = "START" if stage == 4 else str(4 - stage)
			_count_pop = 1.35
			create_tween().tween_property(self, "_count_pop", 1.0, 0.3).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_count_badge.queue_redraw()
		if _count_t >= COUNT_ONSETS[3] + COUNT_TAIL:
			_phase = "live"
			_count_badge.visible = false
			_set_hud_visible(true)
			_set_controls_visible(true)
	if _phase == "deathcam":
		_death_t += delta
		var killer: Dictionary = _sim.unit(_killer_uid)
		if killer.is_empty() or not killer.alive:
			_deathcam_fallback()
		else:
			_update_kill_card(killer)
		var lock_left: float = RESPAWN_LOCK - _death_t
		if lock_left > 0.0:
			_respawn_button.disabled = true
			_respawn_button.text = "RESPAWN IN %d" % int(ceil(lock_left))
		else:
			_respawn_button.disabled = false
			_respawn_button.text = "RESPAWN"
	if _phase == "live" or _phase == "spectate" or _phase == "deathcam":
		var input := {}
		if _phase == "live":
			var move := _move_input()
			# Lateral input flies the drone through a coordinated turn, not a strafe.
			_cam_yaw -= move.x * TURN_RATE * delta
			var aim_weight := 1.0 - exp(-AIM_LAG * delta)
			_aim_yaw = lerpf(_aim_yaw, _cam_yaw, aim_weight)
			_aim_pitch = lerpf(_aim_pitch, _cam_pitch, aim_weight)
			# Resolve the world point under the crosshair so both muzzles converge on it.
			var aim_point := Vector3.ZERO
			var has_aim := false
			if _active_uid != -1:
				var center: Vector2 = _camera.get_viewport().size * 0.5
				aim_point = _sim.aim_point(_camera.project_ray_origin(center), _camera.project_ray_normal(center), _active_uid, 160.0)
				if _active_unit_is_sniper():
					aim_point = _sim.assist_aim(_active_uid, aim_point, 1.0)
				has_aim = true
			input = {
				"yaw": _aim_yaw, "pitch": _aim_pitch,
				"move": Vector2(0.0, move.y),
				"ability": _ability_requested,
				"reload": _reload_requested,
				"reload_left": _reload_left_requested,
				"reload_right": _reload_right_requested,
				"fire": _fire_held,
				"fire_left": Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or _fire_held_left,
				"fire_right": Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or _fire_held_right,
			}
			if has_aim:
				input["aim_point"] = aim_point
			_ability_requested = false
			_reload_requested = false
			_reload_left_requested = false
			_reload_right_requested = false
		_sim.tick(delta, input)
		if _phase == "live" and _active_uid != -1 and _sim.carrier == _active_uid:
			_hold_acc += delta
			if _hold_acc >= 1.0:
				var whole := floorf(_hold_acc)
				_hold_acc -= whole
				GameState.add_task_progress("hold", whole)
		_consume_events()
		_check_player_death()
		_update_operators(delta)
		if _phase == "spectate" and not _sim.unit(_spectate_uid).get("alive", false):
			_spectate_switch()
		if _sim.over and not _finished:
			_begin_end()
	if _phase == "over" and not _finished:
		_over_delay -= delta
		if _over_delay <= 0.0:
			_show_end()
	_update_views(delta)
	_update_hub_device(delta)
	_update_camera(delta)
	_update_hud(delta)
	_update_mouse_mode()

func _update_mouse_mode() -> void:
	var want := _phase == "live" and not _paused and not _touch_mode()
	if want == _cursor_captured:
		return
	_cursor_captured = want
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if want else Input.MOUSE_MODE_VISIBLE

func _set_paused(on: bool) -> void:
	# The 3..2..1 countdown is locked: Esc/HUD must not open the pause menu before
	# the match goes live.
	if _phase != "live" and _phase != "spectate" and _phase != "deathcam":
		return
	if on:
		_set_scoreboard(false)
	_paused = on
	_pause_overlay.visible = on
	_aim_pointer.visible = not on and _phase == "live"
	if _target_reticle != null:
		_target_reticle.visible = false
	if on:
		_controls_panel.refresh()
		_stick_vec = Vector2.ZERO
		_stick_knob = Vector2.ZERO
		_joystick.queue_redraw()
	_update_mouse_mode()

func _on_controls_changed() -> void:
	_aim_pointer.queue_redraw()
	_layout_controls()
	_set_controls_visible(_phase == "live" or _phase == "countdown")
	_update_mouse_mode()

func _toggle_scoreboard() -> void:
	_set_scoreboard(not _scoreboard_open)

func _set_scoreboard(on: bool) -> void:
	if _scoreboard_overlay == null:
		return
	var allowed := _phase == "live" or _phase == "spectate" or _phase == "deathcam"
	_scoreboard_open = on and allowed
	_scoreboard_overlay.visible = _scoreboard_open
	if _scoreboard_open:
		_sb_next = _elapsed + 0.25
		_refresh_scoreboard()

func _on_timer_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_toggle_scoreboard()
	elif event is InputEventScreenTouch and event.pressed:
		_toggle_scoreboard()

func _refresh_scoreboard() -> void:
	if _scoreboard_box == null:
		return
	for c in _scoreboard_box.get_children():
		c.queue_free()
	_scoreboard_box.add_child(_team_table(0))
	_scoreboard_box.add_child(_team_table(1))

func _scoreboard_rows(team: int) -> Array:
	var rows: Array = []
	var player_row := {}
	for u in _sim.units:
		if int(u.team) != team:
			continue
		if bool(u.is_player):
			if player_row.is_empty():
				player_row = {"name": String(GameState.pilot_name), "dmg": 0.0, "k": 0, "a": 0, "you": true, "alive": false}
			player_row.dmg = float(player_row.dmg) + float(u.damage_dealt)
			player_row.k = int(player_row.k) + int(u.kills)
			player_row.a = int(player_row.a) + int(u.assists)
			player_row.alive = bool(player_row.alive) or bool(u.alive)
		else:
			var nm := String(_bot_names.get(int(u.uid), _unit_display(String(u.drone_id))))
			rows.append({"name": nm, "dmg": float(u.damage_dealt), "k": int(u.kills), "a": int(u.assists), "you": false, "alive": bool(u.alive)})
	if not player_row.is_empty():
		rows.push_front(player_row)
	rows.sort_custom(func(x, y): return float(x.dmg) > float(y.dmg))
	return rows

func _team_table(team: int) -> Control:
	var col: Color = TEAM_COLOR[team]
	var rows: Array = _scoreboard_rows(team)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.045, 0.075, 0.12, 0.95)
	sb.border_color = Color(col, 0.75)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(16)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 16
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 16
	sb.content_margin_bottom = 18
	panel.add_theme_stylebox_override("panel", sb)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(vb)
	# Team header bar, tinted with the team color.
	var head := PanelContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hs := StyleBoxFlat.new()
	hs.bg_color = Color(col.r, col.g, col.b, 0.18)
	hs.set_corner_radius_all(10)
	hs.content_margin_left = 14
	hs.content_margin_right = 14
	hs.content_margin_top = 8
	hs.content_margin_bottom = 8
	head.add_theme_stylebox_override("panel", hs)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(hb)
	hb.add_child(_sb_label("BLUE" if team == 0 else "RED", 26, col, HORIZONTAL_ALIGNMENT_LEFT, "Rajdhani-Bold.ttf", 0, true))
	var team_kills := 0
	for r in rows:
		team_kills += int(r.k)
	hb.add_child(_sb_label("%d KILLS" % team_kills, 18, INK, HORIZONTAL_ALIGNMENT_RIGHT, "Rajdhani-Bold.ttf", 0, false, true))
	vb.add_child(head)
	# Column header.
	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	hdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hdr.add_child(_sb_label("PLAYER", 14, Color(MUTED, 0.8), HORIZONTAL_ALIGNMENT_LEFT, "Rajdhani-Bold.ttf", 0, true))
	hdr.add_child(_sb_label("DMG", 14, Color(MUTED, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, "Rajdhani-Bold.ttf", 100))
	hdr.add_child(_sb_label("KILL", 14, Color(MUTED, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, "Rajdhani-Bold.ttf", 72))
	hdr.add_child(_sb_label("AST", 14, Color(MUTED, 0.8), HORIZONTAL_ALIGNMENT_RIGHT, "Rajdhani-Bold.ttf", 72))
	vb.add_child(hdr)
	vb.add_child(_divider())
	for r in rows:
		vb.add_child(_sb_data_row(r, col))
	return panel

func _sb_data_row(r: Dictionary, col: Color) -> Control:
	var is_you := bool(r.you)
	var alive := bool(r.alive)
	var name_col := INK if is_you else (Color(MUTED, 0.5) if not alive else Color(0.83, 0.89, 0.97))
	var val_col := Color(0.92, 0.96, 1.0) if is_you else (Color(MUTED, 0.5) if not alive else Color(0.78, 0.85, 0.95))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_sb_name_block(String(r.name), name_col, is_you))
	hb.add_child(_sb_label(str(int(round(float(r.dmg)))), 20, val_col, HORIZONTAL_ALIGNMENT_RIGHT, "Rajdhani-Bold.ttf", 100, false, true))
	hb.add_child(_sb_label(str(int(r.k)), 20, val_col, HORIZONTAL_ALIGNMENT_RIGHT, "Rajdhani-Bold.ttf", 72, false, true))
	hb.add_child(_sb_label(str(int(r.a)), 20, val_col, HORIZONTAL_ALIGNMENT_RIGHT, "Rajdhani-Bold.ttf", 72, false, true))
	if is_you:
		var wrap := PanelContainer.new()
		var ws := StyleBoxFlat.new()
		ws.bg_color = Color(col.r, col.g, col.b, 0.16)
		ws.set_corner_radius_all(8)
		ws.content_margin_top = 4
		ws.content_margin_bottom = 4
		wrap.add_theme_stylebox_override("panel", ws)
		wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(hb)
		return wrap
	return hb

func _sb_name_block(nm: String, color: Color, is_you: bool) -> Control:
	if not is_you:
		return _sb_label(nm, 20, color, HORIZONTAL_ALIGNMENT_LEFT, "Rajdhani-SemiBold.ttf", 0, true, true)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(_sb_you_chip())
	hb.add_child(_sb_label(nm, 20, color, HORIZONTAL_ALIGNMENT_LEFT, "Rajdhani-Bold.ttf", 0, true, true))
	return hb

func _sb_you_chip() -> Control:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = Color(0.98, 0.80, 0.32, 0.95)
	s.set_corner_radius_all(5)
	s.content_margin_left = 7
	s.content_margin_right = 7
	s.content_margin_top = 1
	s.content_margin_bottom = 1
	p.add_theme_stylebox_override("panel", s)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(_sb_label("YOU", 13, Color(0.12, 0.08, 0.02), HORIZONTAL_ALIGNMENT_CENTER, "Rajdhani-Bold.ttf"))
	return p

func _sb_label(text: String, size: int, color: Color, align: int, font: String, minw: float = 0.0, expand: bool = false, outline: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_override("font", _font(font))
	if outline:
		l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.85))
		l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = align
	if minw > 0.0:
		l.custom_minimum_size = Vector2(minw, 0)
	if expand:
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

func _move_input() -> Vector2:
	var move := Vector2.ZERO
	if Input.is_physical_key_pressed(KEY_W) or Input.is_physical_key_pressed(KEY_UP):
		move.y += 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_physical_key_pressed(KEY_DOWN):
		move.y -= 1.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT):
		move.x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT):
		move.x += 1.0
	var joy := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), -Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
	if joy.length() > 0.25:
		move += joy
	move += _stick_vec
	return move.limit_length(1.0)

func _load_pending() -> void:
	for i in range(_pending.size() - 1, -1, -1):
		var job: Dictionary = _pending[i]
		var status := ResourceLoader.load_threaded_get_status(job.path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_pending.remove_at(i)
		var packed: PackedScene = null
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			packed = DroneCatalog.take(job.path)
		elif ResourceLoader.exists(job.path):
			# Already taken by another view (shared weapon/hull path): reuse the cache.
			packed = load(job.path) as PackedScene
		if packed == null or not _views.has(job.uid):
			continue
		var view: Dictionary = _views[job.uid]
		if job.has("weapon_id"):
			if view.model == null:
				_pending.append(job)
				continue
			# The hull model is yawed PI (glb nose +Z vs sim -Z), mirroring socket world
			# sides; mount sim-left on the authored right socket so screen-left = input-left.
			var socket_name := "WeaponRight" if int(job.side) < 0 else "WeaponLeft"
			var socket: Marker3D = view.model.get_node(socket_name)
			var weapon_node := DroneCatalog.rig_weapon(packed, job.weapon_id, -int(job.side), absf(socket.position.x), String(job.get("drone_id", "")))
			socket.add_child(weapon_node)
			for part in weapon_node.find_children("*", "MeshInstance3D", true, false):
				(part as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			# Cache the muzzle tip in socket-local space so the reload tilt carries it.
			var bounds := DroneCatalog.mesh_bounds(weapon_node, view.model.transform * socket.transform)
			if bounds.size != Vector3.ZERO:
				var side := 0 if int(job.side) < 0 else 1
				var m_root := Vector3(bounds.get_center().x, bounds.get_center().y, bounds.position.z)
				var muzzles: Dictionary = view.get("muzzles", {})
				muzzles[side] = (view.model.transform * socket.transform).affine_inverse() * m_root
				view.muzzles = muzzles
				var sockets: Dictionary = view.get("sockets", {})
				sockets[side] = socket
				view.sockets = sockets
				# Cache the socket's authored transform so the reload tilt can pitch
				# about the hull's own X axis regardless of the socket's baked yaw.
				var bases: Dictionary = view.get("tilt_base", {})
				bases[side] = socket.transform
				view.tilt_base = bases
				# Sign chosen from the muzzle's model-space forward so the pitch lifts
				# the tip on every rig (the pre-multiplied hull-X rotation is frame-fixed).
				var signs: Dictionary = view.get("tilt_sign", {})
				signs[side] = -1.0 if (m_root.z - socket.position.z) < 0.0 else 1.0
				view.tilt_sign = signs
		else:
			var model := DroneCatalog.rig(packed, job.drone_id, float(job.role_scale), Vector3.ZERO, 0.0)
			# glb noses point +Z; sim forward is -Z, so face the model away from the chase cam.
			model.rotation.y += PI
			view.root.add_child(model)
			view.model = model
			if view.get("hp_root") != null:
				_add_outlines(model)

func _consume_events() -> void:
	for event in _sim.events:
		match String(event.kind):
			"shot":
				var origin: Vector3 = event.get("origin", Vector3.ZERO)
				var from_player := int(event.from) == _active_uid
				if _fx_gate(origin, from_player):
					_tracer(event)
				if _audio_gate(origin, from_player):
					_shot_sound(event)
				if from_player:
					_check_too_far(event)
			"ability":
				var ab_uid := int(event.uid)
				var ab_unit: Dictionary = _sim.unit(ab_uid)
				if not ab_unit.is_empty():
					var ab_pos: Vector3 = ab_unit.pos
					var ab_mine := ab_uid == _active_uid
					if _audio_gate(ab_pos, ab_mine):
						_ability_sound(String(event.ability), ab_pos)
					if _fx_gate(ab_pos, ab_mine):
						_ability_burst(ab_unit, String(event.ability), ab_pos)
					if String(event.ability) == "phantom":
						_set_cloak(ab_uid, true)
			"ability_end":
				if String(event.ability) == "phantom":
					var sp_unit: Dictionary = _sim.unit(int(event.uid))
					if not sp_unit.is_empty():
						var sp_pos: Vector3 = sp_unit.pos
						var sp_mine := int(event.uid) == _active_uid
						if _audio_gate(sp_pos, sp_mine):
							_play_at(SNAPPED_STREAM, sp_pos, -3.0, randf_range(0.96, 1.04))
						if _fx_gate(sp_pos, sp_mine):
							_cloak_fx(sp_pos, VIOLET, 0.8)
						_set_cloak(int(event.uid), false)
			"hit":
				_hit_feedback(event)
			"kill":
				_kill_flash(event)
				if int(event.uid) == _active_uid:
					_killer_uid = int(event.by)
				if int(event.by) == _active_uid:
					_player_kills += 1
					GameState.add_task_progress("kill", 1.0)
					_chain += 1
					_chain_left = 4.0
					match _chain:
						1:
							_say("kill")
						2:
							_say("double_down")
						3:
							_say("triple_down")
						_:
							_say("monster")
			"hub_captured":
				var team := int(event.team)
				var cu: Dictionary = _sim.unit(int(event.uid))
				if bool(cu.get("is_player", false)):
					GameState.add_task_progress("capture", 1.0)
					_show_banner("HUB CAPTURED", CYAN)
					_say("hub_captured")
				elif team == 1:
					_show_banner("HUB LOST", RED)
					_say("hub_lost")
			"hub_drop":
				_show_banner("HUB DROPPED", ORANGE)
				_say("hub_lost")
			"hub_spawn":
				_show_banner("HUB ONLINE", CYAN)
	_sim.events.clear()

func _check_too_far(event: Dictionary) -> void:
	if _reticle_uid == -1:
		return
	var pu: Dictionary = _sim.player_unit()
	var target: Dictionary = _sim.unit(_reticle_uid)
	if pu.is_empty() or target.is_empty():
		return
	var side := clampi(int(event.get("side", 0)), 0, pu.weapons.size() - 1)
	var range_m: float = float(pu.weapons[side].range_m)
	if pu.pos.distance_to(target.pos) > range_m:
		_too_far_uid = _reticle_uid
		_too_far_until = _elapsed + 0.45

func _hit_feedback(event: Dictionary) -> void:
	var crit := bool(event.crit)
	if int(event.from) != _active_uid:
		return
	Input.vibrate_handheld(45 if crit else 25, 0.9 if crit else 0.55)
	var uid := int(event.uid)
	var u: Dictionary = _sim.unit(uid)
	if u.is_empty() or int(u.team) != 1:
		return
	GameState.add_task_progress("damage", float(event.amount))
	if _views.has(uid):
		_views[uid].hp_show_until = _elapsed + 3.0
	if _fx_gate(u.pos, true):
		_damage_number(u, float(event.amount), crit)

func _damage_number(u: Dictionary, amount: float, crit: bool) -> void:
	var cap: int = [5, 10, 18][clampi(GameState.graphics_tier, 0, 2)]
	if _damage_numbers_busy >= cap:
		return
	_damage_numbers_busy += 1
	var label := Label3D.new()
	label.text = str(roundi(amount))
	label.font_size = 44
	label.pixel_size = 0.007
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.outline_size = 7
	label.outline_modulate = Color(0, 0, 0, 0.9)
	label.modulate = Color(1, 0.32, 0.08, 1) if crit else Color(1, 1, 1, 1)
	var pu: Dictionary = _sim.player_unit()
	var dist: float = u.pos.distance_to(pu.pos) if not pu.is_empty() else 10.0
	var base: float = clampf(dist * 0.117, 0.8, 12.0) * (1.3 if crit else 1.0)
	label.scale = Vector3.ONE * base * 1.25
	var right: Vector3 = _camera.global_transform.basis.x
	var up: Vector3 = _camera.global_transform.basis.y
	var ang := randf_range(0.0, TAU)
	var r := randf_range(0.7, 1.35)
	label.position = u.pos + right * (cos(ang) * r) + up * (sin(ang) * r * 0.5) + Vector3(0, randf_range(0.1, 0.5), 0)
	add_child(label)
	label.add_to_group("damage_numbers")
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position", label.position + Vector3(0, 1.1, 0), 1.2).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "scale", Vector3.ONE * base, 0.15)
	tween.tween_property(label, "modulate:a", 0.0, 0.7).set_delay(0.8)
	tween.chain().tween_callback(label.queue_free)
	tween.tween_callback(_release_damage_number)

func _check_player_death() -> void:
	if _phase != "live" or _active_uid == -1:
		return
	var u: Dictionary = _sim.unit(_active_uid)
	if u.alive:
		return
	_player_deaths += 1
	_active_uid = -1
	_set_controls_visible(false)
	if _reserves.is_empty():
		var allies: Array = []
		for unit in _sim.units:
			if int(unit.team) == 0 and unit.alive:
				allies.append(int(unit.uid))
		if allies.is_empty():
			return
		_phase = "spectate"
		_spectate_uid = allies[0]
		_spectate_wrap.visible = true
		_show_banner("ALL DRONES DESTROYED · SPECTATING", MUTED)
		return
	var foe: Dictionary = _sim.unit(_killer_uid)
	if foe.is_empty() or not foe.alive or int(foe.team) != 1:
		foe = {}
		for unit in _sim.units:
			if int(unit.team) == 1 and unit.alive:
				foe = unit
				break
	if foe.is_empty():
		_open_deploy("DRONE DESTROYED · CHOOSE ANOTHER")
		return
	_killer_uid = int(foe.uid)
	_phase = "deathcam"
	_death_t = 0.0
	_respawn_button.disabled = true
	_respawn_button.text = "RESPAWN IN %d" % int(RESPAWN_LOCK)
	_update_kill_card(foe)
	_death_wrap.visible = true
	_spectate_wrap.visible = false

func _deathcam_fallback() -> void:
	for unit in _sim.units:
		if int(unit.team) == 1 and unit.alive:
			_killer_uid = int(unit.uid)
			_update_kill_card(unit)
			return
	_death_wrap.visible = false
	var allies: Array = []
	for unit in _sim.units:
		if int(unit.team) == 0 and unit.alive:
			allies.append(int(unit.uid))
	if allies.is_empty():
		_open_deploy("DRONE DESTROYED · CHOOSE ANOTHER")
		return
	_phase = "spectate"
	_spectate_uid = allies[0]
	_spectate_wrap.visible = true

func _enemy_name(uid: int) -> String:
	if not _enemy_names.has(uid):
		_enemy_names[uid] = "%s-%d" % [ENEMY_CALLSIGNS[uid % ENEMY_CALLSIGNS.size()], 10 + (uid * 37) % 80]
	return String(_enemy_names[uid])

func _update_kill_card(u: Dictionary) -> void:
	_kill_name.text = _enemy_name(int(u.uid))
	_kill_kills.text = "KILLS  %d" % int(u.kills)
	var frac: float = clampf(float(u.hp) / float(u.max_hp), 0.0, 1.0)
	_kill_hp.text = "%d / %d" % [int(u.hp), int(u.max_hp)]
	_kill_hp_fill.bg_color = RED.lerp(Color(0.95, 0.6, 0.3), 1.0 - frac)
	_kill_hp_bar.value = frac * 100.0

func _spectate_switch() -> void:
	var allies: Array = []
	for unit in _sim.units:
		if int(unit.team) == 0 and unit.alive:
			allies.append(int(unit.uid))
	if allies.is_empty():
		return
	var index := allies.find(_spectate_uid)
	_spectate_uid = allies[(index + 1) % allies.size()]

func _on_respawn() -> void:
	_open_deploy("DRONE DESTROYED · CHOOSE ANOTHER")

func _update_ability_visual(unit: Dictionary, view: Dictionary) -> void:
	if view.get("aura") == null:
		return
	var aura: MeshInstance3D = view.aura
	var amat: StandardMaterial3D = view.aura_mat
	var id := String(unit.ability_id)
	var left := float(unit.ability_left)
	var armed := bool(unit.get("deadeye_ready", false))
	var pulse := 0.5 + 0.5 * sin(_elapsed * 9.0)
	var scale_base := float(view.top) * 0.62
	var col := Color(1, 1, 1, 0.0)
	var on := false
	if id == "vesper" and left > 0.0:
		on = true
		col = Color(GREEN.r, GREEN.g, GREEN.b, 0.14 + 0.08 * pulse)
	elif id == "falcon" and left > 0.0:
		on = true
		col = Color(ORANGE.r, ORANGE.g, ORANGE.b, 0.12 + 0.12 * (0.5 + 0.5 * sin(_elapsed * 20.0)))
	elif id == "falcon" and armed:
		on = true
		col = Color(1.0, 0.9, 0.45, 0.18 + 0.14 * pulse)
	if on:
		aura.visible = true
		aura.scale = Vector3.ONE * scale_base * (1.0 + 0.06 * pulse)
		amat.albedo_color = col
		amat.emission = Color(col.r, col.g, col.b)
	else:
		aura.visible = false
	# Vesper link: a soft green beam stretched between the bonded pair.
	if view.get("beam") == null:
		return
	var beam: MeshInstance3D = view.beam
	var bmat: StandardMaterial3D = view.beam_mat
	var bid := int(unit.get("bond_uid", -1))
	var link_on := id == "vesper" and left > 0.0 and bid != -1
	var ally: Dictionary = {}
	if link_on:
		ally = _sim.unit(bid)
		if ally.is_empty() or not ally.alive:
			link_on = false
	if not link_on:
		beam.visible = false
		return
	var d: Vector3 = ally.pos - unit.pos
	var dist := d.length()
	if dist < 0.01:
		beam.visible = false
		return
	var y := d / dist
	var helper := Vector3(0, 1, 0) if absf(y.z) < 0.9 else Vector3(1, 0, 0)
	var x := y.cross(helper).normalized()
	var z := x.cross(y).normalized()
	beam.visible = true
	beam.transform = Transform3D(Basis(x, y, z), unit.pos.lerp(ally.pos, 0.5))
	beam.scale = Vector3(1.0 + 0.25 * pulse, dist, 1.0 + 0.25 * pulse)
	bmat.albedo_color = Color(GREEN.r, GREEN.g, GREEN.b, 0.35 + 0.2 * pulse)

func _update_views(delta: float) -> void:
	var pu: Dictionary = _sim.player_unit()
	_enemy_bar_data.clear()
	for unit in _sim.units:
		var uid := int(unit.uid)
		if not _views.has(uid):
			continue
		var view: Dictionary = _views[uid]
		var root: Node3D = view.root
		if not unit.alive:
			root.visible = false
			if view.hp_root != null:
				view.hp_root.visible = false
			view.fly.stop()
			if view.get("beam") != null:
				(view.beam as Node3D).visible = false
			continue
		root.visible = true
		root.position = unit.pos
		var yaw_rate := wrapf(float(unit.yaw) - float(view.get("last_yaw", unit.yaw)), -PI, PI) / maxf(delta, 0.0001)
		view.last_yaw = unit.yaw
		view.bank = lerpf(float(view.get("bank", 0.0)), clampf(yaw_rate, -3.0, 3.0) / 3.0, 1.0 - exp(-6.0 * delta))
		root.rotation = Vector3(unit.pitch, unit.yaw, float(view.bank) * 0.4)
		# Reloading guns pitch muzzle-up on their side mount, then ease back level.
		var sockets: Dictionary = view.get("sockets", {})
		if not sockets.is_empty():
			var tilts: Dictionary = view.get("tilt", {})
			var bases: Dictionary = view.get("tilt_base", {})
			for side in sockets:
				var reloading: bool = int(side) < unit.weapons.size() and float(unit.weapons[int(side)].reload_left) > 0.0
				var target := RELOAD_TILT if reloading else 0.0
				tilts[side] = lerpf(float(tilts.get(side, 0.0)), target, 1.0 - exp(-10.0 * delta))
				var base: Transform3D = bases[side]
				var angle := RELOAD_TILT * float(view.tilt_sign[side]) * float(tilts[side])
				# Pitch about the hull's own X axis so the muzzle lifts even when the
				# socket carries a baked yaw (Hornet ~90°); the mount stays anchored.
				var socket: Node3D = sockets[side]
				socket.transform = Transform3D(Basis(Vector3(1, 0, 0), angle) * base.basis, base.origin)
			view.tilt = tilts
		view.fly.pitch_scale = clampf(float(unit.speed) / 12.0, 0.7, 1.5)
		_update_ability_visual(unit, view)
		# Callsign floats above the hull only while the drone is targeted: in the
		# crosshair for anyone, or (for enemies) just after the player shot it.
		var nl: Label3D = view.get("name_label")
		if nl != null:
			var targeted: bool = _in_crosshair(unit.pos) \
					or (int(view.team) == 1 and _elapsed < float(view.get("hp_show_until", 0.0)))
			nl.visible = targeted and not pu.is_empty() and bool(pu.alive)
			if nl.visible:
				var nm := String(_bot_names.get(uid, _unit_display(String(unit.drone_id))))
				if nl.text != nm:
					nl.text = nm
		var hp_root: Node3D = view.hp_root
		if hp_root != null:
			hp_root.position = unit.pos + Vector3(0, view.top, 0)
			# Distance tag stays small and pinned above the hull at all times.
			var dl: Label3D = view.dist_label
			if dl != null:
				dl.visible = not pu.is_empty() and bool(pu.alive)
				if dl.visible:
					var meter := roundi(unit.pos.distance_to(pu.pos))
					if int(view.get("dist_meter", -1)) != meter:
						view.dist_meter = meter
						dl.text = "%dm" % meter
			# HP bar reveals only while recently shot by the player or held in the crosshair.
			var show_hp: bool = _elapsed < float(view.get("hp_show_until", 0.0)) or _in_crosshair(unit.pos)
			var hp_bar: Node3D = view.hp_bar
			hp_bar.visible = show_hp
			if show_hp:
				var frac: float = clampf(float(unit.hp) / float(unit.max_hp), 0.0, 1.0)
				var anchor: Vector3 = unit.pos + Vector3(0, view.top + 0.35, 0)
				if _camera.is_position_in_frustum(anchor):
					var dist: float = _camera.global_position.distance_to(unit.pos)
					var w: float = clampf(1000.0 / maxf(dist, 1.0), 36.0, 96.0)
					_enemy_bar_data.append({
						"center": _camera.unproject_position(anchor),
						"w": w,
						"h": maxf(w * 0.11, 4.0),
						"frac": frac,
					})
	_enemy_bars.queue_redraw()
	_update_target_reticle(pu)
	if _sim.carrier != -1 and _views.has(_sim.carrier):
		var carrier: Dictionary = _sim.unit(_sim.carrier)
		# Never overlay the player's own crosshair; only mark other carriers in world space.
		_carrier_mark.visible = carrier.alive and int(_sim.carrier) != _active_uid
		_carrier_mark.position = carrier.pos + Vector3(0, _views[_sim.carrier].top + 0.4, 0)
	else:
		_carrier_mark.visible = false

func _update_hub_device(delta: float) -> void:
	_hub_device.visible = _sim.hub_active and _sim.carrier == -1
	if not _hub_device.visible:
		return
	if GameState.graphics_tier > 0:
		_hub_device.rotation.y += delta * 0.8
	_hub_device.position = _sim.hub_pos

func _node_aabb(node: Node3D, parent_xform: Transform3D) -> AABB:
	var xform := parent_xform * node.transform
	var out := AABB()
	var has := false
	if node is MeshInstance3D and node.mesh != null:
		var box: AABB = node.mesh.get_aabb()
		for c in 8:
			var corner := Vector3(
				box.position.x + (box.size.x if c & 1 else 0.0),
				box.position.y + (box.size.y if c & 2 else 0.0),
				box.position.z + (box.size.z if c & 4 else 0.0))
			var point := AABB(xform * corner, Vector3.ZERO)
			out = out.merge(point) if has else point
			has = true
	for child in node.get_children():
		if child is Node3D:
			var sub := _node_aabb(child, xform)
			if sub.size != Vector3.ZERO or sub.position != Vector3.ZERO:
				out = out.merge(sub) if has else sub
				has = true
	return out

func _focus_unit() -> Dictionary:
	if _phase == "spectate" and _spectate_uid != -1:
		return _sim.unit(_spectate_uid)
	if _phase == "deathcam" and _killer_uid != -1:
		return _sim.unit(_killer_uid)
	if _active_uid != -1:
		return _sim.unit(_active_uid)
	return {}

func _update_camera(delta: float) -> void:
	var weight := 1.0 - exp(-CAM_LAG * delta)
	if _phase == "deploy":
		var angle := _elapsed * 0.12
		var target := Vector3(sin(angle) * 135.0, 105.0, cos(angle) * 135.0)
		_cam_pos = _cam_pos.lerp(target, weight)
		_camera.position = _cam_pos
		_camera.look_at(Vector3(0, 2, 0), Vector3.UP)
		return
	var u := _focus_unit()
	if u.is_empty():
		return
	var uid := int(u.get("uid", -1))
	var dist: float = float(_views[uid].get("cam_dist", CAM_DIST)) if _views.has(uid) else CAM_DIST
	var forward := Vector3(0, 0, -1).rotated(Vector3.RIGHT, u.pitch).rotated(Vector3.UP, u.yaw)
	var lift := Vector3(0, dist * 0.18, 0)
	var target: Vector3 = u.pos - forward * dist + lift
	_cam_pos = _cam_pos.lerp(target, weight)
	_camera.position = _cam_pos
	_camera.look_at(u.pos + forward * dist * 0.8 + lift, Vector3.UP)
	if _views.has(uid):
		_camera.rotation.z = float(_views[uid].get("bank", 0.0)) * 0.08

func _update_hud(delta: float) -> void:
	var remaining: float = maxf(0.0, MatchSim.MATCH_DURATION - _sim.time)
	var seconds := int(remaining)
	var timer_text := "%02d:%02d" % [int(seconds / 60.0), seconds % 60]
	if _timer_label.text != timer_text:
		_timer_label.text = timer_text
	var you_text := str(int(_sim.scores[0]))
	if _you_score_label.text != you_text:
		_you_score_label.text = you_text
	var enemy_text := str(int(_sim.scores[1]))
	if _enemy_score_label.text != enemy_text:
		_enemy_score_label.text = enemy_text
	_refresh_score_icons()
	var channeling: bool = _sim.hub_active and _sim.carrier == -1 and (_sim.capture_progress > 0.0 or _sim.contested)
	_capture_wrap.visible = channeling
	if channeling:
		var cap_team := 0
		if _sim.capturing != -1:
			cap_team = int(_sim.unit(_sim.capturing).get("team", 0))
		var fill_col: Color = TEAM_COLOR[cap_team]
		_capture_fill.bg_color = fill_col
		if _sim.contested:
			_capture_label.text = "CONTESTED · CLEAR THE RING"
			_capture_label.add_theme_color_override("font_color", ORANGE)
		else:
			_capture_label.text = "ENEMY CAPTURING HUB" if cap_team == 1 else "CAPTURING HUB"
			_capture_label.add_theme_color_override("font_color", fill_col)
		_capture_bar.value = _sim.capture_progress / MatchSim.CAPTURE_TIME * 100.0
	if _banner_left > 0.0:
		_banner_left -= delta
		_banner.modulate.a = clampf(_banner_left / 0.5, 0.0, 1.0)
		if _banner_left <= 0.0:
			_banner.visible = false
	if _elapsed >= _minimap_next:
		_minimap_next = _elapsed + (0.2 if GameState.graphics_tier == 0 else 0.12)
		_minimap.queue_redraw()
	_aim_pointer.visible = _phase == "live" and not _paused
	if _phase == "live" and _active_uid != -1:
		var u: Dictionary = _sim.unit(_active_uid)
		var status_text := String(u.drone_id).to_upper()
		if _status_name.text != status_text:
			_status_name.text = status_text
		var frac := clampf(float(u.hp) / float(u.max_hp), 0.0, 1.0)
		_hp_flash = maxf(0.0, _hp_flash - delta * 2.5)
		if frac < _hp_prev - 0.001:
			_hp_flash = 1.0
		_hp_prev = frac
		_hp_shield = clampf(float(u.shield) / float(u.max_hp), 0.0, 1.0)
		_hp_value = int(u.hp)
		_hp_max_value = int(u.max_hp)
		var hp_text := "HP %d / %d" % [_hp_value, _hp_max_value]
		if _hp_count.text != hp_text:
			_hp_count.text = hp_text
		var shield_segs := int(ceil(_hp_shield * float(_hp_segs)))
		var total_segs := _hp_segs + shield_segs
		for i in _seg_pop.size():
			_seg_pop[i] = maxf(0.0, _seg_pop[i] - delta * 6.0)
		for i in total_segs:
			var fill: float
			if i < _hp_segs:
				fill = clampf(frac * float(_hp_segs) - float(i), 0.0, 1.0)
			else:
				fill = clampf(_hp_shield * float(_hp_segs) - float(i - _hp_segs), 0.0, 1.0)
			if i < _seg_fill_prev.size() and fill < _seg_fill_prev[i] - 0.001:
				_seg_pop[i] = 1.0
			_seg_fill_prev[i] = fill
		if _elapsed >= _hud_next:
			_hud_next = _elapsed + 0.08
			_hp_bar.queue_redraw()
		var cd_total := maxf(float(u.ability_cooldown), 0.001)
		if float(u.ability_left) > 0.0:
			_ability_button.disabled = true
			_ability_frac = 0.0
			_ability_timer_label.visible = true
			_ability_timer_label.add_theme_font_size_override("font_size", int(maxf(_ability_button.size.x, 40.0) * 0.34))
			_ability_timer_label.text = str(int(ceilf(float(u.ability_left))))
		elif float(u.ability_cd_left) > 0.0:
			_ability_button.disabled = true
			_ability_frac = clampf(float(u.ability_cd_left) / cd_total, 0.0, 1.0)
			_ability_timer_label.visible = false
		else:
			_ability_button.disabled = false
			_ability_frac = 0.0
			_ability_timer_label.visible = false
		_ability_ring.queue_redraw()
		_ability_button.self_modulate = Color(1, 1, 1, 1) if not _ability_button.disabled else Color(0.6, 0.6, 0.62, 0.85)
		if not _touch_mode():
			_ability_button.pivot_offset = _ability_button.size * 0.5
			var k := 0.8 if _ability_button.disabled else 1.0
			_ability_button.scale = Vector2(k, k)
			_ability_button.modulate = Color(1, 1, 1, 0.55 if _ability_button.disabled else 1.0)
		var can_reload := false
		for w in u.weapons:
			if int(w.ammo) < int(w.mag) and float(w.reload_left) <= 0.0:
				can_reload = true
		_reload_button.disabled = not can_reload
		_reload_button.self_modulate = Color(1, 1, 1, 1) if can_reload else Color(0.55, 0.55, 0.6, 0.8)
		_update_ammo_side(u, 0, _ammo_left, _ammo_left_label, _ammo_left_total, _reload_left_icon, delta)
		_update_ammo_side(u, 1, _ammo_right, _ammo_right_label, _ammo_right_total, _reload_right_icon, delta)
		if _touch_mode():
			_update_fire_reload_timers(u)
	if _phase == "spectate" and _spectate_uid != -1:
		var u: Dictionary = _sim.unit(_spectate_uid)
		_spectate_label.text = "SPECTATING · %s" % String(u.drone_id).to_upper()

func _show_banner(text: String, color: Color) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", color)
	_banner.visible = true
	_banner.modulate.a = 1.0
	_banner_left = 2.6

func _muzzle_world(uid: int, side: int, u: Dictionary) -> Vector3:
	if _views.has(uid):
		var view: Dictionary = _views[uid]
		var muzzles: Dictionary = view.get("muzzles", {})
		var sockets: Dictionary = view.get("sockets", {})
		if muzzles.has(side) and sockets.has(side) and view.model != null:
			var xf: Transform3D = (view.root as Node3D).global_transform * view.model.transform * (sockets[side] as Node3D).transform
			return xf * muzzles[side]
	var forward := Vector3(0, 0, -1).rotated(Vector3.RIGHT, float(u.pitch)).rotated(Vector3.UP, float(u.yaw))
	var right := Vector3(1, 0, 0).rotated(Vector3.UP, float(u.yaw))
	return u.pos + right * ((-0.45 if side == 0 else 0.45) * float(u.radius)) + forward * (0.6 * float(u.radius))

func _tracer(event: Dictionary) -> void:
	var from: Dictionary = _sim.unit(int(event.from))
	if from.is_empty():
		return
	var ends: Array = event.get("ends", [])
	if ends.is_empty():
		return
	var weapon := String(event.get("weapon", ""))
	var shotgun := weapon.begins_with("breaker")
	var sniper := weapon.begins_with("apex") or weapon.begins_with("lynx")
	var rifle := weapon.begins_with("striker")
	var origin := _muzzle_world(int(event.from), int(event.get("side", 0)), from)
	# Nudge the flash past and above the barrel tip so the chase cam sees it past the gun body.
	var barrel := (Vector3(ends[0]) - origin).normalized()
	_muzzle_flash(origin + barrel * 0.3 + Vector3(0, 0.1, 0), shotgun, barrel)
	if sniper:
		# Big-bore rounds cross the range near-instantly as a short bright tracer.
		var beam_col := Color(1.0, 0.86, 0.5) if weapon.begins_with("apex") else Color(0.6, 0.9, 1.0)
		_sniper_tracer(origin, Vector3(ends[0]), barrel, beam_col)
	elif rifle:
		# A rifle round flies as a fast tracer; the impact lands when it arrives.
		_rifle_bullet(origin, Vector3(ends[0]), barrel)
	elif shotgun:
		for end in ends:
			var dir := (Vector3(end) - origin).normalized()
			_pellet_tracer(origin, Vector3(end), dir)
			_impact(end, true, dir)
	else:
		_impact(ends[0], false, barrel)

func _muzzle_flash(at: Vector3, shotgun: bool, dir: Vector3) -> void:
	var col := Color(1.0, 0.82, 0.34) if not shotgun else Color(1.0, 0.58, 0.2)
	_flash_sprite(at, 0.44 if shotgun else 0.5, col, 0.085)
	_spark_burst(at, dir, shotgun, false)
	_smoke_puff(at, dir * 0.4 + Vector3(0, 0.35, 0), shotgun)

func _impact(at: Vector3, shotgun: bool, incoming: Vector3) -> void:
	_flash_sprite(at, 0.18 if shotgun else 0.24, Color(1.0, 0.72, 0.14), 0.1)
	_spark_burst(at, -incoming, shotgun, true)
	_smoke_puff(at, Vector3(0, 0.6, 0) - incoming * 0.2, shotgun)

# A camera-facing additive flare quad. Replaces the old expanding translucent
# sphere, which read as a cartoon "circle". Billboarded through the material so
# it stays correct on the Compatibility (ANGLE) renderer on weak Intel GPUs.
func _flash_sprite(at: Vector3, size: float, col: Color, life: float) -> void:
	if not _take_fx_slot():
		return
	if _flare_tex == null:
		_flare_tex = _build_flare_texture()
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.billboard_keep_scale = true
	mat.albedo_texture = _flare_tex
	mat.albedo_color = Color(col.r, col.g, col.b, 1.0)
	var quad := QuadMesh.new()
	quad.size = Vector2(size, size)
	var mi := MeshInstance3D.new()
	mi.mesh = quad
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	mi.scale = Vector3.ONE * 0.5
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(mi, "scale", Vector3.ONE * 1.2, life).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(mat, "albedo_color:a", 0.0, life)
	tween.chain().tween_callback(func() -> void: _finish_fx(mi))

# Procedural star-flare sprite (soft core + four spikes) baked once; white with an
# alpha falloff so BLEND_MODE_ADD tints it via albedo_color.
func _build_flare_texture() -> Texture2D:
	var n := 64
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := float(n - 1) * 0.5
	for y in n:
		for x in n:
			var fx := (float(x) - c) / c
			var fy := (float(y) - c) / c
			var r := sqrt(fx * fx + fy * fy)
			var core := clampf(1.0 - r, 0.0, 1.0)
			core *= core
			var ax := absf(fx)
			var ay := absf(fy)
			var spike := 0.0
			if ay < 0.12:
				spike = maxf(spike, clampf(1.0 - ax, 0.0, 1.0) * clampf(1.0 - ay / 0.12, 0.0, 1.0))
			if ax < 0.12:
				spike = maxf(spike, clampf(1.0 - ay, 0.0, 1.0) * clampf(1.0 - ax / 0.12, 0.0, 1.0))
			img.set_pixel(x, y, Color(1, 1, 1, clampf(core + spike * 0.85, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _spark_burst(at: Vector3, dir: Vector3, shotgun: bool, impact: bool) -> void:
	if not _take_fx_slot():
		return
	var density := 0.5 if GameState.graphics_tier == 0 else (0.75 if GameState.graphics_tier == 1 else 1.0)
	var p := CPUParticles3D.new()
	p.amount = maxi(4, int((18 if shotgun else 10) * density))
	p.lifetime = 0.35 if shotgun else 0.25
	p.one_shot = true
	p.explosiveness = 1.0
	p.direction = dir
	p.spread = 40.0 if impact else 22.0
	p.initial_velocity_min = 3.0 if impact else 5.0
	p.initial_velocity_max = 8.0 if impact else 11.0
	p.gravity = Vector3(0, -6, 0)
	p.damping_min = 2.0
	p.damping_max = 4.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.1))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 0.72, 0.15, 1))
	grad.add_point(0.45, Color(1, 0.42, 0.06, 1))
	grad.set_color(1, Color(0.7, 0.18, 0.03, 0))
	p.color_ramp = grad
	var mesh := SphereMesh.new()
	mesh.radius = 0.03
	mesh.height = 0.06
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.mesh = mesh
	p.material_override = mat
	p.position = at
	add_child(p)
	p.restart()
	p.finished.connect(_finish_fx.bind(p))

func _smoke_puff(at: Vector3, dir: Vector3, shotgun: bool) -> void:
	if not _take_fx_slot():
		return
	var density := 0.5 if GameState.graphics_tier == 0 else (0.75 if GameState.graphics_tier == 1 else 1.0)
	var p := CPUParticles3D.new()
	p.amount = maxi(2, int((7 if shotgun else 4) * density))
	p.lifetime = 0.8 if shotgun else 0.55
	p.one_shot = true
	p.explosiveness = 0.9
	p.direction = dir
	p.spread = 45.0
	p.initial_velocity_min = 0.4
	p.initial_velocity_max = 1.2
	p.gravity = Vector3(0, 0.5, 0)
	p.damping_min = 1.5
	p.damping_max = 2.5
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0.9))
	curve.add_point(Vector2(1, 2.4))
	p.scale_amount_curve = curve
	var grad := Gradient.new()
	grad.set_color(0, Color(0.5, 0.48, 0.45, 0.4))
	grad.set_color(1, Color(0.4, 0.38, 0.35, 0))
	p.color_ramp = grad
	var mesh := SphereMesh.new()
	mesh.radius = 0.12
	mesh.height = 0.24
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color.WHITE
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	p.mesh = mesh
	p.material_override = mat
	p.position = at
	add_child(p)
	p.restart()
	p.finished.connect(_finish_fx.bind(p))

# --- Bullet paths -----------------------------------------------------------
# A Basis whose local +Y axis points along dir, so a unit-height cylinder scaled
# on Y spans the shot line. Built by hand (look_at is unreliable straight up/down).
func _beam_basis(dir: Vector3) -> Basis:
	var y := dir.normalized()
	var helper := Vector3(0, 1, 0) if absf(y.z) < 0.9 else Vector3(1, 0, 0)
	var x := y.cross(helper).normalized()
	var z := x.cross(y).normalized()
	return Basis(x, y, z)

# A thin emissive cylinder, unit height, stretched to `length` along its local Y.
func _beam_mesh(radius: float, length: float, col: Color) -> Dictionary:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 1.0
	cyl.radial_segments = 6
	cyl.rings = 1
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = col
	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.material_override = mat
	mi.scale = Vector3(1.0, length, 1.0)
	return {"node": mi, "mat": mat}

# Sniper round: a short bright tracer that crosses the range near-instantly; the
# impact flash fires when it arrives. Replaces the old static full-length beam.
func _sniper_tracer(origin: Vector3, end: Vector3, dir: Vector3, col: Color) -> void:
	if not _take_fx_slot():
		return
	var d := end - origin
	var dist := d.length()
	if dist < 0.5:
		_release_fx()
		_impact(end, false, dir)
		return
	var streak := _beam_mesh(0.05, minf(dist, 7.0), Color(col.r, col.g, col.b, 0.95))
	add_child(streak.node)
	streak.node.basis = _beam_basis(d)
	streak.node.position = origin
	var travel := clampf(dist / 1400.0, 0.03, 0.07)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(streak.node, "position", end, travel)
	tween.tween_property(streak.mat, "albedo_color:a", 0.0, travel).set_delay(travel * 0.3)
	tween.chain().tween_callback(func() -> void:
		_finish_fx(streak.node)
		_impact(end, false, dir))

# Rifle round: a short bright tracer that flies muzzle to target; the impact
# spark fires only when it arrives, so the hit reads as caused by the bullet.
func _rifle_bullet(origin: Vector3, end: Vector3, dir: Vector3) -> void:
	if not _take_fx_slot():
		return
	var d := end - origin
	var dist := d.length()
	if dist < 0.5:
		_release_fx()
		_impact(end, false, dir)
		return
	var streak := _beam_mesh(0.05, minf(dist, 3.6), Color(1.0, 0.85, 0.4, 1.0))
	add_child(streak.node)
	streak.node.basis = _beam_basis(d)
	streak.node.position = origin
	var travel := clampf(dist / 170.0, 0.045, 0.11)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(streak.node, "position", end, travel)
	tween.tween_property(streak.mat, "albedo_color:a", 0.0, travel).set_delay(travel * 0.2)
	tween.chain().tween_callback(func() -> void:
		_finish_fx(streak.node)
		_impact(end, false, dir))

# Shotgun pellet: a brief, dimmer tracer streak per pellet down its spread line.
func _pellet_tracer(origin: Vector3, end: Vector3, dir: Vector3) -> void:
	if not _take_fx_slot():
		return
	var d := end - origin
	var dist := d.length()
	if dist < 0.4:
		_release_fx()
		return
	var streak := _beam_mesh(0.028, minf(dist, 1.4), Color(1.0, 0.82, 0.32, 0.85))
	add_child(streak.node)
	streak.node.basis = _beam_basis(d)
	streak.node.position = origin
	var travel := clampf(dist / 90.0, 0.05, 0.14)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(streak.node, "position", end, travel)
	tween.tween_property(streak.mat, "albedo_color:a", 0.0, travel)
	tween.chain().tween_callback(func() -> void: _finish_fx(streak.node))

func _kill_flash(event: Dictionary) -> void:
	var u: Dictionary = _sim.unit(int(event.uid))
	if u.is_empty():
		return
	_flash_sprite(u.pos, 2.6, Color(1.0, 0.6, 0.24), 0.34)
	_spark_burst(u.pos, Vector3(0, 1, 0), true, true)

func _begin_end() -> void:
	_phase = "over"
	_over_delay = 1.1
	_set_scoreboard(false)
	_set_controls_visible(false)
	_spectate_wrap.visible = false
	_capture_wrap.visible = false

func _show_end() -> void:
	_finished = true
	_death_wrap.visible = false
	_count_badge.visible = false
	_music.stop()
	var won: bool = _sim.winner == 0
	_say("victory" if won else "defeat")
	var title := "VICTORY" if won else ("DRAW" if _sim.winner == -1 else "DEFEAT")
	var reason := ""
	match _sim.end_reason:
		"score":
			reason = "TEAM REACHED 100 POINTS"
		"wipe":
			reason = "ENEMY TEAM DESTROYED" if won else "YOUR TEAM WAS DESTROYED"
		"time":
			reason = "TIME UP · HIGHER SCORE WINS"
		"draw":
			reason = "TIME UP · SCORES TIED"
	var data := _finalize_result(won, title)
	for child in _end_box.get_children():
		child.free()
	_end_box.add_theme_constant_override("separation", 10)
	_end_box.add_child(_menu_label(title, 40, CYAN if won else (MUTED if _sim.winner == -1 else RED)))
	_end_box.add_child(_menu_label(reason, 14, MUTED))
	_end_box.add_child(_menu_label("YOU %d : %d ENEMY" % [int(_sim.scores[0]), int(_sim.scores[1])], 20, INK))
	_end_box.add_child(_build_podium(data))
	var scroll := ScrollContainer.new()
	scroll.name = "ResultScroll"
	scroll.custom_minimum_size = Vector2(560, 250)
	scroll.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	scroll.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	preload("res://src/core/ControlsPanel.gd").enable_drag_scroll(scroll)
	var rows := _vbox_rows(5)
	rows.name = "ResultRows"
	rows.custom_minimum_size = Vector2(560, 0)
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(rows)
	_build_score_breakdown(rows, data)
	_build_splits(rows, data)
	_end_box.add_child(scroll)
	var button := _menu_button("RETURN TO AERIE", "EndReturn")
	button.pressed.connect(_return_to_aerie)
	_end_box.add_child(button)
	_end_overlay.show()

# Rank every drone-unit by its own Match Score, derive the podium, the player's
# aggregate Match Score (combat across their drones + one win bonus + the
# placement bonus earned by their best drone), and the per-unit time-of-use maps.
func _match_scores() -> Dictionary:
	var winner_team: int = _sim.winner
	var rows: Array[Dictionary] = []
	for u in _sim.units:
		var hold := int(float(u.hold_seconds))
		var win_bonus := 25 if (winner_team != -1 and int(u.team) == winner_team) else 0
		var base := int(u.kills) * 3 + int(u.assists) + hold + win_bonus - int(u.deaths)
		var weapon_ids: Array = []
		for w in u.weapons:
			weapon_ids.append(String(w.id))
		rows.append({
			"uid": int(u.uid), "team": int(u.team), "drone_id": String(u.drone_id),
			"is_player": bool(u.is_player), "kills": int(u.kills), "assists": int(u.assists),
			"deaths": int(u.deaths), "hold": hold, "win": win_bonus,
			"alive_seconds": float(u.alive_seconds), "weapons": weapon_ids, "base": base,
			"placement": 0, "final": base,
		})
	rows.sort_custom(func(a, b): return int(a.base) > int(b.base))
	var podium_bonus := [20, 15, 10]
	for i in rows.size():
		if i < 3:
			rows[i].placement = podium_bonus[i]
			rows[i].final = int(rows[i].base) + podium_bonus[i]
	var podium: Array = []
	for i in mini(3, rows.size()):
		podium.append(rows[i])
	var p_kills := 0
	var p_assists := 0
	var p_deaths := 0
	var p_hold := 0
	var combat := 0
	var best_base := -2147483647
	var best_placement := 0
	var drone_time := {}
	var weapon_time := {}
	for r in rows:
		if not r.is_player:
			continue
		p_kills += int(r.kills)
		p_assists += int(r.assists)
		p_deaths += int(r.deaths)
		p_hold += int(r.hold)
		combat += int(r.kills) * 3 + int(r.assists) + int(r.hold) - int(r.deaths)
		if int(r.base) > best_base:
			best_base = int(r.base)
			best_placement = int(r.placement)
		var did := String(r.drone_id)
		drone_time[did] = float(drone_time.get(did, 0.0)) + float(r.alive_seconds)
		var seen := {}
		for wid in r.weapons:
			if wid == "" or seen.has(wid):
				continue
			seen[wid] = true
			weapon_time[wid] = float(weapon_time.get(wid, 0.0)) + float(r.alive_seconds)
	var win_once := 25 if winner_team == 0 else 0
	var score := 0 if best_base == -2147483647 else combat + win_once + best_placement
	return {
		"podium": podium, "score": score, "win": win_once, "placement": best_placement,
		"player": {"kills": p_kills, "assists": p_assists, "deaths": p_deaths, "hold": p_hold},
		"drone_time": drone_time, "weapon_time": weapon_time,
	}

# Commit the match to the economy: stats/tasks via record_match, then the Match
# Score split into Progress/Drone/Weapon/Crate points via award_match_score.
func _finalize_result(won: bool, title: String) -> Dictionary:
	if _hold_acc > 0.0:
		GameState.add_task_progress("hold", _hold_acc)
		_hold_acc = 0.0
	var data := _match_scores()
	GameState.record_match(int(data.player.kills), int(data.player.deaths), won, data.drone_time.keys())
	var award := GameState.award_match_score(int(data.score), data.drone_time, data.weapon_time)
	data["summary"] = award.summary
	GameState.last_match_result = "%s · %d SCORE · +%d PP" % [title, int(data.score), int(data.score)]
	return data

func _build_podium(data: Dictionary) -> Control:
	var band := HBoxContainer.new()
	band.name = "ResultPodium"
	band.add_theme_constant_override("separation", 14)
	band.alignment = BoxContainer.ALIGNMENT_CENTER
	var labels := ["MVP", "2ND", "3RD"]
	var colors := [ORANGE, CYAN_SOFT, MUTED]
	var podium: Array = data.podium
	for i in podium.size():
		band.add_child(_podium_card(labels[i], colors[i], podium[i]))
	return band

func _podium_card(rank: String, color: Color, row: Dictionary) -> Control:
	var panel := PanelContainer.new()
	panel.name = "Podium_%s" % rank
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.12, 0.19, 0.92)
	style.border_color = Color(color, 0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(12)
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 10
	style.content_margin_bottom = 12
	panel.add_theme_stylebox_override("panel", style)
	var box := _vbox_rows(6)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(box)
	box.add_child(_menu_label(rank, 18, color))
	box.add_child(_make_drone_viewer(String(row.drone_id), rank))
	box.add_child(_menu_label(_unit_display(String(row.drone_id)), 14, INK))
	box.add_child(_menu_label("%d  MATCH SCORE" % int(row.final), 15, color))
	return panel

# A static front-on 3D view of the drone's hull: the camera sits on +Z (the glb
# nose axis) so the airframe faces the viewer head-on, with no turntable spin.
func _make_drone_viewer(drone_id: String, rank: String) -> Control:
	var wrap := SubViewportContainer.new()
	wrap.name = "PodiumViewer_%s" % rank
	wrap.custom_minimum_size = Vector2(150, 120)
	wrap.stretch = true
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var viewport := SubViewport.new()
	viewport.own_world_3d = true
	viewport.world_3d = World3D.new()
	viewport.msaa_3d = Viewport.MSAA_2X
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	wrap.add_child(viewport)
	var env := WorldEnvironment.new()
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0, 0, 0, 0)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("5a7290")
	environment.ambient_light_energy = 1.0
	env.environment = environment
	viewport.add_child(env)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0.45, 4.4)
	camera.rotation_degrees = Vector3(-6.0, 0.0, 0.0)
	camera.fov = 38.0
	camera.current = true
	viewport.add_child(camera)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-38.0, 22.0, 0.0)
	key.light_energy = 1.25
	viewport.add_child(key)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-16.0, -150.0, 0.0)
	fill.light_color = Color(0.55, 0.72, 0.95)
	fill.light_energy = 0.55
	viewport.add_child(fill)
	var pivot := Node3D.new()
	viewport.add_child(pivot)
	_load_viewer_model(pivot, drone_id)
	return wrap

func _load_viewer_model(pivot: Node3D, drone_id: String) -> void:
	var path := DroneCatalog.path_for(drone_id, "player", GameState.graphics_tier)
	if path == "" or not ResourceLoader.exists(path):
		return
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return
	for child in inst.get_children():
		if child is Camera3D or child is Light3D:
			child.queue_free()
	ToonStyle.apply(inst)
	# Rotate onto the convention axes so a mesh authored nose-along-X faces the camera.
	inst.rotation_degrees.y = DroneCatalog.forward_align_yaw(drone_id)
	var bounds := DroneCatalog.mesh_bounds(inst)
	var longest := maxf(maxf(bounds.size.x, bounds.size.y), bounds.size.z)
	var s := 2.1 / maxf(longest, 0.001)
	inst.scale = Vector3.ONE * s
	inst.position = -bounds.get_center() * s
	pivot.add_child(inst)

func _build_score_breakdown(rows: VBoxContainer, data: Dictionary) -> void:
	rows.add_child(_divider())
	var p: Dictionary = data.player
	rows.add_child(_result_row("MATCH SCORE", str(int(data.score)), INK, 22))
	rows.add_child(_result_row("KILLS", "+%d" % (int(p.kills) * 3), CYAN))
	rows.add_child(_result_row("ASSISTS", "+%d" % int(p.assists), CYAN))
	rows.add_child(_result_row("BEACON HELD", "+%d s" % int(p.hold), CYAN))
	rows.add_child(_result_row("DEATHS", "%d" % (-int(p.deaths)), RED))
	if int(data.win) > 0:
		rows.add_child(_result_row("WIN", "+%d" % int(data.win), GREEN))
	if int(data.placement) > 0:
		rows.add_child(_result_row("PLACEMENT", "+%d" % int(data.placement), ORANGE))

func _build_splits(rows: VBoxContainer, data: Dictionary) -> void:
	rows.add_child(_divider())
	var summary: Dictionary = data.summary
	rows.add_child(_result_header("REWARDS"))
	rows.add_child(_result_row("PROGRESS", "+%d PP" % int(summary.progress), ORANGE))
	for id in summary.drone_points:
		var cards := int(summary.cards.get(String(id), 0))
		var tail := "+%d CARD" % cards if cards > 0 else "%d/50" % GameState.unit_points("drone", String(id))
		var text := "%s  +%d  ·  %s" % [_unit_display(String(id)), int(summary.drone_points[id]), tail]
		rows.add_child(_result_row("DRONE", text, CYAN_SOFT))
	for id in summary.weapon_points:
		var cards := int(summary.cards.get(String(id), 0))
		var tail := "+%d CARD" % cards if cards > 0 else "%d/50" % GameState.unit_points("weapon", String(id))
		var text := "%s  +%d  ·  %s" % [_unit_display(String(id)), int(summary.weapon_points[id]), tail]
		rows.add_child(_result_row("WEAPON", text, CYAN_SOFT))
	var crate_text := "+%d  ·  %d/100" % [int(summary.crate_points), GameState.crate_points]
	if int(summary.crates) > 0:
		crate_text += "  ·  +%d CRATE" % int(summary.crates)
	rows.add_child(_result_row("CRATE", crate_text, VIOLET))

func _unit_display(asset_id: String) -> String:
	var info: Dictionary = GameState.item_info(asset_id)
	if info.is_empty():
		return asset_id.to_upper()
	return String(info.name).to_upper()

func _vbox_rows(separation: int) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", separation)
	return box

func _result_header(text: String) -> Label:
	var label := _menu_label(text, 14, ORANGE)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	return label

func _divider() -> Control:
	var line := ColorRect.new()
	line.color = Color(0.16, 0.24, 0.33, 0.8)
	line.custom_minimum_size = Vector2(0, 2)
	return line

func _result_row(left: String, right: String, color: Color, size: int = 16) -> HBoxContainer:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	var l := Label.new()
	l.text = left
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", MUTED)
	l.add_theme_font_override("font", _font("Rajdhani-SemiBold.ttf"))
	l.custom_minimum_size = Vector2(120, 0)
	box.add_child(l)
	var r := Label.new()
	r.text = right
	r.add_theme_font_size_override("font_size", size)
	r.add_theme_color_override("font_color", color)
	r.add_theme_font_override("font", _font("Rajdhani-SemiBold.ttf"))
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(r)
	return box

func _return_to_aerie() -> void:
	if _leaving:
		return
	_leaving = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	get_tree().change_scene_to_file(AERIE_SCENE)

func _leave_match() -> void:
	if _finished or _leaving:
		return
	_finished = true
	_finalize_result(false, "DEFEAT")
	_return_to_aerie()

func _open_deploy(subtitle: String) -> void:
	_phase = "deploy"
	_deploy_subtitle.text = subtitle
	for child in _deploy_box.get_children():
		if child != _deploy_subtitle and child.name != "DeployTitle":
			child.free()
	var row := HBoxContainer.new()
	row.name = "DeployRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	_deploy_box.add_child(row)
	for entry in _reserves:
		row.add_child(_deploy_card(entry))
	_set_controls_visible(false)
	_spectate_wrap.visible = false
	_death_wrap.visible = false
	_deploy_overlay.show()

func _deploy_card(entry: Dictionary) -> Button:
	var drone_id := String(entry.id)
	var card := Button.new()
	card.name = "Deploy_%s" % drone_id
	card.custom_minimum_size = Vector2(232, 276)
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.pressed.connect(_deploy.bind(entry))
	var base := StyleBoxFlat.new()
	base.bg_color = Color("101e30")
	base.border_color = Color("293d53")
	base.set_border_width_all(1)
	base.set_corner_radius_all(16)
	card.add_theme_stylebox_override("normal", base)
	var hover := base.duplicate() as StyleBoxFlat
	hover.bg_color = Color("16273c")
	hover.border_color = CYAN
	card.add_theme_stylebox_override("hover", hover)
	var pressed := base.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("19384b")
	pressed.border_color = CYAN
	card.add_theme_stylebox_override("pressed", pressed)
	card.add_theme_stylebox_override("focus", hover)
	var inset := MarginContainer.new()
	inset.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["margin_left", "margin_right", "margin_top", "margin_bottom"]:
		inset.add_theme_constant_override(side, 16)
	card.add_child(inset)
	var picture := _deploy_icon(drone_id, 244)
	picture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	picture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inset.add_child(picture)
	return card

func _deploy_icon(id: String, height: float) -> TextureRect:
	var picture := TextureRect.new()
	picture.custom_minimum_size.y = height
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var path := "res://assets/icons/%s.png" % id
	if ResourceLoader.exists(path, "Texture2D"):
		picture.texture = load(path) as Texture2D
	picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return picture

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		if _scoreboard_open:
			_set_scoreboard(false)
			return
		_set_paused(not _paused)
		return
	if event is InputEventKey and event.pressed and event.keycode == KEY_TAB:
		_toggle_scoreboard()
		return
	if _paused or _phase != "live":
		return
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_F:
			_ability_requested = true
		elif event.keycode == KEY_Q:
			_reload_left_requested = true
		elif event.keycode == KEY_E:
			_reload_right_requested = true
		elif event.keycode == KEY_R:
			_reload_requested = true
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_pitch = clampf(_cam_pitch + 0.06, -0.85, 0.85)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_pitch = clampf(_cam_pitch - 0.06, -0.85, 0.85)
	elif event is InputEventMouseMotion and not _touch_mode():
		_steer(event.relative)
	elif event is InputEventScreenDrag:
		_steer(event.relative)

func _steer(relative: Vector2) -> void:
	_cam_yaw -= relative.x * DRAG_YAW
	_cam_pitch = clampf(_cam_pitch - relative.y * DRAG_PITCH, -0.85, 0.85)

func _pick_arena() -> int:
	# Random per match; a dev-only DRONE_ARENA env substring forces one arena for testing.
	var want := OS.get_environment("DRONE_ARENA")
	if want != "":
		for i in ARENAS.size():
			if String(ARENAS[i].glb).contains(want):
				return i
	return randi() % ARENAS.size()

func _build_world() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color(0.05, 0.08, 0.13)
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color(0.5, 0.6, 0.75)
	environment.ambient_light_energy = 0.45
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	environment.fog_enabled = true
	environment.fog_light_color = Color(0.16, 0.24, 0.36)
	environment.fog_density = 0.0022
	var world_environment := WorldEnvironment.new()
	world_environment.environment = environment
	add_child(world_environment)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, 28.0, 0.0)
	sun.light_energy = 0.75
	sun.light_color = Color(1.0, 0.85, 0.66)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 90.0
	add_child(sun)

	var arena: Dictionary = ARENAS[_pick_arena()]
	_arena_glb = String(arena.glb)
	var map_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(arena.json))
	var map: Node3D = (load(arena.glb) as PackedScene).instantiate()
	map.scale = Vector3.ONE * float(map_data.scale)
	var offset: Array = map_data.offset
	map.position = Vector3(offset[0], offset[1], offset[2])
	add_child(map)
	var cell := float(map_data.cell)
	var bottom := float(map_data.bottom)
	for c in map_data.columns:
		_solids.append(AABB(Vector3(float(c[0]) * cell, bottom, float(c[1]) * cell), Vector3(cell, float(c[2]) - bottom, cell)))
	for s in map_data.spawns:
		_spawn_points.append(Vector3(s[0], s[1], s[2]))
	for p in map_data.pads:
		_pad_points.append(Vector3(p[0], p[1], p[2]))

	for team in 2:
		var at: Vector3 = _spawn_points[team]
		var col: Color = TEAM_COLOR[team]
		var spawn_ring_mesh := TorusMesh.new()
		spawn_ring_mesh.outer_radius = 11.0
		spawn_ring_mesh.inner_radius = 10.5
		var spawn_ring := MeshInstance3D.new()
		spawn_ring.mesh = spawn_ring_mesh
		spawn_ring.material_override = _mat(col, col, 0.8)
		spawn_ring.position = at + Vector3(0, 0.3, 0)
		spawn_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(spawn_ring)
		var spawn_label := Label3D.new()
		spawn_label.text = "SPAWN"
		spawn_label.font_size = 64
		spawn_label.pixel_size = 0.012
		spawn_label.modulate = col
		spawn_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		spawn_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spawn_label.position = at + Vector3(0, 6.0, 0)
		add_child(spawn_label)

	for i in _pad_points.size():
		var pad: Vector3 = _pad_points[i]
		var ring_mesh := TorusMesh.new()
		ring_mesh.outer_radius = MatchSim.CAPTURE_RADIUS
		ring_mesh.inner_radius = MatchSim.CAPTURE_RADIUS - 0.22
		var ring := MeshInstance3D.new()
		ring.mesh = ring_mesh
		ring.material_override = _mat(Color(0.2, 0.5, 0.55), CYAN, 0.9)
		ring.position = pad + Vector3(0, 0.15, 0)
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ring)
		var disc_mesh := CylinderMesh.new()
		disc_mesh.top_radius = 1.3
		disc_mesh.bottom_radius = 1.5
		disc_mesh.height = 0.24
		var disc := MeshInstance3D.new()
		disc.mesh = disc_mesh
		disc.material_override = _mat(Color(0.14, 0.2, 0.28))
		disc.position = pad + Vector3(0, 0.12, 0)
		add_child(disc)
		var pad_label := Label3D.new()
		pad_label.text = "HUB PAD %s" % ("A" if i == 0 else "B")
		pad_label.font_size = 40
		pad_label.pixel_size = 0.01
		pad_label.modulate = MUTED
		pad_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		pad_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pad_label.position = pad + Vector3(0, 2.6, 0)
		add_child(pad_label)

	_hub_device = Node3D.new()
	var hub_model := HUB_SCENE.instantiate()
	hub_model.scale = Vector3.ONE * 1.3
	hub_model.position.y = -_node_aabb(hub_model, Transform3D.IDENTITY).position.y
	_hub_device.add_child(hub_model)
	var halo_mesh := TorusMesh.new()
	halo_mesh.outer_radius = 0.95
	halo_mesh.inner_radius = 0.8
	var halo := MeshInstance3D.new()
	halo.mesh = halo_mesh
	halo.material_override = _mat(ORANGE, ORANGE, 0.5)
	halo.position.y = 0.12
	halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hub_device.add_child(halo)
	for ray in [[0.22, 0.55, 1.2], [0.7, 0.16, 0.5]]:
		var ray_mesh := CylinderMesh.new()
		ray_mesh.top_radius = ray[0]
		ray_mesh.bottom_radius = ray[0]
		ray_mesh.height = 60.0
		var ray_node := MeshInstance3D.new()
		ray_node.mesh = ray_mesh
		var ray_mat := StandardMaterial3D.new()
		ray_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		ray_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		ray_mat.albedo_color = Color(1.0, 0.67, 0.38, ray[1])
		ray_mat.emission_enabled = true
		ray_mat.emission = ORANGE
		ray_mat.emission_energy_multiplier = ray[2]
		ray_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		ray_node.material_override = ray_mat
		ray_node.position.y = 30.0
		ray_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_hub_device.add_child(ray_node)
	_hub_device.visible = false
	add_child(_hub_device)

	_carrier_mark = Sprite3D.new()
	_carrier_mark.texture = SKULL_TEX
	_carrier_mark.pixel_size = 0.00075
	_carrier_mark.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_carrier_mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_carrier_mark.visible = false
	add_child(_carrier_mark)

	_camera = Camera3D.new()
	_camera.fov = 48.0
	_camera.far = 600.0
	_camera.position = _cam_pos
	add_child(_camera)
	_camera.make_current()

func _mat(albedo: Color, emission := Color.BLACK, energy := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = albedo
	material.roughness = 0.8
	if energy > 0.0:
		material.emission_enabled = true
		material.emission = emission
		material.emission_energy_multiplier = energy
	return material

func _box(size: Vector3, at: Vector3, material: StandardMaterial3D, no_shadow := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	if no_shadow:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_solids.append(AABB(at - size * 0.5, size))
	add_child(node)
	return node

func _font(file: String) -> Font:
	return load("res://assets/ui/fonts/%s" % file)

func _menu_label(text: String, size: int, color: Color) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_font_override("font", _font("Rajdhani-SemiBold.ttf"))
	return label

# Rebuild the per-team drone status strips only when a drone's alive/destroyed
# state changes. Each side shows exactly one icon per team drone slot (the enemy
# roster size), so the player's redeploy history never inflates the count.
func _refresh_score_icons() -> void:
	if _sim == null or _you_icons == null:
		return
	var slots := _team_slots()
	var sig := "%d|%d|%d" % [slots, _sim.living(0), _sim.living(1)]
	if sig == _icon_sig:
		return
	_icon_sig = sig
	for c in _you_icons.get_children():
		c.queue_free()
	for c in _enemy_icons.get_children():
		c.queue_free()
	var you_alive: int = _sim.living(0)
	for i in slots:
		_you_icons.add_child(_make_status_icon(i < you_alive))
	var enemy_alive: int = _sim.living(1)
	for i in slots:
		_enemy_icons.add_child(_make_status_icon(i < enemy_alive))

# Drones a team fields, taken from the (stable) enemy bot roster.
func _team_slots() -> int:
	var n := 0
	for u in _sim.units:
		if int(u.team) == MatchSim.TEAM_ENEMY:
			n += 1
	return n

func _make_status_icon(active: bool) -> Control:
	var ic := Control.new()
	ic.custom_minimum_size = Vector2(20, 20)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var col := Color(0.30, 0.35, 0.42, 1.0)
	if active:
		col = Color(0.95, 0.97, 1.0, 1.0)
	ic.draw.connect(_draw_drone_icon.bind(ic, col))
	return ic

func _slanted_panel(color: Color, lean_right: bool, min_size: Vector2) -> Control:
	var panel := Control.new()
	panel.custom_minimum_size = min_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.draw.connect(_draw_slanted_panel.bind(panel, color, lean_right))
	return panel

func _draw_slanted_panel(p: Control, color: Color, lean_right: bool) -> void:
	var w := p.size.x
	var h := p.size.y
	if w <= 0.0 or h <= 0.0:
		return
	var s := h * 0.28
	var pts := PackedVector2Array()
	if lean_right:
		pts = PackedVector2Array([Vector2(s, 0), Vector2(w, 0), Vector2(w - s, h), Vector2(0, h)])
	else:
		pts = PackedVector2Array([Vector2(0, 0), Vector2(w - s, 0), Vector2(w, h), Vector2(s, h)])
	p.draw_polygon(pts, [color])

func _draw_drone_icon(ic: Control, col: Color) -> void:
	var s := minf(ic.size.x, ic.size.y)
	if s <= 0.0:
		return
	var c := ic.size * 0.5
	var arm := s * 0.28
	var rotor := s * 0.15
	var hub := s * 0.12
	var lw := maxf(1.6, s * 0.07)
	for off in [Vector2(-arm, -arm), Vector2(arm, -arm), Vector2(-arm, arm), Vector2(arm, arm)]:
		ic.draw_line(c, c + off, col, lw)
	for off in [Vector2(-arm, -arm), Vector2(arm, -arm), Vector2(-arm, arm), Vector2(arm, arm)]:
		ic.draw_circle(c + off, rotor, col)
	ic.draw_circle(c, hub, col)

# A small cartridge glyph used as the ammo-box bullets logo.
func _make_bullet_icon(col: Color) -> Control:
	var ic := Control.new()
	ic.name = "BulletLogo"
	ic.custom_minimum_size = Vector2(13, 26)
	ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ic.draw.connect(_draw_bullet.bind(ic, col))
	return ic

func _draw_bullet(c: Control, col: Color) -> void:
	var w := c.size.x
	var h := c.size.y
	if w <= 0.0 or h <= 0.0:
		return
	var case_w := w * 0.86
	var cx := (w - case_w) * 0.5
	var case_top := h * 0.34
	var base_h := h * 0.08
	# Ogive tip.
	c.draw_polygon(PackedVector2Array([
		Vector2(cx, case_top), Vector2(cx + case_w, case_top), Vector2(w * 0.5, 0.0)]),
		[col.lightened(0.22)])
	# Brass case.
	c.draw_rect(Rect2(cx, case_top, case_w, h - case_top - base_h), col)
	# Rim.
	c.draw_rect(Rect2(cx, h - base_h, case_w, base_h), col.darkened(0.25))

func _menu_button(text: String, node_name: String) -> Button:
	var button := Button.new()
	button.name = node_name
	button.text = text
	button.custom_minimum_size = Vector2(300, 52)
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.add_theme_font_size_override("font_size", 18)
	button.add_theme_font_override("font", _font("Rajdhani-SemiBold.ttf"))
	button.add_theme_color_override("font_color", NAVY)
	button.add_theme_color_override("font_hover_color", NAVY)
	button.add_theme_color_override("font_pressed_color", NAVY)
	var style := StyleBoxFlat.new()
	style.bg_color = CYAN
	style.set_corner_radius_all(12)
	var style_hover := StyleBoxFlat.new()
	style_hover.bg_color = CYAN_SOFT
	style_hover.set_corner_radius_all(12)
	button.add_theme_stylebox_override("normal", style)
	button.add_theme_stylebox_override("hover", style_hover)
	button.add_theme_stylebox_override("pressed", style_hover)
	button.add_theme_stylebox_override("focus", style)
	return button

func _build_hud() -> void:
	_hud = CanvasLayer.new()
	add_child(_hud)

	var pause := Button.new()
	pause.name = "PauseButton"
	pause.custom_minimum_size = Vector2(44, 44)
	pause.position = Vector2(20, 16)
	pause.tooltip_text = "Pause (Esc)"
	pause.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var pause_normal := StyleBoxFlat.new()
	pause_normal.bg_color = Color(0.05, 0.09, 0.15, 0.6)
	pause_normal.border_color = Color(0.42, 0.5, 0.62, 0.45)
	pause_normal.set_border_width_all(1)
	pause_normal.set_corner_radius_all(12)
	var pause_hover := StyleBoxFlat.new()
	pause_hover.bg_color = Color(0.07, 0.12, 0.19, 0.8)
	pause_hover.border_color = Color(CYAN, 0.6)
	pause_hover.set_border_width_all(1)
	pause_hover.set_corner_radius_all(12)
	pause.add_theme_stylebox_override("normal", pause_normal)
	pause.add_theme_stylebox_override("hover", pause_hover)
	pause.add_theme_stylebox_override("pressed", pause_hover)
	pause.add_theme_stylebox_override("focus", pause_normal)
	var glyph := Control.new()
	glyph.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glyph.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_style := StyleBoxFlat.new()
	bar_style.bg_color = Color(MUTED, 0.9)
	bar_style.set_corner_radius_all(2)
	glyph.draw.connect(func() -> void:
		var c := glyph.size * 0.5
		glyph.draw_style_box(bar_style, Rect2(c.x - 7.0, c.y - 8.0, 5.0, 16.0))
		glyph.draw_style_box(bar_style, Rect2(c.x + 2.0, c.y - 8.0, 5.0, 16.0)))
	pause.add_child(glyph)
	pause.pressed.connect(func(): _set_paused(true))
	_hud.add_child(pause)

	var top := VBoxContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	top.offset_left = -320
	top.offset_right = 320
	top.offset_top = 16
	top.offset_bottom = 130
	top.add_theme_constant_override("separation", 4)
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(top)
	var band := HBoxContainer.new()
	band.add_theme_constant_override("separation", 14)
	band.alignment = BoxContainer.ALIGNMENT_CENTER
	band.mouse_filter = Control.MOUSE_FILTER_IGNORE
	band.gui_input.connect(_on_timer_gui_input)
	_score_band = band
	top.add_child(band)
	# Left: blue slanted box holding the player's drone status icons.
	_you_icons_box = _slanted_panel(Color(0.16, 0.55, 0.96, 0.22), true, Vector2(96, 40))
	_you_icons_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	band.add_child(_you_icons_box)
	_you_icons = HBoxContainer.new()
	_you_icons.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_you_icons.add_theme_constant_override("separation", 4)
	_you_icons.alignment = BoxContainer.ALIGNMENT_CENTER
	_you_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_you_icons_box.add_child(_you_icons)
	# Your score, tinted blue, sitting just left of the timer.
	_you_score_label = _menu_label("0", 30, Color(0.45, 0.78, 0.98))
	_you_score_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_you_score_label.custom_minimum_size = Vector2(44, 0)
	_you_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	band.add_child(_you_score_label)
	# Center: boxed timer. Doubles as the scoreboard tap target (mobile).
	var timer_box := _slanted_panel(Color(0.05, 0.09, 0.15, 0.62), true, Vector2(132, 46))
	timer_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	timer_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	timer_box.gui_input.connect(_on_timer_gui_input)
	_timer_box = timer_box
	band.add_child(timer_box)
	_timer_label = _menu_label("05:00", 30, INK)
	_timer_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	timer_box.add_child(_timer_label)
	# Enemy score, tinted red, sitting just right of the timer.
	_enemy_score_label = _menu_label("0", 30, Color(0.96, 0.42, 0.38))
	_enemy_score_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_enemy_score_label.custom_minimum_size = Vector2(44, 0)
	_enemy_score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	band.add_child(_enemy_score_label)
	# Right: red slanted box holding the enemy drone status icons.
	_enemy_icons_box = _slanted_panel(Color(0.93, 0.24, 0.22, 0.22), false, Vector2(96, 40))
	_enemy_icons_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	band.add_child(_enemy_icons_box)
	_enemy_icons = HBoxContainer.new()
	_enemy_icons.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_enemy_icons.add_theme_constant_override("separation", 4)
	_enemy_icons.alignment = BoxContainer.ALIGNMENT_CENTER
	_enemy_icons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_icons_box.add_child(_enemy_icons)
	_capture_wrap = VBoxContainer.new()
	_capture_wrap.add_theme_constant_override("separation", 4)
	_capture_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_capture_wrap.visible = false
	top.add_child(_capture_wrap)
	_capture_label = _menu_label("CAPTURING HUB", 14, CYAN)
	_capture_wrap.add_child(_capture_label)
	_capture_bar = ProgressBar.new()
	_capture_bar.custom_minimum_size = Vector2(320, 10)
	_capture_bar.show_percentage = false
	_capture_bar.step = 0.0
	_capture_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.08, 0.13, 0.2)
	bar_bg.set_corner_radius_all(5)
	_capture_fill = StyleBoxFlat.new()
	_capture_fill.bg_color = TEAM_COLOR[0]
	_capture_fill.set_corner_radius_all(5)
	_capture_bar.add_theme_stylebox_override("background", bar_bg)
	_capture_bar.add_theme_stylebox_override("fill", _capture_fill)
	_capture_wrap.add_child(_capture_bar)

	_banner = _menu_label("", 40, CYAN)
	_banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_banner.position = Vector2(-400, 0)
	_banner.custom_minimum_size = Vector2(800, 60)
	_banner.anchor_top = 0.3
	_banner.anchor_bottom = 0.3
	_banner.offset_top = -30
	_banner.offset_bottom = 30
	_banner.visible = false
	_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud.add_child(_banner)

	_minimap = Control.new()
	_minimap.name = "Minimap"
	_minimap.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_minimap.offset_left = -184
	_minimap.offset_top = 20
	_minimap.offset_right = -20
	_minimap.offset_bottom = 184
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.draw.connect(_draw_minimap)
	_hud.add_child(_minimap)

	_aim_pointer = Control.new()
	_aim_pointer.name = "AimPointer"
	_aim_pointer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_aim_pointer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_aim_pointer.visible = false
	_aim_pointer.draw.connect(_draw_aim_pointer)
	_hud.add_child(_aim_pointer)

	_target_reticle = Control.new()
	_target_reticle.name = "TargetReticle"
	_target_reticle.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_target_reticle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_target_reticle.visible = false
	_target_reticle.draw.connect(_draw_target_reticle)
	_hud.add_child(_target_reticle)

	_enemy_bars = Control.new()
	_enemy_bars.name = "EnemyBars"
	_enemy_bars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_enemy_bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_enemy_bars.draw.connect(_draw_enemy_bars)
	_hud.add_child(_enemy_bars)

	_hp_cluster = Control.new()
	_hp_cluster.name = "HpCluster"
	_hp_cluster.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_cluster.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_cluster.visible = false
	_hud.add_child(_hp_cluster)
	_hp_bar = Control.new()
	_hp_bar.name = "HpBar"
	_hp_bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_hp_bar.offset_top = -54.0
	_hp_bar.offset_bottom = 0.0
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_bar.draw.connect(_draw_hp_bar)
	_hp_cluster.add_child(_hp_bar)
	_status_name = _menu_label("", 15, MUTED)
	_status_name.name = "StatusName"
	_status_name.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	_status_name.offset_top = -182.0
	_status_name.offset_bottom = -158.0
	_status_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_status_name.visible = false
	_hp_cluster.add_child(_status_name)
	_hp_count = _menu_label("", 26, Color("edf3fa"))
	_hp_count.name = "HpCount"
	_hp_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hp_count.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_hp_count_wrap = PanelContainer.new()
	_hp_count_wrap.name = "HpCountWrap"
	_hp_count_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hp_count_wrap.anchor_left = 0.5
	_hp_count_wrap.anchor_right = 0.5
	_hp_count_wrap.anchor_top = 1.0
	_hp_count_wrap.anchor_bottom = 1.0
	_hp_count_wrap.offset_left = -84.0
	_hp_count_wrap.offset_right = 84.0
	_hp_count_wrap.offset_top = -92.0
	_hp_count_wrap.offset_bottom = -58.0
	var count_box := StyleBoxFlat.new()
	count_box.bg_color = Color(0.04, 0.09, 0.15, 0.86)
	count_box.border_color = Color(0.36, 0.62, 0.82, 0.5)
	count_box.set_border_width_all(1)
	count_box.set_corner_radius_all(10)
	count_box.content_margin_left = 8.0
	count_box.content_margin_right = 8.0
	count_box.content_margin_top = 4.0
	count_box.content_margin_bottom = 4.0
	_hp_count_wrap.add_theme_stylebox_override("panel", count_box)
	_hp_count_wrap.add_child(_hp_count)
	_hp_cluster.add_child(_hp_count_wrap)
	_ammo_left = _make_ammo_box(true)
	_ammo_left.anchor_left = 0.5
	_ammo_left.anchor_right = 0.5
	_ammo_left.anchor_top = 1.0
	_ammo_left.anchor_bottom = 1.0
	_ammo_left.offset_left = -300.0
	_ammo_left.offset_right = -130.0
	_ammo_left.offset_top = -150.0
	_ammo_left.offset_bottom = -98.0
	_hp_cluster.add_child(_ammo_left)
	_ammo_right = _make_ammo_box(false)
	_ammo_right.anchor_left = 0.5
	_ammo_right.anchor_right = 0.5
	_ammo_right.anchor_top = 1.0
	_ammo_right.anchor_bottom = 1.0
	_ammo_right.offset_left = 130.0
	_ammo_right.offset_right = 300.0
	_ammo_right.offset_top = -150.0
	_ammo_right.offset_bottom = -98.0
	_hp_cluster.add_child(_ammo_right)

	_fire_button = _make_tex_button(FIRE_TEX, "FireButton")
	_fire_button.button_down.connect(func(): _fire_held = true)
	_fire_button.button_up.connect(func(): _fire_held = false)

	_fire_left_button = _make_tex_button(FIRE_L_TEX, "FireLeftButton")
	_fire_left_button.button_down.connect(func(): _fire_held_left = true)
	_fire_left_button.button_up.connect(func(): _fire_held_left = false)

	_fire_right_button = _make_tex_button(FIRE_R_TEX, "FireRightButton")
	_fire_right_button.button_down.connect(func(): _fire_held_right = true)
	_fire_right_button.button_up.connect(func(): _fire_held_right = false)

	_fire_timer_main = _make_timer_label(_fire_button, "FireTimerMain")
	_fire_timer_left = _make_timer_label(_fire_left_button, "FireTimerLeft")
	_fire_timer_right = _make_timer_label(_fire_right_button, "FireTimerRight")

	_reload_button = _make_tex_button(RELOAD_TEX, "ReloadButton")
	_reload_button.pressed.connect(func(): _reload_requested = true)

	_ability_button = _make_tex_button(ABILITY_TEX, "AbilityButton")
	_ability_button.pressed.connect(func(): _ability_requested = true)
	_ability_ring = Control.new()
	_ability_ring.name = "AbilityRing"
	_ability_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_ring.draw.connect(_draw_ability_ring)
	_ability_button.add_child(_ability_ring)
	_ability_timer_label = Label.new()
	_ability_timer_label.name = "AbilityTimer"
	_ability_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ability_timer_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ability_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ability_timer_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_ability_timer_label.add_theme_font_size_override("font_size", 34)
	_ability_timer_label.add_theme_color_override("font_color", Color("edf3fa"))
	_ability_timer_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.9))
	_ability_timer_label.add_theme_constant_override("outline_size", 6)
	_ability_timer_label.add_theme_font_override("font", load("res://assets/ui/fonts/Rajdhani-Bold.ttf"))
	_ability_timer_label.visible = false
	_ability_button.add_child(_ability_timer_label)

	_joystick = Control.new()
	_joystick.name = "Joystick"
	_joystick.mouse_filter = Control.MOUSE_FILTER_STOP
	_joystick.draw.connect(_draw_joystick)
	_joystick.gui_input.connect(_on_joystick_input)
	_joystick.visible = false
	_hud.add_child(_joystick)
	_layout_controls()

	_spectate_wrap = HBoxContainer.new()
	_spectate_wrap.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_spectate_wrap.offset_left = -230
	_spectate_wrap.offset_right = 230
	_spectate_wrap.offset_top = -70
	_spectate_wrap.offset_bottom = -24
	_spectate_wrap.add_theme_constant_override("separation", 16)
	_spectate_wrap.visible = false
	_hud.add_child(_spectate_wrap)
	_spectate_label = _menu_label("SPECTATING", 17, INK)
	_spectate_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_spectate_wrap.add_child(_spectate_label)
	var switch := _menu_button("SWITCH", "SpectateSwitch")
	switch.custom_minimum_size = Vector2(120, 46)
	switch.pressed.connect(_spectate_switch)
	_spectate_wrap.add_child(switch)
	var spectate_leave := _menu_button("LEAVE", "SpectateLeave")
	spectate_leave.custom_minimum_size = Vector2(120, 46)
	spectate_leave.pressed.connect(func(): _set_paused(true))
	_spectate_wrap.add_child(spectate_leave)

	_ui_layer = CanvasLayer.new()
	_ui_layer.layer = 2
	add_child(_ui_layer)
	_count_badge = Control.new()
	_count_badge.name = "CountBadge"
	_count_badge.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_count_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_count_badge.visible = false
	_count_badge.draw.connect(_draw_count_badge)
	_ui_layer.add_child(_count_badge)
	_count_player = AudioStreamPlayer.new()
	_count_player.stream = COUNT_STREAM
	_count_player.bus = "SFX"
	add_child(_count_player)
	_music = AudioStreamPlayer.new()
	_music.stream = MUSIC_STREAM
	_music.stream.loop = true
	_music.bus = "Music"
	add_child(_music)

	_death_wrap = Control.new()
	_death_wrap.name = "DeathWrap"
	_death_wrap.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_death_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_death_wrap.visible = false
	_ui_layer.add_child(_death_wrap)
	var card := PanelContainer.new()
	card.name = "KillCard"
	card.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	card.offset_left = 24
	card.offset_top = 84
	card.custom_minimum_size = Vector2(262, 0)
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var card_box := StyleBoxFlat.new()
	card_box.bg_color = Color(0.05, 0.08, 0.13, 0.88)
	card_box.border_color = Color(0.95, 0.34, 0.28, 0.85)
	card_box.border_width_left = 4
	card_box.set_corner_radius_all(10)
	card_box.content_margin_left = 14
	card_box.content_margin_right = 14
	card_box.content_margin_top = 10
	card_box.content_margin_bottom = 12
	card.add_theme_stylebox_override("panel", card_box)
	_death_wrap.add_child(card)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 5)
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(cv)
	cv.add_child(_menu_label("DESTROYED BY", 12, MUTED))
	_kill_name = _menu_label("", 26, INK)
	cv.add_child(_kill_name)
	_kill_kills = _menu_label("KILLS  0", 15, Color(0.96, 0.42, 0.38))
	cv.add_child(_kill_kills)
	_kill_hp_bar = ProgressBar.new()
	_kill_hp_bar.custom_minimum_size = Vector2(0, 8)
	_kill_hp_bar.show_percentage = false
	_kill_hp_bar.step = 0.0
	_kill_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var kh_bg := StyleBoxFlat.new()
	kh_bg.bg_color = Color(0.08, 0.13, 0.2)
	kh_bg.set_corner_radius_all(4)
	_kill_hp_fill = StyleBoxFlat.new()
	_kill_hp_fill.bg_color = RED
	_kill_hp_fill.set_corner_radius_all(4)
	_kill_hp_bar.add_theme_stylebox_override("background", kh_bg)
	_kill_hp_bar.add_theme_stylebox_override("fill", _kill_hp_fill)
	cv.add_child(_kill_hp_bar)
	_kill_hp = _menu_label("", 13, MUTED)
	cv.add_child(_kill_hp)
	_respawn_button = Button.new()
	_respawn_button.name = "RespawnButton"
	_respawn_button.text = "RESPAWN"
	_respawn_button.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	_respawn_button.offset_left = -204
	_respawn_button.offset_top = -80
	_respawn_button.offset_right = -24
	_respawn_button.offset_bottom = -24
	_respawn_button.add_theme_font_size_override("font_size", 20)
	_respawn_button.add_theme_font_override("font", _font("Rajdhani-SemiBold.ttf"))
	_respawn_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var rs_normal := StyleBoxFlat.new()
	rs_normal.bg_color = Color(0.12, 0.42, 0.24, 0.95)
	rs_normal.border_color = Color(0.45, 0.9, 0.55, 0.9)
	rs_normal.set_border_width_all(1)
	rs_normal.set_corner_radius_all(12)
	var rs_hover: StyleBoxFlat = rs_normal.duplicate()
	rs_hover.bg_color = Color(0.16, 0.52, 0.3, 0.95)
	var rs_disabled := StyleBoxFlat.new()
	rs_disabled.bg_color = Color(0.07, 0.11, 0.16, 0.85)
	rs_disabled.border_color = Color(0.25, 0.32, 0.4, 0.7)
	rs_disabled.set_border_width_all(1)
	rs_disabled.set_corner_radius_all(12)
	_respawn_button.add_theme_stylebox_override("normal", rs_normal)
	_respawn_button.add_theme_stylebox_override("hover", rs_hover)
	_respawn_button.add_theme_stylebox_override("disabled", rs_disabled)
	_respawn_button.add_theme_color_override("font_color", INK)
	_respawn_button.add_theme_color_override("font_disabled_color", MUTED)
	_respawn_button.pressed.connect(_on_respawn)
	_death_wrap.add_child(_respawn_button)

	_deploy_overlay = _overlay("DeployOverlay")
	_deploy_box = VBoxContainer.new()
	_deploy_box.add_theme_constant_override("separation", 8)
	(_deploy_overlay.get_node("Center") as CenterContainer).add_child(_deploy_box)
	var deploy_title := _menu_label("DEPLOY A DRONE", 32, INK)
	deploy_title.name = "DeployTitle"
	_deploy_box.add_child(deploy_title)
	_deploy_subtitle = _menu_label("", 15, ORANGE)
	_deploy_box.add_child(_deploy_subtitle)

	_end_overlay = _overlay("EndOverlay")
	_end_box = VBoxContainer.new()
	_end_box.add_theme_constant_override("separation", 12)
	(_end_overlay.get_node("Center") as CenterContainer).add_child(_end_box)
	_end_overlay.hide()

	_pause_overlay = _overlay("PauseOverlay")
	var pause_box := VBoxContainer.new()
	pause_box.add_theme_constant_override("separation", 12)
	(_pause_overlay.get_node("Center") as CenterContainer).add_child(pause_box)
	pause_box.add_child(_menu_label("PAUSED", 30, INK))
	var pause_scroll := ScrollContainer.new()
	pause_scroll.custom_minimum_size = Vector2(600, 430)
	pause_box.add_child(pause_scroll)
	_pause_scroll = pause_scroll
	preload("res://src/core/ControlsPanel.gd").enable_drag_scroll(pause_scroll)
	_controls_panel = preload("res://src/core/ControlsPanel.gd").new()
	_controls_panel.name = "PauseControls"
	_controls_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_controls_panel.changed.connect(_on_controls_changed)
	pause_scroll.add_child(_controls_panel)
	pause_box.add_child(_menu_label("Leaving counts as a defeat.", 13, MUTED))
	var pause_row := HBoxContainer.new()
	pause_row.add_theme_constant_override("separation", 14)
	pause_box.add_child(pause_row)
	var resume := _menu_button("RESUME", "ResumeButton")
	resume.custom_minimum_size = Vector2(280, 52)
	resume.pressed.connect(func(): _set_paused(false))
	pause_row.add_child(resume)
	var confirm := Button.new()
	confirm.name = "LeaveConfirm"
	confirm.text = "LEAVE"
	confirm.custom_minimum_size = Vector2(280, 52)
	confirm.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	confirm.add_theme_font_size_override("font_size", 18)
	confirm.add_theme_font_override("font", _font("Rajdhani-SemiBold.ttf"))
	var leave_normal := StyleBoxFlat.new()
	leave_normal.bg_color = Color(0.9, 0.3, 0.25, 0.08)
	leave_normal.border_color = Color(0.9, 0.3, 0.25, 0.55)
	leave_normal.set_border_width_all(1)
	leave_normal.set_corner_radius_all(12)
	var leave_hover := StyleBoxFlat.new()
	leave_hover.bg_color = Color(0.9, 0.3, 0.25, 0.18)
	leave_hover.border_color = Color(0.95, 0.42, 0.35)
	leave_hover.set_border_width_all(1)
	leave_hover.set_corner_radius_all(12)
	confirm.add_theme_stylebox_override("normal", leave_normal)
	confirm.add_theme_stylebox_override("hover", leave_hover)
	confirm.add_theme_stylebox_override("pressed", leave_hover)
	confirm.add_theme_stylebox_override("focus", leave_normal)
	confirm.add_theme_color_override("font_color", Color(0.95, 0.42, 0.35))
	confirm.add_theme_color_override("font_hover_color", INK)
	confirm.pressed.connect(_leave_match)
	pause_row.add_child(confirm)
	_pause_overlay.hide()

	# Translucent live scoreboard. Non-blocking (everything passes input through)
	# so the match keeps flying behind it; the timer box and Tab toggle it.
	_scoreboard_overlay = Control.new()
	_scoreboard_overlay.name = "ScoreboardOverlay"
	_scoreboard_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scoreboard_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard_overlay.visible = false
	_hud.add_child(_scoreboard_overlay)
	var sb_shade := ColorRect.new()
	sb_shade.color = Color(0.02, 0.04, 0.07, 0.72)
	sb_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sb_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard_overlay.add_child(sb_shade)
	var sb_center := CenterContainer.new()
	sb_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	sb_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard_overlay.add_child(sb_center)
	var sb_root := VBoxContainer.new()
	sb_root.add_theme_constant_override("separation", 18)
	sb_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_center.add_child(sb_root)
	var sb_title := _sb_label("SCOREBOARD", 40, INK, HORIZONTAL_ALIGNMENT_CENTER, "Rajdhani-Bold.ttf", 0, false, true)
	sb_title.add_theme_color_override("font_color", Color(0.93, 0.96, 1.0))
	sb_root.add_child(sb_title)
	var sb_accent := ColorRect.new()
	sb_accent.color = Color(0.42, 0.78, 0.95, 0.85)
	sb_accent.custom_minimum_size = Vector2(220, 3)
	sb_accent.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sb_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_root.add_child(sb_accent)
	_scoreboard_box = HBoxContainer.new()
	_scoreboard_box.name = "ScoreboardTeams"
	_scoreboard_box.add_theme_constant_override("separation", 30)
	_scoreboard_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_scoreboard_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sb_root.add_child(_scoreboard_box)

func _overlay(node_name: String) -> Control:
	var overlay := Control.new()
	overlay.name = node_name
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_hud.add_child(overlay)
	var shade := ColorRect.new()
	shade.color = Color(0.02, 0.04, 0.07, 0.86)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(shade)
	var center := CenterContainer.new()
	center.name = "Center"
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.add_child(center)
	return overlay

func _draw_minimap() -> void:
	var size := _minimap.size
	var rect := Rect2(Vector2.ZERO, size)
	_minimap.draw_rect(rect, Color(0.035, 0.05, 0.075, 0.82))
	_minimap.draw_rect(rect, Color(0.42, 0.5, 0.62, 0.5), false, 1.0)
	var bounds: Vector2 = MatchSim.BOUNDS
	var to_map := func(pos: Vector3) -> Vector2:
		return Vector2((pos.x / bounds.x * 0.5 + 0.5) * size.x, (pos.z / bounds.y * 0.5 + 0.5) * size.y)
	for pad in _pad_points:
		var at: Vector2 = to_map.call(pad)
		_minimap.draw_circle(at, 7.0, Color(VIOLET, 0.14))
		_minimap.draw_arc(at, 7.0, 0.0, TAU, 24, Color(VIOLET, 0.75), 1.2, true)
	for team in 2:
		var at: Vector2 = to_map.call(_spawn_points[team])
		_minimap.draw_rect(Rect2(at - Vector2(5, 3), Vector2(10, 6)), TEAM_COLOR[team], false, 1.0)
	# Flashlight cone: blue gradient triangle along the player's look direction.
	var pu: Dictionary = _sim.unit(_active_uid) if _active_uid != -1 else {}
	if not pu.is_empty() and bool(pu.alive):
		var at: Vector2 = to_map.call(pu.pos)
		var dir := Vector2(-sin(_cam_yaw), -cos(_cam_yaw))
		var cone := PackedVector2Array([at, at + dir.rotated(0.42) * 40.0, at + dir.rotated(-0.42) * 40.0])
		var clipped := _clip_to_rect(cone, rect)
		if clipped.size() >= 3:
			var cols := PackedColorArray()
			for p in clipped:
				cols.append(Color(0.3, 0.65, 1.0, 0.45 * (1.0 - clampf(p.distance_to(at) / 40.0, 0.0, 1.0))))
			_minimap.draw_polygon(clipped, cols)
	if _sim.hub_active and _sim.carrier == -1:
		var at: Vector2 = to_map.call(_sim.hub_pos)
		_minimap.draw_circle(at, 4.5, VIOLET)
	for unit in _sim.units:
		if not unit.alive:
			continue
		var at: Vector2 = to_map.call(unit.pos)
		var is_carrier: bool = int(unit.uid) == _sim.carrier
		if int(unit.team) == 0:
			var mine: bool = int(unit.uid) == _active_uid
			_minimap.draw_circle(at, 3.5 if mine else 2.6, TEAM_COLOR[0])
			if mine:
				_minimap.draw_arc(at, 4.6, 0.0, TAU, 20, Color(INK, 0.9), 1.2, true)
		else:
			_minimap.draw_circle(at, 3.0 if is_carrier else 2.6, RED)
		if is_carrier:
			_minimap.draw_texture_rect(SKULL_TEX, Rect2(at - Vector2(7, 7), Vector2(14, 14)), false)

func _clip_to_rect(poly: PackedVector2Array, rect: Rect2) -> PackedVector2Array:
	var out := poly
	for edge in 4:
		var src := out
		out = PackedVector2Array()
		if src.is_empty():
			break
		for i in src.size():
			var a: Vector2 = src[i]
			var b: Vector2 = src[(i + 1) % src.size()]
			var da := _rect_side(a, edge, rect)
			var db := _rect_side(b, edge, rect)
			if da >= 0.0:
				out.append(a)
			if (da > 0.0) != (db > 0.0):
				out.append(a.lerp(b, da / (da - db)))
	return out

func _rect_side(p: Vector2, edge: int, rect: Rect2) -> float:
	match edge:
		0: return p.x - rect.position.x
		1: return rect.end.x - p.x
		2: return p.y - rect.position.y
		_: return rect.end.y - p.y

func _draw_aim_pointer() -> void:
	var at := _aim_pointer.size * 0.5
	var shadow := Color(0.02, 0.05, 0.08, 0.8)
	var ink := Color(0.85, 0.98, 1.0, 0.95)
	match GameState.aim_style:
		"dot":
			_aim_pointer.draw_circle(at, 4.0, shadow)
			_aim_pointer.draw_circle(at, 2.3, ink)
		"ring":
			_aim_pointer.draw_arc(at, 9.0, 0.0, TAU, 40, shadow, 4.0, true)
			_aim_pointer.draw_arc(at, 9.0, 0.0, TAU, 40, ink, 1.8, true)
			_aim_pointer.draw_circle(at, 1.6, ink)
		_:
			for direction in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				_aim_pointer.draw_line(at + direction * 5.0, at + direction * 12.0, shadow, 4.0, true)
				_aim_pointer.draw_line(at + direction * 5.0, at + direction * 12.0, ink, 1.8, true)
			_aim_pointer.draw_circle(at, 1.5, ink)

func _hp_gradient(frac: float) -> Color:
	return Color.from_hsv(lerpf(0.0, 0.36, clampf(frac, 0.0, 1.0)), 0.72, 0.92)

func _update_target_reticle(pu: Dictionary) -> void:
	if _target_reticle == null:
		return
	if _phase != "live" or pu.is_empty():
		_reticle_uid = -1
		_target_reticle.visible = false
		return
	var my_team: int = int(pu.team)
	var vp: Vector2 = _camera.get_viewport().size
	var center := vp * 0.5
	var best_uid := -1
	var best_dist := vp.y * 0.07
	for unit in _sim.units:
		if int(unit.team) == my_team or not unit.alive:
			continue
		var uid := int(unit.uid)
		if not _views.has(uid):
			continue
		if not _camera.is_position_in_frustum(unit.pos):
			continue
		var d: float = _camera.unproject_position(unit.pos).distance_to(center)
		if d < best_dist:
			best_dist = d
			best_uid = uid
	var rect := _project_model_rect(best_uid)
	_reticle_uid = best_uid
	if rect.size.x <= 0.0 or rect.size.y <= 0.0:
		_target_reticle.visible = false
		return
	_reticle_rect = rect
	_target_reticle.visible = true
	_target_reticle.queue_redraw()

func _project_model_rect(uid: int) -> Rect2:
	if uid == -1 or not _views.has(uid):
		return Rect2()
	var view: Dictionary = _views[uid]
	var model: Node3D = view.model
	if model == null:
		return Rect2()
	var box := _node_aabb(model, (view.root as Node3D).global_transform)
	if box.size == Vector3.ZERO:
		return Rect2()
	var mn := Vector2(INF, INF)
	var mx := Vector2(-INF, -INF)
	for c in 8:
		var corner := Vector3(
			box.position.x + (box.size.x if c & 1 else 0.0),
			box.position.y + (box.size.y if c & 2 else 0.0),
			box.position.z + (box.size.z if c & 4 else 0.0))
		if not _camera.is_position_in_frustum(corner):
			continue
		var p := _camera.unproject_position(corner)
		mn = mn.min(p)
		mx = mx.max(p)
	if mn.x > mx.x or mn.y > mx.y:
		return Rect2()
	var pad := 7.0
	return Rect2(mn - Vector2(pad, pad), (mx - mn) + Vector2(pad * 2.0, pad * 2.0))

func _apex_lock_stacks() -> int:
	if _reticle_uid == -1:
		return -1
	var pu: Dictionary = _sim.player_unit()
	if pu.is_empty():
		return -1
	if int(pu.get("apex_lock_uid", -1)) != _reticle_uid:
		return -1
	# APEX_LOCK_WINDOW on the sim is 4.0 s; keep the read self-contained here.
	if float(_sim.time) - float(pu.get("apex_lock_time", -1000.0)) > 4.0:
		return -1
	var has_apex := false
	for w in pu.weapons:
		if String(w.id).begins_with("apex"):
			has_apex = true
			break
	if not has_apex:
		return -1
	return clampi(int(pu.get("apex_stacks", 0)), 0, 3)

func _draw_target_reticle() -> void:
	if _reticle_rect.size.x <= 0.0 or _reticle_rect.size.y <= 0.0:
		return
	var r := _reticle_rect
	var light := Color(0.97, 0.34, 0.34, 0.5)
	var strong := Color(0.99, 0.24, 0.24, 0.95)
	# Apex lock-on: the reticle shifts toward gold as consecutive hits stack.
	var lock := _apex_lock_stacks()
	if lock >= 0:
		var lift := float(lock) / 3.0
		strong = strong.lerp(Color(1.0, 0.82, 0.25, 0.98), lift)
		light = light.lerp(Color(1.0, 0.82, 0.25, 0.75), lift)
	# Thin light border around the whole box.
	_target_reticle.draw_rect(r, light, false, 1.5)
	# Broad L-shaped brackets at each corner (the perpendiculars).
	var arm := clampf(minf(r.size.x, r.size.y) * 0.34, 12.0, 34.0)
	var tl := r.position
	var tr := Vector2(r.end.x, r.position.y)
	var bl := Vector2(r.position.x, r.end.y)
	var br := r.end
	_target_reticle.draw_line(tl, tl + Vector2(arm, 0), strong, 4.0, true)
	_target_reticle.draw_line(tl, tl + Vector2(0, arm), strong, 4.0, true)
	_target_reticle.draw_line(tr, tr + Vector2(-arm, 0), strong, 4.0, true)
	_target_reticle.draw_line(tr, tr + Vector2(0, arm), strong, 4.0, true)
	_target_reticle.draw_line(bl, bl + Vector2(arm, 0), strong, 4.0, true)
	_target_reticle.draw_line(bl, bl + Vector2(0, -arm), strong, 4.0, true)
	_target_reticle.draw_line(br, br + Vector2(-arm, 0), strong, 4.0, true)
	_target_reticle.draw_line(br, br + Vector2(0, -arm), strong, 4.0, true)
	if lock >= 0:
		var pw := 8.0
		var gp := 5.0
		var sx := r.get_center().x - (pw * 3.0 + gp * 2.0) * 0.5
		var py := r.position.y - 9.0
		for i in 3:
			var filled := i < lock
			var pip := Color(1.0, 0.82, 0.25, 0.95) if filled else Color(1, 1, 1, 0.25)
			_target_reticle.draw_rect(Rect2(Vector2(sx + float(i) * (pw + gp), py), Vector2(pw, 4.5)), pip, true)
	if _reticle_uid != -1 and _too_far_uid == _reticle_uid and _elapsed < _too_far_until:
		if _too_far_face == null:
			_too_far_face = StyleBoxFlat.new()
			_too_far_face.set_corner_radius_all(9)
			_too_far_face.set_border_width_all(1)
		var fade := clampf((_too_far_until - _elapsed) / 0.15, 0.0, 1.0)
		var font: Font = _font("Rajdhani-Bold.ttf")
		var fs := 15
		var text := "TOO FAR"
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var box := Rect2(Vector2(r.get_center().x - tw * 0.5 - 11.0, r.end.y + 10.0), Vector2(tw + 22.0, fs + 11.0))
		_too_far_face.bg_color = Color(0.035, 0.07, 0.11, 0.88 * fade)
		_too_far_face.border_color = Color(ORANGE, 0.7 * fade)
		_target_reticle.draw_style_box(_too_far_face, box)
		var baseline := Vector2(box.position.x + 11.0, box.position.y + 5.5 + font.get_ascent(fs))
		_target_reticle.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.85 * fade))
		_target_reticle.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(ORANGE, fade))

func _draw_enemy_bars() -> void:
	for b in _enemy_bar_data:
		var c: Vector2 = b.center
		var w: float = b.w
		var h: float = b.h
		var frac: float = b.frac
		var tl := Vector2(c.x - w * 0.5, c.y - h * 0.5)
		_enemy_bars.draw_rect(Rect2(tl, Vector2(w, h)), Color(0.03, 0.05, 0.08, 0.85), true)
		if frac > 0.0:
			_enemy_bars.draw_rect(Rect2(tl, Vector2(w * frac, h)), RED, true)

func _draw_count_badge() -> void:
	var center := Vector2(_count_badge.size.x * 0.5, _count_badge.size.y * 0.30)
	var r: float = 62.0 * _count_pop
	var accent: Color = GREEN if _count_stage == 4 else Color(0.45, 0.78, 0.98)
	_count_badge.draw_circle(center, r + 16.0, Color(0.16, 0.55, 0.96, 0.10))
	_count_badge.draw_circle(center, r, Color(0.04, 0.09, 0.15, 0.85))
	_count_badge.draw_arc(center, r, 0.0, TAU, 64, Color(0.45, 0.78, 0.98, 0.9), 3.0, true)
	var frac := 1.0
	if _count_stage == 0:
		frac = clampf(_count_t / COUNT_ONSETS[0], 0.0, 1.0)
	elif _count_stage < 4:
		var a: float = COUNT_ONSETS[_count_stage - 1]
		var b: float = COUNT_ONSETS[_count_stage]
		frac = clampf((_count_t - a) / (b - a), 0.0, 1.0)
	_count_badge.draw_arc(center, r + 7.0, -PI / 2.0, -PI / 2.0 + TAU * frac, 48, accent, 4.0, true)
	for i in 4:
		var ang: float = i * PI / 2.0
		var dir := Vector2(cos(ang), sin(ang))
		_count_badge.draw_line(center + dir * (r + 12.0), center + dir * (r + 18.0), Color(0.42, 0.5, 0.62, 0.7), 2.0, true)
	if _count_text != "":
		var font: Font = _font("Rajdhani-SemiBold.ttf")
		var fs: int = 30 if _count_text == "START" else 64
		var ts: Vector2 = font.get_string_size(_count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		var col: Color = GREEN if _count_text == "START" else INK
		_count_badge.draw_string(font, Vector2(center.x - ts.x * 0.5, center.y + fs * 0.35), _count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)

func _draw_hp_bar() -> void:
	const SHIELD_COL := Color(0.55, 0.62, 1.0)
	const BASE_SEG_W := 62.0
	var gap := 12.0
	var pad_x := 26.0
	var seg_h := 28.0
	var seg_top := 12.0
	var hp_segs := float(_hp_segs)
	# Main bar width is fixed to the base segment count; shield/buff segments shrink to fit inside.
	var bar_w := 2.0 * pad_x + hp_segs * BASE_SEG_W + maxf(hp_segs - 1.0, 0.0) * gap
	var total := _hp_segs + int(ceil(_hp_shield * float(_hp_segs)))
	var seg_w := (bar_w - 2.0 * pad_x - maxf(float(total) - 1.0, 0.0) * gap) / float(total)
	var bar_h := _hp_bar.size.y
	var x0 := (_hp_bar.size.x - bar_w) * 0.5
	var hp_col := _hp_gradient(_hp_prev)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(hp_col.darkened(0.42), 0.9)
	sb.corner_radius_top_left = 18
	sb.corner_radius_top_right = 18
	sb.corner_radius_bottom_left = 0
	sb.corner_radius_bottom_right = 0
	_hp_bar.draw_style_box(sb, Rect2(Vector2(x0, 0), Vector2(bar_w, bar_h)))
	var filled_col := hp_col.lightened(0.16).lerp(Color.WHITE, _hp_flash * 0.5)
	for i in total:
		var fill := _seg_fill_prev[i] if i < _seg_fill_prev.size() else 0.0
		var base_col := filled_col if i < _hp_segs else SHIELD_COL.lightened(0.12)
		var pop := _seg_pop[i] if i < _seg_pop.size() else 0.0
		var grow := pop * 4.0
		var sx := x0 + pad_x + float(i) * (seg_w + gap)
		var r := Rect2(Vector2(sx - grow * 0.5, seg_top - grow * 0.5), Vector2(seg_w + grow, seg_h + grow))
		var track := StyleBoxFlat.new()
		track.bg_color = Color(0.13, 0.17, 0.23, 0.92)
		track.set_corner_radius_all(6)
		_hp_bar.draw_style_box(track, r)
		if fill > 0.02:
			var f := StyleBoxFlat.new()
			f.bg_color = base_col
			f.set_corner_radius_all(6)
			var fr := Rect2(Vector2(r.position.x + 2.0, r.position.y + 2.0), Vector2((r.size.x - 4.0) * fill, r.size.y - 4.0))
			_hp_bar.draw_style_box(f, fr)

func _make_tex_button(tex_path: String, node_name: String) -> TextureButton:
	var button := TextureButton.new()
	button.name = node_name
	button.ignore_texture_size = true
	button.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	if ResourceLoader.exists(tex_path):
		var normal := load(tex_path) as Texture2D
		button.texture_normal = normal
		# Reuse the same art for hover/pressed; the engine dims it automatically.
		button.texture_pressed = normal
		button.texture_hover = normal
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	button.focus_mode = Control.FOCUS_NONE
	button.visible = false
	_hud.add_child(button)
	return button

# A centered countdown label child for a touch button, mirroring the ability
# timer but without the cooldown swirl: greyed hull + the seconds on top.
func _make_timer_label(parent: Control, node_name: String) -> Label:
	var label := Label.new()
	label.name = node_name
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 30)
	label.add_theme_color_override("font_color", Color("edf3fa"))
	label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.05, 0.9))
	label.add_theme_constant_override("outline_size", 6)
	label.add_theme_font_override("font", load("res://assets/ui/fonts/Rajdhani-Bold.ttf"))
	label.visible = false
	parent.add_child(label)
	return label

func _make_ammo_box(outer_left: bool) -> Control:
	var box := Control.new()
	box.name = "AmmoLeft" if outer_left else "AmmoRight"
	box.custom_minimum_size = Vector2(170, 52)
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_PASS
	# Cleaner look: a soft rounded panel with a single dark border on the outer
	# edge (left box -> left border, right box -> right border) instead of the
	# fully filled slanted panel that congested the elements.
	var bg := Panel.new()
	bg.name = "AmmoBg"
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.04, 0.08, 0.14, 0.5)
	sb.border_color = Color(0.02, 0.05, 0.09, 0.95)
	sb.set_corner_radius_all(8)
	sb.border_width_left = 4 if outer_left else 0
	sb.border_width_right = 0 if outer_left else 4
	sb.content_margin_left = 4.0 if outer_left else 6.0
	sb.content_margin_right = 6.0 if outer_left else 4.0
	bg.add_theme_stylebox_override("panel", sb)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	box.add_child(bg)
	var icon := TextureButton.new()
	icon.name = "ReloadIcon"
	icon.ignore_texture_size = true
	icon.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	icon.custom_minimum_size = Vector2(40, 40)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	icon.focus_mode = Control.FOCUS_NONE
	if ResourceLoader.exists(RELOAD_TEX):
		var normal := load(RELOAD_TEX) as Texture2D
		icon.texture_normal = normal
		icon.texture_pressed = normal
		icon.texture_hover = normal
	icon.anchor_top = 0.5
	icon.anchor_bottom = 0.5
	icon.offset_top = -20.0
	icon.offset_bottom = 20.0
	if outer_left:
		icon.anchor_left = 0.0
		icon.anchor_right = 0.0
		icon.offset_left = 6.0
		icon.offset_right = 46.0
	else:
		icon.anchor_left = 1.0
		icon.anchor_right = 1.0
		icon.offset_left = -46.0
		icon.offset_right = -6.0
	box.add_child(icon)
	var row := HBoxContainer.new()
	row.name = "AmmoRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 2)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.anchor_top = 0.0
	row.anchor_bottom = 1.0
	if outer_left:
		row.anchor_left = 0.34
		row.anchor_right = 1.0
		row.offset_right = -6.0
	else:
		row.anchor_left = 0.0
		row.anchor_right = 0.66
		row.offset_left = 6.0
	box.add_child(row)
	var bullet := _make_bullet_icon(INK)
	var bullet_gap := Control.new()
	bullet_gap.name = "BulletGap"
	bullet_gap.custom_minimum_size = Vector2(7, 0)
	bullet_gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var number := Label.new()
	number.name = "AmmoNumber"
	number.add_theme_font_size_override("font_size", 26)
	number.add_theme_font_override("font", load("res://assets/ui/fonts/Rajdhani-Bold.ttf"))
	number.add_theme_color_override("font_color", INK)
	number.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	number.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	number.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var slash := Label.new()
	slash.name = "AmmoSlash"
	slash.text = "/"
	slash.add_theme_font_size_override("font_size", 14)
	slash.add_theme_font_override("font", load("res://assets/ui/fonts/Rajdhani-Bold.ttf"))
	slash.add_theme_color_override("font_color", INK)
	slash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slash.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var total := Label.new()
	total.name = "AmmoTotal"
	total.add_theme_font_size_override("font_size", 15)
	total.add_theme_font_override("font", load("res://assets/ui/fonts/Rajdhani-Bold.ttf"))
	total.add_theme_color_override("font_color", INK)
	total.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	total.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	total.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Mirror the bullet to the inner side so both boxes read symmetrically:
	# left box -> [reload] 40/40 [bullet], right box -> [bullet] 40/40 [reload].
	if outer_left:
		row.add_child(number)
		row.add_child(slash)
		row.add_child(total)
		row.add_child(bullet_gap)
		row.add_child(bullet)
	else:
		row.add_child(bullet)
		row.add_child(bullet_gap)
		row.add_child(number)
		row.add_child(slash)
		row.add_child(total)
	if outer_left:
		icon.pressed.connect(func(): _reload_left_requested = true)
		_reload_left_icon = icon
		_ammo_left_label = number
		_ammo_left_total = total
	else:
		icon.pressed.connect(func(): _reload_right_requested = true)
		_reload_right_icon = icon
		_ammo_right_label = number
		_ammo_right_total = total
	return box

func _update_ammo_side(u: Dictionary, side: int, box: Control, number: Label, total: Label, icon: TextureButton, delta: float) -> void:
	if box == null or number == null or total == null or icon == null:
		return
	var weapons: Array = u.weapons
	if side >= weapons.size():
		box.visible = false
		return
	box.visible = true
	var w: Dictionary = weapons[side]
	var mag := int(w.mag)
	var ammo := int(w.ammo)
	var reloading := float(w.reload_left) > 0.0
	# PC: during reload, swap both the current number and the total for the
	# seconds left (the spinning icon carries the "reloading" cue). Touch keeps
	# the "- / total" readout, since its timer lives on the fire buttons.
	var show_secs := reloading and not _touch_mode()
	var current_text: String
	var total_text: String
	if show_secs:
		current_text = str(int(ceilf(float(w.reload_left))))
		total_text = ""
	elif reloading:
		current_text = "-"
		total_text = str(mag)
	else:
		current_text = str(ammo)
		total_text = str(mag)
	var slash := number.get_parent().get_node_or_null("AmmoSlash") as Label
	if slash != null:
		slash.visible = not show_secs
	if number.text != current_text:
		number.text = current_text
	if total.text != total_text:
		total.text = total_text
	if reloading:
		if icon.pivot_offset == Vector2.ZERO:
			icon.pivot_offset = icon.size * 0.5
		icon.rotation += delta * 6.5
		icon.disabled = true
		icon.self_modulate = Color(0.85, 0.92, 1.0, 0.9)
	else:
		icon.rotation = 0.0
		var needs := ammo < mag
		icon.disabled = not needs
		icon.self_modulate = Color(1, 1, 1, 1) if needs else Color(0.72, 0.86, 1.0, 0.7)

# Mobile fire buttons grey out and show a numeric countdown while their weapon
# reloads. The main fire button (fires both sides) only blocks when every
# equipped weapon is reloading, then shows whichever finishes first.
func _update_fire_reload_timers(u: Dictionary) -> void:
	var weapons: Array = u.weapons
	var left_reload := float(weapons[0].reload_left) if weapons.size() > 0 else 0.0
	var right_reload := float(weapons[1].reload_left) if weapons.size() > 1 else 0.0
	_apply_fire_timer(_fire_left_button, _fire_timer_left, left_reload)
	_apply_fire_timer(_fire_right_button, _fire_timer_right, right_reload)
	var main_reload := 0.0
	if weapons.size() >= 2:
		if left_reload > 0.0 and right_reload > 0.0:
			main_reload = minf(left_reload, right_reload)
	else:
		main_reload = left_reload
	_apply_fire_timer(_fire_button, _fire_timer_main, main_reload)

func _apply_fire_timer(button: TextureButton, label: Label, reload_left: float) -> void:
	if button == null or label == null:
		return
	if reload_left > 0.0:
		label.visible = true
		label.add_theme_font_size_override("font_size", int(maxf(button.size.x, 40.0) * 0.34))
		label.text = str(int(ceilf(reload_left)))
		button.self_modulate = Color(0.6, 0.6, 0.62, 0.85)
	else:
		label.visible = false
		button.self_modulate = Color(1, 1, 1, 1)

func _draw_ability_ring() -> void:
	var size := _ability_ring.size
	var center := size * 0.5
	var radius := size.x * 0.45 - 3.0
	if _ability_frac <= 0.0:
		return
	# Radial "timer" sweep: a translucent pie that shrinks as the cooldown drains.
	var start := -PI / 2.0
	var end := start + TAU * _ability_frac
	var pts := PackedVector2Array([center])
	var steps := 24
	for i in steps + 1:
		var a := lerpf(start, end, float(i) / float(steps))
		pts.append(center + Vector2(cos(a), sin(a)) * radius)
	_ability_ring.draw_colored_polygon(pts, Color(0.02, 0.03, 0.05, 0.72))
	_ability_ring.draw_arc(center, radius, start, end, 24, ORANGE, 3.0)


func _touch_mode() -> bool:
	if _touch_override >= 0:
		return _touch_override == 1
	if GameState.force_touch >= 0:
		return GameState.force_touch == 1
	# Touchscreens exist on Windows laptops too, so classify by OS, not hardware.
	return OS.get_name() in ["Android", "iOS", "Web"]

func _place_touch_control(ctrl: Control, id: String, global_scale: float) -> void:
	var cfg := GameState.touch_control(id)
	var vp := get_viewport()
	var w := vp.get_visible_rect().size.x if vp != null else 1280.0
	if w <= 0.0:
		w = 1280.0
	var fx := float(cfg.x)
	if GameState.controls_swapped:
		fx = 1.0 - fx
	var d := float(cfg.ds) * w * float(cfg.s) * global_scale
	ctrl.anchor_left = fx
	ctrl.anchor_right = fx
	ctrl.anchor_top = float(cfg.y)
	ctrl.anchor_bottom = float(cfg.y)
	ctrl.offset_left = -d * 0.5
	ctrl.offset_right = d * 0.5
	ctrl.offset_top = -d * 0.5
	ctrl.offset_bottom = d * 0.5
	ctrl.custom_minimum_size = Vector2(d, d)
	ctrl.modulate = Color(1, 1, 1, clampf(float(cfg.a), 0.0, 1.0))

func _layout_controls() -> void:
	if _touch_mode():
		_place_touch_control(_fire_button, "fire", GameState.control_scale)
		_place_touch_control(_ability_button, "ability", GameState.control_scale)
		_place_touch_control(_reload_button, "reload", GameState.control_scale)
		_place_touch_control(_fire_left_button, "fire_l", GameState.control_scale)
		_place_touch_control(_fire_right_button, "fire_r", GameState.control_scale)
		_place_touch_control(_joystick, "stick", GameState.stick_scale)
		_ability_button.scale = Vector2.ONE
	else:
		_place_pc_ability()
	_ability_ring.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_ability_ring.queue_redraw()
	_joystick.queue_redraw()

# PC keeps only the ability button, seated just right of the bottom HP cluster.
func _place_pc_ability() -> void:
	var d := 96.0
	_ability_button.anchor_left = 0.5
	_ability_button.anchor_right = 0.5
	_ability_button.anchor_top = 1.0
	_ability_button.anchor_bottom = 1.0
	_ability_button.offset_left = 266.0
	_ability_button.offset_right = 266.0 + d
	_ability_button.offset_top = -8.0 - d
	_ability_button.offset_bottom = -8.0
	_ability_button.custom_minimum_size = Vector2(d, d)

func _set_hud_visible(on: bool) -> void:
	for c in _hud.get_children():
		if c is CanvasItem and c != _deploy_overlay and c != _end_overlay and c != _pause_overlay and c != _scoreboard_overlay:
			c.visible = on
	if on:
		_set_controls_visible(_phase == "live")
		_spectate_wrap.visible = _phase == "spectate"
		_capture_wrap.visible = false
		_banner.visible = false
		_banner_left = 0.0

func _set_controls_visible(on: bool) -> void:
	var touch := _touch_mode()
	# On touch, the whole top score strip (timer + nearby) opens the scoreboard;
	# on PC it stays input-transparent so captured-mouse steering is never eaten.
	var hotspot := Control.MOUSE_FILTER_STOP if touch else Control.MOUSE_FILTER_IGNORE
	if _score_band != null:
		_score_band.mouse_filter = hotspot
	if _timer_box != null:
		_timer_box.mouse_filter = hotspot
	_hp_cluster.visible = on
	_joystick.visible = on and touch
	_ability_button.visible = on
	var nw := 0
	if _active_uid != -1:
		nw = _sim.unit(_active_uid).weapons.size()
	_fire_button.visible = on and touch
	_reload_button.visible = on and touch and nw > 0
	_fire_left_button.visible = on and touch and nw > 0
	_fire_right_button.visible = on and touch and nw > 1
	if not on:
		_stick_vec = Vector2.ZERO
		_stick_knob = Vector2.ZERO
		_fire_held = false
		_fire_held_left = false
		_fire_held_right = false
		_joystick.queue_redraw()

func _draw_joystick() -> void:
	var center := _joystick.size * 0.5
	var outer := _joystick.size.x * 0.5 - 4.0
	_joystick.draw_circle(center, outer, Color(0.05, 0.08, 0.12, 0.55))
	_joystick.draw_arc(center, outer, 0.0, TAU, 48, Color(0.42, 0.5, 0.62, 0.6), 1.5)
	_joystick.draw_circle(center + _stick_knob, outer * 0.42, Color(0.41, 0.86, 0.91, 0.75))

func _on_joystick_input(event: InputEvent) -> void:
	var center := _joystick.size * 0.5
	var at := Vector2.ZERO
	var active := false
	if event is InputEventScreenTouch:
		active = event.pressed
		at = event.position
		_stick_touch = event.index if event.pressed else -1
	elif event is InputEventScreenDrag:
		if event.index != _stick_touch:
			return
		active = true
		at = event.position
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		active = event.pressed
		at = event.position
		_stick_touch = 0 if event.pressed else -1
	elif event is InputEventMouseMotion:
		if _stick_touch != 0 or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			return
		active = true
		at = event.position
	else:
		return
	if not active:
		_stick_vec = Vector2.ZERO
		_stick_knob = Vector2.ZERO
		_joystick.queue_redraw()
		return
	var limit := _joystick.size.x * 0.5 - 14.0
	var offset := (at - center).limit_length(limit)
	_stick_knob = offset
	# Screen Y grows downward, but forward is +Y for keys/gamepad, so flip the movement axis.
	_stick_vec = Vector2(offset.x, -offset.y) / limit
	_joystick.queue_redraw()