shader_type canvas_item;
// Stage-0 menu background (partF palette): dark police blue gradient, faint diagonal stripes,
// slow red / blue siren glow in the top corners.

uniform vec3 top_color : source_color = vec3(0.106, 0.165, 0.29);
uniform vec3 bottom_color : source_color = vec3(0.027, 0.043, 0.086);
uniform vec3 siren_red : source_color = vec3(0.784, 0.063, 0.18);
uniform vec3 siren_blue : source_color = vec3(0.122, 0.373, 0.839);
uniform float stripe_strength : hint_range(0.0, 0.2) = 0.025;
uniform float stripe_count = 60.0;
uniform float glow_strength : hint_range(0.0, 1.0) = 0.32;
uniform float glow_speed = 1.4;
uniform float aspect = 1.7778;

void fragment() {
	vec3 colour = mix(top_color, bottom_color, smoothstep(0.0, 1.0, UV.y));
	float stripe = step(0.5, fract((UV.x * aspect + UV.y) * stripe_count * 0.5));
	colour += stripe * stripe_strength;
	vec2 p = vec2(UV.x * aspect, UV.y);
	float pulse = 0.5 + 0.5 * sin(TIME * glow_speed);
	float red_glow = exp(-6.0 * length(p - vec2(aspect, 0.0)));
	float blue_glow = exp(-6.0 * length(p - vec2(0.0, 0.0)));
	colour += siren_red * red_glow * glow_strength * pulse;
	colour += siren_blue * blue_glow * glow_strength * (1.0 - pulse);
	vec2 centred = UV - vec2(0.5);
	colour *= 1.0 - dot(centred, centred) * 0.6;
	COLOR = vec4(colour, 1.0);
}
