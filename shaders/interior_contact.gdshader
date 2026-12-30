// Soft contact shadow under furniture and along walls: a quad that darkens what is under it (UV 0..1 across it).
shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled, cull_back;

uniform float strength = 0.7;

void fragment() {
	vec2 d = abs(UV - 0.5) * 2.0;
	float edge = (1.0 - smoothstep(0.35, 1.0, d.x)) * (1.0 - smoothstep(0.35, 1.0, d.y));
	ALBEDO = vec3(0.0);
	ALPHA = edge * edge * strength * COLOR.a;
}
