shader_type canvas_item;
// A scene seen through a street camera (SceneShot.on_camera): the look of security_cam.gdshader over the whole screen.

uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear;
global uniform float night_factor;

uniform float saturation : hint_range(0.0, 1.0) = 0.22;
uniform float noise_amount : hint_range(0.0, 0.5) = 0.09;
uniform float night_noise_boost : hint_range(0.0, 0.5) = 0.1;
uniform float scanline_strength : hint_range(0.0, 0.5) = 0.1;
uniform vec2 picture_size = vec2(640.0, 360.0);
uniform vec3 tint : source_color = vec3(0.86, 0.95, 0.9);

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	// Coarse pixels and a small roll of the picture, like an old recording.
	vec2 cell = (floor(SCREEN_UV * picture_size) + 0.5) / picture_size;
	float roll = smoothstep(0.97, 1.0, sin(SCREEN_UV.y * 3.0 + TIME * 0.9));
	cell.x += roll * 0.004;
	vec3 picture = texture(screen_texture, cell).rgb;
	float luma = dot(picture, vec3(0.299, 0.587, 0.114));
	vec3 colour = mix(vec3(luma), picture, saturation) * tint * 1.06;
	colour += (hash(floor(SCREEN_UV * picture_size * 0.5) + floor(TIME * 23.0)) - 0.5) * (noise_amount + night_noise_boost * night_factor);
	colour += roll * 0.05;
	colour *= 1.0 - scanline_strength * (0.5 + 0.5 * sin(SCREEN_UV.y * picture_size.y * 3.14159265));
	vec2 centred = SCREEN_UV - vec2(0.5);
	colour *= clamp(1.0 - dot(centred, centred) * 1.5, 0.0, 1.0);
	COLOR = vec4(colour, 1.0);
}
