shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 tint : source_color = vec3(0.78, 0.89, 0.94);
uniform float tint_opacity : hint_range(0.0, 0.9) = 0.08;
uniform float fresnel_opacity : hint_range(0.0, 1.0) = 0.5;
uniform float fresnel_power : hint_range(0.5, 8.0) = 2.2;
uniform float roughness : hint_range(0.0, 1.0) = 0.06;
uniform float clearcoat_amount : hint_range(0.0, 1.0) = 0.7;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.75;
uniform float rim_brightness : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float rim = pow(1.0 - ndv, fresnel_power);
	ALBEDO = tint * (1.0 + rim_brightness * rim);
	ROUGHNESS = mix(roughness, roughness * 1.8, rim);
	METALLIC = 0.0;
	SPECULAR = specular_amount;
	CLEARCOAT = clearcoat_amount;
	CLEARCOAT_ROUGHNESS = 0.04;
	ALPHA = clamp(tint_opacity + rim * fresnel_opacity, 0.0, 0.92);
}
