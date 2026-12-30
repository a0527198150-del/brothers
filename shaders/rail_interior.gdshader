shader_type spatial;
render_mode ambient_light_disabled;

// Insides of the red line: metro cars, tunnel, underground platforms. The lamps' light is in the material (soft from
// above), daylight only gets in by "daylight" (0 in the tunnel), so it is dark below ground without extra lights.
uniform vec4 albedo_color : source_color = vec4(0.7, 0.7, 0.68, 1.0);
uniform sampler2D dirt_tex : source_color, filter_linear_mipmap, repeat_enable, hint_default_white;
uniform float dirt_scale = 0.2;
uniform float dirt_amount : hint_range(0.0, 1.0) = 0.5;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.6;
uniform float metallic_value : hint_range(0.0, 1.0) = 0.0;
uniform vec4 lamp_color : source_color = vec4(1.0, 0.95, 0.86, 1.0);
uniform float lamp_level = 1.0;
uniform float daylight : hint_range(0.0, 1.0) = 0.0;
// Tiles: 0 = plain; otherwise the size of a glazed wall tile in metres.
uniform float tile_m = 0.0;
// Pools of light along the tunnel: distance between lamps (0 = even light), direction x or z by the face.
uniform float lamp_step_m = 0.0;
global uniform float night_factor;

varying vec3 local_pos;
varying vec3 local_normal;
varying vec3 world_pos;

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 w = abs(local_normal);
	w /= (w.x + w.y + w.z + 0.0001);
	vec3 d = texture(dirt_tex, local_pos.zy * dirt_scale).rgb * w.x
			+ texture(dirt_tex, local_pos.xz * dirt_scale).rgb * w.y
			+ texture(dirt_tex, local_pos.xy * dirt_scale).rgb * w.z;
	vec3 col = albedo_color.rgb * mix(vec3(1.0), d, dirt_amount);
	float rough = roughness_value;
	if (tile_m > 0.0) {
		vec2 uv = (w.x > w.z ? local_pos.zy : local_pos.xy) / vec2(tile_m * 2.0, tile_m);
		uv.x += 0.5 * mod(floor(uv.y), 2.0);
		vec2 edge = abs(fract(uv) - 0.5);
		vec2 fw = fwidth(uv) + 0.0001;
		float line = max(smoothstep(0.485 - fw.x, 0.485 + fw.x, edge.x), smoothstep(0.47 - fw.y, 0.47 + fw.y, edge.y));
		line *= clamp(1.0 - max(fw.x, fw.y) * 1.5, 0.0, 1.0) * (1.0 - w.y);
		col *= mix(1.0, 0.55, line);
		rough = mix(rough, 0.9, line);
	}
	vec3 n = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float soft = 0.74 + 0.26 * n.y;
	float pool = 1.0;
	if (lamp_step_m > 0.0) {
		float along = (abs(n.x) > 0.5 ? world_pos.z : (abs(n.z) > 0.5 ? world_pos.x : world_pos.z)) / lamp_step_m;
		float c = 0.5 + 0.5 * cos(along * 6.2831853);
		pool = 0.26 + 0.74 * c * c;
	}
	vec3 sky = mix(vec3(0.62, 0.7, 0.8), vec3(0.03, 0.04, 0.07), night_factor);
	ALBEDO = col;
	EMISSION = col * (lamp_color.rgb * lamp_level * soft * pool + sky * daylight * soft);
	ROUGHNESS = rough;
	METALLIC = metallic_value;
	SPECULAR = 0.35;
}

void light() {
	// Sun only as far as daylight gets in; lamps and torches fully.
	float share = LIGHT_IS_DIRECTIONAL ? daylight : 1.0;
	DIFFUSE_LIGHT += clamp(dot(NORMAL, LIGHT), 0.0, 1.0) * ATTENUATION * LIGHT_COLOR / PI * share;
}
