extends RefCounted
## Shared between the creator and the equipped character in the world.
const DYE_SHADER := preload("res://shaders/valorian_cloth_dye.gdshader")
const FACE_MODIFIER := preload("res://scripts/playtest/valorian_face_proportion.gd")
const MASK_PATH := "res://assets/characters/playtest/looks/%s_uv.png"
const PALETTES := {"royal": Color("#41638D"), "moss": Color("#718550"), "ember": Color("#A85844")}
const HAIR := {"original": Color("#48301f"), "copper": Color("#8e4b34"),
	"ash": Color("#887869"), "black": Color("#352e36")}
const SKIN := {"original": Vector3.ONE, "fair": Vector3(1.17, 1.21, 1.27),
	"olive": Vector3(0.80, 0.87, 0.70), "deep": Vector3(0.55, 0.48, 0.41)}
const FACES := {"natural": Vector3.ONE, "narrow": Vector3(0.921, 1.035, 0.97),
	"broad": Vector3(1.086, 0.98, 1.018)}
const MARKS := ["none", "cheek"]

static func clean(appearance: Variant) -> Dictionary:
	var a: Dictionary = appearance if appearance is Dictionary else {}
	return {
		"face": a.face if FACES.has(a.get("face")) else "natural",
		"skin": a.skin if SKIN.has(a.get("skin")) else "original",
		"hair": a.hair if HAIR.has(a.get("hair")) else "original",
		"mark": a.mark if a.get("mark") in MARKS else "none",
	}

static func apply(body: Node3D, palette: String, sex: String = "male", style: Variant = {}) -> void:
	var a := clean(style)
	if a.face != "natural":
		var sk := body.find_children("*", "Skeleton3D", true, false)
		if not sk.is_empty():
			var shaping := FACE_MODIFIER.new()
			shaping.name = "FaceProportions"
			shaping.proportions = FACES[a.face]
			sk[0].add_child(shaping)
	var cloth := PALETTES.has(palette) and palette != "royal"
	if not cloth and a.skin == "original" and a.hair == "original" and a.mark == "none":
		return
	var mask_path := MASK_PATH % ("female" if sex == "female" else "male")
	var mask := load(mask_path) as Texture2D
	for node in body.find_children("*", "MeshInstance3D", true, false):
		var part := node as MeshInstance3D
		if part.mesh == null:
			continue
		for i in range(part.mesh.get_surface_count()):
			var original := part.get_active_material(i) as StandardMaterial3D
			if original == null or original.albedo_texture == null:
				continue
			var base := original.duplicate() as StandardMaterial3D
			var finish := ShaderMaterial.new()
			finish.shader = DYE_SHADER
			finish.set_shader_parameter("source_atlas", original.albedo_texture)
			finish.set_shader_parameter("appearance_mask", mask)
			finish.set_shader_parameter("dye", PALETTES.get(palette, PALETTES.royal))
			finish.set_shader_parameter("dye_cloth", cloth)
			finish.set_shader_parameter("tint_skin", mask != null and a.skin != "original")
			finish.set_shader_parameter("skin_multiplier", SKIN[a.skin])
			finish.set_shader_parameter("dye_hair", mask != null and a.hair != "original")
			finish.set_shader_parameter("hair_dye", HAIR[a.hair])
			finish.set_shader_parameter("show_scar", mask != null and a.mark == "cheek")
			finish.set_shader_parameter("uv_scale", Vector2(original.uv1_scale.x, original.uv1_scale.y))
			finish.set_shader_parameter("uv_offset", Vector2(original.uv1_offset.x, original.uv1_offset.y))
			base.next_pass = finish
			part.set_surface_override_material(i, base)
