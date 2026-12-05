extends Node

signal inventory_changed

const STATE_LOCKED := 0
const STATE_READY := 1
const STATE_DESTROYED := 2

const MAX_DRONES := 4
const SIDE_LEFT := -1
const SIDE_RIGHT := 1
const AIM_STYLES := ["cross", "dot", "ring"]
const AVATARS := [
	{"file": "veteran_pilot_cutout.png", "label": "VETERAN PILOT"},
	{"file": "elegant_pilot_cutout.png", "label": "ELEGANT PILOT"},
	{"file": "racer_girl_cutout.png", "label": "RACER GIRL"},
	{"file": "cute_girl_simple_cutout.png", "label": "SWEETHEART"},
	{"file": "engineer_boy_cutout.png", "label": "ENGINEER"},
	{"file": "inventor_red_curly_v2_cutout.png", "label": "INVENTOR"},
	{"file": "hacker_bearded_cutout_v2.png", "label": "HACKER"},
	{"file": "hacker_female_cutout.png", "label": "HACKER ESS"},
	{"file": "hacker_halfface_cutout.png", "label": "HALFFACE"},
	{"file": "hacker_visor_cutout.png", "label": "VISOR"},
	{"file": "pf_delivery_girl.png", "label": "COURIER"},
	{"file": "pf_farmer.png", "label": "FARMER"},
	{"file": "pf_skater.png", "label": "SKATER"},
	{"file": "pf_villain.png", "label": "VILLAIN"},
]
const DroneCatalog := preload("res://src/core/DroneCatalog.gd")
const SYSTEMS := [3, 5, 7, 9]
const CHASSIS_LIMITS := {
	"low": {3: 8, 5: 12, 7: 16, 9: 24},
	"high": {3: 12, 5: 16, 7: 24, 9: 32},
}

const PRODUCTS := {
	"sparrow": {"name": "SPARROW", "role": "Attacker", "price": 2500, "currency": "coins", "description": "Attacker Low carrier. Balanced speed, armor and firepower for any mission."},
	"hornet": {"name": "HORNET", "role": "Attacker", "price": 25, "currency": "gems", "description": "Attacker Low carrier. Fast, fragile and built to press the attack."},
	"aegis": {"name": "AEGIS", "role": "Defender", "price": 10000, "currency": "coins", "description": "Defender High carrier. Heavy armor that holds the line under fire."},
	"striker": {"name": "STRIKER KNT-4", "role": "Striker", "price": 750, "currency": "coins", "description": "Mid-range weapon with a basic fire rate and a 40-round magazine. Each copy uses 4 chassis points; a pair uses 8."},
	"striker_knt6": {"name": "STRIKER KNT-6", "role": "Striker", "price": 1500, "currency": "coins", "alt_price": 10, "alt_currency": "gems", "description": "Generation 2 Striker. Harder-hitting mid-range fire. Each copy uses 6 chassis points; a pair uses 12."},
	"breaker": {"name": "BREAKER VOLT-4", "role": "Breaker", "price": 1500, "currency": "coins", "alt_price": 10, "alt_currency": "gems", "description": "Close-range burst weapon with an 8-round magazine. Each copy uses 4 chassis points; a pair uses 8."},
	"breaker_volt6": {"name": "BREAKER VOLT-6", "role": "Breaker", "price": 3000, "currency": "coins", "alt_price": 20, "alt_currency": "gems", "description": "Generation 3 Breaker. Heavier close-range burst. Each copy uses 6 chassis points; a pair uses 12."},
	"vesper": {"name": "VESPER", "role": "Support", "price": 6000, "currency": "coins", "alt_price": 30, "alt_currency": "gems", "description": "Support Low carrier. Tethers a healing bond to one ally drone."},
	"falcon": {"name": "FALCON", "role": "Attacker", "price": 9000, "currency": "coins", "alt_price": 45, "alt_currency": "gems", "description": "Attacker High carrier. Charges a devastating long-range shot."},
	"phantom": {"name": "PHANTOM", "role": "Scout", "price": 9000, "currency": "coins", "alt_price": 45, "alt_currency": "gems", "description": "Scout High carrier. Fades pale and slips out of enemy sight."},
	"apex_apx6": {"name": "APEX APX-6", "role": "Apex", "price": 3500, "currency": "coins", "alt_price": 25, "alt_currency": "gems", "description": "Generation 3 Sniper. Lock-on finisher that stacks damage on one target. Each copy uses 6 chassis points; a pair uses 12."},
	"apex_apx8": {"name": "APEX APX-8", "role": "Apex", "price": 5500, "currency": "coins", "alt_price": 35, "alt_currency": "gems", "description": "Generation 4 Sniper. Harder-hitting lock-on stack. Each copy uses 8 chassis points; a pair uses 16."},
	"apex_apx12": {"name": "APEX APX-12", "role": "Apex", "price": 8000, "currency": "coins", "alt_price": 50, "alt_currency": "gems", "description": "Generation 5 Sniper. Heaviest Apex bolt. Each copy uses 12 chassis points; a pair uses 24."},
	"lynx_lnx8": {"name": "LYNX LNX-8", "role": "Lynx", "price": 5500, "currency": "coins", "alt_price": 35, "alt_currency": "gems", "description": "Generation 4 Sniper. A flank hit opens a 3 s bonus shot. Each copy uses 8 chassis points; a pair uses 16."},
	"lynx_lnx12": {"name": "LYNX LNX-12", "role": "Lynx", "price": 8000, "currency": "coins", "alt_price": 50, "alt_currency": "gems", "description": "Generation 5 Sniper. Harder-hitting Lynx bonus shot. Each copy uses 12 chassis points; a pair uses 24."},
	"lynx_lnx16": {"name": "LYNX LNX-16", "role": "Lynx", "price": 12000, "currency": "coins", "alt_price": 70, "alt_currency": "gems", "description": "Generation 6 Sniper. Top-tier blindside bonus shot. Each copy uses 16 chassis points; a pair uses 32."},
}

const STAGE_COUNT := 5
const STAGE_COSTS := {
	"drone": {1: [125, 250, 500, 750, 1000], 2: [150, 300, 600, 1000, 1200], 3: [180, 360, 720, 1200, 1500]},
	"weapon": {1: [75, 150, 300, 450, 600], 2: [100, 200, 400, 650, 800], 3: [150, 300, 600, 900, 1200], 4: [200, 400, 800, 1200, 1600], 5: [260, 520, 1000, 1500, 2000], 6: [320, 640, 1200, 1800, 2400]},
}
const SYSTEM_GEMS := {
	"drone": {1: [20, 45, 65], 2: [45, 70, 120], 3: [70, 110, 160]},
	"weapon": {1: [10, 25, 40], 2: [25, 50, 85], 3: [40, 75, 120], 4: [55, 95, 150], 5: [70, 120, 185], 6: [90, 150, 220]},
}
const STAGE_BLOCK_MULT := [1.0, 2.0, 3.0]
const REWARD_DRONES := ["sparrow", "hornet", "aegis", "vesper", "falcon", "phantom"]
const GENERAL_CARDS := ["general_drone", "general_weapon"]
const STAGE_CARD_COST := 1
const CARD_MAXED_COINS := 250
const RENAME_COST := 500
const CRATE_CHOICE_THRESHOLD := 10
# Match Score splits into three point banks. Drone/Weapon Points accrue per unit
# by time-of-use (a full 300 s deployment earns the whole Match Score); every 50
# of either converts into one upgrade card for that specific unit. Crate Points
# earn at half the Match Score; every 100 converts into one crate. Banks roll
# over, keeping the remainder.
const MATCH_POINT_BASELINE := 300.0
const UNIT_POINT_CARD_COST := 50
const CRATE_POINT_COST := 100

# Display stats for the detail viewer. Speed is meters per second,
# tuned to the 80 m carrier-scale map (fastest unit crosses it in ~5 s).
const DRONE_STATS := {
	"sparrow": {"hp": 850, "speed": 12.0},
	"hornet": {"hp": 900, "speed": 16.0},
	"aegis": {"hp": 1400, "speed": 8.0},
	"vesper": {"hp": 800, "speed": 12.0},
	"falcon": {"hp": 950, "speed": 14.0},
	"phantom": {"hp": 900, "speed": 15.0},
}

const ABILITIES := {
	"sparrow": {"name": "NITRO", "effect": "+30% speed", "duration": 3, "cooldown": 8},
	"hornet": {"name": "CHARGE", "effect": "+7% weapon fire rate and damage", "duration": 4, "cooldown": 10},
	"aegis": {"name": "DOME", "effect": "Green shield at 50% of max HP", "duration": 10, "cooldown": 12, "note": "Shield drops after 10 s or when destroyed. Cooldown starts when it drops."},
	"vesper": {"name": "REPAIR LINK", "effect": "Healing bond to one ally: +35 HP/s to both for 7 s", "duration": 7, "cooldown": 12, "note": "Bond breaks if the pair drifts past 25 m."},
	"falcon": {"name": "DEADEYE", "effect": "Charge 2 s, next shot deals 150% damage", "duration": 2, "cooldown": 9, "note": "Speed drops 30% while charging."},
	"phantom": {"name": "PHASE OUT", "effect": "Cloak 5 s: fades pale and turns invisible to enemy drones", "duration": 5, "cooldown": 16, "note": "Stays mobile and cannot be targeted or hit while cloaked."},
}

# Damage per shot, shots per second, rounds per magazine, reload seconds,
# effective range in meters, and fraction of damage lost at max range.
# Within a family only damage scales per generation; reload, range, fire rate,
# magazine and falloff stay constant. Breaker (shotgun) falls off hard, Striker
# (rifle) only mildly.
const WEAPON_STATS := {
	"striker": {"range": "MID", "range_m": 75, "damage": 12, "fire_rate": 5.0, "mag": 40, "reload": 6.0, "falloff": 0.2},
	"striker_knt6": {"range": "MID", "range_m": 75, "damage": 16, "fire_rate": 5.0, "mag": 40, "reload": 6.0, "falloff": 0.2},
	"breaker": {"range": "CLOSE", "range_m": 35, "damage": 55, "fire_rate": 2.0, "mag": 8, "reload": 4.0, "falloff": 0.6},
	"breaker_volt6": {"range": "CLOSE", "range_m": 35, "damage": 70, "fire_rate": 2.0, "mag": 8, "reload": 4.0, "falloff": 0.6},
	"apex_apx6": {"range": "LONG", "range_m": 110, "damage": 90, "fire_rate": 1.1, "mag": 5, "reload": 7.0, "falloff": 0.1},
	"apex_apx8": {"range": "LONG", "range_m": 110, "damage": 110, "fire_rate": 1.1, "mag": 5, "reload": 7.0, "falloff": 0.1},
	"apex_apx12": {"range": "LONG", "range_m": 110, "damage": 130, "fire_rate": 1.1, "mag": 5, "reload": 7.0, "falloff": 0.1},
	"lynx_lnx8": {"range": "LONG", "range_m": 130, "damage": 120, "fire_rate": 0.8, "mag": 1, "reload": 5.0, "falloff": 0.1},
	"lynx_lnx12": {"range": "LONG", "range_m": 130, "damage": 150, "fire_rate": 0.8, "mag": 1, "reload": 5.0, "falloff": 0.1},
	"lynx_lnx16": {"range": "LONG", "range_m": 130, "damage": 180, "fire_rate": 0.8, "mag": 1, "reload": 5.0, "falloff": 0.1},
}
const RETIRED_PRODUCTS := ["supressor", "supressor_hrt6"]

var save_path := "user://pilot_inventory.json"
var _profile_load_failed := false
var roster: Array[Dictionary] = []
var hangar: Array[Dictionary] = []
var weapons: Array[Dictionary] = []
var pilot_name := "KAIRO VANCE"
var pilot_level := 0
var pilot_avatar := 0
var progress_points := 0
var drone_points := {"sparrow": 0, "hornet": 0, "aegis": 0, "vesper": 0, "falcon": 0, "phantom": 0}
var weapon_points := {}
var crate_points := 0
var crates := 0
var cards := {}
var coins := 5000
var gems := 0
var rename_count := 0
var stats := {"kills": 0, "deaths": 0, "wins": 0, "played": 0, "drone_matches": {}}
var pending_rewards: Array[Dictionary] = []
var hub_visits := 0
var last_match_result := ""
var graphics_tier := 2
var aim_style := "cross"
var control_scale := 1.0
var stick_scale := 1.0
var controls_swapped := false
var force_touch := -1
var music_volume := 0.25
var sound_volume := 1.0
var touch_layout: Dictionary = {}

signal tasks_changed

const DAILY_TASKS: Array[Dictionary] = [
	{"id": "login", "kind": "login", "title": "LOG IN", "target": 1.0, "reward": {"kind": "coins", "amount": 100}},
	{"id": "play2", "kind": "match", "title": "PLAY 2 MATCHES", "target": 2.0, "reward": {"kind": "coins", "amount": 150}},
	{"id": "kills10", "kind": "kill", "title": "GET 10 KILLS", "target": 10.0, "reward": {"kind": "coins", "amount": 200}},
	{"id": "win1", "kind": "win", "title": "WIN 1 MATCH", "target": 1.0, "reward": {"kind": "coins", "amount": 250}},
	{"id": "hold60", "kind": "hold", "title": "HOLD THE HUB 60S", "target": 60.0, "reward": {"kind": "gems", "amount": 2}},
]
const WEEKLY_TASKS: Array[Dictionary] = [
	{"id": "w_play10", "kind": "match", "title": "PLAY 10 MATCHES", "target": 10.0, "reward": {"kind": "coins", "amount": 400}},
	{"id": "w_win5", "kind": "win", "title": "WIN 5 MATCHES", "target": 5.0, "reward": {"kind": "coins", "amount": 500}},
	{"id": "w_kills60", "kind": "kill", "title": "GET 60 KILLS", "target": 60.0, "reward": {"kind": "coins", "amount": 600}},
	{"id": "w_hold300", "kind": "hold", "title": "HOLD THE HUB 300S", "target": 300.0, "reward": {"kind": "gems", "amount": 5}},
	{"id": "w_cap5", "kind": "capture", "title": "CAPTURE THE HUB 5 TIMES", "target": 5.0, "reward": {"kind": "card", "card_id": "general_drone", "amount": 1}},
	{"id": "w_dmg5000", "kind": "damage", "title": "DEAL 5000 DAMAGE", "target": 5000.0, "reward": {"kind": "card", "card_id": "general_weapon", "amount": 1}},
	{"id": "w_deploy12", "kind": "deploy", "title": "DEPLOY 12 DRONES", "target": 12.0, "reward": {"kind": "coins", "amount": 300}},
]
const DAILY_BONUS := {"kind": "crate", "amount": 1}
const WEEKLY_BONUS := {"kind": "gems", "amount": 20}

var tasks: Dictionary = {}
var _tasks_dirty := false
var _tasks_save_left := 0.0

const TOUCH_IDS := ["fire", "ability", "reload", "fire_l", "fire_r", "stick"]

func default_touch_layout() -> Dictionary:
	return {
		"fire":    {"x": 0.8262, "y": 0.6818, "ds": 0.1172, "s": 1.3,  "a": 1.0},
		"ability": {"x": 0.8252, "y": 0.4161, "ds": 0.0750, "s": 1.15, "a": 1.0},
		"reload":  {"x": 0.8464, "y": 0.8718, "ds": 0.0516, "s": 1.0,  "a": 1.0},
		"fire_l":  {"x": 0.9291, "y": 0.5512, "ds": 0.0750, "s": 1.0,  "a": 1.0},
		"fire_r":  {"x": 0.7338, "y": 0.8229, "ds": 0.0750, "s": 1.0,  "a": 1.0},
		"stick":   {"x": 0.1611, "y": 0.7739, "ds": 0.1031, "s": 1.1,  "a": 1.0},
	}

func _ensure_touch_layout() -> void:
	var defaults := default_touch_layout()
	for id in defaults:
		if not touch_layout.has(id) or not (touch_layout[id] is Dictionary):
			touch_layout[id] = defaults[id]
		else:
			var entry: Dictionary = touch_layout[id]
			for key in defaults[id]:
				if not entry.has(key):
					entry[key] = defaults[id][key]

func _sanitize_touch_layout(raw: Variant) -> Dictionary:
	var result := default_touch_layout()
	if not raw is Dictionary:
		return result
	for id in TOUCH_IDS:
		if not raw.has(id) or not raw[id] is Dictionary:
			continue
		var entry: Dictionary = raw[id]
		var out: Dictionary = result[id]
		out["x"] = clampf(float(entry.get("x", out["x"])), 0.02, 0.98)
		out["y"] = clampf(float(entry.get("y", out["y"])), 0.02, 0.98)
		out["ds"] = clampf(float(entry.get("ds", out["ds"])), 0.03, 0.24)
		out["s"] = clampf(float(entry.get("s", out["s"])), 0.5, 2.0)
		out["a"] = clampf(float(entry.get("a", out["a"])), 0.25, 1.0)
	return result

func touch_control(id: String) -> Dictionary:
	_ensure_touch_layout()
	if not touch_layout.has(id):
		return default_touch_layout()[id]
	return touch_layout[id]

func save_touch_layout() -> String:
	_ensure_touch_layout()
	if save_profile() != OK:
		return "Could not save the layout. Changes were rolled back."
	inventory_changed.emit()
	return ""

func reset_touch_layout() -> String:
	touch_layout = default_touch_layout()
	if save_profile() != OK:
		return "Could not reset the layout."
	inventory_changed.emit()
	return ""

func set_force_touch(mode: int) -> String:
	if mode < -1 or mode > 1:
		return "Unknown platform mode."
	var previous := force_touch
	force_touch = mode
	if save_profile() != OK:
		force_touch = previous
		return "Could not save the setting. Changes were rolled back."
	return ""

func pilot_rank() -> String:
	return "LV. %d · PILOT" % pilot_level

func level_threshold(level: int) -> int:
	if level <= 0:
		return 0
	var anchors := [0, 50, 150, 220, 364]
	if level < anchors.size():
		return int(anchors[level])
	var previous := int(anchors[anchors.size() - 2])
	var threshold := int(anchors[anchors.size() - 1])
	for _current in range(anchors.size(), level + 1):
		var next := threshold + int(round(1.2 * float(threshold - previous)))
		previous = threshold
		threshold = next
	return threshold

func level_for_progress(points: int) -> int:
	var level := 0
	while points >= level_threshold(level + 1):
		level += 1
	return level

func level_progress() -> float:
	var floor_points := level_threshold(pilot_level)
	var span := level_threshold(pilot_level + 1) - floor_points
	return clampf(float(progress_points - floor_points) / float(maxi(span, 1)), 0.0, 1.0)

func progress_caption() -> String:
	return "%s / %s PP" % [_grouped(progress_points - level_threshold(pilot_level)), _grouped(level_threshold(pilot_level + 1) - level_threshold(pilot_level))]

func rewards_for_level(level: int) -> Dictionary:
	if level < 1:
		return {}
	if level % 5 == 0:
		return {"kind": "gems", "amount": level}
	if _is_crate_level(level):
		return {"kind": "crate", "amount": 1}
	match (level - 1) % 3:
		1:
			return {"kind": "card", "amount": 1, "card_id": "general_drone"}
		2:
			return {"kind": "card", "amount": 1, "card_id": "general_weapon"}
	return {"kind": "coins", "amount": 50 + 25 * (level - 1)}

# Crate milestones spread further apart as levels get harder: 3, 7, 12, 17, 23, 29, 36...
func _is_crate_level(level: int) -> bool:
	if level < 3:
		return false
	var milestone := 3
	var step := 0
	while milestone < level:
		milestone += 4 + int((step + 1) / 2.0)
		step += 1
	return milestone == level

func reward_icon_path(reward: Dictionary) -> String:
	match String(reward.get("kind", "")):
		"coins":
			return "res://assets/ui/coin.png"
		"gems":
			return "res://assets/ui/gem.png"
		"crate":
			return "res://assets/icons/crate.png"
		"card":
			var card_id := String(reward.get("card_id", ""))
			if card_id == "general_drone":
				return "res://assets/icons/general_drone_upgrade.png"
			if card_id == "general_weapon":
				return "res://assets/icons/general_weapon_upgrade.png"
			return "res://assets/icons/%s_upgrade.png" % card_kind(card_id)
	return ""

func reward_caption(reward: Dictionary) -> String:
	var amount := int(reward.get("amount", 1))
	match String(reward.get("kind", "")):
		"coins":
			return "+%d COINS" % amount
		"gems":
			return "+%d GEMS" % amount
		"crate":
			return "+%d CRATE" % amount
		"card":
			return card_name(String(reward.get("card_id", "")))
	return ""

# Category drop odds for the crate menu, kept in sync with _roll_crate_reward's thresholds.
func crate_odds() -> Array[Dictionary]:
	return [
		{"label": "GEMS", "icon": "res://assets/ui/gem.png", "percent": 3},
		{"label": "COINS", "icon": "res://assets/ui/coin.png", "percent": 27},
		{"label": "DRONE UPGRADE CARD", "icon": "res://assets/icons/general_drone_upgrade.png", "percent": 35},
		{"label": "WEAPON UPGRADE CARD", "icon": "res://assets/icons/general_weapon_upgrade.png", "percent": 35},
	]

# Everything the progress detail viewer needs for one reward: title, amount, blurb,
# and either a 3D model (crates, specific unit cards) or a 2D icon fallback.
func reward_detail(reward: Dictionary) -> Dictionary:
	var kind := String(reward.get("kind", ""))
	var amount := int(reward.get("amount", 1))
	var detail := {"title": "", "amount": amount, "description": "", "model": "", "icon": reward_icon_path(reward)}
	match kind:
		"coins":
			detail.title = "COINS"
			detail.description = "Use to buy drones, weapons, and upgrades."
		"gems":
			detail.title = "GEMS"
			detail.description = "Premium currency for rare drones, weapons, and instant upgrades."
		"crate":
			detail.title = "SUPPLY CRATE"
			detail.description = "Open a crate for coins, gems, and upgrade cards. Odds are shown in the crate menu."
			detail.model = "res://assets/items/crate.glb"
		"card":
			var card_id := String(reward.get("card_id", ""))
			detail.title = card_name(card_id)
			if card_id in GENERAL_CARDS:
				if card_id == "general_drone":
					detail.description = "Spend with coins on any drone to advance its upgrade stage."
				else:
					detail.description = "Spend with coins on any weapon to advance its upgrade stage."
			else:
				var item := item_info(card_id)
				detail.description = String(item.get("description", "Spend with coins on this unit to advance its upgrade stage."))
				var path := DroneCatalog.path_for(card_id, "player", graphics_tier)
				if path != "" and ResourceLoader.exists(path):
					detail.model = path
	return detail

func _apply_reward(reward: Dictionary) -> void:
	match String(reward.get("kind", "")):
		"coins":
			coins += int(reward.get("amount", 0))
		"gems":
			gems += int(reward.get("amount", 0))
		"crate":
			crates += int(reward.get("amount", 0))
		"card":
			for _i in int(reward.get("amount", 1)):
				_grant_card(String(reward.get("card_id", "")))

func add_progress(amount: int) -> String:
	if amount <= 0:
		return "Progress must be positive."
	if progress_points > 2147483647 - amount:
		return "Progress limit reached."
	var previous := _inventory_snapshot()
	var pending_before := pending_rewards.size()
	progress_points += amount
	var reached := level_for_progress(progress_points)
	for level in range(pilot_level + 1, reached + 1):
		var reward := rewards_for_level(level)
		_apply_reward(reward)
		pending_rewards.append({"level": level, "reward": reward})
	pilot_level = reached
	if not _commit_inventory_change(previous):
		pending_rewards.resize(pending_before)
		return "Could not save progress. Rewards were rolled back."
	return ""

func card_count(card_id: String) -> int:
	return int(cards.get(card_id, 0))

func card_kind(card_id: String) -> String:
	if card_id == "general_drone":
		return "drone"
	if card_id == "general_weapon":
		return "weapon"
	return String(item_info(card_id).get("kind", ""))

func card_name(card_id: String) -> String:
	if card_id == "general_drone":
		return "DRONE UPGRADE CARD"
	if card_id == "general_weapon":
		return "WEAPON UPGRADE CARD"
	var item := item_info(card_id)
	if item.is_empty():
		return card_id.to_upper()
	return "%s UPGRADE CARD" % String(item.name)

func _random_unit_of_kind(kind: String) -> String:
	var pool: Array[String] = []
	for id in PRODUCTS:
		if String(item_info(id).get("kind", "")) == kind:
			pool.append(id)
	return pool[randi() % pool.size()]

func _random_owned_of_kind(kind: String) -> String:
	var pool: Array[String] = []
	var entries: Array = []
	if kind == "drone":
		entries.assign(roster)
		entries.append_array(hangar)
	else:
		entries.assign(weapons)
	for entry in entries:
		var id := String(entry.get("id", ""))
		if id != "" and is_ready(entry) and not pool.has(id):
			pool.append(id)
	if pool.is_empty():
		return ""
	return pool[randi() % pool.size()]

func _grant_card(card_id: String) -> void:
	cards[card_id] = card_count(card_id) + 1

func _roll_crate_reward() -> Dictionary:
	var roll := randf()
	if roll < 0.03:
		var gem_roll := randf()
		var amount := 1 if gem_roll < 0.6 else (2 if gem_roll < 0.9 else 3)
		return {"kind": "gems", "amount": amount}
	if roll < 0.30:
		var coin_roll := randf()
		var amount := 50
		if coin_roll >= 0.97:
			amount = 200
		elif coin_roll >= 0.90:
			amount = 150
		elif coin_roll >= 0.75:
			amount = 100
		elif coin_roll >= 0.45:
			amount = 75
		return {"kind": "coins", "amount": amount}
	var kind := "drone" if randf() < 0.5 else "weapon"
	var card_id := _random_owned_of_kind(kind)
	if card_id == "":
		card_id = "general_%s" % kind
	return {"kind": "card", "amount": 1, "card_id": card_id}

func open_crate() -> Dictionary:
	var result := open_crates(1)
	if String(result.error) != "":
		return {"error": result.error, "reward": {}}
	return {"error": "", "reward": result.rewards[0]}

func open_crates(count: int) -> Dictionary:
	if count <= 0:
		return {"error": "Nothing to open.", "rewards": []}
	if crates < count:
		return {"error": "Not enough crates.", "rewards": []}
	var previous := _inventory_snapshot()
	crates -= count
	var rewards: Array[Dictionary] = []
	for _i in count:
		rewards.append(_roll_crate_reward())
	# Bulk opens split general cards into specific cards for units you own.
	if count > 5:
		for reward in rewards:
			if String(reward.kind) == "card" and String(reward.card_id) in GENERAL_CARDS:
				var kind := card_kind(String(reward.card_id))
				var specific := _random_owned_of_kind(kind)
				reward.card_id = specific if specific != "" else _random_unit_of_kind(kind)
	for reward in rewards:
		_apply_reward(reward)
	if not _commit_inventory_change(previous):
		return {"error": "Could not save the crate. Nothing was spent.", "rewards": []}
	return {"error": "", "rewards": rewards}

func use_card_on(card_id: String, target_id: String) -> Dictionary:
	if card_count(card_id) <= 0:
		return {"error": "You do not have that card.", "message": ""}
	var kind := card_kind(card_id)
	if kind == "":
		return {"error": "Unknown card.", "message": ""}
	var target_kind := String(item_info(target_id).get("kind", ""))
	if target_kind == "" or target_kind != kind:
		return {"error": "That card cannot upgrade this unit.", "message": ""}
	if card_id not in GENERAL_CARDS and card_id != target_id:
		return {"error": "That card belongs to %s." % String(item_info(card_id).name), "message": ""}
	var entry := _owned_entry(target_id, kind)
	if entry.is_empty():
		return {"error": "Own %s before using its card." % String(item_info(target_id).name), "message": ""}
	var cost := stage_cost(entry)
	if cost >= 0 and coins < cost:
		return {"error": "Not enough coins.", "message": ""}
	var previous := _inventory_snapshot()
	cards[card_id] = card_count(card_id) - 1
	var message := ""
	if cost < 0:
		coins += CARD_MAXED_COINS
		message = "%s MAXED · +%d COINS" % [String(entry.name), CARD_MAXED_COINS]
	else:
		entry.stage = stage_of(entry) + 1
		coins -= cost
		if kind == "weapon" and is_weapon_pair(target_id):
			for paired in weapons:
				if paired != entry and String(paired.get("id", "")) == target_id and is_ready(paired):
					paired.stage = entry.stage
		message = "%s · STAGE %d" % [String(entry.name), int(entry.stage)]
	if not _commit_inventory_change(previous):
		return {"error": "Could not save the upgrade. No changes were made.", "message": ""}
	return {"error": "", "message": message}

func _owned_entry(asset_id: String, kind: String) -> Dictionary:
	if kind == "drone":
		for entry in roster:
			if entry.id == asset_id and is_ready(entry):
				return entry
		for entry in hangar:
			if entry.id == asset_id and is_ready(entry):
				return entry
		return {}
	for entry in weapons:
		if entry.id == asset_id and is_ready(entry):
			return entry
	return {}

func avatar_path(index: int) -> String:
	if index < 0 or index >= AVATARS.size():
		return ""
	return "res://assets/ui/pfps/%s" % AVATARS[index].file

func rename_cost() -> int:
	return 0 if rename_count == 0 else RENAME_COST

func set_pilot_name(next_name: String) -> String:
	var cleaned := next_name.strip_edges().to_upper()
	if cleaned.length() < 2 or cleaned.length() > 20:
		return "Callsign must be 2 to 20 characters."
	if cleaned == pilot_name:
		return ""
	var cost := rename_cost()
	if coins < cost:
		return "Renaming costs %d coins. Not enough coins." % cost
	var previous := _inventory_snapshot()
	pilot_name = cleaned
	coins -= cost
	rename_count += 1
	if not _commit_inventory_change(previous):
		return "Could not save the callsign. Changes were rolled back."
	return ""

func record_match(kills: int, deaths: int, won: bool, drone_ids: Array) -> void:
	var previous := _inventory_snapshot()
	add_task_progress("match", 1.0)
	if won:
		add_task_progress("win", 1.0)
	stats.kills = int(stats.kills) + maxi(kills, 0)
	stats.deaths = int(stats.deaths) + maxi(deaths, 0)
	stats.played = int(stats.played) + 1
	if won:
		stats.wins = int(stats.wins) + 1
	for drone_id in drone_ids:
		var id := String(drone_id)
		if id == "":
			continue
		stats.drone_matches[id] = int(stats.drone_matches.get(id, 0)) + 1
	_commit_inventory_change(previous)

# Split one match's Match Score into the four point banks and convert any banks
# that crossed a threshold into cards/crates. drone_time/weapon_time map a unit
# id to the seconds the player fielded it; each earns Match Score x (time/300).
func award_match_score(score: int, drone_time: Dictionary, weapon_time: Dictionary) -> Dictionary:
	var total := maxi(score, 0)
	var previous := _inventory_snapshot()
	var pending_before := pending_rewards.size()
	var summary := {
		"score": total,
		"progress": total,
		"drone_points": {},
		"weapon_points": {},
		"crate_points": total / 2,
		"cards": {},
		"crates": 0,
	}
	progress_points += total
	var reached := level_for_progress(progress_points)
	for level in range(pilot_level + 1, reached + 1):
		var reward := rewards_for_level(level)
		_apply_reward(reward)
		pending_rewards.append({"level": level, "reward": reward})
	pilot_level = reached
	for drone_id in drone_time:
		var id := String(drone_id)
		var pts := _time_points(total, float(drone_time[drone_id]))
		if id == "" or pts <= 0:
			continue
		summary.drone_points[id] = pts
		drone_points[id] = int(drone_points.get(id, 0)) + pts
		while drone_points[id] >= UNIT_POINT_CARD_COST:
			drone_points[id] -= UNIT_POINT_CARD_COST
			_grant_card(id)
			summary.cards[id] = int(summary.cards.get(id, 0)) + 1
	for weapon_id in weapon_time:
		var wid := String(weapon_id)
		var pts := _time_points(total, float(weapon_time[weapon_id]))
		if wid == "" or pts <= 0:
			continue
		summary.weapon_points[wid] = pts
		weapon_points[wid] = int(weapon_points.get(wid, 0)) + pts
		while weapon_points[wid] >= UNIT_POINT_CARD_COST:
			weapon_points[wid] -= UNIT_POINT_CARD_COST
			_grant_card(wid)
			summary.cards[wid] = int(summary.cards.get(wid, 0)) + 1
	crate_points += total / 2
	while crate_points >= CRATE_POINT_COST:
		crate_points -= CRATE_POINT_COST
		crates += 1
		summary.crates += 1
	if not _commit_inventory_change(previous):
		pending_rewards.resize(pending_before)
		return {"error": "Could not save the match rewards. Nothing was granted.", "summary": summary}
	return {"error": "", "summary": summary}

func _time_points(score: int, seconds: float) -> int:
	if seconds <= 0.0:
		return 0
	return int(float(score) * minf(seconds, MATCH_POINT_BASELINE) / MATCH_POINT_BASELINE)

func unit_points(kind: String, asset_id: String) -> int:
	if kind == "drone":
		return int(drone_points.get(asset_id, 0))
	if kind == "weapon":
		return int(weapon_points.get(asset_id, 0))
	return 0

func task_defs(scope: String) -> Array[Dictionary]:
	return DAILY_TASKS if scope == "daily" else WEEKLY_TASKS

func _fresh_tasks(defs: Array[Dictionary]) -> Dictionary:
	var out := {}
	for task in defs:
		out[String(task.id)] = {"p": 0.0, "c": false}
	return out

func _today_key() -> String:
	return Time.get_date_string_from_system()

func _week_key() -> String:
	var now := Time.get_unix_time_from_system()
	var d := Time.get_datetime_dict_from_unix_time(now)
	var midnight := Time.get_unix_time_from_datetime_dict({"year": d.year, "month": d.month, "day": d.day, "hour": 0, "minute": 0, "second": 0})
	var monday := midnight - float((int(d.weekday) + 6) % 7) * 86400.0
	return Time.get_date_string_from_unix_time(monday)

func refresh_tasks() -> void:
	var today := _today_key()
	var week := _week_key()
	var changed := false
	if String(tasks.get("daily_date", "")) != today:
		tasks["daily_date"] = today
		tasks["daily"] = _fresh_tasks(DAILY_TASKS)
		tasks["daily_bonus"] = false
		tasks.daily["login"] = {"p": 1.0, "c": false}
		changed = true
	if String(tasks.get("weekly_date", "")) != week:
		tasks["weekly_date"] = week
		tasks["weekly"] = _fresh_tasks(WEEKLY_TASKS)
		tasks["weekly_bonus"] = false
		changed = true
	for scope in ["daily", "weekly"]:
		var bucket: Dictionary = tasks.get(scope, {})
		for task in task_defs(scope):
			if not bucket.has(String(task.id)):
				bucket[String(task.id)] = {"p": 0.0, "c": false}
				changed = true
		tasks[scope] = bucket
	if changed:
		_tasks_dirty = true
		tasks_changed.emit()

func add_task_progress(kind: String, amount: float) -> void:
	if amount <= 0.0:
		return
	var changed := false
	for scope in ["daily", "weekly"]:
		for task in task_defs(scope):
			if String(task.kind) != kind:
				continue
			var entry: Dictionary = tasks[scope][String(task.id)]
			var before: float = float(entry.p)
			entry.p = minf(before + amount, float(task.target))
			if float(entry.p) != before:
				changed = true
	if changed:
		_tasks_dirty = true
		tasks_changed.emit()

func task_entry(scope: String, id: String) -> Dictionary:
	return tasks.get(scope, {}).get(id, {"p": 0.0, "c": false})

func task_complete(scope: String, id: String) -> bool:
	for task in task_defs(scope):
		if String(task.id) == id:
			return float(task_entry(scope, id).p) >= float(task.target)
	return false

func all_tasks_complete(scope: String) -> bool:
	for task in task_defs(scope):
		if not task_complete(scope, String(task.id)):
			return false
	return true

func bonus_claimed(scope: String) -> bool:
	return bool(tasks.get(scope + "_bonus", false))

func claim_task(scope: String, id: String) -> String:
	if not task_complete(scope, id):
		return "Task is not complete yet."
	if bool(task_entry(scope, id).c):
		return "Reward already claimed."
	var reward := {}
	for task in task_defs(scope):
		if String(task.id) == id:
			reward = task.reward
	var previous := _inventory_snapshot()
	tasks[scope][id].c = true
	_apply_reward(reward)
	if not _commit_inventory_change(previous):
		return "Could not save the reward."
	tasks_changed.emit()
	return ""

func claim_bonus(scope: String) -> String:
	if not all_tasks_complete(scope):
		return "Complete every task first."
	if bonus_claimed(scope):
		return "Bonus already claimed."
	var previous := _inventory_snapshot()
	tasks[scope + "_bonus"] = true
	_apply_reward(DAILY_BONUS if scope == "daily" else WEEKLY_BONUS)
	if not _commit_inventory_change(previous):
		return "Could not save the bonus."
	tasks_changed.emit()
	return ""

func claimable_count() -> int:
	var count := 0
	for scope in ["daily", "weekly"]:
		for task in task_defs(scope):
			var id := String(task.id)
			if task_complete(scope, id) and not bool(task_entry(scope, id).c):
				count += 1
		if all_tasks_complete(scope) and not bonus_claimed(scope):
			count += 1
	return count

func reset_in_seconds(scope: String) -> float:
	var now := Time.get_unix_time_from_system()
	var d := Time.get_datetime_dict_from_unix_time(now)
	var midnight := Time.get_unix_time_from_datetime_dict({"year": d.year, "month": d.month, "day": d.day, "hour": 0, "minute": 0, "second": 0})
	if scope == "daily":
		return maxf(0.0, float(midnight) + 86400.0 - float(now))
	var monday := midnight - float((int(d.weekday) + 6) % 7) * 86400.0
	return maxf(0.0, float(monday) + 7.0 * 86400.0 - float(now))

func _sanitize_tasks(raw: Variant) -> Dictionary:
	var out := {}
	if raw is Dictionary:
		for key in ["daily_date", "weekly_date"]:
			out[key] = String(raw.get(key, ""))
		for scope in ["daily", "weekly"]:
			var bucket := {}
			var saved: Variant = raw.get(scope, {})
			if saved is Dictionary:
				for id in saved:
					var entry: Variant = saved[id]
					if not entry is Dictionary:
						continue
					bucket[String(id)] = {"p": maxf(0.0, float(entry.get("p", 0.0))), "c": bool(entry.get("c", false))}
			out[scope] = bucket
			out[scope + "_bonus"] = bool(raw.get(scope + "_bonus", false))
	return out

func _process(delta: float) -> void:
	if not _tasks_dirty:
		return
	_tasks_save_left -= delta
	if _tasks_save_left <= 0.0:
		_tasks_dirty = false
		_tasks_save_left = 2.0
		save_profile()

func best_drone_id() -> String:
	var best := ""
	var best_count := 0
	for drone_id in stats.drone_matches:
		var count := int(stats.drone_matches[drone_id])
		if count > best_count:
			best = String(drone_id)
			best_count = count
	return best

func set_pilot_avatar(index: int) -> String:
	if index < 0 or index >= AVATARS.size():
		return "Unknown avatar."
	var previous := pilot_avatar
	pilot_avatar = index
	if save_profile() != OK:
		pilot_avatar = previous
		return "Could not save the avatar. Changes were rolled back."
	inventory_changed.emit()
	return ""

func set_graphics_tier(tier: int) -> String:
	if tier < 0 or tier > 2:
		return "Unknown quality setting."
	var previous := graphics_tier
	graphics_tier = tier
	if save_profile() != OK:
		graphics_tier = previous
		return "Could not save the setting. Changes were rolled back."
	_apply_render_tier()
	inventory_changed.emit()
	return ""

# Tier-gated render quality applied to the root viewport. HIGH (PC) keeps the
# project defaults (2x MSAA, 2048 shadows, no upscaling); LOW/MEDIUM and mobile
# drop MSAA, halve the shadow atlas and use FSR1 to cut fill-rate/bandwidth on
# Intel HD 4000 / Android. Runtime-only so the shipped High look is untouched.
func _apply_render_tier() -> void:
	var tree := get_tree()
	if tree == null or tree.root == null:
		return
	var vp := tree.root
	var tier := clampi(graphics_tier, 0, 2)
	var mobile := OS.get_name() in ["Android", "iOS"]
	var reduce: bool = tier < 2 or mobile
	if reduce:
		vp.msaa_3d = Viewport.MSAA_DISABLED
		RenderingServer.directional_shadow_atlas_set_size(1024, false)
	else:
		vp.msaa_3d = Viewport.MSAA_2X
		RenderingServer.directional_shadow_atlas_set_size(2048, false)
	if tier == 0 or (mobile and tier == 1):
		vp.scaling_3d_mode = 2  # SCALING_3D_MODE_FSR
		vp.scaling_3d_scale = 0.7 if tier == 0 else 0.85
	else:
		vp.scaling_3d_mode = 0  # SCALING_3D_MODE_DISABLED
		vp.scaling_3d_scale = 1.0

func set_control(key: String, value: Variant) -> String:
	var previous: Variant = get(key)
	set(key, value)
	if key in ["music_volume", "sound_volume"]:
		apply_audio_volumes()
	if save_profile() != OK:
		set(key, previous)
		if key in ["music_volume", "sound_volume"]:
			apply_audio_volumes()
		return "Could not save the setting. Changes were rolled back."
	return ""

func coins_text() -> String:
	return _grouped(coins)

func gems_text() -> String:
	return _grouped(gems)

func _grouped(amount: int) -> String:
	var digits := str(amount)
	var grouped := ""
	for i in digits.length():
		if i > 0 and (digits.length() - i) % 3 == 0:
			grouped += ","
		grouped += digits[i]
	return grouped

func _ready() -> void:
	if OS.get_name() in ["Android", "iOS"]:
		graphics_tier = 1
	_initialize_inventory()
	load_profile()
	_apply_render_tier()
	apply_audio_volumes()

func _setup_audio_buses() -> void:
	for bus_name in ["Music", "SFX"]:
		if AudioServer.get_bus_index(bus_name) == -1:
			AudioServer.add_bus(-1)
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus_name)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")

func apply_audio_volumes() -> void:
	_setup_audio_buses()
	for pair in [["Music", music_volume], ["SFX", sound_volume]]:
		var idx := AudioServer.get_bus_index(String(pair[0]))
		var level: float = clampf(float(pair[1]), 0.0, 1.0)
		AudioServer.set_bus_mute(idx, level <= 0.001)
		AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(level, 0.001)))

func _initialize_inventory() -> void:
	roster.clear()
	hangar.clear()
	weapons.clear()
	for i in MAX_DRONES:
		roster.append(_empty_pad_entry())

func _empty_pad_entry() -> Dictionary:
	return {"id": "", "name": "EMPTY PAD", "role": "", "state": STATE_LOCKED}

func item_info(asset_id: String) -> Dictionary:
	if not PRODUCTS.has(asset_id):
		return {}
	var item: Dictionary = PRODUCTS[asset_id].duplicate(true)
	item.merge(DroneCatalog.AIRFRAMES[asset_id])
	item.id = asset_id
	item.system = initial_system(int(item.generation))
	return item

func shop_items(kind: String, generation: int) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	for id in PRODUCTS:
		var item := item_info(id)
		if item.kind == kind and item.generation == generation:
			items.append(item)
	return items

func collection_items(kind: String) -> Array[Dictionary]:
	var items: Array[Dictionary] = []
	if kind == "drone":
		for i in roster.size():
			var entry: Dictionary = roster[i]
			if entry.id == "":
				continue
			var item := item_info(entry.id)
			item.merge(entry, true)
			item.inventory_index = i
			item.deployed = true
			items.append(item)
		for j in hangar.size():
			var stored: Dictionary = hangar[j]
			if stored.id == "":
				continue
			var stored_item := item_info(stored.id)
			stored_item.merge(stored, true)
			stored_item.inventory_index = roster.size() + j
			stored_item.deployed = false
			items.append(stored_item)
		return items
	for i in weapons.size():
		var copy: Dictionary = weapons[i]
		if copy.id == "":
			continue
		var copy_item := item_info(copy.id)
		copy_item.merge(copy, true)
		copy_item.inventory_index = i
		items.append(copy_item)
	return items

func owns_drone(asset_id: String) -> bool:
	for entry in roster:
		if entry.id == asset_id:
			return true
	return is_in_hangar(asset_id)

func is_in_hangar(asset_id: String) -> bool:
	for entry in hangar:
		if entry.id == asset_id:
			return true
	return false

func hangar_index_of(asset_id: String) -> int:
	for i in hangar.size():
		if String(hangar[i].get("id", "")) == asset_id:
			return i
	return -1

func weapon_copy_count(asset_id: String) -> int:
	var count := 0
	for weapon in weapons:
		if String(weapon.get("id", "")) == asset_id:
			count += 1
	return count

func is_weapon_pair(weapon_id: String) -> bool:
	return String(item_info(weapon_id).get("kind", "")) == "weapon"

func price_of(asset_id: String, currency: String) -> int:
	var item: Dictionary = PRODUCTS.get(asset_id, {})
	if currency == String(item.get("alt_currency", "")):
		return int(item.get("alt_price", 0))
	if currency == String(item.get("currency", "coins")):
		return int(item.get("price", 0))
	return -1

func purchase_error(asset_id: String, currency: String = "coins") -> String:
	var item := item_info(asset_id)
	if item.is_empty():
		return "Unknown item."
	if _profile_load_failed:
		return "Your saved collection could not be read. Purchase cancelled to protect it."
	if item.kind == "drone":
		if owns_drone(asset_id):
			return "Already in your collection."
	elif is_weapon_pair(asset_id) and weapon_copy_count(asset_id) > 0:
		return "This pair is already in your arsenal."
	var price := price_of(asset_id, currency)
	if price < 0:
		return "That currency is not accepted for this item."
	if currency == "gems":
		if gems < price:
			return "Not enough gems."
	elif coins < price:
		return "Not enough coins."
	return ""

func purchase(asset_id: String, currency: String = "coins") -> String:
	var error := purchase_error(asset_id, currency)
	if error != "":
		return error
	var previous := _inventory_snapshot()
	var item := item_info(asset_id)
	var copies := 2 if item.kind == "weapon" and is_weapon_pair(asset_id) else 1
	for c in copies:
		var entry := {"id": asset_id, "name": item.name, "role": item.role, "system": item.system, "stage": 0, "state": STATE_READY}
		if item.kind == "drone":
			hangar.append(entry)
		else:
			entry.mount = ""
			weapons.append(entry)
	var price := price_of(asset_id, currency)
	if currency == "gems":
		gems -= price
	else:
		coins -= price
	if not _commit_inventory_change(previous):
		return "Could not save your purchase. Nothing was spent."
	return ""

func deploy_error(hangar_index: int) -> String:
	if hangar_index < 0 or hangar_index >= hangar.size():
		return "Nothing to deploy."
	if not is_ready(hangar[hangar_index]):
		return "This unit is not operational."
	return ""

func deploy_drone(hangar_index: int, pad_index: int = -1) -> String:
	var error := deploy_error(hangar_index)
	if error != "":
		return error
	var pad := pad_index
	if pad < 0:
		for i in roster.size():
			if roster[i].id == "":
				pad = i
				break
	if pad < 0 or pad >= roster.size():
		return "All four drone pads are occupied."
	var entry: Dictionary = hangar[hangar_index]
	var previous := _inventory_snapshot()
	hangar.remove_at(hangar_index)
	if roster[pad].id != "":
		_clear_mounts(String(roster[pad].id))
		hangar.append(roster[pad])
	roster[pad] = entry
	if not _commit_inventory_change(previous):
		return "Could not save the deployment. No changes were made."
	return ""

func undeploy_drone(pad_index: int) -> String:
	if pad_index < 0 or pad_index >= roster.size():
		return "Invalid pad."
	var entry: Dictionary = roster[pad_index]
	if entry.id == "":
		return "This pad is empty."
	var previous := _inventory_snapshot()
	_clear_mounts(String(entry.id))
	roster[pad_index] = _empty_pad_entry()
	hangar.append(entry)
	if not _commit_inventory_change(previous):
		return "Could not save the undeployment. No changes were made."
	return ""

func _clear_mounts(drone_id: String) -> void:
	var prefix := "%s:" % drone_id
	for entry in weapons:
		if String(entry.get("mount", "")).begins_with(prefix):
			entry.mount = ""

func _inventory_snapshot() -> Dictionary:
	return {
		"version": 9,
		"coins": coins,
		"gems": gems,
		"progress_points": progress_points,
		"pilot_level": pilot_level,
		"drone_points": drone_points.duplicate(true),
		"weapon_points": weapon_points.duplicate(true),
		"crate_points": crate_points,
		"crates": crates,
		"cards": cards.duplicate(true),
		"roster": roster.duplicate(true),
		"hangar": hangar.duplicate(true),
		"weapons": weapons.duplicate(true),
		"pilot_name": pilot_name,
		"pilot_avatar": pilot_avatar,
		"graphics_tier": graphics_tier,
		"aim_style": aim_style,
		"control_scale": control_scale,
		"stick_scale": stick_scale,
		"controls_swapped": controls_swapped,
		"force_touch": force_touch,
		"music_volume": music_volume,
		"sound_volume": sound_volume,
		"touch_layout": touch_layout.duplicate(true),
		"rename_count": rename_count,
		"stats": stats.duplicate(true),
		"tasks": tasks.duplicate(true),
	}

func _commit_inventory_change(previous: Dictionary) -> bool:
	if save_profile() != OK:
		coins = int(previous.coins)
		gems = int(previous.gems)
		progress_points = int(previous.progress_points)
		pilot_level = int(previous.pilot_level)
		drone_points = previous.drone_points.duplicate(true)
		weapon_points = previous.get("weapon_points", {}).duplicate(true)
		crate_points = int(previous.get("crate_points", 0))
		crates = int(previous.crates)
		cards = previous.cards.duplicate(true)
		roster.assign(previous.roster)
		hangar.assign(previous.hangar)
		weapons.assign(previous.weapons)
		pilot_name = String(previous.pilot_name)
		pilot_avatar = int(previous.pilot_avatar)
		graphics_tier = int(previous.graphics_tier)
		rename_count = int(previous.rename_count)
		stats = previous.stats.duplicate(true)
		tasks = previous.tasks.duplicate(true)
		return false
	inventory_changed.emit()
	return true

func save_profile() -> Error:
	if _profile_load_failed:
		return ERR_FILE_CORRUPT
	var temporary := save_path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(_inventory_snapshot()))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	return DirAccess.rename_absolute(temporary, save_path)

func load_profile() -> bool:
	if not FileAccess.file_exists(save_path):
		refresh_tasks()
		return true
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(save_path)) != OK:
		_profile_load_failed = true
		push_warning("Saved collection is invalid; it has not been overwritten.")
		return false
	var parsed: Variant = json.data
	if parsed is Dictionary:
		_drop_retired_products(parsed)
		_fit_chassis_limits(parsed)
	if not _valid_profile(parsed):
		_profile_load_failed = true
		push_warning("Saved collection is invalid; it has not been overwritten.")
		return false
	coins = int(parsed.get("coins", parsed.get("credits", 5000)))
	gems = int(parsed.get("gems", 0))
	progress_points = int(parsed.get("progress_points", 0))
	pilot_level = level_for_progress(progress_points)
	drone_points.clear()
	for drone_id in REWARD_DRONES:
		drone_points[drone_id] = int(parsed.get("drone_points", {}).get(drone_id, 0))
	weapon_points.clear()
	for id in PRODUCTS:
		if String(item_info(id).get("kind", "")) == "weapon":
			weapon_points[id] = int(parsed.get("weapon_points", {}).get(id, 0))
	crate_points = int(parsed.get("crate_points", 0))
	crates = int(parsed.get("crates", 0))
	cards.clear()
	for card_id in parsed.get("cards", {}):
		cards[String(card_id)] = int(parsed.cards[card_id])
	roster.assign(parsed.roster)
	hangar.assign(parsed.get("hangar", []))
	weapons.assign(parsed.weapons)
	for entry in roster + hangar + weapons:
		var catalog_item: Dictionary = PRODUCTS.get(String(entry.get("id", "")), {})
		if not catalog_item.is_empty():
			entry.name = catalog_item.name
			entry.role = catalog_item.role
	pilot_name = String(parsed.get("pilot_name", pilot_name))
	pilot_avatar = clampi(int(parsed.get("pilot_avatar", pilot_avatar)), 0, AVATARS.size() - 1)
	graphics_tier = clampi(int(parsed.get("graphics_tier", graphics_tier)), 0, 2)
	aim_style = String(parsed.get("aim_style", "cross"))
	if aim_style not in AIM_STYLES:
		aim_style = "cross"
	control_scale = clampf(float(parsed.get("control_scale", 1.0)), 0.7, 1.5)
	stick_scale = clampf(float(parsed.get("stick_scale", 1.0)), 0.7, 1.5)
	controls_swapped = bool(parsed.get("controls_swapped", false))
	force_touch = clampi(int(parsed.get("force_touch", -1)), -1, 1)
	music_volume = clampf(float(parsed.get("music_volume", 0.25)), 0.0, 1.0)
	sound_volume = clampf(float(parsed.get("sound_volume", 1.0)), 0.0, 1.0)
	touch_layout = _sanitize_touch_layout(parsed.get("touch_layout", {}))
	_ensure_touch_layout()
	rename_count = maxi(int(parsed.get("rename_count", 0)), 0)
	stats = {"kills": 0, "deaths": 0, "wins": 0, "played": 0, "drone_matches": {}}
	var saved_stats: Dictionary = parsed.get("stats", {})
	for key in ["kills", "deaths", "wins", "played"]:
		stats[key] = maxi(int(saved_stats.get(key, 0)), 0)
	for drone_id in saved_stats.get("drone_matches", {}):
		stats.drone_matches[String(drone_id)] = maxi(int(saved_stats.drone_matches[drone_id]), 0)
	_top_up_pairs()
	tasks = _sanitize_tasks(parsed.get("tasks", {}))
	refresh_tasks()
	_profile_load_failed = false
	return true

# Pair weapons are always owned two at a time; older saves may hold a single copy.
func _top_up_pairs() -> void:
	for id in PRODUCTS:
		if String(item_info(id).get("kind", "")) != "weapon" or not is_weapon_pair(id):
			continue
		if weapon_copy_count(id) % 2 == 0:
			continue
		for weapon in weapons:
			if String(weapon.get("id", "")) == id:
				var copy: Dictionary = weapon.duplicate(true)
				copy.mount = ""
				weapons.append(copy)
				break

# Retired weapons vanish from old saves instead of failing validation.
func _drop_retired_products(data: Dictionary) -> void:
	var kept: Array = []
	for entry in data.get("weapons", []):
		if entry is Dictionary and String(entry.get("id", "")) in RETIRED_PRODUCTS:
			continue
		kept.append(entry)
	data["weapons"] = kept
	var saved_cards: Dictionary = data.get("cards", {})
	for id in RETIRED_PRODUCTS:
		saved_cards.erase(id)

# Chassis capacities were recalibrated after some saves were written; a mount
# pair that no longer fits the carrier's budget is unmounted so the collection
# still loads instead of being discarded whole.
func _fit_chassis_limits(data: Dictionary) -> void:
	var limits := {}
	for entry in data.get("roster", []):
		if not entry is Dictionary:
			continue
		var drone_id := String(entry.get("id", ""))
		if drone_id == "" or not DroneCatalog.AIRFRAMES.has(drone_id):
			continue
		var carrier := String(DroneCatalog.AIRFRAMES[drone_id].carrier)
		var system: int = int(entry.get("system", 0))
		if not CHASSIS_LIMITS.has(carrier) or not (CHASSIS_LIMITS[carrier] as Dictionary).has(system):
			continue
		limits[drone_id] = int(CHASSIS_LIMITS[carrier][system])
	var used := {}
	for entry in data.get("weapons", []):
		if not entry is Dictionary:
			continue
		var mount := String(entry.get("mount", ""))
		if mount == "" or not mount.contains(":"):
			continue
		var parts := mount.split(":")
		if parts.size() != 2:
			continue
		var owner := String(parts[0])
		if not limits.has(owner):
			continue
		var weapon_id := String(entry.get("id", ""))
		if not DroneCatalog.AIRFRAMES.has(weapon_id):
			entry.mount = ""
			continue
		var next_used := int(used.get(owner, 0)) + weapon_capacity(weapon_id)
		if next_used > int(limits[owner]):
			entry.mount = ""
		else:
			used[owner] = next_used

func _valid_profile(data: Variant) -> bool:
	if not data is Dictionary or not _is_integer_value(data.get("version")) or int(data.version) not in [1, 2, 3, 4, 5, 6, 7, 8, 9]:
		return false
	if data.has("rename_count") and (not _is_integer_value(data.rename_count) or int(data.rename_count) < 0 or int(data.rename_count) > 2147483647):
		return false
	if data.has("stats"):
		if not data.stats is Dictionary:
			return false
		for key in ["kills", "deaths", "wins", "played"]:
			if data.stats.has(key) and (not _is_integer_value(data.stats[key]) or int(data.stats[key]) < 0 or int(data.stats[key]) > 2147483647):
				return false
		if data.stats.has("drone_matches"):
			if not data.stats.drone_matches is Dictionary:
				return false
			for drone_id in data.stats.drone_matches:
				if not drone_id is String or not REWARD_DRONES.has(drone_id):
					return false
				var matches: Variant = data.stats.drone_matches[drone_id]
				if not _is_integer_value(matches) or int(matches) < 0 or int(matches) > 2147483647:
					return false
	if data.has("pilot_name") and (not data.pilot_name is String or data.pilot_name.strip_edges() == ""):
		return false
	if data.has("pilot_avatar") and (not _is_integer_value(data.pilot_avatar) or int(data.pilot_avatar) < 0 or int(data.pilot_avatar) >= AVATARS.size()):
		return false
	if data.has("graphics_tier") and (not _is_integer_value(data.graphics_tier) or int(data.graphics_tier) < 0 or int(data.graphics_tier) > 2):
		return false
	if data.has("aim_style") and (not data.aim_style is String or data.aim_style not in AIM_STYLES):
		return false
	for key in ["control_scale", "stick_scale"]:
		if data.has(key) and (not (data[key] is float or data[key] is int) or float(data[key]) < 0.7 or float(data[key]) > 1.5):
			return false
	for key in ["music_volume", "sound_volume"]:
		if data.has(key) and (not (data[key] is float or data[key] is int) or float(data[key]) < 0.0 or float(data[key]) > 1.0):
			return false
	if data.has("controls_swapped") and not data.controls_swapped is bool:
		return false
	if data.has("force_touch") and (not _is_integer_value(data.force_touch) or int(data.force_touch) < -1 or int(data.force_touch) > 1):
		return false
	if data.has("touch_layout") and not data.touch_layout is Dictionary:
		return false
	var wallet: Variant = data.get("coins", data.get("credits"))
	if not _is_integer_value(wallet):
		return false
	if float(wallet) < 0 or float(wallet) > 2147483647:
		return false
	if data.has("gems") and (not _is_integer_value(data.gems) or int(data.gems) < 0 or int(data.gems) > 2147483647):
		return false
	if data.has("progress_points") and (not _is_integer_value(data.progress_points) or int(data.progress_points) < 0 or int(data.progress_points) > 2147483647):
		return false
	if data.has("crates") and (not _is_integer_value(data.crates) or int(data.crates) < 0 or int(data.crates) > 2147483647):
		return false
	if data.has("cards"):
		if not data.cards is Dictionary:
			return false
		for card_id in data.cards:
			if not card_id is String or (card_id not in GENERAL_CARDS and not PRODUCTS.has(card_id)):
				return false
			var count: Variant = data.cards[card_id]
			if not _is_integer_value(count) or int(count) < 0 or int(count) > 2147483647:
				return false
	if data.has("drone_points"):
		if not data.drone_points is Dictionary:
			return false
		for drone_id in data.drone_points:
			if not drone_id is String or not REWARD_DRONES.has(drone_id):
				return false
			var points: Variant = data.drone_points[drone_id]
			if not _is_integer_value(points) or int(points) < 0 or int(points) > 2147483647:
				return false
	if data.has("weapon_points"):
		if not data.weapon_points is Dictionary:
			return false
		for weapon_id in data.weapon_points:
			if not weapon_id is String or String(item_info(weapon_id).get("kind", "")) != "weapon":
				return false
			var wp: Variant = data.weapon_points[weapon_id]
			if not _is_integer_value(wp) or int(wp) < 0 or int(wp) > 2147483647:
				return false
	if data.has("crate_points") and (not _is_integer_value(data.crate_points) or int(data.crate_points) < 0 or int(data.crate_points) > 2147483647):
		return false
	if not data.get("roster") is Array or data.roster.size() != MAX_DRONES or not data.get("weapons") is Array:
		return false
	if not data.get("hangar", []) is Array:
		return false
	var drone_ids := {}
	var limits := {}
	for entry in data.roster:
		if not entry is Dictionary or not entry.get("id") is String:
			return false
		if entry.id == "":
			if not _is_integer_value(entry.get("state")) or int(entry.state) != STATE_LOCKED or not entry.get("name") is String or not entry.get("role") is String:
				return false
			continue
		if not _valid_saved_item(entry, "drone") or drone_ids.has(entry.id):
			return false
		drone_ids[entry.id] = true
		limits[entry.id] = chassis_limit(entry)
	for entry in data.get("hangar", []):
		if not entry is Dictionary or not entry.get("id") is String or entry.id == "":
			return false
		if not _valid_saved_item(entry, "drone") or drone_ids.has(entry.id):
			return false
		drone_ids[entry.id] = true
	var mounts := {}
	var totals := {}
	for entry in data.weapons:
		if not entry is Dictionary or not _valid_saved_item(entry, "weapon") or not entry.get("mount") is String:
			return false
		if entry.mount == "":
			continue
		var parts: PackedStringArray = entry.mount.split(":")
		if parts.size() != 2 or not limits.has(parts[0]) or parts[1] not in ["L", "R"] or mounts.has(entry.mount):
			return false
		mounts[entry.mount] = true
		totals[parts[0]] = int(totals.get(parts[0], 0)) + weapon_capacity(entry.id)
		if totals[parts[0]] > limits[parts[0]]:
			return false
	return true

func _valid_saved_item(entry: Dictionary, kind: String) -> bool:
	var item := item_info(String(entry.get("id", "")))
	if item.is_empty() or item.kind != kind:
		return false
	if not _is_integer_value(entry.get("system")) or int(entry.system) not in SYSTEMS:
		return false
	if entry.has("stage") and (not _is_integer_value(entry.stage) or int(entry.stage) < 0 or int(entry.stage) > STAGE_COUNT):
		return false
	if not _is_integer_value(entry.get("state")) or int(entry.state) not in [STATE_READY, STATE_DESTROYED]:
		return false
	return entry.get("name") is String and entry.get("role") is String

func _is_integer_value(value: Variant) -> bool:
	if not value is int and not value is float:
		return false
	var number := float(value)
	return is_finite(number) and number == floorf(number)

static func initial_system(generation: int) -> int:
	return 3 if generation <= 5 else 5

func generation_of(asset_id: String) -> int:
	return int(DroneCatalog.AIRFRAMES[asset_id].generation)

func stage_of(entry: Dictionary) -> int:
	return clampi(int(entry.get("stage", 0)), 0, STAGE_COUNT)

func _system_block(entry: Dictionary) -> int:
	return maxi(SYSTEMS.find(int(entry.get("system", 3))), 0)

func stage_cost(entry: Dictionary) -> int:
	var system := int(entry.get("system", 3))
	if system >= int(SYSTEMS[SYSTEMS.size() - 1]) or stage_of(entry) >= STAGE_COUNT:
		return -1
	var kind := String(item_info(String(entry.get("id", ""))).get("kind", ""))
	var generation := generation_of(String(entry.get("id", "")))
	var table: Array = STAGE_COSTS.get(kind, {}).get(generation, [])
	if table.is_empty():
		return -1
	return int(round(float(table[stage_of(entry)]) * STAGE_BLOCK_MULT[_system_block(entry)]))

func system_gem_cost(entry: Dictionary) -> int:
	var index := _system_block(entry)
	if index >= SYSTEMS.size() - 1:
		return -1
	var kind := String(item_info(String(entry.get("id", ""))).get("kind", ""))
	var generation := generation_of(String(entry.get("id", "")))
	var table: Array = SYSTEM_GEMS.get(kind, {}).get(generation, [])
	return int(table[index]) if not table.is_empty() else -1

func available_stage_cards(entry: Dictionary) -> int:
	var asset_id := String(entry.get("id", ""))
	var kind := String(item_info(asset_id).get("kind", ""))
	if kind not in ["drone", "weapon"]:
		return 0
	return card_count(asset_id) + card_count("general_%s" % kind)

func stage_card_id(entry: Dictionary) -> String:
	var asset_id := String(entry.get("id", ""))
	if card_count(asset_id) > 0:
		return asset_id
	var kind := String(item_info(asset_id).get("kind", ""))
	if kind not in ["drone", "weapon"]:
		return ""
	var general_id := "general_%s" % kind
	return general_id if card_count(general_id) > 0 else ""

func upgrade_stage_at(kind: String, index: int) -> String:
	var inventory: Array = []
	if kind == "drone":
		inventory.assign(roster)
		inventory.append_array(hangar)
	else:
		inventory.assign(weapons)
	if index < 0 or index >= inventory.size():
		return "Invalid selection."
	var entry: Dictionary = inventory[index]
	if String(entry.get("id", "")) == "":
		return "Nothing to upgrade."
	if not is_ready(entry):
		return "This unit is not operational."
	var cost := stage_cost(entry)
	if cost < 0:
		return "No stage upgrades left at this System."
	var card_id := stage_card_id(entry)
	if card_id == "":
		return "Not enough upgrade cards."
	if coins < cost:
		return "Not enough coins."
	var previous := _inventory_snapshot()
	cards[card_id] = card_count(card_id) - 1
	entry.stage = stage_of(entry) + 1
	if kind == "weapon" and is_weapon_pair(String(entry.id)):
		for paired in weapons:
			if paired != entry and String(paired.get("id", "")) == String(entry.id) and is_ready(paired):
				paired.stage = entry.stage
	coins -= cost
	if not _commit_inventory_change(previous):
		return "Could not save the upgrade. No changes were made."
	return ""

func upgrade_system(entry: Dictionary) -> bool:
	if not is_ready(entry) or entry.get("id", "") == "":
		return false
	var index := SYSTEMS.find(int(entry.get("system", 0)))
	if index < 0 or index == SYSTEMS.size() - 1:
		return false
	if stage_of(entry) < STAGE_COUNT:
		return false
	entry.system = SYSTEMS[index + 1]
	entry.stage = 0
	return true

func upgrade_system_at(kind: String, index: int) -> String:
	var inventory: Array = []
	if kind == "drone":
		inventory.assign(roster)
		inventory.append_array(hangar)
	else:
		inventory.assign(weapons)
	if index < 0 or index >= inventory.size():
		return "Invalid selection."
	var entry: Dictionary = inventory[index]
	if String(entry.get("id", "")) == "":
		return "Nothing to upgrade."
	if not is_ready(entry):
		return "This unit is not operational."
	if int(entry.get("system", 3)) >= int(SYSTEMS[SYSTEMS.size() - 1]):
		return "System is already maxed."
	if stage_of(entry) < STAGE_COUNT:
		return "Complete all %d stage upgrades first." % STAGE_COUNT
	var cost := system_gem_cost(entry)
	if cost < 0:
		return "System is already maxed."
	if gems < cost:
		return "Not enough gems."
	var previous := _inventory_snapshot()
	if not upgrade_system(entry):
		return "System is already maxed."
	if kind == "weapon" and is_weapon_pair(String(entry.id)):
		for paired in weapons:
			if paired != entry and String(paired.get("id", "")) == String(entry.id) and is_ready(paired):
				paired.system = entry.system
				paired.stage = 0
	gems -= cost
	if not _commit_inventory_change(previous):
		return "Could not save the upgrade. No changes were made."
	return ""

func drone_stat(asset_id: String, key: String, entry: Dictionary = {}) -> float:
	var base := float(DRONE_STATS.get(asset_id, {}).get(key, 0.0))
	var stage := stage_of(entry)
	if stage == 0:
		return base
	if key == "hp":
		return base * (1.0 + 0.02 * stage)
	if key == "speed":
		return base * (1.0 + 0.01 * stage)
	return base

func ability_of(asset_id: String) -> Dictionary:
	return ABILITIES.get(asset_id, {})

func weapon_stat(asset_id: String, key: String) -> Variant:
	return WEAPON_STATS.get(asset_id, {}).get(key, 0)

func weapon_damage_per_mag(asset_id: String) -> int:
	return int(weapon_stat(asset_id, "damage")) * int(weapon_stat(asset_id, "mag"))

func chassis_limit(entry: Dictionary) -> int:
	if entry.get("id", "") == "":
		return 0
	var carrier: String = DroneCatalog.AIRFRAMES[entry.id].carrier
	return int(CHASSIS_LIMITS[carrier][int(entry.system)])

func weapon_capacity(weapon_id: String) -> int:
	return int(DroneCatalog.AIRFRAMES[weapon_id].capacity)

func chassis_used(drone_id: String) -> int:
	var total := 0
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		var weapon_id := weapon_at(drone_id, side)
		if weapon_id != "":
			total += weapon_capacity(weapon_id)
	return total

func equip_weapon(weapon_index: int, drone_id: String, side: int) -> bool:
	if weapon_index < 0 or weapon_index >= weapons.size() or side not in [SIDE_LEFT, SIDE_RIGHT]:
		return false
	var weapon: Dictionary = weapons[weapon_index]
	if not is_ready(weapon):
		return false
	var drone: Dictionary = {}
	for entry in roster:
		if entry.id == drone_id and is_ready(entry):
			drone = entry
			break
	if drone.is_empty():
		return false
	var target := "%s:%s" % [drone_id, side_tag(side)]
	var other := "%s:%s" % [drone_id, side_tag(-side)]
	var used := weapon_capacity(weapon.id)
	for i in weapons.size():
		if i != weapon_index and weapons[i].mount == other and is_ready(weapons[i]):
			used += weapon_capacity(weapons[i].id)
	if used > chassis_limit(drone):
		return false
	var previous := _inventory_snapshot()
	for entry in weapons:
		if entry.mount == target:
			entry.mount = ""
	weapon.mount = target
	return _commit_inventory_change(previous)

func unequip_weapon(weapon_index: int) -> bool:
	if weapon_index < 0 or weapon_index >= weapons.size():
		return false
	var previous := _inventory_snapshot()
	weapons[weapon_index].mount = ""
	return _commit_inventory_change(previous)

func is_ready(entry: Dictionary) -> bool:
	return int(entry.get("state", STATE_LOCKED)) == STATE_READY

func state_value(entry: Dictionary) -> int:
	return int(entry.get("state", STATE_LOCKED))

func state_label(entry: Dictionary) -> String:
	match int(entry.get("state", STATE_LOCKED)):
		STATE_READY:
			return "ready"
		STATE_DESTROYED:
			return "destroyed"
		_:
			return "locked"

func fielded_count() -> int:
	var total := 0
	for entry in roster:
		if is_ready(entry):
			total += 1
	return total

# A battle needs at least one ready drone that actually carries a weapon; an
# unarmed drone cannot fight, so it must not let the player into a match.
func can_battle() -> bool:
	for entry in roster:
		if not is_ready(entry) or String(entry.get("id", "")) == "":
			continue
		var id := String(entry.id)
		if weapon_at(id, SIDE_LEFT) != "" or weapon_at(id, SIDE_RIGHT) != "":
			return true
	return false

func side_tag(side: int) -> String:
	return "L" if side == SIDE_LEFT else "R"

func weapon_entry_at(drone_id: String, side: int) -> Dictionary:
	var tag := "%s:%s" % [drone_id, side_tag(side)]
	for entry in weapons:
		if entry.get("mount", "") == tag and is_ready(entry):
			return entry
	return {}

func weapon_at(drone_id: String, side: int) -> String:
	return String(weapon_entry_at(drone_id, side).get("id", ""))

func loadout_text(entry: Dictionary) -> String:
	var drone_id := String(entry.get("id", ""))
	if drone_id == "":
		return ""
	var lines := PackedStringArray()
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		var weapon := weapon_entry_at(drone_id, side)
		var text := "NONE" if weapon.is_empty() else "%s · S%d" % [weapon.name, weapon.system]
		lines.append("%s %s" % [side_tag(side), text])
	return "\n".join(lines)
