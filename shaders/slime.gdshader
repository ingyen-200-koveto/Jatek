shader_type spatial;
// Slime trail: a glossy streak that catches the headlamp. Instance colour alpha fades it.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

varying float fade;

void vertex() {
	fade = INSTANCE_CUSTOM.a;
}

void fragment() {
	vec2 c = UV - 0.5;
	float m = smoothstep(0.5, 0.15, length(c * vec2(1.0, 0.45)));
	ALBEDO = vec3(0.35, 0.36, 0.38);
	ALPHA = m * 0.45 * fade;
	ROUGHNESS = 0.04;
	SPECULAR = 1.0;
	METALLIC = 0.2;
}
