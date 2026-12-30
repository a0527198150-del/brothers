shader_type canvas_item;
// The drone's picture: slight barrel look, thin scan lines, static when the signal is weak; thermal = grey picture where
// everything warm (drawn bright orange by the drone's overlay) stays coloured.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float thermal : hint_range(0.0, 1.0) = 0.0;
uniform float noise_amount : hint_range(0.0, 1.0) = 0.03;
uniform float time_s = 0.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 c = uv - 0.5;
	uv = 0.5 + c * (1.0 + 0.045 * dot(c, c) * 4.0) * 0.978;
	float tear = step(0.985, hash(vec2(floor(uv.y * 40.0), floor(time_s * 9.0)))) * noise_amount * 1.6;
	uv.x += tear * (hash(vec2(floor(uv.y * 40.0), floor(time_s * 20.0))) - 0.5) * 0.2;
	vec3 col = texture(screen_tex, uv).rgb;
	float g = dot(col, vec3(0.3, 0.59, 0.11));
	float warm = smoothstep(0.12, 0.35, min(col.r, col.b) - col.g);
	vec3 cold = vec3(0.05, 0.07, 0.1) + vec3(0.5, 0.56, 0.62) * pow(g, 0.8);
	col = mix(col, mix(cold, mix(vec3(1.0, 0.42, 0.06), vec3(1.0, 0.93, 0.6), smoothstep(0.25, 0.75, uv.y * 0.3 + g)), warm), thermal);
	float n = hash(floor(uv * vec2(420.0, 240.0)) + fract(time_s) * 61.0);
	col = mix(col, vec3(n), noise_amount * 0.75);
	col *= 1.0 - 0.04 * step(0.5, fract(uv.y * 240.0));
	col *= 1.0 - 0.55 * dot(c, c);
	COLOR = vec4(col, 1.0);
}
