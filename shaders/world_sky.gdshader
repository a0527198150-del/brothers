// City sky for both renderers (Compatibility and Forward+): gradient, warm city glow at the horizon,
// a cloud layer projected on a plane (two lookups of one noise texture), the sun by day and a faint
// moon with a halo by night. All colours come from WorldEnvironmentRig; nothing here animates, so the
// radiance map is only rebuilt when the rig changes a uniform.
shader_type sky;

uniform vec3 top_color : source_color = vec3(0.32, 0.5, 0.78);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.76, 0.8);
uniform vec3 city_glow_color : source_color = vec3(0.0);
uniform float city_glow_height = 0.09;
uniform vec3 ground_color : source_color = vec3(0.2, 0.2, 0.2);
uniform vec3 light_dir = vec3(0.0, 0.6, -0.8);
uniform vec3 sun_color : source_color = vec3(1.0, 0.9, 0.75);
uniform float sun_amount = 0.0;
uniform vec3 moon_color : source_color = vec3(0.85, 0.88, 0.95);
uniform float moon_amount = 0.0;
uniform sampler2D cloud_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform float cloud_cover = 0.45;
uniform float cloud_opacity = 0.85;
uniform vec3 cloud_lit_color : source_color = vec3(0.9, 0.9, 0.92);
uniform vec3 cloud_dark_color : source_color = vec3(0.55, 0.58, 0.62);

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = d.y;
	float up = clamp(h, 0.0, 1.0);
	vec3 col = mix(horizon_color, top_color, pow(up, 0.5));
	// Light pollution of the city: a warm band that fades upwards.
	col += city_glow_color * exp(-max(h, 0.0) / city_glow_height);
	vec3 ld = normalize(light_dir);
	float cosang = max(dot(d, ld), 0.0);
	// Moon: small disc and a soft halo. Sun: disc and a wide glow.
	float moon_disc = smoothstep(0.99986, 0.99993, cosang);
	float moon_halo = pow(cosang, 900.0) * 0.35 + pow(cosang, 60.0) * 0.06;
	float sun_disc = smoothstep(0.99955, 0.9997, cosang);
	float sun_glow = pow(cosang, 200.0) * 0.6 + pow(cosang, 8.0) * 0.12;
	if (h > 0.0) {
		// Cloud plane: flatten towards the horizon so the layer reads as far away.
		vec2 uv = d.xz / (h + 0.08) * 0.11;
		float c1 = texture(cloud_tex, uv).r;
		float c2 = texture(cloud_tex, uv * 3.1 + vec2(0.37, 0.61)).r;
		float shape = c1 * 0.75 + c2 * 0.35;
		float cloud = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.32, shape);
		cloud *= smoothstep(0.0, 0.12, h) * cloud_opacity;
		vec3 ccol = mix(cloud_dark_color, cloud_lit_color, clamp(c2 * 1.2 - 0.1, 0.0, 1.0));
		// The city glow lights the cloud bases near the horizon; the moon lights the edges near it.
		ccol += city_glow_color * 0.9 * exp(-h / (city_glow_height * 2.2));
		ccol += moon_color * moon_amount * (pow(cosang, 30.0) * 0.25) * (1.0 - cloud);
		col = mix(col, ccol, cloud);
		moon_disc *= 1.0 - cloud;
		moon_halo *= 1.0 - cloud * 0.6;
		sun_disc *= 1.0 - cloud;
	} else {
		col = mix(horizon_color + city_glow_color, ground_color, clamp(-h * 5.0, 0.0, 1.0));
		moon_disc = 0.0;
		sun_disc = 0.0;
	}
	col += moon_color * (moon_disc * 2.2 + moon_halo) * moon_amount;
	col += sun_color * (sun_disc * 12.0 + sun_glow) * sun_amount;
	COLOR = col;
}
