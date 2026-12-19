shader_type spatial;
// Rain streaks: faint, picked out by nearby lights.
render_mode blend_mix, cull_disabled, depth_draw_never, shadows_disabled;

global uniform float rain_amount;

void fragment() {
	float edge = 1.0 - abs(UV.x - 0.5) * 2.0;
	float along = sin(UV.y * 3.14159);
	ALBEDO = vec3(0.75, 0.8, 0.85);
	ALPHA = edge * along * 0.32 * clamp(rain_amount * 1.6, 0.0, 1.0);
	ROUGHNESS = 0.1;
	SPECULAR = 0.8;
	EMISSION = vec3(0.012, 0.014, 0.02);
}
