shader_type spatial;
// Soft searchlight beam (additive cone, fades with distance and toward the silhouette, brighter at night).
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

global uniform float night_factor;
uniform vec3 beam_color : source_color = vec3(0.93, 0.97, 1.0);
uniform float strength = 0.16;
varying float along;

void vertex() {
	along = UV.y;
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float a = pow(facing, 1.8) * pow(1.0 - clamp(along * 2.0, 0.0, 1.0), 1.6);
	ALBEDO = beam_color * a * strength * mix(0.12, 1.0, night_factor);
	ALPHA = 1.0;
}
