// Brick / stone facade with a procedural window grid (lit at night).
// UV = window cells (x = column, y = floor), UV2 = meters (x along wall, y = height).
// COLOR.r = window width (fraction of a cell), COLOR.g = window height (fraction of a floor),
// COLOR.b = 1 for a windowed wall, 0 for a plain wall, COLOR.a = per-building random value.
shader_type spatial;
render_mode cull_back;

global uniform float night_factor;
global uniform float wetness;

uniform vec3 brick_color : source_color = vec3(0.42, 0.16, 0.11);
uniform vec3 brick_color_2 : source_color = vec3(0.31, 0.12, 0.09);
uniform vec3 mortar_color : source_color = vec3(0.5, 0.47, 0.43);
uniform vec2 brick_size = vec2(0.25, 0.08);
uniform float mortar_width = 0.012;
uniform float stone_mode = 0.0;
uniform vec3 frame_color : source_color = vec3(0.72, 0.68, 0.6);
uniform vec3 glass_color : source_color = vec3(0.05, 0.065, 0.08);
uniform float lit_chance = 0.45;
uniform float window_energy = 2.2;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 m = UV2;
	// Bricks (or large stone blocks) with anti-aliased mortar that fades out with distance.
	vec2 bs = mix(brick_size, brick_size * vec2(2.4, 4.0), stone_mode);
	float row = floor(m.y / bs.y);
	vec2 b = vec2(m.x / bs.x + mod(row, 2.0) * 0.5, m.y / bs.y);
	vec2 bid = floor(b);
	vec2 bf = fract(b);
	vec2 fw = fwidth(b);
	vec2 mw = vec2(mortar_width / bs.x, mortar_width / bs.y);
	float lx = smoothstep(mw.x - fw.x, mw.x + fw.x, min(bf.x, 1.0 - bf.x));
	float ly = smoothstep(mw.y - fw.y, mw.y + fw.y, min(bf.y, 1.0 - bf.y));
	float brick_mask = lx * ly;
	float far_fade = clamp(max(fw.x, fw.y) * 1.5, 0.0, 1.0);
	brick_mask = mix(brick_mask, 0.88, far_fade);
	float h = hash12(bid + COLOR.a * 57.0);
	vec3 bcol = mix(brick_color, brick_color_2, h) * (0.88 + 0.24 * hash12(bid * 1.7 + 3.1));
	bcol = mix(mix(brick_color, brick_color_2, 0.5), bcol, 1.0 - far_fade);
	vec3 albedo = mix(mortar_color, bcol, brick_mask);
	// Soot near the ground and under the roof line.
	float grime = (1.0 - smoothstep(0.0, 2.5, m.y)) * 0.25;
	albedo *= 1.0 - grime;
	float rough = 0.9;
	float spec = 0.35;
	vec3 emit = vec3(0.0);

	if (COLOR.b > 0.5) {
		vec2 cell = floor(UV);
		vec2 f = fract(UV);
		float ww = COLOR.r;
		float wh = COLOR.g;
		float x0 = 0.5 - ww * 0.5;
		float x1 = 0.5 + ww * 0.5;
		float y0 = 0.2;
		float y1 = y0 + wh;
		float fr_x = 0.035;
		float fr_y = 0.05;
		bool in_frame = f.x > x0 - fr_x && f.x < x1 + fr_x && f.y > y0 - fr_y && f.y < y1 + fr_y * 0.6;
		bool in_glass = f.x > x0 && f.x < x1 && f.y > y0 && f.y < y1;
		if (in_frame) {
			albedo = frame_color * (0.9 + 0.1 * hash12(cell + 7.0));
			rough = 0.8;
		}
		if (in_glass) {
			vec2 g = vec2((f.x - x0) / (x1 - x0), (f.y - y0) / (y1 - y0));
			// Double-hung window: vertical mullion and meeting rail.
			float mull = step(abs(g.x - 0.5), 0.025) + step(abs(g.y - 0.55), 0.03);
			float r = hash12(cell + COLOR.a * 113.0);
			float r2 = hash12(cell * 2.3 + COLOR.a * 71.0);
			float lit = step(r, lit_chance) * night_factor;
			vec3 warm = mix(vec3(1.0, 0.62, 0.28), vec3(1.0, 0.86, 0.6), r2);
			if (r2 > 0.88) {
				warm = vec3(0.55, 0.7, 1.0);
			}
			// Blinds: upper part darker on some windows.
			float blind = step(0.55, hash12(cell * 3.7 + 1.0)) * step(0.7, g.y);
			float interior = (0.55 + 0.45 * g.y) * (1.0 - blind * 0.6);
			vec3 sky_tint = mix(vec3(0.16, 0.2, 0.26), vec3(0.03, 0.04, 0.06), night_factor);
			albedo = mix(glass_color + sky_tint * (0.4 + 0.6 * g.y), frame_color, clamp(mull, 0.0, 1.0));
			rough = mix(0.12, 0.7, clamp(mull, 0.0, 1.0));
			spec = 0.6;
			emit = warm * window_energy * lit * interior * (1.0 - clamp(mull, 0.0, 1.0));
		}
		// Window sill shadow line under each window.
		if (f.y < y0 - fr_y && f.y > y0 - fr_y - 0.03 && f.x > x0 - fr_x && f.x < x1 + fr_x) {
			albedo *= 0.55;
		}
	}
	albedo *= mix(1.0, 0.72, wetness * 0.7);
	ALBEDO = albedo;
	ROUGHNESS = mix(rough, rough * 0.6, wetness * 0.5);
	SPECULAR = spec;
	EMISSION = emit;
}
