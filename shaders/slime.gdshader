shader_type spatial;
// Slime trail: a narrow, nearly clear wet streak. It darkens the ground a little and catches the
// headlamp as small glints; overlapping stamps build it up. Instance colour alpha fades it.
render_mode blend_mix, depth_draw_never, cull_back, shadows_disabled;

varying float fade;

void vertex() {
	fade = INSTANCE_CUSTOM.a;
}

void fragment() {
	vec2 c = UV - 0.5;
	float m = smoothstep(0.5, 0.2, length(c * vec2(1.0, 0.4)));
	ALBEDO = vec3(0.06, 0.065, 0.07);
	ALPHA = m * 0.2 * fade;
	ROUGHNESS = 0.06;
	SPECULAR = 0.7;
}
