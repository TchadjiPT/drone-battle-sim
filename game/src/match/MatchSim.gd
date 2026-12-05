extends RefCounted
## Deterministic Capture Hub rules engine. Pure logic, no nodes, so it can run
## headless in tests today and on an authoritative server later unchanged.

const TEAM_PLAYER := 0
const TEAM_ENEMY := 1
const HUB_SPAWN_DELAY := 30.0
const CAPTURE_RADIUS := 7.0
const CAPTURE_TIME := 12.0
const SCORE_RATE := 1.0
const TARGET_SCORE := 100
const MATCH_DURATION := 300.0
const BOUNDS := Vector2(110.0, 110.0)
const ALT_MIN := -14.0
const ALT_MAX := 22.0
const OBSTACLE_CELL := 8.0
# A damage source counts as an assist on a kill if it last hit the victim within
# this window. Used only for the end-of-match Match Score, not for combat.
const ASSIST_WINDOW := 8.0

# New-gen ability tuning. Vesper heals both ends of its bond; the link snaps once
# the pair drifts past REPAIR_RANGE. Falcon's charge slows it, then empowers one shot.
const REPAIR_HPS := 35.0
const REPAIR_RANGE := 25.0
const DEADEYE_MULT := 1.5
const DEADEYE_SPEED := 0.7
# A Lynx round that lands off an enemy's flank buys a short follow-up window
# instead of reloading: the gun holds one bonus round for this long.
const LYNX_BONUS_WINDOW := 3.0
# Apex stacks bonus damage on one locked target until the lock lapses or switches.
const APEX_STACK_BONUS := 0.25
const APEX_MAX_STACKS := 3
const APEX_LOCK_WINDOW := 4.0
# Soft aim-assist for long-range guns: within this half-angle the crosshair is
# eligible to be guided onto an enemy, sliding further the closer it is centred.
const AIM_ASSIST_CONE := 0.975
const AIM_ASSIST_PULL := 0.75

var HUB_PADS: Array = [Vector3(-48.0, 1.0, 0.0), Vector3(48.0, 1.0, 0.0)]
var SPAWNS: Array = [Vector3(0.0, 0.0, 96.0), Vector3(0.0, 0.0, -96.0)]

var time := 0.0
var over := false
var winner := -1
var end_reason := ""
var scores := [0.0, 0.0]
var units: Array[Dictionary] = []
var hub_active := false
var hub_pad := 0
var hub_pos := Vector3.ZERO
var carrier := -1
var capture_progress := 0.0
var capturing := -1
var contested := false
# Per-drone seconds spent inside the capture ring; the longest-standing drone
# owns the channel, so stacking teammates speeds it up without stealing it.
var _hub_stay: Dictionary = {}
# Static world solids (AABBs) registered by the scene; drones collide as spheres
# sized to include their mounted weapons.
var obstacles: Array = []
var _obstacle_grid: Dictionary = {}
# Equipped drones still waiting to deploy; they keep a team alive through wipes.
var reserves := [0, 0]
var _rng := RandomNumberGenerator.new()
var _next_uid := 0
var events: Array[Dictionary] = []

func _init(seed_value: int = 1) -> void:
	_rng.seed = seed_value

func add_unit(team: int, drone_id: String, template: Dictionary, is_player: bool = false) -> int:
	var weapons: Array[Dictionary] = []
	for w in template.get("weapons", []):
		weapons.append({
			"id": String(w.get("id", "")),
			"damage": float(w.get("damage", 0)),
			"fire_rate": float(w.get("fire_rate", 1)),
			"mag": int(w.get("mag", 1)),
			"reload": float(w.get("reload", 1)),
			"range_m": float(w.get("range_m", 10)),
			"falloff": float(w.get("falloff", 0)),
			"ammo": int(w.get("mag", 1)),
			"cooldown": 0.0,
			"reload_left": 0.0,
			"bonus_left": 0.0,
			"is_bonus": false,
		})
	var uid := _next_uid
	_next_uid += 1
	units.append({
		"uid": uid,
		"team": team,
		"drone_id": drone_id,
		"is_player": is_player,
		"playstyle": String(template.get("playstyle", "skirmisher")),
		"pos": Vector3(template.get("x", 0.0), template.get("y", 6.0), template.get("z", 0.0)),
		"yaw": float(template.get("yaw", 0.0)),
		"pitch": 0.0,
		"max_hp": float(template.get("hp", 100)),
		"hp": float(template.get("hp", 100)),
		"speed": float(template.get("speed", 10)),
		"radius": float(template.get("radius", 1.2)),
		"alive": true,
		"weapons": weapons,
		"ability_id": String(template.get("ability_id", "")),
		"ability_duration": float(template.get("ability_duration", 0)),
		"ability_cooldown": float(template.get("ability_cooldown", 0)),
		"ability_left": 0.0,
		"ability_cd_left": 0.0,
		"shield": 0.0,
		"shield_cd_pending": false,
		"kills": 0,
		"deaths": 0,
		"assists": 0,
		"damage_dealt": 0.0,
		"hold_seconds": 0.0,
		"alive_seconds": 0.0,
		"recent_damage": {},
		"bond_uid": -1,
		"deadeye_ready": false,
		"apex_lock_uid": -1,
		"apex_stacks": 0,
		"apex_lock_time": -1000.0,
	})
	return uid

func unit(uid: int) -> Dictionary:
	for u in units:
		if int(u.uid) == uid:
			return u
	return {}

func player_unit() -> Dictionary:
	for u in units:
		if u.is_player and u.alive:
			return u
	return {}

func living(team: int) -> int:
	var n := 0
	for u in units:
		if int(u.team) == team and u.alive:
			n += 1
	return n

func tick(delta: float, player_input: Dictionary = {}) -> void:
	if over:
		return
	time += delta
	if not hub_active and time >= HUB_SPAWN_DELAY:
		_spawn_hub()
	_update_units(delta, player_input)
	_update_hub(delta)
	_check_end()

func _spawn_hub() -> void:
	hub_active = true
	hub_pad = _rng.randi_range(0, HUB_PADS.size() - 1)
	hub_pos = HUB_PADS[hub_pad]
	carrier = -1
	capture_progress = 0.0
	capturing = -1
	_hub_stay.clear()
	events.append({"kind": "hub_spawn", "pad": hub_pad})

func _update_units(delta: float, player_input: Dictionary) -> void:
	for u in units:
		if not u.alive:
			continue
		u.alive_seconds = float(u.alive_seconds) + delta
		_tick_ability(u, delta)
		_tick_weapons(u, delta)
		if u.is_player:
			_apply_player(u, player_input, delta)
			var fire := bool(player_input.get("fire", false))
			var focus: Vector3 = player_input.get("aim_point", Vector3.ZERO)
			var has_focus: bool = player_input.has("aim_point")
			_fire(u, delta, fire or bool(player_input.get("fire_left", false)), fire or bool(player_input.get("fire_right", false)), focus, has_focus)
		else:
			_apply_bot(u, delta)
			_fire(u, delta, true, true)

func _tick_ability(u: Dictionary, delta: float) -> void:
	if u.ability_left > 0.0:
		if u.ability_id == "vesper" and not _repair_link_tick(u, delta):
			_end_ability(u)
			return
		u.ability_left = maxf(0.0, u.ability_left - delta)
		if u.ability_left == 0.0:
			_end_ability(u)
		return
	if u.ability_cd_left > 0.0:
		u.ability_cd_left = maxf(0.0, u.ability_cd_left - delta)

func _end_ability(u: Dictionary) -> void:
	# Duration finished: the cooldown spiral starts only now.
	u.ability_left = 0.0
	var ability := String(u.ability_id)
	match ability:
		"aegis":
			u.shield = 0.0
		"falcon":
			u.deadeye_ready = true
	u.bond_uid = -1
	u.ability_cd_left = u.ability_cooldown
	events.append({"kind": "ability_end", "uid": int(u.uid), "ability": ability})

func _repair_link_tick(u: Dictionary, delta: float) -> bool:
	var heal := REPAIR_HPS * delta
	u.hp = minf(float(u.max_hp), float(u.hp) + heal)
	if int(u.bond_uid) == -1:
		return true
	var ally := unit(int(u.bond_uid))
	if ally.is_empty() or not ally.alive or u.pos.distance_to(ally.pos) > REPAIR_RANGE:
		return false
	ally.hp = minf(float(ally.max_hp), float(ally.hp) + heal)
	return true

func _nearest_ally_uid(u: Dictionary) -> int:
	var best := -1
	var best_d := INF
	for e in units:
		if int(e.uid) == int(u.uid) or not e.alive or int(e.team) != int(u.team):
			continue
		var d: float = u.pos.distance_to(e.pos)
		if d < best_d:
			best_d = d
			best = int(e.uid)
	return best

func trigger_ability(uid: int) -> void:
	var u := unit(uid)
	if u.is_empty() or not u.alive or u.ability_id == "" or u.ability_cd_left > 0.0 or u.ability_left > 0.0:
		return
	if u.ability_duration > 0.0:
		u.ability_left = u.ability_duration
		match u.ability_id:
			"aegis":
				u.shield = 0.5 * u.max_hp
			"vesper":
				u.bond_uid = _nearest_ally_uid(u)
	else:
		# Instant abilities skip straight to cooldown.
		u.ability_cd_left = u.ability_cooldown
	events.append({"kind": "ability", "uid": uid, "ability": u.ability_id})

func trigger_reload(uid: int, side: int = -1) -> void:
	var u := unit(uid)
	if u.is_empty() or not u.alive:
		return
	var started := false
	for i in u.weapons.size():
		if side != -1 and i != side:
			continue
		var w: Dictionary = u.weapons[i]
		if w.reload_left <= 0.0 and int(w.ammo) < int(w.mag):
			w.reload_left = float(w.reload)
			started = true
	if started:
		events.append({"kind": "reload", "uid": uid})

func _speed_of(u: Dictionary) -> float:
	var s: float = u.speed
	if u.ability_id == "sparrow" and u.ability_left > 0.0:
		s *= 1.3
	elif u.ability_id == "falcon" and u.ability_left > 0.0:
		s *= DEADEYE_SPEED
	return s

func _damage_mult(u: Dictionary) -> float:
	if u.ability_id == "hornet" and u.ability_left > 0.0:
		return 1.07
	return 1.0

func _rate_mult(u: Dictionary) -> float:
	return 1.07 if (u.ability_id == "hornet" and u.ability_left > 0.0) else 1.0

func _apply_player(u: Dictionary, input: Dictionary, delta: float) -> void:
	u.yaw = float(input.get("yaw", u.yaw))
	u.pitch = clampf(float(input.get("pitch", u.pitch)), -0.9, 0.9)
	var move: Vector2 = input.get("move", Vector2.ZERO)
	_move(u, move, delta)
	if input.get("ability", false):
		trigger_ability(int(u.uid))
	if input.get("reload", false):
		trigger_reload(int(u.uid))
	if input.get("reload_left", false):
		trigger_reload(int(u.uid), 0)
	if input.get("reload_right", false):
		trigger_reload(int(u.uid), 1)

func _apply_bot(u: Dictionary, delta: float) -> void:
	var style := String(u.get("playstyle", "skirmisher"))
	var target := _bot_target(u, style)
	if target.is_empty():
		_move(u, Vector2.ZERO, delta)
		return
	var to: Vector3 = target.pos - u.pos
	var flat := Vector2(to.x, to.z)
	var dist := flat.length()
	# Always face the chosen target so guns converge on it, even while repositioning.
	u.yaw = atan2(-to.x, -to.z)
	u.pitch = clampf(atan2(to.y, maxf(dist, 0.001)), -0.6, 0.6)
	var low := float(u.hp) < 0.3 * float(u.max_hp)
	var stop := _bot_stop_distance(u, style)
	var move := Vector2.ZERO
	# Self-preservation: hurt bots break off and back away (rushers never do).
	if low and style != "rusher":
		move = Vector2(0, -1.0)
	elif style == "sniper":
		# Kite: hold near max gun range, back off if the enemy crowds in.
		if dist < stop * 0.7:
			move = Vector2(0, -1.0)
		elif dist > stop:
			move = Vector2(0, 1.0)
	elif style == "skirmisher":
		if dist > stop:
			move = Vector2(0, 1.0)
		elif dist < stop * 0.5:
			move = Vector2(0, -0.6)
		else:
			# Orbit the target at firing range instead of trading head-on.
			move = Vector2(1.0 if int(u.uid) % 2 == 0 else -1.0, 0.25)
	else:
		# Rusher and capturer press in to their (short) engagement distance.
		if dist > stop:
			move = Vector2(0, 1.0)
		elif dist < stop * 0.5:
			move = Vector2(0, -0.4)
	_move(u, move, delta)
	if u.ability_id != "" and u.ability_cd_left == 0.0 and u.ability_left == 0.0:
		var engage := 25.0
		match style:
			"rusher": engage = 16.0
			"sniper": engage = 34.0
			"capturer": engage = 20.0
		if dist < engage or low:
			trigger_ability(int(u.uid))

func _bot_stop_distance(u: Dictionary, style: String) -> float:
	# A capturer runs a free hub down first; otherwise everyone fights at range.
	if hub_active and carrier == -1 and style == "capturer" and not _own_team_carrier(u):
		return CAPTURE_RADIUS * 0.5
	var best := 20.0
	for w in u.weapons:
		best = maxf(best, float(w.range_m))
	match style:
		"rusher": return minf(10.0, best * 0.4)
		"sniper": return best * 0.85
		_: return best * 0.6

func _own_team_carrier(u: Dictionary) -> bool:
	return carrier != -1 and int(unit(carrier).get("team", -1)) == int(u.team)

func _bot_target(u: Dictionary, style: String) -> Dictionary:
	# The nearest-enemy scan is O(n) per bot per tick; cache the pick for a short
	# window and re-scan immediately when the special (hub/carrier) phase changes
	# or the cached target dies / cloaks, so bot behaviour is effectively unchanged.
	var sig := _bot_target_sig()
	var cached: Variant = u.get("_tgt")
	if cached != null and sig == int(u.get("_tgt_sig", -999)) \
			and (time - float(u.get("_tgt_t", -100.0))) < 0.15 and _bot_target_valid(cached):
		return cached
	var fresh := _bot_target_scan(u, style)
	u["_tgt"] = fresh
	u["_tgt_t"] = time
	u["_tgt_sig"] = sig
	return fresh

func _bot_target_sig() -> int:
	return (1 if hub_active else 0) * 1024 + (carrier + 1)

func _bot_target_valid(t: Dictionary) -> bool:
	if t.has("uid"):
		if not bool(t.get("alive", false)):
			return false
		if String(t.get("ability_id", "")) == "phantom" and float(t.get("ability_left", 0.0)) > 0.0:
			return false
	return true

func _bot_target_scan(u: Dictionary, style: String) -> Dictionary:
	# 1. A live enemy carrier is the highest-value target for every playstyle:
	#    killing it drops the hub and stops the enemy clock.
	if hub_active and carrier != -1:
		var c := unit(carrier)
		if int(c.team) != int(u.team):
			return c
	# 2. Capturers run an uncontested hub; other styles hunt enemies first.
	if hub_active and carrier == -1 and style == "capturer" and not _own_team_carrier(u):
		return {"pos": hub_pos}
	var foe := _best_enemy(u)
	if not foe.is_empty():
		return foe
	if hub_active:
		return {"pos": hub_pos}
	return {}

func _best_enemy(u: Dictionary) -> Dictionary:
	# Scored pick, not just nearest: closing distance is good, but finishing a
	# wounded drone is better, so low-HP targets pull the score down.
	var best: Dictionary = {}
	var best_score := INF
	for e in units:
		if not e.alive or int(e.team) == int(u.team):
			continue
		if e.ability_id == "phantom" and e.ability_left > 0.0:
			continue  # cloaked drones are invisible to enemy targeting
		var d: float = u.pos.distance_to(e.pos)
		var hp_frac: float = clampf(float(e.hp) / maxf(float(e.max_hp), 1.0), 0.0, 1.0)
		var score: float = d + hp_frac * 45.0
		if score < best_score:
			best_score = score
			best = e
	return best

func _move(u: Dictionary, move: Vector2, delta: float) -> void:
	if move.length() > 1.0:
		move = move.normalized()
	var forward := Vector3(0, 0, -1).rotated(Vector3.RIGHT, u.pitch).rotated(Vector3.UP, u.yaw)
	var right := Vector3(1, 0, 0).rotated(Vector3.UP, u.yaw)
	var dir := right * move.x + forward * move.y
	if dir.length() > 0.001:
		u.pos += dir.normalized() * _speed_of(u) * delta
	u.pos.x = clampf(u.pos.x, -BOUNDS.x, BOUNDS.x)
	u.pos.z = clampf(u.pos.z, -BOUNDS.y, BOUNDS.y)
	u.pos.y = clampf(u.pos.y, ALT_MIN, ALT_MAX)
	_collide(u)

func rebuild_obstacle_grid() -> void:
	_obstacle_grid.clear()
	for i in obstacles.size():
		var box: AABB = obstacles[i]
		var from := Vector2i(floori(box.position.x / OBSTACLE_CELL), floori(box.position.z / OBSTACLE_CELL))
		var to := Vector2i(floori(box.end.x / OBSTACLE_CELL), floori(box.end.z / OBSTACLE_CELL))
		for z in range(from.y, to.y + 1):
			for x in range(from.x, to.x + 1):
				var key := Vector2i(x, z)
				if not _obstacle_grid.has(key):
					_obstacle_grid[key] = []
				_obstacle_grid[key].append(i)

func _collide(u: Dictionary) -> void:
	var r: float = u.radius
	if _obstacle_grid.is_empty():
		for box in obstacles:
			_push_out(u, box, r)
	else:
		var indices: Array[int] = []
		var from := Vector2i(floori((u.pos.x - r) / OBSTACLE_CELL), floori((u.pos.z - r) / OBSTACLE_CELL))
		var to := Vector2i(floori((u.pos.x + r) / OBSTACLE_CELL), floori((u.pos.z + r) / OBSTACLE_CELL))
		for z in range(from.y, to.y + 1):
			for x in range(from.x, to.x + 1):
				for index in _obstacle_grid.get(Vector2i(x, z), []):
					indices.append(index)
		indices.sort()
		var previous := -1
		for index in indices:
			if index != previous:
				_push_out(u, obstacles[index], r)
			previous = index
	if hub_active and carrier == -1:
		_push_out(u, AABB(Vector3(hub_pos.x - 1.1, hub_pos.y, hub_pos.z - 1.1), Vector3(2.2, 1.6, 2.2)), r)
	u.pos.y = clampf(u.pos.y, ALT_MIN, ALT_MAX)

func _push_out(u: Dictionary, box: AABB, r: float) -> void:
	var closest := Vector3(
		clampf(u.pos.x, box.position.x, box.end.x),
		clampf(u.pos.y, box.position.y, box.end.y),
		clampf(u.pos.z, box.position.z, box.end.z))
	var away: Vector3 = u.pos - closest
	var dist := away.length()
	if dist > 0.0001:
		if dist < r:
			u.pos = closest + away / dist * r
		return
	# Center inside the box: eject through the nearest face. Grounded structures
	# never eject downward, or drones would be pushed under the arena floor.
	var dx := minf(u.pos.x - box.position.x, box.end.x - u.pos.x)
	var dz := minf(u.pos.z - box.position.z, box.end.z - u.pos.z)
	var up: float = box.end.y - u.pos.y
	var down: float = u.pos.y - box.position.y if box.position.y > 0.01 else INF
	var least := minf(minf(dx, dz), minf(up, down))
	if least == dx:
		u.pos.x = box.position.x - r if (u.pos.x - box.position.x) < (box.end.x - u.pos.x) else box.end.x + r
	elif least == dz:
		u.pos.z = box.position.z - r if (u.pos.z - box.position.z) < (box.end.z - u.pos.z) else box.end.z + r
	elif least == up:
		u.pos.y = box.end.y + r
	else:
		u.pos.y = box.position.y - r

func _tick_weapons(u: Dictionary, delta: float) -> void:
	for w in u.weapons:
		if w.is_bonus and w.reload_left <= 0.0:
			# A held bonus round decays on its own clock; when the window lapses the
			# gun forfeits it and falls back to reload.
			w.bonus_left = maxf(0.0, float(w.bonus_left) - delta)
			if w.bonus_left == 0.0:
				w.is_bonus = false
				w.ammo = 0
				w.reload_left = float(w.reload)
		if w.reload_left > 0.0:
			w.reload_left = maxf(0.0, w.reload_left - delta)
			if w.reload_left == 0.0:
				w.ammo = int(w.mag)
		elif w.cooldown > 0.0:
			w.cooldown = maxf(0.0, w.cooldown - delta)

func _fire(u: Dictionary, delta: float, left_on: bool, right_on: bool, focus: Vector3 = Vector3.ZERO, use_focus := false) -> void:
	var forward := Vector3(0, 0, -1).rotated(Vector3.RIGHT, u.pitch).rotated(Vector3.UP, u.yaw)
	var right := Vector3(1, 0, 0).rotated(Vector3.UP, u.yaw)
	var up := right.cross(forward)
	for i in u.weapons.size():
		var w: Dictionary = u.weapons[i]
		if not (left_on if i == 0 else right_on):
			continue
		if w.cooldown > 0.0 or w.reload_left > 0.0 or w.ammo <= 0:
			continue
		var range_m := float(w.range_m)
		# Shots leave the weapon muzzle on the firing side, not the hull center.
		var origin: Vector3 = u.pos + right * ((-0.45 if i == 0 else 0.45) * float(u.radius)) + forward * (0.6 * float(u.radius))
		# When the scene supplies a crosshair focus, angle each muzzle toward it so the
		# side-offset barrels converge on the aim spot instead of firing parallel and whiffing.
		var shot_dir: Vector3 = ((focus - origin).normalized() if use_focus and focus.distance_squared_to(origin) > 0.0001 else forward)
		var deadeye := DEADEYE_MULT if u.deadeye_ready else 1.0
		var ends: Array[Vector3] = []
		var primary_uid := -1
		var primary_crit := false
		var shot_stacks := 0
		var flanked := false
		var used_bonus := bool(w.is_bonus)
		var grants_bonus := false
		if String(w.id).begins_with("breaker"):
			# Shotgun: a deterministic pellet cone; each pellet hits independently.
			var pellets := 6
			var per_pellet := float(w.damage) / float(pellets)
			for k in pellets:
				var a := float(k) * 2.39996323
				var spread := 0.06 * sqrt((float(k) + 0.5) / float(pellets))
				var dir := (shot_dir + right * (cos(a) * spread) + up * (sin(a) * spread)).normalized()
				var hit := _ray_hit(origin, dir, range_m, u)
				ends.append(hit.point)
				if int(hit.uid) != -1:
					var target := unit(int(hit.uid))
					var falloff: float = clampf(u.pos.distance_to(target.pos) / maxf(range_m, 0.001), 0.0, 1.0)
					var crit := _is_crit(u, target)
					_damage(target, per_pellet * deadeye * _damage_mult(u) * (1.0 - float(w.falloff) * falloff) * (1.2 if crit else 1.0), u, crit)
					if primary_uid == -1:
						primary_uid = int(hit.uid)
						primary_crit = crit
		else:
			var hit := _ray_hit(origin, shot_dir, range_m, u)
			ends.append(hit.point)
			primary_uid = int(hit.uid)
			if primary_uid != -1:
				var target := unit(primary_uid)
				var falloff: float = clampf(u.pos.distance_to(target.pos) / maxf(range_m, 0.001), 0.0, 1.0)
				var crit := _is_crit(u, target)
				primary_crit = crit
				var amount := float(w.damage) * deadeye * _damage_mult(u) * (1.0 - float(w.falloff) * falloff) * (1.2 if crit else 1.0)
				if String(w.id).begins_with("apex"):
					shot_stacks = _apex_stack(u, target)
					amount *= 1.0 + shot_stacks * APEX_STACK_BONUS
				_damage(target, amount, u, crit)
				# A Lynx round landing off the flank opens a short follow-up window.
				if crit and String(w.id).begins_with("lynx") and not used_bonus:
					flanked = true
					grants_bonus = true
		# Snapshot empowerment before the arm is consumed on a connect.
		var empowered := bool(u.deadeye_ready) and primary_uid != -1
		if u.deadeye_ready and primary_uid != -1:
			u.deadeye_ready = false
		w.ammo = int(w.ammo) - 1
		w.cooldown = 1.0 / (float(w.fire_rate) * _rate_mult(u))
		if grants_bonus:
			# Hold the gun on one bonus round for the window instead of reloading.
			w.ammo = 1
			w.is_bonus = true
			w.bonus_left = LYNX_BONUS_WINDOW
		elif w.ammo <= 0:
			w.is_bonus = false
			w.bonus_left = 0.0
			w.reload_left = float(w.reload)
		events.append({"kind": "shot", "from": int(u.uid), "to": primary_uid, "weapon": String(w.id), "side": i, "origin": origin, "ends": ends, "crit": primary_crit, "stacks": shot_stacks, "flanked": flanked, "empowered": empowered, "bonus": used_bonus})

func _apex_stack(u: Dictionary, target: Dictionary) -> int:
	# Consecutive hits on one target stack up; switching targets or letting the
	# lock lapse resets to a clean first shot.
	if int(u.apex_lock_uid) == int(target.uid) and time - float(u.apex_lock_time) <= APEX_LOCK_WINDOW:
		u.apex_stacks = mini(int(u.apex_stacks) + 1, APEX_MAX_STACKS)
	else:
		u.apex_lock_uid = int(target.uid)
		u.apex_stacks = 0
	u.apex_lock_time = time
	return int(u.apex_stacks)

# Resolve the world point a crosshair ray hits (nearest enemy drone or map solid)
# so the scene can hand the player's muzzle fire a convergence focus.
func aim_point(origin: Vector3, dir: Vector3, shooter_uid: int, max_dist: float) -> Vector3:
	var s := unit(shooter_uid)
	if s.is_empty():
		return origin + dir * max_dist
	return _ray_hit(origin, dir, max_dist, s).point

# Soft aim-assist: bias a raw crosshair world point toward the best-aligned enemy
# inside a narrow cone. Guides only when already roughly on target, so it rewards
# aim instead of replacing it. Returns raw unchanged when nothing qualifies.
func assist_aim(shooter_uid: int, raw: Vector3, strength: float) -> Vector3:
	var s := unit(shooter_uid)
	if s.is_empty() or strength <= 0.0:
		return raw
	var aim: Vector3 = raw - s.pos
	if aim.length_squared() < 0.0001:
		return raw
	aim = aim.normalized()
	var best: Dictionary = {}
	var best_dot := AIM_ASSIST_CONE
	for e in units:
		if not bool(e.alive) or int(e.team) == int(s.team) or int(e.uid) == int(s.uid):
			continue
		if String(e.ability_id) == "phantom" and float(e.ability_left) > 0.0:
			continue
		var to_e: Vector3 = e.pos - s.pos
		var dist := to_e.length()
		if dist < 0.001:
			continue
		var dot: float = aim.dot(to_e / dist)
		if dot > best_dot:
			best_dot = dot
			best = e
	if best.is_empty():
		return raw
	var t := clampf((best_dot - AIM_ASSIST_CONE) / (1.0 - AIM_ASSIST_CONE), 0.0, 1.0)
	var bp: Vector3 = best.pos
	return raw.lerp(bp, strength * AIM_ASSIST_PULL * t)

# Nearest drone sphere or map solid along the aim ray; drones get a slightly
# generous hit sphere so muzzle offset doesn't make point-blank shots whiff.
func _ray_hit(origin: Vector3, dir: Vector3, max_dist: float, shooter: Dictionary) -> Dictionary:
	var best_t := max_dist
	var hit_uid := -1
	for e in units:
		if not e.alive or int(e.team) == int(shooter.team) or int(e.uid) == int(shooter.uid):
			continue
		if e.ability_id == "phantom" and e.ability_left > 0.0:
			continue
		var oc: Vector3 = e.pos - origin
		var r := float(e.radius) * 1.15
		var tca := oc.dot(dir)
		var d2 := oc.length_squared() - tca * tca
		if d2 > r * r:
			continue
		if tca < 0.0 and oc.length_squared() > r * r:
			continue
		var t := 0.0 if tca <= 0.0 else maxf(0.0, tca - sqrt(r * r - d2))
		if t < best_t:
			best_t = t
			hit_uid = int(e.uid)
	if not _obstacle_grid.is_empty():
		var steps := int(ceil(best_t / 2.0))
		for s in range(1, steps + 1):
			var p := origin + dir * (best_t * float(s) / float(steps))
			var key := Vector2i(floori(p.x / OBSTACLE_CELL), floori(p.z / OBSTACLE_CELL))
			for idx in _obstacle_grid.get(key, []):
				var box: AABB = obstacles[idx]
				if box.has_point(p):
					return {"point": p, "uid": -1}
	return {"point": origin + dir * best_t, "uid": hit_uid}

# Side/back hits crit: attacker outside the target's +-50 deg front cone.
func _is_crit(shooter: Dictionary, target: Dictionary) -> bool:
	var to_src: Vector3 = (shooter.pos - target.pos).normalized()
	var facing := Vector3(0, 0, -1).rotated(Vector3.UP, float(target.yaw))
	return facing.dot(to_src) < 0.64

func _damage(target: Dictionary, amount: float, source: Dictionary, crit := false) -> void:
	if amount <= 0.0 or not target.alive:
		return
	events.append({"kind": "hit", "uid": int(target.uid), "from": int(source.uid), "amount": amount, "crit": crit})
	if not source.is_empty() and source.has("damage_dealt"):
		source.damage_dealt = float(source.damage_dealt) + amount
	target.recent_damage[int(source.uid)] = time
	if target.shield > 0.0:
		var absorbed: float = minf(target.shield, amount)
		target.shield -= absorbed
		amount -= absorbed
		if target.shield <= 0.0:
			target.shield = 0.0
			target.ability_left = 0.0
			target.ability_cd_left = target.ability_cooldown
	if amount > 0.0:
		target.hp -= amount
	if target.hp <= 0.0:
		target.hp = 0.0
		target.alive = false
		source.kills = int(source.kills) + 1
		target.deaths = int(target.deaths) + 1
		for key in target.recent_damage.keys():
			var other := int(key)
			if other == int(source.uid) or time - float(target.recent_damage[key]) > ASSIST_WINDOW:
				continue
			var helper := unit(other)
			if not helper.is_empty() and int(helper.team) != int(target.team):
				helper.assists = int(helper.assists) + 1
		target.recent_damage.clear()
		events.append({"kind": "kill", "uid": int(target.uid), "by": int(source.uid)})
		if carrier == int(target.uid):
			_drop_hub()

func _drop_hub() -> void:
	carrier = -1
	capturing = -1
	capture_progress = 0.0
	_hub_stay.clear()
	hub_pad = _rng.randi_range(0, HUB_PADS.size() - 1)
	hub_pos = HUB_PADS[hub_pad]
	events.append({"kind": "hub_drop", "pad": hub_pad})

func _update_hub(delta: float) -> void:
	if not hub_active:
		return
	if carrier != -1:
		var c := unit(carrier)
		if c.is_empty() or not c.alive:
			_drop_hub()
			return
		hub_pos = c.pos
		c.hold_seconds = float(c.hold_seconds) + delta
		scores[int(c.team)] += SCORE_RATE * delta
		return
	var in_radius: Array[Dictionary] = []
	for u in units:
		if u.alive and Vector2(u.pos.x - hub_pos.x, u.pos.z - hub_pos.z).length() <= CAPTURE_RADIUS:
			in_radius.append(u)
	contested = false
	if in_radius.is_empty():
		capturing = -1
		capture_progress = 0.0
		return
	var team: int = int(in_radius[0].team)
	var team_count: Dictionary = {}
	for u in in_radius:
		var t := int(u.team)
		if t != team:
			contested = true
		team_count[t] = int(team_count.get(t, 0)) + 1
	if contested:
		return
	# Teammates in the ring speed the channel instead of blocking it.
	var speed: float = 1.0 + 0.5 * float(int(team_count[team]) - 1)
	var present: Dictionary = {}
	for u in in_radius:
		var uid := int(u.uid)
		present[uid] = true
		_hub_stay[uid] = float(_hub_stay.get(uid, 0.0)) + delta * speed
	for uid in _hub_stay.keys():
		if not present.has(uid):
			_hub_stay.erase(uid)
	var channeler: Dictionary = in_radius[0]
	var best: float = -1.0
	for u in in_radius:
		var stayed: float = float(_hub_stay.get(int(u.uid), 0.0))
		if stayed > best:
			best = stayed
			channeler = u
	capturing = int(channeler.uid)
	capture_progress = best
	if capture_progress >= CAPTURE_TIME:
		carrier = int(channeler.uid)
		capture_progress = 0.0
		capturing = -1
		_hub_stay.clear()
		events.append({"kind": "hub_captured", "uid": carrier, "team": team})

func _check_end() -> void:
	for t in 2:
		if scores[t] >= TARGET_SCORE:
			_finish(t, "score")
			return
	if living(TEAM_PLAYER) + int(reserves[0]) == 0 and living(TEAM_ENEMY) + int(reserves[1]) == 0:
		_finish(-1, "wipe")
		return
	if living(TEAM_ENEMY) + int(reserves[1]) == 0:
		_finish(TEAM_PLAYER, "wipe")
		return
	if living(TEAM_PLAYER) + int(reserves[0]) == 0:
		_finish(TEAM_ENEMY, "wipe")
		return
	if time >= MATCH_DURATION:
		if scores[0] > scores[1]:
			_finish(TEAM_PLAYER, "time")
		elif scores[1] > scores[0]:
			_finish(TEAM_ENEMY, "time")
		else:
			_finish(-1, "draw")

func _finish(team: int, reason: String) -> void:
	over = true
	winner = team
	end_reason = reason
	events.append({"kind": "end", "winner": team, "reason": reason})
