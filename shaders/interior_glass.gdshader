// Window panes of landmarks: see-through from close by, an opaque dark (by night lit) pane from far away, so the
// interior behind can be switched off with its visibility range. UV2.x = light zone of the room behind.
shader_type spatial;
render_mode ambient_light_disabled, cull_disabled, depth_draw_never;

global uniform float night_factor;

uniform vec4 zone_light[32];
uniform vec3 glass_color : source_color = vec3(0.1, 0.13, 0.15);
uniform vec3 sky_reflect_color : source_color = vec3(0.45, 0.52, 0.62);
uniform float near_alpha = 0.22;
uniform float near_m = 16.0;
uniform float far_m = 36.0;
uniform float dirt = 0.15;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

varying flat int zone;

void vertex() {
	zone = clamp(int(UV2.x + 0.5), 0, 31);
}

void fragment() {
	float dist = length(VERTEX);
	float far = smoothstep(near_m, far_m, dist);
	float fres = pow(1.0 - abs(dot(normalize(NORMAL), VIEW)), 3.0);
	float n = texture(noise_tex, UV * 0.4).r;
	vec4 zl = zone_light[zone];
	vec3 behind = zl.rgb * (0.55 + 0.45 * n) * vec3(1.0, 0.9, 0.72);
	ALBEDO = glass_color;
	ROUGHNESS = 0.08;
	SPECULAR = 0.6;
	EMISSION = sky_reflect_color * (0.06 + fres * 0.55) * (1.0 - night_factor * 0.94)
			+ behind * far * mix(0.25, 1.1, night_factor);
	ALPHA = clamp(mix(near_alpha + fres * 0.45 + dirt * n * 0.4, 1.0, far), 0.0, 1.0);
}
