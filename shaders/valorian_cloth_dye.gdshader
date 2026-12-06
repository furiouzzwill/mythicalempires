shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// The two warrior previews use baked Meshy atlases. The authoring mask is
// fitted to each atlas and only allows color where those surfaces occur.
uniform sampler2D source_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D appearance_mask : filter_linear, repeat_disable;
uniform vec4 dye : source_color = vec4(0.57, 0.38, 0.30, 1.0);
uniform vec4 hair_dye : source_color = vec4(0.34, 0.22, 0.15, 1.0);
uniform vec3 skin_multiplier = vec3(1.0);
uniform bool dye_cloth = false;
uniform bool tint_skin = false;
uniform bool dye_hair = false;
uniform bool show_scar = false;
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);

void fragment() {
	vec2 atlas_uv = UV * uv_scale + uv_offset;
	vec3 src = texture(source_atlas, atlas_uv).rgb;
	vec3 masks = texture(appearance_mask, atlas_uv).rgb;
	float value = max(max(src.r, src.g), src.b);
	float cloth = dye_cloth ? smoothstep(0.03, 0.13, src.b - src.r)
		* smoothstep(0.012, 0.070, src.b - src.g) * smoothstep(0.04, 0.12, src.b) : 0.0;
	float skin = tint_skin ? masks.r : 0.0;
	float hair = dye_hair ? masks.g : 0.0;
	float scar = show_scar ? masks.b * 0.8 : 0.0;
	float coverage = max(max(cloth, skin), max(hair, scar));
	if (coverage < 0.008) {
		discard;
	}
	vec3 dressed = mix(src, dye.rgb * mix(0.18, 1.42, value), cloth);
	vec3 toned = src * skin_multiplier;
	dressed = mix(dressed, toned, skin);
	dressed = mix(dressed, hair_dye.rgb * mix(0.35, 1.36, sqrt(value)), hair);
	dressed = mix(dressed, mix(toned, vec3(0.37, 0.20, 0.16), 0.48), scar);
	// Scale the next pass so alpha blends any atlas edge only once.
	ALBEDO = clamp((dressed - src * (1.0 - coverage)) / coverage, vec3(0.0), vec3(1.0));
	METALLIC = 0.0;
	ROUGHNESS = 0.88;
	SPECULAR = 0.18;
	ALPHA = coverage;
}
