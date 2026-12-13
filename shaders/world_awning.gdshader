// Striped fabric awning. UV2.x = meters along the awning.
shader_type spatial;
render_mode cull_disabled;

global uniform float wetness;

uniform vec3 color_a : source_color = vec3(0.55, 0.08, 0.07);
uniform vec3 color_b : source_color = vec3(0.85, 0.82, 0.74);
uniform float stripe_width = 0.35;
uniform float striped = 1.0;

void fragment() {
	float s = step(0.5, fract(UV2.x / (stripe_width * 2.0)));
	vec3 col = mix(color_a, mix(color_a, color_b, s), striped);
	ALBEDO = col * mix(1.0, 0.75, wetness);
	ROUGHNESS = mix(0.85, 0.45, wetness);
}
