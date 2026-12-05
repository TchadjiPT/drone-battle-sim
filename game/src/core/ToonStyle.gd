extends Object

const TOON_SHADER := preload("res://assets/shaders/toon.gdshader")

static func apply(root: Node) -> void:
	if root == null:
		return
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	if root is MeshInstance3D:
		meshes.push_front(root)
	for child in meshes:
		var mesh := child as MeshInstance3D
		if mesh.mesh == null:
			continue
		for surface in mesh.mesh.get_surface_count():
			var source := mesh.get_active_material(surface)
			if source is ShaderMaterial and (source as ShaderMaterial).shader == TOON_SHADER:
				continue
			var material := ShaderMaterial.new()
			material.shader = TOON_SHADER
			var color := Color.WHITE
			var texture: Texture2D = null
			if source is BaseMaterial3D:
				var base := source as BaseMaterial3D
				color = base.albedo_color
				texture = base.albedo_texture
			material.set_shader_parameter("albedo_color", color)
			if texture != null:
				material.set_shader_parameter("albedo_texture", texture)
			mesh.set_surface_override_material(surface, material)
