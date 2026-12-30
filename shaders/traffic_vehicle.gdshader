// All moving traffic seen from more than a few metres, and buses, trucks and service vehicles at any distance:
// one material, so every model is one MultiMesh and one draw call.
// COLOR.a * 32 = part class: 0 rubber / plastic, 1 fixed paint, 2 the car's own paint (INSTANCE_CUSTOM.rgb), 3 chrome,
// 4 glass, 5 head lamp, 6 tail lamp, 7 saloon window (lit at night), 8 amber beacon, 9 lit sign.
// INSTANCE_CUSTOM.a: 1 = braking, 2 = hazard lights, 4 = beacon on (added up).
shader_type spatial;
render_mode cull_back;

global uniform float wetness;
global uniform float night_factor;
uniform vec3 srgb_probe : source_color = vec3(0.5);

varying flat vec4 inst;
varying flat int part;

void vertex() {
	inst = INSTANCE_CUSTOM;
	part = int(COLOR.a * 32.0 + 0.5);
}

vec3 to_scene(vec3 c) {
	if (srgb_probe.r < 0.35) {
		return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, step(c, vec3(0.04045)));
	}
	return c;
}

void fragment() {
	int flags = int(inst.a + 0.5);
	bool braking = (flags & 1) != 0;
	bool hazard = (flags & 2) != 0;
	bool beacon = (flags & 4) != 0;
	vec3 c = to_scene(COLOR.rgb);
	float rough = 0.8;
	float metal = 0.0;
	vec3 emit = vec3(0.0);
	float night = clamp(night_factor, 0.0, 1.0);
	if (part == 1 || part == 2) {
		if (part == 2) {
			c = to_scene(inst.rgb);
		}
		rough = 0.26;
		metal = 0.2;
	} else if (part == 3) {
		rough = 0.25;
		metal = 0.8;
	} else if (part == 4 || part == 7) {
		float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
		rough = 0.06;
		emit = vec3(0.35, 0.42, 0.52) * (0.05 + 0.5 * fres) * (1.0 - night);
		if (part == 7) {
			emit += vec3(1.0, 0.86, 0.6) * 0.75 * night;
		}
	} else if (part == 5) {
		emit = c * mix(0.35, 3.2, night);
	} else if (part == 6) {
		float blink = hazard ? step(0.5, fract(TIME * 1.5)) * 2.2 : 0.0;
		emit = c * max(max(mix(0.1, 1.2, night), braking ? 2.6 : 0.0), blink);
	} else if (part == 8) {
		emit = c * (beacon ? step(0.55, fract(TIME * 1.8)) * 4.0 : 0.05);
	} else if (part == 9) {
		emit = c * mix(0.5, 1.8, night);
	}
	c *= mix(1.0, 0.8, wetness);
	ALBEDO = c;
	ROUGHNESS = mix(rough, rough * 0.5, wetness * 0.7);
	METALLIC = metal;
	EMISSION = emit;
}
