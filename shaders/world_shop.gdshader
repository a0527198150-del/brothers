// Shop fronts of the merged city chunks: a lit display window while the shop is open, a ribbed steel shutter
// when it is closed. COLOR.r = this shop's threshold: it is open while COLOR.r < open_share (DistrictLook sets
// open_share from the hour and the district's crime tier); COLOR.g = random value. UV = metres.
shader_type spatial;
render_mode cull_back;

global uniform float wetness;
global uniform float night_factor;

uniform float open_share = 0.65;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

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
	bool open = COLOR.r < open_share;
	if (open) {
		// Same goods on shelves as the "shop_glass_lit" pattern of world_glow.gdshader.
		float mull = step(0.93, fract(UV.x / 1.7));
		float row = fract(UV.y * 1.6);
		float shelf = 0.55 + 0.45 * step(0.35, row);
		float depth = 0.45 + 0.55 * smoothstep(0.4, 2.8, UV.y);
		float hash = fract(sin(floor(UV.x / 1.7) * 91.7 + COLOR.g * 17.0) * 4375.85);
		float shape = (1.0 - mull) * shelf * depth * (0.6 + 0.4 * hash);
		vec2 cell = vec2(floor(UV.x / 0.23), floor(UV.y * 1.6));
		float h1 = hash12(cell + COLOR.g * 60.0);
		float h2 = hash12(cell * 1.3 + 7.0 + COLOR.g * 30.0);
		float box = step(0.1, row) * step(row, 0.42 + 0.4 * h2) * step(0.18, h1) * (1.0 - mull)
				* step(0.06, fract(UV.x / 0.23));
		vec3 goods = goods_color(h1) * box;
		vec3 tint = mix(vec3(1.0), goods_color(h1) * 1.4, box * 0.65);
		float board = step(row, 0.07) * (1.0 - mull) * step(0.3, UV.y);
		goods += vec3(0.62, 0.6, 0.55) * board;
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		vec3 sheen = vec3(0.45, 0.52, 0.62) * fres * 0.3 * (1.0 - night_factor) * (1.0 - mull);
		sheen += goods * 0.16 * (1.0 - night_factor) * depth;
		vec3 warm = mix(vec3(1.0, 0.74, 0.42), vec3(0.88, 0.92, 1.0), step(0.75, COLOR.g));
		ALBEDO = vec3(0.012, 0.017, 0.024) + goods * 0.26;
		EMISSION = warm * tint * mix(0.1, 1.3, night_factor) * shape + sheen;
		ROUGHNESS = 0.1;
		SPECULAR = 0.6;
	} else {
		float r = fract(UV.y * 9.0);
		float fade = 1.0 - clamp(fwidth(UV.y) * 12.0, 0.0, 1.0);
		vec3 c = mix(vec3(0.2, 0.205, 0.21), vec3(0.13, 0.16, 0.2), COLOR.g);
		c *= mix(0.86, (0.72 + 0.28 * sin(r * 3.14159)) * (r > 0.86 ? 0.55 : 1.0), fade);
		c = mix(c, vec3(0.16, 0.09, 0.05), 0.35 * smoothstep(0.6, 0.9, hash12(floor(UV * 3.0) + COLOR.g * 11.0)) * (1.0 - UV.y * 0.3));
		ALBEDO = c * mix(1.0, 0.75, wetness);
		ROUGHNESS = 0.55;
		METALLIC = 0.45;
	}
}
