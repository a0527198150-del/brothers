shader_type canvas_item;
// Round mask for the HUD minimap: everything outside the circle is cut away. The minimap's meshes are in world metres, so
// the circle is too: its middle is the player, its radius what the minimap shows, `edge` one pixel.

uniform vec2 center = vec2(0.0, 0.0);
uniform float radius = 100.0;
uniform float edge = 1.0;

varying vec2 local_pos;

void vertex() {
	local_pos = VERTEX;
}

void fragment() {
	float d = distance(local_pos, center);
	if (d > radius) {
		discard;
	}
	COLOR.a *= clamp((radius - d) / edge, 0.0, 1.0);
}
