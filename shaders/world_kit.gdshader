// Flat-coloured building parts, metal work, wood, awnings, shutters, roof tiles, small lamps: one material for
// all of them (merged city chunks and their box MultiMeshes), so a tile needs one or two draw calls for them.
// COLOR.rgb = colour (sRGB), COLOR.a = class / 32 (MaterialPalette.KIT_CLASS_*). No UV needed: patterns come from
// the world position and the face direction.
shader_type spatial;
render_mode cull_back;

global uniform float wetness;
global uniform float night_factor;

// Set to Color(0.5, 0.5, 0.5): tells whether this renderer turns source_color values into linear light, so the
// vertex colours are treated the same way as every other material's colour.
uniform vec3 srgb_probe : source_color = vec3(0.5);

varying vec3 world_pos;
varying vec3 world_normal;
varying flat int kit_class;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	kit_class = int(COLOR.a * 32.0 + 0.5);
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (srgb_probe.r < 0.35) {
		c = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	}
	float rough = 0.9;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	// Coordinate along the face, horizontal.
	vec2 across = vec2(world_normal.z, -world_normal.x);
	float al = dot(across, across) > 0.01 ? dot(world_pos.xz, normalize(across)) : world_pos.x;
	// A little unevenness so big plain faces do not look like plastic.
	c *= 0.93 + 0.14 * vnoise(vec2(al, world_pos.y + world_pos.z * 0.37) * 0.9);
	if (kit_class == 1) {
		rough = 0.6;
	} else if (kit_class == 2) {
		rough = 0.55;
		metal = 0.55;
	} else if (kit_class == 3) {
		rough = 0.42;
		metal = 0.75;
	} else if (kit_class == 4) {
		rough = 0.22;
		metal = 0.15;
	} else if (kit_class == 5) {
		// Awning: cream stripes 0.4 m wide.
		float w = fwidth(al) * 2.5;
		float st = smoothstep(0.5 - w, 0.5 + w, abs(fract(al * 1.25) * 2.0 - 1.0));
		c = mix(c, vec3(0.7, 0.66, 0.55), st * (1.0 - clamp(w - 0.4, 0.0, 0.5)));
		rough = 0.95;
	} else if (kit_class == 6) {
		// Roll-up shutter: horizontal ribs.
		float r = fract(world_pos.y * 9.0);
		float fade = 1.0 - clamp(fwidth(world_pos.y) * 12.0, 0.0, 1.0);
		c *= mix(0.86, (0.72 + 0.28 * sin(r * 3.14159)) * (r > 0.86 ? 0.55 : 1.0), fade);
		rough = 0.55;
		metal = 0.5;
	} else if (kit_class == 7) {
		// Roof tiles: rows down the slope, rounded tiles across.
		float slope = length(world_normal.xz);
		float down = world_pos.y / max(slope, 0.2);
		float tr = fract(down * 2.8);
		float tc = fract(al * 4.0);
		float tf = 1.0 - clamp(max(fwidth(down) * 4.0, fwidth(al) * 6.0), 0.0, 1.0);
		float shade = (0.62 + 0.38 * smoothstep(0.0, 0.35, tr)) * (0.78 + 0.22 * sin(tc * 3.14159));
		c *= mix(0.82, shade * (0.85 + 0.3 * hash12(vec2(floor(al * 4.0), floor(down * 2.8)))), tf);
		rough = 0.85;
	} else if (kit_class == 8) {
		rough = 0.08;
		metal = 0.3;
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		emit = vec3(0.35, 0.42, 0.52) * (0.06 + 0.5 * fres) * (1.0 - night_factor);
	} else if (kit_class == 9) {
		emit = c * (0.15 + 4.0 * night_factor);
	} else if (kit_class == 10) {
		emit = c * (0.8 + 2.4 * night_factor);
	} else if (kit_class == 11) {
		// Planks.
		float pr = fract(al * 5.5);
		float pf = 1.0 - clamp(fwidth(al) * 7.0, 0.0, 1.0);
		c *= mix(1.0, (0.85 + 0.25 * hash12(vec2(floor(al * 5.5), 3.0))) * (pr < 0.06 ? 0.45 : 1.0), pf);
		rough = 0.85;
	} else if (kit_class == 12) {
		// Obstruction light: slow blink.
		emit = c * (0.4 + 7.0 * night_factor) * step(0.5, fract(TIME * 0.5));
	}
	float up = clamp(world_normal.y, 0.0, 1.0);
	c *= mix(1.0, 0.7, wetness * (0.35 + 0.5 * up));
	ALBEDO = c;
	ROUGHNESS = mix(rough, rough * 0.45, wetness * (0.3 + 0.6 * up));
	METALLIC = metal;
	SPECULAR = 0.4;
	EMISSION = emit;
}
