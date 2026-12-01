shader_type spatial;
// Valoria's ground: grass, packed dirt and bare rock blended by the terrain's vertex colours
// (red = dirt, green = rock), with world-space tiling so there are no visible seams.

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D dirt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float grass_tile = 7.0;
uniform float dirt_tile = 5.0;
// a soft, large-scale pattern for where the grass dries out (independent of the dirt texture)
uniform sampler2D patch_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float rock_tile = 6.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	// a second, larger sampling of the grass breaks up visible repetition
	vec3 g = texture(grass_albedo, p / grass_tile).rgb;
	g = mix(g, texture(grass_albedo, p / (grass_tile * 5.3) + 0.37).rgb, 0.35);
	// big, soft patches of darker and drier grass so open fields aren't one flat green
	float big = texture(grass_albedo, p / 160.0 + 0.11).g * 2.0 - 0.5;
	float dry = smoothstep(0.42, 0.62, texture(patch_tex, p / 230.0 + 0.53).r * 1.6);
	g *= mix(0.72, 1.02, clamp(big, 0.0, 1.0));
	g = mix(g, g * vec3(1.25, 1.08, 0.62), dry * 0.55);
	// meadow-sized patches from the terrain (blue channel): lush hollows and sun-dried rises
	g *= mix(0.74, 1.06, COLOR.b);
	g = mix(g, g * vec3(1.3, 1.12, 0.6), smoothstep(0.62, 0.85, COLOR.b) * 0.6);
	g *= vec3(0.86, 0.9, 0.78);
	vec3 d = texture(dirt_albedo, p / dirt_tile).rgb;
	vec3 r = texture(rock_albedo, p / rock_tile).rgb;
	float dirt = smoothstep(0.15, 0.85, COLOR.r);
	float rock = smoothstep(0.2, 0.8, COLOR.g);
	vec3 albedo = mix(mix(g, d, dirt), r, rock);
	vec3 n = mix(mix(texture(grass_normal, p / grass_tile).rgb, texture(dirt_normal, p / dirt_tile).rgb, dirt),
			texture(rock_normal, p / rock_tile).rgb, rock);
	ALBEDO = albedo;
	NORMAL_MAP = n;
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = 0.95;
}
