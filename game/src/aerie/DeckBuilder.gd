extends Node3D

signal pad_pressed(index: int, event: InputEvent)

const DroneCatalog := preload("res://src/core/DroneCatalog.gd")
const AerieAssets := preload("res://src/aerie/AerieAssets.gd")
const ToonStyle := preload("res://src/core/ToonStyle.gd")
const ROLE_SCALE := {"sparrow": 0.8, "hornet": 1.2, "aegis": 1.0, "vesper": 0.9, "falcon": 1.1, "phantom": 1.0}
const CARRIER_LENGTH := 80.0
const PAD_SPACING := 6.0
const PAD_SIZE := 4.6
const PAD_Z := 3.0

var _pending: Array[Dictionary] = []
var _pad_scene: PackedScene
var _carrier: Node3D

func _ready() -> void:
	_carrier = (load(AerieAssets.path_for("carrier", GameState.graphics_tier)) as PackedScene).instantiate()
	_carrier.name = "Carrier"
	var bounds := DroneCatalog.mesh_bounds(_carrier)
	if bounds.size.x > bounds.size.z:
		_carrier.rotate_y(PI * 0.5)
	_carrier.scale = Vector3.ONE * CARRIER_LENGTH
	ToonStyle.apply(_carrier)
	add_child(_carrier)
	_carrier.position.y = -_surface_height(0.0, PAD_Z)
	_pad_scene = load(AerieAssets.path_for("pad", GameState.graphics_tier)) as PackedScene
	_sea()
	_pads()

func _process(_delta: float) -> void:
	for i in range(_pending.size() - 1, -1, -1):
		var job: Dictionary = _pending[i]
		var status := ResourceLoader.load_threaded_get_status(job.path)
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		_pending.remove_at(i)
		if status != ResourceLoader.THREAD_LOAD_LOADED:
			push_error("Could not load Aerie asset: %s" % job.path)
			continue
		var packed := DroneCatalog.take(job.path)
		if job.has("parent"):
			var socket_name := "WeaponLeft" if int(job.side) < 0 else "WeaponRight"
			var socket: Marker3D = job.parent.get_node(socket_name)
			var weapon := DroneCatalog.rig_weapon(packed, job.weapon_id, int(job.side), absf(socket.position.x), String(job.get("drone_id", "")))
			socket.add_child(weapon)
		else:
			_place_drone(packed, job)

func _place_drone(packed: PackedScene, job: Dictionary) -> void:
	var role_scale := float(ROLE_SCALE.get(job.entry.id, 1.0))
	var scale_factor := DroneCatalog.scale_for(job.entry.id, role_scale)
	var half_height: float = DroneCatalog.AIRFRAMES[job.entry.id].size.y * scale_factor * 0.5
	var drone := DroneCatalog.rig(packed, job.entry.id, role_scale, job.at, half_height + 0.04)
	drone.name = job.entry.id
	add_child(drone)
	for side in [GameState.SIDE_LEFT, GameState.SIDE_RIGHT]:
		var weapon_id := GameState.weapon_at(job.entry.id, side)
		if weapon_id == "":
			continue
		var path := DroneCatalog.request(weapon_id, "player", GameState.graphics_tier)
		if path != "":
			_pending.append({"path": path, "parent": drone, "side": side, "weapon_id": weapon_id, "drone_id": job.entry.id})

func _pads() -> void:
	var count := GameState.roster.size()
	for i in count:
		var entry: Dictionary = GameState.roster[i]
		var x := (float(i % 2) - 0.5) * PAD_SPACING
		var z := PAD_Z + floorf(float(i) / 2.0) * 7.0
		var at := Vector3(x, _surface_height(x, z), z)
		var pad := _pad_scene.instantiate() as Node3D
		pad.name = "LandingPad%d" % (i + 1)
		ToonStyle.apply(pad)
		var bounds := DroneCatalog.mesh_bounds(pad)
		var s := PAD_SIZE / maxf(bounds.size.x, bounds.size.z)
		pad.scale = Vector3.ONE * s
		pad.position = at - Vector3(0, bounds.position.y * s, 0)
		add_child(pad)
		var pick := Area3D.new()
		pick.name = "PadPick%d" % (i + 1)
		pick.input_ray_pickable = true
		var pick_shape := CollisionShape3D.new()
		var pick_box := BoxShape3D.new()
		pick_box.size = Vector3(PAD_SIZE, 2.4, PAD_SIZE)
		pick_shape.shape = pick_box
		pick.add_child(pick_shape)
		pick.position = at + Vector3(0, 1.0, 0)
		add_child(pick)
		pick.input_event.connect(_on_pad_input.bind(i))
		var top := at + Vector3(0, bounds.size.y * s, 0)
		var label := Label3D.new()
		label.text = String(entry.name) if entry.id != "" else "EMPTY"
		label.font_size = 48
		label.pixel_size = 0.012
		label.outline_size = 0
		label.modulate = Color(0.95, 0.85, 0.65)
		label.rotation_degrees.x = -90.0
		label.position = at + Vector3(0, 0.03, PAD_SIZE * 0.5 + 0.6)
		add_child(label)
		if GameState.is_ready(entry):
			var path := DroneCatalog.request(entry.id, "player", GameState.graphics_tier)
			if path != "":
				_pending.append({"path": path, "at": top, "entry": entry})

func _on_pad_input(_camera: Node, event: InputEvent, _position: Vector3, _normal: Vector3, _shape: int, index: int) -> void:
	pad_pressed.emit(index, event)

func _surface_height(x: float, z: float) -> float:
	var height := -INF
	for mesh_node in _carrier.find_children("*", "MeshInstance3D", true, false):
		var instance := mesh_node as MeshInstance3D
		var faces := instance.mesh.get_faces()
		var transform := global_transform.affine_inverse() * instance.global_transform
		for i in range(0, faces.size(), 3):
			var hit: Variant = Geometry3D.segment_intersects_triangle(
				Vector3(x, 100, z), Vector3(x, -100, z),
				transform * faces[i], transform * faces[i + 1], transform * faces[i + 2])
			if hit != null:
				height = maxf(height, hit.y)
	if height == -INF:
		push_error("Landing pad is outside the carrier deck at (%s, %s)" % [x, z])
		return 0.0
	return height

func _sea() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(1400, 1400)
	var material := StandardMaterial3D.new()
	material.albedo_color = Color(0.025, 0.09, 0.15)
	material.roughness = 1.0
	material.metallic = 0.0
	material.metallic_specular = 0.1
	var sea := MeshInstance3D.new()
	sea.mesh = plane
	sea.material_override = material
	sea.position.y = _carrier.position.y + 0.6
	add_child(sea)
