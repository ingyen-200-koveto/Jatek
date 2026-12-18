shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
// Soft groove left in the snow by footsteps and dragged trees.
void fragment() {
	vec2 d = (UV - 0.5) * 2.0;
	float a = smoothstep(1.0, 0.2, length(d)) * COLOR.a;
	ALBEDO = vec3(0.55, 0.62, 0.76);
	ROUGHNESS = 0.9;
	ALPHA = a * 0.45;
}
