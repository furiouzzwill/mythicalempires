extends RefCounted
## Cosmetic only; the source meshes, rigs and shared material resources stay intact.
const DYE_SHADER := preload("res://shaders/valorian_cloth_dye.gdshader")
const PALETTES := {
	"royal": Color("#41638D"),
	"moss": Color("#718550"),
	"ember": Color("#A85844"),
}

static func apply(body: Node3D, palette: String) -> void:
	if not PALETTES.has(palette) or palette == "royal":
		return
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh == null:
			continue
		for i in range(part.mesh.get_surface_count()):
			var original := part.get_active_material(i) as StandardMaterial3D
			if original == null or original.albedo_texture == null:
				continue
			var base := original.duplicate() as StandardMaterial3D
			var cloth := ShaderMaterial.new()
			cloth.shader = DYE_SHADER
			cloth.set_shader_parameter("source_atlas", original.albedo_texture)
			cloth.set_shader_parameter("dye", PALETTES[palette])
			cloth.set_shader_parameter("uv_scale", Vector2(original.uv1_scale.x, original.uv1_scale.y))
			cloth.set_shader_parameter("uv_offset", Vector2(original.uv1_offset.x, original.uv1_offset.y))
			base.next_pass = cloth
			part.set_surface_override_material(i, base)
