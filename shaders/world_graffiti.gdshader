// Spray-paint on walls (merged quads). UV = 0..1 over the painting, UV2.x = its random seed, UV2.y = its threshold: it
// shows while UV2.y < crime_share, so paintings disappear one after the other as the district gets better.
shader_type spatial;
render_mode cull_back;

uniform float crime_share = 0.8;
global uniform float wetness;

float hash11(float p) {
	p = fract(p * 0.1031);
	p *= p + 33.33;
	return fract(p * (p + p));
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x), mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec3 spray(float h) {
	if (h < 0.2) { return vec3(0.75, 0.1, 0.12); }
	if (h < 0.4) { return vec3(0.12, 0.4, 0.75); }
	if (h < 0.6) { return vec3(0.9, 0.7, 0.12); }
	if (h < 0.8) { return vec3(0.15, 0.6, 0.32); }
	return vec3(0.7, 0.3, 0.7);
}

// Fat abstract shapes, one per cell: rounded blocks and hooks, no real letters.
float blocks(vec2 p, float seed, float grow) {
	float d = 10.0;
	for (int k = -1; k <= 1; k++) {
		float cell = floor(p.x) + float(k);
		float h = hash11(cell * 7.3 + seed);
		vec2 q = p - vec2(cell + 0.5, 0.5 + (h - 0.5) * 0.12);
		q.x += q.y * (0.25 + 0.2 * h);
		vec2 b = abs(q) - vec2(0.3, 0.32);
		float box = length(max(b, 0.0)) + min(max(b.x, b.y), 0.0) - 0.14;
		// A bite out of every block makes it look like a sign.
		vec2 r = q - vec2(h > 0.5 ? 0.16 : -0.14, (hash11(cell + seed * 3.0) - 0.5) * 0.4);
		float bite = max(abs(r.x) - 0.16, abs(r.y) - 0.06);
		box = max(box, -bite);
		d = min(d, box);
	}
	return d - grow;
}

void vertex() {
	if (UV2.y >= crime_share) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	float seed = UV2.x;
	float wobble = vnoise(UV * 7.0 + seed) * 0.08;
	vec2 p = vec2(UV.x * 4.4 - 0.2, (UV.y - 0.12) / 0.76 + wobble);
	float d = blocks(p, seed, 0.0);
	float edge = smoothstep(0.0, 0.06, 0.11 - d);
	float inner = smoothstep(0.0, 0.05, -d);
	float cloud = smoothstep(0.35, 0.6, vnoise(UV * vec2(5.0, 3.0) + seed * 2.0)) * smoothstep(0.0, 0.2, UV.x) * smoothstep(1.0, 0.8, UV.x)
			* smoothstep(0.0, 0.2, UV.y) * smoothstep(1.0, 0.75, UV.y);
	float a = max(edge, cloud * 0.55);
	if (p.x < 0.05 || p.x > 4.05) {
		a = cloud * 0.55;
		edge = 0.0;
	}
	if (a < 0.12 + 0.25 * hash12(FRAGCOORD.xy)) {
		discard;
	}
	vec3 c1 = spray(hash11(seed * 5.1));
	vec3 c2 = spray(hash11(seed * 9.7 + 2.0));
	vec3 col = mix(c2 * 0.7, vec3(0.03), edge);
	col = mix(col, mix(c1, c2, UV.y), inner);
	col = mix(col, vec3(0.9), smoothstep(0.0, 0.03, -d - 0.1) * step(0.6, fract(p.y * 2.0 + 0.2)) * 0.5);
	ALBEDO = col * (0.75 + 0.35 * vnoise(UV * 30.0)) * mix(1.0, 0.75, wetness);
	ROUGHNESS = 0.85;
}
