shader_type spatial;
// Foam of a boat's wake: churned white water right behind the stern that breaks up into lace and lines along the two
// arms; strength in the vertex alpha, u across (-1..1), v along the trail.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;

global uniform float night_factor;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

float lace(vec2 p) {
	// Thin bright cell walls, like foam that is pulled apart.
	float n = texture(noise_tex, p).r;
	return 1.0 - smoothstep(0.0, 0.11, abs(n - 0.5));
}

void fragment() {
	vec2 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	float t = TIME * 0.05;
	float broad = texture(noise_tex, p * 0.07 + t * 0.2).r;
	float fine = texture(noise_tex, p * 0.41 - t).r;
	float grain = texture(noise_tex, p * 1.3 + vec2(t, -t)).r;
	float threads = max(lace(p * 0.13 + fine * 0.05), lace(p * 0.29 + broad * 0.08) * 0.8);
	float s = COLOR.a;
	float edge = 1.0 - smoothstep(0.55 + 0.4 * broad, 1.0, abs(UV.x));
	// Dense where it is strong, lace where it is weak.
	float churn = smoothstep(0.62, 0.9, s * 0.95 + (fine * 0.55 + grain * 0.45 - 0.5) * 1.3);
	float a = max(churn, threads * smoothstep(0.03, 0.4, s) * (0.35 + 0.65 * broad)) * edge;
	ALBEDO = vec3(0.86, 0.91, 0.94) * mix(0.78, 1.0, grain) * mix(1.0, 0.75, night_factor);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.9;
	ALPHA = a * 0.82;
}
