// The patch of light a car's head lamps throw on the road: a flat quad just above the asphalt, added to it.
// UV.y = 0 far end, 1 at the bumper. Only visible at night; brighter and longer on a wet road.
shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, cull_disabled;

global uniform float night_factor;
global uniform float wetness;

void fragment() {
	vec2 p = vec2((UV.x - 0.5) * 2.0, 1.0 - UV.y);
	float spread = 0.34 + p.y * 0.62;
	float l = exp(-pow((p.x - 0.26 * (1.0 - p.y)) / spread * 1.9, 2.0)) + exp(-pow((p.x + 0.26 * (1.0 - p.y)) / spread * 1.9, 2.0));
	float along = smoothstep(0.0, 0.1, p.y) * pow(1.0 - p.y, 1.4);
	float edge = smoothstep(1.0, 0.7, abs(p.x));
	float a = l * along * edge * clamp(night_factor, 0.0, 1.0) * (0.2 + 0.12 * wetness);
	ALBEDO = vec3(1.0, 0.92, 0.76) * a;
}
