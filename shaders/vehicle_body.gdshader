shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;
// The one shader of every vehicle (VehicleKit): paint, trim, chrome, lamps, badges, plates, seats, people and
// wheels are one surface = one draw call. What each vertex is comes from UV2.x (VehicleKit.Part); what each
// vehicle looks like comes from instance uniforms (VehicleModel). Works in Compatibility and Forward+.

global uniform float night_factor;
global uniform float wetness;

uniform sampler2D decal_atlas : source_color, filter_linear_mipmap, repeat_disable;

// First and second paint; .a = metallic flake.
instance uniform vec4 v_paint_a : source_color, instance_index(0) = vec4(0.5, 0.5, 0.52, 0.35);
instance uniform vec4 v_paint_b : source_color, instance_index(1) = vec4(0.9, 0.9, 0.92, 0.1);
// x head (-1 off, 0 by itself at night, 1 high), y brake, z reverse, w indicator (1 left, 2 right, 3 both).
instance uniform vec4 v_lamps : instance_index(2) = vec4(0.0);
// Light bar levels (red a, red b, blue a, blue b).
instance uniform vec4 v_bar : instance_index(3) = vec4(0.0);
// Dents 0..1: front, rear, left (+X), right (-X).
instance uniform vec4 v_dent : instance_index(4) = vec4(0.0);
// x wheel spin angle, y front steer angle, z grime 0..1, w flat tyres (bit per wheel).
instance uniform vec4 v_wheel : instance_index(5) = vec4(0.0);
// Suspension offsets (m): front left, front right, rear left, rear right.
instance uniform vec4 v_susp : instance_index(6) = vec4(0.0);
// x seats taken (bit mask), y who sits (3 bits per seat, VehicleModel.Who), z broken lamps (bit mask), w seed.
instance uniform vec4 v_people : instance_index(7) = vec4(0.0);
// Plate: first number, letter index, second number; w = fleet number (0 = none).
instance uniform vec4 v_plate : instance_index(8) = vec4(482.0, 18.0, 17.0, 0.0);
// x tint of the glass (0 normal .. 1 black), y plate dirt, z load shown (0..1), w neon under-glow.
instance uniform vec4 v_extra : instance_index(9) = vec4(0.0);

varying flat int part;
varying float param;
varying vec3 tint;
varying vec3 local_pos;

// Bit of v_people.x: the camera sits inside (VehicleModel.INSIDE_BIT).
const int INSIDE_BIT = 20;
const float GLYPH_W = 48.0 / 1024.0;
const float GLYPH_H = 96.0 / 1024.0;

bool bit(float mask, int index) {
	return ((int(mask + 0.5) >> index) & 1) == 1;
}

vec3 to_linear(vec3 c) {
	return mix(pow((c + 0.055) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

float hash1(float n) {
	return fract(sin(n * 12.9898) * 43758.5453);
}

float crumple(vec3 p) {
	return sin(p.x * 6.3 + p.y * 9.1) * sin(p.z * 7.7 - p.y * 5.2) * 0.6 + sin(p.z * 17.0 + p.x * 13.0) * 0.4;
}

void vertex() {
	part = int(UV2.x + 0.5);
	param = UV2.y;
	tint = to_linear(COLOR.rgb);
	if (((part == 10 && param > 1.5) || (part == 2 && param > 4.5)) && bit(v_people.x, INSIDE_BIT)) {
		// Seen from the driver's seat: the lid under the windows is away, the cockpit has its own dashboard.
		VERTEX = vec3(0.0);
	}
	int wheel = int(CUSTOM0.w + 0.5);
	if (wheel > 0) {
		vec3 c = CUSTOM0.xyz;
		vec3 p = VERTEX - c;
		vec3 n = NORMAL;
		float ca = cos(v_wheel.x);
		float sa = sin(v_wheel.x);
		p.yz = vec2(p.y * ca - p.z * sa, p.y * sa + p.z * ca);
		n.yz = vec2(n.y * ca - n.z * sa, n.y * sa + n.z * ca);
		if (bit(v_wheel.w, wheel - 1)) {
			float r = c.y;
			p.y = max(p.y, -r * 0.78);
			p.x *= p.y < -r * 0.3 ? 1.12 : 1.0;
			p.y -= r * 0.2;
		}
		if (wheel <= 2) {
			float cs = cos(v_wheel.y);
			float ss = sin(v_wheel.y);
			p.xz = vec2(p.x * cs + p.z * ss, -p.x * ss + p.z * cs);
			n.xz = vec2(n.x * cs + n.z * ss, -n.x * ss + n.z * cs);
		}
		float lift = wheel == 1 ? v_susp.x : (wheel == 2 ? v_susp.y : ((wheel & 1) == 1 ? v_susp.z : v_susp.w));
		p.y += lift;
		VERTEX = c + p;
		NORMAL = n;
	} else {
		vec3 q = CUSTOM0.xyz;
		float total = v_dent.x + v_dent.y + v_dent.z + v_dent.w;
		if (total > 0.0) {
			float noise = crumple(VERTEX);
			float front = v_dent.x * smoothstep(0.5, 1.0, q.z);
			float rear = v_dent.y * smoothstep(0.5, 1.0, -q.z);
			float left = v_dent.z * smoothstep(0.55, 1.0, q.x) * (1.0 - smoothstep(0.75, 1.0, abs(q.z)));
			float right = v_dent.w * smoothstep(0.55, 1.0, -q.x) * (1.0 - smoothstep(0.75, 1.0, abs(q.z)));
			VERTEX.z += (rear - front) * (0.2 + 0.16 * noise);
			VERTEX.y += (front + rear) * 0.1 * noise * step(-0.2, q.y);
			VERTEX.x += (right - left) * (0.1 + 0.09 * noise);
			NORMAL = normalize(NORMAL + (front + rear + left + right) * 0.35 * vec3(crumple(VERTEX.yzx * 1.7),
					crumple(VERTEX.zxy * 1.4), noise));
		}
		if (part == 13) {
			int seat = int(param) / 8;
			if (!bit(v_people.x, seat)) {
				VERTEX = vec3(0.0, 0.5, 0.0);
			}
		}
	}
	local_pos = VERTEX;
}

vec4 glyph(int index, vec2 uv) {
	float col = float(index % 21);
	float row = float(index / 21);
	return texture(decal_atlas, vec2((col + clamp(uv.x, 0.03, 0.97)) * GLYPH_W, (row + uv.y) * GLYPH_H));
}

vec3 person_color(int seat, int piece, float seed) {
	int who = seat < 8 ? (int(v_people.y + 0.5) >> (seat * 3)) & 7 : 0;
	float h = hash1(seed + float(seat) * 3.7);
	float h2 = hash1(seed * 1.7 + float(seat) * 5.3 + 2.0);
	if (piece == 0) {
		return mix(vec3(0.72, 0.45, 0.3), vec3(0.2, 0.1, 0.06), h2 * h2);
	}
	if (piece == 2) {
		// Hair or cap: police cap navy, criminals a dark knit cap.
		if (who == 1) { return vec3(0.012, 0.022, 0.09); }
		if (who == 2) { return vec3(0.012, 0.012, 0.014); }
		return mix(vec3(0.012, 0.008, 0.006), vec3(0.12, 0.055, 0.02), h * h);
	}
	if (piece == 3) {
		return who == 1 ? vec3(0.008, 0.013, 0.05) : mix(vec3(0.02, 0.03, 0.07), vec3(0.08, 0.06, 0.04), h);
	}
	if (piece == 4) {
		// Helmet of a rider.
		if (who == 1) { return vec3(0.75, 0.77, 0.8); }
		return h < 0.34 ? vec3(0.5, 0.02, 0.02) : (h < 0.67 ? vec3(0.02, 0.02, 0.025) : vec3(0.05, 0.12, 0.4));
	}
	if (who == 1) { return vec3(0.015, 0.032, 0.15); }
	if (who == 2) { return mix(vec3(0.02, 0.02, 0.025), vec3(0.09, 0.015, 0.012), step(0.7, h)); }
	if (who == 3) { return vec3(0.15, 0.155, 0.17); }
	if (who == 4) { return vec3(0.01, 0.009, 0.008); }
	if (who == 5) { return vec3(0.45, 0.16, 0.02); }
	vec3 a = h < 0.25 ? vec3(0.68, 0.7, 0.73) : (h < 0.5 ? vec3(0.07, 0.16, 0.34) : (h < 0.75 ? vec3(0.26, 0.035,
			0.03) : vec3(0.04, 0.13, 0.05)));
	return a;
}

float hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1137, 0.1379));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float vnoise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash3(i), hash3(i + vec3(1.0, 0.0, 0.0)), f.x), mix(hash3(i + vec3(0.0, 1.0, 0.0)), hash3(i + vec3(1.0, 1.0, 0.0)), f.x), f.y),
			mix(mix(hash3(i + vec3(0.0, 0.0, 1.0)), hash3(i + vec3(1.0, 0.0, 1.0)), f.x), mix(hash3(i + vec3(0.0, 1.0, 1.0)), hash3(i + vec3(1.0)), f.x),
			f.y), f.z);
}

void fragment() {
	vec3 base = tint;
	float rough = 0.7;
	float metal = 0.0;
	float spec = 0.5;
	vec3 glow = vec3(0.0);
	float grime_here = v_wheel.z * smoothstep(1.0, 0.15, local_pos.y) * (0.6 + 0.4 * sin(local_pos.z * 9.0 + sin(
			local_pos.y * 14.0) * 2.0));
	float worn = 0.0;
	if (part <= 1) {
		vec4 paint = part == 0 ? v_paint_a : v_paint_b;
		base = paint.rgb * tint;
		metal = paint.a;
		rough = 0.24;
		spec = 0.6;
		float hurt = max(v_dent.x * smoothstep(0.2, 1.7, local_pos.z), v_dent.y * smoothstep(0.2, 1.7, -local_pos.z));
		hurt = max(hurt, max(v_dent.z * smoothstep(0.3, 0.8, local_pos.x), v_dent.w * smoothstep(0.3, 0.8, -local_pos.x)));
		if (hurt > 0.02) {
			// Scratches along the car, and paint knocked off down to the primer and bare metal.
			float lines = vnoise(vec3(local_pos.x * 5.0, local_pos.y * 46.0, local_pos.z * 1.6));
			float patches = vnoise(local_pos * 3.1 + 7.0) * 0.65 + vnoise(local_pos * 11.0) * 0.35;
			float scratch = smoothstep(0.78 - hurt * 0.12, 0.86, lines) * smoothstep(0.75 - hurt * 0.5, 0.95 - hurt * 0.4, patches);
			float edge = v_dent.x * smoothstep(1.5, 2.5, local_pos.z) + v_dent.y * smoothstep(1.5, 2.5, -local_pos.z) + (v_dent.z + v_dent.w)
					* 0.35 * smoothstep(0.75, 0.95, abs(local_pos.x));
			float bare = smoothstep(0.98 - edge * 0.42, 1.0 - edge * 0.38, patches + lines * 0.12);
			base = mix(base, base * 0.45 + vec3(0.1), scratch * 0.8);
			base = mix(base, vec3(0.12, 0.118, 0.115) * (0.6 + 0.8 * lines), bare * 0.85);
			worn = max(scratch * 0.6, bare);
		}
	} else if (part == 2) {
		int finish = int(param + 0.5);
		rough = finish == 0 ? 0.78 : (finish == 1 ? 0.45 : (finish == 2 ? 0.34 : (finish == 3 || finish == 5 ? 0.9 : 0.2)));
		metal = finish == 2 ? 0.75 : 0.0;
	} else if (part == 3) {
		base = vec3(0.62, 0.63, 0.65);
		rough = 0.16;
		metal = 0.92;
	} else if (part == 4) {
		bool broken = bit(v_people.z, int(param + 0.5));
		float level = v_lamps.x < -0.5 ? 0.0 : max(mix(0.28, 2.6, clamp(night_factor, 0.0, 1.0)), v_lamps.x * 3.4);
		base = vec3(0.7, 0.72, 0.75);
		rough = 0.12;
		metal = 0.4;
		glow = broken ? vec3(0.0) : vec3(1.0, 0.94, 0.8) * tint * level;
		base = broken ? vec3(0.04) : base;
	} else if (part == 5) {
		bool broken = bit(v_people.z, 2 + int(param + 0.5));
		float level = v_lamps.x < -0.5 ? 0.0 : mix(0.12, 1.1, clamp(night_factor, 0.0, 1.0));
		level = max(level, v_lamps.y * 3.0);
		base = broken ? vec3(0.05, 0.02, 0.02) : vec3(0.36, 0.008, 0.008);
		rough = 0.18;
		glow = broken ? vec3(0.0) : vec3(1.0, 0.02, 0.015) * level;
	} else if (part == 6) {
		base = vec3(0.55);
		rough = 0.2;
		glow = vec3(1.0, 0.98, 0.95) * v_lamps.z * 2.4;
	} else if (part == 7) {
		float side = mod(param, 2.0) < 0.5 ? 1.0 : 2.0;
		float on = (v_lamps.w > 2.5 || abs(v_lamps.w - side) < 0.1) ? step(0.5, fract(TIME * 1.4)) : 0.0;
		base = vec3(0.75, 0.22, 0.01);
		rough = 0.2;
		glow = vec3(1.0, 0.36, 0.02) * on * 3.0;
	} else if (part == 8) {
		int lamp = int(param + 0.5);
		float level = lamp == 0 ? v_bar.x : (lamp == 1 ? v_bar.y : (lamp == 2 ? v_bar.z : v_bar.w));
		base = tint * 0.35;
		rough = 0.12;
		spec = 0.8;
		glow = tint * level * 6.0;
	} else if (part == 9 || part == 10) {
		vec4 t = texture(decal_atlas, UV);
		vec4 paint = param < 0.5 ? v_paint_a : v_paint_b;
		vec3 under = param > 1.5 ? vec3(0.02) : paint.rgb;
		base = mix(under, part == 9 ? t.rgb : tint, t.a);
		metal = mix(paint.a, part == 9 ? 0.3 : 0.0, t.a);
		rough = 0.35;
	} else if (part == 11) {
		// Plate: blue band with the city's name, then the number.
		vec4 bg = texture(decal_atlas, vec2(mix(256.0, 768.0, UV.x) / 1024.0, mix(192.0, 320.0, UV.y) / 1024.0));
		base = bg.rgb;
		float x = (UV.x - 0.06) / 0.88 * 7.0;
		float y = (UV.y - 0.3) / 0.64;
		if (x > 0.0 && x < 7.0 && y > 0.0 && y < 1.0) {
			int cell = int(x);
			int first = int(v_plate.x + 0.5);
			int second = int(v_plate.z + 0.5);
			int g = 10;
			if (cell == 0) { g = second / 10; }
			else if (cell == 1) { g = second % 10; }
			else if (cell == 2) { g = 11 + int(v_plate.y + 0.5); }
			else if (cell == 4) { g = first / 100; }
			else if (cell == 5) { g = (first / 10) % 10; }
			else if (cell == 6) { g = first % 10; }
			base = mix(base, vec3(0.01, 0.012, 0.03), glyph(g, vec2(fract(x), y)).a);
		}
		base = mix(base, vec3(0.1, 0.075, 0.05), v_extra.y * smoothstep(-0.4, 0.5, sin(UV.x * 9.0) * sin(UV.y * 5.0 + UV.x
				* 4.0)));
		rough = 0.4;
	} else if (part == 12) {
		// Fleet number (up to 3 digits, centred) painted on the body.
		int number = int(v_plate.w + 0.5);
		vec4 paint = param < 0.5 ? v_paint_a : v_paint_b;
		base = paint.rgb;
		rough = 0.3;
		if (number > 0) {
			float digits = number > 99 ? 3.0 : (number > 9 ? 2.0 : 1.0);
			float x = UV.x * 3.0 - (3.0 - digits) * 0.5;
			if (x >= 0.0 && x < digits) {
				int place = int(digits) - 1 - int(x);
				int d = place == 2 ? number / 100 : (place == 1 ? (number / 10) % 10 : number % 10);
				base = mix(base, tint, glyph(d, vec2(fract(x), UV.y)).a);
			}
		}
	} else if (part == 13) {
		int code = int(param + 0.5);
		base = person_color(code / 8, code % 8, v_people.w) * tint;
		rough = code % 8 == 4 ? 0.2 : 0.85;
	} else {
		base = mix(vec3(0.012, 0.018, 0.026), vec3(0.003), v_extra.x);
		rough = 0.05;
		spec = 1.0;
	}
	base = mix(base, vec3(0.13, 0.1, 0.07), grime_here * (part <= 3 ? 0.7 : 0.25));
	rough = mix(rough, 0.95, clamp(grime_here * 0.8 + worn, 0.0, 1.0));
	rough = mix(rough, rough * 0.6, wetness * 0.6);
	ALBEDO = base;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = spec;
	EMISSION = glow;
}
