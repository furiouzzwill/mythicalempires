shader_type canvas_item;
// Soft, darkened, tinted version of a picture for menu backdrops.

uniform float radius = 7.0;            // blur size, in pixels of the source picture
uniform float brightness = 0.55;
uniform float saturation = 0.85;
uniform vec4 tint : source_color = vec4(1.0);

void fragment() {
	vec2 step_uv = TEXTURE_PIXEL_SIZE * radius;
	vec3 sum = vec3(0.0);
	float weight = 0.0;
	for (int x = -4; x <= 4; x++) {
		for (int y = -4; y <= 4; y++) {
			float w = exp(-float(x * x + y * y) / 10.0);
			sum += texture(TEXTURE, UV + vec2(float(x), float(y)) * step_uv).rgb * w;
			weight += w;
		}
	}
	vec3 c = sum / weight;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(vec3(l), c, saturation) * brightness * tint.rgb;
	COLOR = vec4(c, 1.0);
}
