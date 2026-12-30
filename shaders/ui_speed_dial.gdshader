shader_type canvas_item;
// The face of the speedometer in one draw call: plate, track, speed arc, rpm arc, ticks and the two siren lamps.
// Pixels are counted from the middle of a 210 px dial.

uniform float value = 0.0;
uniform float rpm = 0.0;
uniform float top_speed = 160.0;
uniform float tick_step = 20.0;
uniform float siren = 0.0;
uniform float phase = 0.0;
uniform vec4 arc_color : source_color = vec4(0.78, 0.8, 0.84, 1.0);

const float SIZE = 210.0;
const float R = 99.0;
// The dial starts at 135 degrees (bottom left) and runs 270 degrees clockwise.
const float SWEEP = 4.712389;
const vec3 NAVY = vec3(0.043, 0.075, 0.145);
const vec3 SILVER = vec3(0.78, 0.8, 0.84);
const vec3 BLUE = vec3(0.3, 0.55, 1.0);
const vec3 RED = vec3(0.95, 0.25, 0.2);

float ring(float r, float middle, float width) {
	return 1.0 - smoothstep(width * 0.5 - 0.6, width * 0.5 + 0.6, abs(r - middle));
}

void over(inout vec4 base, vec3 color, float a) {
	base.rgb = mix(base.rgb, color, a);
	base.a = max(base.a, a);
}

void fragment() {
	vec2 p = (UV - 0.5) * SIZE;
	float r = length(p);
	// 0 at the start of the scale, 1 at its end (the gap at the bottom gives more than 1).
	float a = mod(atan(p.y, p.x) - 2.356194 + 12.566371, 6.283185) / SWEEP;
	float inside = step(a, 1.0);
	vec4 c = vec4(NAVY * mix(1.35, 0.8, r / R), 0.8 * (1.0 - smoothstep(R - 0.7, R + 0.7, r)));
	over(c, vec3(1.0), ring(r, R, 2.0) * 0.16);
	over(c, vec3(1.0), ring(r, R - 9.0, 7.0) * inside * 0.14);
	over(c, arc_color.rgb, ring(r, R - 9.0, 7.0) * step(a, value) * step(0.004, value));
	over(c, BLUE, ring(r, R - 17.0, 2.0) * step(a, rpm) * 0.8);
	// Ticks: distance along the circle to the nearest one.
	float ticks = top_speed / tick_step;
	float k = round(a * ticks);
	float off_px = abs(a * ticks - k) / ticks * SWEEP * r;
	float major = 1.0 - step(0.5, mod(k, 2.0));
	float tick = (1.0 - smoothstep(0.6, 1.6, off_px)) * step(R - 25.0, r) * step(r, R - 20.0 + major * 1.0) * step(k, ticks) * step(a, 1.02);
	over(c, SILVER, tick * mix(0.5, 1.0, major));
	// Siren lamps.
	float left_on = step(phase, 0.5);
	float lamp_l = length(p - vec2(-34.0, 62.0));
	float lamp_r = length(p - vec2(34.0, 62.0));
	over(c, RED, (1.0 - smoothstep(5.2, 6.4, lamp_l)) * siren * mix(0.25, 1.0, left_on));
	over(c, BLUE, (1.0 - smoothstep(5.2, 6.4, lamp_r)) * siren * mix(1.0, 0.25, left_on));
	over(c, RED, exp(-lamp_l * 0.16) * siren * left_on * 0.5);
	over(c, BLUE, exp(-lamp_r * 0.16) * siren * (1.0 - left_on) * 0.5);
	COLOR = c;
}
