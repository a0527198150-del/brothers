shader_type canvas_item;
render_mode unshaded;
// Full-screen frames of the officer's tools: 1 = binoculars (two soft circles), 2 = evidence camera (dark edges),
// 3 = forensic mode (cool tint, darker rim). Alpha only, nothing is read from the screen: one cheap draw.

uniform int kind = 1;
uniform float aspect = 1.7777;
uniform float strength : hint_range(0.0, 1.0) = 1.0;

float ring(vec2 p, vec2 c, float r, float soft) {
	return smoothstep(r - soft, r + soft, distance(p, c));
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(aspect, 1.0);
	vec4 c = vec4(0.0);
	if (kind == 1) {
		float left = ring(p, vec2(-0.30, 0.0), 0.44, 0.012);
		float right = ring(p, vec2(0.30, 0.0), 0.44, 0.012);
		float outside = left * right;
		float shade = (smoothstep(0.30, 0.45, distance(p, vec2(-0.30, 0.0))) * smoothstep(0.30, 0.45, distance(p, vec2(0.30, 0.0)))) * 0.45;
		c = vec4(0.004, 0.006, 0.010, max(outside, shade) * strength);
	} else if (kind == 2) {
		vec2 q = abs(UV - 0.5) * 2.0;
		float edge = smoothstep(0.74, 1.02, max(q.x, q.y));
		c = vec4(0.0, 0.0, 0.0, edge * 0.8 * strength);
	} else {
		float rim = smoothstep(0.35, 0.95, length(p));
		float scan = 0.5 + 0.5 * sin(UV.y * 700.0);
		c = vec4(0.05, 0.22, 0.34, (0.16 + rim * 0.42 + scan * 0.015) * strength);
	}
	COLOR = c;
}
