shader_type spatial;
render_mode cull_disabled;
// Grass and flower tufts: lit like the ground beneath them on both sides, swaying gently.

uniform sampler2D tuft : source_color, filter_linear_mipmap, repeat_disable;
uniform float sway = 0.07;
uniform vec3 tint = vec3(1.0);

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float top = 1.0 - UV.y;  // 0 at the roots, 1 at the tips
	float wave = sin(TIME * 1.6 + world.x * 0.35 + world.z * 0.27) + 0.4 * sin(TIME * 2.9 + world.z * 0.8);
	VERTEX.x += wave * sway * top;
	VERTEX.z += wave * sway * 0.6 * top;
}

void fragment() {
	vec4 c = texture(tuft, UV);
	if (c.a < 0.45) {
		discard;
	}
	ALBEDO = c.rgb * COLOR.rgb * tint;
	// face the sky on both sides so tufts match the ground's lighting
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
}
