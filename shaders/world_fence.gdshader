// Chain-link fence: a diagonal wire grid cut out of a plain quad (UV = metres), thinning to a light screen far away.
shader_type spatial;
render_mode cull_disabled;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 q = vec2(UV.x + UV.y, UV.x - UV.y) * 11.0;
	vec2 f = abs(fract(q) - 0.5);
	vec2 fw = fwidth(q);
	float w = 0.06 + max(fw.x, fw.y) * 0.35;
	float wire = step(0.5 - w, max(f.x, f.y));
	float far = clamp(max(fw.x, fw.y) * 1.6, 0.0, 1.0);
	float dither = step(hash12(FRAGCOORD.xy), 0.3);
	if (mix(wire, dither, step(0.6, far)) < 0.5) {
		discard;
	}
	ALBEDO = vec3(0.4, 0.41, 0.42);
	ROUGHNESS = 0.5;
	METALLIC = 0.6;
}
