shader_type canvas_item;
// Security camera monitor look (CLAUDE.md §7.11, partF section 13): weak colour, moving noise, dark corners,
// fine scanlines; more grain at night. Used on the TextureRect that shows the SubViewport texture.

global uniform float night_factor;

uniform float saturation : hint_range(0.0, 1.0) = 0.18;
uniform float noise_amount : hint_range(0.0, 0.5) = 0.07;
uniform float night_noise_boost : hint_range(0.0, 0.5) = 0.12;
uniform float vignette_strength : hint_range(0.0, 2.0) = 0.9;
uniform float scanline_strength : hint_range(0.0, 0.5) = 0.09;
uniform float scanline_count = 180.0;
uniform float noise_speed = 23.0;
uniform vec3 tint : source_color = vec3(0.86, 0.95, 0.9);
uniform float brightness = 1.08;

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec3 picture = texture(TEXTURE, UV).rgb;
	float luma = dot(picture, vec3(0.299, 0.587, 0.114));
	vec3 colour = mix(vec3(luma), picture, saturation) * tint * brightness;
	float grain = hash(floor(UV * vec2(320.0, 180.0)) + floor(TIME * noise_speed)) - 0.5;
	colour += grain * (noise_amount + night_noise_boost * night_factor);
	float scan = sin(UV.y * scanline_count * 3.14159265);
	colour *= 1.0 - scanline_strength * (0.5 + 0.5 * scan);
	vec2 centred = UV - vec2(0.5);
	float vignette = 1.0 - dot(centred, centred) * vignette_strength * 1.6;
	colour *= clamp(vignette, 0.0, 1.0);
	COLOR = vec4(colour, 1.0);
}
