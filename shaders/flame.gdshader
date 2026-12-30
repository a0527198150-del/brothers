shader_type spatial;
// A tongue of fire on an upright card that turns to the camera. Colour runs from dark red at the edge to pale yellow in
// the heart; the noise climbs, so the flame licks. Works in Compatibility and Forward+.
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform float strength : hint_range(0.0, 1.0) = 1.0;
uniform float pace = 1.0;

varying float seed;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	return noise(p) * 0.55 + noise(p * 2.03 + 7.1) * 0.29 + noise(p * 4.1 + 3.7) * 0.16;
}

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	seed = fract(origin.x * 0.37 + origin.z * 0.71) * 50.0;
	vec3 to_camera = CAMERA_POSITION_WORLD - origin;
	vec2 side = normalize(vec2(to_camera.z, -to_camera.x) + vec2(0.0001, 0.0));
	float wide = length(MODEL_MATRIX[0].xyz);
	float high = length(MODEL_MATRIX[1].xyz) * (0.35 + 0.65 * strength);
	vec3 world = origin + vec3(side.x, 0.0, side.y) * VERTEX.x * wide + vec3(0.0, VERTEX.y * high, 0.0);
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
}

void fragment() {
	float up = 1.0 - UV.y;
	float t = TIME * pace;
	vec2 p = vec2(UV.x * 2.0 - 1.0, up);
	// The higher, the more it sways.
	p.x += (fbm(vec2(up * 1.7 - t * 1.1, seed)) - 0.5) * up * 1.1;
	float body = 1.0 - abs(p.x) / mix(0.8, 0.22, up);
	float lick = fbm(vec2(p.x * 3.4 + seed, up * 2.6 - t * 2.3));
	float heat = body * 0.8 + (lick - 0.5) * 2.5 - up * 0.95 + 0.42;
	heat *= smoothstep(0.0, 0.06, up);
	vec3 color = mix(vec3(0.5, 0.04, 0.0), vec3(1.0, 0.33, 0.02), smoothstep(0.05, 0.35, heat));
	color = mix(color, vec3(1.0, 0.72, 0.16), smoothstep(0.35, 0.75, heat));
	color = mix(color, vec3(1.0, 0.95, 0.66), smoothstep(0.8, 1.25, heat));
	ALBEDO = color * 1.15;
	ALPHA = smoothstep(0.02, 0.45, heat) * 0.94 * smoothstep(0.0, 0.15, strength);
}
