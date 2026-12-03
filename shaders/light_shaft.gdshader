// A soft shaft of light: added on top of what's behind it, brightest where you look
// through its middle and fading at its edges and toward its foot.
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

uniform vec4 color : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float strength = 0.09;
uniform float half_height = 24.0;

varying float height;

void vertex() {
	height = VERTEX.y / half_height;  // -1 at the foot, 1 at the top
}

void fragment() {
	float middle = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float along = mix(0.35, 1.0, smoothstep(-1.0, 0.8, height));
	ALBEDO = color.rgb * strength * middle * along;
}
