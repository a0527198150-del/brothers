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
// pattern = 1: shop window look (UV = meters): mullions, shelves with goods, a warmer top and the sky
// reflected at grazing angles by day.
uniform float pattern = 0.0;
uniform vec3 sky_reflect_color : source_color = vec3(0.45, 0.52, 0.62);
// How much of the goods' colour shows as albedo, and how brightly the shop's own lights show them by day.
uniform float goods_albedo = 0.26;
uniform float goods_day_light = 0.16;

vec3 goods_color(float h) {
	if (h < 0.18) {
		return vec3(0.7, 0.16, 0.1);
	} else if (h < 0.34) {
		return vec3(0.86, 0.7, 0.2);
	} else if (h < 0.5) {
		return vec3(0.22, 0.5, 0.22);
	} else if (h < 0.64) {
		return vec3(0.16, 0.3, 0.62);
	} else if (h < 0.82) {
		return vec3(0.86, 0.85, 0.8);
	}
	return vec3(0.86, 0.46, 0.12);
}

void fragment() {
	vec3 tex = mix(vec3(1.0), texture(albedo_tex, UV).rgb, use_texture);
	float blink = 1.0;
	if (blink_rate > 0.0) {
		blink = step(0.5, fract(TIME * blink_rate + blink_phase));
	}
	float shape = 1.0;
	vec3 goods = vec3(0.0);
	vec3 tint = vec3(1.0);
	vec3 sheen = vec3(0.0);
	if (pattern > 0.5) {
		float mull = step(0.93, fract(UV.x / 1.7));
		float row = fract(UV.y * 1.6);
		float shelf = 0.55 + 0.45 * step(0.35, row);
		float depth = 0.45 + 0.55 * smoothstep(0.4, 2.8, UV.y);
		float hash = fract(sin(floor(UV.x / 1.7) * 91.7) * 4375.85);
		shape = (1.0 - mull) * shelf * depth * (0.6 + 0.4 * hash);
		// Goods on the shelves: boxes and tins of many colours, some gaps.
		vec2 cell = vec2(floor(UV.x / 0.23), floor(UV.y * 1.6));
		float h1 = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		float h2 = fract(sin(dot(cell, vec2(39.346, 11.135))) * 24634.6345);
		float box = step(0.1, row) * step(row, 0.42 + 0.4 * h2) * step(0.18, h1) * (1.0 - mull)
				* step(0.06, fract(UV.x / 0.23));
		goods = goods_color(h1) * box;
		tint = mix(vec3(1.0), goods_color(h1) * 1.4, box * 0.65);
		// Shelf boards: a pale edge under each row of goods.
		float board = step(row, 0.07) * (1.0 - mull) * step(0.3, UV.y);
		goods += vec3(0.62, 0.6, 0.55) * board;
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		sheen = sky_reflect_color * fres * 0.3 * (1.0 - night_factor) * (1.0 - mull);
		// By day the shop is lit inside too: the goods stay readable from the street.
		sheen += goods * goods_day_light * (1.0 - night_factor) * depth;
	}
	ALBEDO = albedo_color * tex + goods * goods_albedo;
	EMISSION = glow_color * tint * tex * mix(day_energy, night_energy, night_factor) * blink * shape + sheen;
	ROUGHNESS = roughness;
}
