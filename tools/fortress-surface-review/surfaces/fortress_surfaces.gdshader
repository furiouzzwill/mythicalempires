shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;

uniform sampler2D cobble : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D earth : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D cobble_coverage : filter_nearest, repeat_disable;
uniform sampler2D edge_mask : filter_linear, repeat_disable;
uniform sampler2D original_color : source_color, filter_linear_mipmap_anisotropic;
uniform bool use_stone_lip = true;
uniform bool close_curb_seam = true;
// The previous material is kept for exact before/after captures.
uniform bool pave_trim = true;
uniform sampler2D curb_join : filter_nearest, repeat_disable;
uniform vec3 site_center;
varying vec3 site_position;
varying vec3 surface_up;

float hash21(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float patches(vec2 p) {
	vec2 cell = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(cell), hash21(cell + vec2(1.0, 0.0)), u.x),
		mix(hash21(cell + vec2(0.0, 1.0)), hash21(cell + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	site_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz - site_center;
	surface_up = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 xz = site_position.xz;
	// Classify the existing paving by footprint and height; never project through a roof.
	vec2 map_uv = xz / 64.0 + vec2(0.5);
	float path_trace = texture(cobble_coverage, map_uv).r;
	float road_grade = clamp(6.32 - xz.y * 0.30, 4.72, 11.02);
	bool floor_level = abs(site_position.y - road_grade) < 2.20;
	bool lower_gate = abs(xz.x) < 2.16 && xz.y > 15.79 && xz.y < 24.7
		&& site_position.y > 0.13 && site_position.y < 1.40;
	// Paving itself is binary/opaque. The beiges between stones are our dirt, not Meshy.
	float mask = 0.0;
	if (path_trace > 0.51 && (floor_level || lower_gate) && normalize(surface_up).y > 0.48) {
		mask = 1.0;
	}
	// The small mask and a color key limit this pass to existing pale curb stone.
	// Keep the broad apron, adjoining cobbles and planted bed on their own materials.
	vec2 edge_trace = texture(edge_mask, map_uv).rg;
	float edge_grade = clamp(6.32 - xz.y * 0.28, 4.85, 10.95);
	float edge_height = 1.0 - smoothstep(0.88, 1.68, abs(site_position.y - edge_grade));
	vec3 baked = texture(original_color, UV).rgb;
	float bright = dot(baked, vec3(0.2126, 0.7152, 0.0722));
	float tint_range = max(baked.r, max(baked.g, baked.b)) - min(baked.r, min(baked.g, baked.b));
	float pale_stone = smoothstep(0.31, 0.57, bright) * (1.0 - smoothstep(0.095, 0.245, tint_range));
	float lip = smoothstep(0.10, 0.80, max(edge_trace.x, edge_trace.y)) * edge_height * pale_stone;
	lip *= 1.0 - smoothstep(0.65, 1.16, site_position.y - edge_grade) * step(0.05, edge_trace.y);
	if (close_curb_seam && use_stone_lip && texture(curb_join, map_uv).r > 0.5 && edge_height > 0.24) {
		float curb_trace = max(edge_trace.x, edge_trace.y);
		// Inside the same trim outline, use opaque stone on the curb itself.
		// Everywhere else in this tiny overlap is the adjoining path, not wider trim.
		float material_color_range = max(baked.r - baked.b, max(baked.g - baked.b, baked.b - baked.r));
		bool neutral_surface = material_color_range < 0.16 && bright > 0.135;
		bool statue_post = xz.y > 6.0 && xz.y < 8.45 && abs(xz.x) > 1.22 && abs(xz.x) < 2.9
			&& site_position.y > edge_grade + 0.35;
		bool near_join = !statue_post && site_position.y < edge_grade + (edge_trace.y > 0.06 ? 0.80 : 1.12);
		bool curb_top = curb_trace > 0.60 || (curb_trace > 0.25 && neutral_surface && pale_stone > 0.21);
		bool curb_side = curb_trace > 0.09 && normalize(surface_up).y < 0.57 && pale_stone > 0.39;
		if (near_join && (curb_top || curb_side)) {
			lip = 1.0;
			mask = 0.0;
		} else if (near_join && floor_level && neutral_surface && normalize(surface_up).y > 0.25) {
			lip = 0.0;
			mask = 1.0;
		}
	}
	// Extend the road material continuously across the former curb. Use the
	// mapped curb footprint, without feathering back to the baked surface.
	if (pave_trim && use_stone_lip) {
		float curb_trace = max(edge_trace.x, edge_trace.y);
		float delta_y = site_position.y - edge_grade;
		bool statue_post = xz.y > 6.0 && xz.y < 8.45 && abs(xz.x) > 1.22 && abs(xz.x) < 2.9
			&& delta_y > 0.35;
		bool in_curb_band = delta_y > -1.45 && delta_y < (edge_trace.y > 0.06 ? 0.80 : 1.12);
		bool mapped_trim = curb_trace > 0.48 || (curb_trace > 0.17 && pale_stone > 0.25);
		if (!statue_post && ((in_curb_band && mapped_trim) || lip > 0.005)) {
			mask = 1.0;
		}
		lip = 0.0;
	}
	if (!use_stone_lip) {
		lip = 0.0;
	}
	float total = mask + lip * (1.0 - mask);
	if (total < 0.005) {
		discard;
	}
	vec3 stone = texture(cobble, xz / 2.45).rgb;
	vec3 dirt = texture(earth, xz / 1.65).rgb;
	float worn = smoothstep(0.46, 0.85, patches(xz * 1.1) * 0.68 + patches(xz * 3.0) * 0.32);

	float stone_value = dot(stone, vec3(0.2126, 0.7152, 0.0722));
	stone = mix(stone, vec3(stone_value), 0.31) * vec3(0.80, 0.81, 0.82);
	vec3 road = mix(stone, dirt * 0.83,
		clamp(0.075 + worn * 0.27, 0.0, 0.37));
	// Fine face grain rather than conspicuous joints or a contrasting stripe.
	float fleck = patches(site_position.xz * 19.0) * 0.66
		+ patches(vec2(site_position.y, site_position.x + site_position.z) * 13.0) * 0.34;
	vec3 ivory = vec3(0.49, 0.47, 0.424) * mix(0.91, 1.08, fleck);
	ivory *= mix(0.94, 1.05, smoothstep(0.12, 0.94, edge_trace.y));
	ALBEDO = (road * mask * (1.0 - lip) + ivory * lip) / total;
	// Only the paving gets a slightly calmer shading normal; original geometry is untouched.
	float road_weight = mask * (1.0 - lip);
	vec3 up_view = normalize(mat3(VIEW_MATRIX) * vec3(0.0, 1.0, 0.0));
	NORMAL = normalize(mix(NORMAL, up_view, 0.30 * road_weight));
	ROUGHNESS = 0.92;
	METALLIC = 0.0;
	SPECULAR = 0.17;
	ALPHA = total;
}
