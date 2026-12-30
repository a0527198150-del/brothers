shader_type canvas_item;
// Soft focus of the booking camera: a small disc blur of the picture, amount in pixels.
uniform float amount : hint_range(0.0, 12.0) = 0.0;

void fragment() {
	vec4 sum = texture(TEXTURE, UV);
	if (amount > 0.05) {
		for (int i = 0; i < 12; i++) {
			float angle = float(i) * 0.5235988;
			float radius = (i % 2 == 0) ? amount : amount * 0.55;
			sum += texture(TEXTURE, UV + vec2(cos(angle), sin(angle)) * radius * TEXTURE_PIXEL_SIZE);
		}
		sum /= 13.0;
	}
	COLOR = sum;
}
