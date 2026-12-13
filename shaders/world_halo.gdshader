// Soft light halo around a lamp head (billboard quad, additive). Works the same in Compatibility and
// Forward+, where the Compatibility glow is too weak to give lamps a visible halo. Fades in with
// night_factor and grows a little in rain / fog (wet air scatters more light). blink_rate > 0 makes
// it flash like the patrol light bar (same timing as world_glow).
shader_type spatial;
render_mode blend_add, unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

global uniform float night_factor;
global uniform float rain_intensity;

uniform vec3 halo_color : source_color = vec3(1.0, 0.62, 0.3);
uniform float strength = 0.55;
uniform float day_strength = 0.0;
uniform float blink_rate = 0.0;
uniform float blink_phase = 0.0;

void vertex() {
	// Camera-facing billboard that keeps the instance scale.
	float s = length(MODEL_MATRIX[0].xyz) * (1.0 + 0.45 * rain_intensity);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]);
	VERTEX *= s;
}

void fragment() {
	vec2 c = UV * 2.0 - 1.0;
	float r2 = dot(c, c);
	float core = exp(-r2 * 9.0);
	float wide = exp(-r2 * 2.6) * 0.35;
	float blink = 1.0;
	if (blink_rate > 0.0) {
		blink = step(0.5, fract(TIME * blink_rate + blink_phase));
	}
	float amount = mix(day_strength, strength * (1.0 + 0.6 * rain_intensity), night_factor) * blink;
	ALBEDO = halo_color * (core + wide) * amount * (1.0 - smoothstep(0.85, 1.0, r2));
}
