shader_type canvas_item;
render_mode unshaded;
// The picture while he is down (grey, soft, darker edges), the dark edges of being shot at, and the white of a flash.
// Reads the screen only while "grey" is above zero (the node is hidden otherwise).

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float grey : hint_range(0.0, 1.0) = 0.0;
uniform float edge : hint_range(0.0, 1.0) = 0.0;
uniform float beat : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 d = UV - 0.5;
	float rim = smoothstep(0.28, 0.78, length(d * vec2(1.15, 1.0)));
	vec3 c = textureLod(screen, SCREEN_UV, grey * 1.6 * rim).rgb;
	float l = dot(c, vec3(0.299, 0.587, 0.114));
	c = mix(c, vec3(l) * vec3(0.92, 0.96, 1.02), grey);
	c *= 1.0 - rim * (0.75 * edge + 0.2 * beat);
	COLOR = vec4(c, 1.0);
}
