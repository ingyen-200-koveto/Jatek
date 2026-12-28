shader_type spatial;
// The red lamps on the water tower and on the mast of the radio station: slowly on and slowly off again, as lamps do that
// are only there for whoever flies by night. Vertex colour is the glass.

void fragment() {
	float t = fract(TIME * 0.42);
	float lit = smoothstep(0.0, 0.16, t) * smoothstep(0.62, 0.40, t);
	ALBEDO = COLOR.rgb * 0.45;
	ROUGHNESS = 0.18;
	EMISSION = COLOR.rgb * (0.10 + 4.2 * lit);
}
