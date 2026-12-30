// Steam from street covers (merged quads that turn to the camera around their foot). UV = 0..1, UV2 = random.
shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled;

global uniform float night_factor;
global uniform float wind_strength;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	// VERTEX = the foot; NORMAL is unused: the quad is spread here.
	vec3 foot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 right = normalize(vec3(INV_VIEW_MATRIX[0].x, 0.0, INV_VIEW_MATRIX[0].z));
	float up = UV.y;
	foot += right * (UV.x - 0.5) * (0.9 + 1.7 * up) + vec3(0.0, up * 3.4, 0.0);
	foot.x += up * up * (0.5 + 2.5 * wind_strength);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(foot, 1.0)).xyz;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	vec2 p = UV * vec2(2.2, 2.6) + vec2(UV2.x * 40.0, -TIME * 0.55);
	float n = vnoise(p * 1.6) * 0.6 + vnoise(p * 3.7 + vec2(3.0, TIME * 0.2)) * 0.4;
	float side = smoothstep(0.5, 0.12, abs(UV.x - 0.5));
	float a = smoothstep(0.32, 0.85, n) * side * (1.0 - UV.y) * smoothstep(0.0, 0.08, UV.y);
	ALBEDO = mix(vec3(0.85), vec3(0.55, 0.5, 0.45), night_factor);
	ALPHA = a * 0.55;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}
