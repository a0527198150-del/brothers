shader_type spatial;
render_mode unshaded, cull_back;
// Car lamps (head / tail) that brighten at night by themselves through the global night_factor,
// so traffic cars need no script work per frame. brake_on (0/1) is set per car for brake lights.

global uniform float night_factor;
uniform vec4 lamp_color : source_color = vec4(1.0, 0.95, 0.85, 1.0);
uniform float day_level = 0.7;
uniform float night_level = 2.2;
uniform float brake_on = 0.0;
uniform float brake_level = 2.6;

void fragment() {
	float level = mix(day_level, night_level, clamp(night_factor, 0.0, 1.0));
	level = max(level, brake_on * brake_level);
	ALBEDO = lamp_color.rgb * level;
}
