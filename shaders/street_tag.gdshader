shader_type spatial;
render_mode cull_back, depth_draw_never, diffuse_lambert;
// Spray paint on a wall: every tag is drawn from its own number (INSTANCE_CUSTOM.x) - fat rounded strokes or a row of
// bubbles over each other, an outline, drips and overspray. No letters of any language, no picture. INSTANCE_CUSTOM.y = how old it is.

varying flat vec2 tag;

float rnd(float n) { return fract(sin(n * 91.17 + tag.x * 417.3) * 43758.5453); }

float segment(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

float strokes(vec2 p) {
	float d = 9.0;
	for (int k = 0; k < 5; k++) {
		float f = float(k);
		float x = -0.92 + f * 0.42;
		vec2 a = vec2(x + rnd(f) * 0.12, -0.36 + rnd(f + 7.0) * 0.12);
		vec2 b = vec2(x + 0.08 + rnd(f + 3.0) * 0.24, 0.34 - rnd(f + 11.0) * 0.12);
		vec2 c = vec2(x + 0.34 + rnd(f + 5.0) * 0.12, -0.3 + rnd(f + 13.0) * 0.5);
		vec2 m = mix(a, b, 0.5) + vec2(0.16 * (rnd(f + 17.0) - 0.3), 0.0);
		d = min(d, segment(p, a, m));
		d = min(d, segment(p, m, b));
		d = min(d, segment(p, b, c));
	}
	return d;
}

float bubble(vec2 p, float f, out float hole) {
	float lean = 0.3 * (rnd(f + 61.0) - 0.5);
	vec2 q = p - vec2(-0.84 + f * 0.42, 0.05 * (rnd(f + 67.0) - 0.5));
	q = mat2(vec2(cos(lean), sin(lean)), vec2(-sin(lean), cos(lean))) * q;
	vec2 size = vec2(0.17 + 0.05 * rnd(f + 71.0), 0.29 + 0.07 * rnd(f + 73.0));
	vec2 r = abs(q) - size + 0.13;
	float d = length(max(r, 0.0)) + min(max(r.x, r.y), 0.0) - 0.13;
	// A bite from one side and an eye, so every bubble is another shape.
	float side = sign(rnd(f + 79.0) - 0.5);
	d = max(d, 0.07 - segment(q, vec2(side * 0.12, -0.12), vec2(side * 0.4, -0.16)));
	hole = segment(q, vec2(-0.03, 0.1), vec2(0.03, 0.12)) - 0.035;
	return d;
}

void vertex() {
	tag = INSTANCE_CUSTOM.xy;
}

void fragment() {
	vec2 p = (UV - 0.5) * vec2(2.9, -1.36) + vec2(0.1, 0.0);
	float d = strokes(p);
	float drip = 9.0;
	for (int k = 0; k < 4; k++) {
		float x = -0.8 + rnd(float(k) + 23.0) * 1.8;
		drip = min(drip, segment(p, vec2(x, -0.2), vec2(x, -0.36 - rnd(float(k) + 29.0) * 0.2)));
	}
	float hue = rnd(41.0);
	vec3 fill = 0.5 + 0.42 * cos(6.2831 * (vec3(0.0, 0.33, 0.67) + hue));
	fill = mix(fill, vec3(0.86), step(0.78, rnd(43.0)));
	vec3 line = mix(vec3(0.03, 0.03, 0.04), vec3(0.9), step(0.7, rnd(47.0)));
	float run = (1.0 - smoothstep(0.008, 0.016, drip)) * 0.9;
	vec3 paint = mix(line, fill * (0.82 + 0.25 * UV.y), 1.0 - smoothstep(0.075, 0.09, d));
	float edge = 1.0 - smoothstep(0.115, 0.13, d);
	if (rnd(53.0) > 0.42) {
		d = 9.0;
		edge = 0.0;
		paint = line;
		vec3 second = 0.5 + 0.42 * cos(6.2831 * (vec3(0.0, 0.33, 0.67) + hue + 0.18));
		for (int k = 0; k < 5; k++) {
			float hole;
			float b = bubble(p, float(k), hole);
			float outer = 1.0 - smoothstep(0.035, 0.05, b);
			float inner = (1.0 - smoothstep(-0.012, 0.004, b)) * smoothstep(-0.006, 0.01, hole);
			paint = mix(paint, line, outer);
			paint = mix(paint, mix(fill, second, smoothstep(-0.3, 0.3, p.y)) * (p.y > 0.13 && b < -0.07 ? 1.25 : 1.0), inner);
			edge = max(edge, outer);
			d = min(d, b + 0.1);
		}
	}
	float mist = (1.0 - smoothstep(0.1, 0.34, d)) * 0.16;
	ALBEDO = paint * mix(1.0, 0.72, tag.y);
	ALPHA = clamp(max(max(edge, run), mist), 0.0, 1.0) * mix(0.95, 0.6, tag.y);
	ROUGHNESS = 0.7;
}
