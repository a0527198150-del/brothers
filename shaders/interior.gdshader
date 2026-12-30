// Interior surfaces of landmarks (walls, floors, ceilings, furniture). One shader for all patterns.
// The room light is NOT the sky's ambient light: every quad carries the index of its light zone (a room) and the
// landmark's LandmarkLights writes the light of each zone, so a cellar is dark at noon and a lit shop is bright
// at midnight, without one real light per room. Real lights (sun through a window, the pooled OmniLights, a
// flashlight) are added on top as usual.
// UV = metres on the surface, UV2 = (zone index, height above the storey floor), COLOR = tint, COLOR.a = baked AO.
shader_type spatial;
render_mode ambient_light_disabled, cull_back, diffuse_lambert;

global uniform float night_factor;

// rgb = light of the room's lamps, a = share of daylight that comes in through its windows.
uniform vec4 zone_light[32];
// 0 plain, 1 tiles, 2 planks, 3 blocks / bricks, 4 corrugated, 5 carpet, 6 terrazzo, 7 painted wall with a dado,
// 8 wallpaper, 9 concrete, 10 ribs (roller shutter), 11 suspended ceiling, 12 wood panels, 13 oriented strands,
// 14 grating, 15 roofing felt.
uniform int pattern = 0;
uniform vec3 color_a : source_color = vec3(0.7, 0.7, 0.68);
uniform vec3 color_b : source_color = vec3(0.5, 0.5, 0.48);
uniform vec3 color_c : source_color = vec3(0.3, 0.3, 0.28);
uniform float pattern_size = 0.5;
uniform float roughness_base = 0.8;
uniform float metallic_base = 0.0;
uniform float wear = 0.25;
// > 0: the surface shines with the light of its zone (lamp tubes, shades).
uniform float lamp_glow = 0.0;
// > 0: the surface shines by itself (screens, exit signs), whatever the room light does.
uniform float self_glow = 0.0;
// > 0: a pane with the sky behind it (windows that are only a picture): bright by day, dark blue at night.
uniform float sky_glow = 0.0;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying vec3 world_normal;
varying flat int zone;
// 0 in rooms without any daylight (cellars, inner rooms): the sun does not get there, whatever the shadow map says.
varying flat float sun_share;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Anti-aliased line at the borders of a repeating cell; w in cell units.
float grid_line(vec2 f, vec2 fw, float w) {
	vec2 d = min(f, 1.0 - f);
	vec2 l = 1.0 - smoothstep(vec2(w) - fw * 0.5, vec2(w) + fw, d);
	return max(l.x, l.y) * (1.0 - clamp(max(fw.x, fw.y) * 2.0, 0.0, 1.0));
}

void vertex() {
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	zone = clamp(int(UV2.x + 0.5), 0, 31);
	sun_share = step(0.004, zone_light[zone].a);
}

void fragment() {
	vec2 uv = UV;
	float h = UV2.y;
	float n = texture(noise_tex, uv * 0.19).r;
	float n2 = texture(noise_tex, uv * 0.83 + vec2(0.37, 0.71)).r;
	vec3 col = color_a;
	float rough = roughness_base;
	float relief = 0.0;
	if (pattern == 0) {
		col = color_a * (0.93 + 0.14 * n2);
	} else if (pattern == 1) {
		vec2 g = uv / pattern_size;
		vec2 cell = floor(g);
		float checker = mod(cell.x + cell.y, 2.0);
		col = mix(color_a, color_b, checker) * (0.94 + 0.12 * hash12(cell));
		col = mix(col, color_c, grid_line(fract(g), fwidth(g), 0.012 / pattern_size) * 0.8);
	} else if (pattern == 2) {
		float row = floor(uv.x / pattern_size);
		float len = 1.7;
		vec2 g = vec2(uv.x / pattern_size, uv.y / len + hash12(vec2(row, 3.0)));
		vec2 cell = floor(g);
		float tone = hash12(cell + 0.5);
		float grain = texture(noise_tex, vec2(uv.x * 2.2 + tone * 7.0, uv.y * 0.12 + tone * 3.0)).r;
		col = mix(color_a, color_b, tone * 0.7 + (grain - 0.5) * 0.9);
		vec2 f = fract(g);
		vec2 fw = fwidth(g);
		float lx = 1.0 - smoothstep(0.012, 0.012 + fw.x * 1.5, min(f.x, 1.0 - f.x));
		float ly = 1.0 - smoothstep(0.0015, 0.0015 + fw.y * 1.5, min(f.y, 1.0 - f.y));
		col = mix(col, color_c, max(lx, ly) * 0.75 * (1.0 - clamp(fw.x * 1.5, 0.0, 1.0)));
	} else if (pattern == 3) {
		vec2 bs = vec2(pattern_size * 2.0, pattern_size);
		float row = floor(uv.y / bs.y);
		vec2 g = vec2(uv.x / bs.x + mod(row, 2.0) * 0.5, uv.y / bs.y);
		vec2 cell = floor(g);
		vec2 f = fract(g);
		vec2 fw = fwidth(g);
		float m = 1.0 - smoothstep(0.03, 0.03 + fw.y * 1.5, min(min(f.x * 2.0, 2.0 - f.x * 2.0), min(f.y, 1.0 - f.y)));
		float far = clamp(max(fw.x, fw.y) * 1.6, 0.0, 1.0);
		col = mix(color_a, color_b, hash12(cell) * (1.0 - far) + 0.4 * far) * (0.92 + 0.16 * n2);
		col = mix(col, color_c, m * 0.8 * (1.0 - far));
	} else if (pattern == 4) {
		float w = uv.x / pattern_size * 6.28318;
		float far = clamp(fwidth(w) * 0.35, 0.0, 1.0);
		relief = cos(w) * (1.0 - far);
		col = color_a * (0.8 + 0.2 * sin(w) * (1.0 - far)) * (0.94 + 0.12 * n2);
	} else if (pattern == 5) {
		float fine = texture(noise_tex, uv * 5.3).r;
		col = mix(color_a, color_b, fine) * (0.92 + 0.16 * n);
	} else if (pattern == 6) {
		float s1 = texture(noise_tex, uv * 9.0).r;
		float s2 = texture(noise_tex, uv.yx * 11.3 + 0.2).r;
		col = mix(color_a, color_b, smoothstep(0.56, 0.62, s1));
		col = mix(col, color_c, smoothstep(0.63, 0.68, s2) * 0.8);
	} else if (pattern == 7) {
		col = h < pattern_size ? color_b : color_a;
		col = mix(col, color_c, 1.0 - smoothstep(0.018, 0.024, abs(h - pattern_size)));
		col *= 0.95 + 0.1 * n2;
	} else if (pattern == 8) {
		float s = abs(fract(uv.x / pattern_size) - 0.5) * 2.0;
		float fw = fwidth(uv.x / pattern_size) * 2.0;
		col = mix(color_a, color_b, smoothstep(0.5 - fw, 0.5 + fw, s) * 0.6);
		col = h < 0.9 && color_c.r >= 0.0 ? mix(col, color_c, step(0.86, h) * 0.8) : col;
		col *= 0.95 + 0.1 * n2;
	} else if (pattern == 9) {
		col = mix(color_a, color_b, smoothstep(0.2, 0.85, n * 0.6 + n2 * 0.4)) * (0.94 + 0.12 * texture(noise_tex, uv * 2.7).r);
		vec2 g = uv / vec2(2.4, 1.2) + 0.03;
		col = mix(col, color_c, grid_line(fract(g), fwidth(g), 0.004) * 0.35 * pattern_size);
		float cr = texture(noise_tex, uv * 0.11 + 0.5).r;
		float crw = fwidth(cr);
		col = mix(col, color_c, (1.0 - smoothstep(0.0, 0.0015 + crw, abs(cr - 0.52))) * step(0.6, texture(noise_tex, uv * 0.037).r) * 0.45 * wear * (1.0 - clamp(crw * 40.0, 0.0, 1.0)));
	} else if (pattern == 10) {
		float w = uv.y / pattern_size;
		float f = fract(w);
		float far = clamp(fwidth(w) * 1.5, 0.0, 1.0);
		float s = mix(0.78 + 0.22 * sin(f * 3.14159) - 0.4 * step(0.86, f), 0.86, far);
		col = color_a * s * (0.94 + 0.12 * n2);
	} else if (pattern == 11) {
		vec2 g = uv / pattern_size;
		float holes = texture(noise_tex, uv * 6.0).r;
		col = color_a * (0.95 + 0.05 * step(0.45, holes));
		col = mix(col, color_b, step(0.93, hash12(floor(g))) * wear);
		col = mix(col, color_c, grid_line(fract(g), fwidth(g), 0.02) * 0.6);
	} else if (pattern == 12) {
		float row = floor(uv.x / pattern_size);
		float tone = hash12(vec2(row, floor(uv.y / 2.4) + 9.0));
		float grain = texture(noise_tex, vec2(uv.x * 1.6 + tone * 5.0, uv.y * 0.16)).r;
		col = mix(color_a, color_b, clamp(tone * 0.5 + (grain - 0.4) * 1.1, 0.0, 1.0));
		float f = fract(uv.x / pattern_size);
		float fw = fwidth(uv.x / pattern_size);
		col = mix(col, color_c, (1.0 - smoothstep(0.012, 0.012 + fw * 1.5, min(f, 1.0 - f))) * 0.8 * (1.0 - clamp(fw * 2.0, 0.0, 1.0)));
	} else if (pattern == 13) {
		float s1 = texture(noise_tex, vec2(uv.x * 1.1, uv.y * 4.2)).r;
		float s2 = texture(noise_tex, vec2(uv.x * 4.6 + 0.3, uv.y * 1.3)).r;
		col = mix(color_a, color_b, clamp((s1 - 0.35) * 1.4, 0.0, 1.0));
		col = mix(col, color_c, smoothstep(0.6, 0.7, s2) * 0.5);
	} else if (pattern == 14) {
		vec2 g = uv / pattern_size;
		vec2 fw = fwidth(g);
		float l = grid_line(fract(g), fw, 0.16);
		float far = clamp(max(fw.x, fw.y) * 2.0, 0.0, 1.0);
		col = mix(color_b, color_a, mix(l, 0.35, far));
	}
	else if (pattern == 15) {
		float grit = texture(noise_tex, uv * 7.3).r;
		col = mix(color_a, color_b, smoothstep(0.3, 0.7, n * 0.6 + n2 * 0.4)) * (0.9 + 0.2 * grit);
		vec2 g = vec2(uv.x / pattern_size, uv.y / 7.0 + hash12(vec2(floor(uv.x / pattern_size), 5.0)));
		vec2 fw = fwidth(g);
		vec2 f = fract(g);
		col *= 0.94 + 0.12 * hash12(floor(g) + 2.0);
		float seam = max(1.0 - smoothstep(0.03, 0.03 + fw.x * 1.5, min(f.x, 1.0 - f.x)), 1.0 - smoothstep(0.006, 0.006 + fw.y * 1.5, min(f.y, 1.0 - f.y)));
		col = mix(col, color_c, seam * 0.7 * (1.0 - clamp(fw.x * 1.5, 0.0, 1.0)));
		float puddle = smoothstep(0.6, 0.64, texture(noise_tex, uv * 0.043 + 0.27).r);
		col *= 1.0 - puddle * 0.3;
		rough = mix(rough, 0.3, puddle * 0.8);
	}
	// Wear: stains, and grime where walls and furniture meet the floor.
	float n3 = texture(noise_tex, uv * 0.061 + vec2(0.13, 0.41)).r;
	float stain = smoothstep(0.5, 0.95, n * 0.45 + n2 * 0.25 + n3 * 0.3) * wear;
	bool upright = abs(world_normal.y) < 0.5;
	float low = upright ? (1.0 - smoothstep(0.0, 0.35, h)) : 0.0;
	col *= mix(vec3(1.0), vec3(0.56, 0.5, 0.43), stain);
	col *= 1.0 - low * (0.12 + 0.35 * wear) * (0.6 + 0.8 * n2);
	rough = clamp(rough + stain * 0.2, 0.04, 1.0);
	col *= COLOR.rgb;
	// Light of the room: from above (lamps) and from the side (windows); corners darker through COLOR.a.
	vec4 zl = zone_light[zone];
	float up = world_normal.y;
	float lamp_shape = 0.78 + 0.2 * max(up, 0.0) - 0.26 * max(-up, 0.0) + 0.05 * world_normal.x - 0.04 * world_normal.z;
	if (upright) {
		lamp_shape *= 0.86 + 0.14 * smoothstep(0.0, 1.6, h);
	}
	float day = 1.0 - night_factor;
	vec3 daylight = vec3(0.6, 0.66, 0.74) * day + vec3(0.03, 0.04, 0.07) * night_factor;
	float day_shape = 0.8 - 0.12 * up + 0.12 * world_normal.z;
	vec3 room = zl.rgb * lamp_shape + daylight * zl.a * day_shape;
	room *= mix(0.35, 1.0, COLOR.a);
	ALBEDO = col * mix(0.6, 1.0, COLOR.a);
	EMISSION = col * room + col * (zl.rgb * lamp_glow + vec3(self_glow));
	EMISSION += mix(vec3(0.02, 0.026, 0.05), vec3(0.62, 0.72, 0.84), day) * (0.55 + 0.25 * clamp(h * 0.5, 0.0, 1.0)) * sky_glow;
	ROUGHNESS = rough;
	METALLIC = metallic_base;
	SPECULAR = 0.35;
	if (pattern == 4 && relief != 0.0) {
		vec3 dpdx = dFdx(VERTEX);
		vec3 dpdy = dFdy(VERTEX);
		float du = dFdx(uv.x);
		float dv = dFdy(uv.x);
		vec3 t = dpdx * du + dpdy * dv;
		if (dot(t, t) > 1e-12) {
			NORMAL = normalize(NORMAL + normalize(t) * relief * 0.5);
		}
		EMISSION *= 0.85 + 0.15 * relief;
	}
}

void light() {
	float on = LIGHT_IS_DIRECTIONAL ? sun_share : 1.0;
	float ndl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR * on / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float a = max(ROUGHNESS * ROUGHNESS, 0.02);
	float ndh = clamp(dot(NORMAL, h), 0.0, 1.0);
	float d = ndh * ndh * (a * a - 1.0) + 1.0;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * on * ndl * 0.7 * 0.05 * min(a * a / (PI * d * d), 40.0);
}
