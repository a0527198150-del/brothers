// Sea and river. Waves: the same five sines as WaterSurface.get_height() (keep both in step), so boats ride exactly on
// what is drawn. One opaque surface: Fresnel sky, dark water, small ripples from two noise layers, foam on wave tops
// in a storm and along the walls. Outside the water rectangles nothing is drawn (tunnel, quarry, metro).
shader_type spatial;
render_mode cull_back, shadows_disabled;

global uniform float night_factor;
global uniform float rain_intensity;

uniform float wave_time = 0.0;
uniform float storm = 0.0;
uniform vec4 sea_rect;   // x0, z0, x1, z1
uniform vec4 river_rect;
// The moving grid round the camera (x, z, half size, fade width); the far plane leaves it out.
uniform vec4 patch_area;
uniform float is_patch = 0.0;
uniform vec3 deep_color : source_color = vec3(0.012, 0.03, 0.036);
uniform vec3 shallow_color : source_color = vec3(0.035, 0.075, 0.078);
uniform vec3 sky_color : source_color = vec3(0.6, 0.7, 0.8);
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;

varying vec3 world_pos;
varying float height;

const vec4 WAVE_1 = vec4(0.052, 0.021, 0.85, 0.42);
const vec4 WAVE_2 = vec4(-0.034, 0.071, 1.05, 0.27);
const vec4 WAVE_3 = vec4(0.13, -0.05, 1.45, 0.16);
const vec4 WAVE_4 = vec4(-0.09, -0.17, 1.75, 0.1);
const vec4 WAVE_5 = vec4(0.27, 0.19, 2.4, 0.05);

float wave(vec4 w, vec2 p) {
	return w.w * sin(w.x * p.x + w.y * p.y + w.z * wave_time);
}

float amplitude(vec2 p) {
	float sea = smoothstep(190.0, 60.0, p.x);
	return mix(mix(0.1, 0.32, storm), mix(0.22, 1.35, storm), sea);
}

float water_height(vec2 p) {
	return amplitude(p) * (wave(WAVE_1, p) + wave(WAVE_2, p) + wave(WAVE_3, p) + wave(WAVE_4, p) + wave(WAVE_5, p));
}

bool inside(vec4 r, vec2 p) {
	return p.x > r.x && p.y > r.y && p.x < r.z && p.y < r.w;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = 0.0;
	if (is_patch > 0.5) {
		vec2 d = abs(world_pos.xz - patch_area.xy);
		float fade = 1.0 - smoothstep(patch_area.z - patch_area.w, patch_area.z - 1.0, max(d.x, d.y));
		height = water_height(world_pos.xz) * fade;
		VERTEX.y += height;
	}
}

void fragment() {
	vec2 p = world_pos.xz;
	if (!inside(sea_rect, p) && !inside(river_rect, p)) {
		discard;
	}
	vec2 pd = abs(p - patch_area.xy);
	if (is_patch < 0.5 && max(pd.x, pd.y) < patch_area.z - 0.5) {
		discard;
	}
	// Slope of the big waves.
	float e = 0.6;
	float h0 = water_height(p);
	float amp = amplitude(p);
	vec2 slope = vec2(water_height(p + vec2(e, 0.0)) - h0, water_height(p + vec2(0.0, e)) - h0) / e;
	// Ripples: two noise layers sliding over each other; the river's run west.
	float dist = length(CAMERA_POSITION_WORLD.xz - p);
	float near = 1.0 - smoothstep(60.0, 320.0, dist);
	vec2 q1 = p * 0.045 + vec2(wave_time * 0.02, wave_time * 0.006);
	vec2 q2 = p * 0.11 + vec2(wave_time * 0.017, -wave_time * 0.021);
	float r1 = texture(noise_tex, q1).r;
	float r1x = texture(noise_tex, q1 + vec2(0.012, 0.0)).r;
	float r1y = texture(noise_tex, q1 + vec2(0.0, 0.012)).r;
	float r2 = texture(noise_tex, q2).r;
	float r2x = texture(noise_tex, q2 + vec2(0.015, 0.0)).r;
	float r2y = texture(noise_tex, q2 + vec2(0.0, 0.015)).r;
	vec2 ripple = vec2(r1x - r1, r1y - r1) * 1.3 + vec2(r2x - r2, r2y - r2) * 1.0;
	slope += ripple * (0.9 + 0.7 * storm + 0.5 * rain_intensity) * mix(0.35, 1.0, near);
	vec3 n = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 v = normalize(CAMERA_POSITION_WORLD - world_pos);
	float fres = 0.03 + 0.97 * pow(1.0 - clamp(dot(n, v), 0.0, 1.0), 5.0);
	float up = clamp(height / max(amp, 0.05) * 0.5 + 0.5, 0.0, 1.0);
	vec3 water = mix(deep_color, shallow_color, 0.25 + 0.5 * up * (1.0 - night_factor));
	water *= mix(1.0, 0.25, night_factor);
	// Foam: storm crests and a thin line along the walls.
	float wall = min(min(abs(p.y - river_rect.y), abs(p.y - river_rect.w)), abs(p.x - sea_rect.z));
	float edge = smoothstep(1.6, 0.1, wall + (r2 - 0.5) * 2.0) * step(p.x, river_rect.z - 1.0);
	// Streaks along the crests: fine noise stretched across the wind, thin near the eye and gone far away.
	float streak = texture(noise_tex, vec2(p.x * 0.09 - wave_time * 0.03, p.y * 0.022)).r * 0.6 + texture(noise_tex, p * 0.31).r * 0.4;
	float crest = smoothstep(0.52, 0.92, up) * smoothstep(0.44, 0.68, streak) * storm * mix(0.45, 0.8, near);
	float foam = clamp(edge * 0.35 * smoothstep(0.42, 0.62, r2 * 0.6 + texture(noise_tex, p * 0.4).r * 0.5) + crest, 0.0, 1.0);
	ALBEDO = mix(water, vec3(0.72, 0.76, 0.77) * mix(1.0, 0.3, night_factor), foam);
	EMISSION = sky_color * fres * 0.55 * (1.0 - foam);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = mix(0.14, 0.8, foam);
	SPECULAR = mix(0.5, 0.12, storm);
}
