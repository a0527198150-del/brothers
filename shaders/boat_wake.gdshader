shader_type spatial;
// Foam of a boat's wake: broken white patches, fading with the vertex alpha.
render_mode blend_mix, depth_draw_never, cull_disabled, shadows_disabled, diffuse_lambert, specular_disabled;

global uniform float night_factor;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec2 p = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz;
	float n = texture(noise_tex, p * 0.11).r * 0.6 + texture(noise_tex, p * 0.37 + 0.3).r * 0.4;
	float edge = 1.0 - smoothstep(0.78, 1.0, abs(UV.x));
	float a = COLOR.a * edge * smoothstep(0.42, 0.66, n + COLOR.a * 0.16);
	ALBEDO = vec3(0.86, 0.91, 0.94) * mix(1.0, 0.75, night_factor);
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 0.9;
	ALPHA = a * 0.8;
}
