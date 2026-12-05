extends Object
## Airframe table: which glb to load for a team + graphics tier, plus the
## bounds each exporter baked in so pads can scale without runtime AABB math.

const ToonStyle := preload("res://src/core/ToonStyle.gd")

const TIER_LOW := 0
const TIER_MID := 1
const TIER_HIGH := 2

const DISPLAY_BASE := 2.2
const DISPLAY_MAX := 4.0

const PLAYER_SUFFIX := {TIER_LOW: "low", TIER_MID: "mid", TIER_HIGH: "high"}
# The enemy set only shipped two meshes: low_mid and a "high" that is the mid mesh.
const ENEMY_SUFFIX := {TIER_LOW: "low_mid", TIER_MID: "low_mid", TIER_HIGH: "high"}

static var _mount_anchors := {}

# Live overrides written by the mount-calibration editor and merged over
# AIRFRAMES so the editor preview and the shipped rig use one code path.
# Values default to the table, so an empty override set is byte-identical to
# the old behavior.
static var overrides := {}

static func merged_spec(airframe: String) -> Dictionary:
	var base: Dictionary = AIRFRAMES.get(airframe, {}).duplicate(true)
	var ov: Dictionary = overrides.get(airframe, {})
	for key in ov:
		base[key] = ov[key]
	return base

static func reset_anchor_cache() -> void:
	_mount_anchors = {}

# Per-side deltas authored by the calibration editor and baked into AIRFRAMES.
# Stored on the drone as gun_pos_left/right (Vector3 or [x,y,z]) and
# gun_yaw_left/right (degrees). Read from the merged spec so shipped defaults
# and editor overrides share one path.
static func gun_offset(drone_id: String, side: int) -> Vector3:
	var spec: Dictionary = merged_spec(drone_id)
	var value = spec.get("gun_pos_left" if side < 0 else "gun_pos_right", Vector3.ZERO)
	if value is Array:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return value

static func gun_yaw(drone_id: String, side: int) -> float:
	return float(merged_spec(drone_id).get("gun_yaw_left" if side < 0 else "gun_yaw_right", 0.0))

# Authored mount rotation (degrees) copied verbatim from the Blender sample's gun
# node. Present only for airframes with an exact mount; drives identity attachment.
static func gun_rot(drone_id: String, side: int) -> Vector3:
	var spec: Dictionary = merged_spec(drone_id)
	var value = spec.get("gun_rot_left" if side < 0 else "gun_rot_right", Vector3.ZERO)
	if value is Array:
		return Vector3(float(value[0]), float(value[1]), float(value[2]))
	return value

# Exact mode: the drone carries an authored gun_rot_* transform, so the weapon is
# bolted at the sample node verbatim (distance 0) instead of the seat heuristic.
static func has_exact_mount(drone_id: String, side: int) -> bool:
	return merged_spec(drone_id).has("gun_rot_left" if side < 0 else "gun_rot_right")

const AIRFRAMES := {
	"sparrow": {
		"file": "Sparrow_drone",
		"kind": "drone",
		"generation": 1,
		"carrier": "low",
		"size": Vector3(0.94, 1.0, 0.88),
		"center": Vector3(0, 0.5, 0),
		"yaw": 0.0,
		# KNT-6's mesh faces forward at ~+90 (as the Hornet socket bolts it); the legacy
		# -90 points it backward on this hull, so spin it 180. KNT-4 (+90) is already right.
		# The Breaker/VOLT meshes are authored nose-back for the legacy seat path, so
		# spin them 180 to face forward too.
		"weapon_yaw_add": {"striker_knt6": 180.0, "breaker": 180.0, "breaker_volt6": 180.0},
		# The right gun seats a touch past the hull rim; pull it inboard. The left gun
		# is already flush (the seat math is asymmetric for this off-center mesh), so it
		# gets no nudge — pushing it in too buries it inside the hull.
		"weapon_nudge": {
			"striker": {"right": Vector3(-0.09, 0, 0), "left": Vector3.ZERO},
			"striker_knt6": {"right": Vector3(-0.09, 0, 0), "left": Vector3.ZERO},
		},
		# Round hull fills the frame at the size-based chase distance; pull the cam back.
		"cam_dist_mul": 1.6,
	},
	"hornet": {
		"file": "Hornet_drone",
		"kind": "drone",
		"generation": 2,
		"carrier": "low",
		"size": Vector3(0.73, 0.41, 1.0),
		"center": Vector3(0, 0.202, 0),
		# The glb's hull node tilt is compensated inside its own geometry, so the
		# hull already sits level in the root frame: keep the root at identity.
		# Gun mounts are copied verbatim from the Blender sample (hornet sample.glb):
		# each Striker KNT-6 node's authored position + rotation in the hull frame.
		# The weapon is attached at that exact node (distance 0), so it sits on the
		# wing sides pointing forward with the authored width. Match adds +PI so the
		# nose points away from the chase cam in flight.
		"yaw": 0.0,
		"pitch": 0.0,
		"roll": 0.0,
		"weapon_mount": Vector3(0, 0, 0),
		"weapon_yaw": 0.0,
		"weapon_toe": 0.0,
		"gun_pos_left": Vector3(-0.369757, -0.055463, 0.065501),
		"gun_pos_right": Vector3(0.298346, -0.052026, 0.068796),
		"gun_rot_left": Vector3(-1.722594, 90.38496, 2.378618),
		"gun_rot_right": Vector3(-1.722594, 87.60408, 2.378618),
		# Heavy Breaker guns are bulky relative to the slim hull; proportion them down.
		"weapon_scale_mul": {"breaker": 0.55, "breaker_volt6": 0.55},
		# Net facing (deg) at the authored slot; VOLT-4's muzzle is authored opposite,
		# so spin it 180 from its legacy 180 to face forward.
		"weapon_yaw_exact": {"breaker": 0.0},
		# KNT-4's mesh is centered on its origin while the KNT-6/Breaker bodies sit
		# ~0.21 above theirs; lift it to the same side level.
		"weapon_pos_exact": {"striker": Vector3(0, 0.211, 0)},
		"weapon_sym_x": {"striker": true},
	},
	"aegis": {
		"file": "Aegis_drone",
		"kind": "drone",
		"generation": 2,
		"carrier": "high",
		"size": Vector3(1.9, 0.61, 1.9),
		"center": Vector3(0, 0.005, 0),
		"yaw": 0.0,
		# Legacy seat path: the KNT-6/Breaker/VOLT meshes face backward at their base
		# yaw on this hull, so spin them 180 to face forward. The Striker (+90) is right.
		"weapon_yaw_add": {"striker_knt6": 180.0, "breaker": 180.0, "breaker_volt6": 180.0},
	},
	"striker": {
		"file": "Striker_KNT-4",
		"kind": "weapon",
		"generation": 1,
		"capacity": 4,
		"mount_scale": 0.55,
		"size": Vector3(1.9, 0.51, 0.22),
		"center": Vector3(0, 0, 0),
		"yaw": 90.0,
	},
	"striker_knt6": {
		"asset": "striker_knt6",
		"kind": "weapon",
		"generation": 2,
		"capacity": 6,
		"mount_scale": 1.05,
		"yaw": -90.0,
	},
	"breaker": {
		"asset": "breaker",
		"kind": "weapon",
		"generation": 2,
		"capacity": 4,
		"mount_scale": 0.95,
		"yaw": 180.0,
	},
	"breaker_volt6": {
		"asset": "breaker_volt6",
		"kind": "weapon",
		"generation": 3,
		"capacity": 6,
		"mount_scale": 1.05,
		"yaw": 180.0,
	},
	# --- New Gen 3-6 content. Single authored mesh reused across LOD tiers; drones
	# use the legacy seat path (no exact mount) so sockets derive from hull bounds.
	# Weapon yaw aligns each mesh's long axis to the drone's forward (Z): the X-long
	# sniper meshes take 90 like the Striker, the Z-long meshes stay at 0.
	"vesper": {
		"file": "Vesper_drone",
		"kind": "drone",
		"generation": 3,
		"carrier": "low",
		"size": Vector3(0.887, 0.297, 1.0),
		"center": Vector3(0, 0.0, 0),
		"yaw": 0.0,
		# Authored nose along +X; the rig rotates it to the convention (+Z) so mounts,
		# facing, seat, reload tilt and flight heading all read the same axes as every
		# other drone. Declare the mesh's forward here instead of hand-tuning each gun.
		"forward": Vector3(1, 0, 0),
		# Tuck the guns inboard from the swept-wing tips, under the wing roots.
		"weapon_inboard": 0.6,
		# Legacy seat path: spin the KNT-6/Breaker/VOLT meshes 180 to face forward, as on Sparrow/Aegis.
		"weapon_yaw_add": {"striker_knt6": 180.0, "breaker": 180.0, "breaker_volt6": 180.0},
		"weapon_drop": 0.06,
	},
	"falcon": {
		"file": "Falcon_drone",
		"kind": "drone",
		"generation": 3,
		"carrier": "high",
		"size": Vector3(0.899, 0.442, 1.0),
		"center": Vector3(0, 0.0, 0),
		"yaw": 0.0,
		"forward": Vector3(1, 0, 0),
		# Pull the guns inboard from the rotor-pod outer edge, under the rotors.
		"weapon_inboard": 0.6,
		# Legacy seat path: spin the KNT-6/Breaker/VOLT meshes 180 to face forward, as on Sparrow/Aegis.
		"weapon_yaw_add": {"striker_knt6": 180.0, "breaker": 180.0, "breaker_volt6": 180.0},
		"weapon_drop": 0.10,
	},
	"phantom": {
		"file": "Phantom_drone",
		"kind": "drone",
		"generation": 3,
		"carrier": "high",
		"size": Vector3(0.736, 0.192, 1.0),
		"center": Vector3(0, 0.0, 0),
		"yaw": 0.0,
		"forward": Vector3(1, 0, 0),
		# Pull the guns inboard from the rotor-pod outer edge, under the rotors.
		"weapon_inboard": 0.6,
		# Legacy seat path: spin the KNT-6/Breaker/VOLT meshes 180 to face forward, as on Sparrow/Aegis.
		"weapon_yaw_add": {"striker_knt6": 180.0, "breaker": 180.0, "breaker_volt6": 180.0},
		"weapon_drop": 0.08,
	},
	"apex_apx6": {
		"asset": "apex_apx6",
		"kind": "weapon",
		"generation": 3,
		"capacity": 6,
		"mount_scale": 0.9,
		"size": Vector3(0.098, 0.164, 1.0),
		"center": Vector3(0, 0.082, 0),
		"yaw": 0.0,
	},
	"apex_apx8": {
		"asset": "apex_apx8",
		"kind": "weapon",
		"generation": 4,
		"capacity": 8,
		"mount_scale": 0.9,
		"size": Vector3(1.0, 0.341, 0.315),
		"center": Vector3(0, 0.171, 0.046),
		"yaw": 90.0,
	},
	"apex_apx12": {
		"asset": "apex_apx12",
		"kind": "weapon",
		"generation": 5,
		"capacity": 12,
		"mount_scale": 0.9,
		"size": Vector3(1.0, 0.293, 0.196),
		"center": Vector3(0, 0.202, 0.08),
		"yaw": 90.0,
	},
	"lynx_lnx8": {
		"asset": "lynx_lnx8",
		"kind": "weapon",
		"generation": 4,
		"capacity": 8,
		"mount_scale": 0.9,
		"size": Vector3(0.083, 0.183, 1.0),
		"center": Vector3(0.042, 0.091, 0),
		"yaw": 0.0,
	},
	"lynx_lnx12": {
		"asset": "lynx_lnx12",
		"kind": "weapon",
		"generation": 5,
		"capacity": 12,
		"mount_scale": 0.9,
		"size": Vector3(1.0, 0.169, 0.149),
		"center": Vector3(0, 0.084, 0),
		"yaw": 90.0,
	},
	"lynx_lnx16": {
		"asset": "lynx_lnx16",
		"kind": "weapon",
		"generation": 6,
		"capacity": 16,
		"mount_scale": 0.9,
		"size": Vector3(0.207, 0.3, 1.0),
		"center": Vector3(0, 0.0, 0),
		"yaw": 0.0,
	},
}

static func path_for(airframe: String, team: String, tier: int) -> String:
	var spec: Dictionary = AIRFRAMES.get(airframe, {})
	if spec.is_empty():
		return ""
	if spec.has("asset"):
		return "res://assets/weapons/%s_%s.glb" % [spec.asset, PLAYER_SUFFIX.get(tier, "mid")]
	if team == "enemy":
		return "res://assets/drones/enemy/enemy_%s_%s.glb" % [spec.file, ENEMY_SUFFIX.get(tier, "high")]
	return "res://assets/drones/player/player_%s_%s.glb" % [spec.file, PLAYER_SUFFIX.get(tier, TIER_MID)]

static func request(airframe: String, team: String, tier: int) -> String:
	var path := path_for(airframe, team, tier)
	if path == "" or not ResourceLoader.exists(path):
		return ""
	if ResourceLoader.load_threaded_request(path) != OK:
		return ""
	return path

static func take(path: String) -> PackedScene:
	var loaded: Resource = ResourceLoader.load_threaded_get(path)
	return loaded as PackedScene

static func scale_for(airframe: String, role_scale: float) -> float:
	var spec: Dictionary = AIRFRAMES.get(airframe, {})
	if spec.is_empty():
		return role_scale
	var longest: float = maxf(maxf(spec.size.x, spec.size.y), spec.size.z)
	var s := DISPLAY_BASE * role_scale
	return minf(s, DISPLAY_MAX / longest)

# Places a weapon socket at the authored mount (position + rotation). Shared by
# rig() and any viewer that builds its own sockets so exact mounts stay aligned.
static func place_socket(socket: Marker3D, airframe: String, side: int) -> void:
	socket.position = mount_offset(airframe, side) + gun_offset(airframe, side)
	socket.rotation_degrees = gun_rot(airframe, side)

static func rig(packed: PackedScene, airframe: String, role_scale: float, at: Vector3, hover: float) -> Node3D:
	var model: Node3D = packed.instantiate() as Node3D
	for child in model.get_children():
		if child is Camera3D or child is Light3D:
			child.queue_free()
	var spec: Dictionary = merged_spec(airframe)
	var s := scale_for(airframe, role_scale)
	# The returned node is the aligned socket frame: authored yaw/pitch/roll live here
	# and sockets are its children, so the mount heuristic, seat, reload tilt and muzzle
	# caching all read the convention axes (nose +Z, sides ±X) regardless of how the mesh
	# was authored. The raw glb is a child rotated onto those axes by its forward vector.
	var root := Node3D.new()
	root.scale = Vector3(s, s, s)
	root.rotation_degrees = Vector3(float(spec.get("pitch", 0.0)), float(spec.get("yaw", 0.0)), float(spec.get("roll", 0.0)))
	var center: Vector3 = spec.get("center", Vector3.ZERO)
	# Center on the container so the mesh AND its sockets share the same offset; if the
	# centering lived on the mesh child the sockets would float up by center.
	root.position = at + Vector3(0, hover, 0) - center * s
	model.scale = Vector3.ONE
	model.rotation_degrees = Vector3(0, _forward_align_yaw(spec), 0)
	model.position = Vector3.ZERO
	root.add_child(model)
	for side in [-1, 1]:
		var socket := Marker3D.new()
		socket.name = "WeaponLeft" if side < 0 else "WeaponRight"
		place_socket(socket, airframe, side)
		root.add_child(socket)
	ToonStyle.apply(model)
	return root

# Yaw (degrees) that rotates a mesh's authored forward vector onto the convention +Z.
static func _forward_align_yaw(spec: Dictionary) -> float:
	var f = spec.get("forward", Vector3(0, 0, 1))
	if f is Array:
		f = Vector3(float(f[0]), float(f[1]), float(f[2]))
	return rad_to_deg(atan2(-f.x, f.z))

# Public accessor so viewers that build a model by hand (e.g. the results podium) can
# rotate the mesh onto the convention axes the same way rig() does.
static func forward_align_yaw(airframe: String) -> float:
	return _forward_align_yaw(merged_spec(airframe))

static func rig_weapon(packed: PackedScene, weapon_id: String, side: int = 1, hull_half_width: float = 0.0, drone_id: String = "") -> Node3D:
	var holder := Node3D.new()
	var model := packed.instantiate() as Node3D
	for child in model.get_children():
		if child is Camera3D or child is Light3D:
			child.free()
	# Exact mount: the socket carries the authored sample transform and the KNT-6 glb
	# mesh sits at identity, so bolt it verbatim (distance 0, no seat/yaw). Other weapons
	# have their own internal orientation/scale and use the legacy seating below.
	if drone_id != "" and weapon_id == "striker_knt6" and has_exact_mount(drone_id, side):
		model.rotation_degrees = Vector3.ZERO
		model.scale = Vector3.ONE
		model.position = Vector3.ZERO
		holder.add_child(model)
		ToonStyle.apply(model)
		return holder
	# Other weapons on an exact-mount drone: sit at the authored slot (side + height,
	# distance 0) like the KNT-6, with a per-weapon facing and scale. No legacy seat /
	# re-centering, which would drop them below the hull line.
	if drone_id != "" and has_exact_mount(drone_id, side):
		var wspec: Dictionary = merged_spec(weapon_id)
		var dspec2: Dictionary = merged_spec(drone_id)
		var facing: Dictionary = dspec2.get("weapon_yaw_exact", {})
		var net_yaw := float(facing.get(weapon_id, float(wspec.get("yaw", 0.0))))
		var ms := float(wspec.get("mount_scale", 0.5)) * float(dspec2.get("weapon_scale_mul", {}).get(weapon_id, 1.0))
		var posmap: Dictionary = dspec2.get("weapon_pos_exact", {})
		var wpos: Vector3 = posmap.get(weapon_id, Vector3.ZERO)
		# The authored left/right slots are asymmetric to suit the KNT-6 body; a thin
		# gun centered on them tucks in on one side. Symmetrize its lateral slot.
		if dspec2.get("weapon_sym_x", {}).get(weapon_id, false):
			var maxabs := maxf(absf(gun_offset(drone_id, -1).x), absf(gun_offset(drone_id, 1).x))
			wpos.x = side * maxabs - gun_offset(drone_id, side).x
		model.rotation_degrees = Vector3(0, net_yaw, 0)
		model.scale = Vector3.ONE * ms
		model.position = wpos
		holder.add_child(model)
		var slot2 := Transform3D(Basis.from_euler(gun_rot(drone_id, side) * (PI / 180.0)), Vector3.ZERO)
		model.transform = slot2.inverse() * model.transform
		ToonStyle.apply(model)
		return holder
	var spec: Dictionary = merged_spec(weapon_id)
	var yaw := float(spec.get("yaw", 0.0))
	var pitch := float(spec.get("pitch", 0.0))
	var roll := float(spec.get("roll", 0.0))
	if drone_id != "" and AIRFRAMES.has(drone_id):
		var dspec: Dictionary = merged_spec(drone_id)
		yaw += float(dspec.get("weapon_yaw", 0.0))
		pitch += float(dspec.get("weapon_pitch", 0.0))
		roll += float(dspec.get("weapon_roll", 0.0))
		# Splay each gun outward along the drone's swept wing line; side mirrors it.
		yaw += side * float(dspec.get("weapon_toe", 0.0))
		# Per-side fine-tune from the calibration editor (independent left/right).
		yaw += gun_yaw(drone_id, side)
		# Per-weapon facing addend for this hull (e.g. Sparrow KNT-6 needs a 180 spin).
		yaw += float(dspec.get("weapon_yaw_add", {}).get(weapon_id, 0.0))
	model.rotation_degrees = Vector3(pitch, yaw, roll)
	var mount_scale := float(spec.get("mount_scale", 0.5))
	model.scale = Vector3.ONE * mount_scale
	holder.add_child(model)
	var bounds := mesh_bounds(model)
	# A straight weapon bolted to the widest rim floats past the hull, which curves
	# in fore/aft. Sink it inboard by about half its own length so the body seats
	# against the hull silhouette. Cap the seat by a fraction of hull half-width so
	# slim drones (Sparrow/Hornet) never swallow the gun, while broad hulls (Aegis)
	# are limited by the weapon's own length and still seat flush.
	var seat := 0.025
	if hull_half_width > 0.0:
		seat = minf(bounds.size.z * 0.25, hull_half_width * 0.28)
		# Never sink a gun deeper than a fraction of its own lateral thickness,
		# otherwise a slim hull (Sparrow) swallows a thin gun like the Striker whole.
		seat = minf(seat, bounds.size.x * 0.3)
	var contact_x := bounds.position.x if side > 0 else bounds.end.x
	model.position -= Vector3(contact_x + side * seat, bounds.get_center().y, bounds.get_center().z)
	# Per-weapon lateral nudge to seat a gun that still floats past the hull rim
	# after the generic seat heuristic. A Vector3 mirrors its x across both sides;
	# a Dictionary of "left"/"right" -> Vector3 applies a direct per-side offset.
	# The seat math is asymmetric for an off-center gun mesh, so one mount can need
	# an inboard nudge while the other is already flush and must not be pushed in.
	if drone_id != "" and AIRFRAMES.has(drone_id):
		var nudge_map: Dictionary = merged_spec(drone_id).get("weapon_nudge", {})
		if nudge_map.has(weapon_id):
			var nval = nudge_map[weapon_id]
			if nval is Vector3:
				model.position += Vector3(nval.x * side, nval.y, nval.z)
			else:
				model.position += nval.get("right" if side > 0 else "left", Vector3.ZERO)
	ToonStyle.apply(model)
	return holder

static func mesh_bounds(node: Node3D, parent_transform := Transform3D.IDENTITY) -> AABB:
	var transform := parent_transform * node.transform
	var bounds := AABB()
	var found := false
	if node is MeshInstance3D and node.mesh != null:
		bounds = transform * node.get_aabb()
		found = true
	for child in node.get_children():
		if child is Node3D:
			var child_bounds := mesh_bounds(child, transform)
			if child_bounds.size != Vector3.ZERO:
				bounds = bounds.merge(child_bounds) if found else child_bounds
				found = true
	return bounds

static func mount_offset(drone_id: String, side: int) -> Vector3:
	var key := "%s:%d" % [drone_id, side]
	if not _mount_anchors.has(key):
		var spec: Dictionary = merged_spec(drone_id)
		if spec.has("weapon_mount"):
			var m = spec.weapon_mount
			if m is Array:
				m = Vector3(float(m[0]), float(m[1]), float(m[2]))
			_mount_anchors[key] = Vector3(side * absf(m.x), m.y, m.z)
		else:
			# The extreme rim vertex lands on the wingtip / rotor-pod outer edge, so guns
			# float outboard. Pull the socket inboard by a per-drone fraction (1.0 = rim,
			# smaller = closer to the hull) so they tuck under the rotors, and drop it a
			# little so the gun clears the motors/body it would otherwise clip.
			var anchor := _surface_anchor(drone_id, side)
			anchor.x *= float(spec.get("weapon_inboard", 1.0))
			anchor.y -= float(spec.get("weapon_drop", 0.0))
			_mount_anchors[key] = anchor
	return _mount_anchors[key]

# Anchors come from the mid mesh so every graphics tier shares one mount point.
# Vertices are sampled in the rig's aligned frame (mesh rotated onto the convention
# axes) so the extreme ±X is the drone's true lateral side even when the glb was
# authored nose-along-X.
static func _surface_anchor(drone_id: String, side: int) -> Vector3:
	var spec: Dictionary = merged_spec(drone_id)
	var size: Vector3 = spec.get("size", Vector3.ONE)
	var align_yaw := _forward_align_yaw(spec)
	var align := Basis.from_euler(Vector3(0, deg_to_rad(align_yaw), 0))
	# Fallback half-width along the aligned lateral (X) axis, in case the mesh is missing.
	var a := deg_to_rad(align_yaw)
	var half_x := absf(size.x * 0.5 * cos(a)) + absf(size.z * 0.5 * sin(a))
	var fallback: Vector3 = spec.get("center", Vector3.ZERO) + Vector3(side * half_x, 0, 0)
	var path := path_for(drone_id, "player", TIER_MID)
	if path == "" or not ResourceLoader.exists(path):
		return fallback
	var packed := ResourceLoader.load(path) as PackedScene
	if packed == null:
		return fallback
	var root := packed.instantiate() as Node3D
	if root == null:
		return fallback
	var result := _extreme_vertex(root, Transform3D(align), side, fallback, -INF if side > 0 else INF)
	root.free()
	return result[0]

static func _extreme_vertex(node: Node3D, xform: Transform3D, side: int, best: Vector3, best_x: float) -> Array:
	var transform := xform * node.transform
	if node is MeshInstance3D and node.mesh != null:
		for surface in node.mesh.get_surface_count():
			var verts: PackedVector3Array = node.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for vertex in verts:
				var point := transform * vertex
				if (side > 0 and point.x > best_x) or (side < 0 and point.x < best_x):
					best_x = point.x
					best = point
	for child in node.get_children():
		if child is Node3D:
			var result := _extreme_vertex(child, transform, side, best, best_x)
			best = result[0]
			best_x = result[1]
	return [best, best_x]
