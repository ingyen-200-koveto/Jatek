shader_type spatial;
// Reflecting tape: grey by day, but a lamp beside your eyes comes straight back at you, so a
// friend's bands light up far off in the beam of your headlamp.

uniform vec3 tint : source_color = vec3(0.72, 0.74, 0.74);
uniform float back = 5.0;

varying vec3 vc;

void vertex() {
	vc = COLOR.rgb;
}

void fragment() {
	// tiny woven beads, faded out where they would only flicker
	vec2 q = UV * 420.0;
	float near = 1.0 - smoothstep(0.35, 1.0, max(fwidth(q.x), fwidth(q.y)));
	float b = 0.5 + 0.5 * sin(q.x * 6.2832) * sin(q.y * 6.2832);
	ALBEDO = tint * clamp(vc, 0.0, 1.0) * (1.0 - 0.22 * near * b);
	ROUGHNESS = 0.42;
	METALLIC = 0.0;
	SPECULAR = 0.6;
}

void light() {
	float nl = clamp(dot(NORMAL, LIGHT), 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * nl / PI;
	// what comes back along the way it came
	float same = pow(clamp(dot(LIGHT, VIEW), 0.0, 1.0), 60.0) * smoothstep(0.05, 0.4, dot(NORMAL, VIEW));
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * same * back / PI;
	vec3 h = normalize(LIGHT + VIEW + vec3(1e-5));
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * pow(clamp(dot(NORMAL, h), 0.0, 1.0), 40.0) * nl * 0.12;
}
