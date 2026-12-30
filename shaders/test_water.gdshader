shader_type spatial;
// Water of the boats' test basin: the same five waves as WaterProbe, so hulls sit exactly on it.
render_mode cull_back, diffuse_lambert, specular_schlick_ggx;

global uniform float night_factor;
uniform float wave_height = 0.3;
uniform float clock = 0.0;
uniform float level = -2.0;
uniform sampler2D noise_tex : repeat_enable, filter_linear_mipmap;
const vec4 WAVES[5] = { vec4(14.0, 27.0, 0.42, 0.0), vec4(-22.0, 15.5, 0.26, 1.7), vec4(48.0, 9.3, 0.16, 4.1),
		vec4(-61.0, 6.1, 0.09, 2.6), vec4(3.0, 44.0, 0.07, 5.2) };
varying vec3 world;
varying float crest;

float wave(vec2 p, out vec2 slope) {
	float h = 0.0;
	slope = vec2(0.0);
	for (int i = 0; i < 5; i++) {
		vec4 w = WAVES[i];
		float a = radians(w.x);
		vec2 d = vec2(cos(a), sin(a));
		float k = TAU / w.y;
		float amp = wave_height * 0.5 * w.z;
		float ph = k * dot(d, p) - sqrt(9.81 * k) * clock + w.w;
		h += amp * sin(ph);
		slope += d * amp * k * cos(ph);
	}
	return h;
}

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 s;
	float h = wave(wp.xz, s);
	wp.y = level + h;
	crest = h / max(wave_height * 0.5, 0.05);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(wp, 1.0)).xyz;
	NORMAL = normalize(vec3(-s.x, 1.0, -s.y));
	world = wp;
}

void fragment() {
	vec2 n1 = texture(noise_tex, world.xz * 0.09 + clock * 0.012).rg - 0.5;
	vec2 n2 = texture(noise_tex, world.zx * 0.23 - clock * 0.02).rg - 0.5;
	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz + vec3(n1.x + n2.x, 0.0, n1.y + n2.y) * 0.35);
	NORMAL = normalize((VIEW_MATRIX * vec4(wn, 0.0)).xyz);
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	vec3 deep = vec3(0.012, 0.045, 0.06);
	vec3 sky = mix(vec3(0.34, 0.45, 0.52), vec3(0.02, 0.03, 0.05), night_factor);
	float f = 0.04 + 0.96 * pow(1.0 - facing, 5.0);
	ALBEDO = mix(deep, vec3(0.03, 0.12, 0.13), smoothstep(0.2, 1.4, crest));
	EMISSION = sky * f * 0.75;
	float foam = smoothstep(0.95, 1.5, crest) * smoothstep(1.2, 2.2, wave_height) * texture(noise_tex, world.xz * 0.2).r;
	ALBEDO = mix(ALBEDO, vec3(0.8), foam);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
