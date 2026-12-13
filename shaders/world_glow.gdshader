// Lamp heads, shop windows, signs, car lights: emission that follows the global night_factor.
// blink_rate > 0 makes the emission flash (patrol light bar) without any script.
shader_type spatial;
render_mode cull_back;

global uniform float night_factor;

uniform vec3 albedo_color : source_color = vec3(0.8, 0.8, 0.8);
uniform vec3 glow_color : source_color = vec3(1.0, 0.72, 0.38);
uniform float day_energy = 0.0;
uniform float night_energy = 3.0;
uniform sampler2D albedo_tex : source_color, hint_default_white, filter_linear_mipmap;
uniform float use_texture = 0.0;
uniform float blink_rate = 0.0;
uniform float blink_phase = 0.0;
uniform float roughness = 0.5;
// pattern = 1: shop window look (UV = meters): mullions, shelves and a warmer top.
uniform float pattern = 0.0;

void fragment() {
	vec3 tex = mix(vec3(1.0), texture(albedo_tex, UV).rgb, use_texture);
	float blink = 1.0;
	if (blink_rate > 0.0) {
		blink = step(0.5, fract(TIME * blink_rate + blink_phase));
	}
	float shape = 1.0;
	if (pattern > 0.5) {
		float mull = step(0.93, fract(UV.x / 1.7));
		float shelf = 0.55 + 0.45 * step(0.35, fract(UV.y * 1.6));
		float depth = 0.45 + 0.55 * smoothstep(0.4, 2.8, UV.y);
		float hash = fract(sin(floor(UV.x / 1.7) * 91.7) * 4375.85);
		shape = (1.0 - mull) * shelf * depth * (0.6 + 0.4 * hash);
	}
	ALBEDO = albedo_color * tex;
	EMISSION = glow_color * tex * mix(day_energy, night_energy, night_factor) * blink * shape;
	ROUGHNESS = roughness;
}
