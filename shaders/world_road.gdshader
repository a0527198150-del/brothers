// Asphalt / concrete / road paint with a global wetness mask (soft puddles, darker and shinier when wet).
// street_details = 1 (asphalt): manhole covers, patched repairs and hairline cracks, all procedural.
// Sidewalk slabs (slab_size > 0) get a few cracked and stained slabs.
// UV = world meters (x, z). No decals and no screen-space reflections: wet ground gets
//  - the sky / city glow through the normal sky reflection (low roughness when wet),
//  - long reflection streaks of the street lamps, stretched towards the viewer like real wet asphalt
//    (computed per lamp from its mirror image under the ground, in view space),
//  - fake light pools for the far lamps that have no real light.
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
uniform float wet_darken = 0.6;
uniform float slab_size = 0.0;
uniform float paint = 0.0;
uniform float street_details = 0.0;
// Manholes: one chance per grid cell of this size (metres); patches: one chance per smaller cell.
uniform float manhole_cell = 17.0;
uniform float manhole_chance = 0.45;
uniform float manhole_radius = 0.34;
uniform float patch_cell = 7.0;
uniform float patch_chance = 0.2;
// Street lamps near the camera (LampLightPool fills these). xyz = lamp head position in world
// space, w = 1 for a lamp without a real light (gets a fake pool), 0 for a lamp with a real light
// (reflection streak only).
uniform vec4 fake_lamps[18];
uniform float fake_lamp_count = 0.0;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.62, 0.3);
uniform float fake_pool_strength = 7.0;
uniform float streak_strength = 2.4;
// Colour of the sky near the horizon (set by WorldEnvironmentRig) for the grazing-angle sheen.
uniform vec3 sky_reflect_color : source_color = vec3(0.42, 0.47, 0.55);

varying vec3 world_pos;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 m = UV;
	float n = texture(noise_tex, m * noise_scale).r;
	float n2 = texture(noise_tex, m * noise_scale * 6.1 + vec2(0.37, 0.71)).r;
	float n3 = texture(noise_tex, m * noise_scale * 23.0 + vec2(0.13, 0.29)).r;
	vec3 col = mix(base_color, base_color_2, clamp(n * 0.65 + n2 * 0.55 - 0.1, 0.0, 1.0));
	// Fine aggregate grain and a few darker oil / patch stains.
	col *= 0.9 + 0.2 * n3;
	col *= 1.0 - 0.22 * smoothstep(0.62, 0.8, n2 * 0.6 + n * 0.5);
	if (slab_size > 0.0) {
		vec2 s = m / slab_size;
		vec2 g = fract(s);
		vec2 fw = fwidth(s);
		float jx = 1.0 - smoothstep(0.0, 0.015 + fw.x, min(g.x, 1.0 - g.x));
		float jy = 1.0 - smoothstep(0.0, 0.015 + fw.y, min(g.y, 1.0 - g.y));
		col *= 1.0 - 0.35 * max(jx, jy) * (1.0 - clamp(max(fw.x, fw.y) * 4.0, 0.0, 1.0));
		// Slightly different shade per slab.
		col *= 0.92 + 0.16 * fract(sin(dot(floor(s), vec2(12.9898, 78.233))) * 43758.5453);
	}
	float metal = 0.0;
	if (street_details > 0.5) {
		vec2 fwm = fwidth(m);
		float aa = max(fwm.x, fwm.y);
		// Patched repairs: rectangles of fresher (darker) or older (greyer) asphalt with a dark seam.
		vec2 pc = floor(m / patch_cell);
		float ph = hash12(pc + 17.0);
		if (ph < patch_chance) {
			vec2 size = vec2(1.6 + 3.2 * hash12(pc + 3.0), 0.9 + 1.8 * hash12(pc + 5.0));
			vec2 lo = pc * patch_cell + (patch_cell - size) * vec2(hash12(pc + 7.0), hash12(pc + 9.0));
			vec2 q = m - lo;
			float edge = min(min(q.x, size.x - q.x), min(q.y, size.y - q.y));
			if (edge > 0.0) {
				col *= ph < patch_chance * 0.5 ? 0.78 : 1.18;
				col *= 1.0 - 0.45 * (1.0 - smoothstep(0.0, 0.05 + aa, edge));
			}
		}
		// Hairline cracks: iso-lines of the noise, only in some areas.
		float cw = 0.0025 + fwidth(n2) * 0.7;
		col *= 1.0 - 0.3 * (1.0 - smoothstep(0.0, cw, abs(n2 - 0.5))) * smoothstep(0.64, 0.78, n);
		// Manhole covers: iron disc with a raised grid, a darker ring around it.
		vec2 mc = floor(m / manhole_cell);
		if (hash12(mc + 31.0) < manhole_chance) {
			vec2 centre = (mc + 0.2 + 0.6 * vec2(hash12(mc + 1.0), hash12(mc + 2.0))) * manhole_cell;
			float d = length(m - centre);
			float ring = smoothstep(manhole_radius + 0.07 + aa, manhole_radius + 0.03, d);
			float disc = smoothstep(manhole_radius + aa, manhole_radius - aa, d);
			col = mix(col, col * 0.55, ring * (1.0 - disc));
			vec2 g = fract((m - centre) * 6.0);
			float grid = step(0.75, max(g.x, g.y));
			vec3 iron = vec3(0.075, 0.072, 0.07) * (0.85 + 0.3 * n3) * (1.0 + 0.5 * grid);
			col = mix(col, iron, disc);
			metal = disc;
		}
	}
	if (slab_size > 0.0) {
		// A few cracked or stained slabs.
		vec2 sid = floor(m / slab_size);
		vec2 sg = fract(m / slab_size);
		float sh = hash12(sid + 77.0);
		if (sh < 0.08) {
			float line = sh < 0.04 ? abs(sg.x - sg.y) : abs(sg.x + sg.y - 1.0);
			col *= 1.0 - 0.4 * (1.0 - smoothstep(0.0, 0.012 + fwidth(sg.x), line));
		} else if (sh < 0.13) {
			col *= 1.0 - 0.18 * smoothstep(0.45, 0.2, length(sg - vec2(0.5)));
		}
	}
	// Worn paint: some speckle shows the asphalt through.
	if (paint > 0.5) {
		col *= 0.75 + 0.25 * smoothstep(0.25, 0.6, n2);
	}
	float wet = clamp(wetness, 0.0, 1.0);
	// Puddles: soft, irregular edges (broken up by fine noise), only once the ground is really wet.
	float p = texture(puddle_tex, m * puddle_scale).r + (n3 - 0.5) * 0.08;
	float puddle = smoothstep(0.64, 0.74, p + (1.0 - wet) * 0.5) * puddle_amount * smoothstep(0.3, 0.9, wet);
	col *= mix(1.0, wet_darken, wet);
	col = mix(col, col * 0.85, puddle);
	ALBEDO = col;
	// Grazing-angle sheen of the sky on wet ground (adds to the sky radiance reflection).
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 5.0);
	// Puddles are near mirrors: they show the sky / city glow even at steeper angles.
	vec3 emit = sky_reflect_color * (fres * (wet * 0.45 + puddle * 0.6) + puddle * 0.35);
	if (night_factor > 0.01) {
		float wet_reflect = wet * 0.55 + puddle * 0.9;
		// Rough asphalt breaks the streak into flecks; puddles keep it smooth.
		float breakup = mix(0.35 + 1.1 * smoothstep(0.35, 0.75, n3), 1.0, puddle);
		int count = int(fake_lamp_count);
		vec3 fake = vec3(0.0);
		for (int i = 0; i < 18; i++) {
			if (i >= count) {
				break;
			}
			vec3 lamp = fake_lamps[i].xyz;
			vec3 L = lamp - world_pos;
			float d2 = dot(L, L);
			if (fake_lamps[i].w > 0.5) {
				vec3 Ln = L * inversesqrt(d2);
				fake += lamp_color * (Ln.y / (1.0 + d2 * 0.022)) * col * fake_pool_strength;
			}
			if (wet_reflect > 0.01) {
				// Mirror image of the lamp under the ground, in view space; compare its screen
				// direction with this fragment's: narrow across, long towards the viewer.
				vec3 mirror_v = (VIEW_MATRIX * vec4(lamp.x, 2.0 * world_pos.y - lamp.y, lamp.z, 1.0)).xyz;
				if (mirror_v.z < -0.5) {
					vec2 ms = mirror_v.xy / -mirror_v.z;
					vec2 fs = VERTEX.xy / -VERTEX.z;
					float dist = -mirror_v.z;
					float wx = 0.004 + 0.35 / (dist + 6.0) + (1.0 - puddle) * 0.006;
					float dx = (fs.x - ms.x) / wx;
					float dy = fs.y - ms.y;
					float wy = dy < 0.0 ? 0.32 : 0.035;
					float along = dy / wy;
					float s = exp(-dx * dx - along * along);
					fake += lamp_color * s * streak_strength * wet_reflect * breakup / (1.0 + dist * dist * 0.0012);
				}
			}
		}
		emit += fake * night_factor;
	}
	EMISSION = emit;
	float r = mix(mix(dry_roughness, 0.55, metal), wet_roughness, wet);
	ROUGHNESS = mix(r, 0.05, puddle);
	SPECULAR = mix(0.4, 0.7, wet);
}
