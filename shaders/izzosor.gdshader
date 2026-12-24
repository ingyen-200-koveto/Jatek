shader_type spatial;
render_mode specular_schlick_ggx;
// Bulbs on the snail buyer's board and under his flap. Vertex alpha: 1 burns steadily, less is the
// bulb's turn when the light runs round (run); lit: whether they are on at all.

instance uniform float lit = 0.0;
instance uniform float run = 0.0;
uniform float power = 4.2;

varying vec4 vc;

void vertex() {
	vc = COLOR;
}

void fragment() {
	// on a sliver thinner than a pixel the vertex colour runs on past the edge: never below black or above white
	vec4 v = clamp(vc, 0.0, 1.0);
	float steady = step(0.97, v.a);
	float t = fract(TIME * 2.2 - v.a / 0.9);
	float turn = smoothstep(0.0, 0.12, t) * smoothstep(0.52, 0.34, t);
	float on = mix(mix(0.62, 0.10 + 1.25 * turn, run), 1.0, steady) * lit;
	ALBEDO = v.rgb * vec3(0.9, 0.86, 0.78);
	EMISSION = v.rgb * vec3(1.0, 0.80, 0.52) * on * power;
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
}
