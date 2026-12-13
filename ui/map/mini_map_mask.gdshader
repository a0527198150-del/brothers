shader_type canvas_item;
// Round mask for the HUD minimap: everything this canvas item draws outside the circle is discarded.

uniform vec2 center = vec2(115.0, 115.0);
uniform float radius = 110.0;

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float d = distance(local_pos, center);
	if (d > radius) {
		discard;
	}
	COLOR.a *= clamp(radius - d, 0.0, 1.0);
}
