shader_type spatial;
// Yellow-black hazard stripes for the chipper.
void fragment() {
	float s = step(0.5, fract((UV.x * 8.0 + UV.y * 2.0)));
	ALBEDO = mix(vec3(0.95, 0.72, 0.1), vec3(0.06), s);
	ROUGHNESS = 0.6;
}
