shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;
// Tinted car glass: one see-through surface, so the people in the car are seen. The instance uniforms are shared
// with vehicle_body.gdshader (same mesh instance), so the indices must match it.

instance uniform vec4 v_extra : instance_index(9) = vec4(0.0);

void fragment() {
	float grazing = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(grazing, 3.0);
	ALBEDO = mix(vec3(0.015, 0.024, 0.032), vec3(0.002), v_extra.x);
	ROUGHNESS = 0.04;
	METALLIC = 0.0;
	SPECULAR = 0.9;
	ALPHA = clamp(mix(0.42, 0.97, v_extra.x) + fresnel * 0.5, 0.0, 1.0);
}
