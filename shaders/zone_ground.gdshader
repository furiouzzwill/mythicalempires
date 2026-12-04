shader_type spatial;
// A start zone's ground: a base layer (snow, ash, moss...), dirt paths and bare rock, blended
// by the terrain's vertex colours (red = path, green = rock, blue = big soft patches). Each
// layer is one of Valoria's textures, recoloured with a saturation and a multiplier, so a
// zone gets its own look without new textures. Optional glowing cracks for the badlands.
// A rock texture that is a picture of a cliff face (rock_side) is laid on the slopes from the
// side instead of from above, upright, so its snowy ledges stay on top of the rocks.

uniform sampler2D base_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D base_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D path_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 base_mul = vec3(1.0);
uniform vec3 path_mul = vec3(1.0);
uniform vec3 rock_mul = vec3(1.0);
uniform float base_sat = 1.0;
uniform float path_sat = 1.0;
uniform float rock_sat = 1.0;
uniform float base_tile = 6.0;
uniform float path_tile = 5.0;
uniform float rock_tile = 7.0;
uniform bool rock_side = false;
uniform vec3 patch_mul = vec3(0.85);   // the colour of the darker big patches
uniform vec3 glow_color = vec3(1.0, 0.35, 0.08);
uniform float glow = 0.0;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// a texture seen from the sides: east-west faces show it across z, north-south faces across x,
// up the picture is up the slope; flat ground still takes it from above
vec3 from_side(sampler2D t, vec3 wp, vec3 n, float tile, bool is_normal) {
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec3 sx = texture(t, vec2(wp.z, -wp.y) / tile).rgb;
	vec3 sz = texture(t, vec2(wp.x, -wp.y) / tile).rgb;
	vec3 sy = texture(t, wp.xz / tile).rgb;
	if (is_normal) {
		sx = sx.grb;  // its picture lies a quarter turn from the ground's own tangents there
	}
	return sx * w.x + sy * w.y + sz * w.z;
}

vec3 recolour(vec3 c, float sat, vec3 mul) {
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	return clamp(mix(vec3(l), c, sat) * mul, 0.0, 1.0);
}

void fragment() {
	vec2 p = world_pos.xz;
	vec3 b = texture(base_albedo, p / base_tile).rgb;
	b = mix(b, texture(base_albedo, p / (base_tile * 5.3) + 0.37).rgb, 0.35);
	b = recolour(b, base_sat, base_mul);
	b = mix(b * patch_mul, b, COLOR.b);
	vec3 d = recolour(texture(path_albedo, p / path_tile).rgb, path_sat, path_mul);
	vec3 r = rock_side ? from_side(rock_albedo, world_pos, world_normal, rock_tile, false) : texture(rock_albedo, p / rock_tile).rgb;
	r = recolour(r, rock_sat, rock_mul);
	vec3 rn = rock_side ? from_side(rock_normal, world_pos, world_normal, rock_tile, true) : texture(rock_normal, p / rock_tile).rgb;
	float path = smoothstep(0.15, 0.85, COLOR.r);
	float rock = smoothstep(0.2, 0.8, COLOR.g);
	ALBEDO = mix(mix(b, d, path), r, rock);
	NORMAL_MAP = mix(mix(texture(base_normal, p / base_tile).rgb, texture(path_normal, p / path_tile).rgb, path),
			rn, rock);
	NORMAL_MAP_DEPTH = 0.8;
	ROUGHNESS = 0.95;
	if (glow > 0.0) {
		// thin glowing veins where two noise samples cross, kept off the paths
		float n1 = texture(path_albedo, p / 37.0).r;
		float n2 = texture(rock_albedo, p / 23.0 + 0.5).g;
		float vein = 1.0 - smoothstep(0.0, 0.014, abs(n1 - n2));
		float where = smoothstep(0.55, 0.75, COLOR.b);  // only in some of the big patches
		EMISSION = glow_color * glow * vein * where * (1.0 - path);
	}
}
