shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_back;
// Highlight overlay for the tree the player is looking at.
uniform vec4 color : source_color = vec4(1.0, 0.85, 0.5, 1.0);
uniform float strength = 0.6;
void fragment() {
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = color.rgb * f * strength * (0.75 + 0.25 * sin(TIME * 6.0));
}
