shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

// The source Meshy model uses a baked atlas. Color-isolate the blue cloth;
// don't recolor the underlying leather, skin or metallic armor.
uniform sampler2D source_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 dye : source_color = vec4(0.57, 0.38, 0.30, 1.0);
uniform vec2 uv_scale = vec2(1.0);
uniform vec2 uv_offset = vec2(0.0);

void fragment() {
	vec3 src = texture(source_atlas, UV * uv_scale + uv_offset).rgb;
	float blue = smoothstep(0.03, 0.13, src.b - src.r)
		* smoothstep(0.012, 0.070, src.b - src.g)
		* smoothstep(0.04, 0.12, src.b);
	if (blue < 0.01) {
		discard;
	}
	float value = max(max(src.r, src.g), src.b);
	ALBEDO = dye.rgb * mix(0.18, 1.42, value);
	METALLIC = 0.0;
	ROUGHNESS = 0.94;
	SPECULAR = 0.18;
	ALPHA = blue;
}
