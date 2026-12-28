shader_type spatial;
// The warning lamps of the school bus and of its STOP arm: the lens in its own colour (vertex colour), and while
// `on` is up they flash by turns: COLOR.a (0 or 0.5) says which half of the beat a lamp has.

instance uniform float on : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float t = fract(TIME * 0.92 + COLOR.a);
	float lit = on * smoothstep(0.0, 0.07, t) * smoothstep(0.58, 0.47, t);
	ALBEDO = COLOR.rgb * 0.62;
	ROUGHNESS = 0.16;
	SPECULAR = 0.6;
	EMISSION = COLOR.rgb * (0.015 + 2.4 * lit) + vec3(0.9, 0.30, 0.12) * 0.16 * lit * pow(max(dot(NORMAL, VIEW), 0.0), 8.0);
}
