// The far city (HLOD): plain boxes with vertex colours, plus a cheap window grid from the world position: a darker
// tint by day, warm lit windows at night, so the skyline lives. COLOR.a = 1: a wall with windows, 0.5: glass tower,
// 0: ground, roofs, trees (no windows).
shader_type spatial;
render_mode cull_back;

global uniform float night_factor;
global uniform float wetness;

// Set to Color(0.5, 0.5, 0.5): tells whether this renderer turns source_color values into linear light, so the
// vertex colours are treated the same way as every other material's colour.
uniform vec3 srgb_probe : source_color = vec3(0.5);

varying vec3 world_pos;
varying vec3 world_normal;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (srgb_probe.r < 0.35) {
		c = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	}
	vec3 emit = vec3(0.0);
	float rough = 1.0;
	if (COLOR.a > 0.25 && abs(world_normal.y) < 0.5) {
		bool tower = COLOR.a < 0.75;
		float along = abs(world_normal.x) > 0.5 ? world_pos.z : world_pos.x;
		vec2 cell = vec2(along / 3.1, (world_pos.y - 0.9) / 3.2);
		vec2 f = fract(cell);
		vec2 fw = fwidth(cell);
		float aa = clamp(1.0 - max(fw.x, fw.y) * 0.9, 0.0, 1.0);
		float win = tower ? step(0.22, f.y) : step(0.28, f.x) * step(f.x, 0.72) * step(0.2, f.y) * step(f.y, 0.75);
		float cover = tower ? 0.78 : 0.24;
		float w = mix(cover, win, aa);
		float lit = step(hash12(floor(cell) + floor(world_pos.xz / 40.0)), tower ? 0.5 : 0.35);
		lit = mix(0.4, lit, aa);
		c = mix(c, tower ? c * 1.25 : vec3(0.05, 0.06, 0.075), tower ? 0.0 : w * 0.8);
		emit = mix(vec3(1.0, 0.7, 0.38), vec3(0.9, 0.92, 0.9), tower ? 0.7 : 0.15) * w * lit * night_factor * 1.1;
		if (tower) {
			emit += vec3(0.42, 0.5, 0.6) * w * 0.16 * (1.0 - night_factor);
			rough = 0.4;
		}
	}
	c *= mix(1.0, 0.75, wetness * clamp(world_normal.y, 0.0, 1.0));
	ALBEDO = c;
	ROUGHNESS = rough;
	SPECULAR = 0.2;
	EMISSION = emit;
}
