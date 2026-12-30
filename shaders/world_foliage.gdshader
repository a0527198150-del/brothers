// Trees, bushes and hedges (MultiMesh): vertex colour (sRGB) with leaf-like break-up, light through the crown, and
// a sway that grows with the height above the instance origin and with wind_strength. COLOR.a = how much it sways.
shader_type spatial;
render_mode cull_back;

global uniform float wind_strength;
global uniform float wetness;

// Set to Color(0.5, 0.5, 0.5): tells whether this renderer turns source_color values into linear light, so the
// vertex colours are treated the same way as every other material's colour.
uniform vec3 srgb_probe : source_color = vec3(0.5);

varying vec3 world_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

void vertex() {
	vec3 base = MODEL_MATRIX[3].xyz;
	float amount = COLOR.a * (0.03 + 0.4 * wind_strength) * max(VERTEX.y, 0.0) * 0.12;
	float t = TIME * (1.1 + 1.6 * wind_strength) + base.x * 0.35 + base.z * 0.27;
	VERTEX.x += sin(t) * amount;
	VERTEX.z += cos(t * 0.83) * amount * 0.7;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 c = COLOR.rgb;
	if (srgb_probe.r < 0.35) {
		c = mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	}
	if (COLOR.a > 0.05) {
		vec2 q = vec2(world_pos.x + world_pos.z * 0.7, world_pos.y * 1.3 - world_pos.z * 0.4);
		float leaf = vnoise(q * 5.0) * 0.6 + vnoise(q * 13.0) * 0.4;
		c *= 0.55 + 0.9 * leaf;
	}
	ALBEDO = c * mix(1.0, 0.8, wetness);
	ROUGHNESS = mix(0.95, 0.6, wetness);
	SPECULAR = 0.2;
	BACKLIGHT = COLOR.a > 0.05 ? c * 0.35 : vec3(0.0);
}
