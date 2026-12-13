// Asphalt / concrete / road paint with a global wetness mask (puddles, darker and shinier when wet).
// UV = world meters (x, z). No decals: puddles come from a noise mask inside the shader.
shader_type spatial;
render_mode cull_back;

global uniform float wetness;
global uniform float night_factor;

uniform vec3 base_color : source_color = vec3(0.11, 0.11, 0.115);
uniform vec3 base_color_2 : source_color = vec3(0.17, 0.17, 0.175);
uniform sampler2D noise_tex : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D puddle_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float noise_scale = 0.11;
uniform float puddle_scale = 0.045;
uniform float puddle_amount = 1.0;
uniform float dry_roughness = 0.9;
uniform float wet_roughness = 0.16;
uniform float wet_darken = 0.5;
uniform float slab_size = 0.0;
uniform float paint = 0.0;
// Far street lamps without a real light (LampLightPool fills these): a warm pool on the ground and
// a reflection streak on wet ground. xyz = lamp head position in world space.
uniform vec4 fake_lamps[12];
uniform float fake_lamp_count = 0.0;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.62, 0.3);
uniform float fake_pool_strength = 7.0;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 m = UV;
	float n = texture(noise_tex, m * noise_scale).r;
	float n2 = texture(noise_tex, m * noise_scale * 6.1 + vec2(0.37, 0.71)).r;
	vec3 col = mix(base_color, base_color_2, clamp(n * 0.65 + n2 * 0.55 - 0.1, 0.0, 1.0));
	if (slab_size > 0.0) {
		vec2 s = m / slab_size;
		vec2 g = fract(s);
		vec2 fw = fwidth(s);
		float jx = 1.0 - smoothstep(0.0, 0.015 + fw.x, min(g.x, 1.0 - g.x));
		float jy = 1.0 - smoothstep(0.0, 0.015 + fw.y, min(g.y, 1.0 - g.y));
		col *= 1.0 - 0.35 * max(jx, jy) * (1.0 - clamp(max(fw.x, fw.y) * 4.0, 0.0, 1.0));
	}
	// Worn paint: some speckle shows the asphalt through.
	if (paint > 0.5) {
		col *= 0.75 + 0.25 * smoothstep(0.25, 0.6, n2);
	}
	float p = texture(puddle_tex, m * puddle_scale).r;
	float wet = clamp(wetness, 0.0, 1.0);
	float puddle = smoothstep(0.66, 0.71, p + (1.0 - wet) * 0.5) * puddle_amount * smoothstep(0.2, 0.8, wet);
	col *= mix(1.0, wet_darken, wet);
	col = mix(col, col * 0.6, puddle);
	ALBEDO = col;
	// Cheap sky sheen on wet ground at grazing angles (no screen-space reflections in Compatibility).
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	vec3 sky = mix(vec3(0.42, 0.47, 0.55), vec3(0.035, 0.04, 0.065), night_factor);
	vec3 emit = sky * fres * (wet * 0.35 + puddle * 0.9);
	if (night_factor > 0.01) {
		vec3 V = normalize(CAMERA_POSITION_WORLD - world_pos);
		vec3 R = reflect(-V, vec3(0.0, 1.0, 0.0));
		float gloss = mix(40.0, 1200.0, max(wet * 0.6, puddle));
		int n = int(fake_lamp_count);
		vec3 fake = vec3(0.0);
		for (int i = 0; i < 12; i++) {
			if (i >= n) {
				break;
			}
			vec3 L = fake_lamps[i].xyz - world_pos;
			float d2 = dot(L, L);
			vec3 Ln = L * inversesqrt(d2);
			float pool_light = Ln.y / (1.0 + d2 * 0.022);
			float streak = pow(max(dot(Ln, R), 0.0), gloss) * (wet * 0.5 + puddle) * 3.0 / (1.0 + d2 * 0.004);
			fake += lamp_color * (pool_light * col * fake_pool_strength + streak);
		}
		emit += fake * night_factor;
	}
	EMISSION = emit;
	float r = mix(dry_roughness, wet_roughness, wet);
	ROUGHNESS = mix(r, 0.03, puddle);
	SPECULAR = mix(0.4, 0.75, wet);
}
